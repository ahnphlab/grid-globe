import SwiftUI
import CoreGraphics

#if os(macOS)
import AppKit
typealias PlatformImage = NSImage
#elseif os(iOS)
import UIKit
typealias PlatformImage = UIImage
#endif

extension PlatformImage {
    static func from(cgImage: CGImage, pointSize: CGSize) -> PlatformImage {
        #if os(macOS)
        return NSImage(cgImage: cgImage, size: pointSize)
        #else
        let scale = max(1.0, CGFloat(cgImage.width) / max(1.0, pointSize.width))
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
        #endif
    }

    static func from(url: URL) -> PlatformImage? {
        #if os(macOS)
        return NSImage(contentsOf: url)
        #else
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
        #endif
    }

    var cgImageValue: CGImage? {
        #if os(macOS)
        return self.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        return self.cgImage
        #endif
    }

    func pngDataBytes() -> Data? {
        #if os(macOS)
        guard let tiff = self.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
        #else
        return self.pngData()
        #endif
    }
}

extension Image {
    init(platformImage: PlatformImage) {
        #if os(macOS)
        self.init(nsImage: platformImage)
        #else
        self.init(uiImage: platformImage)
        #endif
    }
}

@MainActor
enum PlatformHaptics {
    #if os(iOS)
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let medGen = UIImpactFeedbackGenerator(style: .medium)
    #endif

    static func alignment() {
        #if os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        #else
        lightGen.impactOccurred(intensity: 0.72)
        #endif
    }

    static func generic() {
        #if os(macOS)
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        #else
        medGen.impactOccurred(intensity: 0.85)
        #endif
    }
}

enum PlatformMotion {
    static var reduceMotion: Bool {
        #if os(macOS)
        return NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #else
        return UIAccessibility.isReduceMotionEnabled
        #endif
    }
}

/// Hardware-aware performance & memory budget profile for universal smoothness across
/// compact-RAM older iPhones/iPads, Foldable iPhones, M-series iPads, Intel Macs & Apple Silicon Macs.
/// Tunes internal memory ceilings, non-displaced shell geometry, and thermal/low-power caps
/// WITHOUT ever sacrificing frame pacing, fluid animations, or visual continuity.
enum DevicePerformanceProfile {
    static let physicalMemoryBytes: UInt64 = ProcessInfo.processInfo.physicalMemory

    /// Devices under ~5 GB RAM (older 3–4 GB iPhones & base iPads)
    static let isCompactRAM: Bool = physicalMemoryBytes < 5_000_000_000

    /// High-RAM devices (>= 10 GB: Macs & M-series iPads)
    static let isHighRAM: Bool = physicalMemoryBytes >= 10_000_000_000

    /// Earth surface mesh segments (high detail for 3D relief displacement)
    static var earthSphereSegments: (lon: Int, lat: Int) {
        isCompactRAM ? (192, 120) : (256, 160)
    }

    /// Smooth cloud & atmosphere shell segments (zero vertex displacement -> visually identical at 6.7x fewer triangles!)
    static var shellSphereSegments: (lon: Int, lat: Int) {
        isCompactRAM ? (72, 48) : (96, 64)
    }

    /// Bounded LRU cache frame count for Planar-LZFSE tectonic frames (~128 KB each)
    static var maxCachedDriftFrames: Int {
        if isCompactRAM { return 12 }   // <= 1.5 MB
        if isHighRAM { return 28 }      // <= 3.5 MB
        return 20                       // <= 2.5 MB
    }

    /// Hard ceiling for decoded EraPlate thumbnail cache
    static var thumbCacheLimitBytes: Int {
        if isCompactRAM { return 10 * 1024 * 1024 }
        if isHighRAM { return 24 * 1024 * 1024 }
        return 16 * 1024 * 1024
    }

    /// Procedural cosmic particle density multiplier (subtle luminosity boost compensates on compact devices)
    static var cosmicParticleScale: Float {
        isCompactRAM ? 0.72 : 1.0
    }

    /// Live adaptive FPS target honoring hardware ProMotion while staying silky 60 FPS under thermal/power pressure
    static func targetMaxFPS(hardwareMaxHz: Int) -> Int {
        let clamped = max(60, min(120, hardwareMaxHz))
        let pi = ProcessInfo.processInfo
        if pi.isLowPowerModeEnabled { return 60 }
        switch pi.thermalState {
        case .serious, .critical:
            return 60
        default:
            return clamped
        }
    }

    /// Adaptive iOS Metal drawable pixel scale factor (full native 3x normally; smoothly steps to 2.0x/1.75x only under thermal/power stress)
    static func targetContentScale(nativeScale: CGFloat) -> CGFloat {
        #if os(iOS)
        let pi = ProcessInfo.processInfo
        switch pi.thermalState {
        case .critical:
            return min(nativeScale, 1.75)
        case .serious:
            return min(nativeScale, 2.0)
        default:
            if pi.isLowPowerModeEnabled || isCompactRAM {
                return min(nativeScale, 2.25)
            }
            return nativeScale
        }
        #else
        return nativeScale
        #endif
    }
}

enum PlatformCursor {
    static func pushPointingHand() {
        #if os(macOS)
        NSCursor.pointingHand.push()
        #endif
    }

    static func pushResizeUpDown() {
        #if os(macOS)
        NSCursor.resizeUpDown.push()
        #endif
    }

    static func pushClosedHand() {
        #if os(macOS)
        NSCursor.closedHand.push()
        #endif
    }

    static func pop() {
        #if os(macOS)
        NSCursor.pop()
        #endif
    }
}

#if os(iOS)
@MainActor
enum IOSImageSharer {
    static func presentShare(image: UIImage, filename: String) {
        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        let items: [Any]
        if let data = image.pngData() {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            try? data.write(to: tmp)
            items = [tmp]
        } else {
            items = [image]
        }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = top.view
            pop.sourceRect = CGRect(x: top.view.bounds.midX, y: 64, width: 1, height: 1)
        }
        top.present(vc, animated: true)
    }
}
#endif
