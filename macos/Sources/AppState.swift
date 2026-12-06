import SwiftUI
import AppKit

enum GlobeResolution: String, CaseIterable, Identifiable {
    case deg28, deg56
    var id: String { rawValue }
    var label: String { self == .deg28 ? "2.8°" : "5.6°" }
}

/// Isolated lightweight label model observed ONLY by the leaf 3D-label overlay view
/// so floating astronomical / city / lineage labels track 3D objects at full 60/120 Hz with ZERO whole-window SwiftUI diffs!
@MainActor
final class OverlayLabelsModel: ObservableObject {
    @Published var cosmicLabels: [CosmicScreenLabel] = []
    @Published var futureCityLabels: [FutureCityScreenLabel] = []
    @Published var lineageLabels: [LineageScreenLabel] = []
}

/// Isolated 60/120 Hz live clock observed ONLY by featherlight leaf Liquid-Glass playhead bars,
/// crystal droplets, and scrubbers — delivering locked native display-rate motion with ZERO whole-panel layout diffing!
@MainActor
final class PlayheadClockModel: ObservableObject {
    private(set) var cosmicTimeGa: Double = -13.80
    private(set) var cosmicScale: Double = CosmicScaleCatalog.maxScale
    private(set) var lineageTimeKya: Double = 0.0

    func update(ga: Double, scale: Double, kya: Double) {
        let changed = abs(cosmicTimeGa - ga) > 1e-7
            || abs(cosmicScale - scale) > 1e-7
            || abs(lineageTimeKya - kya) > 1e-6
        guard changed else { return }
        objectWillChange.send()
        cosmicTimeGa = ga
        cosmicScale = scale
        lineageTimeKya = kya
    }

    func setGa(_ ga: Double) { update(ga: ga, scale: cosmicScale, kya: lineageTimeKya) }
    func setScale(_ scale: Double) { update(ga: cosmicTimeGa, scale: scale, kya: lineageTimeKya) }
    func setKya(_ kya: Double) { update(ga: cosmicTimeGa, scale: cosmicScale, kya: kya) }
}

/// Continuously-interpolated accordion geometry for the left vertical chronology rail
/// so unfolding transitions (Cosmic -> Earth -> Proterozoic -> Phanerozoic -> Cenozoic) glide smoothly at 60/120 Hz.
struct AccordionBounds: Equatable {
    var hiGa: Double
    var loGa: Double
    var uTop: CGFloat
    var uBot: CGFloat
    var focusBlend: CGFloat // 0 = full linear cosmic, 1 = focused accordion

    static func target(for focus: AccordionFocus) -> AccordionBounds {
        switch focus {
        case .cosmic:      return AccordionBounds(hiGa: 5.0, loGa: -13.8, uTop: 0.0, uBot: 1.0, focusBlend: 0.0)
        case .earth:       return AccordionBounds(hiGa: 0.0, loGa: -4.56, uTop: 0.12, uBot: 0.84, focusBlend: 1.0)
        case .proterozoic: return AccordionBounds(hiGa: -0.5388, loGa: -2.50, uTop: 0.16, uBot: 0.84, focusBlend: 1.0)
        case .phanerozoic: return AccordionBounds(hiGa: 0.0, loGa: -0.5388, uTop: 0.10, uBot: 0.82, focusBlend: 1.0)
        case .cenozoic:    return AccordionBounds(hiGa: 0.0, loGa: -0.066, uTop: 0.10, uBot: 0.82, focusBlend: 1.0)
        }
    }

    func yPosition(forGa ga: Double, top: CGFloat, height: CGFloat) -> CGFloat {
        let u: CGFloat
        if ga >= hiGa {
            let span = max(1e-6, CosmicCatalog.maxGa - hiGa)
            let f = CGFloat((CosmicCatalog.maxGa - ga) / span)
            u = f * uTop
        } else if ga >= loGa {
            let span = max(1e-6, hiGa - loGa)
            let f = CGFloat((hiGa - ga) / span)
            u = uTop + f * (uBot - uTop)
        } else {
            let span = max(1e-6, loGa - CosmicCatalog.minGa)
            let f = CGFloat((loGa - ga) / span)
            u = uBot + f * (1.0 - uBot)
        }
        return top + max(0, min(1, u)) * height
    }

    func ga(fromY y: CGFloat, top: CGFloat, height: CGFloat) -> Double {
        let u = max(0, min(1, (y - top) / max(1, height)))
        if uTop > 1e-4 && u <= uTop {
            let f = Double(u / uTop)
            return CosmicCatalog.maxGa - f * (CosmicCatalog.maxGa - hiGa)
        } else if u <= uBot || uBot >= 0.9999 {
            let f = Double((u - uTop) / max(1e-5, uBot - uTop))
            return hiGa - f * (hiGa - loGa)
        } else {
            let f = Double((u - uBot) / max(1e-5, 1.0 - uBot))
            return loGa - f * (loGa - CosmicCatalog.minGa)
        }
    }
}

@MainActor
final class AccordionMorphModel: ObservableObject {
    @Published var bounds: AccordionBounds = AccordionBounds.target(for: .cosmic)
}

@MainActor
final class AppState: ObservableObject {
    let dataset: GridGlobeDataset
    let overlayLabels = OverlayLabelsModel()
    let playheadClock = PlayheadClockModel()
    let accordionMorph = AccordionMorphModel()

    @Published var lang: AppLang {
        didSet {
            UserDefaults.standard.set(lang.rawValue, forKey: "gridGlobe.lang")
            renderer?.markDirty()
        }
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
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: "gridGlobe.theme")
            renderer?.markDirty()
        }
    }
    @Published var continentStyle: ContinentStyle = .stepped {
        didSet {
            UserDefaults.standard.set(continentStyle.rawValue, forKey: "gridGlobe.continentStyle")
            renderer?.markDirty()
        }
    }
    @Published var cloudPreset: CloudPreset = .subtle {
        didSet { renderer?.markDirty() }
    }
    @Published var atmosphereOn: Bool = true {
        didSet { renderer?.markDirty() }
    }

    // Unified Cosmic & Geological Timeline (-13.8 Ga .. +5.0 Ga)
    // Auto-play begins at the very beginning of the Universe (-13.80 Ga, Big Bang) and flows seamlessly to Present Earth!
    @Published var cosmicTimeGa: Double = -13.80 {
        didSet {
            if cosmicTimeGa >= -0.3205 && cosmicTimeGa <= 0.0005 {
                let ma = max(0.0, min(GeoCatalog.maxT, -cosmicTimeGa * 1000.0))
                if abs(timeMa - ma) > 1e-4 { timeMa = ma }
            }
            if !(renderer?.isSyncingToState ?? false) {
                playheadClock.setGa(cosmicTimeGa)
                renderer?.syncLiveFromState()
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
            if !(renderer?.isSyncingToState ?? false) {
                renderer?.syncLiveFromState()
            }
        }
    }

    @Published var accordionFocus: AccordionFocus = .cosmic {
        didSet { renderer?.markDirty() }
    }
    @Published var showCosmicTimeline: Bool = true {
        didSet { renderer?.markDirty() }
    }
    @Published var rightPanelTab: RightPanelTab = .astronomy {
        didSet { renderer?.markDirty() }
    }
    @Published var showPanorama: Bool = false
    @Published var selectedEraDetail: EraSpecimen? = nil
    @Published var hoveredMilestoneId: String? = nil

    // Multi-Scale Cosmic Zoom & Genesis Descent (s in 0.0 [Earth] .. 8.0 [Observable Universe Edge / Big Bang])
    @Published var cosmicScale: Double = CosmicScaleCatalog.maxScale {
        didSet {
            if cosmicScale > 0.08 && hoveredCapital != nil {
                hoveredCapital = nil
            }
            if cosmicScale > 0.35 && oldValue <= 0.35 && rightPanelTab != .astronomy {
                withAnimation(.easeInOut(duration: 0.25)) { rightPanelTab = .astronomy }
            } else if cosmicScale <= 0.08 && oldValue > 0.08 && rightPanelTab == .astronomy && cosmicJourney == .none {
                withAnimation(.easeInOut(duration: 0.25)) { rightPanelTab = .timeline }
            }
            if cosmicGenesisLinked && cosmicScale > 0.001 && !(renderer?.isSyncingToState ?? false) {
                let targetGa = (cosmicJourney == .descentToEarth)
                    ? CosmicScaleCatalog.descentTimeGa(forScale: cosmicScale)
                    : CosmicScaleCatalog.genesisTimeGa(forScale: cosmicScale)
                if abs(cosmicTimeGa - targetGa) > 1e-4 {
                    cosmicTimeGa = targetGa
                }
            }
            if !(renderer?.isSyncingToState ?? false) {
                playheadClock.setScale(cosmicScale)
                renderer?.syncLiveFromState()
            }
            renderer?.markDirty()
        }
    }
    @Published var cosmicGenesisLinked: Bool = true {
        didSet {
            if cosmicGenesisLinked && cosmicScale > 0.04 {
                cosmicTimeGa = (cosmicJourney == .descentToEarth)
                    ? CosmicScaleCatalog.descentTimeGa(forScale: cosmicScale)
                    : CosmicScaleCatalog.genesisTimeGa(forScale: cosmicScale)
            } else if !cosmicGenesisLinked && cosmicScale > 0.04 {
                // Present Universe snapshot
                cosmicTimeGa = 0.0
                timeMa = 0.0
            }
            renderer?.markDirty()
        }
    }
    @Published var cosmicJourney: CosmicJourneyDirection = .none {
        didSet { renderer?.markDirty() }
    }
    var cosmicLabels: [CosmicScreenLabel] {
        get { overlayLabels.cosmicLabels }
        set { overlayLabels.cosmicLabels = newValue }
    }
    @Published var showCosmicLabels: Bool = true {
        didSet { renderer?.markDirty() }
    }

    // Future Climate Scenarios (Global Warming +1..+66 m & Milankovitch Ice Age -45..-130 m) & Present Cities
    @Published var futureScenario: FutureClimateScenario = .present {
        didSet { renderer?.markDirty() }
    }
    @Published var selectedFutureCityId: String? = "seoul" {
        didSet { renderer?.markDirty() }
    }
    var futureCityLabels: [FutureCityScreenLabel] {
        get { overlayLabels.futureCityLabels }
        set { overlayLabels.futureCityLabels = newValue }
    }

    // Human Lineage Phylogeography (300 kya -> Present) & Ahn (♂) / Lee (♀) Personal Family Lineages
    @Published var lineageViewMode: LineageViewMode = .combined {
        didSet { renderer?.rebuildLineageGeometry(); renderer?.markDirty() }
    }
    @Published var lineageFilter: LineageTrackFilter = .all {
        didSet { renderer?.rebuildLineageGeometry(); renderer?.markDirty() }
    }
    @Published var lineageTimeKya: Double = 0.0 {
        didSet {
            if !(renderer?.isSyncingToState ?? false) {
                renderer?.cancelLineageTimeAnimation()
                playheadClock.setKya(lineageTimeKya)
                renderer?.syncLiveFromState()
            }
            renderer?.markDirty()
        }
    }
    @Published var lineagePlaying: Bool = false {
        didSet { renderer?.markDirty() }
    }
    @Published var lineageSyncIceAgeCoast: Bool = true {
        didSet { renderer?.markDirty() }
    }
    @Published var lineageShowAhnY: Bool = true {
        didSet { renderer?.rebuildLineageGeometry(); renderer?.markDirty() }
    }
    @Published var lineageShowAhnMt: Bool = true {
        didSet { renderer?.rebuildLineageGeometry(); renderer?.markDirty() }
    }
    @Published var lineageShowLeeMt: Bool = true {
        didSet { renderer?.rebuildLineageGeometry(); renderer?.markDirty() }
    }
    @Published var selectedLineageNodeId: String? = "fam_seoul" {
        didSet { renderer?.rebuildLineageNodesOnly(); renderer?.markDirty() }
    }
    @Published var selectedLineageChapterId: String = "ch5_eastasia"
    var lineageLabels: [LineageScreenLabel] {
        get { overlayLabels.lineageLabels }
        set { overlayLabels.lineageLabels = newValue }
    }

    var isLineageActive: Bool {
        mode == .drift && rightPanelTab == .lineage && cosmicScale < 0.25 && abs(cosmicTimeGa) < 0.01
    }

    @Published var playing: Bool = false {
        didSet { renderer?.markDirty() }
    }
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
        mode == .globe || (cosmicScale < 0.36 && cosmicTimeGa >= -0.3205 && cosmicTimeGa <= 0.0005)
    }

    var isInCosmicZoom: Bool {
        mode == .drift && cosmicScale > 0.08
    }

    var activeScaleTierIndex: Int {
        CosmicScaleCatalog.activeTierIndex(forScale: mode == .drift ? cosmicScale : 0.0)
    }

    var activeScaleTier: CosmicScaleTierInfo {
        CosmicScaleCatalog.tiers[activeScaleTierIndex]
    }

    /// 0.0 on Earth (respects light/dark mode), smoothly transitioning to 1.0 deep cosmic dark when zooming past s > 0.45
    var spaceDarkness: Double {
        guard mode == .drift else { return 0.0 }
        let t = max(0.0, min(1.0, (cosmicScale - 0.35) / 0.55))
        return t * t * (3.0 - 2.0 * t)
    }

    var cosmicMood: CosmicVisualMood {
        mode == .globe ? .verifiedPlate : CosmicCatalog.mood(at: cosmicTimeGa)
    }

    var currentSpecimen: EraSpecimen {
        CosmicCatalog.specimen(at: mode == .globe ? 0.0 : cosmicTimeGa)
    }

    var isPlayingForward: Bool {
        playing || cosmicJourney == .descentToEarth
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
        if let savedStyle = UserDefaults.standard.string(forKey: "gridGlobe.continentStyle"),
           let cs = ContinentStyle(rawValue: savedStyle) {
            self.continentStyle = cs
        }

        // Start automatic unified playback right from the Beginning of the Universe (Big Bang -13.80 Ga -> Present Earth)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            self.cosmicScale = 0.0
            self.cosmicTimeGa = 0.0
            self.timeMa = 0.0
            self.accordionFocus = .phanerozoic
            self.rightPanelTab = .timeline
            self.cosmicJourney = .none
            self.playing = false
            self.playheadClock.update(ga: 0.0, scale: 0.0, kya: 0.0)
            self.accordionMorph.bounds = AccordionBounds.target(for: .phanerozoic)
        } else {
            self.cosmicScale = CosmicScaleCatalog.maxScale
            self.cosmicTimeGa = -13.80
            self.timeMa = GeoCatalog.maxT
            self.accordionFocus = .cosmic
            self.rightPanelTab = .astronomy
            self.cosmicGenesisLinked = true
            self.cosmicJourney = .descentToEarth
            self.playing = true
            self.playheadClock.update(ga: -13.80, scale: CosmicScaleCatalog.maxScale, kya: 0.0)
            self.accordionMorph.bounds = AccordionBounds.target(for: .cosmic)
        }
    }

    func cycleContinentStyle() {
        let all = ContinentStyle.allCases
        if let i = all.firstIndex(of: continentStyle) {
            continentStyle = all[(i + 1) % all.count]
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    /// Starts the complete unbroken 13.8-billion-year journey:
    /// Big Bang (-13.80 Ga, s=8.0) -> CMB -> Cosmic Web -> Milky Way -> Solar Nebula -> Earth-Moon Birth ->
    /// Hadean -> Archean -> GOE/BIF -> Snowball Earth -> Proterozoic -> Pangaea (320 Ma) -> Present Earth (0 Ma)!
    func startFromBigBang() {
        if mode != .drift { mode = .drift }
        futureScenario = .present
        futureCityLabels = []
        lineagePlaying = false
        lineageLabels = []
        cosmicGenesisLinked = true
        showCosmicTimeline = true
        rightPanelTab = .astronomy
        accordionFocus = .cosmic
        renderer?.cancelScaleAnimation()
        renderer?.snapToBigBangCamera()
        cosmicScale = CosmicScaleCatalog.maxScale
        cosmicTimeGa = -13.80
        timeMa = GeoCatalog.maxT
        cosmicJourney = .descentToEarth
        playing = true
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        renderer?.markDirty()
    }

    func togglePlay() {
        if isPlayingForward || cosmicJourney != .none {
            playing = false
            cosmicJourney = .none
            renderer?.markDirty()
            return
        }

        // Resuming forward unified journey from wherever we are paused (Big Bang -13.8 Ga -> Present -> Future -> +5.0 Ga End of Earth!)
        if cosmicScale > 0.04 {
            cosmicGenesisLinked = true
            cosmicJourney = .descentToEarth
            playing = true
            renderer?.cancelScaleAnimation()
        } else if cosmicTimeGa >= CosmicCatalog.maxGa - 0.05 || cosmicTimeGa < -4.565 {
            // At Earth's End (+5.0 Ga) or flat Pre-Earth era -> restart full 18.8 Ga universe journey from Big Bang!
            startFromBigBang()
            return
        } else {
            // Anywhere from Hadean (-4.56 Ga) through Present (0 Ma) and Future (+4.95 Ga) -> continue smoothly to Earth's End (+5.0 Ga)!
            if futureScenario != .present { futureScenario = .present }
            if rightPanelTab == .lineage {
                lineagePlaying = false
                withAnimation(.easeInOut(duration: 0.2)) { rightPanelTab = .timeline }
            }
            if abs(cosmicTimeGa) < 0.0002 {
                cosmicTimeGa = 0.00026
                timeMa = 0.0
            }
            playing = true
        }
        renderer?.markDirty()
    }

    func restartPangaea() {
        futureScenario = .present
        futureCityLabels = []
        lineagePlaying = false
        lineageLabels = []
        cosmicJourney = .none
        cosmicScale = 0.0
        renderer?.snapToEarthCamera()
        cosmicTimeGa = -0.320
        timeMa = GeoCatalog.maxT
        accordionFocus = .phanerozoic
        rightPanelTab = .timeline
        playing = true
        renderer?.markDirty()
    }

    func jumpToScaleTier(_ tierIndex: Int) {
        let idx = max(0, min(CosmicScaleCatalog.tiers.count - 1, tierIndex))
        let anchor = CosmicScaleCatalog.tiers[idx].sAnchor
        cosmicJourney = .none
        playing = false
        if idx > 0 {
            futureScenario = .present
            futureCityLabels = []
            lineagePlaying = false
            lineageLabels = []
        }
        if mode != .drift { mode = .drift }
        if idx == 0 {
            returnToEarth()
        } else {
            rightPanelTab = .astronomy
            showCosmicTimeline = true
            renderer?.animateCosmicScale(to: anchor)
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    func returnToEarth() {
        cosmicJourney = .none
        playing = false
        renderer?.animateCosmicScale(to: 0.0)
        if cosmicGenesisLinked {
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func startGenesisDescent() {
        if mode != .drift { mode = .drift }
        cosmicGenesisLinked = true
        showCosmicTimeline = true
        if cosmicScale < 0.8 {
            startFromBigBang()
        } else {
            rightPanelTab = .astronomy
            renderer?.cancelScaleAnimation()
            cosmicJourney = .descentToEarth
            playing = true
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        }
    }

    func startCosmicRewind() {
        if mode != .drift { mode = .drift }
        playing = false
        cosmicGenesisLinked = true
        rightPanelTab = .astronomy
        showCosmicTimeline = true
        if cosmicScale > 7.6 {
            cosmicScale = 0.0
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        renderer?.cancelScaleAnimation()
        cosmicJourney = .rewindToBigBang
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    func toggleGenesisDescent() {
        if isPlayingForward {
            playing = false
            cosmicJourney = .none
        } else {
            startGenesisDescent()
        }
    }

    func syncAccordionForPlayback() {
        let desired: AccordionFocus
        if cosmicScale > 0.35 || cosmicTimeGa < -4.56 || cosmicTimeGa > 0.001 {
            desired = .cosmic
        } else if cosmicTimeGa < -2.50 {
            desired = .earth
        } else if cosmicTimeGa < -0.5388 {
            desired = .proterozoic
        } else if cosmicTimeGa < -0.066 {
            desired = .phanerozoic
        } else {
            desired = .cenozoic
        }
        if accordionFocus != desired {
            accordionFocus = desired
        }
    }

    func selectCosmicTime(_ ga: Double, pausePlayback: Bool = true, autoAccordion: Bool = false) {
        if pausePlayback {
            playing = false
            cosmicJourney = .none
        }
        let clamped = max(CosmicCatalog.minGa, min(CosmicCatalog.maxGa, ga))
        if abs(clamped) > 0.00025 && futureScenario != .present {
            futureScenario = .present
        }
        cosmicTimeGa = clamped
        if clamped >= -0.3205 && clamped <= 0.0005 {
            timeMa = max(0, min(GeoCatalog.maxT, -clamped * 1000.0))
            if cosmicScale > 0.35 && cosmicGenesisLinked {
                renderer?.animateCosmicScale(to: 0.0)
            }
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
        cosmicJourney = .none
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

    func openFutureClimateTab() {
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        lineagePlaying = false
        lineageLabels = []
        showCosmicTimeline = true
        withAnimation(.easeInOut(duration: 0.25)) {
            rightPanelTab = .future
        }
        if cosmicScale > 0.05 {
            renderer?.animateCosmicScale(to: 0.0)
        }
        if abs(cosmicTimeGa) > 0.005 {
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        renderer?.markDirty()
    }

    func selectFutureScenario(_ scenario: FutureClimateScenario) {
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        lineagePlaying = false
        lineageLabels = []
        showCosmicTimeline = true
        withAnimation(.easeInOut(duration: 0.25)) {
            rightPanelTab = .future
            futureScenario = scenario
        }
        if cosmicScale > 0.05 {
            renderer?.animateCosmicScale(to: 0.0)
        }
        if abs(cosmicTimeGa) > 0.005 || abs(timeMa) > 0.05 {
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        renderer?.markDirty()
    }

    func openHumanLineageTab(focusFamilyOnly: Bool = false) {
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        futureScenario = .present
        futureCityLabels = []
        showCosmicTimeline = true
        if focusFamilyOnly {
            lineageViewMode = .familyOnly
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            rightPanelTab = .lineage
        }
        if cosmicScale > 0.05 {
            renderer?.animateCosmicScale(to: 0.0)
        }
        if abs(cosmicTimeGa) > 0.005 || abs(timeMa) > 0.05 {
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        renderer?.rebuildLineageGeometry()
        // Frame Eurasia smoothly so Out-of-Africa through East Asia & Seoul reads immediately!
        renderer?.flyTo(lon: 96.0, lat: 28.0, targetZoomRatio: 0.88)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        renderer?.markDirty()
    }

    func startLineagePlayback(familyFocus: Bool = false) {
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        futureScenario = .present
        showCosmicTimeline = true
        if rightPanelTab != .lineage {
            withAnimation(.easeInOut(duration: 0.22)) { rightPanelTab = .lineage }
        }
        if cosmicScale > 0.05 { renderer?.animateCosmicScale(to: 0.0) }
        if abs(cosmicTimeGa) > 0.005 { cosmicTimeGa = 0.0; timeMa = 0.0 }
        if familyFocus {
            lineageViewMode = .combined
            lineageFilter = .all
            lineageShowAhnY = true
            lineageShowAhnMt = true
            lineageShowLeeMt = true
            lineageTimeKya = 90.0
            renderer?.flyTo(lon: 96.0, lat: 29.0, targetZoomRatio: 0.84)
        } else {
            if lineageTimeKya < 2.0 {
                lineageTimeKya = (lineageViewMode == .familyOnly) ? 90.0 : 240.0
            }
        }
        lineagePlaying = true
        renderer?.rebuildLineageGeometry()
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        renderer?.markDirty()
    }

    func toggleLineagePlayback() {
        if lineagePlaying {
            lineagePlaying = false
        } else {
            startLineagePlayback(familyFocus: false)
        }
    }

    func focusLineageNode(_ node: LineageNode, jumpTime: Bool = false) {
        selectedLineageNodeId = node.id
        selectedLineageChapterId = node.chapterId
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        lineagePlaying = false
        if cosmicScale > 0.05 { renderer?.animateCosmicScale(to: 0.0) }
        if abs(cosmicTimeGa) > 0.005 { cosmicTimeGa = 0.0; timeMa = 0.0 }
        let zr: Double = node.isConvergenceStar ? 0.56 : (node.isFamily ? 0.64 : 0.72)
        let dur = renderer?.flyTo(lon: node.lon, lat: node.lat, targetZoomRatio: zr) ?? 1.1
        let targetKya = max(0.0, node.ageKya - 0.5)
        if jumpTime || playheadClock.lineageTimeKya > node.ageKya {
            renderer?.animateLineageTime(to: targetKya, duration: dur)
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func focusLineageChapter(_ chapter: LineageChapter) {
        selectedLineageChapterId = chapter.id
        if let leadNode = HumanLineageCatalog.nodes.first(where: { $0.chapterId == chapter.id }) {
            selectedLineageNodeId = leadNode.id
        }
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        lineagePlaying = false
        if cosmicScale > 0.05 { renderer?.animateCosmicScale(to: 0.0) }
        if abs(cosmicTimeGa) > 0.005 { cosmicTimeGa = 0.0; timeMa = 0.0 }
        let dur = renderer?.flyTo(lon: chapter.focusLon, lat: chapter.focusLat, targetZoomRatio: chapter.focusZoom) ?? 1.25
        renderer?.animateLineageTime(to: chapter.targetKya, duration: dur)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func stepLineageChapter(by delta: Int) {
        let all = HumanLineageCatalog.chapters
        guard !all.isEmpty else { return }
        let curIdx = all.firstIndex(where: { $0.id == selectedLineageChapterId }) ?? 0
        let nextIdx = (curIdx + delta + all.count) % all.count
        focusLineageChapter(all[nextIdx])
    }

    func focusLineageCamera(lon: Double, lat: Double, zoom: Double) {
        if mode != .drift { mode = .drift }
        if cosmicScale > 0.05 { renderer?.animateCosmicScale(to: 0.0) }
        renderer?.flyTo(lon: lon, lat: lat, targetZoomRatio: zoom)
    }

    func focusFutureCity(_ city: FutureCityProjection) {
        selectedFutureCityId = city.id
        if mode != .drift { mode = .drift }
        playing = false
        cosmicJourney = .none
        if cosmicScale > 0.05 {
            renderer?.animateCosmicScale(to: 0.0)
        }
        if abs(cosmicTimeGa) > 0.005 || abs(timeMa) > 0.05 {
            cosmicTimeGa = 0.0
            timeMa = 0.0
        }
        renderer?.flyTo(lon: city.lon, lat: city.lat, targetZoomRatio: 0.66)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func focusCapital(index i: Int) {
        cosmicJourney = .none
        if cosmicScale > 0.05 {
            cosmicScale = 0.0
            renderer?.snapToEarthCamera()
        }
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
        let tag: String
        if mode == .drift && cosmicScale > 0.35 {
            tag = "grid-globe-cosmic-tier\(activeScaleTierIndex)"
        } else if mode == .drift {
            tag = "grid-globe-\(CosmicCatalog.shortGaTag(cosmicTimeGa).replacingOccurrences(of: " ", with: ""))"
        } else {
            tag = "globe-\(globeResolution.rawValue)"
        }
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
