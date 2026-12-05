import SwiftUI
import AppKit

enum GlobeResolution: String, CaseIterable, Identifiable {
    case deg28, deg56
    var id: String { rawValue }
    var label: String { self == .deg28 ? "2.8°" : "5.6°" }
}

@MainActor
final class AppState: ObservableObject {
    let dataset: GridGlobeDataset

    @Published var lang: AppLang {
        didSet { UserDefaults.standard.set(lang.rawValue, forKey: "gridGlobe.lang") }
    }
    @Published var mode: AppMode = .drift {
        didSet {
            if mode == .globe {
                autoRotate = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            } else if mode == .drift {
                autoRotate = false
            }
            hoveredCapital = nil
            cursorReadout = ""
            renderer?.markDirty()
        }
    }
    @Published var theme: ThemeChoice = .system {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "gridGlobe.theme") }
    }
    @Published var cloudPreset: CloudPreset = .subtle {
        didSet { renderer?.markDirty() }
    }
    @Published var atmosphereOn: Bool = true {
        didSet { renderer?.markDirty() }
    }

    // Drift timeline
    @Published var timeMa: Double = 320.0
    @Published var playing: Bool = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var speed: Double = 1.0
    @Published var limitHintVisible: Bool = false

    // Shared view toggles
    @Published var autoRotate: Bool = false { didSet { renderer?.markDirty() } }
    @Published var showGraticule: Bool = false { didSet { renderer?.markDirty() } }
    @Published var showCapitals: Bool = true {
        didSet {
            if !showCapitals { hoveredCapital = nil }
            renderer?.markDirty()
        }
    }
    @Published var globeResolution: GlobeResolution = .deg28 {
        didSet { renderer?.markDirty() }
    }

    // Capitals & hover
    @Published var plantedCapitals: [Int] = [] {
        didSet { renderer?.rebuildPlantedTracks() }
    }
    @Published var hoveredCapital: Int? = nil
    @Published var hoverPoint: CGPoint = .zero
    @Published var cursorReadout: String = ""

    // Sheets / Popovers
    @Published var showInspector: Bool = false
    @Published var showSearch: Bool = false

    // Weak hook to Metal renderer for direct camera fly-to & PNG export
    weak var renderer: MetalGlobeRenderer?

    var l10n: L10n { L10n(lang: lang) }

    init() {
        do {
            self.dataset = try GridGlobeDataset()
        } catch {
            fatalError("Failed to initialize GridGlobeDataset: \(error)")
        }
        if let saved = UserDefaults.standard.string(forKey: "gridGlobe.lang"),
           let l = AppLang(rawValue: saved) {
            self.lang = l
        } else {
            self.lang = .ko
        }
        if let savedTheme = UserDefaults.standard.string(forKey: "gridGlobe.theme"),
           let t = ThemeChoice(rawValue: savedTheme) {
            self.theme = t
        }
    }

    func togglePlay() {
        if !playing && timeMa <= 0.05 {
            timeMa = GeoCatalog.maxT
            limitHintVisible = false
        }
        playing.toggle()
        renderer?.markDirty()
    }

    func restartPangaea() {
        timeMa = GeoCatalog.maxT
        limitHintVisible = false
        playing = true
        renderer?.markDirty()
    }

    func scrubTime(to raw: Double) {
        playing = false
        if raw > GeoCatalog.maxT {
            limitHintVisible = true
            timeMa = GeoCatalog.maxT
        } else {
            limitHintVisible = false
            timeMa = max(0, raw)
        }
        renderer?.markDirty()
    }

    func stepTime(by delta: Double) {
        playing = false
        limitHintVisible = false
        timeMa = max(0, min(GeoCatalog.maxT, timeMa.rounded() + delta))
        renderer?.markDirty()
    }

    func togglePlant(index i: Int) {
        if let pos = plantedCapitals.firstIndex(of: i) {
            plantedCapitals.remove(at: pos)
        } else {
            plantedCapitals.append(i)
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        renderer?.markDirty()
    }

    func clearFlags() {
        plantedCapitals.removeAll()
        hoveredCapital = nil
        renderer?.markDirty()
    }

    func flyTo(lon: Double, lat: Double) {
        renderer?.flyTo(lon: lon, lat: lat)
    }

    func focusCapital(index i: Int) {
        let t = (mode == .drift) ? timeMa : 0.0
        let ll = dataset.capitalLatLon(index: i, at: t)
        showCapitals = true
        if mode == .drift && !plantedCapitals.contains(i) {
            plantedCapitals.append(i)
        }
        flyTo(lon: ll.lon, lat: ll.lat)
    }

    func cycleClouds() {
        switch cloudPreset {
        case .subtle: cloudPreset = .vivid
        case .vivid: cloudPreset = .off
        case .off: cloudPreset = .subtle
        }
    }

    func exportHighResPNG() {
        guard let renderer = renderer,
              let image = renderer.renderHighResSnapshot(width: 2560, height: 1600) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let tag = mode == .drift ? "drift-\(Int(timeMa.rounded()))Ma" : "globe-\(globeResolution.rawValue)"
        panel.nameFieldStringValue = "grid-globe-\(tag).png"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url,
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}
