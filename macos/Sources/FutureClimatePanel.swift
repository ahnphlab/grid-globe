import SwiftUI

/// Right-Column Future Climate Scenarios (Global Warming & Milankovitch Ice Age),
/// Future of 16 Present-Day World Cities (with 3D Globe Fly-To), and Peer-Reviewed Paper Citations.
struct FutureClimatePanel: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedRegion: FutureCityRegion = .all
    @State private var expandedPaperId: String? = "ipcc_ar6"
    @State private var showAllPapers: Bool = false

    private var scenario: FutureClimateScenario { state.futureScenario }
    private var scenarioAccent: Color { Color(hex: scenario.accentHex) }

    private var filteredCities: [FutureCityProjection] {
        if selectedRegion == .all { return FutureClimateCatalog.cities }
        return FutureClimateCatalog.cities.filter { $0.region == selectedRegion }
    }

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n

        VStack(alignment: .leading, spacing: 8) {
            // 1. Header + Active Mode Badge + Quick Reset
            HStack(alignment: .center, spacing: 6) {
                Circle()
                    .fill(scenarioAccent)
                    .frame(width: 8, height: 8)
                    .shadow(color: scenarioAccent.opacity(0.7), radius: 4)
                VStack(alignment: .leading, spacing: 1) {
                    Text(scenario.title(lang))
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1)
                    Text(scenario.horizon(lang))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if scenario != .present {
                    Button {
                        state.selectFutureScenario(.present)
                    } label: {
                        Text(l10n.pick("현재 복귀", "Reset", "現在へ"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            // 2. 6-Scenario Selector Grid (Present / 3 Warming / 2 Ice Age)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                ForEach(FutureClimateScenario.allCases) { sc in
                    let active = (sc == scenario)
                    let c = Color(hex: sc.accentHex)
                    Button {
                        state.selectFutureScenario(sc)
                        if let firstPaper = sc.primaryPaperIds.first {
                            expandedPaperId = firstPaper
                        }
                    } label: {
                        VStack(spacing: 1.5) {
                            HStack(spacing: 3) {
                                Image(systemName: sc.isIceAge ? "snowflake" : (sc.isWarming ? "flame.fill" : "globe.asia.australia.fill"))
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundStyle(active ? c : c.opacity(0.78))
                                Text(sc.seaLevelShort(lang))
                                    .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                                    .foregroundStyle(active ? c : .primary)
                            }
                            Text(shortLabel(sc, lang))
                                .font(.system(size: 8.5, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 3)
                        .background(active ? c.opacity(0.18) : Color.primary.opacity(0.045),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(active ? c.opacity(0.65) : Color.primary.opacity(0.07), lineWidth: active ? 1.1 : 0.7)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // 3. Physical Telemetry Strip (Sea Level / Temp / CO2)
            HStack(spacing: 5) {
                metricChip(label: l10n.pick("해수면 변화", "Sea Level", "海面変化"),
                           value: scenario.seaLevelLabel, tint: scenarioAccent)
                metricChip(label: l10n.pick("지구 기온", "Global ΔT", "気温 ΔT"),
                           value: scenario.tempDeltaLabel, tint: scenario.isIceAge ? Color(hex: 0x38BDF8) : Color(hex: 0xF97316))
                metricChip(label: "CO₂",
                           value: scenario.co2Label, tint: Color(hex: 0x81D8D0))
            }

            Divider().opacity(0.35)

            // 4. Scrollable Scientific Dossier: Terrain Changes -> 16 Cities -> Peer-Reviewed Papers
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 11) {
                    // A. Scenario Narrative & Key Terrain Transformations
                    VStack(alignment: .leading, spacing: 6) {
                        Text(scenario.summary(lang))
                            .font(.system(size: 10.8, weight: .regular))
                            .foregroundStyle(.primary.opacity(0.92))
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(2.2)

                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(scenario.terrainHighlights(lang).enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .top, spacing: 5) {
                                    Circle()
                                        .fill(scenarioAccent)
                                        .frame(width: 4.5, height: 4.5)
                                        .padding(.top, 4.5)
                                    Text(line)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(scenarioAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }

                    // B. Future of 16 Present-Day Cities (Click to Fly on 3D Globe!)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(l10n.pick("현재 주요 도시의 미래 (클릭 시 이동)", "Future of Present Cities (Click to Fly)", "主要都市の未来（クリックで移動）"),
                                  systemImage: "building.2.crop.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.primary)
                            Spacer()
                        }

                        // Region Filter Pills
                        HStack(spacing: 4) {
                            ForEach(FutureCityRegion.allCases) { reg in
                                let on = (selectedRegion == reg)
                                Button {
                                    withAnimation(.easeInOut(duration: 0.16)) { selectedRegion = reg }
                                } label: {
                                    Text(reg.label(lang))
                                        .font(.system(size: 9.2, weight: on ? .bold : .medium))
                                        .padding(.horizontal, 6.5)
                                        .padding(.vertical, 3.5)
                                        .background(on ? scenarioAccent.opacity(0.20) : Color.primary.opacity(0.05),
                                                    in: Capsule())
                                        .foregroundStyle(on ? scenarioAccent : .secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // City Cards
                        VStack(spacing: 5) {
                            ForEach(filteredCities) { city in
                                cityCard(city, lang: lang, l10n: l10n)
                            }
                        }
                    }

                    Divider().opacity(0.35)

                    // C. Peer-Reviewed Scientific Paper References
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(l10n.pick("추정 근거 학술 논문", "Peer-Reviewed Scientific Basis", "根拠学術論文"),
                                  systemImage: "doc.text.magnifyingglass")
                                .font(.system(size: 11, weight: .bold))
                            Spacer()
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) { showAllPapers.toggle() }
                            } label: {
                                Text(showAllPapers
                                     ? l10n.pick("핵심 논문만", "Key Papers", "主要論文のみ")
                                     : l10n.pick("전체 10편 보기", "All 10 Papers", "全10編を表示"))
                                    .font(.system(size: 9.2, weight: .semibold))
                                    .foregroundStyle(scenarioAccent)
                            }
                            .buttonStyle(.plain)
                        }

                        let paperList: [ScientificPaperRef] = showAllPapers
                            ? FutureClimateCatalog.papers
                            : scenario.primaryPaperIds.compactMap { FutureClimateCatalog.paper(id: $0) }

                        ForEach(paperList) { paper in
                            paperCard(paper, lang: lang)
                        }
                    }
                }
                .padding(.trailing, 3)
            }
        }
        .padding(11)
        .frame(width: 368)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.10), radius: 14, y: 6)
    }

    // MARK: - Subviews

    private func shortLabel(_ sc: FutureClimateScenario, _ lang: AppLang) -> String {
        switch sc {
        case .present:     return pick(lang, "현재 기준", "Present", "現在基準")
        case .warming2100: return pick(lang, "온난화 2100", "2100 Warm", "温暖化2100")
        case .warming2300: return pick(lang, "빙상 붕괴", "WAIS Melt", "氷床崩壊")
        case .iceFree66m:  return pick(lang, "완전 해빙", "Ice-Free", "完全融解")
        case .iceAgeOnset: return pick(lang, "빙기 개시", "Ice Onset", "氷期開始")
        case .iceAgeMax:   return pick(lang, "극대 빙하기", "Glacial Max", "極大氷河期")
        }
    }

    private func metricChip(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(label)
                .font(.system(size: 8.8, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func cityCard(_ city: FutureCityProjection, lang: AppLang, l10n: L10n) -> some View {
        let isSelected = (state.selectedFutureCityId == city.id)
        let st = city.status(for: scenario)
        let stCol = Color(hex: st.hex)

        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    state.focusFutureCity(city)
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(stCol)
                        .frame(width: 7, height: 7)
                        .shadow(color: stCol.opacity(0.7), radius: 3)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(city.name(lang))
                                .font(.system(size: 11.2, weight: .bold))
                                .foregroundStyle(.primary)
                            Text(city.country(lang))
                                .font(.system(size: 9.2, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        Text("\(city.elevationLabel) · \(city.metroPop)")
                            .font(.system(size: 8.8, weight: .regular))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(st.label(lang))
                        .font(.system(size: 8.8, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(stCol.opacity(0.18), in: Capsule())
                        .foregroundStyle(stCol)
                    Image(systemName: isSelected ? "chevron.up" : "location.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(isSelected ? stCol : .secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isSelected {
                VStack(alignment: .leading, spacing: 6) {
                    Text(city.impact(for: scenario, lang: lang))
                        .font(.system(size: 10.3, weight: .regular))
                        .foregroundStyle(.primary.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(2)

                    // Side-by-side Warming vs Ice Age outlook when viewing Present or detailed comparison
                    if lang == .ko {
                        VStack(alignment: .leading, spacing: 4) {
                            if !scenario.isWarming {
                                HStack(alignment: .top, spacing: 4) {
                                    Text("🔥 온난화(+66m):")
                                        .font(.system(size: 9.2, weight: .bold))
                                        .foregroundStyle(Color(hex: 0xF97316))
                                    Text(city.warming66mKo)
                                        .font(.system(size: 9.3))
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            if !scenario.isIceAge {
                                HStack(alignment: .top, spacing: 4) {
                                    Text("❄️ 빙하기(-130m):")
                                        .font(.system(size: 9.2, weight: .bold))
                                        .foregroundStyle(Color(hex: 0x38BDF8))
                                    Text(city.iceAgeMaxKo)
                                        .font(.system(size: 9.3))
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(6.5)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }

                    // Linked Peer-Reviewed Paper Citations for this City
                    HStack(spacing: 4) {
                        Image(systemName: "book.closed.fill")
                            .font(.system(size: 8.5))
                            .foregroundStyle(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 4) {
                                ForEach(city.paperIds, id: \.self) { pid in
                                    if let p = FutureClimateCatalog.paper(id: pid) {
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                showAllPapers = true
                                                expandedPaperId = pid
                                            }
                                        } label: {
                                            Text(p.citationShort)
                                                .font(.system(size: 8.6, weight: .semibold))
                                                .padding(.horizontal, 5.5)
                                                .padding(.vertical, 2)
                                                .background(scenarioAccent.opacity(0.14), in: Capsule())
                                                .foregroundStyle(scenarioAccent)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 2)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6.5)
        .background(isSelected ? stCol.opacity(0.08) : Color.primary.opacity(0.035),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSelected ? stCol.opacity(0.55) : Color.primary.opacity(0.06), lineWidth: isSelected ? 1.0 : 0.6)
        )
    }

    private func paperCard(_ paper: ScientificPaperRef, lang: AppLang) -> some View {
        let open = (expandedPaperId == paper.id)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    expandedPaperId = open ? nil : paper.id
                }
            } label: {
                HStack(alignment: .top, spacing: 6) {
                    Text(paper.year)
                        .font(.system(size: 8.8, weight: .bold).monospacedDigit())
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(scenarioAccent.opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
                        .foregroundStyle(scenarioAccent)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(paper.citationShort)
                            .font(.system(size: 10.3, weight: .bold))
                            .foregroundStyle(.primary)
                        Text(paper.journal)
                            .font(.system(size: 8.8, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: open ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if open {
                VStack(alignment: .leading, spacing: 4) {
                    Text(paper.title)
                        .font(.system(size: 9.5, weight: .semibold).italic())
                        .foregroundStyle(.primary.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(paper.authors)")
                        .font(.system(size: 8.8))
                        .foregroundStyle(.secondary)
                    Text(paper.finding(lang))
                        .font(.system(size: 9.8))
                        .foregroundStyle(.primary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(1.8)
                    Text("DOI: \(paper.doi)")
                        .font(.system(size: 8.4, weight: .medium).monospaced())
                        .foregroundStyle(scenarioAccent.opacity(0.9))
                        .textSelection(.enabled)
                }
                .padding(.top, 3)
                .transition(.opacity)
            }
        }
        .padding(7.5)
        .background(open ? scenarioAccent.opacity(0.07) : Color.primary.opacity(0.03),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(open ? scenarioAccent.opacity(0.40) : Color.primary.opacity(0.06), lineWidth: 0.7)
        )
    }
}

private func pick(_ lang: AppLang, _ ko: String, _ en: String, _ ja: String) -> String {
    switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
}
