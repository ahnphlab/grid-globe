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

    // Unified Cosmic & Geological Timeline (-13.8 Ga .. +5.0 Ga)
    // When cosmicTimeGa is in [-0.32, 0.0], timeMa == -cosmicTimeGa * 1000.0 (verified PALEOMAP drift)
    @Published var cosmicTimeGa: Double = -0.320 {
        didSet {
            if cosmicTimeGa >= -0.3205 && cosmicTimeGa <= 0.0005 {
                let ma = max(0.0, min(GeoCatalog.maxT, -cosmicTimeGa * 1000.0))
                if abs(timeMa - ma) > 1e-4 { timeMa = ma }
            }
            renderer?.markDirty()
        }
    }
    @Published var timeMa: Double = 320.0 {
        didSet {
            let ga = -timeMa / 1000.0
            if cosmicTimeGa >= -0.3205 && cosmicTimeGa <= 0.0005 {
                if abs(cosmicTimeGa - ga) > 1e-6 { cosmicTimeGa = ga }
            }
        }
    }

    @Published var accordionFocus: AccordionFocus = .phanerozoic
    @Published var showCosmicTimeline: Bool = true {
        didSet { renderer?.markDirty() }
    }
    @Published var showPanorama: Bool = false
    @Published var selectedEraDetail: EraSpecimen? = nil
    @Published var hoveredMilestoneId: String? = nil

    @Published var playing: Bool = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var speed: Double = 1.0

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

    weak var renderer: MetalGlobeRenderer?

    var l10n: L10n { L10n(lang: lang) }

    var isVerifiedPlateRange: Bool {
        mode == .globe || (cosmicTimeGa >= -0.3205 && cosmicTimeGa <= 0.0005)
    }

    var cosmicMood: CosmicVisualMood {
        mode == .globe ? .verifiedPlate : CosmicCatalog.mood(at: cosmicTimeGa)
    }

    var currentSpecimen: EraSpecimen {
        CosmicCatalog.specimen(at: mode == .globe ? 0.0 : cosmicTimeGa)
    }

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
        if !playing {
            if !isVerifiedPlateRange || timeMa <= 0.05 {
                cosmicTimeGa = -0.320
                timeMa = GeoCatalog.maxT
                accordionFocus = .phanerozoic
            }
        }
        playing.toggle()
        renderer?.markDirty()
    }

    func restartPangaea() {
        cosmicTimeGa = -0.320
        timeMa = GeoCatalog.maxT
        accordionFocus = .phanerozoic
        playing = true
        renderer?.markDirty()
    }

    func selectCosmicTime(_ ga: Double, pausePlayback: Bool = true, autoAccordion: Bool = false) {
        if pausePlayback { playing = false }
        let clamped = max(CosmicCatalog.minGa, min(CosmicCatalog.maxGa, ga))
        cosmicTimeGa = clamped
        if clamped >= -0.3205 && clamped <= 0.0005 {
            timeMa = max(0, min(GeoCatalog.maxT, -clamped * 1000.0))
        } else {
            hoveredCapital = nil
        }
        if autoAccordion {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                if clamped > 0.001 || clamped < -4.56 {
                    accordionFocus = .cosmic
                } else if clamped < -2.50 {
                    accordionFocus = .earth
                } else if clamped < -0.5388 {
                    accordionFocus = .proterozoic
                } else if clamped < -0.066 {
                    accordionFocus = .phanerozoic
                } else {
                    accordionFocus = .cenozoic
                }
            }
        }
        renderer?.markDirty()
    }

    func stepTime(by deltaMa: Double) {
        playing = false
        if isVerifiedPlateRange {
            let nextMa = max(0, min(GeoCatalog.maxT, timeMa.rounded() + deltaMa))
            timeMa = nextMa
            cosmicTimeGa = -nextMa / 1000.0
        } else {
            let stepGa = (cosmicTimeGa < -4.56 || cosmicTimeGa > 0.1) ? 0.25 : 0.05
            selectCosmicTime(cosmicTimeGa - (deltaMa > 0 ? stepGa : -stepGa))
        }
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
        if mode == .drift && !isVerifiedPlateRange {
            selectCosmicTime(0.0)
        }
        let t = (mode == .drift) ? timeMa : 0.0
        let ll = dataset.capitalLatLon(index: i, at: t)
        showCapitals = true
        if mode == .drift && !plantedCapitals.contains(i) {
            plantedCapitals.append(i)
        }
        flyTo(lon: ll.lon, lat: ll.lat)
    }

    func exportHighResPNG() {
        guard let renderer = renderer,
              let image = renderer.renderHighResSnapshot(width: 2560, height: 1600) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let tag = mode == .drift ? "grid-globe-\(CosmicCatalog.shortGaTag(cosmicTimeGa).replacingOccurrences(of: " ", with: ""))" : "globe-\(globeResolution.rawValue)"
        panel.nameFieldStringValue = "\(tag).png"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url,
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}
