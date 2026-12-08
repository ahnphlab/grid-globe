import Foundation
import Metal
import simd

struct CosmicObjectUniformsGPU {
    var mvp: simd_float4x4
    var model: simd_float4x4
    var colorA: SIMD4<Float>
    var colorB: SIMD4<Float>
    var extra: SIMD4<Float>
}

struct CosmicPointVertexGPU {
    var posSize: SIMD4<Float> // xyz = position, w = size (pt)
    var colKind: SIMD4<Float> // rgb = color,    w = kind (0=star, 1=nebula/galaxy, 2=dust, 3=beacon)
}

struct CosmicLineVertexGPU {
    var posPad: SIMD4<Float>  // xyz = position
    var color: SIMD4<Float>   // rgba = color
}

struct CosmicDiskVertexGPU {
    var position: SIMD3<Float>
    var uv: SIMD2<Float>
}

/// Deterministic fast PRNG for reproducible museum-grade starfields, spiral arms & cosmic web
private struct DeterministicRNG {
    private var state: UInt64
    init(seed: UInt64) { self.state = seed }
    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func nextFloat() -> Float {
        Float(nextUInt64() & 0xFFFFFF) / Float(0x1000000)
    }
    mutating func range(_ lo: Float, _ hi: Float) -> Float {
        lo + (hi - lo) * nextFloat()
    }
    mutating func gaussian() -> Float {
        let u1 = max(1e-6, nextFloat())
        let u2 = nextFloat()
        return sqrt(-2.0 * log(u1)) * cos(2.0 * Float.pi * u2)
    }
}

/// Multi-Scale 3D Astrophysical Renderer (Tiers 1..7: Earth-Moon -> Solar System -> Gaia Stars -> Milky Way -> Laniakea -> Cosmic Web -> Planck CMB / Big Bang)
final class CosmicSceneLayer {
    private let device: MTLDevice

    // Pipelines
    private var pointAddPipeline: MTLRenderPipelineState!
    private var lineAddPipeline: MTLRenderPipelineState!
    private var lineAlphaPipeline: MTLRenderPipelineState!
    private var diskAlphaPipeline: MTLRenderPipelineState!
    private var diskAddPipeline: MTLRenderPipelineState!
    private var bodyOpaquePipeline: MTLRenderPipelineState!
    private var bodyAlphaPipeline: MTLRenderPipelineState!

    // Shared planar quad on XZ plane ([-1, 1] x [-1, 1]) & XY billboard quad
    private var diskXZVB: MTLBuffer!
    private var diskXYVB: MTLBuffer!

    // Tier 1: Earth-Moon orbit & Theia debris
    private var moonOrbitVB: MTLBuffer!
    private var moonOrbitCount: Int = 0
    private var theiaDebrisVB: MTLBuffer!
    private var theiaDebrisCount: Int = 0

    // Tier 2: Solar System orbits, Earth focus target reticle, Asteroid Belt, Kuiper Belt, Protoplanetary Dust
    private var planetOrbitsVB: MTLBuffer!
    private var planetOrbitsCount: Int = 0
    private var earthOrbitHighlightVB: MTLBuffer!
    private var earthOrbitHighlightCount: Int = 0
    private var earthTargetRingVB: MTLBuffer!
    private var earthTargetRingCount: Int = 0
    private var solarBeltsVB: MTLBuffer!
    private var solarBeltsCount: Int = 0
    private var protoDustVB: MTLBuffer!
    private var protoDustCount: Int = 0

    // MARK: - Single Source of Truth for Solar System -> Earth Focus Shift Kinematics
    // For s >= 1.98 (including Solar System anchor s = 2.0): Sun is dead-center (focusT = 0.0) and Earth orbits at 1.0 AU.
    // Over s = 1.98 -> 1.36: Camera smoothly swings focus OFF the Sun ONTO Earth's live 3D orbital position (focusT: 0 -> 1).
    // For s <= 1.36: Earth is locked dead-center at (0, 0, 0) while Sun & outer planets sweep off-screen before Tier 1 Moon peaks!
    static let earthFocusEndScale: Double = 1.36
    static let earthFocusStartScale: Double = 1.98
    static let earthProxyHandoffScale: Double = 2.45

    static func tier2Scale(forScale s: Double) -> Float {
        // C-infinity smooth exponential rate transition across s = 2.0 (zero velocity kink!)
        let u = Double(smoothstepF(1.55, 2.45, Float(s)))
        let logBase = (1.0 - u) * log(5.8) + u * log(4.6)
        return Float(exp(logBase * (2.0 - s))) * 0.215
    }

    static func tier2EarthFocusT(forScale s: Double) -> Float {
        let u = 1.0 - smoothstepF(Float(earthFocusEndScale), Float(earthFocusStartScale), Float(s))
        // Compensate exponential sc2 growth so Earth glides steadily & monotonically inward toward screen center!
        return 1.0 - pow(max(0.0, 1.0 - u), 2.35)
    }

    static func tier2EarthLocalPos(animTime: Float) -> SIMD3<Float> {
        let earth = CosmicScaleCatalog.planets[2]
        let angularRate = Float(0.32 / pow(max(0.24, earth.periodYr), 0.42))
        let ang = earth.phaseRad + animTime * angularRate
        return SIMD3<Float>(cos(ang) * earth.orbitRadius, 0, sin(ang) * earth.orbitRadius)
    }

    /// Computes Earth's exact continuous 3D world position, radius, and Tier 2 Sun position across s = 0.0 .. 2.45
    /// so the real 3D globe glides smoothly from its 1.0 AU Solar System orbit directly into dead-center without any mesh swap!
    static func earthWorldState(cosmicScale s: Double, animTime: Float, orbitRot: simd_float4x4)
        -> (worldPos: SIMD3<Float>, worldRadius: Float, sunWorldPos: SIMD3<Float>, focusT: Float)
    {
        let focusT = tier2EarthFocusT(forScale: s)
        let sc2 = tier2Scale(forScale: s)
        let earthLocal = tier2EarthLocalPos(animTime: animTime)
        let tier2M = orbitRot * scaleMatrix(sc2) * translationMat(-earthLocal * focusT)

        let worldPos: SIMD3<Float> = (s <= earthFocusEndScale)
            ? .zero
            : (tier2M * SIMD4<Float>(earthLocal, 1.0)).xyz
        let sunWorldPos = (tier2M * SIMD4<Float>(0, 0, 0, 1.0)).xyz

        let worldRadius: Float
        if s <= 0.005 {
            worldRadius = 1.0
        } else if s <= earthFocusEndScale {
            worldRadius = Float(pow(0.21, s))
        } else {
            let naturalR = sc2 * CosmicScaleCatalog.planets[2].bodyRadius
            let anchorR = Float(pow(0.21, min(earthProxyHandoffScale, s)))
            worldRadius = naturalR * pow(max(0.2, anchorR / max(0.0005, naturalR)), focusT)
        }
        return (worldPos, worldRadius, sunWorldPos, focusT)
    }

    // Tier 3: Gaia Nearby Stars, stems, distance rings & Orion Arm field stars
    private var nearbyStarsVB: MTLBuffer!
    private var nearbyStarsCount: Int = 0
    private var nearbyLinesVB: MTLBuffer!
    private var nearbyLinesCount: Int = 0

    // Tier 4: 30,000-star 3D Barred-Spiral Milky Way & Solar System reticle
    private var milkyWayStarsVB: MTLBuffer!
    private var milkyWayStarsCount: Int = 0
    private var milkyWayReticleVB: MTLBuffer!
    private var milkyWayReticleCount: Int = 0

    // Tier 5: Local Group & Laniakea Galaxies + Gravitational Flowlines
    private var laniakeaPointsVB: MTLBuffer!
    private var laniakeaPointsCount: Int = 0
    private var laniakeaFlowVB: MTLBuffer!
    private var laniakeaFlowCount: Int = 0

    // Tier 6: 3D Voronoi Cosmic Web Dark-Matter Filaments & Supercluster Nodes
    private var cosmicWebLinesVB: MTLBuffer!
    private var cosmicWebLinesCount: Int = 0
    private var cosmicWebNodesVB: MTLBuffer!
    private var cosmicWebNodesCount: Int = 0

    // Tier 7: Observable Universe 93 Gly Horizon Rings
    private var horizonRingsVB: MTLBuffer!
    private var horizonRingsCount: Int = 0

    // Solar System position inside Milky Way (26,670 ly out of 52,850 ly radius -> r ≈ 0.505)
    let sunGalacticPos = SIMD3<Float>(0.36, 0.015, 0.35)

    init(device: MTLDevice, library: MTLLibrary, binaryArchive: MTLBinaryArchive? = nil, recordToArchive: Bool = false, commandQueue: MTLCommandQueue? = nil) throws {
        self.device = device
        try buildPipelines(library: library, binaryArchive: binaryArchive, recordToArchive: recordToArchive)
        buildSharedQuads()
        buildTier1MoonAndTheia()
        buildTier2SolarSystem()
        buildTier3NearbyStars()
        buildTier4MilkyWay()
        buildTier5LocalGroupAndLaniakea()
        buildTier6CosmicWeb()
        buildTier7HorizonRings()
        if let q = commandQueue {
            promoteStaticBuffersToPrivate(commandQueue: q)
        }
    }

    /// Promotes all immutable cosmic geometry buffers (30,000+ stars, Cosmic Web, Gaia, Solar System)
    /// into GPU-optimal `.storageModePrivate` memory in a single batched blit command buffer!
    private func promoteStaticBuffersToPrivate(commandQueue: MTLCommandQueue) {
        guard let cmd = commandQueue.makeCommandBuffer(),
              let blit = cmd.makeBlitCommandEncoder() else { return }
        func move(_ buf: inout MTLBuffer!) {
            guard let src = buf, src.length > 0,
                  let dst = device.makeBuffer(length: src.length, options: .storageModePrivate) else { return }
            blit.copy(from: src, sourceOffset: 0, to: dst, destinationOffset: 0, size: src.length)
            buf = dst
        }
        move(&diskXZVB); move(&diskXYVB)
        move(&moonOrbitVB); move(&theiaDebrisVB)
        move(&planetOrbitsVB); move(&earthOrbitHighlightVB); move(&earthTargetRingVB)
        move(&solarBeltsVB); move(&protoDustVB)
        move(&nearbyStarsVB); move(&nearbyLinesVB)
        move(&milkyWayStarsVB); move(&milkyWayReticleVB)
        move(&laniakeaPointsVB); move(&laniakeaFlowVB)
        move(&cosmicWebLinesVB); move(&cosmicWebNodesVB)
        move(&horizonRingsVB)
        blit.endEncoding()
        cmd.commit()
    }

    // MARK: - Pipelines

    private func buildPipelines(library lib: MTLLibrary, binaryArchive: MTLBinaryArchive?, recordToArchive: Bool) throws {
        enum BlendMode { case opaque, alpha, additive }

        func makePipe(vert: String, frag: String, vd: MTLVertexDescriptor, blend: BlendMode) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: vert)
            d.fragmentFunction = lib.makeFunction(name: frag)
            d.vertexDescriptor = vd
            d.rasterSampleCount = 4
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            d.depthAttachmentPixelFormat = .depth32Float
            let ca = d.colorAttachments[0]!
            switch blend {
            case .opaque:
                ca.isBlendingEnabled = false
            case .alpha:
                ca.isBlendingEnabled = true
                ca.rgbBlendOperation = .add
                ca.alphaBlendOperation = .add
                ca.sourceRGBBlendFactor = .sourceAlpha
                ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
                ca.sourceAlphaBlendFactor = .one
                ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            case .additive:
                ca.isBlendingEnabled = true
                ca.rgbBlendOperation = .add
                ca.alphaBlendOperation = .add
                ca.sourceRGBBlendFactor = .sourceAlpha
                ca.destinationRGBBlendFactor = .one
                ca.sourceAlphaBlendFactor = .one
                ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            if let archive = binaryArchive {
                d.binaryArchives = [archive]
                if recordToArchive {
                    try? archive.addRenderPipelineFunctions(descriptor: d)
                }
            }
            return try device.makeRenderPipelineState(descriptor: d)
        }

        // CosmicPointVertexGPU (stride 32)
        let pvd = MTLVertexDescriptor()
        pvd.attributes[0].format = .float3; pvd.attributes[0].offset = 0;  pvd.attributes[0].bufferIndex = 0
        pvd.attributes[1].format = .float3; pvd.attributes[1].offset = 16; pvd.attributes[1].bufferIndex = 0
        pvd.attributes[2].format = .float;  pvd.attributes[2].offset = 12; pvd.attributes[2].bufferIndex = 0
        pvd.attributes[3].format = .float;  pvd.attributes[3].offset = 28; pvd.attributes[3].bufferIndex = 0
        pvd.layouts[0].stride = MemoryLayout<CosmicPointVertexGPU>.stride

        // CosmicLineVertexGPU (stride 32)
        let lvd = MTLVertexDescriptor()
        lvd.attributes[0].format = .float3; lvd.attributes[0].offset = 0;  lvd.attributes[0].bufferIndex = 0
        lvd.attributes[1].format = .float4; lvd.attributes[1].offset = 16; lvd.attributes[1].bufferIndex = 0
        lvd.layouts[0].stride = MemoryLayout<CosmicLineVertexGPU>.stride

        // CosmicDiskVertexGPU
        let dvd = MTLVertexDescriptor()
        dvd.attributes[0].format = .float3; dvd.attributes[0].offset = 0; dvd.attributes[0].bufferIndex = 0
        dvd.attributes[1].format = .float2; dvd.attributes[1].offset = MemoryLayout<CosmicDiskVertexGPU>.offset(of: \.uv)!; dvd.attributes[1].bufferIndex = 0
        dvd.layouts[0].stride = MemoryLayout<CosmicDiskVertexGPU>.stride

        // SphereVertexGPU (reuses renderer's sphereVB!)
        let svd = MTLVertexDescriptor()
        svd.attributes[0].format = .float3; svd.attributes[0].offset = 0; svd.attributes[0].bufferIndex = 0
        svd.attributes[1].format = .float2; svd.attributes[1].offset = MemoryLayout<SphereVertexGPU>.offset(of: \.uv)!; svd.attributes[1].bufferIndex = 0
        svd.layouts[0].stride = MemoryLayout<SphereVertexGPU>.stride

        pointAddPipeline  = try makePipe(vert: "cosmicPointVert", frag: "cosmicPointFrag", vd: pvd, blend: .additive)
        lineAddPipeline   = try makePipe(vert: "cosmicLineVert",  frag: "cosmicLineFrag",  vd: lvd, blend: .additive)
        lineAlphaPipeline = try makePipe(vert: "cosmicLineVert",  frag: "cosmicLineFrag",  vd: lvd, blend: .alpha)
        diskAlphaPipeline = try makePipe(vert: "cosmicDiskVert",  frag: "cosmicDiskFrag",  vd: dvd, blend: .alpha)
        diskAddPipeline   = try makePipe(vert: "cosmicDiskVert",  frag: "cosmicDiskFrag",  vd: dvd, blend: .additive)
        bodyOpaquePipeline = try makePipe(vert: "cosmicBodyVert", frag: "cosmicBodyFrag",  vd: svd, blend: .opaque)
        bodyAlphaPipeline  = try makePipe(vert: "cosmicBodyVert", frag: "cosmicBodyFrag",  vd: svd, blend: .alpha)
    }

    // MARK: - Static Geometry Builders

    private func buildSharedQuads() {
        let xz: [CosmicDiskVertexGPU] = [
            CosmicDiskVertexGPU(position: SIMD3(-1, 0, -1), uv: SIMD2(-1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1, 0, -1), uv: SIMD2( 1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1, 0,  1), uv: SIMD2( 1,  1)),
            CosmicDiskVertexGPU(position: SIMD3(-1, 0, -1), uv: SIMD2(-1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1, 0,  1), uv: SIMD2( 1,  1)),
            CosmicDiskVertexGPU(position: SIMD3(-1, 0,  1), uv: SIMD2(-1,  1))
        ]
        diskXZVB = device.makeBuffer(bytes: xz, length: xz.count * MemoryLayout<CosmicDiskVertexGPU>.stride, options: .storageModeShared)!

        let xy: [CosmicDiskVertexGPU] = [
            CosmicDiskVertexGPU(position: SIMD3(-1, -1, 0), uv: SIMD2(-1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1, -1, 0), uv: SIMD2( 1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1,  1, 0), uv: SIMD2( 1,  1)),
            CosmicDiskVertexGPU(position: SIMD3(-1, -1, 0), uv: SIMD2(-1, -1)),
            CosmicDiskVertexGPU(position: SIMD3( 1,  1, 0), uv: SIMD2( 1,  1)),
            CosmicDiskVertexGPU(position: SIMD3(-1,  1, 0), uv: SIMD2(-1,  1))
        ]
        diskXYVB = device.makeBuffer(bytes: xy, length: xy.count * MemoryLayout<CosmicDiskVertexGPU>.stride, options: .storageModeShared)!
    }

    private func appendCircleLines(into arr: inout [CosmicLineVertexGPU],
                                   radius: Float,
                                   segments: Int,
                                   tiltXDeg: Float = 0,
                                   tiltZDeg: Float = 0,
                                   color: SIMD4<Float>) {
        let tx = tiltXDeg * Float.pi / 180.0
        let tz = tiltZDeg * Float.pi / 180.0
        let rot = rotZ(tz) * rotX(tx)
        for i in 0..<segments {
            let a0 = Float(i) / Float(segments) * 2.0 * Float.pi
            let a1 = Float(i + 1) / Float(segments) * 2.0 * Float.pi
            let p0 = (rot * SIMD4<Float>(cos(a0) * radius, 0, sin(a0) * radius, 1)).xyz
            let p1 = (rot * SIMD4<Float>(cos(a1) * radius, 0, sin(a1) * radius, 1)).xyz
            arr.append(CosmicLineVertexGPU(posPad: SIMD4(p0, 0), color: color))
            arr.append(CosmicLineVertexGPU(posPad: SIMD4(p1, 0), color: color))
        }
    }

    private func buildTier1MoonAndTheia() {
        var lines: [CosmicLineVertexGPU] = []
        // Moon orbit tilted 5.14 deg
        appendCircleLines(into: &lines, radius: 1.18, segments: 128, tiltXDeg: 5.14, color: SIMD4(0.51, 0.85, 0.82, 0.42))
        // Subtle Roche limit reference ring
        appendCircleLines(into: &lines, radius: 0.56, segments: 96, tiltXDeg: 5.14, color: SIMD4(0.98, 0.56, 0.24, 0.25))
        moonOrbitCount = lines.count
        moonOrbitVB = device.makeBuffer(bytes: lines, length: lines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!

        // 1,100 glowing molten silicate debris particles orbiting proto-Earth (Theia impact ring)
        var rng = DeterministicRNG(seed: 4510_0001)
        var pts: [CosmicPointVertexGPU] = []
        pts.reserveCapacity(1100)
        for _ in 0..<1100 {
            let r = rng.range(0.42, 1.24)
            let ang = rng.range(0, 2.0 * Float.pi)
            let y = rng.gaussian() * 0.045 * (0.4 + r * 0.5)
            let hot = max(0.0, 1.0 - (r - 0.42) / 0.82)
            let c = simd_mix(SIMD3<Float>(0.78, 0.56, 0.44), SIMD3<Float>(1.0, 0.62, 0.22), SIMD3(repeating: hot))
            let sz = rng.range(1.6, 4.4)
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(cos(ang) * r, y, sin(ang) * r, sz),
                                            colKind: SIMD4(c, hot > 0.5 ? 0.0 : 2.0)))
        }
        theiaDebrisCount = pts.count
        theiaDebrisVB = device.makeBuffer(bytes: pts, length: pts.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!
    }

    private func buildTier2SolarSystem() {
        var lines: [CosmicLineVertexGPU] = []
        var earthLines: [CosmicLineVertexGPU] = []
        for p in CosmicScaleCatalog.planets {
            if p.isEarth {
                appendCircleLines(into: &earthLines, radius: p.orbitRadius, segments: 128, tiltXDeg: p.inclinationDeg,
                                  color: SIMD4(0.506, 0.847, 0.816, 0.78))
            } else {
                appendCircleLines(into: &lines, radius: p.orbitRadius, segments: 128, tiltXDeg: p.inclinationDeg,
                                  color: SIMD4(0.75, 0.82, 0.92, 0.26))
            }
        }
        // Subtle Frost Line (~2.7 AU) marker between Mars & Jupiter
        appendCircleLines(into: &lines, radius: 3.05, segments: 96, tiltXDeg: 0, color: SIMD4(0.42, 0.78, 0.96, 0.16))
        planetOrbitsCount = lines.count
        planetOrbitsVB = device.makeBuffer(bytes: lines, length: lines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!
        earthOrbitHighlightCount = earthLines.count
        earthOrbitHighlightVB = device.makeBuffer(bytes: earthLines, length: earthLines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!

        // Unit-radius Tiffany-cyan observatory focus reticle around Earth (scaled dynamically to Earth's live radius!)
        var retLines: [CosmicLineVertexGPU] = []
        appendCircleLines(into: &retLines, radius: 1.0, segments: 64, color: SIMD4(0.506, 0.95, 0.89, 0.95))
        appendCircleLines(into: &retLines, radius: 1.38, segments: 64, color: SIMD4(0.506, 0.92, 0.86, 0.36))
        let tickCol = SIMD4<Float>(0.62, 0.98, 0.93, 0.98)
        let rIn: Float = 1.12, rOut: Float = 1.72
        let dirs: [SIMD3<Float>] = [SIMD3(1, 0, 0), SIMD3(-1, 0, 0), SIMD3(0, 0, 1), SIMD3(0, 0, -1)]
        for dir in dirs {
            retLines.append(CosmicLineVertexGPU(posPad: SIMD4(dir * rIn, 0), color: tickCol))
            retLines.append(CosmicLineVertexGPU(posPad: SIMD4(dir * rOut, 0), color: tickCol))
        }
        earthTargetRingCount = retLines.count
        earthTargetRingVB = device.makeBuffer(bytes: retLines, length: retLines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!

        // Asteroid Belt (r = 2.86..3.28) + Kuiper Belt (r = 7.45..8.85)
        let pScale = DevicePerformanceProfile.cosmicParticleScale
        let astCount = Int(Float(1300) * pScale)
        let kuiperCount = Int(Float(1900) * pScale)
        var rng = DeterministicRNG(seed: 4567_0002)
        var belt: [CosmicPointVertexGPU] = []
        belt.reserveCapacity(astCount + kuiperCount)
        for _ in 0..<astCount {
            let r = rng.range(2.86, 3.28)
            let ang = rng.range(0, 2.0 * Float.pi)
            let y = rng.gaussian() * 0.075
            let shade = rng.range(0.55, 0.95)
            belt.append(CosmicPointVertexGPU(posSize: SIMD4(cos(ang) * r, y, sin(ang) * r, rng.range(1.2, 2.5)),
                                             colKind: SIMD4(0.84 * shade, 0.76 * shade, 0.64 * shade, 2.0)))
        }
        for _ in 0..<kuiperCount {
            let r = rng.range(7.40, 8.85)
            let ang = rng.range(0, 2.0 * Float.pi)
            let y = rng.gaussian() * 0.22
            let shade = rng.range(0.50, 0.95)
            belt.append(CosmicPointVertexGPU(posSize: SIMD4(cos(ang) * r, y, sin(ang) * r, rng.range(1.3, 2.8)),
                                             colKind: SIMD4(0.58 * shade, 0.80 * shade, 0.96 * shade, 2.0)))
        }
        solarBeltsCount = belt.count
        solarBeltsVB = device.makeBuffer(bytes: belt, length: belt.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!

        // Protoplanetary swirling dust & chondrule clumps for Genesis mode (-4.57 Ga)
        let protoTotal = Int(Float(2600) * pScale)
        var proto: [CosmicPointVertexGPU] = []
        proto.reserveCapacity(protoTotal)
        for _ in 0..<protoTotal {
            let r = rng.range(0.65, 7.6)
            let ang = rng.range(0, 2.0 * Float.pi)
            let y = rng.gaussian() * (0.04 + r * 0.032)
            let warm = max(0.0, 1.0 - r / 6.8)
            let c = simd_mix(SIMD3<Float>(0.45, 0.72, 0.88), SIMD3<Float>(1.0, 0.78, 0.34), SIMD3(repeating: warm))
            proto.append(CosmicPointVertexGPU(posSize: SIMD4(cos(ang) * r, y, sin(ang) * r, rng.range(1.6, 4.2)),
                                              colKind: SIMD4(c, 0.0)))
        }
        protoDustCount = proto.count
        protoDustVB = device.makeBuffer(bytes: proto, length: proto.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!
    }

    private func buildTier3NearbyStars() {
        var pts: [CosmicPointVertexGPU] = []
        var lines: [CosmicLineVertexGPU] = []

        // Central Sun beacon
        pts.append(CosmicPointVertexGPU(posSize: SIMD4(0, 0, 0, 11.5), colKind: SIMD4(1.0, 0.92, 0.62, 3.0)))

        // Real Hipparcos / Gaia DR3 3D stars + vertical projection stems onto equatorial plane
        for st in CosmicScaleCatalog.nearbyStars {
            let p = st.position3D
            let isOrion = (st.id == "orion_m42")
            let sz: Float = isOrion ? 26.0 : (4.8 + st.brightness * 3.8)
            let kind: Float = isOrion ? 1.0 : (st.showLabel ? 3.0 : 0.0)
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(p, sz), colKind: SIMD4(st.color, kind)))

            // Delicate vertical stem onto y=0 plane for immediate 3D spatial depth perception
            if st.showLabel {
                let foot = SIMD3<Float>(p.x, 0, p.z)
                lines.append(CosmicLineVertexGPU(posPad: SIMD4(p, 0), color: SIMD4(st.color, 0.34)))
                lines.append(CosmicLineVertexGPU(posPad: SIMD4(foot, 0), color: SIMD4(st.color, 0.06)))
            }
        }

        // Subtle Orion-Arm field stars + star-forming molecular cloud wisps
        var rng = DeterministicRNG(seed: 1838_0003)
        let fieldStarTotal = Int(Float(1800) * DevicePerformanceProfile.cosmicParticleScale)
        for i in 0..<fieldStarTotal {
            let u = rng.range(-1, 1)
            let phi = rng.range(0, 2.0 * Float.pi)
            let s = sqrt(max(0, 1.0 - u * u))
            let r = pow(rng.nextFloat(), 0.55) * 7.8 + 1.0
            let pos = SIMD3<Float>(r * s * cos(phi), r * u * 0.55, r * s * sin(phi))
            let tint = rng.nextFloat()
            let col: SIMD3<Float> = tint < 0.25 ? SIMD3(0.68, 0.84, 1.0)
                                  : (tint < 0.72 ? SIMD3(0.98, 0.96, 0.90) : SIMD3(1.0, 0.72, 0.48))
            let isCloud = (i < 42)
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(pos, isCloud ? rng.range(18.0, 36.0) : rng.range(1.2, 2.8)),
                                            colKind: SIMD4(isCloud ? SIMD3(0.45, 0.62, 0.92) * 0.22 : col * 0.72, isCloud ? 1.0 : 0.0)))
        }

        // Logarithmic distance calibration rings: 10 ly (r=2.67), 100 ly (r=4.59), 1,000 ly (r=6.51)
        let r10: Float = Float(0.75 + log10(10.0) * 1.92)
        let r100: Float = Float(0.75 + log10(100.0) * 1.92)
        let r1000: Float = Float(0.75 + log10(1000.0) * 1.92)
        appendCircleLines(into: &lines, radius: r10, segments: 96, color: SIMD4(0.51, 0.85, 0.82, 0.32))
        appendCircleLines(into: &lines, radius: r100, segments: 128, color: SIMD4(0.46, 0.74, 0.96, 0.24))
        appendCircleLines(into: &lines, radius: r1000, segments: 144, color: SIMD4(0.46, 0.64, 0.96, 0.16))

        nearbyStarsCount = pts.count
        nearbyStarsVB = device.makeBuffer(bytes: pts, length: pts.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!
        nearbyLinesCount = lines.count
        nearbyLinesVB = device.makeBuffer(bytes: lines, length: lines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!
    }

    private func buildTier4MilkyWay() {
        var rng = DeterministicRNG(seed: 26670_0004)
        let total = Int(Float(30_000) * DevicePerformanceProfile.cosmicParticleScale)
        var pts: [CosmicPointVertexGPU] = []
        pts.reserveCapacity(total + 2)

        // Sgr A* radiant central supermassive black hole accretion beacon
        pts.append(CosmicPointVertexGPU(posSize: SIMD4(0, 0, 0, 14.0), colKind: SIMD4(1.0, 0.88, 0.56, 3.0)))
        // Solar System cyan marker at 26,670 ly along Orion Spur
        pts.append(CosmicPointVertexGPU(posSize: SIMD4(sunGalacticPos, 9.5), colKind: SIMD4(0.51, 0.94, 0.88, 3.0)))

        let barAngle: Float = 0.48
        let cb = cos(barAngle), sb = sin(barAngle)

        for i in 0..<total {
            let p = rng.nextFloat()
            var pos = SIMD3<Float>.zero
            var col = SIMD3<Float>(1, 1, 1)
            var sz: Float = 1.8
            var kind: Float = 0.0

            if p < 0.20 {
                // Galactic Bulge & Central Stellar Bar (old warm golden/amber stars)
                let bx = rng.gaussian() * 0.20
                let bz = rng.gaussian() * 0.075
                let by = rng.gaussian() * 0.055
                pos = SIMD3(bx * cb - bz * sb, by, bx * sb + bz * cb)
                let coreHot = exp(-simd_length(pos) * 5.0)
                col = simd_mix(SIMD3<Float>(0.98, 0.76, 0.44), SIMD3<Float>(1.0, 0.96, 0.84), SIMD3(repeating: coreHot))
                sz = rng.range(1.4, 3.4)
            } else if p < 0.88 {
                // 4 Major Barred-Spiral Arms (Perseus, Scutum-Centaurus, Sagittarius-Carina, Norma-Outer) + Orion Spur
                let armIdx = i % 4
                let armBase = Float(armIdx) * (Float.pi * 0.5) + (armIdx % 2 == 1 ? 0.28 : 0.0)
                let t = pow(rng.nextFloat(), 0.74) // radial distance 0.14 .. 1.02
                let r = 0.14 + t * 0.88
                let wind = 3.9 * log(max(0.08, r / 0.14))
                let spread = (0.09 + 0.14 * t) * rng.gaussian()
                let theta = armBase + wind + spread
                let thickness = (0.022 + 0.026 * (1.0 - t)) * rng.gaussian()
                pos = SIMD3(cos(theta) * r, thickness, sin(theta) * r)

                let spec = rng.nextFloat()
                if spec < 0.014 {
                    // Subtle rosy H-II star-forming nebulae knots along spiral arms
                    col = SIMD3(0.96, 0.42, 0.66) * 0.72
                    sz = rng.range(3.2, 5.8)
                    kind = 1.0
                } else if spec < 0.075 {
                    // Soft luminous blue-white spiral star-cloud mist filling the arms
                    col = SIMD3(0.42, 0.66, 0.98) * 0.24
                    sz = rng.range(5.5, 11.0)
                    kind = 1.0
                } else if spec < 0.42 {
                    // Young luminous O/B blue-white spiral stars
                    col = SIMD3(0.64, 0.84, 1.00)
                    sz = rng.range(1.2, 2.7)
                } else if spec < 0.78 {
                    col = SIMD3(0.95, 0.96, 1.00)
                    sz = rng.range(1.0, 2.1)
                } else {
                    col = SIMD3(1.00, 0.86, 0.64)
                    sz = rng.range(1.0, 2.0)
                }
            } else {
                // Diffuse Galactic Disk & Globular Halo
                let r = pow(rng.nextFloat(), 0.65) * 1.08
                let theta = rng.range(0, 2.0 * Float.pi)
                let y = rng.gaussian() * (p > 0.96 ? 0.28 : 0.065)
                pos = SIMD3(cos(theta) * r, y, sin(theta) * r)
                col = p > 0.96 ? SIMD3(0.96, 0.86, 0.70) * 0.75 : SIMD3(0.76, 0.84, 0.98) * 0.65
                sz = rng.range(1.0, 2.0)
            }

            pts.append(CosmicPointVertexGPU(posSize: SIMD4(pos, sz), colKind: SIMD4(col, kind)))
        }

        milkyWayStarsCount = pts.count
        milkyWayStarsVB = device.makeBuffer(bytes: pts, length: pts.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!

        // Solar System orbit circle (26,670 ly radius) + cyan marker reticle around Sun's position
        var rLines: [CosmicLineVertexGPU] = []
        let rSun = hypot(sunGalacticPos.x, sunGalacticPos.z)
        appendCircleLines(into: &rLines, radius: rSun, segments: 128, color: SIMD4(0.51, 0.85, 0.82, 0.28))
        // Small crosshair reticle around Sun
        let d: Float = 0.065
        let s = sunGalacticPos
        let cyan = SIMD4<Float>(0.51, 0.94, 0.88, 0.90)
        rLines.append(CosmicLineVertexGPU(posPad: SIMD4(s + SIMD3(-d, 0, 0), 0), color: cyan))
        rLines.append(CosmicLineVertexGPU(posPad: SIMD4(s + SIMD3( d, 0, 0), 0), color: cyan))
        rLines.append(CosmicLineVertexGPU(posPad: SIMD4(s + SIMD3(0, 0, -d), 0), color: cyan))
        rLines.append(CosmicLineVertexGPU(posPad: SIMD4(s + SIMD3(0, 0,  d), 0), color: cyan))
        milkyWayReticleCount = rLines.count
        milkyWayReticleVB = device.makeBuffer(bytes: rLines, length: rLines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!
    }

    private func buildTier5LocalGroupAndLaniakea() {
        var pts: [CosmicPointVertexGPU] = []
        var lines: [CosmicLineVertexGPU] = []
        var rng = DeterministicRNG(seed: 2014_0005)

        let nodes = CosmicScaleCatalog.localGroupAndLaniakea
        let greatAttractor = nodes.first(where: { $0.id == "great_attractor" })?.position3D ?? SIMD3(-4.8, -0.8, -0.9)
        let virgo = nodes.first(where: { $0.id == "virgo" })?.position3D ?? SIMD3(-0.85, -0.15, 3.7)
        let m31 = nodes.first(where: { $0.id == "m31" })?.position3D ?? SIMD3(1.5, 0.36, -0.65)

        // Major real galaxies & galaxy clusters
        for g in nodes {
            let p = g.position3D
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(p, 7.0 + g.size * 5.8), colKind: SIMD4(g.color, 1.0)))
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(p, 3.4 + g.size * 1.4), colKind: SIMD4(SIMD3(1.0, 0.98, 0.92), g.showLabel ? 3.0 : 0.0)))
        }

        // Approach vector Milky Way <-> Andromeda (2.54 Mly, 110 km/s)
        lines.append(CosmicLineVertexGPU(posPad: SIMD4(0, 0, 0, 0), color: SIMD4(0.51, 0.90, 0.86, 0.72)))
        lines.append(CosmicLineVertexGPU(posPad: SIMD4(m31, 0), color: SIMD4(1.0, 0.86, 0.56, 0.72)))

        // Laniakea Gravitational Flowlines (96 curved 3D streamlines channeling into Virgo & Great Attractor)
        for f in 0..<96 {
            let phi = rng.range(0, 2.0 * Float.pi)
            let cost = rng.range(-0.65, 0.65)
            let sint = sqrt(max(0, 1.0 - cost * cost))
            let rStart = rng.range(3.8, 6.8)
            let p0 = SIMD3<Float>(rStart * sint * cos(phi), rStart * cost * 0.62, rStart * sint * sin(phi))
            let attract = (f % 3 == 0) ? virgo : greatAttractor
            let midBase = (p0 + attract) * 0.5
            let ctrl = midBase + SIMD3<Float>(rng.gaussian() * 1.25, rng.gaussian() * 0.65, rng.gaussian() * 1.25)

            let steps = 18
            for st in 0..<steps {
                let t0 = Float(st) / Float(steps)
                let t1 = Float(st + 1) / Float(steps)
                let a = quadBezier(p0, ctrl, attract, t0)
                let b = quadBezier(p0, ctrl, attract, t1)
                let c0 = simd_mix(SIMD4<Float>(0.34, 0.46, 0.88, 0.06), SIMD4<Float>(0.98, 0.58, 0.76, 0.44), SIMD4(repeating: t0))
                let c1 = simd_mix(SIMD4<Float>(0.34, 0.46, 0.88, 0.06), SIMD4<Float>(0.98, 0.58, 0.76, 0.44), SIMD4(repeating: t1))
                lines.append(CosmicLineVertexGPU(posPad: SIMD4(a, 0), color: c0))
                lines.append(CosmicLineVertexGPU(posPad: SIMD4(b, 0), color: c1))

                // Populate faint background galaxies strictly along the Laniakea gravitational streams
                if st % 2 == 0 {
                    let jitter = SIMD3<Float>(rng.gaussian(), rng.gaussian(), rng.gaussian()) * 0.24
                    let gPos = a + jitter
                    let gCol = simd_mix(SIMD3<Float>(0.68, 0.78, 1.0), SIMD3<Float>(1.0, 0.82, 0.56), SIMD3(repeating: t0))
                    pts.append(CosmicPointVertexGPU(posSize: SIMD4(gPos, rng.range(1.3, 3.2)), colKind: SIMD4(gCol, 0.0)))
                }
            }
        }

        // Additional faint Laniakea field galaxies around the major superclusters
        let laniakeaFieldTotal = Int(Float(1800) * DevicePerformanceProfile.cosmicParticleScale)
        for _ in 0..<laniakeaFieldTotal {
            let anchor = nodes[Int(rng.nextUInt64() % UInt64(nodes.count))]
            let spread: Float = anchor.isCluster ? 1.15 : 0.65
            let p = anchor.position3D + SIMD3<Float>(rng.gaussian(), rng.gaussian() * 0.65, rng.gaussian()) * spread
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(p, rng.range(1.1, 2.8)), colKind: SIMD4(anchor.color * 0.82, 0.0)))
        }

        laniakeaPointsCount = pts.count
        laniakeaPointsVB = device.makeBuffer(bytes: pts, length: pts.count * MemoryLayout<CosmicPointVertexGPU>.stride, options: .storageModeShared)!
        laniakeaFlowCount = lines.count
        laniakeaFlowVB = device.makeBuffer(bytes: lines, length: lines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!
    }

    private func buildTier6CosmicWeb() {
        var rng = DeterministicRNG(seed: 13800_0006)
        // Generate 84 supercluster nodes distributed inside unit sphere (radius 0.92) leaving realistic Cosmic Voids
        var seeds: [SIMD3<Float>] = [SIMD3(0, 0, 0)] // Laniakea / Our Supercluster at center
        var attempts = 0
        while seeds.count < 84 && attempts < 4000 {
            attempts += 1
            let p = SIMD3<Float>(rng.range(-0.92, 0.92), rng.range(-0.92, 0.92), rng.range(-0.92, 0.92))
            let r = simd_length(p)
            if r > 0.92 || r < 0.14 { continue }
            // Enforce minimum void spacing so cosmic voids remain authentically empty!
            var tooClose = false
            for s in seeds {
                if simd_distance(p, s) < 0.25 { tooClose = true; break }
            }
            if !tooClose { seeds.append(p) }
        }

        var lines: [CosmicLineVertexGPU] = []
        var pts: [CosmicPointVertexGPU] = []
        pts.reserveCapacity(8500)

        // Bright golden-rose supercluster nodes
        for (idx, s) in seeds.enumerated() {
            let isHome = (idx == 0)
            let c = isHome ? SIMD3<Float>(0.51, 0.92, 0.88) : SIMD3<Float>(1.0, 0.78, 0.44)
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(s, isHome ? 13.0 : rng.range(6.5, 11.5)), colKind: SIMD4(c, 1.0)))
            pts.append(CosmicPointVertexGPU(posSize: SIMD4(s, isHome ? 6.0 : rng.range(2.6, 4.4)), colKind: SIMD4(SIMD3(1.0, 0.96, 0.90), 0.0)))
        }

        // Connect neighboring nodes within filament threshold (< 0.48) with curved multi-segment dark-matter filaments
        for i in 0..<seeds.count {
            for j in (i + 1)..<seeds.count {
                let d = simd_distance(seeds[i], seeds[j])
                if d < 0.47 {
                    let a = seeds[i], b = seeds[j]
                    let mid = (a + b) * 0.5 + SIMD3<Float>(rng.gaussian(), rng.gaussian(), rng.gaussian()) * 0.055
                    let segs = 8
                    let strength = max(0.25, 1.0 - d / 0.47)
                    for k in 0..<segs {
                        let t0 = Float(k) / Float(segs)
                        let t1 = Float(k + 1) / Float(segs)
                        let p0 = quadBezier(a, mid, b, t0)
                        let p1 = quadBezier(a, mid, b, t1)
                        // Hot golden-rose at supercluster junctions, luminous electric violet-blue along filament bridges
                        let end0 = abs(t0 - 0.5) * 2.0
                        let end1 = abs(t1 - 0.5) * 2.0
                        let col0 = simd_mix(SIMD4<Float>(0.50, 0.40, 0.98, 0.58 * strength),
                                            SIMD4<Float>(1.00, 0.72, 0.42, 0.90 * strength), SIMD4(repeating: end0 * end0))
                        let col1 = simd_mix(SIMD4<Float>(0.50, 0.40, 0.98, 0.58 * strength),
                                            SIMD4<Float>(1.00, 0.72, 0.42, 0.90 * strength), SIMD4(repeating: end1 * end1))
                        lines.append(CosmicLineVertexGPU(posPad: SIMD4(p0, 0), color: col0))
                        lines.append(CosmicLineVertexGPU(posPad: SIMD4(p1, 0), color: col1))

                        // Volumetric dark-matter filament glow puffs along each bridge (IllustrisTNG look!)
                        if k % 2 == 1 {
                            let puffCol = simd_mix(SIMD3<Float>(0.42, 0.28, 0.88),
                                                   SIMD3<Float>(0.96, 0.52, 0.34), SIMD3(repeating: end0 * end0)) * (0.24 * strength)
                            pts.append(CosmicPointVertexGPU(posSize: SIMD4(p0, 7.5 + strength * 6.5), colKind: SIMD4(puffCol, 1.0)))
                        }
                    }

                    // Scatter galaxy clusters & halos densely along each filament
                    let nGal = Int(16 + strength * 22)
                    for _ in 0..<nGal {
                        let t = rng.nextFloat()
                        let base = quadBezier(a, mid, b, t)
                        let radSpread: Float = 0.024 + (1.0 - abs(t - 0.5) * 2.0) * 0.022
                        let gp = base + SIMD3<Float>(rng.gaussian(), rng.gaussian(), rng.gaussian()) * radSpread
                        let hot = pow(abs(t - 0.5) * 2.0, 1.4)
                        let gc = simd_mix(SIMD3<Float>(0.56, 0.48, 0.98), SIMD3<Float>(1.0, 0.82, 0.52), SIMD3(repeating: hot))
                        pts.append(CosmicPointVertexGPU(posSize: SIMD4(gp, rng.range(1.2, 3.1)), colKind: SIMD4(gc, 0.0)))
                    }
                }
            }
        }

        // BAO (~490 Mly) standard-ruler calibration circle
        appendCircleLines(into: &lines, radius: 0.24, segments: 96, color: SIMD4(0.51, 0.85, 0.82, 0.45))

        cosmicWebLinesCount = lines.count
        cosmicWebLinesVB = device.makeBuffer(bytes: lines, length: max(32, lines.count * MemoryLayout<CosmicLineVertexGPU>.stride), options: .storageModeShared)!
        cosmicWebNodesCount = pts.count
        cosmicWebNodesVB = device.makeBuffer(bytes: pts, length: max(32, pts.count * MemoryLayout<CosmicPointVertexGPU>.stride), options: .storageModeShared)!
    }

    private func buildTier7HorizonRings() {
        var lines: [CosmicLineVertexGPU] = []
        // 3 orthogonal subtle celestial horizon meridians wrapping the 93 Gly CMB sphere (r = 1.02)
        appendCircleLines(into: &lines, radius: 1.025, segments: 128, tiltXDeg: 0, tiltZDeg: 0, color: SIMD4(0.45, 0.84, 1.0, 0.34))
        appendCircleLines(into: &lines, radius: 1.025, segments: 128, tiltXDeg: 90, tiltZDeg: 0, color: SIMD4(0.45, 0.84, 1.0, 0.16))
        appendCircleLines(into: &lines, radius: 1.025, segments: 128, tiltXDeg: 90, tiltZDeg: 90, color: SIMD4(0.45, 0.84, 1.0, 0.16))
        horizonRingsCount = lines.count
        horizonRingsVB = device.makeBuffer(bytes: lines, length: lines.count * MemoryLayout<CosmicLineVertexGPU>.stride, options: .storageModeShared)!
    }

    // MARK: - Render Multi-Scale Cosmic Tiers (s in 0.0 .. 8.0)

    func encodeCosmicTiers(enc: MTLRenderCommandEncoder,
                           uniforms: inout UniformsGPU,
                           viewProj: simd_float4x4,
                           orbitRot: simd_float4x4,
                           sphereVB: MTLBuffer,
                           sphereIB: MTLBuffer,
                           sphereIndexCount: Int,
                           depthRW: MTLDepthStencilState,
                           depthRO: MTLDepthStencilState,
                           depthNoZ: MTLDepthStencilState,
                           cosmicScale s: Double,
                           genesisLinked: Bool,
                           animTime: Float,
                           lang: AppLang,
                           viewSize: CGSize) -> [CosmicScreenLabel] {
        guard s > 0.08 else { return [] }

        let genesisF: Float = genesisLinked ? 1.0 : 0.0
        var labels: [CosmicScreenLabel] = []

        func projectLabel(_ localPos: SIMD3<Float>,
                          tierModel: simd_float4x4,
                          id: String,
                          title: String,
                          subtitle: String,
                          accentHex: UInt32,
                          alpha: Double,
                          prominent: Bool = false) {
            guard alpha > 0.02, viewSize.width > 100, viewSize.height > 100 else { return }
            let clip = viewProj * tierModel * SIMD4<Float>(localPos, 1.0)
            guard clip.w > 0.25 else { return }
            let ndc = clip.xyz / clip.w
            guard ndc.x > -0.94 && ndc.x < 0.94 && ndc.y > -0.88 && ndc.y < 0.88 && ndc.z >= 0 && ndc.z <= 1.0 else { return }
            let sx = CGFloat(ndc.x * 0.5 + 0.5) * viewSize.width
            let sy = CGFloat(0.5 - ndc.y * 0.5) * viewSize.height
            labels.append(CosmicScreenLabel(id: id, title: title, subtitle: subtitle,
                                            position: CGPoint(x: sx, y: sy),
                                            accentHex: accentHex, alpha: min(1.0, alpha), prominent: prominent))
        }

        let earthState = CosmicSceneLayer.earthWorldState(cosmicScale: s, animTime: animTime, orbitRot: orbitRot)

        // ====================================================================
        // TIER 1: Earth–Moon System & Hadean Birth (Theia Debris Disk)
        // Active s: 0.28 .. 1.38 (anchor 1.0) — blossoms cleanly right after Earth locks dead-center!
        // ====================================================================
        let a1 = envelope(s, inStart: 0.28, peakStart: 0.68, peakEnd: 1.15, outEnd: 1.38)
        if a1 > 0.004 {
            let sc1 = Float(pow(3.6, 1.0 - s)) * 1.18
            let tierM = translationMat(earthState.worldPos) * orbitRot * scaleMatrix(sc1)
            let moonAng = animTime * 0.38 + 0.85
            let tiltM = rotX(5.14 * Float.pi / 180.0)
            let moonLocal = (tiltM * SIMD4<Float>(cos(moonAng) * 1.18, 0, sin(moonAng) * 1.18, 1)).xyz

            // Moon orbital line
            enc.setRenderPipelineState(lineAlphaPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uLine = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                colorA: SIMD4(1, 1, 1, a1), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(moonOrbitVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uLine, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: moonOrbitCount)

            // In Genesis mode, swirling molten Theia impact Roche debris ring & sparks!
            let theiaAlpha = a1 * genesisF * smoothstepF(0.60, 0.95, Float(s))
            if theiaAlpha > 0.01 {
                let diskM = tierM * tiltM * scaleMatrix(1.18)
                enc.setRenderPipelineState(diskAddPipeline)
                enc.setDepthStencilState(depthRO)
                enc.setCullMode(.none)
                var uDisk = CosmicObjectUniformsGPU(mvp: viewProj * diskM, model: diskM,
                                                    colorA: SIMD4(1, 1, 1, theiaAlpha * 0.92),
                                                    colorB: SIMD4(0, 0, 0, 1.0), // diskType 1 = Theia ring
                                                    extra: SIMD4(animTime, genesisF, 0, 0))
                enc.setVertexBuffer(diskXZVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                enc.setFragmentBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)

                // Molten debris particles rotating with the ring
                let debM = tierM * tiltM * rotY(animTime * 0.25)
                enc.setRenderPipelineState(pointAddPipeline)
                enc.setDepthStencilState(depthRO)
                var uPts = CosmicObjectUniformsGPU(mvp: viewProj * debM, model: debM,
                                                   colorA: SIMD4(1, 1, 1, theiaAlpha * 0.85),
                                                   colorB: .zero, extra: SIMD4(animTime, genesisF, 0.85, 0))
                enc.setVertexBuffer(theiaDebrisVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uPts, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: theiaDebrisCount)
            }

            // Procedural 3D Cratered / Volcanic Moon
            let moonM = tierM * translationMat(moonLocal) * rotY(moonAng) * scaleMatrix(0.115)
            enc.setRenderPipelineState(bodyAlphaPipeline)
            enc.setDepthStencilState(depthRW)
            enc.setCullMode(.back)
            var uMoon = CosmicObjectUniformsGPU(mvp: viewProj * moonM, model: moonM,
                                                colorA: SIMD4(1, 1, 1, a1),
                                                colorB: SIMD4(0, 0, 0, 1.0), // bodyType 1 = Moon
                                                extra: SIMD4(animTime, theiaAlpha, 0, 0))
            enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uMoon, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.setFragmentBytes(&uMoon, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)

            // Tier 1 screen labels
            if s < 1.38 {
                let moonTitle = theiaAlpha > 0.35
                    ? pick(lang, "원시 달 응집", "Proto-Moon Accretion", "原始月の凝集")
                    : pick(lang, "달 (Moon)", "The Moon", "月 (Moon)")
                projectLabel(moonLocal + SIMD3(0, 0.16, 0), tierModel: tierM, id: "t1_moon",
                             title: moonTitle, subtitle: "384,400 km · 1.28 ls",
                             accentHex: 0xFB923C, alpha: Double(a1), prominent: true)
                if theiaAlpha > 0.35 {
                    projectLabel(SIMD3(0.65, 0.08, 0.55), tierModel: tierM, id: "t1_theia",
                                 title: pick(lang, "테이아 충돌 파편 원반", "Theia Impact Debris Disk", "テイア衝突破片円盤"),
                                 subtitle: "-4.51 Ga", accentHex: 0xFBBF24, alpha: Double(theiaAlpha))
                }
            }
        }

        // ====================================================================
        // TIER 2: Solar System & ALMA HL Tauri Protoplanetary Disk
        // Active s: 1.08 .. 3.18 (anchor 2.0) — Smooth Focus Swing from Sun -> Earth (1.0 AU) over s: 1.98 -> 1.36!
        // Finishes sweeping cleanly off-screen before Earth–Moon anchor (s = 1.00) with zero lingering ghosts!
        // ====================================================================
        let a2 = envelope(s, inStart: 1.08, peakStart: 1.38, peakEnd: 2.50, outEnd: 3.18)
        if a2 > 0.004 {
            let sc2 = CosmicSceneLayer.tier2Scale(forScale: s)
            let earthLocal = CosmicSceneLayer.tier2EarthLocalPos(animTime: animTime)
            let focusT = earthState.focusT
            let tierM = orbitRot * scaleMatrix(sc2) * translationMat(-earthLocal * focusT)
            let protoBlend = genesisF * smoothstepF(1.52, 1.92, Float(s))
            let planetBlend = 1.0 - protoBlend * 0.72

            // 1. Central 3D Sun (or hotter protostar core in Genesis mode) — sweeps cleanly aside as focus locks onto Earth!
            let sunScale: Float = 0.52 + protoBlend * 0.14
            let sunM = tierM * rotY(animTime * 0.15) * scaleMatrix(sunScale)
            enc.setRenderPipelineState(bodyAlphaPipeline)
            enc.setDepthStencilState(depthRW)
            enc.setCullMode(.back)
            var uSun = CosmicObjectUniformsGPU(mvp: viewProj * sunM, model: sunM,
                                               colorA: SIMD4(1, 1, 1, a2),
                                               colorB: SIMD4(0, 0, 0, 0.0), // bodyType 0 = Sun
                                               extra: SIMD4(animTime, protoBlend, 0, 0))
            enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uSun, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.setFragmentBytes(&uSun, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)

            // 2. ALMA HL Tauri Protoplanetary Disk (Genesis mode)
            if protoBlend > 0.02 {
                let diskM = tierM * scaleMatrix(7.45)
                enc.setRenderPipelineState(diskAddPipeline)
                enc.setDepthStencilState(depthRO)
                enc.setCullMode(.none)
                var uDisk = CosmicObjectUniformsGPU(mvp: viewProj * diskM, model: diskM,
                                                    colorA: SIMD4(1, 1, 1, a2 * protoBlend * 0.94),
                                                    colorB: SIMD4(0, 0, 0, 0.0), // diskType 0 = HL Tauri
                                                    extra: SIMD4(animTime, protoBlend, 0, 0))
                enc.setVertexBuffer(diskXZVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                enc.setFragmentBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)

                // Swirling proto-dust grains
                let dustM = tierM * rotY(animTime * 0.08)
                enc.setRenderPipelineState(pointAddPipeline)
                enc.setDepthStencilState(depthRO)
                var uDust = CosmicObjectUniformsGPU(mvp: viewProj * dustM, model: dustM,
                                                    colorA: SIMD4(1, 1, 1, a2 * protoBlend * 0.65),
                                                    colorB: .zero, extra: SIMD4(animTime, protoBlend, 0.9, 0))
                enc.setVertexBuffer(protoDustVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uDust, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: protoDustCount)
            }

            // 3. Keplerian Planet Orbits & Asteroid / Kuiper Belts
            enc.setRenderPipelineState(lineAlphaPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uOrb = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                               colorA: SIMD4(1, 1, 1, a2 * max(0.32, planetBlend)),
                                               colorB: .zero, extra: .zero)
            enc.setVertexBuffer(planetOrbitsVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uOrb, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: planetOrbitsCount)

            // Earth's signature Tiffany-cyan 1.0 AU orbit highlight (kept crisp even in Genesis nebula so focus path reads clearly!)
            var uEarthOrb = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                    colorA: SIMD4(1, 1, 1, a2 * max(0.76, planetBlend)),
                                                    colorB: .zero, extra: .zero)
            enc.setVertexBuffer(earthOrbitHighlightVB, offset: 0, index: 0)
            enc.setVertexBytes(&uEarthOrb, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: earthOrbitHighlightCount)

            // Crisp Tiffany-cyan target reticle locked around Earth as focus glides from Sun -> Earth (1.0 AU)
            let targetAlpha = a2 * envelope(s, inStart: 1.24, peakStart: 1.44, peakEnd: 2.35, outEnd: 2.75)
            if targetAlpha > 0.01 {
                let earthLocalR = max(CosmicScaleCatalog.planets[2].bodyRadius, earthState.worldRadius / max(0.0005, sc2))
                let retScale = earthLocalR * (1.62 + 0.06 * sin(animTime * 2.4))
                let retM = tierM * translationMat(earthLocal) * rotY(-animTime * 0.42) * scaleMatrix(retScale)
                var uRet = CosmicObjectUniformsGPU(mvp: viewProj * retM, model: retM,
                                                   colorA: SIMD4(1, 1, 1, targetAlpha),
                                                   colorB: .zero, extra: .zero)
                enc.setVertexBuffer(earthTargetRingVB, offset: 0, index: 0)
                enc.setVertexBytes(&uRet, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: earthTargetRingCount)
            }

            if planetBlend > 0.2 {
                let beltM = tierM * rotY(animTime * 0.02)
                enc.setRenderPipelineState(pointAddPipeline)
                enc.setDepthStencilState(depthRO)
                var uBelt = CosmicObjectUniformsGPU(mvp: viewProj * beltM, model: beltM,
                                                    colorA: SIMD4(1, 1, 1, a2 * planetBlend * 0.72),
                                                    colorB: .zero, extra: SIMD4(animTime, 0, 0.85, 0))
                enc.setVertexBuffer(solarBeltsVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uBelt, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: solarBeltsCount)
            }

            // 4. All 8 Planets (+ Saturn Cassini Rings)
            // Note: For s < earthProxyHandoffScale (2.45), the REAL 3D Earth (Pass 2 globePipeline) is already
            // rendered at earthState.worldPos with zero mesh swap; Tier 2 draws only the tiny fading Earth speck for s >= 2.45!
            let sunWorld = (tierM * SIMD4<Float>(0, 0, 0, 1)).xyz
            for (idx, p) in CosmicScaleCatalog.planets.enumerated() {
                let angularRate = Float(0.32 / pow(max(0.24, p.periodYr), 0.42))
                let ang = p.phaseRad + animTime * angularRate
                let tilt = rotX(p.inclinationDeg * Float.pi / 180.0)
                let pLocal = (tilt * SIMD4<Float>(cos(ang) * p.orbitRadius, 0, sin(ang) * p.orbitRadius, 1)).xyz

                if !p.isEarth || s >= CosmicSceneLayer.earthProxyHandoffScale {
                    let pWorld = (tierM * SIMD4<Float>(pLocal, 1)).xyz
                    let dSun = sunWorld - pWorld
                    let toSunDir = (simd_length_squared(dSun) > 1e-6) ? simd_normalize(dSun) : SIMD3<Float>(0, 1, 0)

                    let bodyM = tierM * translationMat(pLocal) * rotY(animTime * 0.6 + Float(idx)) * scaleMatrix(p.bodyRadius)
                    enc.setRenderPipelineState(bodyAlphaPipeline)
                    enc.setDepthStencilState(depthRW)
                    enc.setCullMode(.back)
                    var uPlan = CosmicObjectUniformsGPU(mvp: viewProj * bodyM, model: bodyM,
                                                        colorA: SIMD4(p.color, p.isEarth ? a2 : (a2 * max(0.35, planetBlend))),
                                                        colorB: SIMD4(toSunDir, 2.0), // bodyType 2 = Planet; rgb = light dir to Sun
                                                        extra: SIMD4(animTime, p.isEarth ? genesisF : protoBlend, Float(idx), focusT))
                    enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
                    enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                    enc.setVertexBytes(&uPlan, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                    enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                    enc.setFragmentBytes(&uPlan, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
                    enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)

                    if p.hasRings {
                        let ringM = tierM * translationMat(pLocal) * rotX(26.7 * Float.pi / 180.0) * scaleMatrix(p.bodyRadius * 2.45)
                        enc.setRenderPipelineState(diskAlphaPipeline)
                        enc.setDepthStencilState(depthRO)
                        enc.setCullMode(.none)
                        var uRing = CosmicObjectUniformsGPU(mvp: viewProj * ringM, model: ringM,
                                                            colorA: SIMD4(1, 1, 1, a2 * max(0.35, planetBlend)),
                                                            colorB: SIMD4(0, 0, 0, 2.0), // diskType 2 = Saturn rings
                                                            extra: SIMD4(animTime, 0, 0, 0))
                        enc.setVertexBuffer(diskXZVB, offset: 0, index: 0)
                        enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                        enc.setVertexBytes(&uRing, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                        enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                        enc.setFragmentBytes(&uRing, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
                        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                    }
                }

                // Selective crisp labels with silky smoothstep fade envelopes (zero pop-in/pop-out!)
                let lbl2EarthA = Double(a2 * envelope(s, inStart: 1.28, peakStart: 1.44, peakEnd: 2.38, outEnd: 2.66))
                if p.isEarth && lbl2EarthA > 0.04 {
                    let effLocalR = max(p.bodyRadius, earthState.worldRadius / max(0.0005, sc2))
                    let earthTitle = genesisLinked
                        ? pick(lang, "원시 지구 (1.0 AU)", "Proto-Earth (1.0 AU)", "原始地球 (1.0 AU)")
                        : p.name(lang)
                    let earthSub = (focusT > 0.12 && focusT < 0.96)
                        ? pick(lang, "1.00 AU · 초점 이동", "1.00 AU · Focusing", "1.00 AU・焦点移動")
                        : "1.00 AU"
                    projectLabel(pLocal + SIMD3(0, effLocalR + 0.16, 0), tierModel: tierM, id: "t2_\(p.id)",
                                 title: earthTitle, subtitle: earthSub,
                                 accentHex: 0x81D8D0, alpha: lbl2EarthA, prominent: true)
                } else if !p.isEarth && (idx == 4 || idx == 5 || idx == 7) {
                    let lbl2PlanA = Double(a2 * envelope(s, inStart: 1.48, peakStart: 1.66, peakEnd: 2.38, outEnd: 2.66))
                    if lbl2PlanA > 0.04 {
                        projectLabel(pLocal + SIMD3(0, p.bodyRadius + 0.16, 0), tierModel: tierM, id: "t2_\(p.id)",
                                     title: p.name(lang), subtitle: String(format: "%.1f AU", p.au),
                                     accentHex: 0xF6D32D, alpha: lbl2PlanA, prominent: false)
                    }
                }
            }

            let lbl2SunA = Double(a2 * envelope(s, inStart: 1.38, peakStart: 1.60, peakEnd: 2.38, outEnd: 2.66))
            if lbl2SunA > 0.04 {
                let sunTitle = protoBlend > 0.45
                    ? pick(lang, "원시 태양 & HL Tauri형 원반", "Protostar & Protoplanetary Disk", "原始太陽・原始惑星系円盤")
                    : pick(lang, "태양 (Sun)", "The Sun", "太陽 (Sun)")
                projectLabel(SIMD3(0, 0.72, 0), tierModel: tierM, id: "t2_sun",
                             title: sunTitle, subtitle: protoBlend > 0.45 ? "-4.567 Ga (CAI)" : "99.86% M☉",
                             accentHex: 0xFBBF24, alpha: lbl2SunA, prominent: true)
            }
        }

        // ====================================================================
        // TIER 3: Local Interstellar Neighborhood & Orion Arm (Real Gaia DR3 3D)
        // Active s: 2.35 .. 4.18 (anchor 3.0)
        // ====================================================================
        let a3 = envelope(s, inStart: 2.35, peakStart: 2.82, peakEnd: 3.45, outEnd: 4.18)
        if a3 > 0.004 {
            let sc3 = Float(pow(3.5, 3.0 - s)) * 0.215
            let tierM = orbitRot * scaleMatrix(sc3)

            // Distance rings (10 / 100 / 1,000 ly) + 3D vertical stems
            enc.setRenderPipelineState(lineAlphaPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uLines = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                 colorA: SIMD4(1, 1, 1, a3), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(nearbyLinesVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uLines, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: nearbyLinesCount)

            // Real Gaia stars + Orion Nebula M42 + field stars
            enc.setRenderPipelineState(pointAddPipeline)
            enc.setDepthStencilState(depthRO)
            var uPts = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                               colorA: SIMD4(1, 1, 1, a3), colorB: .zero,
                                               extra: SIMD4(animTime, genesisF, 1.0, 0))
            enc.setVertexBuffer(nearbyStarsVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uPts, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: nearbyStarsCount)

            let lbl3A = Double(a3 * envelope(s, inStart: 2.58, peakStart: 2.84, peakEnd: 3.36, outEnd: 3.66))
            if lbl3A > 0.04 {
                projectLabel(.zero, tierModel: tierM, id: "t3_sol",
                             title: pick(lang, "태양계 (Sol)", "Solar System", "太陽系"),
                             subtitle: "0 ly", accentHex: 0xF6D32D, alpha: lbl3A, prominent: true)
                for st in CosmicScaleCatalog.nearbyStars where st.showLabel {
                    let distStr = st.distLy < 100 ? String(format: "%.1f ly", st.distLy) : "\(Int(st.distLy.rounded())) ly"
                    projectLabel(st.position3D, tierModel: tierM, id: "t3_\(st.id)",
                                 title: st.name(lang), subtitle: "\(distStr) · \(st.spectral)",
                                 accentHex: st.id == "orion_m42" ? 0xF472B6 : 0x38BDF8,
                                 alpha: lbl3A, prominent: st.id == "orion_m42" || st.id == "proxima")
                }
            }
        }

        // ====================================================================
        // TIER 4: Milky Way Galaxy (30,000 GPU Stars + Volumetric Barred Spiral + Sgr A*)
        // Active s: 3.18 .. 4.92 (anchor 4.0) — Smooth Focus Swing from Sgr A* -> Solar System (Orion Spur)!
        // ====================================================================
        let a4 = envelope(s, inStart: 3.18, peakStart: 3.72, peakEnd: 4.35, outEnd: 4.92)
        if a4 > 0.004 {
            let sc4 = Float(pow(3.6, 4.0 - s)) * 1.48
            let galSpin = rotY(animTime * 0.032)
            let galU = 1.0 - smoothstepF(3.22, 3.98, Float(s))
            let galFocus = 1.0 - pow(max(0.0, 1.0 - galU), 1.95)
            let tierM = orbitRot * scaleMatrix(sc4) * galSpin * translationMat(-sunGalacticPos * galFocus)

            // 1. Volumetric Barred Spiral Nebula Disk
            enc.setRenderPipelineState(diskAddPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uDisk = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                colorA: SIMD4(1, 1, 1, a4 * 0.88),
                                                colorB: SIMD4(0, 0, 0, 3.0), // diskType 3 = Milky Way
                                                extra: SIMD4(animTime, genesisF, 0, 0))
            enc.setVertexBuffer(diskXZVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.setFragmentBytes(&uDisk, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)

            // 2. 30,000 3D Barred-Spiral GPU Stars
            enc.setRenderPipelineState(pointAddPipeline)
            enc.setDepthStencilState(depthRO)
            var uStars = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                 colorA: SIMD4(1, 1, 1, a4 * 0.94), colorB: .zero,
                                                 extra: SIMD4(animTime, genesisF, 0.95, 0))
            enc.setVertexBuffer(milkyWayStarsVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uStars, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: milkyWayStarsCount)

            // 3. Solar System 26,670 ly orbit ring & cyan reticle
            enc.setRenderPipelineState(lineAlphaPipeline)
            enc.setDepthStencilState(depthRO)
            var uRet = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                               colorA: SIMD4(1, 1, 1, a4), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(milkyWayReticleVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uRet, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: milkyWayReticleCount)

            let lbl4A = Double(a4 * envelope(s, inStart: 3.55, peakStart: 3.82, peakEnd: 4.35, outEnd: 4.68))
            if lbl4A > 0.04 {
                projectLabel(.zero, tierModel: tierM, id: "t4_sgra",
                             title: pick(lang, "궁수자리 A* (Sgr A*)", "Sagittarius A* Core", "いて座A* (中心BH)"),
                             subtitle: "4.30×10⁶ M☉", accentHex: 0xFBBF24, alpha: lbl4A, prominent: true)
                projectLabel(sunGalacticPos, tierModel: tierM, id: "t4_sun",
                             title: pick(lang, "태양계 (오리온 팔)", "Solar System (Orion Spur)", "太陽系（オリオン腕）"),
                             subtitle: "26,670 ly", accentHex: 0x81D8D0, alpha: lbl4A, prominent: true)
                projectLabel(SIMD3(-0.68, 0.02, -0.22), tierModel: tierM, id: "t4_perseus",
                             title: pick(lang, "페르세우스 나선팔", "Perseus Spiral Arm", "ペルセウス腕"),
                             subtitle: "105,700 ly Ø", accentHex: 0x60A5FA, alpha: lbl4A * 0.85)
            }
        }

        // ====================================================================
        // TIER 5: Local Group & Laniakea Supercluster (Real 3D Supergalactic + Flowlines)
        // Active s: 4.35 .. 5.95 (anchor 5.0)
        // ====================================================================
        let a5 = envelope(s, inStart: 4.35, peakStart: 4.80, peakEnd: 5.38, outEnd: 5.95)
        if a5 > 0.004 {
            let sc5 = Float(pow(3.5, 5.0 - s)) * 0.235
            let tierM = orbitRot * scaleMatrix(sc5)

            // Laniakea gravitational streamlines
            enc.setRenderPipelineState(lineAddPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uFlow = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                colorA: SIMD4(1, 1, 1, a5 * 0.90), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(laniakeaFlowVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uFlow, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: laniakeaFlowCount)

            // Major galaxies & supercluster halos
            enc.setRenderPipelineState(pointAddPipeline)
            enc.setDepthStencilState(depthRO)
            var uGal = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                               colorA: SIMD4(1, 1, 1, a5), colorB: .zero,
                                               extra: SIMD4(animTime, genesisF, 1.05, 0))
            enc.setVertexBuffer(laniakeaPointsVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uGal, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: laniakeaPointsCount)

            let lbl5A = Double(a5 * envelope(s, inStart: 4.55, peakStart: 4.82, peakEnd: 5.36, outEnd: 5.68))
            if lbl5A > 0.04 {
                for g in CosmicScaleCatalog.localGroupAndLaniakea where g.showLabel {
                    let sub = g.distMly < 0.01 ? "0 Mly" : String(format: "%.1f Mly", g.distMly)
                    projectLabel(g.position3D, tierModel: tierM, id: "t5_\(g.id)",
                                 title: g.name(lang), subtitle: sub,
                                 accentHex: g.id == "mw" ? 0x81D8D0 : (g.isCluster ? 0xF472B6 : 0xFBBF24),
                                 alpha: lbl5A, prominent: g.id == "mw" || g.id == "m31" || g.id == "great_attractor")
                }
            }
        }

        // ====================================================================
        // TIER 6: Cosmic Web — Large-Scale Dark-Matter Filaments & Voids
        // Active s: 5.38 .. 7.85 (C-infinity smooth contraction into the r=1.0 CMB shell!)
        // ====================================================================
        let a6 = envelope(s, inStart: 5.38, peakStart: 5.85, peakEnd: 7.05, outEnd: 7.90)
        if a6 > 0.004 {
            // Single C-infinity smooth exponential curve (eliminates the old 20% snap at s=6.5!)
            let t6 = Double(smoothstepF(5.80, 7.35, Float(s)))
            let logRate6 = (1.0 - t6) * log(3.4) + t6 * log(1.75)
            let sc6 = Float(exp(logRate6 * (6.0 - s))) * 1.48
            let tierM = orbitRot * rotY(animTime * 0.014) * scaleMatrix(sc6)

            // 3D Dark-matter Voronoi filaments
            enc.setRenderPipelineState(lineAddPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uWebL = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                colorA: SIMD4(1, 1, 1, a6 * 0.92), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(cosmicWebLinesVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uWebL, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: cosmicWebLinesCount)

            // Supercluster nodes & filament galaxies
            enc.setRenderPipelineState(pointAddPipeline)
            enc.setDepthStencilState(depthRO)
            var uWebP = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                                colorA: SIMD4(1, 1, 1, a6 * 0.96), colorB: .zero,
                                                extra: SIMD4(animTime, genesisF, 1.0, 0))
            enc.setVertexBuffer(cosmicWebNodesVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uWebP, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: cosmicWebNodesCount)

            let lbl6A = Double(a6 * envelope(s, inStart: 5.55, peakStart: 5.82, peakEnd: 6.55, outEnd: 6.90))
            if lbl6A > 0.04 {
                projectLabel(.zero, tierModel: tierM, id: "t6_home",
                             title: pick(lang, "라니아케아 초은하단", "Laniakea Supercluster", "ラニアケア超銀河団"),
                             subtitle: "520 Mly", accentHex: 0x81D8D0, alpha: lbl6A, prominent: true)
                projectLabel(SIMD3(0.42, 0.30, 0.25), tierModel: tierM, id: "t6_fil",
                             title: pick(lang, "암흑물질 필라멘트", "Dark-Matter Filaments", "暗黒物質フィラメント"),
                             subtitle: "SDSS · DESI", accentHex: 0xF472B6, alpha: lbl6A)
                projectLabel(SIMD3(-0.48, -0.18, 0.16), tierModel: tierM, id: "t6_void",
                             title: pick(lang, "거대 공동 (Cosmic Void)", "Cosmic Void", "超空洞 (ボイド)"),
                             subtitle: "~80% Volume", accentHex: 0x818CF8, alpha: lbl6A * 0.85)
                projectLabel(SIMD3(0.24, 0.0, 0.0), tierModel: tierM, id: "t6_bao",
                             title: "BAO", subtitle: "~490 Mly", accentHex: 0x81D8D0, alpha: lbl6A * 0.9)
            }
        }

        // ====================================================================
        // TIER 7: Observable Universe Edge (93 Gly Planck 2018 CMB) & Big Bang Origin
        // Active s: 6.50 .. 8.00 (anchor 7.35, C1-smooth radius curve with zero velocity kink!)
        // ====================================================================
        let a7 = smoothstepF(6.50, 7.12, Float(s))
        if a7 > 0.004 {
            let bigBangBlend = smoothstepF(7.48, 7.96, Float(s))
            let u7 = Double(smoothstepF(6.85, 7.85, Float(s)))
            let k7 = (1.0 - u7) * log(2.35) + u7 * 0.36
            let baseRad = Float(exp(k7 * (7.35 - s))) * 1.34
            let tierM = orbitRot * rotY(animTime * 0.024) * scaleMatrix(baseRad)

            // 1. Equatorial & Meridian Observable Horizon Rings (93 Gly)
            enc.setRenderPipelineState(lineAddPipeline)
            enc.setDepthStencilState(depthRO)
            enc.setCullMode(.none)
            var uHR = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                              colorA: SIMD4(1, 1, 1, a7 * 0.9), colorB: .zero, extra: .zero)
            enc.setVertexBuffer(horizonRingsVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uHR, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: horizonRingsCount)

            // 2. Spherical Planck 2018 CMB Last Scattering Surface (back-interior then front-shell translucent pass)
            enc.setRenderPipelineState(bodyAlphaPipeline)
            enc.setDepthStencilState(depthNoZ)
            var uCMB = CosmicObjectUniformsGPU(mvp: viewProj * tierM, model: tierM,
                                               colorA: SIMD4(1, 1, 1, a7 * 0.90),
                                               colorB: SIMD4(0, 0, 0, 3.0), // bodyType 3 = Planck CMB
                                               extra: SIMD4(animTime, genesisF, bigBangBlend, 0))
            enc.setVertexBuffer(sphereVB, offset: 0, index: 0)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
            enc.setVertexBytes(&uCMB, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
            enc.setFragmentBytes(&uCMB, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)

            // Far inner hemisphere first, then near outer shell
            enc.setCullMode(.front)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)
            enc.setCullMode(.back)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: sphereIndexCount, indexType: .uint32, indexBuffer: sphereIB, indexBufferOffset: 0)

            // 3. Big Bang & Cosmic Inflation Singularity Pulse at center (billboarded toward camera!)
            if bigBangBlend > 0.02 {
                let bbRad: Float = 0.55 + bigBangBlend * 0.85
                let bbM = scaleMatrix(bbRad) // XY quad faces +Z camera directly!
                enc.setRenderPipelineState(diskAddPipeline)
                enc.setDepthStencilState(depthNoZ)
                enc.setCullMode(.none)
                var uBB = CosmicObjectUniformsGPU(mvp: viewProj * bbM, model: bbM,
                                                  colorA: SIMD4(1, 1, 1, bigBangBlend * 0.96),
                                                  colorB: SIMD4(0, 0, 0, 4.0), // diskType 4 = Big Bang Singularity
                                                  extra: SIMD4(animTime, genesisF, bigBangBlend, 0))
                enc.setVertexBuffer(diskXYVB, offset: 0, index: 0)
                enc.setVertexBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 1)
                enc.setVertexBytes(&uBB, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 2)
                enc.setFragmentBytes(&uniforms, length: MemoryLayout<UniformsGPU>.stride, index: 0)
                enc.setFragmentBytes(&uBB, length: MemoryLayout<CosmicObjectUniformsGPU>.stride, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            }

            let lbl7A = Double(a7 * smoothstepF(6.82, 7.15, Float(s)))
            if lbl7A > 0.04 {
                projectLabel(SIMD3(0.76, 0.62, 0.15), tierModel: tierM, id: "t7_cmb",
                             title: pick(lang, "우주배경복사 (Planck CMB)", "Planck CMB Horizon", "宇宙マイクロ波背景放射 (CMB)"),
                             subtitle: "93 Gly · 2.7255 K · z ≈ 1,089", accentHex: 0x38BDF8, alpha: lbl7A, prominent: true)
                let bbLblA = Double(smoothstepF(7.52, 7.82, Float(s)))
                if bbLblA > 0.04 {
                    projectLabel(.zero, tierModel: matrix_identity_float4x4, id: "t7_bb",
                                 title: pick(lang, "빅뱅 & 우주 급팽창", "Big Bang & Inflation", "ビッグバン＆インフレーション"),
                                 subtitle: "-13.80 Ga · t ≈ 10⁻³⁶ s", accentHex: 0xFBBF24, alpha: bbLblA, prominent: true)
                }
            }
        }

        return labels
    }
}

// MARK: - Math Utilities

private func smoothstepF(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
    let t = max(0, min(1, (x - e0) / max(1e-5, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)
}

private func envelope(_ s: Double, inStart: Double, peakStart: Double, peakEnd: Double, outEnd: Double) -> Float {
    let f = Float(s)
    return smoothstepF(Float(inStart), Float(peakStart), f) * (1.0 - smoothstepF(Float(peakEnd), Float(outEnd), f))
}

private func quadBezier(_ p0: SIMD3<Float>, _ p1: SIMD3<Float>, _ p2: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
    let u = 1.0 - t
    return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
}

private func scaleMatrix(_ s: Float) -> simd_float4x4 {
    simd_float4x4(columns: (.init(s, 0, 0, 0), .init(0, s, 0, 0), .init(0, 0, s, 0), .init(0, 0, 0, 1)))
}

private func translationMat(_ t: SIMD3<Float>) -> simd_float4x4 {
    simd_float4x4(columns: (.init(1, 0, 0, 0), .init(0, 1, 0, 0), .init(0, 0, 1, 0), .init(t.x, t.y, t.z, 1)))
}

private func rotX(_ rad: Float) -> simd_float4x4 {
    let c = cos(rad), s = sin(rad)
    return simd_float4x4(columns: (.init(1, 0, 0, 0), .init(0, c, s, 0), .init(0, -s, c, 0), .init(0, 0, 0, 1)))
}

private func rotY(_ rad: Float) -> simd_float4x4 {
    let c = cos(rad), s = sin(rad)
    return simd_float4x4(columns: (.init(c, 0, -s, 0), .init(0, 1, 0, 0), .init(s, 0, c, 0), .init(0, 0, 0, 1)))
}

private func rotZ(_ rad: Float) -> simd_float4x4 {
    let c = cos(rad), s = sin(rad)
    return simd_float4x4(columns: (.init(c, s, 0, 0), .init(-s, c, 0, 0), .init(0, 0, 1, 0), .init(0, 0, 0, 1)))
}

private func pick(_ lang: AppLang, _ ko: String, _ en: String, _ ja: String) -> String {
    switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
}

private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3<Float>(x, y, z) }
}
