import SwiftUI
import AppKit

/// Right-side floating frosted-glass Telescopic Cosmic & Earth Timeline Panel (-13.8 Ga -> +5.0 Ga)
/// Faithfully integrates all 5 zoom levels from the user's TIME LINE PDF with bidirectional live sync to the Metal globe & left accordion spine.
struct CosmicTimelinePanel: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        colorScheme == .dark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n
        let ga = state.cosmicTimeGa
        let inkColor: Color = colorScheme == .dark ? Color(hex: 0xE9EDF2) : Color(hex: 0x111418)
        let muteColor: Color = colorScheme == .dark ? Color(hex: 0x9AA4B1) : Color(hex: 0x5D6672)

        VStack(alignment: .leading, spacing: 8) {
            // Header + Scale Key + Full Panorama Expand button
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.pick("우주 · 지구 통합 타임라인", "COSMIC & EARTH TIMELINE", "宇宙・地球 統合タイムライン"))
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.3)
                    Text("-13.8 Ga → 0 → +5.0 Ga")
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                // Mini scale key (10억 / 1억 / 1천만)
                scaleKeyMini(l10n: l10n)

                Button {
                    state.showPanorama = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(5)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(l10n.pick("가로 전체 파노라마로 보기 (⇧⌘T)", "Open Full-Width Panorama (⇧⌘T)", "ワイドパノラマで表示 (⇧⌘T)"))
            }

            Divider().opacity(0.5)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 6) {
                    // ==============================================================
                    // TIER 1: COSMIC TIMELINE (-13.8 Ga -> +5.0 Ga, 18.8 Ga Linear)
                    // ==============================================================
                    tierLabel(l10n.pick("1. 우주 전체 (-138억 ~ +50억 년)", "1. Cosmic Span (-13.8 to +5.0 Ga)", "1. 宇宙全体（-138億〜+50億年）"),
                              active: state.accordionFocus == .cosmic) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .cosmic }
                    }

                    cosmicLinearBar(ga: ga, ink: inkColor, mute: muteColor, lang: lang)

                    // Quick cosmic & future jump pills
                    HStack(spacing: 4) {
                        milestoneChip(id: "bigbang", label: l10n.pick("-13.8 빅뱅", "-13.8 Big Bang", "-13.8 ビッグバン"))
                        milestoneChip(id: "supernova", label: l10n.pick("-5 초신성", "-5 Supernova", "-5 超新星"))
                        milestoneChip(id: "final_super", label: l10n.pick("+0.5 최종대륙", "+0.5 Final Cont.", "+0.5 最終大陸"))
                        milestoneChip(id: "red_giant", label: l10n.pick("+5 적색거성", "+5 Red Giant", "+5 赤色巨星"))
                    }

                    // Funnel 1 -> 2 (-4.56..0 expands to full width)
                    zoomFunnel(srcStart: (-4.56 - (-13.8)) / 18.8, srcEnd: (0.0 - (-13.8)) / 18.8)

                    // ==============================================================
                    // TIER 2: EARTH 4 EONS (-4.56 Ga -> 0) + HADEAN CALLOUTS
                    // ==============================================================
                    tierLabel(l10n.pick("2. 지구 4대 누대 (-45.6억 년 ~ 현재)", "2. Earth’s 4 Eons (-4.56 Ga to Now)", "2. 地球の4累代（-45.6億年〜現在）"),
                              active: state.accordionFocus == .earth) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .earth }
                    }

                    earthEonsBar(ga: ga, ink: inkColor, lang: lang)

                    // Hadean & Archean callouts from the PDF (4.55 Moon · 4.48 태양계 위치 · 4.37~4.20 ABEL)
                    HStack(spacing: 4) {
                        milestoneChip(id: "moon", label: l10n.pick("4.55 달", "4.55 Moon", "4.55 月"))
                        milestoneChip(id: "solar_pos", label: l10n.pick("4.48 태양계", "4.48 Orbit", "4.48 軌道"))
                        milestoneChip(id: "abel", label: "4.37~4.20 ABEL")
                        milestoneChip(id: "first_reefs", label: l10n.pick("3.4 암초", "3.4 Reefs", "3.4 最古礁"))
                    }

                    // Funnel 2 -> 3 (-2.50..-0.54 expands to full width)
                    zoomFunnel(srcStart: (-2.50 - (-4.56)) / 4.56, srcEnd: (-0.5388 - (-4.56)) / 4.56)

                    // ==============================================================
                    // TIER 3: PROTEROZOIC 10 PERIODS + BIF CURVE + KOREAN GNEISS
                    // ==============================================================
                    tierLabel(l10n.pick("3. 원생누대 10기 · BIF · 한반도 기반암", "3. Proterozoic · BIF · Crust Growth", "3. 原生代10紀・BIF・韓半島基盤岩"),
                              active: state.accordionFocus == .proterozoic) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .proterozoic }
                    }

                    proterozoicAndBIFView(ga: ga, ink: inkColor, mute: muteColor, lang: lang, l10n: l10n)

                    HStack(spacing: 4) {
                        milestoneChip(id: "goe", label: l10n.pick("2.45 대산화·빙기1", "2.45 GOE·Ice1", "2.45 大酸化"))
                        milestoneChip(id: "korea_gneiss", label: l10n.pick("25~22 한반도편마암", "2.5–2.2 Korea Gneiss", "25~22 韓半島片麻岩"))
                        milestoneChip(id: "ozone", label: l10n.pick("24 오존", "2.4 O₃", "24 オゾン"))
                        milestoneChip(id: "snowball2", label: l10n.pick("0.7 빙기2", "0.7 Ice2", "0.7 氷期2"))
                    }

                    // Funnel 3 -> 4 (Phanerozoic 540 Ma -> 0)
                    zoomFunnel(srcStart: 0.88, srcEnd: 1.0)

                    // ==============================================================
                    // TIER 4: PHANEROZOIC -> CENOZOIC -> QUATERNARY 3-TIER CASCADE
                    // ==============================================================
                    tierLabel(l10n.pick("4. 현생누대 → 신생대 → 제4기 망원 확대", "4. Phanerozoic → Cenozoic → Quaternary", "4. 顕生代 → 新生代 → 第四紀 望遠拡大"),
                              active: state.accordionFocus == .phanerozoic || state.accordionFocus == .cenozoic) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .phanerozoic }
                    }

                    phanerozoicCascade(ga: ga, ink: inkColor, lang: lang, l10n: l10n)

                    // Active / Nearest Cosmic Milestone Readout Strip
                    milestoneStrip(ga: ga, lang: lang)
                }
                .padding(.bottom, 4)
            }
        }
        .padding(12)
        .frame(width: 368)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.10), radius: 16, y: 6)
    }

    // MARK: - Helper Subviews

    private func scaleKeyMini(l10n: L10n) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Text(l10n.pick("10억", "1B", "10億")).font(.system(size: 8.5, weight: .semibold)).foregroundStyle(.secondary)
                RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: 0x38BDF8)).frame(width: 36, height: 3.5)
            }
            HStack(spacing: 4) {
                Text(l10n.pick("1억", "100M", "1億")).font(.system(size: 8.5)).foregroundStyle(.secondary)
                RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: 0x38BDF8).opacity(0.65)).frame(width: 14, height: 2.5)
                Text(l10n.pick("1천만", "10M", "1千万")).font(.system(size: 8)).foregroundStyle(.secondary)
                Rectangle().fill(Color(hex: 0x38BDF8).opacity(0.5)).frame(width: 3, height: 2.5)
            }
        }
    }

    private func tierLabel(_ title: String, active: Bool, onTap: @escaping () -> Void) -> some View {
        Button(action: onTap) {
            HStack(spacing: 5) {
                Circle()
                    .fill(active ? accentColor : Color.secondary.opacity(0.35))
                    .frame(width: 5.5, height: 5.5)
                Text(title)
                    .font(.system(size: 10, weight: active ? .bold : .semibold))
                    .foregroundStyle(active ? .primary : .secondary)
                Spacer()
                if active {
                    Text("●")
                        .font(.system(size: 7))
                        .foregroundStyle(accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func zoomFunnel(srcStart: Double, srcEnd: Double) -> some View {
        Canvas { ctx, sz in
            let x0 = CGFloat(srcStart) * sz.width
            let x1 = CGFloat(srcEnd) * sz.width
            var p = Path()
            p.move(to: CGPoint(x: x0, y: 0))
            p.addLine(to: CGPoint(x: x1, y: 0))
            p.addLine(to: CGPoint(x: sz.width, y: sz.height))
            p.addLine(to: CGPoint(x: 0, y: sz.height))
            p.closeSubpath()
            ctx.fill(p, with: .color(accentColor.opacity(colorScheme == .dark ? 0.12 : 0.08)))

            var edge = Path()
            edge.move(to: CGPoint(x: x0, y: 0)); edge.addLine(to: CGPoint(x: 0, y: sz.height))
            edge.move(to: CGPoint(x: x1, y: 0)); edge.addLine(to: CGPoint(x: sz.width, y: sz.height))
            ctx.stroke(edge, with: .color(accentColor.opacity(0.40)), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
        }
        .frame(height: 11)
    }

    private func cosmicLinearBar(ga: Double, ink: Color, mute: Color, lang: AppLang) -> some View {
        GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in
                CGFloat((v - CosmicCatalog.minGa) / CosmicCatalog.spanGa) * W
            }
            Canvas { ctx, sz in
                // Full cosmic bar (-13.8 .. +5.0)
                let barY: CGFloat = 10, barH: CGFloat = 12
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: barY, width: sz.width, height: barH), cornerRadius: 3),
                         with: .color(Color(hex: 0x38BDF8).opacity(0.75)))
                // Future portion (0 .. +5)
                let x0 = xOf(0.0)
                ctx.fill(Path(roundedRect: CGRect(x: x0, y: barY, width: sz.width - x0, height: barH), cornerRadius: 3),
                         with: .color(Color(hex: 0xF59E0B).opacity(0.75)))
                // Earth slice highlight (-4.56 .. 0)
                let xE = xOf(-4.56)
                ctx.fill(Path(CGRect(x: xE, y: barY, width: x0 - xE, height: barH)),
                         with: .color(Color(hex: 0xC2185B).opacity(0.85)))

                // 1 Ga ticks
                for v in stride(from: -13.0, through: 5.0, by: 1.0) {
                    let tx = xOf(v)
                    var tp = Path()
                    tp.move(to: CGPoint(x: tx, y: barY + barH))
                    tp.addLine(to: CGPoint(x: tx, y: barY + barH + (v == 0 ? 6 : 3)))
                    ctx.stroke(tp, with: .color(v == 0 ? ink : mute.opacity(0.7)), lineWidth: v == 0 ? 1.5 : 0.8)
                }

                // Key labels
                let lbls: [(Double, String)] = [(-13.8, "-13.8"), (-10, "-10"), (-4.56, "-4.56"), (0, "0"), (5.0, "+5Ga")]
                for (v, t) in lbls {
                    let tx = xOf(v)
                    let anchor: UnitPoint = v < -13 ? .leading : (v > 4.5 ? .trailing : .center)
                    ctx.draw(Text(t).font(.system(size: 8.5, weight: v == 0 ? .bold : .regular).monospacedDigit()).foregroundColor(v == 0 ? ink : mute),
                             at: CGPoint(x: tx, y: 4), anchor: anchor)
                }

                // Playhead needle
                let px = xOf(ga)
                var ph = Path()
                ph.move(to: CGPoint(x: px, y: barY - 3))
                ph.addLine(to: CGPoint(x: px, y: barY + barH + 5))
                ctx.stroke(ph, with: .color(ink), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: px - 3.5, y: barY + barH * 0.5 - 3.5, width: 7, height: 7)), with: .color(.white))
                ctx.stroke(Path(ellipseIn: CGRect(x: px - 3.5, y: barY + barH * 0.5 - 3.5, width: 7, height: 7)), with: .color(ink), lineWidth: 1.8)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(CosmicCatalog.minGa + f * CosmicCatalog.spanGa, pausePlayback: true)
                }
            )
        }
        .frame(height: 30)
    }

    private func earthEonsBar(ga: Double, ink: Color, lang: AppLang) -> some View {
        let eons: [(Double, Double, String, Color, Bool)] = [
            (-4.56, -4.00, lang == .ko ? "명왕" : (lang == .ja ? "冥王" : "Had"), Color(hex: 0xAE027E), false),
            (-4.00, -2.50, lang == .ko ? "시생누대" : (lang == .ja ? "太古代" : "Archean"), Color(hex: 0xF0047F), false),
            (-2.50, -0.5388, lang == .ko ? "원생누대" : (lang == .ja ? "原生代" : "Proterozoic"), Color(hex: 0xF73563), false),
            (-0.5388, 0.0, lang == .ko ? "현생" : (lang == .ja ? "顕生" : "Phan"), Color(hex: 0x9AD9DD), true),
        ]
        return GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - (-4.56)) / 4.56) * W }
            Canvas { ctx, sz in
                for (a, b, lbl, col, dark) in eons {
                    let x0 = xOf(a), x1 = xOf(b)
                    ctx.fill(Path(CGRect(x: x0, y: 0, width: x1 - x0, height: sz.height)), with: .color(col))
                    if x1 - x0 > 24 {
                        ctx.draw(Text(lbl).font(.system(size: 9.5, weight: .semibold)).foregroundColor(dark ? Color(hex: 0x111418) : .white),
                                 at: CGPoint(x: (x0 + x1) * 0.5, y: sz.height * 0.5), anchor: .center)
                    }
                }
                if ga >= -4.56 && ga <= 0.0 {
                    let px = xOf(ga)
                    var ph = Path()
                    ph.move(to: CGPoint(x: px, y: -2)); ph.addLine(to: CGPoint(x: px, y: sz.height + 2))
                    ctx.stroke(ph, with: .color(ink), lineWidth: 2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(-4.56 + f * 4.56, pausePlayback: true)
                }
            )
        }
        .frame(height: 18)
    }

    private func proterozoicAndBIFView(ga: Double, ink: Color, mute: Color, lang: AppLang, l10n: L10n) -> some View {
        let minP = -2.50, maxP = -0.5388, spanP = maxP - minP
        return GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - minP) / spanP) * W }
            Canvas { ctx, sz in
                let barH: CGFloat = 17
                // 10 Proterozoic periods
                for p in CosmicCatalog.proterozoicPeriods {
                    let x0 = xOf(p.startGa), x1 = xOf(p.endGa)
                    ctx.fill(Path(CGRect(x: x0, y: 0, width: x1 - x0, height: barH)), with: .color(Color(hex: p.hex)))
                    if x1 - x0 > 18 {
                        ctx.draw(Text(p.short(lang)).font(.system(size: 8.5, weight: .medium)).foregroundColor(p.darkText ? Color(hex: 0x111418) : .white),
                                 at: CGPoint(x: (x0 + x1) * 0.5, y: barH * 0.5), anchor: .center)
                    }
                }

                // BIF (Banded Iron Formation) Bimodal Distribution Curve directly below (-2.5 peak, -1.8 secondary peak)!
                let curveTop: CGFloat = barH + 5
                let curveBot: CGFloat = sz.height - 10
                let curveH = max(14, curveBot - curveTop)

                var area = Path()
                var stroke = Path()
                let steps = 80
                for s in 0...steps {
                    let f = Double(s) / Double(steps)
                    let curGa = minP + f * spanP
                    let val = CosmicCatalog.bifIntensity(at: curGa)
                    let px = CGFloat(f) * W
                    let py = curveBot - CGFloat(val) * curveH
                    if s == 0 {
                        area.move(to: CGPoint(x: px, y: curveBot))
                        area.addLine(to: CGPoint(x: px, y: py))
                        stroke.move(to: CGPoint(x: px, y: py))
                    } else {
                        area.addLine(to: CGPoint(x: px, y: py))
                        stroke.addLine(to: CGPoint(x: px, y: py))
                    }
                }
                area.addLine(to: CGPoint(x: W, y: curveBot))
                area.closeSubpath()

                ctx.fill(area, with: .color(Color(hex: 0xEF4444).opacity(colorScheme == .dark ? 0.25 : 0.16)))
                ctx.stroke(stroke, with: .color(Color(hex: 0xEF4444).opacity(0.85)), lineWidth: 1.4)

                // Axis baseline + BIF labels
                var base = Path()
                base.move(to: CGPoint(x: 0, y: curveBot)); base.addLine(to: CGPoint(x: W, y: curveBot))
                ctx.stroke(base, with: .color(mute.opacity(0.4)), lineWidth: 0.8)

                ctx.draw(Text("BIF").font(.system(size: 8.5, weight: .bold)).foregroundColor(Color(hex: 0xEF4444)),
                         at: CGPoint(x: xOf(-2.45) + 12, y: curveTop + 4), anchor: .leading)
                ctx.draw(Text("-2.5 Ga").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                         at: CGPoint(x: 2, y: sz.height - 4), anchor: .leading)
                ctx.draw(Text("-1.8").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                         at: CGPoint(x: xOf(-1.80), y: sz.height - 4), anchor: .center)
                ctx.draw(Text("-1.0").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                         at: CGPoint(x: xOf(-1.00), y: sz.height - 4), anchor: .center)
                ctx.draw(Text("-0.54").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                         at: CGPoint(x: W - 2, y: sz.height - 4), anchor: .trailing)

                if ga >= minP && ga <= maxP {
                    let px = xOf(ga)
                    var ph = Path()
                    ph.move(to: CGPoint(x: px, y: 0)); ph.addLine(to: CGPoint(x: px, y: curveBot))
                    ctx.stroke(ph, with: .color(ink), lineWidth: 1.8)
                    let by = curveBot - CGFloat(CosmicCatalog.bifIntensity(at: ga)) * curveH
                    ctx.fill(Path(ellipseIn: CGRect(x: px - 3, y: by - 3, width: 6, height: 6)), with: .color(Color(hex: 0xEF4444)))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(minP + f * spanP, pausePlayback: true)
                }
            )
        }
        .frame(height: 56)
    }

    private func phanerozoicCascade(ga: Double, ink: Color, lang: AppLang, l10n: L10n) -> some View {
        VStack(spacing: 2) {
            // Row A: Phanerozoic 540 Ma -> 0
            horizontalSpanBar(spans: CosmicCatalog.phanerozoicPeriods, minGa: -0.5388, maxGa: 0.0, ga: ga, ink: ink, lang: lang, highlight320: true)

            // Funnel into Row B: Cenozoic 66 Ma -> 0
            zoomFunnel(srcStart: (-0.066 - (-0.5388)) / 0.5388, srcEnd: 1.0)

            // Row B: Cenozoic 66 Ma -> 0 (Paleocene..Holocene)
            horizontalSpanBar(spans: CosmicCatalog.cenozoicEpochs, minGa: -0.066, maxGa: 0.0, ga: ga, ink: ink, lang: lang, highlight320: false)

            // Funnel into Row C: Quaternary 2.58 Ma -> 0
            zoomFunnel(srcStart: (-0.00258 - (-0.066)) / 0.066, srcEnd: 1.0)

            // Row C: Quaternary (Pleistocene & Holocene)
            HStack(spacing: 2) {
                Button {
                    state.selectCosmicTime(-0.0012, pausePlayback: true)
                } label: {
                    HStack {
                        Text(l10n.pick("플라이스토세 (258만~1.2만 년 전)", "Pleistocene (2.58 Ma–11.7 ka)", "更新世（258万〜1.2万年前）"))
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x111418))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 16)
                    .background(Color(hex: 0xFFF2AE), in: RoundedRectangle(cornerRadius: 3))
                }
                .buttonStyle(.plain)

                Button {
                    state.selectCosmicTime(0.0, pausePlayback: true)
                } label: {
                    Text(l10n.pick("홀로세 (현재)", "Holocene", "完新世"))
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(Color(hex: 0x111418))
                        .padding(.horizontal, 8)
                        .frame(height: 16)
                        .background(Color(hex: 0xF9F97F), in: RoundedRectangle(cornerRadius: 3))
                        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(abs(ga) < 0.0005 ? accentColor : .clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func horizontalSpanBar(spans: [SubPeriodSpan], minGa: Double, maxGa: Double, ga: Double, ink: Color, lang: AppLang, highlight320: Bool) -> some View {
        let total = maxGa - minGa
        return GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - minGa) / total) * W }
            Canvas { ctx, sz in
                for s in spans {
                    let x0 = xOf(s.startGa), x1 = xOf(s.endGa)
                    ctx.fill(Path(CGRect(x: x0, y: 0, width: max(1.5, x1 - x0), height: sz.height)), with: .color(Color(hex: s.hex)))
                    if x1 - x0 > 13 {
                        ctx.draw(Text(s.short(lang)).font(.system(size: 9, weight: .semibold)).foregroundColor(s.darkText ? Color(hex: 0x111418) : .white),
                                 at: CGPoint(x: (x0 + x1) * 0.5, y: sz.height * 0.5), anchor: .center)
                    }
                }
                // Highlight verified 0..320 Ma drift span
                if highlight320 {
                    let x320 = xOf(-0.320)
                    let r = CGRect(x: x320, y: 0.7, width: W - x320 - 0.7, height: sz.height - 1.4)
                    ctx.stroke(Path(r), with: .color(accentColor), lineWidth: 1.5)
                }
                if ga >= minGa && ga <= maxGa {
                    let px = xOf(ga)
                    var ph = Path()
                    ph.move(to: CGPoint(x: px, y: 0)); ph.addLine(to: CGPoint(x: px, y: sz.height))
                    ctx.stroke(ph, with: .color(ink), lineWidth: 2.2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(minGa + f * total, pausePlayback: true)
                }
            )
        }
        .frame(height: 18)
    }

    private func milestoneChip(id: String, label: String) -> some View {
        let m = CosmicCatalog.milestones.first(where: { $0.id == id })
        let isNear = m.map { abs(state.cosmicTimeGa - $0.ga) < (abs($0.ga) > 1.0 ? 0.14 : 0.03) } ?? false
        return Button {
            if let m = m {
                state.selectCosmicTime(m.ga, pausePlayback: true, autoAccordion: true)
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        } label: {
            Text(label)
                .font(.system(size: 9, weight: isNear ? .bold : .medium))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(isNear ? accentColor : Color.primary.opacity(0.07), in: Capsule())
                .foregroundStyle(isNear ? Color.white : Color.primary.opacity(0.88))
        }
        .buttonStyle(.plain)
    }

    private func milestoneStrip(ga: Double, lang: AppLang) -> some View {
        let m = CosmicCatalog.nearestMilestone(to: ga)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Circle().fill(Color(hex: m.accentHex)).frame(width: 6, height: 6)
                Text(m.title(lang))
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text(CosmicCatalog.shortGaTag(m.ga))
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(m.detail(lang))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .padding(.top, 2)
    }
}

/// Full-width horizontal Panorama Sheet (⤢) faithful 1:1 to the PDF's wide telescopic diagram
struct CosmicPanoramaSheet: View {
    @ObservedObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.pick("우주 · 지구 전체 파노라마 타임라인 (-13.8 Ga → +5.0 Ga)", "Full Cosmic & Earth Panorama (-13.8 Ga → +5.0 Ga)", "宇宙・地球 ワイドパノラマ・タイムライン（-13.8 Ga → +5.0 Ga）"))
                        .font(.headline)
                    Text(l10n.pick("아무 시점이나 클릭하면 지구본과 우하단 생물 도감이 즉시 그 시대로 이동합니다", "Click any point or milestone to jump the 3D globe and era fauna frame directly to that age", "任意の時点やイベントをクリックすると地球儀と生物図鑑がその時代へ移動します"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(16)

            Divider()

            ScrollView([.horizontal, .vertical]) {
                VStack(alignment: .leading, spacing: 18) {
                    // Top horizontal milestone cards grid by tier
                    ForEach([(1, l10n.pick("우주사 (-13.8 ~ -4.6 Ga)", "Cosmic Era", "宇宙史")),
                             (2, l10n.pick("명왕·시생누대 (-4.56 ~ -2.5 Ga)", "Hadean & Archean", "冥王・太古代")),
                             (3, l10n.pick("원생누대 & BIF (-2.5 ~ -0.54 Ga)", "Proterozoic & BIF", "原生代・BIF")),
                             (4, l10n.pick("현생누대 · 대륙 이동 (540 Ma ~ 현재)", "Phanerozoic & Drift", "顕生代・大陸移動")),
                             (5, l10n.pick("먼 미래 (+0.25 ~ +5.0 Ga)", "Deep Future", "遠い未来"))], id: \.0) { tier, heading in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(heading)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 10) {
                                ForEach(CosmicCatalog.milestones.filter { $0.tier == tier }) { m in
                                    Button {
                                        state.selectCosmicTime(m.ga, pausePlayback: true, autoAccordion: true)
                                        dismiss()
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 5) {
                                                Circle().fill(Color(hex: m.accentHex)).frame(width: 7, height: 7)
                                                Text(CosmicCatalog.shortGaTag(m.ga))
                                                    .font(.caption2.weight(.bold).monospacedDigit())
                                                    .foregroundStyle(.secondary)
                                            }
                                            Text(m.title(lang))
                                                .font(.callout.weight(.semibold))
                                                .multilineTextAlignment(.leading)
                                            Text(m.detail(lang))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(3)
                                                .multilineTextAlignment(.leading)
                                        }
                                        .padding(11)
                                        .frame(width: 225, alignment: .topLeading)
                                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color(hex: m.accentHex).opacity(0.35), lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(22)
            }
        }
        .frame(width: 1060, height: 640)
    }
}
