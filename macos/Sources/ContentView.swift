import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var effectiveDark: Bool {
        colorScheme == .dark || state.spaceDarkness > 0.55
    }

    private var activeGlassPalette: GlassPalette {
        if state.isLineageActive {
            return (state.lineageFilter == .maternalMt) ? .pink : .sky
        }
        return GlassPalette.forCosmic(ga: state.cosmicTimeGa, scale: state.cosmicScale, futureScenario: state.futureScenario)
    }

    private var accentColor: Color {
        activeGlassPalette.deep(isDark: effectiveDark)
    }

    var body: some View {
        globeWorkspace
            .environment(\.crystalGlassStyle, state.glassStyle)
            .preferredColorScheme(state.theme.colorScheme)
            #if os(macOS)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("", selection: $state.mode) {
                        Text(state.l10n.modeDrift).tag(AppMode.drift)
                        Text(state.l10n.modeGlobe).tag(AppMode.globe)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    if state.mode == .drift {
                        Button {
                            if state.cosmicScale > 0.35 {
                                state.returnToEarth()
                            } else {
                                state.startGenesisDescent()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: state.cosmicScale > 0.35 ? "globe.asia.australia.fill" : "sparkles")
                                Text(state.cosmicScale > 0.35
                                     ? state.l10n.pick("지구", "Earth", "地球")
                                     : state.l10n.pick("태초 → 종말", "Big Bang → End", "太古→終焉"))
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .help(state.cosmicScale > 0.35
                              ? state.l10n.pick("지구로 즉시 복귀 (⌘0)", "Return to Earth (⌘0)", "地球へ戻る (⌘0)")
                              : state.l10n.pick("태초의 우주(-13.8 Ga)에서 현재·미래 지형 변화·지구 종말(+5.0 Ga)까지 자동 재생 (⇧Space)",
                                                "Auto-play unbroken 18.8 Ga journey from Big Bang through Present & Future to Earth's End (+5.0 Ga) (⇧Space)",
                                                "太古の宇宙(-13.8 Ga)から現在・未来地形変化・地球終焉(+5.0 Ga)まで自動再生 (⇧Space)"))

                        Button {
                            if state.rightPanelTab == .future {
                                state.selectFutureScenario(.present)
                                withAnimation(.easeInOut(duration: 0.2)) { state.rightPanelTab = .timeline }
                            } else {
                                state.openFutureClimateTab()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: state.futureScenario.isIceAge ? "snowflake" : "thermometer.sun.fill")
                                    .foregroundStyle(state.futureScenario != .present ? Color(hex: state.futureScenario.accentHex) : .primary)
                                Text(state.l10n.pick("미래 기후", "Future", "未来気候"))
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .help(state.l10n.pick("온난화(+66 m) · 빙하기(-130 m) 미래 지형 및 도시 시나리오",
                                              "Global Warming (+66 m) & Ice Age (-130 m) Future Terrain & Cities",
                                              "温暖化(+66m)・氷河期(-130m)の未来地形と都市シナリオ"))

                        Button {
                            if state.rightPanelTab == .lineage {
                                state.lineagePlaying = false
                                withAnimation(.easeInOut(duration: 0.2)) { state.rightPanelTab = .timeline }
                            } else {
                                state.openHumanLineageTab()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "point.3.connected.trianglepath.dotted")
                                    .foregroundStyle(state.rightPanelTab == .lineage ? Color(hex: 0x38BDF8) : .primary)
                                Text(state.l10n.pick("인류 계통", "Lineage", "人類系統"))
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .help(state.l10n.pick("전 인류 30만 년 이동 경로 및 Ahn(남)·Lee(여) 가계 계통지리",
                                              "Global Human Lineage Phylogeography & Ahn/Lee Family Routes",
                                              "全人類30万年の移動経路とAhn・Lee家系系統地理"))

                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                                state.showCosmicTimeline.toggle()
                            }
                        } label: {
                            Image(systemName: "sidebar.right")
                                .foregroundStyle(state.showCosmicTimeline ? accentColor : .primary)
                        }
                        .help(state.l10n.pick("우주 · 지구 정보 패널 토글 (⌘T)", "Toggle Cosmic Info & Timeline Panel (⌘T)", "宇宙・地球パネル切替 (⌘T)"))
                    }

                    Button {
                        state.showSearch.toggle()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .help("\(state.l10n.searchTitle) (⌘F)")
                    .popover(isPresented: $state.showSearch, arrowEdge: .bottom) {
                        CapitalSearchPopover(state: state)
                    }

                    Button {
                        state.exportHighResPNG()
                    } label: {
                        Image(systemName: "camera")
                    }
                    .help("\(state.l10n.exportPNG) (⌘S)")

                    Button {
                        state.showInspector = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .help("\(state.l10n.infoTitle) (⌘I)")

                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            state.glassStyle = (state.glassStyle == .balanced) ? .ultraClear : .balanced
                        }
                        PlatformHaptics.alignment()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: state.glassStyle.sfSymbol)
                                .foregroundStyle(accentColor)
                            Text(state.glassStyle.shortTitle(state.lang))
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .help(state.l10n.pick("크리스털 글래스 전환: 균형 크리스털 ↔ 초투명 크리스털",
                                          "Switch Crystal Glass UI: Balanced Crystal ↔ Ultra-Clear Crystal",
                                          "クリスタルガラス切替：バランス ↔ 超透明"))

                    Menu {
                        ForEach(AppLang.allCases) { l in
                            Button { state.lang = l } label: {
                                HStack {
                                    Text(l.badge)
                                    if state.lang == l { Image(systemName: "checkmark") }
                                }
                            }
                        }
                        Divider()
                        Menu(state.l10n.pick("크리스털 글래스", "Crystal Glass", "クリスタルガラス")) {
                            ForEach(CrystalGlassStyle.allCases) { gs in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) { state.glassStyle = gs }
                                } label: {
                                    HStack {
                                        Label(gs.title(state.lang), systemImage: gs.sfSymbol)
                                        if state.glassStyle == gs { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        }
                        Menu(state.l10n.themeTitle) {
                            themeMenuItem(.system, label: state.l10n.themeSystem)
                            themeMenuItem(.light, label: state.l10n.themeLight)
                            themeMenuItem(.dark, label: state.l10n.themeDark)
                        }
                    } label: {
                        Text(state.lang.badge)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 6)
                    }
                }
            }
            .frame(minWidth: 1120, minHeight: 720)
            #else
            .sheet(isPresented: $state.showCompactDrawer) {
                CosmicRightColumnView(state: state, panelWidth: nil, showFaunaCard: true)
                    .padding(.horizontal, 12)
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                    .environment(\.colorScheme, effectiveDark ? .dark : colorScheme)
                    .environment(\.crystalGlassStyle, state.glassStyle)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                    .presentationCornerRadius(24)
                    .presentationBackground(.ultraThinMaterial)
            }
            .sheet(isPresented: $state.showSearch) {
                CapitalSearchPopover(state: state)
                    .environment(\.crystalGlassStyle, state.glassStyle)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationBackground(.ultraThinMaterial)
            }
            #endif
            .sheet(isPresented: $state.showInspector) {
                VerificationSheetView(state: state)
            }
            .sheet(isPresented: $state.showPanorama) {
                CosmicPanoramaSheet(state: state)
            }
            .sheet(item: $state.selectedEraDetail) { _ in
                EraLifeDetailSheet(state: state, specimen: $state.selectedEraDetail)
            }
    }

    @ViewBuilder
    private func themeMenuItem(_ choice: ThemeChoice, label: String) -> some View {
        Button { state.theme = choice } label: {
            HStack {
                Text(label)
                if state.theme == choice { Image(systemName: "checkmark") }
            }
        }
    }

    // MARK: - Full-bleed Metal Globe Workspace + Responsive Mac / iPad / Foldable iPhone / iPhone Layout

    private func syncLayoutInsets(left: CGFloat, right: CGFloat) {
        if abs(state.layoutLeftInset - left) > 0.5 || abs(state.layoutRightInset - right) > 0.5 {
            state.layoutLeftInset = left
            state.layoutRightInset = right
            state.renderer?.markDirty()
        }
    }

    private var globeWorkspace: some View {
        let overlayScheme: ColorScheme = (state.spaceDarkness > 0.55) ? .dark : colorScheme
        return GeometryReader { geo in
            #if os(macOS)
            let desiredLeft: CGFloat = (state.mode == .drift) ? 228 : 0
            let desiredRight: CGFloat = (state.mode == .drift && state.showCosmicTimeline) ? 386 : 0
            ZStack {
                // Full-bleed 120Hz Metal Canvas (Sky + Globe + Clouds + Rayleigh/Mie + 8-Tier Cosmic Zoom)
                MetalGlobeView(state: state)
                    .ignoresSafeArea()

                // Isolated 60/120 Hz Leaf Overlay for 3D-Projected Labels (zero whole-window SwiftUI diffing!)
                GlobeOverlayLabelsView(labels: state.overlayLabels, state: state)

                // All Floating Glass Panels & HUD (gracefully shift to high-contrast dark observatory glass in deep space!)
                ZStack {
                    // Left Floating True-Proportion + Accordion Time Spine (Drift mode)
                    if state.mode == .drift {
                        HStack(alignment: .top) {
                            TimeColumnView(state: state, panelWidth: 204)
                                .padding(.leading, 14)
                                .padding(.top, 14)
                                .padding(.bottom, 76)
                            Spacer()
                        }
                    }

                    // Top-left floating Era / Cosmic Scale HUD (Drift mode)
                    if state.mode == .drift {
                        eraHudCard(maxTextWidth: 310)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .padding(.leading, 228)
                            .padding(.top, 14)
                            .allowsHitTesting(false)
                    }

                    // RIGHT SPACE: Unified Dual-Tab Cosmic Scale & Timeline Column + Era Fauna Frame
                    if state.mode == .drift && state.showCosmicTimeline {
                        HStack {
                            Spacer()
                            CosmicRightColumnView(state: state, panelWidth: 368)
                                .padding(.trailing, 14)
                                .padding(.top, 14)
                                .padding(.bottom, 14)
                        }
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }

                    // Bottom Controls & Planted Flags Pill (aligned cleanly to the open globe center!)
                    let leftPad: CGFloat = (state.mode == .drift) ? 228 : 18
                    let rightPad: CGFloat = (state.mode == .drift && state.showCosmicTimeline) ? 392 : 18

                    VStack(spacing: 8) {
                        Spacer()
                        plantedFlagBanner
                        globeCursorReadout
                        if state.mode == .globe || (state.mode == .drift && state.cosmicScale <= 0.35) {
                            continentStylePickerPill
                        }
                        bottomControlPill
                            .padding(.bottom, 14)
                    }
                    .padding(.leading, leftPad)
                    .padding(.trailing, rightPad)

                    // Floating Frosted-Glass Capital Hover Card
                    if state.showCapitals && state.isVerifiedPlateRange && state.cosmicScale < 0.08, let hov = state.hoveredCapital {
                        capitalHoverCard(index: hov, containerSize: geo.size)
                            .allowsHitTesting(false)
                    }
                }
                .environment(\.colorScheme, overlayScheme)
            }
            .onAppear { syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: state.mode) { _, _ in syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: state.showCosmicTimeline) { _, _ in syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            #else
            let isCompactPhone = (geo.size.width < 700) || (geo.size.height < 560)
            let isFullPad = geo.size.width >= 1020 && geo.size.height >= 640
            let leftW: CGFloat = isFullPad ? 196 : 158
            let rightW: CGFloat = isFullPad ? 348 : 292
            let topBarReserve: CGFloat = isCompactPhone ? 58 : 60

            let desiredLeft: CGFloat = {
                guard state.mode == .drift else { return 0 }
                if isCompactPhone { return state.showMobileTimeRail ? 186 : 0 }
                return leftW + 20
            }()
            let desiredRight: CGFloat = {
                guard state.mode == .drift else { return 0 }
                if isCompactPhone { return 0 }
                return state.showCosmicTimeline ? (rightW + 20) : 0
            }()

            ZStack {
                // Edge-to-edge 120 Hz ProMotion Metal Globe & Deep Space Canvas
                MetalGlobeView(state: state)
                    .ignoresSafeArea()

                GlobeOverlayLabelsView(labels: state.overlayLabels, state: state)

                ZStack {
                    if isCompactPhone {
                        // FOLDED iPHONE / PORTRAIT iPHONE: Full-bleed Globe + Slide-in Time Rail + Bottom Drawer Sheet
                        if state.mode == .drift && state.showMobileTimeRail {
                            HStack(alignment: .top) {
                                TimeColumnView(state: state, panelWidth: 176)
                                    .padding(.leading, 8)
                                    .padding(.top, topBarReserve)
                                    .padding(.bottom, 76)
                                Spacer()
                            }
                            .transition(.move(edge: .leading).combined(with: .opacity))
                        }

                        if state.mode == .drift {
                            iosCompactEraHud
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .padding(.leading, state.showMobileTimeRail ? 192 : 12)
                                .padding(.trailing, 12)
                                .padding(.top, topBarReserve)
                                .allowsHitTesting(false)
                        }

                        VStack(spacing: 8) {
                            Spacer()
                            plantedFlagBanner
                            iosCompactBottomBar
                                .padding(.horizontal, 10)
                                .padding(.bottom, 8)
                        }
                    } else {
                        // UNFOLDED FOLDABLE iPHONE (700..1019 pt) & FULL iPAD (1020+ pt): Dual-Pane Side-by-Side Observatory
                        if state.mode == .drift {
                            HStack(alignment: .top) {
                                TimeColumnView(state: state, panelWidth: leftW)
                                    .padding(.leading, 10)
                                    .padding(.top, topBarReserve)
                                    .padding(.bottom, 12)
                                Spacer()
                            }

                            let hudMaxW = max(165, min(300, geo.size.width - desiredLeft - desiredRight - 36))
                            if hudMaxW >= 180 {
                                eraHudCard(maxTextWidth: hudMaxW, compactFont: !isFullPad)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                    .padding(.leading, leftW + 18)
                                    .padding(.top, topBarReserve)
                                    .allowsHitTesting(false)
                            }
                        }

                        if state.mode == .drift && state.showCosmicTimeline {
                            HStack {
                                Spacer()
                                CosmicRightColumnView(state: state, panelWidth: rightW)
                                    .padding(.trailing, 10)
                                    .padding(.top, topBarReserve)
                                    .padding(.bottom, 12)
                            }
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }

                        let leftPad: CGFloat = (state.mode == .drift) ? (leftW + 16) : 14
                        let rightPad: CGFloat = (state.mode == .drift && state.showCosmicTimeline) ? (rightW + 16) : 14

                        VStack(spacing: 7) {
                            Spacer()
                            plantedFlagBanner
                            if state.mode == .globe || (state.mode == .drift && state.cosmicScale <= 0.35) {
                                continentStylePickerPill
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                bottomControlPill
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 10)
                        }
                        .padding(.leading, leftPad)
                        .padding(.trailing, rightPad)
                    }

                    // Top Floating Frosted-Glass Navigation Bar (Adapts cleanly between Folded, Unfolded, and iPad)
                    VStack {
                        iosTopBar(isCompactPhone: isCompactPhone, isFullPad: isFullPad)
                            .padding(.horizontal, isCompactPhone ? 10 : 12)
                            .padding(.top, 6)
                        Spacer()
                    }

                    // Floating Capital Info Card when tapped
                    if state.showCapitals && state.isVerifiedPlateRange && state.cosmicScale < 0.08, let hov = state.hoveredCapital {
                        capitalHoverCard(index: hov, containerSize: geo.size)
                            .allowsHitTesting(false)
                    }
                }
                .environment(\.colorScheme, overlayScheme)
            }
            .onAppear { syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: geo.size.width) { _, _ in
                if state.hoveredCapital != nil { state.hoveredCapital = nil }
                syncLayoutInsets(left: desiredLeft, right: desiredRight)
            }
            .onChange(of: geo.size.height) { _, _ in
                if state.hoveredCapital != nil { state.hoveredCapital = nil }
                syncLayoutInsets(left: desiredLeft, right: desiredRight)
            }
            .onChange(of: state.mode) { _, _ in syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: state.showCosmicTimeline) { _, _ in syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: state.showMobileTimeRail) { _, _ in syncLayoutInsets(left: desiredLeft, right: desiredRight) }
            .onChange(of: isCompactPhone) { _, nowCompact in
                // Seamless live fold/unfold transition on Foldable iPhone!
                if !nowCompact {
                    state.showCompactDrawer = false
                    state.showMobileTimeRail = false
                }
                syncLayoutInsets(left: desiredLeft, right: desiredRight)
            }
            #endif
        }
    }

    // MARK: - Shared HUD & Status Banners

    private func eraHudCard(maxTextWidth: CGFloat, compactFont: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: compactFont ? 4 : 5) {
            if state.cosmicScale > 0.35 {
                let tier = state.activeScaleTier
                let tierColor = Color(hex: tier.accentHex)
                HStack(spacing: 5) {
                    Circle().fill(tierColor).frame(width: 6, height: 6)
                    Text("TIER \(tier.id + 1)/8 · \(tier.name(state.lang))")
                        .font(.system(size: compactFont ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(tierColor)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(tierColor.opacity(0.16), in: Capsule())

                Text(CosmicScaleCatalog.formatPhysicalSpan(s: state.cosmicScale, lang: state.lang))
                    .font(.system(size: compactFont ? 19 : 24, weight: .semibold))
                    .monospacedDigit()

                HStack(spacing: 6) {
                    Text(state.cosmicGenesisLinked
                         ? CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang)
                         : state.l10n.pick("현재 우주 구조 (0 Ga)", "Present Universe (0 Ga)", "現在の宇宙構造 (0 Ga)"))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(CosmicScaleCatalog.formatMetersSci(s: state.cosmicScale))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(tierColor)
                }
                Text(tier.genesisEra(state.lang))
                    .font(.caption)
                    .foregroundStyle(.primary.opacity(0.9))
                    .frame(maxWidth: maxTextWidth, alignment: .leading)
            } else if state.futureScenario != .present {
                let sc = state.futureScenario
                let scCol = Color(hex: sc.accentHex)
                HStack(spacing: 6) {
                    Image(systemName: sc.isIceAge ? "snowflake" : "flame.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(scCol)
                    Text(sc.horizon(state.lang))
                        .font(.system(size: compactFont ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(scCol)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(scCol.opacity(0.16), in: Capsule())

                Text(sc.title(state.lang))
                    .font(.system(size: compactFont ? 18 : 22, weight: .semibold))

                HStack(spacing: 8) {
                    Text("ΔSL \(sc.seaLevelLabel)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(scCol)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text("ΔT \(sc.tempDeltaLabel)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text("CO₂ \(sc.co2Label)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if let firstHighlight = sc.terrainHighlights(state.lang).first {
                    Text(firstHighlight)
                        .font(.caption)
                        .foregroundStyle(.primary.opacity(0.9))
                        .frame(maxWidth: maxTextWidth, alignment: .leading)
                }

                if !compactFont { continentStyleLegend }
            } else if state.isLineageActive {
                let linCol = Color(hex: 0x38BDF8)
                let sl = Int(HumanLineageCatalog.estimatedSeaLevelMeters(atKya: state.lineageTimeKya).rounded())
                HStack(spacing: 6) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(linCol)
                    Text(state.lineageViewMode.label(state.lang))
                        .font(.system(size: compactFont ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(linCol)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(linCol.opacity(0.16), in: Capsule())

                Text(HumanLineageCatalog.formatKya(state.lineageTimeKya, lang: state.lang))
                    .font(.system(size: compactFont ? 18 : 22, weight: .semibold))
                    .monospacedDigit()

                HStack(spacing: 8) {
                    if state.lineageSyncIceAgeCoast && sl < -3 {
                        Text(state.l10n.pick("고해수면 \(sl) m (빙하기 대륙붕 노출)",
                                             "Paleo SL \(sl) m (Exposed Shelves)",
                                             "古海面 \(sl) m（大陸棚露出）"))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color(hex: 0x60A5FA))
                    } else {
                        Text(state.l10n.pick("호모 사피엔스 계통지리 · Y-DNA & mtDNA",
                                             "Homo sapiens Phylogeography · Y-DNA & mtDNA",
                                             "ホモ・サピエンス系統地理・Y-DNA & mtDNA"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                if !compactFont && state.lineageViewMode != .globalOnly {
                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            Circle().fill(Color(hex: 0x3B82F6)).frame(width: 6, height: 6)
                            Text("Ahn(♂) Y: O-F8*").font(.system(size: 9.5, weight: .semibold))
                        }
                        HStack(spacing: 3) {
                            Circle().fill(Color(hex: 0xF43F5E)).frame(width: 6, height: 6)
                            Text("Ahn(♂) mt: M7a1a").font(.system(size: 9.5, weight: .semibold))
                        }
                        HStack(spacing: 3) {
                            Circle().fill(Color(hex: 0x10B981)).frame(width: 6, height: 6)
                            Text("Lee(♀) mt: Y1").font(.system(size: 9.5, weight: .semibold))
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color(hex: 0xFBBF24).opacity(0.35), lineWidth: 0.8))
                }

                if !compactFont { continentStyleLegend }
            } else if let fStage = CosmicCatalog.futureStageInfo(at: state.cosmicTimeGa, lang: state.lang) {
                let fCol = Color(hex: fStage.hex)
                HStack(spacing: 5) {
                    Circle().fill(fCol).frame(width: 6, height: 6)
                    Text(fStage.badge)
                        .font(.system(size: compactFont ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(fCol)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(fCol.opacity(0.16), in: Capsule())

                Text(CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang))
                    .font(.system(size: compactFont ? 19 : 24, weight: .semibold))
                    .monospacedDigit()

                Text(fStage.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(fCol)

                Text(fStage.subtitle)
                    .font(.caption)
                    .foregroundStyle(.primary.opacity(0.9))
                    .frame(maxWidth: maxTextWidth, alignment: .leading)

                if !compactFont { continentStyleLegend }
            } else {
                if let moodBadge = state.cosmicMood.badge(state.lang) {
                    HStack(spacing: 5) {
                        Circle().fill(accentColor).frame(width: 6, height: 6)
                        Text(moodBadge)
                            .font(.system(size: compactFont ? 9.5 : 10.5, weight: .semibold))
                            .foregroundStyle(accentColor)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accentColor.opacity(0.14), in: Capsule())
                }

                Text(CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang))
                    .font(.system(size: compactFont ? 22 : 28, weight: .semibold))
                    .monospacedDigit()

                if state.isVerifiedPlateRange {
                    let period = GeoCatalog.period(at: state.timeMa)
                    let event = GeoCatalog.event(at: state.timeMa)
                    Text("\(Int(state.timeMa.rounded())) Ma · \(period.name(state.lang)) · \(period.era(state.lang))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text(event.text(state.lang))
                        .font(.caption)
                        .foregroundStyle(.primary.opacity(0.9))
                        .frame(maxWidth: maxTextWidth, alignment: .leading)

                    if !compactFont {
                        continentStyleLegend
                            .padding(.top, 3)
                    }
                } else {
                    let m = CosmicCatalog.nearestMilestone(to: state.cosmicTimeGa)
                    Text("\(CosmicCatalog.shortGaTag(state.cosmicTimeGa)) · \(m.title(state.lang))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(m.detail(state.lang))
                        .font(.caption)
                        .foregroundStyle(.primary.opacity(0.9))
                        .frame(maxWidth: maxTextWidth, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, compactFont ? 11 : 14)
        .padding(.vertical, compactFont ? 8 : 10)
        .dimensionalFrostedGlass(cornerRadius: 16, palette: activeGlassPalette, isDark: effectiveDark, elevated: false)
    }

    @ViewBuilder
    private var plantedFlagBanner: some View {
        if state.mode == .drift && state.isVerifiedPlateRange && state.cosmicScale < 0.15 && state.showCapitals && !state.plantedCapitals.isEmpty,
           let lastIdx = state.plantedCapitals.last {
            let cap = state.dataset.capitals[lastIdx]
            let ll = state.dataset.capitalLatLon(index: lastIdx, at: state.timeMa)
            HStack(spacing: 10) {
                Image(platformImage: state.dataset.croppedFlag(index: lastIdx))
                    .resizable()
                    .frame(width: 22, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 2.5))
                Text(state.l10n.followText(
                    count: state.plantedCapitals.count,
                    capital: cap.capitalName(state.lang),
                    coords: formatLatLon(ll.lat, ll.lon)
                ))
                .font(.callout.monospacedDigit())
                .lineLimit(1)
                Button(state.l10n.clearFlags) { state.clearFlags() }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 9, verticalPadding: 4))
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 6)
            .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: false)
        }
    }

    @ViewBuilder
    private var globeCursorReadout: some View {
        if state.mode == .globe && !state.cursorReadout.isEmpty {
            Text(state.cursorReadout)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: false)
                .allowsHitTesting(false)
        }
    }

    // MARK: - iOS / iPadOS / Foldable iPhone Floating Glass Controls

    #if os(iOS)
    private func iosTopBar(isCompactPhone: Bool, isFullPad: Bool) -> some View {
        let l10n = state.l10n
        return HStack(spacing: isCompactPhone ? 6 : 7) {
            if isCompactPhone {
                if state.mode == .drift {
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            state.showMobileTimeRail.toggle()
                        }
                        PlatformHaptics.alignment()
                    } label: {
                        Image(systemName: "clock.arrow.2.circlepath")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: state.showMobileTimeRail, horizontalPadding: 9, verticalPadding: 6))
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        state.mode = (state.mode == .drift) ? .globe : .drift
                    }
                    PlatformHaptics.alignment()
                } label: {
                    Text(state.mode == .drift ? l10n.pick("대륙", "Drift", "大陸") : l10n.pick("격자", "Globe", "格子"))
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 9, verticalPadding: 6))

                if state.mode == .drift {
                    Button {
                        if state.cosmicScale > 0.35 { state.returnToEarth() }
                        else { state.startGenesisDescent() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: state.cosmicScale > 0.35 ? "globe.asia.australia.fill" : "sparkles")
                                .font(.system(size: 11, weight: .bold))
                            Text(state.cosmicScale > 0.35
                                 ? l10n.pick("지구", "Earth", "地球")
                                 : l10n.pick("태초→종말", "Big Bang", "太古→終焉"))
                                .font(.system(size: 11.5, weight: .bold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: true, horizontalPadding: 10, verticalPadding: 6))
                }

                Spacer(minLength: 2)

                // Live 1-tap Crystal Glass Style Switcher (Balanced Crystal <-> Ultra-Clear Crystal)
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        state.glassStyle = (state.glassStyle == .balanced) ? .ultraClear : .balanced
                    }
                    PlatformHaptics.alignment()
                } label: {
                    Image(systemName: state.glassStyle.sfSymbol)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(state.glassStyle == .ultraClear ? Color.white : accentColor)
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: state.glassStyle == .ultraClear, verticalPadding: 6.5, circular: true))

                Button {
                    state.showSearch.toggle()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, verticalPadding: 6.5, circular: true))

                Menu {
                    Menu(l10n.pick("크리스털 글래스", "Crystal Glass", "クリスタルガラス")) {
                        ForEach(CrystalGlassStyle.allCases) { gs in
                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) { state.glassStyle = gs }
                            } label: {
                                HStack {
                                    Label(gs.title(state.lang), systemImage: gs.sfSymbol)
                                    if state.glassStyle == gs { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    }
                    Button { state.exportHighResPNG() } label: {
                        Label(l10n.exportPNG, systemImage: "square.and.arrow.up")
                    }
                    Button { state.showInspector = true } label: {
                        Label(l10n.infoTitle, systemImage: "info.circle")
                    }
                    Divider()
                    Menu(l10n.clouds) {
                        cloudPresetRow(.subtle, label: l10n.cloudsSubtle)
                        cloudPresetRow(.vivid, label: l10n.cloudsVivid)
                        cloudPresetRow(.off, label: l10n.cloudsOff)
                        Divider()
                        Button { state.atmosphereOn.toggle() } label: {
                            HStack {
                                Text(l10n.atmosphere)
                                if state.atmosphereOn { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Button { state.autoRotate.toggle() } label: {
                        Label(l10n.spin, systemImage: state.autoRotate ? "checkmark.circle.fill" : "arrow.triangle.2.circlepath")
                    }
                    Button { state.showGraticule.toggle() } label: {
                        Label(l10n.graticule, systemImage: state.showGraticule ? "checkmark.circle.fill" : "globe")
                    }
                    Button { state.showCapitals.toggle() } label: {
                        Label(l10n.capitals, systemImage: state.showCapitals ? "checkmark.circle.fill" : "mappin.and.ellipse")
                    }
                    Divider()
                    Menu(state.lang.badge) {
                        ForEach(AppLang.allCases) { l in
                            Button { state.lang = l } label: {
                                HStack {
                                    Text(l.badge)
                                    if state.lang == l { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    }
                    Menu(l10n.themeTitle) {
                        themeMenuItem(.system, label: l10n.themeSystem)
                        themeMenuItem(.light, label: l10n.themeLight)
                        themeMenuItem(.dark, label: l10n.themeDark)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 13.5, weight: .semibold))
                        .padding(6.5)
                        .crystalPillSurface(palette: activeGlassPalette, isDark: effectiveDark, active: false, glassStyle: state.glassStyle)
                }
            } else {
                // UNFOLDED FOLDABLE iPHONE & FULL iPAD 100% CRYSTAL GLASS TOP BAR
                HStack(spacing: 3) {
                    ForEach([AppMode.drift, AppMode.globe], id: \.self) { m in
                        let active = (state.mode == m)
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) { state.mode = m }
                            PlatformHaptics.alignment()
                        } label: {
                            Text(m == .drift ? l10n.modeDrift : l10n.modeGlobe)
                                .font(.system(size: 11, weight: active ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: active, horizontalPadding: isFullPad ? 10 : 8, verticalPadding: 5))
                    }
                }

                if state.mode == .drift {
                    Button {
                        if state.cosmicScale > 0.35 { state.returnToEarth() }
                        else { state.startGenesisDescent() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: state.cosmicScale > 0.35 ? "globe.asia.australia.fill" : "sparkles")
                            Text(state.cosmicScale > 0.35
                                 ? l10n.pick("지구", "Earth", "地球")
                                 : l10n.pick("태초→종말", "Big Bang→End", "太古→終焉"))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: true, horizontalPadding: 10, verticalPadding: 5.5))

                    Button {
                        if state.rightPanelTab == .future {
                            state.selectFutureScenario(.present)
                            withAnimation(.easeInOut(duration: 0.2)) { state.rightPanelTab = .timeline }
                        } else {
                            state.openFutureClimateTab()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: state.futureScenario.isIceAge ? "snowflake" : "thermometer.sun.fill")
                            if isFullPad {
                                Text(l10n.pick("미래 기후", "Future", "未来気候"))
                                    .font(.caption.weight(.semibold))
                            }
                        }
                    }
                    .buttonStyle(CrystalGlassButtonStyle(
                        palette: activeGlassPalette,
                        isDark: effectiveDark,
                        active: state.rightPanelTab == .future,
                        accentOverride: Color(hex: state.futureScenario.accentHex),
                        horizontalPadding: 9,
                        verticalPadding: 5.5
                    ))

                    Button {
                        if state.rightPanelTab == .lineage {
                            state.lineagePlaying = false
                            withAnimation(.easeInOut(duration: 0.2)) { state.rightPanelTab = .timeline }
                        } else {
                            state.openHumanLineageTab()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "point.3.connected.trianglepath.dotted")
                            if isFullPad {
                                Text(l10n.pick("인류 계통", "Lineage", "人類系統"))
                                    .font(.caption.weight(.semibold))
                            }
                        }
                    }
                    .buttonStyle(CrystalGlassButtonStyle(
                        palette: .sky,
                        isDark: effectiveDark,
                        active: state.rightPanelTab == .lineage,
                        accentOverride: Color(hex: 0x38BDF8),
                        horizontalPadding: 9,
                        verticalPadding: 5.5
                    ))

                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                            state.showCosmicTimeline.toggle()
                        }
                        PlatformHaptics.alignment()
                    } label: {
                        Image(systemName: "sidebar.right")
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: state.showCosmicTimeline, horizontalPadding: 8, verticalPadding: 5.5))
                }

                Spacer(minLength: 4)

                // Live Crystal Glass Switcher (Balanced <-> Ultra-Clear)
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        state.glassStyle = (state.glassStyle == .balanced) ? .ultraClear : .balanced
                    }
                    PlatformHaptics.alignment()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.glassStyle.sfSymbol)
                            .font(.system(size: 11, weight: .semibold))
                        if isFullPad {
                            Text(state.glassStyle.shortTitle(state.lang))
                                .font(.caption.weight(.semibold))
                        }
                    }
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: state.glassStyle == .ultraClear, horizontalPadding: 9, verticalPadding: 5.5))

                Button {
                    state.showSearch.toggle()
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, verticalPadding: 6, circular: true))

                Button {
                    state.exportHighResPNG()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, verticalPadding: 6, circular: true))

                Button {
                    state.showInspector = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, verticalPadding: 6, circular: true))

                Menu {
                    ForEach(AppLang.allCases) { l in
                        Button { state.lang = l } label: {
                            HStack {
                                Text(l.badge)
                                if state.lang == l { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Divider()
                    Menu(l10n.pick("크리스털 글래스", "Crystal Glass", "クリスタルガラス")) {
                        ForEach(CrystalGlassStyle.allCases) { gs in
                            Button {
                                withAnimation(.easeInOut(duration: 0.22)) { state.glassStyle = gs }
                            } label: {
                                HStack {
                                    Label(gs.title(state.lang), systemImage: gs.sfSymbol)
                                    if state.glassStyle == gs { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    }
                    Menu(l10n.themeTitle) {
                        themeMenuItem(.system, label: l10n.themeSystem)
                        themeMenuItem(.light, label: l10n.themeLight)
                        themeMenuItem(.dark, label: l10n.themeDark)
                    }
                } label: {
                    Text(state.lang.badge)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .crystalPillSurface(palette: activeGlassPalette, isDark: effectiveDark, active: false, glassStyle: state.glassStyle)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: true)
    }

    private var iosCompactEraHud: some View {
        let title: String
        let subtitle: String
        let tint: Color

        if state.cosmicScale > 0.35 {
            let tier = state.activeScaleTier
            title = CosmicScaleCatalog.formatPhysicalSpan(s: state.cosmicScale, lang: state.lang)
            subtitle = "TIER \(tier.id + 1)/8 · \(tier.name(state.lang))"
            tint = Color(hex: tier.accentHex)
        } else if state.futureScenario != .present {
            let sc = state.futureScenario
            title = sc.title(state.lang)
            subtitle = "ΔSL \(sc.seaLevelLabel) · ΔT \(sc.tempDeltaLabel)"
            tint = Color(hex: sc.accentHex)
        } else if state.isLineageActive {
            title = HumanLineageCatalog.formatKya(state.lineageTimeKya, lang: state.lang)
            subtitle = state.lineageViewMode.label(state.lang)
            tint = Color(hex: 0x38BDF8)
        } else if let fStage = CosmicCatalog.futureStageInfo(at: state.cosmicTimeGa, lang: state.lang) {
            title = CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang)
            subtitle = fStage.title
            tint = Color(hex: fStage.hex)
        } else if state.isVerifiedPlateRange {
            let period = GeoCatalog.period(at: state.timeMa)
            title = CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang)
            subtitle = "\(Int(state.timeMa.rounded())) Ma · \(period.name(state.lang))"
            tint = accentColor
        } else {
            let m = CosmicCatalog.nearestMilestone(to: state.cosmicTimeGa)
            title = CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang)
            subtitle = m.title(state.lang)
            tint = accentColor
        }

        return HStack(spacing: 8) {
            Circle().fill(tint).frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 16, weight: .bold).monospacedDigit())
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .dimensionalFrostedGlass(cornerRadius: 14, palette: activeGlassPalette, isDark: effectiveDark, elevated: false)
    }

    private var iosCompactBottomBar: some View {
        let l10n = state.l10n
        let inSpace = (state.mode == .drift && state.cosmicScale > 0.35)
        let speeds: [Double] = [0.5, 1.0, 2.0, 4.0]
        let nextSpeed: Double = {
            if let idx = speeds.firstIndex(of: state.speed) {
                return speeds[(idx + 1) % speeds.count]
            }
            return 1.0
        }()
        let styles = ContinentStyle.allCases
        let nextStyle: ContinentStyle = {
            if let idx = styles.firstIndex(of: state.continentStyle) {
                return styles[(idx + 1) % styles.count]
            }
            return .relief
        }()

        return HStack(spacing: 7) {
            if state.mode == .drift {
                Button {
                    if inSpace { state.toggleGenesisDescent() }
                    else { state.togglePlay() }
                    PlatformHaptics.alignment()
                } label: {
                    Image(systemName: state.isPlayingForward ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 20, height: 18)
                }
                .buttonStyle(CrystalGlassButtonStyle(
                    palette: inSpace ? .pink : activeGlassPalette,
                    isDark: effectiveDark,
                    active: true,
                    horizontalPadding: 11,
                    verticalPadding: 7
                ))

                Button {
                    state.startFromBigBang()
                    PlatformHaptics.alignment()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, verticalPadding: 7, circular: true))

                Button {
                    state.speed = nextSpeed
                    PlatformHaptics.alignment()
                } label: {
                    Text(state.speed == 0.5 ? "0.5×" : "\(Int(state.speed))×")
                        .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 9, verticalPadding: 6))

                if !inSpace {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            state.continentStyle = nextStyle
                        }
                        PlatformHaptics.alignment()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: state.continentStyle.sfSymbol)
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(state.continentStyle.shortLabel(state.lang))
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 9, verticalPadding: 6))
                }

                Spacer(minLength: 2)

                Button {
                    state.showCompactDrawer = true
                    PlatformHaptics.alignment()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(l10n.pick("탐험 패널", "Explore", "探索"))
                            .font(.system(size: 11.5, weight: .bold))
                        Image(systemName: "chevron.up")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: true, horizontalPadding: 12, verticalPadding: 7))
            } else {
                // Present-day Grid Globe compact controls
                ForEach(GlobeResolution.allCases) { res in
                    pillToggle(title: res.label, active: state.globeResolution == res) { state.globeResolution = res }
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        state.continentStyle = nextStyle
                    }
                    PlatformHaptics.alignment()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: state.continentStyle.sfSymbol)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(state.continentStyle.shortLabel(state.lang))
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: true, horizontalPadding: 10, verticalPadding: 6))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: true)
    }
    #endif

    @ViewBuilder
    private var continentStyleLegend: some View {
        let l10n = state.l10n
        switch state.continentStyle {
        case .stepped:
            HStack(spacing: 10) {
                legendDot(Color(hex: 0xF6D32D), l10n.legLand)
                legendDot(Color(hex: 0xFBECB2), l10n.legCrust)
                legendDot(Color(hex: 0x81D8D0), l10n.legSea)
            }
        case .curved:
            HStack(spacing: 10) {
                legendDot(Color(hex: 0xD8D47C), l10n.pick("곡선 대륙", "Curved Land", "曲線大陸"))
                legendDot(Color(hex: 0x72D1CE), l10n.legCrust)
                legendDot(Color(hex: 0x2F85A3), l10n.legSea)
            }
        case .relief:
            VStack(alignment: .leading, spacing: 3) {
                LinearGradient(
                    colors: [
                        Color(hex: 0x0A2444), Color(hex: 0x2F85A3), Color(hex: 0x58BFC4),
                        Color(hex: 0x488649), Color(hex: 0xB8AD6A), Color(hex: 0xA87A52), Color(hex: 0xF4F8FC)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 210, height: 6)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5))

                HStack(spacing: 0) {
                    Text(l10n.pick("심해", "Abyss", "深海"))
                    Spacer()
                    Text(l10n.pick("평야", "Plains", "平野"))
                    Spacer()
                    Text(l10n.pick("고원·산맥", "Mountains", "山脈"))
                    Spacer()
                    Text(l10n.pick("만년설 · 등고선", "Peaks · Contours", "万年雪・等高線"))
                }
                .font(.system(size: 8.8))
                .foregroundStyle(.secondary)
                .frame(width: 210)
            }
        }
    }

    private var continentStylePickerPill: some View {
        let lang = state.lang
        return HStack(spacing: 3) {
            ForEach(ContinentStyle.allCases) { style in
                let active = (state.continentStyle == style)
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        state.continentStyle = style
                    }
                    PlatformHaptics.alignment()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: style.sfSymbol)
                            .font(.system(size: 10, weight: .semibold))
                        Text(style.shortLabel(lang))
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                    }
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: active, horizontalPadding: 9, verticalPadding: 4.5))
                .help(style.fullLabel(lang))
            }
        }
        .padding(3.5)
        .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: false)
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2.5)
                .fill(color)
                .frame(width: 9, height: 9)
                .overlay(RoundedRectangle(cornerRadius: 2.5).strokeBorder(Color.black.opacity(0.25), lineWidth: 0.6))
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }

    // MARK: - Bottom Floating 100% Crystal Glass Control Pill

    private var bottomControlPill: some View {
        let l10n = state.l10n
        let inSpace = (state.mode == .drift && state.cosmicScale > 0.35)
        let effectiveDark = (colorScheme == .dark || state.spaceDarkness > 0.55)
        return HStack(spacing: 7) {
            if inSpace {
                Button {
                    state.returnToEarth()
                } label: {
                    Label(l10n.pick("지구로", "Earth", "地球へ"), systemImage: "globe.asia.australia.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: .sky, isDark: effectiveDark, active: false, horizontalPadding: 9, verticalPadding: 5))
                .help(l10n.pick("지구로 즉시 복귀 (⌘0)", "Return to Earth (⌘0)", "地球へ戻る (⌘0)"))

                Button {
                    state.toggleGenesisDescent()
                } label: {
                    Label(state.isPlayingForward
                          ? l10n.pause
                          : l10n.pick("태초 → 지구 하강", "Big Bang → Earth", "太古→地球"),
                          systemImage: state.isPlayingForward ? "pause.fill" : "arrow.down.circle.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: .pink, isDark: effectiveDark, active: true, horizontalPadding: 11, verticalPadding: 5.5))

                Button {
                    state.startFromBigBang()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 8, verticalPadding: 5.5))
                .help(l10n.pick("우주 시작(빅뱅 -13.8 Ga)부터 다시 재생 (⌘R)",
                                "Restart from the Big Bang (-13.8 Ga) (⌘R)",
                                "宇宙の始まり（ビッグバン）から再生 (⌘R)"))

                Button {
                    if state.cosmicJourney == .rewindToBigBang { state.cosmicJourney = .none }
                    else { state.startCosmicRewind() }
                } label: {
                    Image(systemName: state.cosmicJourney == .rewindToBigBang ? "pause.fill" : "arrow.up.circle")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: state.cosmicJourney == .rewindToBigBang, horizontalPadding: 8, verticalPadding: 5.5))
                .help(l10n.pick("우주 끝(태초)으로 거슬러 올라가기", "Rewind outward to Big Bang", "宇宙の果て・太古へ遡る"))

                Divider().frame(height: 16).opacity(0.45)

                HStack(spacing: 3) {
                    ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { sp in
                        pillToggle(title: sp == 0.5 ? "0.5×" : "\(Int(sp))×", active: state.speed == sp) {
                            state.speed = sp
                        }
                    }
                }

                Divider().frame(height: 16).opacity(0.45)

                pillIconToggle(title: l10n.pick("라벨", "Labels", "ラベル"),
                               systemImage: "tag",
                               active: state.showCosmicLabels) { state.showCosmicLabels.toggle() }
                pillIconToggle(title: l10n.pick("생성연동", "Genesis", "形成連動"),
                               systemImage: "clock.arrow.circlepath",
                               active: state.cosmicGenesisLinked) { state.cosmicGenesisLinked.toggle() }
            } else {
                if state.mode == .drift {
                    Button {
                        state.togglePlay()
                    } label: {
                        Label(state.isPlayingForward ? l10n.pause : (state.timeMa <= 0.05 && state.isVerifiedPlateRange ? l10n.replay : l10n.play),
                              systemImage: state.isPlayingForward ? "pause.fill" : "play.fill")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: true, horizontalPadding: 11, verticalPadding: 5.5))

                    Button {
                        state.startFromBigBang()
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 8, verticalPadding: 5.5))
                    .help(l10n.pick("우주 시작(빅뱅 -13.8 Ga)부터 다시 재생 (⌘R)",
                                    "Restart from the Big Bang (-13.8 Ga) (⌘R)",
                                    "宇宙の始まり（ビッグバン）から再生 (⌘R)"))

                    Divider().frame(height: 16).opacity(0.45)

                    HStack(spacing: 3) {
                        ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { sp in
                            pillToggle(title: sp == 0.5 ? "0.5×" : "\(Int(sp))×", active: state.speed == sp) {
                                state.speed = sp
                            }
                        }
                    }

                    Divider().frame(height: 16).opacity(0.45)
                } else {
                    HStack(spacing: 3) {
                        ForEach(GlobeResolution.allCases) { res in
                            pillToggle(title: res.label, active: state.globeResolution == res) { state.globeResolution = res }
                        }
                    }
                    Divider().frame(height: 16).opacity(0.45)
                    HStack(spacing: 4) {
                        ForEach(GeoCatalog.regions) { reg in
                            Button(reg.name(state.lang)) { state.flyTo(lon: reg.lon, lat: reg.lat) }
                                .font(.caption.weight(.medium))
                                .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: false, horizontalPadding: 8, verticalPadding: 4.5))
                        }
                    }
                    Divider().frame(height: 16).opacity(0.45)
                }

                HStack(spacing: 4) {
                    Menu {
                        cloudPresetRow(.subtle, label: l10n.cloudsSubtle)
                        cloudPresetRow(.vivid, label: l10n.cloudsVivid)
                        cloudPresetRow(.off, label: l10n.cloudsOff)
                        Divider()
                        Button { state.atmosphereOn.toggle() } label: {
                            HStack {
                                Text(l10n.atmosphere)
                                if state.atmosphereOn { Image(systemName: "checkmark") }
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: state.cloudPreset == .off ? "cloud" : "cloud.fill")
                            Text(l10n.clouds)
                        }
                        .font(.system(size: 11, weight: state.cloudPreset != .off ? .semibold : .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .crystalPillSurface(palette: activeGlassPalette, isDark: effectiveDark, active: state.cloudPreset != .off, glassStyle: state.glassStyle)
                    }
                    #if os(macOS)
                    .menuStyle(.borderlessButton)
                    #endif
                    .fixedSize()

                    pillIconToggle(title: l10n.spin, systemImage: "arrow.triangle.2.circlepath", active: state.autoRotate) { state.autoRotate.toggle() }
                    pillIconToggle(title: l10n.graticule, systemImage: "globe", active: state.showGraticule) { state.showGraticule.toggle() }
                    pillIconToggle(title: l10n.capitals, systemImage: "mappin.and.ellipse", active: state.showCapitals) { state.showCapitals.toggle() }
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6.5)
        .dimensionalFrostedCapsule(palette: activeGlassPalette, isDark: effectiveDark, elevated: true)
    }

    private func cloudPresetRow(_ preset: CloudPreset, label: String) -> some View {
        Button { state.cloudPreset = preset } label: {
            HStack {
                Text(label)
                if state.cloudPreset == preset { Image(systemName: "checkmark") }
            }
        }
    }

    private func pillToggle(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .bold : .medium).monospacedDigit())
        }
        .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: active, horizontalPadding: 7.5, verticalPadding: 4.5))
    }

    private func pillIconToggle(title: String, systemImage: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 11, weight: active ? .semibold : .medium))
        }
        .buttonStyle(CrystalGlassButtonStyle(palette: activeGlassPalette, isDark: effectiveDark, active: active, horizontalPadding: 8, verticalPadding: 4.5))
    }

    private func capitalHoverCard(index i: Int, containerSize: CGSize) -> some View {
        let cap = state.dataset.capitals[i]
        let t = (state.mode == .drift) ? state.timeMa : 0.0
        let ll = state.dataset.capitalLatLon(index: i, at: t)
        let l10n = state.l10n
        let planted = state.plantedCapitals.contains(i)
        let cardW: CGFloat = 264, cardH: CGFloat = 175

        var x = state.hoverPoint.x + 18, y = state.hoverPoint.y + 18
        if x + cardW > containerSize.width - 14 { x = state.hoverPoint.x - cardW - 18 }
        if y + cardH > containerSize.height - 84 { y = state.hoverPoint.y - cardH - 18 }
        x = max(14, x); y = max(14, y)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Image(platformImage: state.dataset.croppedFlag(index: i))
                    .resizable().interpolation(.high).frame(width: 44, height: 33)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.7))
                VStack(alignment: .leading, spacing: 1) {
                    Text(cap.countryName(state.lang)).font(.headline)
                    if state.lang != .en { Text(cap.en).font(.caption).foregroundStyle(.secondary) }
                }
            }
            HStack(spacing: 4) {
                Text(l10n.capLabel).foregroundStyle(.secondary)
                Text(cap.capitalName(state.lang)).fontWeight(.semibold).foregroundStyle(accentColor)
                if state.lang != .en { Text("· \(cap.cap)").foregroundStyle(.secondary) }
            }.font(.callout)
            let posTitle = (t < 0.5) ? l10n.posPresent : l10n.posPast(l10n.ageText(t))
            Text("\(posTitle): \(formatLatLon(ll.lat, ll.lon))").font(.caption.monospacedDigit())
            if let n = cap.note(state.lang) { Text(n).font(.caption2).foregroundStyle(.secondary) }
            if state.mode == .drift && t > Double(cap.from) + 0.5 { Text(l10n.noteFrom(cap.from)).font(.caption2).foregroundStyle(.secondary) }
            if state.mode == .drift && cap.kind == "ocean" && t > 0.5 { Text(l10n.noteOcean).font(.caption2).foregroundStyle(.secondary) }
            if state.mode == .drift { Text(planted ? l10n.tipUnplant : l10n.tipPlant).font(.caption2).foregroundStyle(.secondary.opacity(0.85)).padding(.top, 2) }
        }
        .padding(12)
        .frame(width: cardW, alignment: .leading)
        .dimensionalFrostedGlass(cornerRadius: 14, palette: activeGlassPalette, isDark: effectiveDark, elevated: true)
        .position(x: x + cardW * 0.5, y: y + cardH * 0.5)
    }
}

/// Dedicated leaf view observing ONLY `OverlayLabelsModel` so 3D-projected astronomical,
/// future-city, and human-lineage badges track smoothly at full native display Hz without triggering
/// layout diffs on the heavy glass panels or timeline spines!
private struct GlobeOverlayLabelsView: View {
    @ObservedObject var labels: OverlayLabelsModel
    let state: AppState

    var body: some View {
        ZStack {
            if !labels.cosmicLabels.isEmpty {
                ZStack {
                    ForEach(labels.cosmicLabels) { lbl in
                        let c = Color(hex: lbl.accentHex)
                        HStack(spacing: 4) {
                            Circle()
                                .fill(c)
                                .frame(width: lbl.prominent ? 6 : 4.5, height: lbl.prominent ? 6 : 4.5)
                                .shadow(color: c.opacity(0.9), radius: 3)
                            VStack(alignment: .leading, spacing: 0.5) {
                                Text(lbl.title)
                                    .font(.system(size: lbl.prominent ? 10.5 : 9.5, weight: lbl.prominent ? .bold : .semibold))
                                    .foregroundStyle(Color.white.opacity(0.95))
                                Text(lbl.subtitle)
                                    .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(c.opacity(0.92))
                            }
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .crystalChip(accent: c, prominent: lbl.prominent, cornerRadius: 7)
                        .opacity(lbl.alpha)
                        .position(x: lbl.position.x + 24, y: lbl.position.y - 16)
                    }
                }
                .allowsHitTesting(false)
            }

            if !labels.futureCityLabels.isEmpty {
                ZStack {
                    ForEach(labels.futureCityLabels) { lbl in
                        let c = Color(hex: lbl.accentHex)
                        Button {
                            if let city = FutureClimateCatalog.cities.first(where: { $0.id == lbl.cityId }) {
                                state.focusFutureCity(city)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(c)
                                    .frame(width: lbl.selected ? 7 : 5.5, height: lbl.selected ? 7 : 5.5)
                                    .shadow(color: c.opacity(0.9), radius: 3)
                                VStack(alignment: .leading, spacing: 0.5) {
                                    Text(lbl.title)
                                        .font(.system(size: lbl.selected ? 10.5 : 9.2, weight: .bold))
                                        .foregroundStyle(Color.white.opacity(0.96))
                                    if lbl.selected || state.futureScenario != .present {
                                        Text(lbl.statusLabel)
                                            .font(.system(size: 8.2, weight: .semibold))
                                            .foregroundStyle(c)
                                    }
                                }
                            }
                            .padding(.horizontal, lbl.selected ? 7.5 : 6)
                            .padding(.vertical, lbl.selected ? 3.5 : 2.5)
                            .crystalChip(accent: c, prominent: lbl.selected, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                        .position(x: lbl.position.x + 22, y: lbl.position.y - 14)
                    }
                }
            }

            if !labels.lineageLabels.isEmpty {
                ZStack {
                    ForEach(labels.lineageLabels) { lbl in
                        let c = Color(hex: lbl.accentHex)
                        Button {
                            if let node = HumanLineageCatalog.node(id: lbl.nodeId) {
                                state.focusLineageNode(node, jumpTime: false)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if lbl.isStar {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(Color(hex: 0xFBBF24))
                                } else {
                                    Circle()
                                        .fill(c)
                                        .frame(width: lbl.selected ? 7 : 5.5, height: lbl.selected ? 7 : 5.5)
                                        .shadow(color: c.opacity(0.9), radius: 3)
                                }
                                VStack(alignment: .leading, spacing: 0.5) {
                                    Text(lbl.badgeText)
                                        .font(.system(size: (lbl.selected || lbl.isStar) ? 10.2 : 9.0, weight: .bold))
                                        .foregroundStyle(lbl.isStar ? Color(hex: 0xFDE68A) : Color.white.opacity(0.96))
                                    Text(lbl.subtitle)
                                        .font(.system(size: 7.8, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(c.opacity(0.95))
                                }
                            }
                            .padding(.horizontal, (lbl.selected || lbl.isStar) ? 7.5 : 6)
                            .padding(.vertical, (lbl.selected || lbl.isStar) ? 3.5 : 2.5)
                            .crystalChip(accent: c, prominent: lbl.selected || lbl.isStar, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                        .position(x: lbl.position.x + 26, y: lbl.position.y - 16)
                    }
                }
            }
        }
    }
}
