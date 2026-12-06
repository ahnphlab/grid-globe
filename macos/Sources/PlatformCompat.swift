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
