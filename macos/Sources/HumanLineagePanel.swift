import SwiftUI

/// Right-Column Interactive Panel for Complete Global Human Phylogeography (300 kya -> Present)
/// & Dedicated Ahn (♂) / Lee (♀) Personal Family Lineage Exploration.
struct HumanLineagePanel: View {
    @ObservedObject var state: AppState
    var panelWidth: CGFloat? = 368
    @Environment(\.colorScheme) private var colorScheme
    @State private var expandedFamilySection: Bool = true
    @State private var expandedBranch: LineageFamilyBranch? = .ahnPaternalY
    @State private var expandedPaperId: String? = nil
    @State private var showAllPapers: Bool = false

    private var effectiveDark: Bool {
        colorScheme == .dark || state.spaceDarkness > 0.5
    }

    private var cardBg: Color {
        effectiveDark ? Color.white.opacity(0.055) : Color.black.opacity(0.035)
    }

    private var selectedNode: LineageNode? {
        if let id = state.selectedLineageNodeId, let n = HumanLineageCatalog.node(id: id) {
            return n
        }
        return HumanLineageCatalog.nodes.first
    }

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n

        VStack(alignment: .leading, spacing: 8) {
            // 1. Header & View Mode Switcher
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: 0x38BDF8))
                    Text(l10n.pick("인류 계통 · 이동 경로", "Human Lineage & Migrations", "人類系統・移動経路"))
                        .font(.system(size: 13.5, weight: .bold))
                    Spacer()
                    Text("300 kya → 0")
                        .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(hex: 0x38BDF8))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(hex: 0x38BDF8).opacity(0.14), in: Capsule())
                }

                // 3-Mode View Switcher: [ Global + Family (Default) | Ahn·Lee Only | Global Only ]
                HStack(spacing: 4) {
                    ForEach(LineageViewMode.allCases) { mode in
                        let active = (state.lineageViewMode == mode)
                        let tint: Color = (mode == .familyOnly) ? Color(hex: 0xFBBF24) : Color(hex: 0x38BDF8)
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                state.lineageViewMode = mode
                            }
                            if mode == .familyOnly {
                                state.focusLineageCamera(lon: 102.0, lat: 31.0, zoom: 0.80)
                            } else if mode == .globalOnly {
                                state.focusLineageCamera(lon: 56.0, lat: 20.0, zoom: 1.02)
                            }
                        } label: {
                            Text(mode.label(lang))
                                .font(.system(size: 9.8, weight: active ? .bold : .medium))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .padding(.horizontal, 4)
                                .background(active ? tint.opacity(0.20) : cardBg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(active ? tint.opacity(0.65) : Color.primary.opacity(0.08), lineWidth: active ? 1.1 : 0.7)
                                )
                                .foregroundStyle(active ? tint : .primary.opacity(0.82))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // 4-Track Filter Chips: All | Y-DNA | mtDNA | Archaic Admixture
                HStack(spacing: 4) {
                    ForEach(LineageTrackFilter.allCases) { flt in
                        let active = (state.lineageFilter == flt)
                        let tint: Color = {
                            switch flt {
                            case .all:        return Color(hex: 0x38BDF8)
                            case .paternalY:  return Color(hex: 0x3B82F6)
                            case .maternalMt: return Color(hex: 0xF43F5E)
                            case .archaic:    return Color(hex: 0xF97316)
                            }
                        }()
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { state.lineageFilter = flt }
                        } label: {
                            Text(flt.label(lang))
                                .font(.system(size: 9.2, weight: active ? .bold : .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3.5)
                                .background(active ? tint.opacity(0.18) : Color.clear, in: Capsule())
                                .overlay(Capsule().strokeBorder(active ? tint.opacity(0.55) : Color.primary.opacity(0.10), lineWidth: 0.8))
                                .foregroundStyle(active ? tint : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider().opacity(0.32)

            // 2. Scrollable Body: Time Scrubber + Ahn/Lee Family Showcase + Selected Node + 7 Chapters + Papers
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 9) {
                    timelinePlayerCard(lang: lang, l10n: l10n)

                    if state.lineageViewMode != .globalOnly {
                        familyShowcaseCard(lang: lang, l10n: l10n)
                    }

                    if let node = selectedNode {
                        selectedNodeCard(node: node, lang: lang, l10n: l10n)
                    }

                    if state.lineageViewMode != .familyOnly {
                        globalChaptersSection(lang: lang, l10n: l10n)
                    }

                    scientificReferencesSection(lang: lang, l10n: l10n)
                }
                .padding(.trailing, 3)
                .padding(.bottom, 6)
            }
        }
        .padding(11)
        .frame(width: panelWidth)
        .frame(maxWidth: panelWidth == nil ? .infinity : nil)
        .dimensionalFrostedGlass(
            cornerRadius: 18,
            palette: (state.lineageFilter == .maternalMt) ? .pink : .sky,
            isDark: effectiveDark
        )
    }

    // MARK: - 1. Time Scrubber, Playback & Ice Age Paleocoastline Sync

    @ViewBuilder
    private func timelinePlayerCard(lang: AppLang, l10n: L10n) -> some View {
        let sl = Int(HumanLineageCatalog.estimatedSeaLevelMeters(atKya: state.lineageTimeKya).rounded())

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    state.toggleLineagePlayback()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.lineagePlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text(state.lineagePlaying
                             ? l10n.pick("일시정지", "Pause", "停止")
                             : l10n.pick("여정 재생", "Play", "再生"))
                            .font(.system(size: 10, weight: .bold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: 0x38BDF8).opacity(0.20), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color(hex: 0x38BDF8).opacity(0.55), lineWidth: 0.9))
                    .foregroundStyle(Color(hex: 0x38BDF8))
                }
                .buttonStyle(.plain)

                if state.lineageViewMode != .globalOnly {
                    Button {
                        state.startLineagePlayback(familyFocus: true)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(l10n.pick("Ahn·Lee 재회", "Ahn·Lee Replay", "Ahn·Lee再生"))
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0xFBBF24).opacity(0.18), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color(hex: 0xFBBF24).opacity(0.55), lineWidth: 0.9))
                        .foregroundStyle(Color(hex: 0xFBBF24))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text(HumanLineageCatalog.formatKya(state.lineageTimeKya, lang: lang))
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(.primary)
            }

            LiveLineageScrubberLeaf(
                clock: state.playheadClock,
                state: state,
                palette: (state.lineageFilter == .maternalMt) ? .pink : .sky,
                isDark: effectiveDark
            )

            HStack(spacing: 6) {
                Button {
                    state.lineageSyncIceAgeCoast.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.lineageSyncIceAgeCoast ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 10))
                            .foregroundStyle(state.lineageSyncIceAgeCoast ? Color(hex: 0x60A5FA) : .secondary)
                        Text(l10n.pick("빙하기 해안선 연동", "Ice Age Coasts", "氷河期海岸線連動"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(state.lineageSyncIceAgeCoast ? .primary : .secondary)
                        if state.lineageSyncIceAgeCoast && sl < -3 {
                            Text("(\(sl)m)")
                                .font(.system(size: 9, weight: .bold).monospacedDigit())
                                .foregroundStyle(Color(hex: 0x60A5FA))
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                // Quick Camera Presets
                HStack(spacing: 3) {
                    camPresetPill(l10n.pick("유라시아", "Eurasia", "ユーラシア"), lon: 94.0, lat: 28.0, zoom: 0.88)
                    camPresetPill(l10n.pick("동아시아", "E.Asia", "東アジア"), lon: 123.0, lat: 37.5, zoom: 0.56)
                    camPresetPill("★" + l10n.pick("서울", "Seoul", "ソウル"), lon: 126.98, lat: 37.57, zoom: 0.48)
                }
            }
        }
        .padding(9)
        .frostedSubcard(
            cornerRadius: 11,
            tint: (state.lineageFilter == .maternalMt) ? Color(hex: 0xF472B6) : Color(hex: 0x38BDF8),
            isDark: effectiveDark
        )
    }

    private func camPresetPill(_ label: String, lon: Double, lat: Double, zoom: Double) -> some View {
        Button {
            state.focusLineageCamera(lon: lon, lat: lat, zoom: zoom)
        } label: {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold))
                .padding(.horizontal, 5.5)
                .padding(.vertical, 2.5)
                .background(Color.primary.opacity(effectiveDark ? 0.10 : 0.06), in: Capsule())
                .foregroundStyle(.primary.opacity(0.86))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Special Family Lineage Card: Ahn (♂) & Lee (♀)

    @ViewBuilder
    private func familyShowcaseCard(lang: AppLang, l10n: L10n) -> some View {
        let gold = Color(hex: 0xFBBF24)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "star.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(gold)
                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.pick("Ahn(남) · Lee(여) 가계 계통", "Ahn (♂) & Lee (♀) Family Lineages", "Ahn(男)・Lee(女) 家系系統"))
                        .font(.system(size: 11.5, weight: .bold))
                    Text(l10n.pick("동아프리카 출발 → 3갈래 유라시아 대장정 → 서울 재회",
                                   "East Africa → 3 Eurasian Arcs → Convergence in Seoul",
                                   "東アフリカ出発 → 3系統のユーラシア大移動 → ソウル再会"))
                        .font(.system(size: 8.8))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { expandedFamilySection.toggle() }
                } label: {
                    Image(systemName: expandedFamilySection ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }

            if expandedFamilySection {
                // 3 Family Lineage Rows with Toggles + Step-by-Step Ancestry Chips
                familyBranchRow(
                    branch: .ahnPaternalY,
                    isOn: $state.lineageShowAhnY,
                    subtitle: l10n.pick("안길준 부계 · 황하 신석기 확장 (~5–7 kya, 잠정 판정)",
                                        "Kiljoon Ahn paternal · Yellow River Neolithic (~5–7 kya, tentative)",
                                        "父系 · 黄河新石器拡張 (~5–7 kya, 暫定)"),
                    lang: lang
                )

                familyBranchRow(
                    branch: .ahnMaternalMt,
                    isOn: $state.lineageShowAhnMt,
                    subtitle: l10n.pick("안길준 모계 · 빙하기 드러난 동중국해 대륙붕 → 한·일",
                                        "Kiljoon Ahn maternal · Exposed East China Sea shelf → Korea/Japan",
                                        "母系 · 氷河期に露出した東シナ海大陸棚 → 韓日"),
                    lang: lang
                )

                familyBranchRow(
                    branch: .leeMaternalMt,
                    isOn: $state.lineageShowLeeMt,
                    subtitle: l10n.pick("아내(Lee) 모계 · 아무르·오호츠크(니브흐66%·울치38%·아이누20%) · 자녀 공유",
                                        "Wife (Lee) maternal · Amur–Okhotsk (Nivkh 66%, Ulch 38%, Ainu 20%) · Children",
                                        "妻(Lee) 母系 · アムール・オホーツク · 子ども共有"),
                    lang: lang
                )

                // Compact Genetic Inheritance & Seoul Convergence Summary Box
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text(l10n.pick("유전 계승 구조", "Genetic Inheritance", "遺伝継承"))
                            .font(.system(size: 9.2, weight: .bold))
                            .foregroundStyle(gold)
                        Spacer()
                        Button {
                            if let seoul = HumanLineageCatalog.node(id: "fam_seoul") {
                                state.focusLineageNode(seoul, jumpTime: true)
                            }
                        } label: {
                            Text(l10n.pick("★ 서울 합류 보기", "★ Focus Seoul", "★ ソウル表示"))
                                .font(.system(size: 8.8, weight: .bold))
                                .foregroundStyle(gold)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 4) {
                        inheritancePill(title: "Ahn (♂)", lines: ["Y: O-F8*", "mt: M7a1a"], tint: Color(hex: 0x3B82F6))
                        Image(systemName: "plus")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.secondary)
                        inheritancePill(title: "Lee (♀)", lines: ["mt: Y1", l10n.pick("모계 직계", "Maternal", "母系直系")], tint: Color(hex: 0x10B981))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(gold)
                        inheritancePill(title: l10n.pick("자녀", "Children", "子ども"), lines: ["mt: Y1 ✓", l10n.pick("아들 Y: O-F8", "Son Y: O-F8", "息子 Y: O-F8")], tint: gold)
                    }
                }
                .padding(7)
                .background(gold.opacity(effectiveDark ? 0.09 : 0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(gold.opacity(0.28), lineWidth: 0.8))
            }
        }
        .padding(9)
        .background(
            LinearGradient(
                colors: [gold.opacity(effectiveDark ? 0.10 : 0.07), cardBg],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(gold.opacity(0.35), lineWidth: 1.0)
        )
    }

    @ViewBuilder
    private func familyBranchRow(branch: LineageFamilyBranch, isOn: Binding<Bool>, subtitle: String, lang: AppLang) -> some View {
        let col = Color(hex: branch.colorHex)
        let isExp = (expandedBranch == branch)
        let stepNodes = HumanLineageCatalog.familyNodes(for: branch)

        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Button {
                    isOn.wrappedValue.toggle()
                } label: {
                    Image(systemName: isOn.wrappedValue ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12))
                        .foregroundStyle(isOn.wrappedValue ? col : .secondary)
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        expandedBranch = isExp ? nil : branch
                    }
                    if let terminal = stepNodes.dropLast().last {
                        state.focusLineageNode(terminal, jumpTime: false)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(col)
                                .frame(width: 14, height: 3.5)
                            Text(branch.shortTitle(lang))
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(isOn.wrappedValue ? .primary : .secondary)
                            Spacer()
                            Text(branch.terminalHaplogroup)
                                .font(.system(size: 9, weight: .bold).monospacedDigit())
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(col.opacity(0.18), in: Capsule())
                                .foregroundStyle(col)
                        }
                        Text(subtitle)
                            .font(.system(size: 8.7))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .buttonStyle(.plain)
            }

            if isExp && isOn.wrappedValue {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(stepNodes) { node in
                            let sel = (state.selectedLineageNodeId == node.id)
                            Button {
                                state.focusLineageNode(node, jumpTime: true)
                            } label: {
                                VStack(alignment: .leading, spacing: 0.5) {
                                    Text(node.haplogroup)
                                        .font(.system(size: 9, weight: .bold))
                                    Text(node.ageLabel)
                                        .font(.system(size: 7.8).monospacedDigit())
                                        .opacity(0.82)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3.5)
                                .background(sel ? col.opacity(0.28) : col.opacity(0.10),
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(sel ? col : col.opacity(0.32), lineWidth: sel ? 1.1 : 0.7)
                                )
                                .foregroundStyle(sel ? .primary : col)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.leading, 18)
                }
            }
        }
        .padding(7)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(col.opacity(isExp ? 0.45 : 0.16), lineWidth: 0.8))
    }

    private func inheritancePill(title: String, lines: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(title)
                .font(.system(size: 8.8, weight: .bold))
                .foregroundStyle(tint)
            ForEach(lines, id: \.self) { ln in
                Text(ln)
                    .font(.system(size: 8.2, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.88))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    // MARK: - 3. Selected Node Detailed Dossier

    @ViewBuilder
    private func selectedNodeCard(node: LineageNode, lang: AppLang, l10n: L10n) -> some View {
        let col = Color(hex: node.colorHex)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                Circle()
                    .fill(col)
                    .frame(width: 8, height: 8)
                    .padding(.top, 4)
                VStack(alignment: .leading, spacing: 2) {
                    Text(node.title(lang))
                        .font(.system(size: 11.2, weight: .bold))
                    HStack(spacing: 5) {
                        Text(node.region(lang))
                            .font(.system(size: 9.2, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(node.ageLabel)
                            .font(.system(size: 9.2, weight: .bold).monospacedDigit())
                            .foregroundStyle(col)
                    }
                }
                Spacer()
                Button {
                    state.focusLineageNode(node, jumpTime: true)
                } label: {
                    Image(systemName: "scope")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(col)
                        .padding(5)
                        .background(col.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .help(l10n.pick("이 분기점으로 카메라 및 시간 이동", "Fly to node & time", "この分岐点へ移動"))
            }

            Text(node.detail(lang))
                .font(.system(size: 10.2))
                .foregroundStyle(.primary.opacity(0.90))
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(col)
                    .padding(.top, 2)
                Text(node.modern(lang))
                    .font(.system(size: 9.4, weight: .medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let deb = node.debate(lang) {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Color(hex: 0xF59E0B))
                        .padding(.top, 1.5)
                    Text(deb)
                        .font(.system(size: 9.0))
                        .foregroundStyle(Color(hex: 0xF59E0B).opacity(effectiveDark ? 0.95 : 0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(6)
                .background(Color(hex: 0xF59E0B).opacity(0.10), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            if !node.paperIds.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(node.paperIds, id: \.self) { pid in
                            if let paper = HumanLineageCatalog.paper(id: pid) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        showAllPapers = true
                                        expandedPaperId = (expandedPaperId == pid) ? nil : pid
                                    }
                                } label: {
                                    Text(paper.shortCitation)
                                        .font(.system(size: 8.5, weight: .semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2.5)
                                        .background(col.opacity(0.12), in: Capsule())
                                        .foregroundStyle(col)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(9)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(col.opacity(0.38), lineWidth: 1))
    }

    // MARK: - 4. Complete 7-Chapter Global Human Migration Curriculum

    @ViewBuilder
    private func globalChaptersSection(lang: AppLang, l10n: L10n) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(l10n.pick("전 인류 대이주 7단계 커리큘럼", "7 Global Dispersal Chapters", "全人類大移住7ステップ学習"))
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer()
                let curIdx = (HumanLineageCatalog.chapters.firstIndex(where: { $0.id == state.selectedLineageChapterId }) ?? 0) + 1
                HStack(spacing: 4) {
                    Button {
                        state.stepLineageChapter(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 8.5, weight: .bold))
                            .frame(width: 18, height: 18)
                            .background(Color(hex: 0x38BDF8).opacity(0.16), in: Circle())
                            .foregroundStyle(Color(hex: 0x38BDF8))
                    }
                    .buttonStyle(.plain)
                    .help(l10n.pick("이전 단계로 부드럽게 비행", "Fly smoothly to previous chapter", "前のステップへ移動"))

                    Text("\(curIdx)/\(HumanLineageCatalog.chapters.count)")
                        .font(.system(size: 8.8, weight: .bold).monospacedDigit())
                        .foregroundStyle(.secondary)

                    Button {
                        state.stepLineageChapter(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8.5, weight: .bold))
                            .frame(width: 18, height: 18)
                            .background(Color(hex: 0x38BDF8).opacity(0.16), in: Circle())
                            .foregroundStyle(Color(hex: 0x38BDF8))
                    }
                    .buttonStyle(.plain)
                    .help(l10n.pick("다음 단계로 부드럽게 비행", "Fly smoothly to next chapter", "次のステップへ移動"))
                }
            }

            ForEach(HumanLineageCatalog.chapters) { ch in
                let active = (state.selectedLineageChapterId == ch.id)
                let col = Color(hex: ch.accentHex)
                VStack(alignment: .leading, spacing: 5) {
                    Button {
                        state.focusLineageChapter(ch)
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(ch.number)")
                                .font(.system(size: 9.5, weight: .heavy).monospacedDigit())
                                .frame(width: 18, height: 18)
                                .background(col.opacity(active ? 0.90 : 0.22), in: Circle())
                                .foregroundStyle(active ? Color.white : col)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ch.title(lang))
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.primary)
                                Text(ch.spanLabel)
                                    .font(.system(size: 8.8, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(col)
                            }
                            Spacer()
                            Image(systemName: active ? "chevron.down" : "chevron.right")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)

                    if active {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                markerBadge("Y", text: ch.yMarkers, tint: Color(hex: 0x3B82F6))
                            }
                            HStack(spacing: 5) {
                                markerBadge("mt", text: ch.mtMarkers, tint: Color(hex: 0xF43F5E))
                            }
                            Text(ch.summary(lang))
                                .font(.system(size: 9.8))
                                .foregroundStyle(.primary.opacity(0.88))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                        .padding(.leading, 24)
                    }
                }
                .padding(8)
                .background(active ? col.opacity(effectiveDark ? 0.12 : 0.08) : cardBg,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(active ? col.opacity(0.45) : Color.primary.opacity(0.06), lineWidth: 0.8)
                )
            }
        }
    }

    private func markerBadge(_ prefix: String, text: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(prefix)
                .font(.system(size: 8.2, weight: .black))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(tint.opacity(0.22), in: RoundedRectangle(cornerRadius: 3))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 8.8, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary.opacity(0.82))
                .lineLimit(2)
        }
    }

    // MARK: - 5. Scientific Caveat & 15 Peer-Reviewed References

    @ViewBuilder
    private func scientificReferencesSection(lang: AppLang, l10n: L10n) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Disclaimer matching uploaded phylogeography schematic
            VStack(alignment: .leading, spacing: 3) {
                Text(l10n.pick("읽는 법 · 과학적 유의사항", "How to Read · Scientific Caveats", "読み方・科学的留意点"))
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                Text(l10n.pick(
                    "• 경로는 각 하플로그룹의 추정 형성 시기와 지역을 이은 모식도이며, 수천 세대에 걸친 인구 확산이지 한 사람의 여행 기록이 아닙니다.\n• Y 연대는 YFull YTree(v14.07) 형성 추정치, mtDNA 연대는 Soares et al. (2009) 추정치(괄호는 95% 신뢰구간)입니다.\n• 원시 유전형 데이터는 포함하지 않으며 하플로그룹 명칭만 표기합니다.",
                    "• Routes connect estimated origins and times of haplogroups over thousands of generations, not individual journeys.\n• Y-DNA dates follow YFull YTree (v14.07); mtDNA dates follow Soares et al. (2009) with 95% intervals.\n• No raw genotype data is stored or shown—only haplogroup labels.",
                    "• 経路は各ハプログループの推定形成時期と地域を結んだ模式図であり、個人の移動記録ではありません。\n• Y年代はYFull YTree(v14.07)、mtDNA年代はSoares et al.(2009)の推定値（95%信頼区間）です。\n• 遺伝子型データは含まず、ハプログループ名のみ表示しています。"
                ))
                .font(.system(size: 8.7))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .background(cardBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Button {
                withAnimation(.easeInOut(duration: 0.18)) { showAllPapers.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: 0x38BDF8))
                    Text(l10n.pick("근거 논문 · 데이터 출처 (\(HumanLineageCatalog.papers.count)편)",
                                   "Peer-Reviewed Sources (\(HumanLineageCatalog.papers.count))",
                                   "根拠論文・出典 (\(HumanLineageCatalog.papers.count)編)"))
                        .font(.system(size: 10.2, weight: .bold))
                    Spacer()
                    Image(systemName: showAllPapers ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            if showAllPapers {
                ForEach(HumanLineageCatalog.papers) { p in
                    let isOpen = (expandedPaperId == p.id)
                    VStack(alignment: .leading, spacing: 3) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                expandedPaperId = isOpen ? nil : p.id
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 5) {
                                Text(p.shortCitation)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(Color(hex: 0x38BDF8))
                                Spacer()
                                Image(systemName: isOpen ? "minus.circle" : "plus.circle")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Text(p.title)
                            .font(.system(size: 8.8, weight: .medium))
                            .foregroundStyle(.primary.opacity(0.86))
                            .lineLimit(isOpen ? 4 : 1)

                        if isOpen {
                            Text("\(p.authors) (\(p.year)) · \(p.journal)")
                                .font(.system(size: 8.4))
                                .foregroundStyle(.secondary)
                            Text(p.finding(lang))
                                .font(.system(size: 9.1))
                                .foregroundStyle(.primary.opacity(0.92))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                            Text("DOI / Ref: \(p.doi)")
                                .font(.system(size: 8.0).monospaced())
                                .foregroundStyle(Color(hex: 0x38BDF8).opacity(0.85))
                        }
                    }
                    .padding(7)
                    .background(cardBg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(
                        isOpen ? Color(hex: 0x38BDF8).opacity(0.45) : Color.primary.opacity(0.06), lineWidth: 0.8
                    ))
                }
            }
        }
    }
}

/// Featherlight 60/120 Hz leaf view for the Human Lineage Liquid-Glass Scrubber
private struct LiveLineageScrubberLeaf: View {
    @ObservedObject var clock: PlayheadClockModel
    let state: AppState
    let palette: GlassPalette
    let isDark: Bool

    var body: some View {
        let sliderBinding = Binding<Double>(
            get: { HumanLineageCatalog.sliderFromKya(clock.lineageTimeKya) },
            set: { val in
                state.lineagePlaying = false
                state.renderer?.cancelLineageTimeAnimation()
                let kya = HumanLineageCatalog.kyaFromSlider(val)
                clock.setKya(kya)
                state.lineageTimeKya = kya
            }
        )
        LiquidGlassScrubber(
            value: sliderBinding,
            range: 0.0...1.0,
            palette: palette,
            isDark: isDark,
            trackHeight: 8.0,
            dropletDiameter: 17
        )
    }
}
