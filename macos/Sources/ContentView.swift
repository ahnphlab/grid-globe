import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var effectiveDark: Bool {
        colorScheme == .dark || state.spaceDarkness > 0.55
    }

    private var accentColor: Color {
        effectiveDark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        ZStack {
            if state.mode == .maps {
                MapsGalleryView(state: state)
                    .transition(.opacity)
            } else {
                globeWorkspace
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.mode)
        .preferredColorScheme(state.theme.colorScheme)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("", selection: $state.mode) {
                    Text(state.l10n.modeDrift).tag(AppMode.drift)
                    Text(state.l10n.modeGlobe).tag(AppMode.globe)
                    Text(state.l10n.modeMaps).tag(AppMode.maps)
                }
                .pickerStyle(.segmented)
                .frame(width: 310)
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

                if state.mode != .maps {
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
                }

                Button {
                    state.showInspector = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .help("\(state.l10n.infoTitle) (⌘I)")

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
        .sheet(isPresented: $state.showInspector) {
            VerificationSheetView(state: state)
        }
        .sheet(isPresented: $state.showPanorama) {
            CosmicPanoramaSheet(state: state)
        }
        .sheet(item: $state.selectedEraDetail) { _ in
            EraLifeDetailSheet(state: state, specimen: $state.selectedEraDetail)
        }
        .frame(minWidth: 1120, minHeight: 720)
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

    // MARK: - Full-bleed Metal Globe Workspace + Left Accordion Spine + Right Cosmic Timeline & Fauna Frame

    private var globeWorkspace: some View {
        let overlayScheme: ColorScheme = (state.spaceDarkness > 0.55) ? .dark : colorScheme
        return GeometryReader { geo in
            ZStack {
                // Full-bleed 120Hz Metal Canvas (Sky + Globe + Clouds + Rayleigh/Mie + 8-Tier Cosmic Zoom)
                MetalGlobeView(state: state)
                    .ignoresSafeArea()

                // 3D-Projected Retina Astronomical Landmark Labels (Active during Cosmic Zoom s > 0.35)
                if state.mode == .drift && state.showCosmicLabels && !state.cosmicLabels.isEmpty {
                    ZStack {
                        ForEach(state.cosmicLabels) { lbl in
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
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3.5)
                            .background(Color(hex: 0x070B16).opacity(0.72), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(c.opacity(lbl.prominent ? 0.55 : 0.28), lineWidth: 0.8)
                            )
                            .opacity(lbl.alpha)
                            .position(x: lbl.position.x + 24, y: lbl.position.y - 16)
                        }
                    }
                    .allowsHitTesting(false)
                }

                // 3D-Projected Clickable Future Climate City Beacons (Active in Future Climate Tab / Scenarios)
                if state.mode == .drift && !state.futureCityLabels.isEmpty {
                    ZStack {
                        ForEach(state.futureCityLabels) { lbl in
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
                                .padding(.horizontal, lbl.selected ? 7 : 5.5)
                                .padding(.vertical, lbl.selected ? 3.5 : 2.5)
                                .background(Color(hex: 0x070B16).opacity(lbl.selected ? 0.88 : 0.72),
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(c.opacity(lbl.selected ? 0.90 : 0.42), lineWidth: lbl.selected ? 1.2 : 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                            .position(x: lbl.position.x + 22, y: lbl.position.y - 14)
                        }
                    }
                }

                // 3D-Projected Clickable Human Lineage & Ahn/Lee Family Haplogroup Badges
                if state.isLineageActive && !state.lineageLabels.isEmpty {
                    ZStack {
                        ForEach(state.lineageLabels) { lbl in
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
                                .padding(.horizontal, (lbl.selected || lbl.isStar) ? 7.5 : 5.5)
                                .padding(.vertical, (lbl.selected || lbl.isStar) ? 3.5 : 2.5)
                                .background(Color(hex: 0x070B16).opacity((lbl.selected || lbl.isStar) ? 0.88 : 0.74),
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(c.opacity((lbl.selected || lbl.isStar) ? 0.92 : 0.45),
                                                      lineWidth: (lbl.selected || lbl.isStar) ? 1.25 : 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                            .position(x: lbl.position.x + 26, y: lbl.position.y - 16)
                        }
                    }
                }

                // All Floating Glass Panels & HUD (gracefully shift to high-contrast dark observatory glass in deep space!)
                ZStack {
                    // Left Floating True-Proportion + Accordion Time Spine (Drift mode)
                    if state.mode == .drift {
                        HStack(alignment: .top) {
                            TimeColumnView(state: state)
                                .padding(.leading, 14)
                                .padding(.top, 14)
                                .padding(.bottom, 76)
                            Spacer()
                        }
                    }

                    // Top-left floating Era / Cosmic Scale HUD (Drift mode)
                    if state.mode == .drift {
                        VStack(alignment: .leading, spacing: 5) {
                            if state.cosmicScale > 0.35 {
                                let tier = state.activeScaleTier
                                let tierColor = Color(hex: tier.accentHex)
                                HStack(spacing: 5) {
                                    Circle().fill(tierColor).frame(width: 6, height: 6)
                                    Text("TIER \(tier.id + 1)/8 · \(tier.name(state.lang))")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(tierColor)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(tierColor.opacity(0.16), in: Capsule())

                                Text(CosmicScaleCatalog.formatPhysicalSpan(s: state.cosmicScale, lang: state.lang))
                                    .font(.system(size: 24, weight: .semibold))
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
                                    .frame(maxWidth: 310, alignment: .leading)
                            } else if state.futureScenario != .present {
                                let sc = state.futureScenario
                                let scCol = Color(hex: sc.accentHex)
                                HStack(spacing: 6) {
                                    Image(systemName: sc.isIceAge ? "snowflake" : "flame.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(scCol)
                                    Text(sc.horizon(state.lang))
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(scCol)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(scCol.opacity(0.16), in: Capsule())

                                Text(sc.title(state.lang))
                                    .font(.system(size: 22, weight: .semibold))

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
                                        .frame(maxWidth: 320, alignment: .leading)
                                }

                                continentStyleLegend
                            } else if state.isLineageActive {
                                let linCol = Color(hex: 0x38BDF8)
                                let sl = Int(HumanLineageCatalog.estimatedSeaLevelMeters(atKya: state.lineageTimeKya).rounded())
                                HStack(spacing: 6) {
                                    Image(systemName: "point.3.connected.trianglepath.dotted")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(linCol)
                                    Text(state.lineageViewMode.label(state.lang))
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(linCol)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(linCol.opacity(0.16), in: Capsule())

                                Text(HumanLineageCatalog.formatKya(state.lineageTimeKya, lang: state.lang))
                                    .font(.system(size: 22, weight: .semibold))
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

                                if state.lineageViewMode != .globalOnly {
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

                                continentStyleLegend
                            } else if let fStage = CosmicCatalog.futureStageInfo(at: state.cosmicTimeGa, lang: state.lang) {
                                let fCol = Color(hex: fStage.hex)
                                HStack(spacing: 5) {
                                    Circle().fill(fCol).frame(width: 6, height: 6)
                                    Text(fStage.badge)
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(fCol)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(fCol.opacity(0.16), in: Capsule())

                                Text(CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang))
                                    .font(.system(size: 24, weight: .semibold))
                                    .monospacedDigit()

                                Text(fStage.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(fCol)

                                Text(fStage.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.primary.opacity(0.9))
                                    .frame(maxWidth: 330, alignment: .leading)

                                continentStyleLegend
                            } else {
                                if let moodBadge = state.cosmicMood.badge(state.lang) {
                                    HStack(spacing: 5) {
                                        Circle().fill(accentColor).frame(width: 6, height: 6)
                                        Text(moodBadge)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(accentColor)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(accentColor.opacity(0.14), in: Capsule())
                                }

                                Text(CosmicCatalog.formatCosmicTime(state.cosmicTimeGa, lang: state.lang))
                                    .font(.system(size: 28, weight: .semibold))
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
                                        .frame(maxWidth: 300, alignment: .leading)

                                    continentStyleLegend
                                        .padding(.top, 3)
                                } else {
                                    let m = CosmicCatalog.nearestMilestone(to: state.cosmicTimeGa)
                                    Text("\(CosmicCatalog.shortGaTag(state.cosmicTimeGa)) · \(m.title(state.lang))")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Text(m.detail(state.lang))
                                        .font(.caption)
                                        .foregroundStyle(.primary.opacity(0.9))
                                        .frame(maxWidth: 300, alignment: .leading)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial.opacity(0.88), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(.leading, 228)
                        .padding(.top, 14)
                        .allowsHitTesting(false)
                    }

                    // RIGHT SPACE: Unified Dual-Tab Cosmic Scale & Timeline Column + Era Fauna Frame
                    if state.mode == .drift && state.showCosmicTimeline {
                        HStack {
                            Spacer()
                            CosmicRightColumnView(state: state)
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

                        if state.mode == .drift && state.isVerifiedPlateRange && state.cosmicScale < 0.15 && state.showCapitals && !state.plantedCapitals.isEmpty,
                           let lastIdx = state.plantedCapitals.last {
                            let cap = state.dataset.capitals[lastIdx]
                            let ll = state.dataset.capitalLatLon(index: lastIdx, at: state.timeMa)
                            HStack(spacing: 10) {
                                Image(nsImage: state.dataset.croppedFlag(index: lastIdx))
                                    .resizable()
                                    .frame(width: 22, height: 16)
                                    .clipShape(RoundedRectangle(cornerRadius: 2.5))
                                Text(state.l10n.followText(
                                    count: state.plantedCapitals.count,
                                    capital: cap.capitalName(state.lang),
                                    coords: formatLatLon(ll.lat, ll.lon)
                                ))
                                .font(.callout.monospacedDigit())
                                Button(state.l10n.clearFlags) { state.clearFlags() }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                            .padding(.leading, 12)
                            .padding(.trailing, 8)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                        }

                        if state.mode == .globe && !state.cursorReadout.isEmpty {
                            Text(state.cursorReadout)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                                .allowsHitTesting(false)
                        }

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
        }
    }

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
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: style.sfSymbol)
                            .font(.system(size: 10, weight: .semibold))
                        Text(style.shortLabel(lang))
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        active ? accentColor : Color.clear,
                        in: Capsule()
                    )
                    .foregroundStyle(active ? Color.white : Color.primary.opacity(0.86))
                }
                .buttonStyle(.plain)
                .help(style.fullLabel(lang))
            }
        }
        .padding(3.5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.11), lineWidth: 1))
        .shadow(color: Color.black.opacity(effectiveDark ? 0.34 : 0.10), radius: 12, y: 4)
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

    // MARK: - Bottom Floating Glass Control Pill

    private var bottomControlPill: some View {
        let l10n = state.l10n
        let inSpace = (state.mode == .drift && state.cosmicScale > 0.35)
        let effectiveDark = (colorScheme == .dark || state.spaceDarkness > 0.55)
        return HStack(spacing: 8) {
            if inSpace {
                Button {
                    state.returnToEarth()
                } label: {
                    Label(l10n.pick("지구로", "Earth", "地球へ"), systemImage: "globe.asia.australia.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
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
                .buttonStyle(.borderedProminent)
                .tint(effectiveDark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B))
                .foregroundStyle(.white)
                .controlSize(.small)

                Button {
                    state.startFromBigBang()
                } label: {
                    Image(systemName: "backward.end.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(l10n.pick("우주 시작(빅뱅 -13.8 Ga)부터 다시 재생 (⌘R)",
                                "Restart from the Big Bang (-13.8 Ga) (⌘R)",
                                "宇宙の始まり（ビッグバン）から再生 (⌘R)"))

                Button {
                    if state.cosmicJourney == .rewindToBigBang { state.cosmicJourney = .none }
                    else { state.startCosmicRewind() }
                } label: {
                    Image(systemName: state.cosmicJourney == .rewindToBigBang ? "pause.fill" : "arrow.up.circle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(l10n.pick("우주 끝(태초)으로 거슬러 올라가기", "Rewind outward to Big Bang", "宇宙の果て・太古へ遡る"))

                Divider().frame(height: 16)

                HStack(spacing: 2) {
                    ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { sp in
                        pillToggle(title: sp == 0.5 ? "0.5×" : "\(Int(sp))×", active: state.speed == sp) {
                            state.speed = sp
                        }
                    }
                }

                Divider().frame(height: 16)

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
                    .buttonStyle(.borderedProminent)
                    .tint(effectiveDark ? .white : .black)
                    .foregroundStyle(effectiveDark ? .black : .white)
                    .controlSize(.small)

                    Button {
                        state.startFromBigBang()
                    } label: {
                        Image(systemName: "backward.end.fill")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(l10n.pick("우주 시작(빅뱅 -13.8 Ga)부터 다시 재생 (⌘R)",
                                    "Restart from the Big Bang (-13.8 Ga) (⌘R)",
                                    "宇宙の始まり（ビッグバン）から再生 (⌘R)"))

                    Divider().frame(height: 16)

                    HStack(spacing: 2) {
                        ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { sp in
                            pillToggle(title: sp == 0.5 ? "0.5×" : "\(Int(sp))×", active: state.speed == sp) {
                                state.speed = sp
                            }
                        }
                    }

                    Divider().frame(height: 16)
                } else {
                    HStack(spacing: 3) {
                        ForEach(GlobeResolution.allCases) { res in
                            pillToggle(title: res.label, active: state.globeResolution == res) { state.globeResolution = res }
                        }
                    }
                    Divider().frame(height: 16)
                    HStack(spacing: 4) {
                        ForEach(GeoCatalog.regions) { reg in
                            Button(reg.name(state.lang)) { state.flyTo(lon: reg.lon, lat: reg.lat) }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                    }
                    Divider().frame(height: 16)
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
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(state.cloudPreset != .off ? Color.primary.opacity(0.14) : Color.clear, in: Capsule())
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    pillIconToggle(title: l10n.spin, systemImage: "arrow.triangle.2.circlepath", active: state.autoRotate) { state.autoRotate.toggle() }
                    pillIconToggle(title: l10n.graticule, systemImage: "globe", active: state.showGraticule) { state.showGraticule.toggle() }
                    pillIconToggle(title: l10n.capitals, systemImage: "mappin.and.ellipse", active: state.showCapitals) { state.showCapitals.toggle() }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        .shadow(color: Color.black.opacity(effectiveDark ? 0.40 : 0.12), radius: 18, y: 6)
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
                .font(.system(size: 11, weight: active ? .semibold : .regular).monospacedDigit())
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(active ? Color.primary : Color.clear, in: Capsule())
                .foregroundStyle(active ? (effectiveDark ? Color.black : Color.white) : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func pillIconToggle(title: String, systemImage: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 11, weight: active ? .semibold : .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(active ? Color.primary : Color.primary.opacity(0.05), in: Capsule())
            .foregroundStyle(active ? (effectiveDark ? Color.black : Color.white) : Color.primary)
        }
        .buttonStyle(.plain)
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
                Image(nsImage: state.dataset.croppedFlag(index: i))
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
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.22), radius: 18, y: 6)
        .position(x: x + cardW * 0.5, y: y + cardH * 0.5)
    }
}
