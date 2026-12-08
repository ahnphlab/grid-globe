import SwiftUI

/// Unified Right-Side Floating Column Hosting:
///  - Top Segment Switcher: [ 우주 | 연대기 | 미래기후 | 인류계통 ]
///  - Active Panel: CosmicScalePanel / CosmicTimelinePanel / FutureClimatePanel / HumanLineagePanel
///  - Bottom Museum Specimen Frame: EraFaunaCard (stays harmoniously anchored at bottom)
struct CosmicRightColumnView: View {
    @ObservedObject var state: AppState
    var panelWidth: CGFloat? = 368
    var showFaunaCard: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool {
        colorScheme == .dark || state.spaceDarkness > 0.5
    }

    private var headerPalette: GlassPalette {
        switch state.rightPanelTab {
        case .astronomy: return state.cosmicScale > 0.35 ? .sky : .pink
        case .timeline:  return GlassPalette.forCosmic(ga: state.cosmicTimeGa, scale: state.cosmicScale, futureScenario: state.futureScenario)
        case .future:    return state.futureScenario.isIceAge ? .sky : .pink
        case .lineage:   return (state.lineageFilter == .maternalMt) ? .pink : .sky
        }
    }

    private var accentColor: Color {
        headerPalette.deep(isDark: isDark)
    }

    var body: some View {
        let l10n = state.l10n
        let dark = isDark
        VStack(spacing: 8) {
            // Clean 4-mode segment header pill (Scale | Timeline | Future Climate | Human Lineage)
            HStack(spacing: 3) {
                tabPill(tab: .astronomy,
                        icon: "sparkles",
                        label: l10n.pick("우주", "Scale", "宇宙"))
                tabPill(tab: .timeline,
                        icon: "chart.bar.doc.horizontal",
                        label: l10n.pick("연대기", "Timeline", "年表"))
                tabPill(tab: .future,
                        icon: state.futureScenario.isIceAge ? "snowflake" : "thermometer.sun.fill",
                        label: l10n.pick("미래기후", "Future", "未来気候"))
                tabPill(tab: .lineage,
                        icon: "point.3.connected.trianglepath.dotted",
                        label: l10n.pick("인류계통", "Lineage", "人類系統"))
            }
            .padding(4)
            .frame(width: panelWidth)
            .frame(maxWidth: panelWidth == nil ? .infinity : nil)
            .dimensionalFrostedGlass(cornerRadius: 13, palette: headerPalette, isDark: dark, elevated: false)

            if state.rightPanelTab == .astronomy {
                CosmicScalePanel(state: state, panelWidth: panelWidth)
                    .frame(maxHeight: .infinity)
                    .transition(.opacity)
                if showFaunaCard {
                    EraFaunaCard(state: state)
                        .frame(width: panelWidth, height: 106)
                        .frame(maxWidth: panelWidth == nil ? .infinity : nil)
                }
            } else if state.rightPanelTab == .timeline {
                CosmicTimelinePanel(state: state, panelWidth: panelWidth)
                    .frame(maxHeight: .infinity)
                    .transition(.opacity)
                if showFaunaCard {
                    EraFaunaCard(state: state)
                        .frame(width: panelWidth, height: 106)
                        .frame(maxWidth: panelWidth == nil ? .infinity : nil)
                }
            } else if state.rightPanelTab == .future {
                FutureClimatePanel(state: state, panelWidth: panelWidth)
                    .frame(maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                HumanLineagePanel(state: state, panelWidth: panelWidth)
                    .frame(maxHeight: .infinity)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: state.rightPanelTab)
    }

    private func tabPill(tab: RightPanelTab, icon: String, label: String) -> some View {
        let active = (state.rightPanelTab == tab)
        let tabTint: Color = {
            if tab == .future { return Color(hex: state.futureScenario.accentHex) }
            if tab == .lineage { return Color(hex: 0x38BDF8) }
            return accentColor
        }()
        return Button {
            if tab == .future {
                state.openFutureClimateTab()
            } else if tab == .lineage {
                state.openHumanLineageTab()
            } else {
                state.lineagePlaying = false
                withAnimation(.easeInOut(duration: 0.18)) {
                    state.rightPanelTab = tab
                }
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
                Text(label)
                    .font(.system(size: 10, weight: active ? .bold : .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .background(
                ZStack {
                    if active {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [tabTint.opacity(isDark ? 0.52 : 0.68), tabTint.opacity(isDark ? 0.34 : 0.50)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.42), Color.clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.white.opacity(isDark ? 0.04 : 0.22))
                    }
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: active
                                ? [Color.white.opacity(0.82), tabTint.opacity(0.68)]
                                : [Color.white.opacity(isDark ? 0.16 : 0.55), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: active ? 1.0 : 0.7
                    )
            )
            .foregroundStyle(active ? Color.white : Color.primary.opacity(0.80))
            .shadow(color: active ? tabTint.opacity(isDark ? 0.38 : 0.24) : .clear, radius: 5, y: 1.5)
        }
        .buttonStyle(.plain)
    }
}

/// Right-side Astronomical Facts, Telemetry, 8-Scale Stepper & Verified Discoveries Panel
struct CosmicScalePanel: View {
    @ObservedObject var state: AppState
    var panelWidth: CGFloat? = 368
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        (colorScheme == .dark || state.spaceDarkness > 0.5) ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n
        let tier = state.activeScaleTier
        let tierAccent = Color(hex: tier.accentHex)
        let s = state.cosmicScale

        VStack(alignment: .leading, spacing: 8) {
            // 1. Tier Header + Data Basis Transparency Badge
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(tierAccent)
                            .frame(width: 8, height: 8)
                            .shadow(color: tierAccent.opacity(0.7), radius: 4)
                        Text(tier.name(lang))
                            .font(.system(size: 13.5, weight: .bold))
                            .lineLimit(1)
                    }
                    Text(state.cosmicGenesisLinked
                         ? tier.genesisEra(lang)
                         : l10n.pick("현재 우주 구조 스냅샷 (0 Ga)", "Present Universe Structure (0 Ga)", "現在の宇宙構造スナップショット (0 Ga)"))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(tier.basis.label(lang))
                    .font(.system(size: 9.2, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        (tier.basis == .measured ? Color(hex: 0x81D8D0) : Color(hex: 0xF6D32D)).opacity(0.18),
                        in: Capsule()
                    )
                    .foregroundStyle(tier.basis == .measured ? Color(hex: 0x22B8B0) : Color(hex: 0xD97706))
            }

            // 2. Live Astronomical Telemetry Strip (2x2)
            HStack(spacing: 6) {
                telemetryCell(
                    label: l10n.pick("물리 스케일", "Physical Span", "物理スケール"),
                    value: CosmicScaleCatalog.formatPhysicalSpan(s: s, lang: lang),
                    sub: CosmicScaleCatalog.formatMetersSci(s: s),
                    tint: tierAccent
                )
                telemetryCell(
                    label: l10n.pick("시대 · 적색편이", "Epoch · Redshift", "時代・赤方偏移"),
                    value: state.cosmicGenesisLinked
                        ? CosmicCatalog.shortGaTag(state.cosmicTimeGa)
                        : l10n.pick("현재 (0 Ga)", "Now (0 Ga)", "現在 (0 Ga)"),
                    sub: state.cosmicGenesisLinked
                        ? CosmicScaleCatalog.formatRedshift(ga: state.cosmicTimeGa, scale: s)
                        : tier.lightLabel(lang),
                    tint: accentColor
                )
            }

            // 3. 8-Step Logarithmic Quick-Jump Grid (2 rows x 4)
            VStack(spacing: 5) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                    ForEach(CosmicScaleCatalog.tiers) { t in
                        let isSelected = (t.id == tier.id)
                        let c = Color(hex: t.accentHex)
                        Button {
                            state.jumpToScaleTier(t.id)
                        } label: {
                            HStack(spacing: 3) {
                                Text("\(t.id + 1)")
                                    .font(.system(size: 8.5, weight: .bold).monospacedDigit())
                                    .foregroundStyle(isSelected ? c : .secondary)
                                Text(t.short(lang))
                                    .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .padding(.horizontal, 4)
                            .background(
                                isSelected ? c.opacity(0.20) : Color.primary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(isSelected ? c.opacity(0.75) : Color.primary.opacity(0.06), lineWidth: 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Continuous Logarithmic Scale Scrubber (0.0 Earth .. 8.0 Big Bang) — Locked 60/120 Hz Liquid-Glass Leaf!
                LiveCosmicScaleScrubberLeaf(
                    clock: state.playheadClock,
                    state: state,
                    l10n: l10n,
                    isDark: colorScheme == .dark || state.spaceDarkness > 0.5
                )
            }

            // 4. Genesis Journey Action Controls
            HStack(spacing: 5) {
                Button {
                    state.toggleGenesisDescent()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.isPlayingForward ? "pause.fill" : "arrow.down.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(state.isPlayingForward
                             ? l10n.pick("생성 하강 일시정지", "Pause Descent", "降下を一時停止")
                             : l10n.pick("태초 → 현재 지구 생성 하강", "Big Bang → Earth Descent", "太古→現在 形成降下"))
                            .font(.system(size: 10.8, weight: .semibold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .help(l10n.pick("빅뱅(-13.8 Ga)에서 현재 지구까지 시공간을 따라 하강 (⇧Space)",
                                "Descend from the Big Bang (-13.8 Ga) to Present Earth (⇧Space)",
                                "ビッグバンから現在の地球まで形成史を降下 (⇧Space)"))

                Button {
                    if state.cosmicJourney == .rewindToBigBang {
                        state.cosmicJourney = .none
                    } else {
                        state.startCosmicRewind()
                    }
                } label: {
                    Image(systemName: state.cosmicJourney == .rewindToBigBang ? "pause.fill" : "arrow.up.circle")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 26)
                        .background(
                            (state.cosmicJourney == .rewindToBigBang ? tierAccent.opacity(0.24) : Color.primary.opacity(0.08)),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .help(l10n.pick("지구 → 우주 끝(태초)으로 거슬러 올라가기",
                                "Rewind outward from Earth to the Big Bang",
                                "地球から宇宙の果て・太古へ遡る"))

                Button {
                    state.cosmicGenesisLinked.toggle()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: state.cosmicGenesisLinked ? "clock.arrow.circlepath" : "eye")
                            .font(.system(size: 10))
                        Text(state.cosmicGenesisLinked
                             ? l10n.pick("생성연동", "Genesis", "形成連動")
                             : l10n.pick("현재구조", "Present", "現在構造"))
                            .font(.system(size: 9.8, weight: .semibold))
                    }
                    .padding(.horizontal, 7)
                    .frame(height: 26)
                    .background(
                        (state.cosmicGenesisLinked ? Color(hex: 0xF6D32D).opacity(0.22) : Color(hex: 0x81D8D0).opacity(0.20)),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder((state.cosmicGenesisLinked ? Color(hex: 0xD97706) : Color(hex: 0x22B8B0)).opacity(0.45), lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
                .help(l10n.pick("축소 시 형성 시대로 시간을 함께 되감거나, 현재 우주 구조 스냅샷으로 전환",
                                "Toggle between rewinding formation epochs on zoom-out or viewing the present-day universe",
                                "縮小時に形成時代へ遡るか、現在の宇宙構造を表示するか切替"))
            }

            Divider().opacity(0.45)

            // 5. Scrollable Astronomical Facts, Landmark Discoveries & Cosmology Dossier
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    // Section A: Verified Astronomical Facts
                    sectionHeader(icon: "checkmark.seal.fill",
                                  title: l10n.pick("핵심 천문학적 사실", "Verified Astronomical Facts", "主要な天文学的事実"),
                                  tint: tierAccent)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(tier.facts) { fact in
                            HStack(alignment: .top, spacing: 7) {
                                Text(fact.metric)
                                    .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 2.5)
                                    .background(tierAccent.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                                    .foregroundStyle(colorScheme == .dark ? tierAccent : .primary)
                                    .fixedSize(horizontal: true, vertical: false)

                                Text(fact.text(lang))
                                    .font(.system(size: 10.8))
                                    .foregroundStyle(.primary.opacity(0.92))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }

                    // Section B: Planck 2018 Cosmic Energy Composition (highlighted at cosmic scales 5..7)
                    if tier.id >= 5 {
                        cosmicCompositionBar(l10n: l10n)
                    }

                    // Section C: Landmark Astronomical Discoveries
                    sectionHeader(icon: "telescope",
                                  title: l10n.pick("결정적 천문학적 발견", "Landmark Discoveries", "歴史的天文発見"),
                                  tint: accentColor)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(tier.discoveries) { disc in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(disc.year)
                                        .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(accentColor.opacity(0.16), in: Capsule())
                                        .foregroundStyle(accentColor)
                                    Text(disc.source(lang))
                                        .font(.system(size: 10.8, weight: .semibold))
                                        .lineLimit(1)
                                }
                                Text(disc.detail(lang))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6)
                            )
                        }
                    }

                    // Section D: Formation Narrative
                    VStack(alignment: .leading, spacing: 4) {
                        sectionHeader(icon: "book.pages",
                                      title: l10n.pick("우주 생성 서사", "Genesis Context", "形成の物語"),
                                      tint: Color(hex: 0x81D8D0))
                        Text(tier.narrative(lang))
                            .font(.system(size: 10.8))
                            .foregroundStyle(.primary.opacity(0.86))
                            .lineSpacing(2.2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0x81D8D0).opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    // Subtle interaction tip
                    HStack(spacing: 5) {
                        Image(systemName: "hand.pinch")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text(l10n.pick("트랙패드 핀치·스크롤로 지구 ↔ 우주 끝 연속 줌 · 드래그로 3D 회전",
                                       "Pinch or scroll continuously from Earth to the CMB · Drag to orbit in 3D",
                                       "ピンチ・スクロールで地球↔宇宙の果てを連続ズーム・ドラッグで3D回転"))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }
                .padding(.bottom, 4)
            }
        }
        .padding(12)
        .frame(width: panelWidth)
        .frame(maxWidth: panelWidth == nil ? .infinity : nil)
        .dimensionalFrostedGlass(
            cornerRadius: 18,
            palette: s > 0.35 ? .sky : .pink,
            isDark: colorScheme == .dark || state.spaceDarkness > 0.5
        )
    }

    private func telemetryCell(label: String, value: String, sub: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(sub)
                .font(.system(size: 9.2).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frostedSubcard(cornerRadius: 9, tint: tint, isDark: colorScheme == .dark || state.spaceDarkness > 0.5)
    }

    private func sectionHeader(icon: String, title: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.primary)
        }
    }

    private func cosmicCompositionBar(l10n: L10n) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(l10n.pick("우주 에너지 조성 (Planck 2018)", "Cosmic Energy Budget (Planck 2018)", "宇宙のエネルギー組成 (Planck 2018)"))
                    .font(.system(size: 10, weight: .bold))
                Spacer()
                Text("H₀ = 67.4")
                    .font(.system(size: 9, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { g in
                let w = g.size.width
                HStack(spacing: 1.5) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(hex: 0x6366F1))
                        .frame(width: w * 0.685)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(hex: 0xF472B6))
                        .frame(width: w * 0.265)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(hex: 0x81D8D0))
                        .frame(width: max(6, w * 0.049 - 3))
                }
            }
            .frame(height: 8)

            HStack(spacing: 8) {
                compLegend(Color(hex: 0x6366F1), l10n.pick("암흑에너지 68.5%", "Dark Energy 68.5%", "暗黒エネルギー 68.5%"))
                compLegend(Color(hex: 0xF472B6), l10n.pick("암흑물질 26.5%", "Dark Matter 26.5%", "暗黒物質 26.5%"))
                compLegend(Color(hex: 0x81D8D0), l10n.pick("물질 4.9%", "Baryons 4.9%", "通常物質 4.9%"))
            }
        }
        .padding(8)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func compLegend(_ c: Color, _ label: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(c).frame(width: 6, height: 6)
            Text(label).font(.system(size: 8.8, weight: .medium)).foregroundStyle(.secondary)
        }
    }
}

/// Featherlight 60/120 Hz leaf view for the Cosmic Scale Liquid-Glass Scrubber
private struct LiveCosmicScaleScrubberLeaf: View {
    @ObservedObject var clock: PlayheadClockModel
    let state: AppState
    let l10n: L10n
    let isDark: Bool

    var body: some View {
        let s = clock.cosmicScale
        HStack(spacing: 6) {
            Text(l10n.pick("지구", "Earth", "地球"))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
            LiquidGlassScrubber(
                value: Binding(
                    get: { clock.cosmicScale },
                    set: { newVal in
                        state.cosmicJourney = .none
                        state.playing = false
                        state.renderer?.cancelScaleAnimation()
                        clock.setScale(newVal)
                        state.cosmicScale = newVal
                    }
                ),
                range: 0.0...CosmicScaleCatalog.maxScale,
                palette: s > 0.35 ? .sky : .pink,
                isDark: isDark,
                trackHeight: 7.5,
                dropletDiameter: 16
            )
            Text(l10n.pick("태초", "Origin", "太古"))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }
}
