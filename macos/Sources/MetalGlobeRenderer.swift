import Foundation
@preconcurrency import Metal
import MetalKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftUI
import simd

struct UniformsGPU {
    var mvp: simd_float4x4
    var model: simd_float4x4
    var invModel: simd_float4x4
    var viewProj: simd_float4x4
    var cameraPos: SIMD4<Float>
    var sunDir: SIMD4<Float>
    var params: SIMD4<Float>
    var params2: SIMD4<Float>
    var viewport: SIMD4<Float>
    var cosmic: SIMD4<Float>        // x=moodA, y=moodB, z=cosmicTimeGa, w=centerOffsetNDC
    var cosmicZoom: SIMD4<Float>    // x=cosmicScale, y=genesisLinked, z=spaceDarkness, w=atmoFade
    var terrainParams: SIMD4<Float> // x=wStepped, y=wCurved, z=wRelief, w=presentBlend
    var phaseBlend: SIMD4<Float>    // x=moodBlend, y=snowWeight, z=verifiedWeight, w=reliefAmp
    var climateParams: SIMD4<Float> // x=seaLevelNorm(-1..+1), y=warmingIntensity, z=iceAgeIntensity, w=active
}

struct SphereVertexGPU {
    var position: SIMD3<Float>
    var uv: SIMD2<Float>
}

struct LineVertexGPU {
    var position: SIMD3<Float>
}

struct DotVertexGPU {
    var position: SIMD3<Float>
    var scale: Float
}

struct FlagInstanceGPU {
    var position: SIMD3<Float>
    var scale: Float
    var uvOrigin: SIMD2<Float>
    var uvSize: SIMD2<Float>
}

struct LineageRibbonVertexGPU {
    var position: SIMD3<Float>
    var color: SIMD4<Float>
    var uvProgress: SIMD4<Float>
}

struct LineageNodeVertexGPU {
    var position: SIMD3<Float>
    var color: SIMD4<Float>
    var meta: SIMD4<Float>
}

@MainActor
final class MetalGlobeRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let state: AppState
    weak var mtkView: MTKView?

    private var skyPipeline: MTLRenderPipelineState!
    private var globePipeline: MTLRenderPipelineState!
    private var globeOpaquePipeline: MTLRenderPipelineState!
    private var cloudPipeline: MTLRenderPipelineState!
    private var atmoPipeline: MTLRenderPipelineState!
    private var linePipeline: MTLRenderPipelineState!
    private var dotPipeline: MTLRenderPipelineState!
    private var flagPipeline: MTLRenderPipelineState!
    private var lineageRibbonPipeline: MTLRenderPipelineState!
    private var lineageNodePipeline: MTLRenderPipelineState!
    private var cosmicLayer: CosmicSceneLayer!

    private var depthReadWrite: MTLDepthStencilState!
    private var depthReadOnly: MTLDepthStencilState!
    private var depthAlwaysNoWrite: MTLDepthStencilState!

    private var sphereVB: MTLBuffer!
    private var sphereIB: MTLBuffer!
    private var sphereIndexCount: Int = 0
    // Dedicated smooth shell sphere (6.7x fewer triangles) for non-displaced Clouds & Atmosphere!
    private var shellSphereVB: MTLBuffer!
    private var shellSphereIB: MTLBuffer!
    private var shellSphereIndexCount: Int = 0
    private var graticuleVB: MTLBuffer!
    private var graticuleVertexCount: Int = 0
    private var bordersVB: MTLBuffer!
    private var bordersVertexCount: Int = 0
    // Lazily created ONLY if user switches to Present Grid Globe (.globe) mode!
    private var globeCoast128VB: MTLBuffer?
    private var globeCoast128Count: Int = 0
    private var globeCoast64VB: MTLBuffer?
    private var globeCoast64Count: Int = 0
    private var presentGlobeGPUBuilt: Bool = false

    // Lazily created ONLY when Stepped mode is visible (~2.1 MB saved in default 3D Relief mode!)
    private var driftCoastVB: MTLBuffer?
    private var driftCoastVertexCount: Int = 0
    private var driftOutlineKey: Int = -1
    private var trackVB: MTLBuffer?
    private var trackVertexCount: Int = 0
    private var dotVB: MTLBuffer!
    private var dotPositionsCache: [SIMD3<Float>] = []
    private var dotCacheMode: AppMode?
    private var dotCacheT: Double = -1
    private var flagVB: MTLBuffer!
    private var lineageRibbonVB: MTLBuffer?
    private var lineageRibbonVertexCount: Int = 0
    private var lineageNodeVB: MTLBuffer?
    private var lineageNodeVertexCount: Int = 0
    private var lineageGeometryBuilt: Bool = false
    private var renderedLineageAlpha: Float = 0.0

    private var driftTexA: MTLTexture!
    private var driftTexB: MTLTexture!
    private var driftTexAIdx: Int = -1
    private var driftTexBIdx: Int = -1
    private var globeTex128: MTLTexture?
    private var globeTex64: MTLTexture?
    private var presentTerrainTex: MTLTexture!
    private var flagsTexture: MTLTexture!

    // Triple-buffered GPU frame pacing (prevents unbounded queue buildup on older mobile GPUs)
    private let inFlightSemaphore = DispatchSemaphore(value: 3)
    private var isAppInBackground: Bool = false
    private var lifecycleTokens: [NSObjectProtocol] = []
    var hardwareMaxHz: Int = 60

    /// Cinema-grade C² spherical great-circle camera flight with C¹ mid-flight velocity continuity
    /// and gentle parabolic orbital altitude lift for long intercontinental sweeps.
    private struct GlobeCameraFlight {
        var vStart: SIMD3<Double>
        var vEnd: SIMD3<Double>
        var carryTangent: SIMD3<Double>
        var zoomStart: Double
        var zoomEnd: Double
        var zoomArcLift: Double
        var zoomCarryVel: Double
        var elapsed: Double
        var duration: Double
    }

    /// Synchronized C² smooth glide for Human Lineage wavefront time (kya)
    private struct LineageTimeFlight {
        var startKya: Double
        var endKya: Double
        var elapsed: Double
        var duration: Double
    }

    // Camera state
    var lonDeg: Double = 20.0
    var latDeg: Double = 14.0
    var velLon: Double = 0.0
    var velLat: Double = 0.0
    var zoomRatio: Double = 1.0
    var fitDist: Double = 4.55
    var dist: Double = 4.55
    var isDragging: Bool = false {
        didSet {
            if isDragging {
                activeFlight = nil
                currentSphereVel = .zero
                currentZoomVel = 0.0
            }
        }
    }
    private var activeFlight: GlobeCameraFlight?
    private var activeLineageTimeFlight: LineageTimeFlight?
    private var currentSphereVel: SIMD3<Double> = .zero
    private var currentZoomVel: Double = 0.0
    private var targetZoomRatio: Double?
    private var targetCosmicScale: Double?
    private var lastTierHaptic: Int = 0
    private var lastLabelPublishTime: CFTimeInterval = 0
    private var lastUISyncTime: CFTimeInterval = 0
    private var lastLabelSignature: Int = 0
    // Decoupled 60/120 Hz GPU playback state (avoids 120 Hz whole-window SwiftUI re-diffing!)
    var isSyncingToState: Bool = false
    private var liveCosmicScale: Double = CosmicScaleCatalog.maxScale
    private var liveCosmicTimeGa: Double = -13.80
    private var liveTimeMa: Double = 320.0
    private var liveLineageTimeKya: Double = 0.0
    // Precomputed trig lookup tables for zero-trig stepped coastline extraction
    private var driftLonSin: [Float] = []
    private var driftLonCos: [Float] = []
    private var driftLatSin: [Float] = []
    private var driftLatCos: [Float] = []
    // Smooth horizontal optical centering offset in NDC (-1..+1)
    private var currentOffsetNDC: Float = 0.0
    // Smooth 3-way continent style weights (stepped, curved, relief) & click-jump cross-phase transition
    private var renderedStyleWeights = SIMD3<Float>(1, 0, 0)
    // Smooth real-time Future Climate Scenario GPU morph vector (seaLevel, warming, iceAge, active)
    private var renderedClimateParams = SIMD4<Float>.zero
    private var lastObservedGa: Double = -13.80
    private var jumpFromMood: CosmicVisualMood = .preEarthCosmic
    private var jumpFromSnow: Float = 0.0
    private var jumpFromVerified: Float = 0.0
    private var jumpBlendProgress: Float = 1.0

    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var lastActiveTime: CFTimeInterval = CACurrentMediaTime()
    private var smoothedDt: Double = 1.0 / 60.0
    private var cloudTime: Double = 12.0
    private var animTime: Double = 0.0
    private var dirty: Bool = true
    var isDarkAppearance: Bool = false

    // Apple Silicon TBDR Zero-RAM Memoryless 4x MSAA Color + Depth attachments (~160 MB Unified RAM saved!)
    let usesMemorylessMSAA: Bool
    var nativeMaxHz: Int = 60
    private var memorylessMSAAColor: MTLTexture?
    private var memorylessMSAADepth: MTLTexture?
    private var memorylessWidth: Int = 0
    private var memorylessHeight: Int = 0

    private let sunDirWorld = simd_normalize(SIMD3<Float>(-0.56, 0.37, 0.74))
    private let fovYRad: Float = Float(30.0 * Double.pi / 180.0)

    init?(state: AppState) {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else { return nil }
        self.device = dev
        self.commandQueue = queue
        self.state = state
        self.usesMemorylessMSAA = dev.supportsFamily(.apple5)
        super.init()
        switch state.continentStyle {
        case .stepped: self.renderedStyleWeights = SIMD3(1, 0, 0)
        case .curved:  self.renderedStyleWeights = SIMD3(0, 1, 0)
        case .relief:  self.renderedStyleWeights = SIMD3(0, 0, 1)
        }
        self.lastObservedGa = state.cosmicTimeGa
        self.liveCosmicScale = state.cosmicScale
        self.liveCosmicTimeGa = state.cosmicTimeGa
        self.liveTimeMa = state.timeMa
        self.liveLineageTimeKya = state.lineageTimeKya

        let dw = state.dataset.driftW, dh = state.dataset.driftH
        self.driftLonSin = (0...dw).map { Float(sin((Double($0) / Double(dw) * 360.0 - 180.0) * .pi / 180.0)) }
        self.driftLonCos = (0...dw).map { Float(cos((Double($0) / Double(dw) * 360.0 - 180.0) * .pi / 180.0)) }
        self.driftLatSin = (0...dh).map { Float(sin((90.0 - Double($0) / Double(dh) * 180.0) * .pi / 180.0)) }
        self.driftLatCos = (0...dh).map { Float(cos((90.0 - Double($0) / Double(dh) * 180.0) * .pi / 180.0)) }

        if state.cosmicScale > 0.35 {
            self.latDeg = 26.0
            self.zoomRatio = 1.45
        }
        do {
            try buildPipelines()
            buildDepthStates()
            buildStaticGeometry()
            buildTextures()
            // Free upload-only CPU arrays (~4.5 MB) now that all startup GPU textures & static buffers are resident!
            state.dataset.releaseUploadedGPUSources()
        } catch {
            NSLog("MetalGlobeRenderer init failed: \(error)")
            return nil
        }
        state.renderer = self
        installLifecycleObservers()
    }

    deinit {
        for tok in lifecycleTokens {
            NotificationCenter.default.removeObserver(tok)
        }
    }

    private func installLifecycleObservers() {
        let nc = NotificationCenter.default
        let thermalTok = nc.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshThermalAndPowerBudgets() }
        }
        let powerTok = nc.addObserver(forName: NSNotification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshThermalAndPowerBudgets() }
        }
        lifecycleTokens.append(contentsOf: [thermalTok, powerTok])

        #if os(iOS)
        let bgTok = nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.setBackgroundPaused(true) }
        }
        let resignTok = nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.setBackgroundPaused(true) }
        }
        let fgTok = nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.setBackgroundPaused(false) }
        }
        let activeTok = nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.setBackgroundPaused(false) }
        }
        let memTok = nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handleMemoryWarning() }
        }
        lifecycleTokens.append(contentsOf: [bgTok, resignTok, fgTok, activeTok, memTok])
        #endif
    }

    private func setBackgroundPaused(_ paused: Bool) {
        isAppInBackground = paused
        if paused {
            mtkView?.isPaused = true
        } else {
            refreshThermalAndPowerBudgets()
            lastFrameTime = CACurrentMediaTime()
            markDirty()
        }
    }

    func refreshThermalAndPowerBudgets() {
        let targetHz = DevicePerformanceProfile.targetMaxFPS(hardwareMaxHz: hardwareMaxHz)
        nativeMaxHz = targetHz
        if let v = mtkView {
            if !v.isPaused && v.preferredFramesPerSecond != targetHz {
                v.preferredFramesPerSecond = targetHz
            }
            #if os(iOS)
            let nativeScale = v.window?.windowScene?.screen.nativeScale ?? 2.0
            let targetScale = DevicePerformanceProfile.targetContentScale(nativeScale: nativeScale)
            if abs(v.contentScaleFactor - targetScale) > 0.05 {
                v.contentScaleFactor = targetScale
                markDirty()
            }
            #endif
        }
    }

    func handleMemoryWarning() {
        DownsampledImageLoader.purgeAll()
        var keep = Set<Int>()
        if driftTexAIdx >= 0 { keep.insert(driftTexAIdx) }
        if driftTexBIdx >= 0 { keep.insert(driftTexBIdx) }
        state.dataset.purgeTransientCaches(keeping: keep)
        if renderedStyleWeights.x < 0.005 {
            driftCoastVB = nil
            driftCoastVertexCount = 0
            driftOutlineKey = -1
        }
        if state.rightPanelTab != .lineage && renderedLineageAlpha < 0.01 {
            lineageRibbonVB = nil
            lineageRibbonVertexCount = 0
            lineageNodeVB = nil
            lineageNodeVertexCount = 0
            lineageGeometryBuilt = false
        }
    }

    func markDirty() {
        dirty = true
        lastActiveTime = CACurrentMediaTime()
        guard !isAppInBackground else { return }
        if let v = mtkView {
            if v.preferredFramesPerSecond != nativeMaxHz {
                v.preferredFramesPerSecond = nativeMaxHz
            }
            if v.isPaused {
                lastFrameTime = lastActiveTime
                v.isPaused = false
            }
        }
    }

    private func ensureMemorylessAttachments(width: Int, height: Int) -> (MTLTexture, MTLTexture)? {
        guard width > 0, height > 0 else { return nil }
        if memorylessWidth != width || memorylessHeight != height || memorylessMSAAColor == nil || memorylessMSAADepth == nil {
            let cDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            cDesc.textureType = .type2DMultisample
            cDesc.sampleCount = 4
            cDesc.usage = .renderTarget
            cDesc.storageMode = .memoryless

            let dDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: width, height: height, mipmapped: false)
            dDesc.textureType = .type2DMultisample
            dDesc.sampleCount = 4
            dDesc.usage = .renderTarget
            dDesc.storageMode = .memoryless

            memorylessMSAAColor = device.makeTexture(descriptor: cDesc)
            memorylessMSAADepth = device.makeTexture(descriptor: dDesc)
            memorylessWidth = width
            memorylessHeight = height
        }
        guard let c = memorylessMSAAColor, let d = memorylessMSAADepth else { return nil }
        return (c, d)
    }

    /// Immediately adopts user-initiated SwiftUI mutations (sliders, era clicks, buttons) into live GPU state.
    func syncLiveFromState() {
        liveCosmicScale = state.cosmicScale
        liveCosmicTimeGa = state.cosmicTimeGa
        liveTimeMa = state.timeMa
        liveLineageTimeKya = state.lineageTimeKya
        state.playheadClock.update(ga: liveCosmicTimeGa, scale: liveCosmicScale, kya: liveLineageTimeKya)
    }

    /// Drives featherlight leaf Liquid-Glass playhead bars, crystal droplets, scrubbers,
    /// and left accordion unfolding at locked native 60/120 Hz (0 Hz when paused/settled!).
    /// Returns true if accordion morph is still easing.
    @discardableResult
    private func pushLivePlayheadClock(dt: Double, reduceMotion: Bool) -> Bool {
        state.playheadClock.update(ga: liveCosmicTimeGa, scale: liveCosmicScale, kya: liveLineageTimeKya)

        // Continuously ease Left Chronology accordion bounds toward active AccordionFocus at 60/120 Hz!
        let target = AccordionBounds.target(for: state.accordionFocus)
        var cur = state.accordionMorph.bounds
        let diff = abs(cur.hiGa - target.hiGa)
            + abs(cur.loGa - target.loGa)
            + Double(abs(cur.uTop - target.uTop) + abs(cur.uBot - target.uBot) + abs(cur.focusBlend - target.focusBlend))
        if diff > 1e-4 {
            if reduceMotion || diff < 8e-4 {
                cur = target
                state.accordionMorph.bounds = cur
                return false
            } else {
                let k = 1.0 - exp(-dt * 8.5)
                let kf = CGFloat(k)
                cur.hiGa += (target.hiGa - cur.hiGa) * k
                cur.loGa += (target.loGa - cur.loGa) * k
                cur.uTop += (target.uTop - cur.uTop) * kf
                cur.uBot += (target.uBot - cur.uBot) * kf
                cur.focusBlend += (target.focusBlend - cur.focusBlend) * kf
                state.accordionMorph.bounds = cur
                return true
            }
        }
        return false
    }

    /// Publishes high-FPS GPU playback state back to SwiftUI HUD/panels at a smooth throttled ~15 Hz cadence
    /// (preventing 120 Hz whole-window SwiftUI diffing & material blur stalls!).
    private func pushLiveToState(force: Bool, now: CFTimeInterval) {
        if !force && (now - lastUISyncTime) < 0.095 { return }
        let scaleChanged = abs(state.cosmicScale - liveCosmicScale) > 1e-4
        let gaChanged = abs(state.cosmicTimeGa - liveCosmicTimeGa) > 1e-4
        let maChanged = abs(state.timeMa - liveTimeMa) > 1e-3
        let kyaChanged = abs(state.lineageTimeKya - liveLineageTimeKya) > 1e-3
        guard scaleChanged || gaChanged || maChanged || kyaChanged else { return }

        lastUISyncTime = now
        isSyncingToState = true
        if scaleChanged { state.cosmicScale = liveCosmicScale }
        if gaChanged { state.cosmicTimeGa = liveCosmicTimeGa }
        if maChanged { state.timeMa = liveTimeMa }
        if kyaChanged { state.lineageTimeKya = liveLineageTimeKya }
        if scaleChanged || gaChanged || maChanged {
            state.syncAccordionForPlayback()
        }
        isSyncingToState = false
    }

    func animateCosmicScale(to target: Double) {
        targetCosmicScale = max(0.0, min(CosmicScaleCatalog.maxScale, target))
        if target > 0.35 {
            zoomRatio = 1.38
            if abs(latDeg) < 20.0 {
                flyTo(lon: lonDeg, lat: 27.0)
            }
        }
        markDirty()
    }

    func cancelScaleAnimation() {
        targetCosmicScale = nil
    }

    func cancelLineageTimeAnimation() {
        activeLineageTimeFlight = nil
    }

    func animateLineageTime(to targetKya: Double, duration: Double = 1.15) {
        let clamped = max(0.0, min(300.0, targetKya))
        if PlatformMotion.reduceMotion || abs(liveLineageTimeKya - clamped) < 0.05 {
            activeLineageTimeFlight = nil
            liveLineageTimeKya = clamped
            state.playheadClock.setKya(clamped)
            pushLiveToState(force: true, now: CACurrentMediaTime())
            markDirty()
            return
        }
        activeLineageTimeFlight = LineageTimeFlight(
            startKya: liveLineageTimeKya,
            endKya: clamped,
            elapsed: 0.0,
            duration: max(0.45, duration)
        )
        markDirty()
    }

    func snapToBigBangCamera() {
        targetCosmicScale = nil
        activeFlight = nil
        activeLineageTimeFlight = nil
        targetZoomRatio = nil
        currentSphereVel = .zero
        currentZoomVel = 0.0
        velLon = 0
        velLat = 0
        zoomRatio = 1.45
        latDeg = 26.0
        dist = fitDist * 1.45
        markDirty()
    }

    func snapToEarthCamera() {
        targetCosmicScale = nil
        activeFlight = nil
        targetZoomRatio = nil
        currentSphereVel = .zero
        currentZoomVel = 0.0
        zoomRatio = 1.0
        dist = max(1.35, min(fitDist * 1.45, fitDist))
        state.cosmicLabels = []
        markDirty()
    }

    private static func sphereUnitVec(lonDeg: Double, latDeg: Double) -> SIMD3<Double> {
        let lo = lonDeg * .pi / 180.0
        let la = max(-89.5, min(89.5, latDeg)) * .pi / 180.0
        let cl = cos(la)
        return SIMD3<Double>(cl * sin(lo), sin(la), cl * cos(lo))
    }

    private static func lonLatFromUnit(_ v: SIMD3<Double>) -> (lon: Double, lat: Double) {
        let u = simd_normalize(v)
        let lat = asin(max(-0.99996, min(0.99996, u.y))) * 180.0 / .pi
        let lon = atan2(u.x, u.z) * 180.0 / .pi
        return (lon, max(-89.5, min(89.5, lat)))
    }

    private static func slerpUnit(_ v0: SIMD3<Double>, _ v1: SIMD3<Double>, t: Double) -> SIMD3<Double> {
        let d = max(-1.0, min(1.0, simd_dot(v0, v1)))
        let omega = acos(d)
        if omega < 1e-5 {
            return simd_normalize(v0 * (1.0 - t) + v1 * t)
        }
        if omega > .pi - 1e-3 {
            // Nearly antipodal: smoothly arch over the Northern hemisphere so great-circle axis never degenerates
            let ref = abs(v0.y) < 0.9 ? SIMD3<Double>(0, 1, 0) : SIMD3<Double>(1, 0, 0)
            let axis = simd_normalize(simd_cross(v0, ref))
            let ang = t * omega
            let ca = cos(ang), sa = sin(ang)
            return simd_normalize(v0 * ca + simd_cross(axis, v0) * sa + axis * simd_dot(axis, v0) * (1.0 - ca))
        }
        let sinW = sin(omega)
        return (sin((1.0 - t) * omega) / sinW) * v0 + (sin(t * omega) / sinW) * v1
    }

    /// Launches a buttery C² spherical great-circle flight with adaptive duration,
    /// gentle parabolic orbital altitude lift on long intercontinental hops, and
    /// C¹ velocity carry-over when clicking sequential lineage steps mid-flight!
    @discardableResult
    func flyTo(lon: Double, lat: Double, targetZoomRatio zr: Double? = nil) -> Double {
        let clampedLat = max(-89.5, min(89.5, lat))
        let desiredZoom = zr.map { max(0.45, min(1.35, $0)) } ?? zoomRatio

        let vStart = Self.sphereUnitVec(lonDeg: lonDeg, latDeg: latDeg)
        let vEnd = Self.sphereUnitVec(lonDeg: lon, latDeg: clampedLat)
        let omega = acos(max(-1.0, min(1.0, simd_dot(vStart, vEnd))))
        let omegaDeg = omega * 180.0 / .pi

        // Adaptive cinematic duration: quiet ~0.95s for nearby nodes, ~1.55–1.90s for intercontinental/trans-Pacific arcs
        let zoomDelta = abs(desiredZoom - zoomRatio)
        let baseDur = 0.85 + 1.05 * min(1.0, pow(omegaDeg / 120.0, 0.72))
        let duration = max(baseDur, 0.75 + zoomDelta * 0.85)

        if PlatformMotion.reduceMotion {
            lonDeg = lon
            latDeg = clampedLat
            zoomRatio = desiredZoom
            activeFlight = nil
            targetZoomRatio = nil
            currentSphereVel = .zero
            currentZoomVel = 0.0
            velLon = 0; velLat = 0
            markDirty()
            return 0.0
        }

        // Preserve tangential angular velocity if retargeting mid-flight (capped to prevent overshoot!)
        var carry = currentSphereVel - vStart * simd_dot(currentSphereVel, vStart)
        let carryLen = simd_length(carry)
        let maxCarry = 1.35 // rad/s cap
        if carryLen > maxCarry {
            carry *= (maxCarry / carryLen)
        }
        let zCarry = max(-0.85, min(0.85, currentZoomVel))

        // Gentle parabolic orbital altitude lift only for medium/long hops (> 20° great-circle arc)
        let hopFactor = max(0.0, min(1.0, (omegaDeg - 20.0) / 95.0))
        let desiredLift = min(0.32, hopFactor * 0.30)
        let maxArcZoom = 1.24
        let arcLift = max(0.0, min(desiredLift, maxArcZoom - max(zoomRatio, desiredZoom)))

        activeFlight = GlobeCameraFlight(
            vStart: vStart,
            vEnd: vEnd,
            carryTangent: carry,
            zoomStart: zoomRatio,
            zoomEnd: desiredZoom,
            zoomArcLift: arcLift,
            zoomCarryVel: zCarry,
            elapsed: 0.0,
            duration: duration
        )
        targetZoomRatio = nil
        velLon = 0
        velLat = 0
        markDirty()
        return duration
    }

    func zoom(factor: Double) {
        targetZoomRatio = nil
        if var fl = activeFlight {
            fl.zoomStart = zoomRatio
            fl.zoomEnd = zoomRatio
            fl.zoomArcLift = 0.0
            fl.zoomCarryVel = 0.0
            activeFlight = fl
        }
        let maxEarthDist = fitDist * 1.45

        // Continuous seamless Earth <-> Observable Universe cosmic zoom in Drift mode!
        if state.mode == .drift {
            targetCosmicScale = nil
            if state.cosmicJourney != .none {
                state.cosmicJourney = .none
                state.playing = false
            }

            if liveCosmicScale > 0.0001 || (factor > 1.0 && dist >= maxEarthDist - 0.01) {
                let deltaS = log(max(0.2, min(5.0, factor))) * 1.45
                let nextS = liveCosmicScale + deltaS
                if nextS <= 0.0 {
                    liveCosmicScale = 0.0
                    dist = max(1.35, min(maxEarthDist, maxEarthDist * exp(nextS / 1.45)))
                    zoomRatio = dist / max(0.001, fitDist)
                    if !state.cosmicLabels.isEmpty { state.cosmicLabels = [] }
                    pushLiveToState(force: true, now: CACurrentMediaTime())
                } else {
                    let clampedS = min(CosmicScaleCatalog.maxScale, nextS)
                    let prevTier = CosmicScaleCatalog.activeTierIndex(forScale: liveCosmicScale)
                    let newTier = CosmicScaleCatalog.activeTierIndex(forScale: clampedS)
                    liveCosmicScale = clampedS
                    if state.cosmicGenesisLinked {
                        liveCosmicTimeGa = CosmicScaleCatalog.genesisTimeGa(forScale: clampedS)
                    }
                    dist = maxEarthDist
                    zoomRatio = 1.45
                    let tierChanged = (prevTier != newTier)
                    if tierChanged && newTier != lastTierHaptic {
                        lastTierHaptic = newTier
                        PlatformHaptics.alignment()
                        if prevTier == 0 && newTier >= 1 && abs(latDeg) < 20.0 && !isDragging {
                            flyTo(lon: lonDeg, lat: 26.0)
                        }
                    }
                    pushLiveToState(force: tierChanged, now: CACurrentMediaTime())
                }
                markDirty()
                return
            }
        }

        dist = max(1.35, min(maxEarthDist, dist * factor))
        zoomRatio = dist / max(0.001, fitDist)
        markDirty()
    }

    func resetZoomOrZoomIn() {
        if state.mode == .drift && state.cosmicScale > 0.2 {
            state.returnToEarth()
            return
        }
        zoomRatio = (zoomRatio < 0.72) ? 1.0 : 0.56
        dist = max(1.35, min(fitDist * 1.45, fitDist * zoomRatio))
        markDirty()
    }

    /// Computes desired NDC X shift so the globe sits dead-center in the open visual stage between left & right panels
    private func targetOffsetNDC(viewWidthPt: CGFloat) -> Float {
        guard viewWidthPt > 200 else { return 0.0 }
        let leftInset: CGFloat = (state.mode == .drift) ? state.layoutLeftInset : 0.0
        let rightInset: CGFloat = (state.mode == .drift) ? state.layoutRightInset : 0.0
        let openCenter = leftInset + (viewWidthPt - leftInset - rightInset) * 0.5
        let shiftPt = openCenter - viewWidthPt * 0.5
        return Float(shiftPt * 2.0 / viewWidthPt)
    }

    private func backingScale(for view: MTKView) -> CGFloat {
        #if os(macOS)
        return max(1.0, view.window?.backingScaleFactor ?? 2.0)
        #else
        return max(1.0, view.contentScaleFactor)
        #endif
    }

    private static func fnv1a64(_ data: Data, salt: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in data {
            h ^= UInt64(b)
            h &*= 0x100000001b3
        }
        for b in salt.utf8 {
            h ^= UInt64(b)
            h &*= 0x100000001b3
        }
        return h
    }

    private func buildPipelines() throws {
        // 1. Prefer pre-compiled default.metallib if bundled, else compile Shaders.metal once
        let lib: MTLLibrary
        let cacheHash: UInt64
        if let metallibURL = Bundle.main.url(forResource: "default", withExtension: "metallib"),
           let precompiled = try? device.makeLibrary(URL: metallibURL),
           let raw = try? Data(contentsOf: metallibURL) {
            lib = precompiled
            cacheHash = Self.fnv1a64(raw, salt: device.name)
        } else {
            guard let url = Bundle.main.url(forResource: "Shaders", withExtension: "metal") else {
                throw NSError(domain: "MetalGlobe", code: 10, userInfo: [NSLocalizedDescriptionKey: "Shaders.metal missing"])
            }
            let raw = try Data(contentsOf: url)
            let src = String(decoding: raw, as: UTF8.self)
            lib = try device.makeLibrary(source: src, options: nil)
            cacheHash = Self.fnv1a64(raw, salt: device.name)
        }

        // 2. Persistent Apple Silicon GPU Machine-Code Binary Archive (loads pipelines in < 8ms on subsequent launches!)
        var binaryArchive: MTLBinaryArchive? = nil
        var archiveURL: URL? = nil
        var needSaveArchive = false
        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let dir = cachesDir.appendingPathComponent("GridGlobe", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(String(format: "pipelines_%016llx.metallib", cacheHash))
            archiveURL = url
            let desc = MTLBinaryArchiveDescriptor()
            if FileManager.default.fileExists(atPath: url.path) {
                desc.url = url
                binaryArchive = try? device.makeBinaryArchive(descriptor: desc)
            }
            if binaryArchive == nil {
                desc.url = nil
                binaryArchive = try? device.makeBinaryArchive(descriptor: desc)
                needSaveArchive = (binaryArchive != nil)
            }
        }

        func makePipe(vert: String, frag: String, vd: MTLVertexDescriptor?, blend: Bool) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: vert)
            d.fragmentFunction = lib.makeFunction(name: frag)
            d.vertexDescriptor = vd
            d.rasterSampleCount = 4
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            d.depthAttachmentPixelFormat = .depth32Float
            if blend {
                let ca = d.colorAttachments[0]!
                ca.isBlendingEnabled = true
                ca.rgbBlendOperation = .add
                ca.alphaBlendOperation = .add
                ca.sourceRGBBlendFactor = .sourceAlpha
                ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
                ca.sourceAlphaBlendFactor = .one
                ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            if let archive = binaryArchive {
                d.binaryArchives = [archive]
                if needSaveArchive {
                    try? archive.addRenderPipelineFunctions(descriptor: d)
                }
            }
            return try device.makeRenderPipelineState(descriptor: d)
        }

        let svd = MTLVertexDescriptor()
        svd.attributes[0].format = .float3; svd.attributes[0].offset = 0; svd.attributes[0].bufferIndex = 0
        svd.attributes[1].format = .float2; svd.attributes[1].offset = MemoryLayout<SphereVertexGPU>.offset(of: \.uv)!; svd.attributes[1].bufferIndex = 0
        svd.layouts[0].stride = MemoryLayout<SphereVertexGPU>.stride

        let lvd = MTLVertexDescriptor()
        lvd.attributes[0].format = .float3; lvd.attributes[0].offset = 0; lvd.attributes[0].bufferIndex = 0
        lvd.layouts[0].stride = MemoryLayout<LineVertexGPU>.stride

        let dvd = MTLVertexDescriptor()
        dvd.attributes[0].format = .float3; dvd.attributes[0].offset = 0; dvd.attributes[0].bufferIndex = 0
        dvd.attributes[1].format = .float; dvd.attributes[1].offset = MemoryLayout<DotVertexGPU>.offset(of: \.scale)!; dvd.attributes[1].bufferIndex = 0
        dvd.layouts[0].stride = MemoryLayout<DotVertexGPU>.stride

        let lrvd = MTLVertexDescriptor()
        lrvd.attributes[0].format = .float3; lrvd.attributes[0].offset = 0; lrvd.attributes[0].bufferIndex = 0
        lrvd.attributes[1].format = .float4; lrvd.attributes[1].offset = MemoryLayout<LineageRibbonVertexGPU>.offset(of: \.color)!; lrvd.attributes[1].bufferIndex = 0
        lrvd.attributes[2].format = .float4; lrvd.attributes[2].offset = MemoryLayout<LineageRibbonVertexGPU>.offset(of: \.uvProgress)!; lrvd.attributes[2].bufferIndex = 0
        lrvd.layouts[0].stride = MemoryLayout<LineageRibbonVertexGPU>.stride

        let lnvd = MTLVertexDescriptor()
        lnvd.attributes[0].format = .float3; lnvd.attributes[0].offset = 0; lnvd.attributes[0].bufferIndex = 0
        lnvd.attributes[1].format = .float4; lnvd.attributes[1].offset = MemoryLayout<LineageNodeVertexGPU>.offset(of: \.color)!; lnvd.attributes[1].bufferIndex = 0
        lnvd.attributes[2].format = .float4; lnvd.attributes[2].offset = MemoryLayout<LineageNodeVertexGPU>.offset(of: \.meta)!; lnvd.attributes[2].bufferIndex = 0
        lnvd.layouts[0].stride = MemoryLayout<LineageNodeVertexGPU>.stride

        skyPipeline           = try makePipe(vert: "skyVert",           frag: "skyFrag",           vd: nil, blend: false)
        globePipeline         = try makePipe(vert: "globeVert",         frag: "globeFrag",         vd: svd, blend: true)
        globeOpaquePipeline   = try makePipe(vert: "globeVert",         frag: "globeFrag",         vd: svd, blend: false)
        cloudPipeline         = try makePipe(vert: "cloudVert",         frag: "cloudFrag",         vd: svd, blend: true)
        atmoPipeline          = try makePipe(vert: "atmoVert",          frag: "atmoFrag",          vd: svd, blend: true)
        linePipeline          = try makePipe(vert: "lineVert",          frag: "lineFrag",          vd: lvd, blend: true)
        dotPipeline           = try makePipe(vert: "dotVert",           frag: "dotFrag",           vd: dvd, blend: true)
        flagPipeline          = try makePipe(vert: "flagVert",          frag: "flagFrag",          vd: nil, blend: true)
        lineageRibbonPipeline = try makePipe(vert: "lineageRibbonVert", frag: "lineageRibbonFrag", vd: lrvd, blend: true)
        lineageNodePipeline   = try makePipe(vert: "lineageNodeVert",   frag: "lineageNodeFrag",   vd: lnvd, blend: true)
        cosmicLayer           = try CosmicSceneLayer(device: device, library: lib, binaryArchive: binaryArchive, recordToArchive: needSaveArchive, commandQueue: commandQueue)

        if needSaveArchive, let archive = binaryArchive, let url = archiveURL {
            DispatchQueue.global(qos: .utility).async {
                try? archive.serialize(to: url)
            }
        }
    }

    private func buildDepthStates() {
        let rw = MTLDepthStencilDescriptor(); rw.depthCompareFunction = .less; rw.isDepthWriteEnabled = true
        depthReadWrite = device.makeDepthStencilState(descriptor: rw)
        let ro = MTLDepthStencilDescriptor(); ro.depthCompareFunction = .lessEqual; ro.isDepthWriteEnabled = false
        depthReadOnly = device.makeDepthStencilState(descriptor: ro)
        let aw = MTLDepthStencilDescriptor(); aw.depthCompareFunction = .always; aw.isDepthWriteEnabled = false
        depthAlwaysNoWrite = device.makeDepthStencilState(descriptor: aw)
    }

    private func makeSphereMesh(segLon: Int, segLat: Int) -> (vb: MTLBuffer, ib: MTLBuffer, count: Int) {
        var verts: [SphereVertexGPU] = []
        verts.reserveCapacity((segLon + 1) * (segLat + 1))
        for j in 0...segLat {
            let v = Float(j) / Float(segLat), lat = (0.5 - v) * Float.pi
            let cl = cos(lat), sl = sin(lat)
            for i in 0...segLon {
                let u = Float(i) / Float(segLon), lon = (u - 0.5) * 2.0 * Float.pi
                verts.append(SphereVertexGPU(position: SIMD3<Float>(cl * sin(lon), sl, cl * cos(lon)), uv: SIMD2<Float>(u, v)))
            }
        }
        var indices: [UInt32] = []
        indices.reserveCapacity(segLon * segLat * 6)
        let row = segLon + 1
        for j in 0..<segLat {
            for i in 0..<segLon {
                let i00 = UInt32(j * row + i), i10 = i00 + 1, i01 = UInt32((j + 1) * row + i), i11 = i01 + 1
                indices.append(contentsOf: [i00, i01, i11, i00, i11, i10])
            }
        }
        let vb = device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<SphereVertexGPU>.stride, options: .storageModeShared)!
        let ib = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt32>.stride, options: .storageModeShared)!
        return (vb, ib, indices.count)
    }

    private func buildStaticGeometry() {
        let eSeg = DevicePerformanceProfile.earthSphereSegments
        let earthMesh = makeSphereMesh(segLon: eSeg.lon, segLat: eSeg.lat)
        sphereVB = earthMesh.vb
        sphereIB = earthMesh.ib
        sphereIndexCount = earthMesh.count

        // Smooth shell mesh (6.7x fewer triangles) for zero-displacement Clouds & Atmosphere!
        let sSeg = DevicePerformanceProfile.shellSphereSegments
        let shellMesh = makeSphereMesh(segLon: sSeg.lon, segLat: sSeg.lat)
        shellSphereVB = shellMesh.vb
        shellSphereIB = shellMesh.ib
        shellSphereIndexCount = shellMesh.count

        var grat: [LineVertexGPU] = []
        for la in stride(from: -75.0, through: 75.0, by: 15.0) {
            for lo in stride(from: -180.0, to: 180.0, by: 2.0) {
                grat.append(LineVertexGPU(position: sphericalXYZ(lonDeg: lo, latDeg: la, radius: 1.0008)))
                grat.append(LineVertexGPU(position: sphericalXYZ(lonDeg: lo + 2.0, latDeg: la, radius: 1.0008)))
            }
        }
        for lo in stride(from: -180.0, to: 180.0, by: 15.0) {
            for la in stride(from: -90.0, to: 90.0, by: 2.0) {
                grat.append(LineVertexGPU(position: sphericalXYZ(lonDeg: lo, latDeg: la, radius: 1.0008)))
                grat.append(LineVertexGPU(position: sphericalXYZ(lonDeg: lo, latDeg: la + 2.0, radius: 1.0008)))
            }
        }
        graticuleVertexCount = grat.count
        graticuleVB = device.makeBuffer(bytes: grat, length: grat.count * MemoryLayout<LineVertexGPU>.stride, options: .storageModeShared)

        var bord: [LineVertexGPU] = []
        for line in state.dataset.borders {
            guard line.count >= 2 else { continue }
            for k in 0..<(line.count - 1) {
                bord.append(LineVertexGPU(position: sphericalXYZ(lonDeg: line[k][0], latDeg: line[k][1], radius: 1.0020)))
                bord.append(LineVertexGPU(position: sphericalXYZ(lonDeg: line[k + 1][0], latDeg: line[k + 1][1], radius: 1.0020)))
            }
        }
        bordersVertexCount = bord.count
        bordersVB = device.makeBuffer(bytes: bord, length: max(16, bord.count * MemoryLayout<LineVertexGPU>.stride), options: .storageModeShared)

        let capCount = state.dataset.capitals.count
        dotPositionsCache = [SIMD3<Float>](repeating: .zero, count: capCount)
        dotVB = device.makeBuffer(length: max(1, capCount) * MemoryLayout<DotVertexGPU>.stride, options: .storageModeShared)
        flagVB = device.makeBuffer(length: max(1, capCount) * MemoryLayout<FlagInstanceGPU>.stride, options: .storageModeShared)

        // Promote immutable globe & shell geometry buffers into GPU-optimal `.storageModePrivate` memory in a single blit pass!
        if let cmd = commandQueue.makeCommandBuffer(),
           let blit = cmd.makeBlitCommandEncoder() {
            func move(_ buf: inout MTLBuffer!) {
                guard let src = buf, src.length > 0,
                      let dst = device.makeBuffer(length: src.length, options: .storageModePrivate) else { return }
                blit.copy(from: src, sourceOffset: 0, to: dst, destinationOffset: 0, size: src.length)
                buf = dst
            }
            move(&sphereVB); move(&sphereIB)
            move(&shellSphereVB); move(&shellSphereIB)
            move(&graticuleVB); move(&bordersVB)
            blit.endEncoding()
            cmd.commit()
        }
    }

    private func buildPresentCoastBuffer(segs: [Int]) -> (MTLBuffer, Int) {
        let W = Double(state.dataset.globeW), H = Double(state.dataset.globeH)
        let gx: (Int) -> Double = { Double($0) / W * 360.0 - 180.0 }
        let gy: (Int) -> Double = { 90.0 - Double($0) / H * 180.0 }
        var pts: [LineVertexGPU] = []
        var i = 0
        while i + 3 < segs.count {
            let t = segs[i], a = segs[i + 1], b = segs[i + 2], c = segs[i + 3]
            if t == 0 {
                for x in a..<c {
                    pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: gx(x), latDeg: gy(b), radius: 1.0015)))
                    pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: gx(x + 1), latDeg: gy(b), radius: 1.0015)))
                }
            } else {
                for y in b..<c {
                    pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: gx(a), latDeg: gy(y), radius: 1.0015)))
                    pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: gx(a), latDeg: gy(y + 1), radius: 1.0015)))
                }
            }
            i += 4
        }
        let buf = device.makeBuffer(bytes: pts, length: max(16, pts.count * MemoryLayout<LineVertexGPU>.stride), options: .storageModeShared)!
        return (buf, pts.count)
    }

    private func makePrivateTexture(width: Int, height: Int, bytes: [UInt8]) -> MTLTexture {
        let stagingDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        stagingDesc.usage = [.shaderRead]
        stagingDesc.storageMode = .shared
        let staging = device.makeTexture(descriptor: stagingDesc)!
        staging.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: width * 4)

        let privDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        privDesc.usage = [.shaderRead]
        privDesc.storageMode = .private
        if let priv = device.makeTexture(descriptor: privDesc),
           let cmd = commandQueue.makeCommandBuffer(),
           let blit = cmd.makeBlitCommandEncoder() {
            blit.copy(from: staging, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                      sourceSize: MTLSize(width: width, height: height, depth: 1),
                      to: priv, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0))
            blit.endEncoding()
            cmd.commit()
            return priv
        }
        return staging
    }

    private func buildTextures() {
        func makeDynamicRGBA8(width: Int, height: Int) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
            d.usage = [.shaderRead]; d.storageMode = .shared
            return device.makeTexture(descriptor: d)!
        }
        driftTexA = makeDynamicRGBA8(width: state.dataset.driftW, height: state.dataset.driftH)
        driftTexB = makeDynamicRGBA8(width: state.dataset.driftW, height: state.dataset.driftH)

        // High-res 1024x512 Present-Day Coastline + Real Orogeny Elevation + Bathymetry + Aridity Atlas
        // Promoted to `.storageModePrivate` for hardware lossless AFBC texture compression!
        presentTerrainTex = makePrivateTexture(
            width: state.dataset.presentTerrainW,
            height: state.dataset.presentTerrainH,
            bytes: state.dataset.presentTerrainRGBA
        )

        let cg = state.dataset.flagsCGImage
        let w = cg.width, h = cg.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        rgba.withUnsafeMutableBytes { ptr in
            if let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                   bytesPerRow: w * 4, space: cs,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }
        flagsTexture = makePrivateTexture(width: w, height: h, bytes: rgba)
    }

    /// Lazily loads & builds Present Grid Globe textures and coastline VBOs ONLY when entering `.globe` mode (~3.5 MB & ~40 ms saved at launch!).
    private func ensurePresentGlobeResourcesIfNeeded() {
        guard !presentGlobeGPUBuilt else { return }
        presentGlobeGPUBuilt = true
        state.dataset.loadPresentGlobeDataIfNeeded()
        let g128RGBA = state.dataset.globeTerrainRGBA(mask: state.dataset.globeMask128)
        let g64RGBA = state.dataset.globeTerrainRGBA(mask: state.dataset.globeMask64)
        globeTex128 = makePrivateTexture(width: state.dataset.globeW, height: state.dataset.globeH, bytes: g128RGBA)
        globeTex64 = makePrivateTexture(width: state.dataset.globeW, height: state.dataset.globeH, bytes: g64RGBA)

        let (b128, c128) = buildPresentCoastBuffer(segs: state.dataset.globeSegs128)
        let (b64, c64) = buildPresentCoastBuffer(segs: state.dataset.globeSegs64)
        globeCoast128VB = b128; globeCoast128Count = c128
        globeCoast64VB = b64; globeCoast64Count = c64
        if let cmd = commandQueue.makeCommandBuffer(),
           let blit = cmd.makeBlitCommandEncoder() {
            func moveOpt(_ buf: inout MTLBuffer?) {
                guard let src = buf, src.length > 0,
                      let dst = device.makeBuffer(length: src.length, options: .storageModePrivate) else { return }
                blit.copy(from: src, sourceOffset: 0, to: dst, destinationOffset: 0, size: src.length)
                buf = dst
            }
            moveOpt(&globeCoast128VB)
            moveOpt(&globeCoast64VB)
            blit.endEncoding()
            cmd.commit()
        }
        state.dataset.releasePresentGlobeSources()
    }

    private func syncDriftFrames(t: Double) {
        let a = max(0, min(state.dataset.maxT, Int(floor(t))))
        let b = min(state.dataset.maxT, a + 1)
        let W = state.dataset.driftW, H = state.dataset.driftH
        var changed = false
        if a != driftTexAIdx {
            let bytes = state.dataset.driftTerrainRGBA(frame: a)
            driftTexA.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: bytes, bytesPerRow: W * 4)
            driftTexAIdx = a
            changed = true
        }
        if b != driftTexBIdx {
            let bytes = state.dataset.driftTerrainRGBA(frame: b)
            driftTexB.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: bytes, bytesPerRow: W * 4)
            driftTexBIdx = b
            changed = true
        }
        if changed {
            // Asynchronous 3-frame lookahead keeps 320 Ma -> 0 Ma playback 100% L1-cached within 3.5 MB RAM!
            state.dataset.prefetchDriftFrames([max(0, a - 1), max(0, a - 2), min(state.dataset.maxT, b + 1)])
        }
        // Only rebuild rectilinear vector coastlines when Stepped mode is actually visible!
        if renderedStyleWeights.x > 0.005 {
            let w = min(1.0, t / 2.0)
            let o = max(0, min(state.dataset.maxT, Int(t.rounded())))
            let lim: UInt8 = w < 0.5 ? 200 : 64
            let key = o * 4 + (w < 0.5 ? 2 : 1)
            if key != driftOutlineKey {
                rebuildDriftCoastline(frame: o, threshold: lim)
                driftOutlineKey = key
            }
        }
    }

    private func rebuildDriftCoastline(frame idx: Int, threshold lim: UInt8) {
        // Read raw exact stepped mask directly from RGBA R-channel (zero 10 MB frameCache duplication!)
        let rgba = state.dataset.driftTerrainRGBA(frame: idx)
        let W = state.dataset.driftW, H = state.dataset.driftH
        if driftCoastVB == nil {
            driftCoastVB = device.makeBuffer(length: W * H * 4 * MemoryLayout<LineVertexGPU>.stride, options: .storageModeShared)
        }
        guard let coastBuf = driftCoastVB else { driftCoastVertexCount = 0; return }
        let ptr = coastBuf.contents().bindMemory(to: LineVertexGPU.self, capacity: W * H * 4)
        var n = 0
        let R: Float = 1.0015
        for y in 0..<H {
            let cy = driftLatCos[y] * R, sy = driftLatSin[y] * R
            let cy1 = driftLatCos[y + 1] * R, sy1 = driftLatSin[y + 1] * R
            let row = y * W
            let upRow = (y - 1) * W
            for x in 0..<W {
                let v = rgba[(row + x) * 4] >= lim
                if y > 0 && v != (rgba[(upRow + x) * 4] >= lim) {
                    ptr[n] = LineVertexGPU(position: SIMD3<Float>(cy * driftLonSin[x],     sy, cy * driftLonCos[x]));     n += 1
                    ptr[n] = LineVertexGPU(position: SIMD3<Float>(cy * driftLonSin[x + 1], sy, cy * driftLonCos[x + 1])); n += 1
                }
                let xl = (x + W - 1) % W
                if v != (rgba[(row + xl) * 4] >= lim) {
                    let slx = driftLonSin[x], clx = driftLonCos[x]
                    ptr[n] = LineVertexGPU(position: SIMD3<Float>(cy  * slx, sy,  cy  * clx)); n += 1
                    ptr[n] = LineVertexGPU(position: SIMD3<Float>(cy1 * slx, sy1, cy1 * clx)); n += 1
                }
            }
        }
        driftCoastVertexCount = n
    }

    func rebuildPlantedTracks() {
        guard !state.plantedCapitals.isEmpty else { trackVB = nil; trackVertexCount = 0; return }
        var pts: [LineVertexGPU] = []
        let cmax = state.dataset.capMaxT
        pts.reserveCapacity(state.plantedCapitals.count * cmax * 2)
        for idx in state.plantedCapitals {
            for t in 0..<cmax {
                let a = state.dataset.capitalLatLon(index: idx, at: Double(t))
                let b = state.dataset.capitalLatLon(index: idx, at: Double(t + 1))
                pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: a.lon, latDeg: a.lat, radius: 1.0028)))
                pts.append(LineVertexGPU(position: sphericalXYZ(lonDeg: b.lon, latDeg: b.lat, radius: 1.0028)))
            }
        }
        trackVertexCount = pts.count
        trackVB = device.makeBuffer(bytes: pts, length: max(16, pts.count * MemoryLayout<LineVertexGPU>.stride), options: .storageModeShared)
        markDirty()
    }

    private func syncCapitalBuffers(t: Double) {
        let caps = state.dataset.capitals
        let needsPos = (dotCacheMode != state.mode) || (abs(t - dotCacheT) > 1e-4)
        let ptr = dotVB.contents().bindMemory(to: DotVertexGPU.self, capacity: caps.count)
        let hov = state.hoveredCapital ?? -1
        for i in 0..<caps.count {
            if needsPos {
                let ll = state.dataset.capitalLatLon(index: i, at: t)
                dotPositionsCache[i] = sphericalXYZ(lonDeg: ll.lon, latDeg: ll.lat, radius: 1.004)
            }
            ptr[i] = DotVertexGPU(position: dotPositionsCache[i], scale: (i == hov) ? 1.55 : 1.0)
        }
        if needsPos { dotCacheMode = state.mode; dotCacheT = t }

        if state.mode == .drift && !state.plantedCapitals.isEmpty {
            let fptr = flagVB.contents().bindMemory(to: FlagInstanceGPU.self, capacity: caps.count)
            let cols = 16, fw: Float = 48.0 / 768.0, fh: Float = 36.0 / 468.0
            for (k, i) in state.plantedCapitals.enumerated() {
                fptr[k] = FlagInstanceGPU(position: dotPositionsCache[i], scale: (i == hov) ? 1.24 : 1.0,
                                          uvOrigin: SIMD2<Float>(Float(i % cols) * fw, Float(i / cols) * fh),
                                          uvSize: SIMD2<Float>(fw, fh))
            }
        }
    }

    private func modelMatrix() -> simd_float4x4 {
        rotationX(Float(latDeg * .pi / 180.0)) * rotationY(Float(-lonDeg * .pi / 180.0))
    }

    private func viewProjMatrix(aspect: Float, offsetNDC: Float) -> simd_float4x4 {
        var proj = perspectiveRH(fovY: fovYRad, aspect: aspect, near: 0.08, far: 260.0)
        // Asymmetric frustum horizontal shift in NDC (columns[2].x is negated because z_clip = -z_eye)
        proj.columns.2.x = -offsetNDC
        let view = translationMatrix(SIMD3<Float>(0, 0, Float(-dist)))
        return proj * view
    }

    func pickCapital(at viewPt: CGPoint, in viewSize: CGSize) -> Int? {
        guard state.showCapitals, state.isVerifiedPlateRange, state.cosmicScale < 0.08, viewSize.width > 0, viewSize.height > 0 else { return nil }
        let aspect = Float(viewSize.width / viewSize.height)
        let model = modelMatrix()
        let vp = viewProjMatrix(aspect: aspect, offsetNDC: currentOffsetNDC)
        let cam = SIMD3<Float>(0, 0, Float(dist))
        let mx = Float(viewPt.x), my = Float(viewPt.y)
        let w = Float(viewSize.width), h = Float(viewSize.height)
        let fh: Float = 42.0, fw: Float = fh * 64.0 / 72.0

        var best: Int? = nil
        var bestDistSq: Float = 14.0 * 14.0
        let plantedSet = Set(state.plantedCapitals)

        for i in 0..<dotPositionsCache.count {
            let lp = dotPositionsCache[i]
            let wp = (model * SIMD4<Float>(lp, 1.0)).xyz
            let n = simd_normalize((model * SIMD4<Float>(simd_normalize(lp), 0.0)).xyz)
            let toCam = simd_normalize(cam - wp)
            if simd_dot(n, toCam) < 0.08 { continue }

            let clip = vp * SIMD4<Float>(wp, 1.0)
            guard clip.w > 0 else { continue }
            let ndc = clip.xyz / clip.w
            let sx = (ndc.x * 0.5 + 0.5) * w
            let sy = (0.5 - ndc.y * 0.5) * h

            var d2 = (sx - mx) * (sx - mx) + (sy - my) * (sy - my)
            if state.mode == .drift && plantedSet.contains(i) {
                if mx >= sx - 6 && mx <= sx + fw && my >= sy - fh - 4 && my <= sy + 6 { d2 = min(d2, 4.0) }
            }
            if d2 < bestDistSq { bestDistSq = d2; best = i }
        }
        return best
    }

    func surfaceCoord(at viewPt: CGPoint, in viewSize: CGSize) -> (lat: Double, lon: Double, cx: Int, cy: Int)? {
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }
        let aspect = Float(viewSize.width / viewSize.height)
        let ndcX = Float(viewPt.x / viewSize.width) * 2.0 - 1.0 - currentOffsetNDC
        let ndcY = 1.0 - Float(viewPt.y / viewSize.height) * 2.0
        let tanHalf = tan(fovYRad * 0.5)
        let rd = simd_normalize(SIMD3<Float>(ndcX * aspect * tanHalf, ndcY * tanHalf, -1.0))
        let ro = SIMD3<Float>(0, 0, Float(dist))

        let b = simd_dot(ro, rd), c = simd_dot(ro, ro) - 1.0
        let disc = b * b - c
        guard disc >= 0 else { return nil }
        let t = -b - sqrt(disc)
        guard t > 0 else { return nil }
        let wp = ro + rd * t
        let lp = simd_normalize((modelMatrix().transpose * SIMD4<Float>(wp, 0.0)).xyz)
        let lat = Double(asin(max(-1.0, min(1.0, lp.y)))) * 180.0 / .pi
        let lon = Double(atan2(lp.x, lp.z)) * 180.0 / .pi
        let cx = max(0, min(state.dataset.globeW - 1, Int((lon + 180.0) / 360.0 * Double(state.dataset.globeW))))
        let cy = max(0, min(state.dataset.globeH - 1, Int((90.0 - lat) / 180.0 * Double(state.dataset.globeH))))
        return (lat, lon, cx, cy)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let scale = max(1.0, backingScale(for: view))
        let wPt = size.width / scale, hPt = size.height / scale
        let totalInset = (state.mode == .drift) ? (state.layoutLeftInset + state.layoutRightInset) : 0.0
        let openW = max(240.0, wPt - totalInset)
        let effectiveAspect = Double(min(openW, wPt) / max(1.0, hPt))
        fitDist = 1.28 / sin(15.0 * .pi / 180.0) / min(1.0, effectiveAspect)
        dist = max(1.35, min(fitDist * 1.45, fitDist * zoomRatio))
        #if os(iOS)
        if state.hoveredCapital != nil { state.hoveredCapital = nil }
        #endif
        markDirty()
    }

    func draw(in view: MTKView) {
        guard !isAppInBackground else { return }
        let now = CACurrentMediaTime()
        let rawDt = min(0.0333, max(0.0005, now - lastFrameTime))
        lastFrameTime = now
        if rawDt > 0.028 {
            smoothedDt = rawDt
        } else {
            smoothedDt += (rawDt - smoothedDt) * 0.22
        }

        #if os(macOS)
        let eff = view.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        isDarkAppearance = (eff == .darkAqua)
        #else
        isDarkAppearance = (view.traitCollection.userInterfaceStyle == .dark)
        #endif

        let reduceMotion = PlatformMotion.reduceMotion
        // Gimbal-smoothed dt during automated playback eliminates micro-judder from compositor variance!
        let dt = (isDragging || reduceMotion) ? rawDt : smoothedDt
        if !reduceMotion {
            animTime += dt
            if state.cloudPreset != .off { cloudTime += dt * 0.85 }
        }

        // Smooth optical horizontal centering
        let desiredOff = targetOffsetNDC(viewWidthPt: view.bounds.width)
        currentOffsetNDC += (desiredOff - currentOffsetNDC) * Float(min(1.0, dt * 9.0))

        // Smooth 3-way Continent Style morphing (stepped <-> curved <-> 3D relief)
        let targetStyleW: SIMD3<Float> = {
            switch state.continentStyle {
            case .stepped: return SIMD3(1, 0, 0)
            case .curved:  return SIMD3(0, 1, 0)
            case .relief:  return SIMD3(0, 0, 1)
            }
        }()
        if reduceMotion {
            renderedStyleWeights = targetStyleW
        } else {
            renderedStyleWeights += (targetStyleW - renderedStyleWeights) * Float(min(1.0, dt * 7.5))
            if simd_length(targetStyleW - renderedStyleWeights) < 0.002 {
                renderedStyleWeights = targetStyleW
            }
        }

        // Smooth real-time Future Climate Scenario, Near-Future Playback Morph, OR Human Lineage LGM Paleocoastlines!
        let targetClim: SIMD4<Float> = {
            guard state.mode == .drift && liveCosmicScale < 0.35 && abs(liveCosmicTimeGa) < 0.01 else { return .zero }
            if state.rightPanelTab == .lineage && state.lineageSyncIceAgeCoast {
                return HumanLineageCatalog.paleoClimateParams(forKya: liveLineageTimeKya)
            }
            if state.futureScenario != .present {
                return state.futureScenario.gpuParams
            }
            if liveCosmicTimeGa > 0.00025 && liveCosmicTimeGa < 0.0063 {
                return CosmicCatalog.futurePlaybackClimateParams(at: liveCosmicTimeGa)
            }
            return .zero
        }()
        if reduceMotion {
            renderedClimateParams = targetClim
        } else {
            renderedClimateParams += (targetClim - renderedClimateParams) * Float(min(1.0, dt * 3.6))
            if simd_length(targetClim - renderedClimateParams) < 0.002 {
                renderedClimateParams = targetClim
            }
        }

        var forceUISync = false

        // Smooth fade-in/out & playback progression for Human Lineage Phylogeography
        let lineageActiveNow = (state.mode == .drift && state.rightPanelTab == .lineage && liveCosmicScale < 0.25 && abs(liveCosmicTimeGa) < 0.01)
        let targetLinAlpha: Float = lineageActiveNow ? 1.0 : 0.0
        if reduceMotion {
            renderedLineageAlpha = targetLinAlpha
        } else {
            renderedLineageAlpha += (targetLinAlpha - renderedLineageAlpha) * Float(min(1.0, dt * 6.5))
            if abs(targetLinAlpha - renderedLineageAlpha) < 0.003 { renderedLineageAlpha = targetLinAlpha }
        }
        if lineageActiveNow && state.lineagePlaying {
            activeLineageTimeFlight = nil
            let kya = liveLineageTimeKya
            let tFast = max(0.0, min(1.0, (kya - 70.0) / 45.0))
            let sFast = tFast * tFast * (3.0 - 2.0 * tFast)
            let tMid = max(0.0, min(1.0, (kya - 22.0) / 22.0))
            let sMid = tMid * tMid * (3.0 - 2.0 * tMid)
            let rateKyaPerSec: Double = 4.2 + 1.5 * sMid + 22.0 * sFast
            let nextKya = kya - rateKyaPerSec * state.speed * dt
            if nextKya <= 0.0 {
                liveLineageTimeKya = 0.0
                state.lineagePlaying = false
                forceUISync = true
            } else {
                liveLineageTimeKya = nextKya
            }
        } else if var ltf = activeLineageTimeFlight {
            ltf.elapsed += dt
            let u = max(0.0, min(1.0, ltf.elapsed / max(1e-4, ltf.duration)))
            // Quintic C² smootherstep matching the globe flight envelope identically!
            let s = u * u * u * (u * (6.0 * u - 15.0) + 10.0)
            liveLineageTimeKya = ltf.startKya + (ltf.endKya - ltf.startKya) * s
            if u >= 1.0 {
                liveLineageTimeKya = ltf.endKya
                activeLineageTimeFlight = nil
                forceUISync = true
            } else {
                activeLineageTimeFlight = ltf
            }
        }

        // Smooth cosmic scale animation (tier jump / return to Earth)
        if let ts = targetCosmicScale {
            let diff = ts - liveCosmicScale
            if abs(diff) < 0.004 || reduceMotion {
                liveCosmicScale = ts
                if state.cosmicGenesisLinked && ts > 0.001 {
                    liveCosmicTimeGa = CosmicScaleCatalog.genesisTimeGa(forScale: ts)
                }
                targetCosmicScale = nil
                forceUISync = true
                if ts <= 0.001 {
                    zoomRatio = 1.0
                    if !state.cosmicLabels.isEmpty { state.cosmicLabels = [] }
                }
            } else {
                liveCosmicScale += diff * min(1.0, dt * 5.8)
                if state.cosmicGenesisLinked && liveCosmicScale > 0.001 {
                    liveCosmicTimeGa = CosmicScaleCatalog.genesisTimeGa(forScale: liveCosmicScale)
                }
            }
        }

        // Smooth C1 ramp helper for zero-jerk velocity transitions across all 18.8 Ga!
        func sRamp(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
            let t = max(0.0, min(1.0, (x - e0) / max(1e-6, e1 - e0)))
            return t * t * (3.0 - 2.0 * t)
        }

        // =====================================================================
        // UNIFIED 5-PHASE AUTO-PLAY: Big Bang (-13.80 Ga) -> Present -> Future -> End (+5.0 Ga)
        // Phase 1: Cosmic Scale Descent (s: 8.0 -> 0.0, Time: -13.80 Ga -> -4.40 Ga)
        // Phase 2: Full-Size Earth Deep-Time Evolution (s = 0.0, -4.40 Ga -> -0.320 Ga)
        // Phase 3: Verified PALEOMAP Continental Drift (s = 0.0, 320 Ma -> 0 Ma)
        // Phase 4: Near-Future Warming (+66 m) -> Next Ice Age (-130 m) Cycle
        // Phase 5: Final Supercontinent -> Ocean Evaporation -> +5.0 Ga Red Giant End
        // =====================================================================
        if state.mode == .drift && state.cosmicJourney != .none {
            let s = liveCosmicScale
            // C1-smooth playback velocity curve across s = 8.0 -> 0.0 (zero step-function speed jerks!)
            let slowTop = sRamp(6.4, 7.6, s)         // 0.30 near Big Bang / CMB
            let slowBottom = 1.0 - sRamp(1.2, 2.8, s) // 0.35 through Solar System / Earth-Moon focus swing
            let pace: Double = 0.42 - 0.12 * slowTop - 0.07 * slowBottom
            if state.cosmicJourney == .descentToEarth {
                let nextS = s - pace * state.speed * dt
                if nextS <= 0.0 {
                    // Land smoothly on full-size Hadean Earth (-4.40 Ga) and flow seamlessly into Phase 2!
                    liveCosmicScale = 0.0
                    liveCosmicTimeGa = -4.40
                    state.cosmicJourney = .none
                    if !state.cosmicLabels.isEmpty { state.cosmicLabels = [] }
                    if state.rightPanelTab == .astronomy {
                        withAnimation(.easeInOut(duration: 0.28)) { state.rightPanelTab = .timeline }
                    }
                    state.playing = true
                    forceUISync = true
                } else {
                    let prevTier = CosmicScaleCatalog.activeTierIndex(forScale: s)
                    let nextTier = CosmicScaleCatalog.activeTierIndex(forScale: nextS)
                    liveCosmicScale = nextS
                    if state.cosmicGenesisLinked {
                        liveCosmicTimeGa = CosmicScaleCatalog.descentTimeGa(forScale: nextS)
                    }
                    if prevTier != nextTier { forceUISync = true }
                    // Ease zoomRatio smoothly from 1.45 -> 1.0 over s = 0.65 -> 0.0 so Phase 1->2 has zero velocity hitch!
                    let smoothSpace = sRamp(0.0, 0.65, nextS)
                    zoomRatio = 1.0 + 0.45 * smoothSpace
                    if !isDragging && !reduceMotion {
                        // Matches Phase 2 spin rate (4.6 deg/s) seamlessly across s = 0.0!
                        lonDeg += dt * 4.6
                        latDeg += (24.0 - latDeg) * min(1.0, dt * 1.1)
                    }
                }
            } else if state.cosmicJourney == .rewindToBigBang {
                let nextS = s + pace * state.speed * dt
                if nextS >= CosmicScaleCatalog.maxScale {
                    liveCosmicScale = CosmicScaleCatalog.maxScale
                    if state.cosmicGenesisLinked { liveCosmicTimeGa = -13.80 }
                    state.cosmicJourney = .none
                    forceUISync = true
                } else {
                    let prevTier = CosmicScaleCatalog.activeTierIndex(forScale: s)
                    let nextTier = CosmicScaleCatalog.activeTierIndex(forScale: nextS)
                    liveCosmicScale = nextS
                    if state.cosmicGenesisLinked {
                        liveCosmicTimeGa = CosmicScaleCatalog.genesisTimeGa(forScale: nextS)
                    }
                    if prevTier != nextTier { forceUISync = true }
                    let smoothSpace = sRamp(0.0, 0.65, nextS)
                    zoomRatio = 1.0 + 0.45 * smoothSpace
                    if !isDragging && !reduceMotion {
                        lonDeg -= dt * 4.2
                        latDeg += (24.0 - latDeg) * min(1.0, dt * 1.1)
                    }
                }
            }
        }

        // Advance Cinema-Grade C² Spherical Great-Circle Flight (phase-locked rotation + parabolic orbital altitude!)
        let prevSpherePos = Self.sphereUnitVec(lonDeg: lonDeg, latDeg: latDeg)
        let prevZoomRatio = zoomRatio
        var isFlightActive = false
        if var fl = activeFlight, !isDragging {
            isFlightActive = true
            fl.elapsed += dt
            let u = max(0.0, min(1.0, fl.elapsed / max(1e-4, fl.duration)))
            // Quintic C² smootherstep: zero takeoff jerk & feather-soft zero-jerk landing!
            let s = u * u * u * (u * (6.0 * u - 15.0) + 10.0)
            let oneMinusU = 1.0 - u
            let carryWeight = u * oneMinusU * oneMinusU * oneMinusU * fl.duration

            let baseVec = Self.slerpUnit(fl.vStart, fl.vEnd, t: s)
            let nextVec = simd_normalize(baseVec + fl.carryTangent * carryWeight)
            let ll = Self.lonLatFromUnit(nextVec)
            lonDeg = ll.lon
            latDeg = ll.lat

            if liveCosmicScale <= 0.02 {
                let zBase = fl.zoomStart + (fl.zoomEnd - fl.zoomStart) * s
                let zLift = fl.zoomArcLift * pow(sin(.pi * u), 1.6)
                let zCarry = fl.zoomCarryVel * carryWeight
                zoomRatio = max(0.45, min(1.38, zBase + zLift + zCarry))
            }

            if u >= 1.0 {
                let endLL = Self.lonLatFromUnit(fl.vEnd)
                lonDeg = endLL.lon
                latDeg = endLL.lat
                if liveCosmicScale <= 0.02 { zoomRatio = fl.zoomEnd }
                activeFlight = nil
                currentSphereVel = .zero
                currentZoomVel = 0.0
            } else {
                activeFlight = fl
                let rawVel = (nextVec - prevSpherePos) / max(1e-4, dt)
                currentSphereVel = rawVel - nextVec * simd_dot(rawVel, nextVec)
                currentZoomVel = (zoomRatio - prevZoomRatio) / max(1e-4, dt)
            }
        } else {
            currentSphereVel = .zero
            currentZoomVel = 0.0
        }

        // Adjust fit distance smoothly when panels open/close or iPhone/Foldable rotates/folds!
        let desiredFit: Double
        if view.bounds.width > 1.0 && view.bounds.height > 1.0 {
            let wPt = view.bounds.width, hPt = view.bounds.height
            let totalInset = (state.mode == .drift) ? (state.layoutLeftInset + state.layoutRightInset) : 0.0
            let openW = max(240.0, wPt - totalInset)
            desiredFit = 1.28 / sin(15.0 * .pi / 180.0) / min(1.0, Double(openW / hPt))
            fitDist += (desiredFit - fitDist) * min(1.0, dt * 8.0)
        } else {
            desiredFit = fitDist
        }
        if !isFlightActive {
            if let zr = targetZoomRatio, liveCosmicScale <= 0.02 {
                zoomRatio += (zr - zoomRatio) * min(1.0, dt * 6.0)
                if abs(zr - zoomRatio) < 0.004 {
                    zoomRatio = zr
                    targetZoomRatio = nil
                }
            } else if state.mode == .drift && liveCosmicScale > 0.02 && state.cosmicJourney == .none {
                let targetZR = 1.0 + 0.45 * sRamp(0.0, 0.65, liveCosmicScale)
                zoomRatio += (targetZR - zoomRatio) * min(1.0, dt * 6.0)
            } else if state.mode == .drift && state.playing && zoomRatio > 1.02 {
                zoomRatio += (1.0 - zoomRatio) * min(1.0, dt * 3.8)
            }
        }
        dist = max(1.35, min(fitDist * 1.45, fitDist * zoomRatio))

        // Phase 2..5: Full-size Earth forward playback (-4.40 Ga -> Pangaea -> Present -> Near-Future -> +5.0 Ga End!)
        if state.mode == .drift && state.playing && state.cosmicJourney == .none && liveCosmicScale <= 0.01 {
            if liveCosmicTimeGa < -0.3205 {
                let ga = liveCosmicTimeGa
                // C1-smooth variable cadence slowing gracefully during Hadean, Snowball 1 & 2, and Pangaea entry
                var rateGaPerSec = 0.50
                rateGaPerSec -= 0.26 * (1.0 - sRamp(-4.05, -3.55, ga))                       // Hadean cooling
                rateGaPerSec -= 0.30 * (sRamp(-2.65, -2.42, ga) * (1.0 - sRamp(-2.18, -1.92, ga))) // 1st Snowball
                rateGaPerSec -= 0.32 * (sRamp(-0.96, -0.76, ga) * (1.0 - sRamp(-0.56, -0.44, ga))) // 2nd Snowball
                rateGaPerSec -= 0.45 * sRamp(-0.56, -0.32, ga)                               // Silky deceleration into 320 Ma
                rateGaPerSec = max(0.035, rateGaPerSec)
                let nextGa = ga + rateGaPerSec * state.speed * dt
                if nextGa >= -0.320 {
                    liveCosmicTimeGa = -0.320
                    liveTimeMa = GeoCatalog.maxT
                    forceUISync = true
                } else {
                    liveCosmicTimeGa = nextGa
                }
            } else if liveCosmicTimeGa >= -0.3205 && liveCosmicTimeGa <= 0.0001 {
                // Phase 3: Verified 1-Ma-resolution PALEOMAP Continental Drift (320 Ma -> 0 Ma) -> flows seamlessly into Phase 4 Future!
                let entryBoost = 9.0 * sRamp(288.0, 320.0, liveTimeMa) // Smoothly matches Phase 2 exit velocity
                let nextT = liveTimeMa - (15.0 + entryBoost) * state.speed * dt
                if nextT <= 0.0 {
                    liveTimeMa = 0.0
                    liveCosmicTimeGa = 0.00026
                    forceUISync = true
                } else {
                    liveTimeMa = nextT
                    liveCosmicTimeGa = -nextT / 1000.0
                }
            } else if liveCosmicTimeGa < 0.0062 {
                // Phase 4: Near-Future Global Warming (+66 m Ice-Free) -> Next Milankovitch Ice Age (-130 m) Terrain Cycle (~11 sec)
                liveTimeMa = 0.0
                let nextGa = liveCosmicTimeGa + 0.00054 * state.speed * dt
                if nextGa >= 0.0062 {
                    liveCosmicTimeGa = 0.0062
                    forceUISync = true
                } else {
                    liveCosmicTimeGa = nextGa
                }
            } else {
                // Phase 5: Deep Future Final Supercontinent -> Ocean Evaporation (+1 Ga) -> Red Giant Engulfment & Earth's End (+5.0 Ga)!
                liveTimeMa = 0.0
                let ga = liveCosmicTimeGa
                // C1-smooth variable rate ramping smoothly from Near-Future (0.035) -> Supercontinent (0.13) -> Evaporation (0.29) -> Red Giant (0.37)
                let rateGaPerSec = 0.035
                    + 0.095 * sRamp(0.0062, 0.14, ga)
                    + 0.16 * sRamp(0.35, 0.85, ga)
                    + 0.16 * sRamp(1.40, 2.05, ga)
                    - 0.08 * sRamp(3.10, 3.70, ga)
                let nextGa = ga + rateGaPerSec * state.speed * dt
                if nextGa >= CosmicCatalog.maxGa {
                    liveCosmicTimeGa = CosmicCatalog.maxGa
                    state.playing = false
                    forceUISync = true
                } else {
                    liveCosmicTimeGa = nextGa
                }
            }
        }

        // Full native 60/120 Hz push for featherlight leaf Liquid-Glass playheads, droplets & accordion morphing!
        let accordionAnimating = pushLivePlayheadClock(dt: dt, reduceMotion: reduceMotion)

        // Throttled ~12 Hz UI sync for heavy text/badge SwiftUI panels so GPU stays locked 60/120 FPS!
        pushLiveToState(force: forceUISync, now: now)

        // Detect direct era click-jumps (|ΔGa| > 0.16) and run a silky 0.52s cross-phase morph instead of snapping!
        if state.mode == .drift {
            let gaNow = liveCosmicTimeGa
            if !reduceMotion && liveCosmicScale < 0.35 && abs(gaNow - lastObservedGa) > 0.16 {
                let prevB = CosmicCatalog.phaseBlend(at: lastObservedGa)
                let nextB = CosmicCatalog.phaseBlend(at: gaNow)
                let prevDom = (prevB.moodBlend >= 0.5) ? prevB.moodB : prevB.moodA
                let nextDom = (nextB.moodBlend >= 0.5) ? nextB.moodB : nextB.moodA
                if prevDom != nextDom || abs(prevB.snowWeight - nextB.snowWeight) > 0.25 {
                    jumpFromMood = prevDom
                    jumpFromSnow = prevB.snowWeight
                    jumpFromVerified = prevB.verifiedWeight
                    jumpBlendProgress = 0.0
                }
            }
            lastObservedGa = gaNow
            if jumpBlendProgress < 1.0 {
                jumpBlendProgress = reduceMotion ? 1.0 : min(1.0, jumpBlendProgress + Float(dt) / 0.52)
            }
        } else {
            jumpBlendProgress = 1.0
        }

        if !isFlightActive && !isDragging {
            if abs(velLon) > 0.002 || abs(velLat) > 0.002 {
                lonDeg += velLon
                latDeg = max(-89.5, min(89.5, latDeg + velLat))
                let damp = pow(0.92, dt * 60.0)
                velLon *= damp; velLat *= damp
            } else {
                velLon = 0; velLat = 0
            }
            let inSpace = (state.mode == .drift && liveCosmicScale > 0.25)
            let liveVerified = (state.mode == .globe) || (liveCosmicScale < 0.36 && liveCosmicTimeGa >= -0.3205 && liveCosmicTimeGa <= 0.00025)
            let futureShowcaseSpin = (state.mode == .drift && state.playing && liveCosmicTimeGa > 0.00025 && !reduceMotion)
            let cosmicSlowSpin = (state.mode == .drift && (!liveVerified || inSpace) && !reduceMotion)
            if ((state.autoRotate && state.hoveredCapital == nil && abs(velLon) < 0.02) || cosmicSlowSpin || futureShowcaseSpin) && !reduceMotion && state.cosmicJourney == .none {
                lonDeg += dt * (inSpace ? 3.2 : (futureShowcaseSpin ? 5.6 : (cosmicSlowSpin ? 4.6 : 7.2)))
            }
        }

        // Compute lightweight signature for isolated 60/120 Hz leaf overlay labels (0 Hz when static, pixel-locked native Hz when moving!)
        let cosmicLabelsVisible = (state.mode == .drift && liveCosmicScale > 0.25 && state.showCosmicLabels)
        var h = Hasher()
        h.combine(Int((lonDeg * 60.0).rounded()))
        h.combine(Int((latDeg * 60.0).rounded()))
        h.combine(Int((dist * 240.0).rounded()))
        h.combine(Int((currentOffsetNDC * 400.0).rounded()))
        h.combine(Int((liveCosmicScale * 400.0).rounded()))
        h.combine(Int((liveCosmicTimeGa * 200.0).rounded()))
        h.combine(Int((liveLineageTimeKya * 8.0).rounded()))
        if cosmicLabelsVisible {
            // Track moving 3D planets, moons & galactic rotation pixel-tight at full native display Hz!
            h.combine(Int((animTime * 60.0).rounded()))
        }
        h.combine(state.mode)
        h.combine(state.rightPanelTab)
        h.combine(state.futureScenario)
        h.combine(state.selectedFutureCityId)
        h.combine(state.lineageViewMode)
        h.combine(state.lineageFilter)
        h.combine(state.lineageShowAhnY)
        h.combine(state.lineageShowAhnMt)
        h.combine(state.lineageShowLeeMt)
        h.combine(state.selectedLineageNodeId)
        h.combine(state.showCosmicLabels)
        h.combine(state.showCosmicTimeline)
        h.combine(Int(state.layoutLeftInset))
        h.combine(Int(state.layoutRightInset))
        h.combine(state.lang)
        h.combine(Int(view.bounds.width))
        h.combine(Int(view.bounds.height))
        let labelSig = h.finalize()
        let needLabels = (labelSig != lastLabelSignature)

        guard view.bounds.width > 1.0, view.bounds.height > 1.0,
              let drawable = view.currentDrawable else { return }

        // Triple-buffered GPU pacing: avoids queuing >3 frames ahead on compact/older GPUs while preserving 120 Hz fluidity!
        guard inFlightSemaphore.wait(timeout: .now() + 0.04) == .success else { return }
        guard let cmd = commandQueue.makeCommandBuffer() else {
            inFlightSemaphore.signal()
            return
        }
        let sem = inFlightSemaphore
        cmd.addCompletedHandler { _ in sem.signal() }

        // Always match memoryless 4x MSAA dimensions directly to the actual drawable.texture pixels
        // (never view.drawableSize!) so rapid iOS rotation & Foldable fold/unfold can NEVER trigger
        // a Metal resolveTexture dimension mismatch crash!
        let texW = drawable.texture.width
        let texH = drawable.texture.height
        guard texW > 0, texH > 0 else {
            cmd.commit()
            return
        }
        let size = CGSize(width: CGFloat(texW), height: CGFloat(texH))

        let rpd: MTLRenderPassDescriptor
        if usesMemorylessMSAA,
           let (msaaColor, msaaDepth) = ensureMemorylessAttachments(width: texW, height: texH),
           msaaColor.width == texW, msaaColor.height == texH,
           msaaDepth.width == texW, msaaDepth.height == texH {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = msaaColor
            desc.colorAttachments[0].resolveTexture = drawable.texture
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .multisampleResolve
            desc.depthAttachment.texture = msaaDepth
            desc.depthAttachment.loadAction = .clear
            desc.depthAttachment.clearDepth = 1.0
            desc.depthAttachment.storeAction = .dontCare
            rpd = desc
        } else {
            guard let viewRPD = view.currentRenderPassDescriptor else {
                cmd.commit()
                return
            }
            rpd = viewRPD
        }

        let scale = Float(backingScale(for: view))
        let labels = encodeScene(commandBuffer: cmd,
                                 rpd: rpd,
                                 drawableSize: size,
                                 viewSizePt: view.bounds.size,
                                 scale: scale,
                                 offsetNDC: currentOffsetNDC,
                                 collectLabels: needLabels && cosmicLabelsVisible)
        cmd.present(drawable)
        cmd.commit()

        if needLabels {
            lastLabelPublishTime = now
            lastLabelSignature = labelSig
            if cosmicLabelsVisible {
                state.cosmicLabels = labels
            } else if !state.cosmicLabels.isEmpty {
                state.cosmicLabels = []
            }
            let showFutureCities = (state.mode == .drift && liveCosmicScale < 0.20 && abs(liveCosmicTimeGa) < 0.01)
                && (state.rightPanelTab == .future || state.futureScenario != .present)
            if showFutureCities {
                state.futureCityLabels = projectFutureCityLabels(viewSizePt: view.bounds.size, offsetNDC: currentOffsetNDC)
            } else if !state.futureCityLabels.isEmpty {
                state.futureCityLabels = []
            }
            if lineageActiveNow {
                state.lineageLabels = projectLineageLabels(viewSizePt: view.bounds.size, offsetNDC: currentOffsetNDC)
            } else if !state.lineageLabels.isEmpty {
                state.lineageLabels = []
            }
        }

        // Adaptive Smart Frame Rate Governor:
        // - Locked native 60/120 Hz during ANY motion, playback, flight, drag, zoom, morph, or space orbit
        // - 30 Hz gentle ambient cloud drift when completely stationary with clouds on (75% GPU cut!)
        // - 0 Hz (paused, 0% GPU!) when stationary with clouds off or Reduce Motion — wakes in 0 ms on any input!
        let inSpaceNow = (state.mode == .drift && liveCosmicScale > 0.05)
        let liveVerifiedNow = (state.mode == .globe) || (liveCosmicScale < 0.36 && liveCosmicTimeGa >= -0.3205 && liveCosmicTimeGa <= 0.00025)
        let ambientSpinNow = !reduceMotion && state.cosmicJourney == .none && (
            (state.autoRotate && state.hoveredCapital == nil && abs(velLon) < 0.02)
            || (state.mode == .drift && (!liveVerifiedNow || inSpaceNow))
            || (state.mode == .drift && state.playing && liveCosmicTimeGa > 0.00025)
        )
        let isActivelyMoving = isDragging
            || state.playing
            || state.cosmicJourney != .none
            || state.lineagePlaying
            || activeFlight != nil
            || activeLineageTimeFlight != nil
            || targetCosmicScale != nil
            || targetZoomRatio != nil
            || abs(velLon) > 0.002
            || abs(velLat) > 0.002
            || ambientSpinNow
            || inSpaceNow
            || lineageActiveNow
            || accordionAnimating
            || jumpBlendProgress < 1.0
            || abs(desiredOff - currentOffsetNDC) > 0.0005
            || abs(desiredFit - fitDist) > 0.005
            || simd_length(targetStyleW - renderedStyleWeights) > 0.002
            || simd_length(targetClim - renderedClimateParams) > 0.002
            || abs(targetLinAlpha - renderedLineageAlpha) > 0.003
            || dirty

        if isActivelyMoving {
            lastActiveTime = now
            if view.preferredFramesPerSecond != nativeMaxHz {
                view.preferredFramesPerSecond = nativeMaxHz
            }
            if view.isPaused { view.isPaused = false }
        } else if (now - lastActiveTime) > 0.35 {
            if state.cloudPreset != .off && !reduceMotion {
                if view.preferredFramesPerSecond != 30 {
                    view.preferredFramesPerSecond = 30
                }
            } else {
                view.isPaused = true
            }
        }
        dirty = false
    }

    // MARK: - Human Lineage 3D Geodesic Ribbon & Node Geometry Builder

    private func isLineageBranchEnabled(_ branch: LineageFamilyBranch?) -> Bool {
        guard let b = branch else { return true }
        switch b {
        case .sharedTrunk:   return state.lineageShowAhnY || state.lineageShowAhnMt || state.lineageShowLeeMt
        case .ahnPaternalY:  return state.lineageShowAhnY
        case .ahnMaternalMt: return state.lineageShowAhnMt
        case .leeMaternalMt: return state.lineageShowLeeMt
        }
    }

    private func routePassesFilter(_ route: LineageRoute) -> Bool {
        if route.isFamily {
            guard state.lineageViewMode != .globalOnly || route.familyBranch == .sharedTrunk else { return false }
            if route.familyBranch != .sharedTrunk && !isLineageBranchEnabled(route.familyBranch) { return false }
            switch state.lineageFilter {
            case .all, .archaic: return true
            case .paternalY:     return route.category == .paternalY || route.category == .sharedTrunk
            case .maternalMt:    return route.category == .maternalMt || route.category == .sharedTrunk
            }
        } else {
            guard state.lineageViewMode != .familyOnly else { return false }
            switch state.lineageFilter {
            case .all, .archaic: return true
            case .paternalY:     return route.category == .paternalY || route.category == .combinedGlobal
            case .maternalMt:    return route.category == .maternalMt || route.category == .combinedGlobal
            }
        }
    }

    private func nodePassesFilter(_ node: LineageNode) -> Bool {
        if node.isConvergenceStar {
            return state.lineageViewMode != .globalOnly && (state.lineageShowAhnY || state.lineageShowAhnMt || state.lineageShowLeeMt)
        }
        if node.isArchaic {
            if state.lineageViewMode == .familyOnly { return false }
            return state.lineageFilter == .all || state.lineageFilter == .archaic
        }
        if node.isFamily {
            guard state.lineageViewMode != .globalOnly || node.familyBranch == .sharedTrunk else { return false }
            if !isLineageBranchEnabled(node.familyBranch) { return false }
            switch state.lineageFilter {
            case .all:        return true
            case .archaic:    return node.prominent
            case .paternalY:  return node.category == .paternalY || node.category == .sharedTrunk
            case .maternalMt: return node.category == .maternalMt || node.category == .sharedTrunk
            }
        } else {
            guard state.lineageViewMode != .familyOnly else { return false }
            switch state.lineageFilter {
            case .all:        return true
            case .archaic:    return false
            case .paternalY:  return node.category == .paternalY || node.category == .combinedGlobal
            case .maternalMt: return node.category == .maternalMt || node.category == .combinedGlobal
            }
        }
    }

    private func hexToRGB(_ hex: UInt32) -> SIMD3<Float> {
        SIMD3<Float>(
            Float((hex >> 16) & 0xFF) / 255.0,
            Float((hex >> 8) & 0xFF) / 255.0,
            Float(hex & 0xFF) / 255.0
        )
    }

    func rebuildLineageGeometry() {
        lineageGeometryBuilt = true
        var ribbonVerts: [LineageRibbonVertexGPU] = []
        let viewMode = state.lineageViewMode
        let archaicFocus = (state.lineageFilter == .archaic)

        // Draw global routes first (underneath), then Ahn/Lee family routes on top so family arcs never get occluded!
        let orderedRoutes = HumanLineageCatalog.routes.sorted { (!$0.isFamily && $1.isFamily) }

        for route in orderedRoutes where routePassesFilter(route) {
            let wps = route.waypoints
            guard wps.count >= 2 else { continue }

            let isFamHighlight = route.isFamily && (viewMode != .globalOnly)
            let radius: Float = isFamHighlight ? 1.0145 : 1.0088
            let halfW: Float = {
                if isFamHighlight {
                    return (viewMode == .familyOnly) ? 0.0098 : 0.0086
                } else {
                    return (viewMode == .globalOnly) ? 0.0074 : 0.0046
                }
            }()
            let baseAlpha: Float = {
                if archaicFocus { return isFamHighlight ? 0.42 : 0.28 }
                if isFamHighlight { return 0.96 }
                return (viewMode == .globalOnly) ? 0.90 : 0.50
            }()
            let rgb = hexToRGB(route.colorHex)
            let col = SIMD4<Float>(rgb.x, rgb.y, rgb.z, baseAlpha)
            let flags: Float = (isFamHighlight ? 2.0 : 0.0) + (route.dashed ? 1.0 : 0.0)

            // Convert waypoints to 3D unit Cartesian coordinates first -> handles 180° antimeridian seamlessly!
            let ctrlPts: [SIMD3<Float>] = wps.map { sphericalXYZ(lonDeg: $0.lon, latDeg: $0.lat, radius: 1.0) }
            let ctrlAges: [Float] = wps.map { Float($0.ageKya) }

            // Sample smooth spherical Catmull-Rom spline
            var sampledPos: [SIMD3<Float>] = []
            var sampledAge: [Float] = []
            let subSteps = 16
            let n = ctrlPts.count
            for i in 0..<(n - 1) {
                let p0 = ctrlPts[max(0, i - 1)]
                let p1 = ctrlPts[i]
                let p2 = ctrlPts[i + 1]
                let p3 = ctrlPts[min(n - 1, i + 2)]
                let a1 = ctrlAges[i]
                let a2 = ctrlAges[i + 1]
                let stepCount = (i == n - 2) ? subSteps : (subSteps - 1)
                for s in 0...stepCount {
                    let t = Float(s) / Float(subSteps)
                    let t2 = t * t
                    let t3 = t2 * t
                    let raw = 0.5 * (
                        (2.0 * p1) +
                        (-p0 + p2) * t +
                        (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
                        (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
                    )
                    let unitP = (simd_length_squared(raw) > 1e-6) ? simd_normalize(raw) : p1
                    sampledPos.append(unitP)
                    sampledAge.append(a1 + (a2 - a1) * t)
                }
            }
            guard sampledPos.count >= 2 else { continue }

            // Compute cumulative arc length for clean uniform chevron & dash spacing
            var cumLen = [Float](repeating: 0, count: sampledPos.count)
            for i in 1..<sampledPos.count {
                cumLen[i] = cumLen[i - 1] + simd_length(sampledPos[i] - sampledPos[i - 1])
            }
            let totalLen = max(0.001, cumLen.last ?? 1.0)

            // Extrude tangent-space ribbon quads (6 verts per quad)
            var leftPts: [SIMD3<Float>] = []
            var rightPts: [SIMD3<Float>] = []
            leftPts.reserveCapacity(sampledPos.count)
            rightPts.reserveCapacity(sampledPos.count)
            for i in 0..<sampledPos.count {
                let p = sampledPos[i]
                let prev = sampledPos[max(0, i - 1)]
                let next = sampledPos[min(sampledPos.count - 1, i + 1)]
                let tanVec = next - prev
                let bRaw = simd_cross(p, tanVec)
                let binorm = (simd_length_squared(bRaw) > 1e-8) ? simd_normalize(bRaw) : SIMD3<Float>(0, 1, 0)
                let cPos = p * radius
                leftPts.append(cPos - binorm * halfW)
                rightPts.append(cPos + binorm * halfW)
            }

            for i in 0..<(sampledPos.count - 1) {
                let along0 = cumLen[i] / totalLen
                let along1 = cumLen[i + 1] / totalLen
                let v0L = LineageRibbonVertexGPU(position: leftPts[i],      color: col, uvProgress: SIMD4(-1, along0, sampledAge[i],     flags))
                let v0R = LineageRibbonVertexGPU(position: rightPts[i],     color: col, uvProgress: SIMD4( 1, along0, sampledAge[i],     flags))
                let v1L = LineageRibbonVertexGPU(position: leftPts[i + 1],  color: col, uvProgress: SIMD4(-1, along1, sampledAge[i + 1], flags))
                let v1R = LineageRibbonVertexGPU(position: rightPts[i + 1], color: col, uvProgress: SIMD4( 1, along1, sampledAge[i + 1], flags))
                ribbonVerts.append(contentsOf: [v0L, v0R, v1R, v0L, v1R, v1L])
            }
        }

        lineageRibbonVertexCount = ribbonVerts.count
        if !ribbonVerts.isEmpty {
            lineageRibbonVB = device.makeBuffer(bytes: ribbonVerts,
                                                length: ribbonVerts.count * MemoryLayout<LineageRibbonVertexGPU>.stride,
                                                options: .storageModeShared)
        } else {
            lineageRibbonVB = nil
        }

        // Build glowing 3D Node Beacons (delegated so selection clicks skip heavy ribbon spline rebuilds!)
        rebuildLineageNodesOnly()
    }

    /// Ultra-fast (< 0.01 ms) node highlight refresh on sequential node clicks — zero Catmull-Rom ribbon recomputation!
    func rebuildLineageNodesOnly() {
        let viewMode = state.lineageViewMode
        var nodeVerts: [LineageNodeVertexGPU] = []
        let orderedNodes = HumanLineageCatalog.nodes.sorted { a, b in
            if a.isConvergenceStar != b.isConvergenceStar { return !a.isConvergenceStar }
            if a.isFamily != b.isFamily { return !a.isFamily }
            return a.ageKya > b.ageKya
        }
        for node in orderedNodes where nodePassesFilter(node) {
            let isSel = (state.selectedLineageNodeId == node.id)
            let isFamHighlight = node.isFamily && (viewMode != .globalOnly)
            let r: Float = node.isConvergenceStar ? 1.018 : (isFamHighlight ? 1.016 : 1.011)
            let pos = sphericalXYZ(lonDeg: node.lon, latDeg: node.lat, radius: r)
            let rgb = hexToRGB(node.colorHex)
            let alpha: Float = (node.isConvergenceStar || isFamHighlight || node.isArchaic || viewMode == .globalOnly) ? 1.0 : 0.78
            let ptSize: Float = {
                if node.isConvergenceStar { return isSel ? 28.0 : 24.0 }
                if node.isArchaic { return isSel ? 20.0 : 16.0 }
                if isFamHighlight { return isSel ? 21.0 : (node.prominent ? 16.5 : 13.0) }
                return isSel ? 18.0 : 12.5
            }()
            let kind: Float = node.isConvergenceStar ? 2.0 : (node.isArchaic ? 3.0 : (isFamHighlight ? 1.0 : 0.0))
            nodeVerts.append(LineageNodeVertexGPU(
                position: pos,
                color: SIMD4<Float>(rgb.x, rgb.y, rgb.z, alpha),
                meta: SIMD4<Float>(ptSize, Float(node.ageKya), kind, isSel ? 1.0 : 0.0)
            ))
        }
        lineageNodeVertexCount = nodeVerts.count
        if !nodeVerts.isEmpty {
            lineageNodeVB = device.makeBuffer(bytes: nodeVerts,
                                              length: nodeVerts.count * MemoryLayout<LineageNodeVertexGPU>.stride,
                                              options: .storageModeShared)
        } else {
            lineageNodeVB = nil
        }
    }

    private func projectLineageLabels(viewSizePt: CGSize, offsetNDC: Float) -> [LineageScreenLabel] {
        guard viewSizePt.width > 120, viewSizePt.height > 120 else { return [] }
        let aspect = Float(viewSizePt.width / viewSizePt.height)
        let model = modelMatrix()
        let vp = viewProjMatrix(aspect: aspect, offsetNDC: offsetNDC)
        let cam = SIMD3<Float>(0, 0, Float(dist))
        let timeKya = liveLineageTimeKya
        let zoomTight = zoomRatio < 0.74

        // Prioritize Seoul Star, selected node, prominent family nodes, archaic nodes, then secondary nodes
        let prioritized = HumanLineageCatalog.nodes.filter { nodePassesFilter($0) }.sorted { a, b in
            let sa = (a.id == state.selectedLineageNodeId)
            let sb = (b.id == state.selectedLineageNodeId)
            if sa != sb { return sa }
            if a.isConvergenceStar != b.isConvergenceStar { return a.isConvergenceStar }
            if a.prominent != b.prominent { return a.prominent }
            if a.isFamily != b.isFamily { return a.isFamily }
            return a.ageKya < b.ageKya
        }

        var out: [LineageScreenLabel] = []
        var occupied: [CGRect] = []
        let minX: CGFloat = max(16.0, state.layoutLeftInset + 6.0)
        let maxX: CGFloat = max(minX + 1.0, viewSizePt.width - state.layoutRightInset - 16.0)
        let minY: CGFloat = 64.0
        let maxY: CGFloat = max(minY + 1.0, viewSizePt.height - 76.0)

        for node in prioritized {
            // Only show labels for nodes already reached by the current timeline!
            guard node.ageKya >= timeKya - 1.5 else { continue }
            let isSel = (node.id == state.selectedLineageNodeId)
            // When zoomed out, only show prominent/star/selected labels so the globe stays uncluttered!
            if !zoomTight && !node.prominent && !node.isConvergenceStar && !isSel && state.lineageViewMode != .familyOnly {
                continue
            }

            let lp = sphericalXYZ(lonDeg: node.lon, latDeg: node.lat, radius: 1.016)
            let wp = (model * SIMD4<Float>(lp, 1.0)).xyz
            let n = simd_normalize((model * SIMD4<Float>(simd_normalize(lp), 0.0)).xyz)
            let toCam = simd_normalize(cam - wp)
            guard simd_dot(n, toCam) > 0.24 else { continue }

            let clip = vp * SIMD4<Float>(wp, 1.0)
            guard clip.w > 0.1 else { continue }
            let ndc = clip.xyz / clip.w
            guard ndc.x > -0.92 && ndc.x < 0.92 && ndc.y > -0.88 && ndc.y < 0.88 else { continue }

            let sx = CGFloat(ndc.x * 0.5 + 0.5) * viewSizePt.width
            let sy = CGFloat(0.5 - ndc.y * 0.5) * viewSizePt.height
            guard sx > minX && sx < maxX && sy > minY && sy < maxY else { continue }

            // Smart screen-space collision avoidance so East Asia labels never overlap!
            let boxW: CGFloat = node.isConvergenceStar ? 108 : 88
            let boxH: CGFloat = 28
            let candidateRect = CGRect(x: sx - boxW * 0.45, y: sy - boxH * 0.5, width: boxW, height: boxH)
            if !isSel && !node.isConvergenceStar && occupied.contains(where: { $0.intersects(candidateRect) }) {
                continue
            }
            occupied.append(candidateRect)

            out.append(LineageScreenLabel(
                id: "ln_\(node.id)",
                nodeId: node.id,
                badgeText: node.haplogroup,
                subtitle: node.ageLabel,
                position: CGPoint(x: sx, y: sy),
                accentHex: node.colorHex,
                isFamily: node.isFamily,
                isStar: node.isConvergenceStar,
                isArchaic: node.isArchaic,
                selected: isSel
            ))
        }
        return out
    }

    private func projectFutureCityLabels(viewSizePt: CGSize, offsetNDC: Float) -> [FutureCityScreenLabel] {
        guard viewSizePt.width > 120, viewSizePt.height > 120 else { return [] }
        let aspect = Float(viewSizePt.width / viewSizePt.height)
        let model = modelMatrix()
        let vp = viewProjMatrix(aspect: aspect, offsetNDC: offsetNDC)
        let cam = SIMD3<Float>(0, 0, Float(dist))
        let scenario = state.futureScenario
        let lang = state.lang

        var out: [FutureCityScreenLabel] = []
        for city in FutureClimateCatalog.cities {
            let lp = sphericalXYZ(lonDeg: city.lon, latDeg: city.lat, radius: 1.012)
            let wp = (model * SIMD4<Float>(lp, 1.0)).xyz
            let n = simd_normalize((model * SIMD4<Float>(simd_normalize(lp), 0.0)).xyz)
            let toCam = simd_normalize(cam - wp)
            let facing = simd_dot(n, toCam)
            guard facing > 0.22 else { continue }

            let clip = vp * SIMD4<Float>(wp, 1.0)
            guard clip.w > 0.1 else { continue }
            let ndc = clip.xyz / clip.w
            guard ndc.x > -0.92 && ndc.x < 0.92 && ndc.y > -0.88 && ndc.y < 0.88 else { continue }

            let sx = CGFloat(ndc.x * 0.5 + 0.5) * viewSizePt.width
            let sy = CGFloat(0.5 - ndc.y * 0.5) * viewSizePt.height
            let minX: CGFloat = max(16.0, state.layoutLeftInset + 8.0)
            let maxX: CGFloat = max(minX + 1.0, viewSizePt.width - state.layoutRightInset - 16.0)
            let minY: CGFloat = 64.0
            let maxY: CGFloat = max(minY + 1.0, viewSizePt.height - 76.0)
            guard sx > minX && sx < maxX && sy > minY && sy < maxY else { continue }
            let st = city.status(for: scenario)
            out.append(FutureCityScreenLabel(
                id: "fc_\(city.id)",
                cityId: city.id,
                title: city.name(lang),
                statusLabel: scenario == .present ? city.elevationLabel : st.label(lang),
                position: CGPoint(x: sx, y: sy),
                accentHex: st.hex,
                selected: (state.selectedFutureCityId == city.id)
            ))
        }
        return out
    }

    @discardableResult
    private func encodeScene(commandBuffer: MTLCommandBuffer,
                             rpd: MTLRenderPassDescriptor,
                             drawableSize: CGSize,
                             viewSizePt: CGSize,
                             scale: Float,
                             offsetNDC: Float,
                             collectLabels: Bool) -> [CosmicScreenLabel] {
        let w = Float(drawableSize.width), h = Float(drawableSize.height)
        guard w > 0, h > 0 else { return [] }
        let aspect = w / h

        let isDrift = (state.mode == .drift)
        let s = isDrift ? liveCosmicScale : 0.0
        let liveSpaceDarkness: Float = {
            guard isDrift else { return 0.0 }
            let t = max(0.0, min(1.0, (s - 0.35) / 0.55))
            return Float(t * t * (3.0 - 2.0 * t))
        }()

        // Compute C1-continuous anticipatory phase blend (plus silky 0.52s cross-phase morph on direct era clicks!)
        var phase: CosmicPhaseBlend = isDrift
            ? CosmicCatalog.phaseBlend(at: liveCosmicTimeGa)
            : CosmicPhaseBlend(moodA: .verifiedPlate, moodB: .verifiedPlate, moodBlend: 0, snowWeight: 0, verifiedWeight: 1.0)
        if isDrift && jumpBlendProgress < 1.0 {
            let e = jumpBlendProgress * jumpBlendProgress * (3.0 - 2.0 * jumpBlendProgress)
            let targetDom = (phase.moodBlend >= 0.5) ? phase.moodB : phase.moodA
            phase = CosmicPhaseBlend(
                moodA: jumpFromMood,
                moodB: targetDom,
                moodBlend: e,
                snowWeight: jumpFromSnow + (phase.snowWeight - jumpFromSnow) * e,
                verifiedWeight: jumpFromVerified + (phase.verifiedWeight - jumpFromVerified) * e
            )
        }

        // Smoothly damp verifiedWeight when zooming out into space (s: 0.18 -> 0.42)
        let spaceVerScale: Float = {
            if s <= 0.18 { return 1.0 }
            if s >= 0.42 { return 0.0 }
            let t = (s - 0.18) / (0.42 - 0.18)
            return Float(1.0 - t * t * (3.0 - 2.0 * t))
        }()
        let verW = phase.verifiedWeight * spaceVerScale

        // Pre-load verified PALEOMAP frames throughout anticipatory transitions (-0.48..-0.320 Ga -> 320 Ma, +0.005..+0.42 Ga -> 0 Ma)!
        let driftT: Double = {
            guard isDrift else { return 0.0 }
            if liveCosmicTimeGa >= -0.3205 && liveCosmicTimeGa <= 0.0005 {
                return liveTimeMa
            }
            return max(0.0, min(GeoCatalog.maxT, -liveCosmicTimeGa * 1000.0))
        }()
        if isDrift && phase.verifiedWeight > 0.001 { syncDriftFrames(t: driftT) }
        if verW > 0.001 { syncCapitalBuffers(t: driftT) }

        // Unified continuous 3D Earth kinematics:
        // For s <= 1.36: Earth sits dead-center at (0,0,0) inside Tier 1 Moon orbit.
        // Over s = 1.36 -> 1.98: Earth smoothly glides onto its live 1.0 AU Solar System orbit as focus shifts to the Sun!
        // For s >= 2.45: tiny <3px Earth speck fades cleanly via Tier 2 alpha pipeline.
        let rotModel = modelMatrix()
        let earthState = (isDrift && s > 0.005)
            ? CosmicSceneLayer.earthWorldState(cosmicScale: s, animTime: Float(animTime), orbitRot: rotModel)
            : (worldPos: SIMD3<Float>.zero, worldRadius: Float(1.0), sunWorldPos: sunDirWorld, focusT: Float(1.0))

        let earthModel = (s <= 0.005)
            ? rotModel
            : (translationMatrix(earthState.worldPos) * rotModel * uniformScale(earthState.worldRadius))

        // Atmosphere shell smoothly dissolves before Earth leaves center (s: 1.02 -> 1.36) so raySphere is always centered!
        let atmoFade: Float = {
            if s <= 1.02 { return 1.0 }
            if s >= CosmicSceneLayer.earthFocusEndScale { return 0.0 }
            let t = (s - 1.02) / (CosmicSceneLayer.earthFocusEndScale - 1.02)
            return Float(1.0 - t * t * (3.0 - 2.0 * t))
        }()
        // Planetary clouds dissolve softly over s: 0.78 -> 1.12 so there is never an abrupt snap
        let cloudScaleFade: Float = {
            if s <= 0.78 { return 1.0 }
            if s >= 1.12 { return 0.0 }
            let t = (s - 0.78) / (1.12 - 0.78)
            return Float(1.0 - t * t * (3.0 - 2.0 * t))
        }()

        // Smoothly rotate sunlight on Earth from Tier 2 Sun's live 3D direction (at s >= 1.98) into museum lighting (at s <= 1.36)
        let earthLightDir: SIMD3<Float> = {
            guard isDrift && s > CosmicSceneLayer.earthFocusEndScale else { return sunDirWorld }
            let d = earthState.sunWorldPos - earthState.worldPos
            let toSun = (simd_length_squared(d) > 1e-6) ? simd_normalize(d) : sunDirWorld
            let blended = simd_mix(toSun, sunDirWorld, SIMD3(repeating: earthState.focusT))
            return (simd_length_squared(blended) > 1e-6) ? simd_normalize(blended) : sunDirWorld
        }()

        let vp = viewProjMatrix(aspect: aspect, offsetNDC: offsetNDC)
        let fFrac: Float = (isDrift && phase.verifiedWeight > 0.001) ? Float(driftT - floor(driftT)) : 0.0
        let cw: Float = (isDrift && phase.verifiedWeight > 0.001) ? Float(min(1.0, driftT / 2.0)) : 0.0

        // Smooth 3-way Continent Style weights (stepped, curved, relief) & smooth 3D relief amplitude easing
        let presentBlend: Float = {
            if !isDrift { return 1.0 }
            let t = max(0.0, min(1.0, Float(1.0 - driftT / 8.0)))
            return t * t * (3.0 - 2.0 * t)
        }()
        let reliefScaleFade: Float = {
            if s <= 0.55 { return 1.0 }
            if s >= 0.90 { return 0.0 }
            let t = (s - 0.55) / (0.90 - 0.55)
            return Float(1.0 - t * t * (3.0 - 2.0 * t))
        }()
        let reliefAmp: Float = renderedStyleWeights.z * 0.024 * reliefScaleFade

        var uniforms = UniformsGPU(
            mvp: vp * earthModel,
            model: earthModel,
            invModel: rotModel.transpose,
            viewProj: vp,
            cameraPos: SIMD4<Float>(0, 0, Float(dist), scale),
            sunDir: SIMD4<Float>(sunDirWorld, Float(cloudTime)),
            params: SIMD4<Float>(fFrac, cw, state.cloudPreset.coverage * cloudScaleFade * (1.0 - 0.45 * renderedLineageAlpha), isDarkAppearance ? 1.0 : 0.0),
            params2: SIMD4<Float>(state.atmosphereOn ? 1.0 : 0.0, aspect, tan(fovYRad * 0.5), Float(animTime)),
            viewport: SIMD4<Float>(w, h, (isDrift ? 10.5 : 11.5) * scale, 42.0 * scale),
            cosmic: SIMD4<Float>(Float(phase.moodA.rawValue), Float(phase.moodB.rawValue), Float(liveCosmicTimeGa), offsetNDC),
            cosmicZoom: SIMD4<Float>(Float(s), state.cosmicGenesisLinked ? 1.0 : 0.0, liveSpaceDarkness, atmoFade),
            terrainParams: SIMD4<Float>(renderedStyleWeights.x, renderedStyleWeights.y, renderedStyleWeights.z, presentBlend),
            phaseBlend: SIMD4<Float>(phase.moodBlend, phase.snowWeight, phase.verifiedWeight, reliefAmp),
            climateParams: renderedClimateParams
        )

        if !isDrift {
            ensurePresentGlobeResourcesIfNeeded()
        }
        let activeTexA: MTLTexture = isDrift ? driftTexA : (((state.globeResolution == .deg28) ? globeTex128 : globeTex64) ?? driftTexA)
        let activeTexB: MTLTexture = isDrift ? driftTexB : activeTexA

        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: rpd) else { return [] }
        enc.setFrontFacing(.counterClockwise)

        // In flat timeline mode (s <= 0.35), pre-Earth fades Earth smoothly out via w1; in 3D Solar System zoom (0.35 < s < 2.45),
        // the real 3D proto-Earth / Earth always renders on its live 1.0 AU orbit and glides seamlessly into center!
        let effMoodA: CosmicVisualMood = (s > 0.35 && phase.moodA == .preEarthCosmic) ? .hadeanMagma : phase.moodA
        let effMoodB: CosmicVisualMood = (s > 0.35 && phase.moodB == .preEarthCosmic) ? .hadeanMagma : phase.moodB
        let preEarthOnly = (effMoodA == .preEarthCosmic && effMoodB == .preEarthCosmic)
        let drawEarth = (s < CosmicSceneLayer.earthProxyHandoffScale) && !preEarthOnly

        var planetUniforms = uniforms
        planetUniforms.cosmic.x = Float(effMoodA.rawValue)
        planetUniforms.cosmic.y = Float(effMoodB.rawValue)

        let w1Earth: Float = ((effMoodA == .preEarthCosmic) ? (1.0 - phase.moodBlend) : 0.0)
                           + ((effMoodB == .preEarthCosmic) ? phase.moodBlend : 0.0)
        let earthPresence = max(0.0, 1.0 - w1Earth)
        let useEarlyZSky = drawEarth && (earthPresence >= 0.999)

        // 1 & 2. Opaque Earth + Sky with Hardware Early-Z Rejection!
        // When Earth is 100% opaque (99% of frames), draw opaque Earth FIRST into depth, then Sky at z=0.9999 with
        // depthReadOnly -> Apple Silicon Hierarchical-Z skips 100% of covered interior Earth sky pixels (-40..60% sky shading)!
        if useEarlyZSky {
            var earthUniforms = planetUniforms
            earthUniforms.sunDir = SIMD4<Float>(earthLightDir, Float(cloudTime))

            enc.setRenderPipelineState(globeOpaquePipeline)
            enc.setDepthStencilState(depthReadWrite)
            enc.setCullMode(.back)
            enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&earthUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexTexture(activeTexA, index: 0)
            enc.setVertexTexture(activeTexB, index: 1)
            enc.setVertexTexture(presentTerrainTex, index: 2)
            enc.setFragmentBytes(&earthUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.setFragmentTexture(activeTexA, index: 0)
            enc.setFragmentTexture(activeTexB, index: 1)
            enc.setFragmentTexture(presentTerrainTex, index: 2)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)

            enc.setRenderPipelineState(skyPipeline)
            enc.setDepthStencilState(depthReadOnly)
            enc.setCullMode(.none)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        } else {
            enc.setRenderPipelineState(skyPipeline)
            enc.setDepthStencilState(depthAlwaysNoWrite)
            enc.setCullMode(.none)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

            if drawEarth {
                var earthUniforms = planetUniforms
                earthUniforms.sunDir = SIMD4<Float>(earthLightDir, Float(cloudTime))

                enc.setRenderPipelineState(globePipeline)
                enc.setDepthStencilState(depthReadWrite)
                enc.setCullMode(.back)
                enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
                enc.setVertexBytes(&earthUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexTexture(activeTexA, index: 0)
                enc.setVertexTexture(activeTexB, index: 1)
                enc.setVertexTexture(presentTerrainTex, index: 2)
                enc.setFragmentBytes(&earthUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                enc.setFragmentTexture(activeTexA, index: 0)
                enc.setFragmentTexture(activeTexB, index: 1)
                enc.setFragmentTexture(presentTerrainTex, index: 2)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)
            }
        }

        // 3. Vector overlays (smoothly fade coastlines, borders & tracks across phase & style transitions!)
        let vecScaleFade: Float = {
            if s <= 0.16 { return 1.0 }
            if s >= 0.40 { return 0.0 }
            let t = (s - 0.16) / (0.40 - 0.16)
            return Float(1.0 - t * t * (3.0 - 2.0 * t))
        }()

        if drawEarth && vecScaleFade > 0.004 && earthPresence > 0.01 {
            enc.setRenderPipelineState(linePipeline)
            enc.setDepthStencilState(depthReadOnly)
            enc.setCullMode(.none)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexTexture(activeTexA, index: 0)
            enc.setVertexTexture(activeTexB, index: 1)
            enc.setVertexTexture(presentTerrainTex, index: 2)

            if state.showGraticule && graticuleVertexCount > 0 {
                var c = SIMD4<Float>(1.0, 1.0, 1.0, 0.44 * vecScaleFade * earthPresence)
                enc.setVertexBuffer(graticuleVB, offset: 0, index: 0)
                enc.setFragmentBytes(&c, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: graticuleVertexCount)
            }

            if phase.verifiedWeight > 0.005 {
                let verCoastRamp: Float = {
                    let t = max(0.0, min(1.0, (phase.verifiedWeight - 0.76) / 0.22))
                    return t * t * (3.0 - 2.0 * t)
                }()
                let climCoastSuppress: Float = {
                    let t = max(0.0, min(1.0, renderedClimateParams.w / 0.35))
                    return 1.0 - t * t * (3.0 - 2.0 * t)
                }()
                let coastAlpha = verCoastRamp * renderedStyleWeights.x * (1.0 - phase.snowWeight) * vecScaleFade * climCoastSuppress
                if coastAlpha > 0.005 {
                    var coastCol = SIMD4<Float>(0.106, 0.165, 0.200, coastAlpha)
                    if isDrift, let dcvb = driftCoastVB, driftCoastVertexCount > 0 {
                        enc.setVertexBuffer(dcvb, offset: 0, index: 0)
                        enc.setFragmentBytes(&coastCol, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                        enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: driftCoastVertexCount)
                    } else if !isDrift {
                        let vb = (state.globeResolution == .deg28) ? globeCoast128VB : globeCoast64VB
                        let vc = (state.globeResolution == .deg28) ? globeCoast128Count : globeCoast64Count
                        if let vb = vb, vc > 0 {
                            enc.setVertexBuffer(vb, offset: 0, index: 0)
                            enc.setFragmentBytes(&coastCol, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: vc)
                        }
                    }
                }

                if isDrift && state.showCapitals && driftT < 1.0 && bordersVertexCount > 0 {
                    let bAlpha = Float(0.82 * (1.0 - driftT)) * phase.verifiedWeight * (1.0 - phase.snowWeight) * vecScaleFade
                    if bAlpha > 0.004 {
                        let cFlat = SIMD3<Float>(0.353, 0.290, 0.071)
                        let cRel  = SIMD3<Float>(0.98, 0.94, 0.78)
                        let cMix  = simd_mix(cFlat, cRel, SIMD3(repeating: renderedStyleWeights.z))
                        let aScale = 1.0 - 0.32 * renderedStyleWeights.z
                        var bCol = SIMD4<Float>(cMix.x, cMix.y, cMix.z, bAlpha * aScale)
                        enc.setVertexBuffer(bordersVB, offset: 0, index: 0)
                        enc.setFragmentBytes(&bCol, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                        enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: bordersVertexCount)
                    }
                }

                if isDrift && state.showCapitals, let tvb = trackVB, trackVertexCount > 0 {
                    let trAlpha = 0.92 * phase.verifiedWeight * (1.0 - phase.snowWeight) * vecScaleFade
                    if trAlpha > 0.004 {
                        var tCol = SIMD4<Float>(0.761, 0.094, 0.357, trAlpha)
                        enc.setVertexBuffer(tvb, offset: 0, index: 0)
                        enc.setFragmentBytes(&tCol, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                        enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: trackVertexCount)
                    }
                }
            }
        }

        // 4. Floating Volumetric-Lit Planetary Clouds (uses smooth 6.7x-lighter shellSphereVB!)
        if drawEarth && state.cloudPreset != .off && cloudScaleFade > 0.005 {
            enc.setRenderPipelineState(cloudPipeline)
            enc.setDepthStencilState(depthReadOnly)
            enc.setCullMode(.back)
            enc.setVertexBuffer(shellSphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&planetUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setFragmentBytes(&planetUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: shellSphereIndexCount, indexType: .uint32, indexBuffer: shellSphereIB, indexBufferOffset: 0)
        }

        // 5. Physical Rayleigh + Mie Atmospheric Scattering Shell (uses smooth 6.7x-lighter shellSphereVB!)
        if drawEarth && state.atmosphereOn && atmoFade > 0.005 {
            enc.setRenderPipelineState(atmoPipeline)
            enc.setDepthStencilState(depthAlwaysNoWrite)
            enc.setCullMode(.front)
            enc.setVertexBuffer(shellSphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&planetUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setFragmentBytes(&planetUniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: shellSphereIndexCount, indexType: .uint32, indexBuffer: shellSphereIB, indexBufferOffset: 0)
        }

        // 6. Capital Dots & 7. Planted Flags (smoothly fade in/out with verifiedWeight, cosmic zoom & lineage mode!)
        if verW > 0.005 && state.showCapitals && s < 0.17 && renderedLineageAlpha < 0.45 {
            enc.setRenderPipelineState(dotPipeline)
            enc.setDepthStencilState(depthAlwaysNoWrite)
            enc.setCullMode(.none)
            enc.setVertexBuffer(dotVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexTexture(activeTexA, index: 0)
            enc.setVertexTexture(activeTexB, index: 1)
            enc.setVertexTexture(presentTerrainTex, index: 2)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: state.dataset.capitals.count)

            if isDrift && !state.plantedCapitals.isEmpty {
                enc.setRenderPipelineState(flagPipeline)
                enc.setDepthStencilState(depthAlwaysNoWrite)
                enc.setCullMode(.none)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBuffer(flagVB, offset: 0, index: 2)
                enc.setVertexTexture(activeTexA, index: 0)
                enc.setVertexTexture(activeTexB, index: 1)
                enc.setVertexTexture(presentTerrainTex, index: 2)
                enc.setFragmentTexture(flagsTexture, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: state.plantedCapitals.count)
            }
        }

        // 7B. 3D Geodesic Human Lineage Migration Ribbons & Haplogroup Node Beacons (lazily built on first Lineage activation!)
        if drawEarth && renderedLineageAlpha > 0.005 && vecScaleFade > 0.01 {
            if !lineageGeometryBuilt {
                rebuildLineageGeometry()
            }
            var lineageParams = SIMD4<Float>(
                Float(liveLineageTimeKya),
                Float(animTime),
                renderedLineageAlpha * vecScaleFade,
                scale
            )
            if let rvb = lineageRibbonVB, lineageRibbonVertexCount > 0 {
                enc.setRenderPipelineState(lineageRibbonPipeline)
                enc.setDepthStencilState(depthReadOnly)
                enc.setCullMode(.none)
                enc.setVertexBuffer(rvb, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&lineageParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 2)
                enc.setVertexTexture(activeTexA, index: 0)
                enc.setVertexTexture(activeTexB, index: 1)
                enc.setVertexTexture(presentTerrainTex, index: 2)
                enc.setFragmentBytes(&lineageParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: lineageRibbonVertexCount)
            }
            if let nvb = lineageNodeVB, lineageNodeVertexCount > 0 {
                enc.setRenderPipelineState(lineageNodePipeline)
                enc.setDepthStencilState(depthAlwaysNoWrite)
                enc.setCullMode(.none)
                enc.setVertexBuffer(nvb, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&lineageParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 2)
                enc.setVertexTexture(activeTexA, index: 0)
                enc.setVertexTexture(activeTexB, index: 1)
                enc.setVertexTexture(presentTerrainTex, index: 2)
                enc.setFragmentBytes(&lineageParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
                enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: lineageNodeVertexCount)
            }
        }

        // 8. Multi-Scale Cosmic Zoom Tiers (1..7: Earth-Moon -> Solar System -> Gaia Stars -> Milky Way -> Laniakea -> Cosmic Web -> CMB / Big Bang)
        var projectedLabels: [CosmicScreenLabel] = []
        if isDrift && s > 0.08 {
            projectedLabels = cosmicLayer.encodeCosmicTiers(
                enc: enc,
                uniforms: &uniforms,
                viewProj: vp,
                orbitRot: rotModel,
                sphereVB: sphereVB,
                sphereIB: sphereIB,
                sphereIndexCount: sphereIndexCount,
                depthRW: depthReadWrite,
                depthRO: depthReadOnly,
                depthNoZ: depthAlwaysNoWrite,
                cosmicScale: s,
                genesisLinked: state.cosmicGenesisLinked,
                animTime: Float(animTime),
                lang: state.lang,
                viewSize: collectLabels ? viewSizePt : .zero
            )
        }

        enc.endEncoding()
        return projectedLabels
    }

    func renderHighResSnapshot(width: Int, height: Int) -> PlatformImage? {
        let msaaStorage: MTLStorageMode = usesMemorylessMSAA ? .memoryless : .private
        let msaaDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        msaaDesc.textureType = .type2DMultisample; msaaDesc.sampleCount = 4; msaaDesc.usage = .renderTarget; msaaDesc.storageMode = msaaStorage
        let resolveDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        resolveDesc.usage = [.renderTarget, .shaderRead]; resolveDesc.storageMode = .shared
        let depthDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: width, height: height, mipmapped: false)
        depthDesc.textureType = .type2DMultisample; depthDesc.sampleCount = 4; depthDesc.usage = .renderTarget; depthDesc.storageMode = msaaStorage

        guard let msaaTex = device.makeTexture(descriptor: msaaDesc),
              let resolveTex = device.makeTexture(descriptor: resolveDesc),
              let depthTex = device.makeTexture(descriptor: depthDesc),
              let cmd = commandQueue.makeCommandBuffer() else { return nil }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = msaaTex; rpd.colorAttachments[0].resolveTexture = resolveTex
        rpd.colorAttachments[0].loadAction = .clear; rpd.colorAttachments[0].storeAction = .multisampleResolve
        rpd.depthAttachment.texture = depthTex; rpd.depthAttachment.loadAction = .clear; rpd.depthAttachment.storeAction = .dontCare; rpd.depthAttachment.clearDepth = 1.0

        // Center globe/universe cleanly for standalone PNG exports!
        encodeScene(commandBuffer: cmd, rpd: rpd, drawableSize: CGSize(width: width, height: height),
                    viewSizePt: CGSize(width: width / 2, height: height / 2), scale: 2.0, offsetNDC: 0.0, collectLabels: false)
        cmd.commit(); cmd.waitUntilCompleted()

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        resolveTex.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        for i in stride(from: 0, to: bytes.count, by: 4) { let b = bytes[i]; bytes[i] = bytes[i + 2]; bytes[i + 2] = b }
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: width * 4, space: cs,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return PlatformImage.from(cgImage: cg, pointSize: CGSize(width: width / 2, height: height / 2))
    }
}

private func rotationX(_ rad: Float) -> simd_float4x4 {
    let c = cos(rad), s = sin(rad)
    return simd_float4x4(columns: (.init(1, 0, 0, 0), .init(0, c, s, 0), .init(0, -s, c, 0), .init(0, 0, 0, 1)))
}
private func rotationY(_ rad: Float) -> simd_float4x4 {
    let c = cos(rad), s = sin(rad)
    return simd_float4x4(columns: (.init(c, 0, -s, 0), .init(0, 1, 0, 0), .init(s, 0, c, 0), .init(0, 0, 0, 1)))
}
private func translationMatrix(_ t: SIMD3<Float>) -> simd_float4x4 {
    simd_float4x4(columns: (.init(1, 0, 0, 0), .init(0, 1, 0, 0), .init(0, 0, 1, 0), .init(t.x, t.y, t.z, 1)))
}
private func uniformScale(_ s: Float) -> simd_float4x4 {
    simd_float4x4(columns: (.init(s, 0, 0, 0), .init(0, s, 0, 0), .init(0, 0, s, 0), .init(0, 0, 0, 1)))
}
private func perspectiveRH(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
    let ys = 1.0 / tan(fovY * 0.5), xs = ys / max(0.0001, aspect), zs = far / (near - far)
    return simd_float4x4(columns: (.init(xs, 0, 0, 0), .init(0, ys, 0, 0), .init(0, 0, zs, -1), .init(0, 0, near * zs, 0)))
}
private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3<Float>(x, y, z) }
}
