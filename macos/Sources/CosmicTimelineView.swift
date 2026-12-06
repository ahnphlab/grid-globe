import SwiftUI

/// Right-side floating frosted-glass Telescopic Cosmic & Earth Timeline Panel (-13.8 Ga -> +5.0 Ga)
/// Faithfully integrates all 5 zoom levels from the user's TIME LINE PDF with bidirectional live sync to the Metal globe & left accordion spine.
struct CosmicTimelinePanel: View {
    @ObservedObject var state: AppState
    var panelWidth: CGFloat? = 368
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    private var activePalette: GlassPalette {
        GlassPalette.forCosmic(ga: state.cosmicTimeGa, scale: state.cosmicScale, futureScenario: state.futureScenario)
    }

    private var accentColor: Color {
        activePalette.deep(isDark: isDark)
    }

    var body: some View {
        let lang = state.lang
        let l10n = state.l10n
        let ga = state.cosmicTimeGa
        let dark = isDark
        let pal = activePalette
        let inkColor: Color = dark ? Color(hex: 0xE9EDF2) : Color(hex: 0x111418)
        let muteColor: Color = dark ? Color(hex: 0x9AA4B1) : Color(hex: 0x5D6672)

        VStack(alignment: .leading, spacing: 8) {
            // Header + Scale Key + Full Panorama Expand button
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(pal.core)
                            .frame(width: 6.5, height: 6.5)
                            .shadow(color: pal.glow.opacity(0.75), radius: 3)
                        Text(l10n.pick("우주 · 지구 통합 타임라인", "COSMIC & EARTH TIMELINE", "宇宙・地球 統合タイムライン"))
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.3)
                    }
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
                        .background(dark ? Color.white.opacity(0.10) : Color.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.white.opacity(dark ? 0.18 : 0.85), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help(l10n.pick("가로 전체 파노라마로 보기 (⇧⌘T)", "Open Full-Width Panorama (⇧⌘T)", "ワイドパノラマで表示 (⇧⌘T)"))
            }

            Divider().opacity(0.45)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 5) {
                    // ==============================================================
                    // TIER 1: COSMIC TIMELINE (-13.8 Ga -> +5.0 Ga, 18.8 Ga Linear)
                    // ==============================================================
                    tierLabel(l10n.pick("1. 우주 전체 (-138억 ~ +50억 년)", "1. Cosmic Span (-13.8 to +5.0 Ga)", "1. 宇宙全体（-138億〜+50億年）"),
                              active: state.accordionFocus == .cosmic, palette: .sky) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .cosmic }
                    }

                    cosmicLinearBar(ga: ga, ink: inkColor, mute: muteColor, lang: lang)

                    // Quick cosmic & future jump pills
                    HStack(spacing: 4) {
                        milestoneChip(id: "bigbang", label: l10n.pick("-13.8 빅뱅", "-13.8 Big Bang", "-13.8 ビッグバン"), palette: .sky)
                        milestoneChip(id: "supernova", label: l10n.pick("-5 초신성", "-5 Supernova", "-5 超新星"), palette: .sky)
                        milestoneChip(id: "final_super", label: l10n.pick("+0.5 최종대륙", "+0.5 Final Cont.", "+0.5 最終大陸"), palette: .pink)
                        milestoneChip(id: "red_giant", label: l10n.pick("+5 적색거성", "+5 Red Giant", "+5 赤色巨星"), palette: .pink)
                    }

                    // Funnel 1 -> 2 (-4.56..0 expands to full width)
                    zoomFunnel(srcStart: (-4.56 - (-13.8)) / 18.8, srcEnd: (0.0 - (-13.8)) / 18.8, palette: .sky)

                    // ==============================================================
                    // TIER 2: EARTH 4 EONS (-4.56 Ga -> 0) + HADEAN CALLOUTS
                    // ==============================================================
                    tierLabel(l10n.pick("2. 지구 4대 누대 (-45.6억 년 ~ 현재)", "2. Earth’s 4 Eons (-4.56 Ga to Now)", "2. 地球の4累代（-45.6億年〜現在）"),
                              active: state.accordionFocus == .earth, palette: .pink) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .earth }
                    }

                    earthEonsBar(ga: ga, lang: lang)

                    // Hadean & Archean callouts from the PDF (4.55 Moon · 4.48 태양계 위치 · 4.37~4.20 ABEL)
                    HStack(spacing: 4) {
                        milestoneChip(id: "moon", label: l10n.pick("4.55 달", "4.55 Moon", "4.55 月"), palette: .pink)
                        milestoneChip(id: "solar_pos", label: l10n.pick("4.48 태양계", "4.48 Orbit", "4.48 軌道"), palette: .pink)
                        milestoneChip(id: "abel", label: "4.37~4.20 ABEL", palette: .pink)
                        milestoneChip(id: "first_reefs", label: l10n.pick("3.4 암초", "3.4 Reefs", "3.4 最古礁"), palette: .pink)
                    }

                    // Funnel 2 -> 3 (-2.50..-0.54 expands to full width)
                    zoomFunnel(srcStart: (-2.50 - (-4.56)) / 4.56, srcEnd: (-0.5388 - (-4.56)) / 4.56, palette: .pink)

                    // ==============================================================
                    // TIER 3: PROTEROZOIC 10 PERIODS + BIF CURVE + KOREAN GNEISS
                    // ==============================================================
                    tierLabel(l10n.pick("3. 원생누대 10기 · BIF · 한반도 기반암", "3. Proterozoic · BIF · Crust Growth", "3. 原生代10紀・BIF・韓半島基盤岩"),
                              active: state.accordionFocus == .proterozoic, palette: .pink) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .proterozoic }
                    }

                    proterozoicAndBIFView(ga: ga, mute: muteColor, lang: lang, l10n: l10n)

                    HStack(spacing: 4) {
                        milestoneChip(id: "goe", label: l10n.pick("2.45 대산화·빙기1", "2.45 GOE·Ice1", "2.45 大酸化"), palette: .sky)
                        milestoneChip(id: "korea_gneiss", label: l10n.pick("25~22 한반도편마암", "2.5–2.2 Korea Gneiss", "25~22 韓半島片麻岩"), palette: .pink)
                        milestoneChip(id: "ozone", label: l10n.pick("24 오존", "2.4 O₃", "24 オゾン"), palette: .sky)
                        milestoneChip(id: "snowball2", label: l10n.pick("0.7 빙기2", "0.7 Ice2", "0.7 氷期2"), palette: .sky)
                    }

                    // Funnel 3 -> 4 (Phanerozoic 540 Ma -> 0)
                    zoomFunnel(srcStart: 0.88, srcEnd: 1.0, palette: .sky)

                    // ==============================================================
                    // TIER 4: PHANEROZOIC -> CENOZOIC -> QUATERNARY 3-TIER CASCADE
                    // ==============================================================
                    tierLabel(l10n.pick("4. 현생누대 → 신생대 → 제4기 망원 확대", "4. Phanerozoic → Cenozoic → Quaternary", "4. 顕生代 → 新生代 → 第四紀 望遠拡大"),
                              active: state.accordionFocus == .phanerozoic || state.accordionFocus == .cenozoic, palette: .sky) {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { state.accordionFocus = .phanerozoic }
                    }

                    phanerozoicCascade(ga: ga, lang: lang, l10n: l10n)

                    // Active / Nearest Cosmic Milestone Readout Strip
                    milestoneStrip(ga: ga, lang: lang)
                }
                .padding(.bottom, 4)
            }
        }
        .padding(12)
        .frame(width: panelWidth)
        .frame(maxWidth: panelWidth == nil ? .infinity : nil)
        .dimensionalFrostedGlass(cornerRadius: 18, palette: pal, isDark: dark)
    }

    // MARK: - Helper Subviews

    private func scaleKeyMini(l10n: L10n) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Text(l10n.pick("10억", "1B", "10億")).font(.system(size: 8.5, weight: .semibold)).foregroundStyle(.secondary)
                RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0x38BDF8)).frame(width: 36, height: 3.5)
            }
            HStack(spacing: 4) {
                Text(l10n.pick("1억", "100M", "1億")).font(.system(size: 8.5)).foregroundStyle(.secondary)
                RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xF472B6).opacity(0.85)).frame(width: 14, height: 2.5)
                Text(l10n.pick("1천만", "10M", "1千万")).font(.system(size: 8)).foregroundStyle(.secondary)
                Rectangle().fill(Color(hex: 0x38BDF8).opacity(0.7)).frame(width: 3, height: 2.5)
            }
        }
    }

    private func tierLabel(_ title: String, active: Bool, palette: GlassPalette, onTap: @escaping () -> Void) -> some View {
        let dotCol = palette.deep(isDark: isDark)
        return Button(action: onTap) {
            HStack(spacing: 5) {
                Circle()
                    .fill(active ? palette.core : Color.secondary.opacity(0.35))
                    .frame(width: 6, height: 6)
                    .shadow(color: active ? palette.glow.opacity(0.65) : .clear, radius: 3)
                Text(title)
                    .font(.system(size: 10, weight: active ? .bold : .semibold))
                    .foregroundStyle(active ? .primary : .secondary)
                Spacer()
                if active {
                    Text("●")
                        .font(.system(size: 7))
                        .foregroundStyle(dotCol)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func zoomFunnel(srcStart: Double, srcEnd: Double, palette: GlassPalette) -> some View {
        let dark = isDark
        return Canvas { ctx, sz in
            let x0 = CGFloat(srcStart) * sz.width
            let x1 = CGFloat(srcEnd) * sz.width
            var p = Path()
            p.move(to: CGPoint(x: x0, y: 0))
            p.addLine(to: CGPoint(x: x1, y: 0))
            p.addLine(to: CGPoint(x: sz.width, y: sz.height))
            p.addLine(to: CGPoint(x: 0, y: sz.height))
            p.closeSubpath()
            ctx.fill(
                p,
                with: .linearGradient(
                    Gradient(colors: [
                        palette.core.opacity(dark ? 0.19 : 0.14),
                        palette.highlight.opacity(dark ? 0.06 : 0.08)
                    ]),
                    startPoint: CGPoint(x: sz.width * 0.5, y: 0),
                    endPoint: CGPoint(x: sz.width * 0.5, y: sz.height)
                )
            )

            var edge = Path()
            edge.move(to: CGPoint(x: x0, y: 0)); edge.addLine(to: CGPoint(x: 0, y: sz.height))
            edge.move(to: CGPoint(x: x1, y: 0)); edge.addLine(to: CGPoint(x: sz.width, y: sz.height))
            ctx.stroke(edge, with: .color(palette.core.opacity(0.50)), style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
        }
        .frame(height: 11)
    }

    private func cosmicLinearBar(ga: Double, ink: Color, mute: Color, lang: AppLang) -> some View {
        let dark = isDark
        let barY: CGFloat = 11, barH: CGFloat = 14
        return GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in
                CGFloat((v - CosmicCatalog.minGa) / CosmicCatalog.spanGa) * W
            }
            ZStack {
                // Static sculpted 3D frosted-glass cosmic span bar
                Canvas { ctx, sz in
                    let stripRect = CGRect(x: 0, y: barY, width: sz.width, height: barH)
                    let stripPath = Path(roundedRect: stripRect, cornerRadius: 5)

                    ctx.fill(
                        Path(roundedRect: stripRect.offsetBy(dx: 0, dy: 1.8), cornerRadius: 5),
                        with: .color(Color.black.opacity(dark ? 0.42 : 0.14))
                    )

                    var clipped = ctx
                    clipped.clip(to: stripPath)
                    let x0 = xOf(0.0)
                    let xE = xOf(-4.56)
                    GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: stripRect, color: Color(hex: 0x38BDF8).opacity(0.84), vertical: false, isDark: dark)
                    GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: CGRect(x: x0, y: barY, width: sz.width - x0, height: barH), color: Color(hex: 0xF59E0B).opacity(0.84), vertical: false, isDark: dark)
                    GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: CGRect(x: xE, y: barY, width: x0 - xE, height: barH), color: Color(hex: 0xEC4899).opacity(0.90), vertical: false, isDark: dark)

                    GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: stripRect, cornerRadius: 5, vertical: false, isDark: dark)

                    for v in stride(from: -13.0, through: 5.0, by: 1.0) {
                        let tx = xOf(v)
                        var tp = Path()
                        tp.move(to: CGPoint(x: tx, y: barY + barH + 0.5))
                        tp.addLine(to: CGPoint(x: tx, y: barY + barH + (v == 0 ? 5.5 : 3)))
                        ctx.stroke(tp, with: .color(v == 0 ? ink : mute.opacity(0.65)), lineWidth: v == 0 ? 1.4 : 0.75)
                    }

                    let lbls: [(Double, String)] = [(-13.8, "-13.8"), (-10, "-10"), (-4.56, "-4.56"), (0, "0"), (5.0, "+5Ga")]
                    for (v, t) in lbls {
                        let tx = xOf(v)
                        let anchor: UnitPoint = v < -13 ? .leading : (v > 4.5 ? .trailing : .center)
                        ctx.draw(Text(t).font(.system(size: 8.5, weight: v == 0 ? .bold : .regular).monospacedDigit()).foregroundColor(v == 0 ? ink : mute),
                                 at: CGPoint(x: tx, y: 4.5), anchor: anchor)
                    }
                }

                // Featherlight 60/120 Hz Translucent Sky-Blue Liquid-Glass Vertical Bar & Crystal Droplet Leaf
                HorizontalTierPlayheadLeaf(
                    clock: state.playheadClock,
                    minGa: CosmicCatalog.minGa,
                    maxGa: CosmicCatalog.maxGa,
                    y0: barY - 2.5,
                    y1: barY + barH + 3.5,
                    dropletY: barY + barH * 0.5,
                    thickness: 7.4,
                    dropletRadius: 5.8,
                    palette: .sky,
                    isDark: dark,
                    alwaysVisible: true
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(CosmicCatalog.minGa + f * CosmicCatalog.spanGa, pausePlayback: true)
                }
            )
        }
        .frame(height: 34)
    }

    private func earthEonsBar(ga: Double, lang: AppLang) -> some View {
        let dark = isDark
        let yPad: CGFloat = 3
        let eons: [(Double, Double, String, Color, Bool)] = [
            (-4.56, -4.00, lang == .ko ? "명왕" : (lang == .ja ? "冥王" : "Had"), Color(hex: 0xAE027E), false),
            (-4.00, -2.50, lang == .ko ? "시생누대" : (lang == .ja ? "太古代" : "Archean"), Color(hex: 0xF0047F), false),
            (-2.50, -0.5388, lang == .ko ? "원생누대" : (lang == .ja ? "原生代" : "Proterozoic"), Color(hex: 0xF73563), false),
            (-0.5388, 0.0, lang == .ko ? "현생" : (lang == .ja ? "顕生" : "Phan"), Color(hex: 0x9AD9DD), true),
        ]
        return GeometryReader { g in
            let W = g.size.width
            let barH = max(12, g.size.height - yPad * 2)
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - (-4.56)) / 4.56) * W }
            ZStack {
                Canvas { ctx, sz in
                    let stripRect = CGRect(x: 0, y: yPad, width: sz.width, height: barH)
                    let stripPath = Path(roundedRect: stripRect, cornerRadius: 5.5)

                    ctx.fill(
                        Path(roundedRect: stripRect.offsetBy(dx: 0, dy: 1.8), cornerRadius: 5.5),
                        with: .color(Color.black.opacity(dark ? 0.42 : 0.14))
                    )

                    var clipped = ctx
                    clipped.clip(to: stripPath)
                    for (a, b, lbl, col, isDarkText) in eons {
                        let x0 = xOf(a), x1 = xOf(b)
                        let r = CGRect(x: x0, y: yPad, width: x1 - x0, height: barH)
                        GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: r, color: col, vertical: false, isDark: dark)
                        if x1 - x0 > 24 {
                            clipped.draw(Text(lbl).font(.system(size: 9.5, weight: .bold)).foregroundColor(isDarkText ? Color(hex: 0x111418) : .white),
                                         at: CGPoint(x: (x0 + x1) * 0.5, y: yPad + barH * 0.5), anchor: .center)
                        }
                    }
                    GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: stripRect, cornerRadius: 5.5, vertical: false, isDark: dark)
                }

                // Featherlight 60/120 Hz Rose-Pink Liquid-Glass Vertical Playhead Leaf
                HorizontalTierPlayheadLeaf(
                    clock: state.playheadClock,
                    minGa: -4.56,
                    maxGa: 0.0,
                    y0: yPad - 2.5,
                    y1: yPad + barH + 2.5,
                    dropletY: yPad + barH * 0.5,
                    thickness: 7.2,
                    dropletRadius: 5.6,
                    palette: .pink,
                    isDark: dark,
                    alwaysVisible: false
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(-4.56 + f * 4.56, pausePlayback: true)
                }
            )
        }
        .frame(height: 24)
    }

    private func proterozoicAndBIFView(ga: Double, mute: Color, lang: AppLang, l10n: L10n) -> some View {
        let dark = isDark
        let minP = -2.50, maxP = -0.5388, spanP = maxP - minP
        let barY: CGFloat = 2
        let barH: CGFloat = 18
        return GeometryReader { g in
            let W = g.size.width
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - minP) / spanP) * W }
            ZStack {
                Canvas { ctx, sz in
                    let stripRect = CGRect(x: 0, y: barY, width: sz.width, height: barH)
                    let stripPath = Path(roundedRect: stripRect, cornerRadius: 5)

                    ctx.fill(
                        Path(roundedRect: stripRect.offsetBy(dx: 0, dy: 1.6), cornerRadius: 5),
                        with: .color(Color.black.opacity(dark ? 0.40 : 0.13))
                    )

                    var clipped = ctx
                    clipped.clip(to: stripPath)
                    for p in CosmicCatalog.proterozoicPeriods {
                        let x0 = xOf(p.startGa), x1 = xOf(p.endGa)
                        let r = CGRect(x: x0, y: barY, width: x1 - x0, height: barH)
                        GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: r, color: Color(hex: p.hex), vertical: false, isDark: dark)
                        if x1 - x0 > 18 {
                            clipped.draw(Text(p.short(lang)).font(.system(size: 8.5, weight: .semibold)).foregroundColor(p.darkText ? Color(hex: 0x111418) : .white),
                                         at: CGPoint(x: (x0 + x1) * 0.5, y: barY + barH * 0.5), anchor: .center)
                        }
                    }
                    GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: stripRect, cornerRadius: 5, vertical: false, isDark: dark)

                    let curveTop: CGFloat = barY + barH + 5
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

                    ctx.fill(
                        area,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(hex: 0xF472B6).opacity(dark ? 0.34 : 0.22),
                                Color(hex: 0xEF4444).opacity(dark ? 0.08 : 0.05)
                            ]),
                            startPoint: CGPoint(x: W * 0.5, y: curveTop),
                            endPoint: CGPoint(x: W * 0.5, y: curveBot)
                        )
                    )
                    ctx.stroke(stroke, with: .color(Color(hex: 0xF43F5E).opacity(0.85)), lineWidth: 1.4)

                    var base = Path()
                    base.move(to: CGPoint(x: 0, y: curveBot)); base.addLine(to: CGPoint(x: W, y: curveBot))
                    ctx.stroke(base, with: .color(mute.opacity(0.4)), lineWidth: 0.8)

                    ctx.draw(Text("BIF").font(.system(size: 8.5, weight: .bold)).foregroundColor(Color(hex: 0xF43F5E)),
                             at: CGPoint(x: xOf(-2.45) + 12, y: curveTop + 4), anchor: .leading)
                    ctx.draw(Text("-2.5 Ga").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                             at: CGPoint(x: 2, y: sz.height - 4), anchor: .leading)
                    ctx.draw(Text("-1.8").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                             at: CGPoint(x: xOf(-1.80), y: sz.height - 4), anchor: .center)
                    ctx.draw(Text("-1.0").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                             at: CGPoint(x: xOf(-1.00), y: sz.height - 4), anchor: .center)
                    ctx.draw(Text("-0.54").font(.system(size: 8).monospacedDigit()).foregroundColor(mute),
                             at: CGPoint(x: W - 2, y: sz.height - 4), anchor: .trailing)
                }

                // Featherlight 60/120 Hz Proterozoic + BIF Curve Riding Crystal Droplet Leaf
                ProterozoicBIFPlayheadLeaf(
                    clock: state.playheadClock,
                    minGa: minP,
                    maxGa: maxP,
                    barY: barY,
                    barH: barH,
                    isDark: dark
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(minP + f * spanP, pausePlayback: true)
                }
            )
        }
        .frame(height: 60)
    }

    private func phanerozoicCascade(ga: Double, lang: AppLang, l10n: L10n) -> some View {
        let dark = isDark
        let inQuat = (ga >= -0.00258 && ga <= 0.0)
        return VStack(spacing: 2) {
            // Row A: Phanerozoic 540 Ma -> 0 (Sky-Blue 60/120 Hz Liquid-Glass Playhead)
            horizontalSpanBar(spans: CosmicCatalog.phanerozoicPeriods, minGa: -0.5388, maxGa: 0.0, ga: ga, lang: lang, highlight320: true, palette: .sky)

            // Funnel into Row B: Cenozoic 66 Ma -> 0
            zoomFunnel(srcStart: (-0.066 - (-0.5388)) / 0.5388, srcEnd: 1.0, palette: .pink)

            // Row B: Cenozoic 66 Ma -> 0 (Rose-Pink 60/120 Hz Liquid-Glass Playhead)
            horizontalSpanBar(spans: CosmicCatalog.cenozoicEpochs, minGa: -0.066, maxGa: 0.0, ga: ga, lang: lang, highlight320: false, palette: .pink)

            // Funnel into Row C: Quaternary 2.58 Ma -> 0
            zoomFunnel(srcStart: (-0.00258 - (-0.066)) / 0.066, srcEnd: 1.0, palette: .sky)

            // Row C: Quaternary (Pleistocene & Holocene) + 60/120 Hz Gliding Glass Droplet!
            ZStack {
                HStack(spacing: 3) {
                    Button {
                        state.selectCosmicTime(-0.0012, pausePlayback: true)
                    } label: {
                        Text(l10n.pick("플라이스토세 (258만~1.2만 년 전)", "Pleistocene (2.58 Ma–11.7 ka)", "更新世（258万〜1.2万年前）"))
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(Color(hex: 0x111418))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .frame(height: 19)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(hex: 0xFFF2AE))
                                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(
                                        LinearGradient(colors: [Color.white.opacity(0.48), Color.clear, Color.black.opacity(0.10)], startPoint: .top, endPoint: .bottom)
                                    )
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(
                                        (inQuat && ga < -0.00012) ? Color(hex: 0x38BDF8).opacity(0.95) : Color.white.opacity(0.75),
                                        lineWidth: (inQuat && ga < -0.00012) ? 1.4 : 0.9
                                    )
                            )
                            .shadow(color: Color.black.opacity(dark ? 0.35 : 0.10), radius: 3, y: 1.2)
                    }
                    .buttonStyle(.plain)

                    Button {
                        state.selectCosmicTime(0.0, pausePlayback: true)
                    } label: {
                        Text(l10n.pick("홀로세 (현재)", "Holocene", "完新世"))
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(Color(hex: 0x111418))
                            .padding(.horizontal, 10)
                            .frame(height: 19)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(hex: 0xF9F97F))
                                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(
                                        LinearGradient(colors: [Color.white.opacity(0.52), Color.clear, Color.black.opacity(0.10)], startPoint: .top, endPoint: .bottom)
                                    )
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(abs(ga) < 0.0005 ? Color(hex: 0xF472B6).opacity(0.95) : Color.white.opacity(0.75),
                                                  lineWidth: abs(ga) < 0.0005 ? 1.4 : 0.9)
                            )
                            .shadow(color: abs(ga) < 0.0005 ? Color(hex: 0xEC4899).opacity(0.32) : Color.black.opacity(dark ? 0.35 : 0.10), radius: 4, y: 1.2)
                    }
                    .buttonStyle(.plain)
                }

                // 60/120 Hz Gliding Liquid-Glass Droplet across Quaternary (2.58 Ma -> 0)
                QuaternaryPlayheadLeaf(clock: state.playheadClock, isDark: dark)
                    .allowsHitTesting(false)
            }
            .frame(height: 23)
        }
    }

    private func horizontalSpanBar(spans: [SubPeriodSpan], minGa: Double, maxGa: Double, ga: Double, lang: AppLang, highlight320: Bool, palette: GlassPalette) -> some View {
        let dark = isDark
        let total = maxGa - minGa
        let yPad: CGFloat = 3
        return GeometryReader { g in
            let W = g.size.width
            let barH = max(12, g.size.height - yPad * 2)
            let xOf: (Double) -> CGFloat = { v in CGFloat((v - minGa) / total) * W }
            ZStack {
                Canvas { ctx, sz in
                    let stripRect = CGRect(x: 0, y: yPad, width: sz.width, height: barH)
                    let stripPath = Path(roundedRect: stripRect, cornerRadius: 5.5)

                    ctx.fill(
                        Path(roundedRect: stripRect.offsetBy(dx: 0, dy: 1.8), cornerRadius: 5.5),
                        with: .color(Color.black.opacity(dark ? 0.42 : 0.14))
                    )

                    var clipped = ctx
                    clipped.clip(to: stripPath)
                    for s in spans {
                        let x0 = xOf(s.startGa), x1 = xOf(s.endGa)
                        let r = CGRect(x: x0, y: yPad, width: max(1.5, x1 - x0), height: barH)
                        GlassCanvas.drawFrostedEraBand(ctx: &clipped, rect: r, color: Color(hex: s.hex), vertical: false, isDark: dark)
                        if x1 - x0 > 13 {
                            clipped.draw(Text(s.short(lang)).font(.system(size: 9, weight: .bold)).foregroundColor(s.darkText ? Color(hex: 0x111418) : .white),
                                         at: CGPoint(x: (x0 + x1) * 0.5, y: yPad + barH * 0.5), anchor: .center)
                        }
                    }
                    GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: stripRect, cornerRadius: 5.5, vertical: false, isDark: dark)

                    if highlight320 {
                        let x320 = xOf(-0.320)
                        let r = CGRect(x: x320, y: yPad + 0.6, width: W - x320 - 0.6, height: barH - 1.2)
                        ctx.stroke(Path(roundedRect: r, cornerRadius: 4.5), with: .color(palette.core.opacity(0.92)), lineWidth: 1.5)
                    }
                }

                // Featherlight 60/120 Hz Translucent Liquid-Glass Vertical Playhead Leaf
                HorizontalTierPlayheadLeaf(
                    clock: state.playheadClock,
                    minGa: minGa,
                    maxGa: maxGa,
                    y0: yPad - 2.5,
                    y1: yPad + barH + 2.5,
                    dropletY: yPad + barH * 0.5,
                    thickness: 7.2,
                    dropletRadius: 5.6,
                    palette: palette,
                    isDark: dark,
                    alwaysVisible: false
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { val in
                    let f = max(0, min(1, Double(val.location.x / max(1, W))))
                    state.selectCosmicTime(minGa + f * total, pausePlayback: true)
                }
            )
        }
        .frame(height: 24)
    }

    private func milestoneChip(id: String, label: String, palette: GlassPalette) -> some View {
        let dark = isDark
        let m = CosmicCatalog.milestones.first(where: { $0.id == id })
        let isNear = m.map { abs(state.cosmicTimeGa - $0.ga) < (abs($0.ga) > 1.0 ? 0.14 : 0.03) } ?? false
        return Button {
            if let m = m {
                state.selectCosmicTime(m.ga, pausePlayback: true, autoAccordion: true)
                PlatformHaptics.alignment()
            }
        } label: {
            Text(label)
                .font(.system(size: 9, weight: isNear ? .bold : .medium))
                .lineLimit(1)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 3.2)
                .background(
                    ZStack {
                        Capsule().fill(
                            isNear
                            ? LinearGradient(colors: [palette.core.opacity(0.92), palette.deep(isDark: dark).opacity(0.92)], startPoint: .top, endPoint: .bottom)
                            : LinearGradient(colors: [dark ? Color.white.opacity(0.09) : Color.white.opacity(0.76), dark ? Color.white.opacity(0.04) : Color(hex: 0xE2E8F0).opacity(0.55)], startPoint: .top, endPoint: .bottom)
                        )
                        if isNear {
                            Capsule().fill(LinearGradient(colors: [Color.white.opacity(0.35), Color.clear], startPoint: .top, endPoint: .center))
                        }
                    }
                )
                .overlay(
                    Capsule().strokeBorder(
                        isNear ? Color.white.opacity(0.75) : Color.white.opacity(dark ? 0.15 : 0.85),
                        lineWidth: 0.75
                    )
                )
                .shadow(color: isNear ? palette.glow.opacity(0.38) : Color.black.opacity(dark ? 0.18 : 0.04), radius: isNear ? 5 : 2, y: 1)
                .foregroundStyle(isNear ? Color.white : Color.primary.opacity(0.88))
        }
        .buttonStyle(.plain)
    }

    private func milestoneStrip(ga: Double, lang: AppLang) -> some View {
        let m = CosmicCatalog.nearestMilestone(to: ga)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color(hex: m.accentHex))
                    .frame(width: 6.5, height: 6.5)
                    .shadow(color: Color(hex: m.accentHex).opacity(0.7), radius: 3)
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
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frostedSubcard(cornerRadius: 10, tint: Color(hex: m.accentHex), isDark: isDark)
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
                                        .frostedSubcard(cornerRadius: 11, tint: Color(hex: m.accentHex), isDark: colorScheme == .dark)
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
        #if os(macOS)
        .frame(width: 1060, height: 640)
        #else
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }
}

// MARK: - Isolated 60/120 Hz Featherlight Liquid-Glass Playhead Leaf Views (Right Chronology)

/// Observes ONLY `PlayheadClockModel` so right-column vertical Liquid-Glass bars & crystal droplets
/// glide seamlessly at locked native 60/120 Hz without redrawing the underlying 3D frosted era strips!
private struct HorizontalTierPlayheadLeaf: View {
    @ObservedObject var clock: PlayheadClockModel
    let minGa: Double
    let maxGa: Double
    let y0: CGFloat
    let y1: CGFloat
    let dropletY: CGFloat
    let thickness: CGFloat
    let dropletRadius: CGFloat
    let palette: GlassPalette
    let isDark: Bool
    let alwaysVisible: Bool

    var body: some View {
        let ga = clock.cosmicTimeGa
        let visible = alwaysVisible || (ga >= minGa && ga <= maxGa)
        Canvas { ctx, sz in
            guard visible else { return }
            let span = max(1e-9, maxGa - minGa)
            let frac = max(0.0, min(1.0, (ga - minGa) / span))
            let px = max(4.5, min(sz.width - 4.5, CGFloat(frac) * sz.width))
            GlassCanvas.drawVerticalGlassPlayhead(
                ctx: &ctx,
                x: px,
                y0: y0,
                y1: y1,
                thickness: thickness,
                palette: palette,
                isDark: isDark,
                dropletY: dropletY,
                dropletRadius: dropletRadius
            )
        }
    }
}

/// 60/120 Hz leaf playhead for Proterozoic + BIF curve (droplet rides smoothly along the BIF peaks!).
private struct ProterozoicBIFPlayheadLeaf: View {
    @ObservedObject var clock: PlayheadClockModel
    let minGa: Double
    let maxGa: Double
    let barY: CGFloat
    let barH: CGFloat
    let isDark: Bool

    var body: some View {
        let ga = clock.cosmicTimeGa
        let visible = (ga >= minGa && ga <= maxGa)
        Canvas { ctx, sz in
            guard visible else { return }
            let span = max(1e-9, maxGa - minGa)
            let frac = max(0.0, min(1.0, (ga - minGa) / span))
            let px = max(4.5, min(sz.width - 4.5, CGFloat(frac) * sz.width))
            let curveTop: CGFloat = barY + barH + 5
            let curveBot: CGFloat = sz.height - 10
            let curveH = max(14, curveBot - curveTop)
            let by = curveBot - CGFloat(CosmicCatalog.bifIntensity(at: ga)) * curveH
            let protPal: GlassPalette = ((ga >= -2.45 && ga <= -2.10) || (ga >= -0.74 && ga <= -0.62)) ? .sky : .pink
            GlassCanvas.drawVerticalGlassPlayhead(
                ctx: &ctx,
                x: px,
                y0: barY - 1.5,
                y1: curveBot + 1.0,
                thickness: 6.4,
                palette: protPal,
                isDark: isDark,
                dropletY: by,
                dropletRadius: 5.2
            )
        }
    }
}

/// 60/120 Hz leaf playhead gliding a Sky-Blue (Pleistocene) / Rose-Pink (Holocene) glass droplet across Quaternary Row C!
private struct QuaternaryPlayheadLeaf: View {
    @ObservedObject var clock: PlayheadClockModel
    let isDark: Bool

    var body: some View {
        let ga = clock.cosmicTimeGa
        let visible = (ga >= -0.00258 && ga <= 0.0002)
        Canvas { ctx, sz in
            guard visible else { return }
            let clamped = max(-0.00258, min(0.0, ga))
            let frac = (clamped - (-0.00258)) / 0.00258
            let px = max(6.0, min(sz.width - 6.0, CGFloat(frac) * sz.width))
            let pal: GlassPalette = (clamped < -0.00012) ? .sky : .pink
            GlassCanvas.drawVerticalGlassPlayhead(
                ctx: &ctx,
                x: px,
                y0: 1.0,
                y1: sz.height - 1.0,
                thickness: 6.4,
                palette: pal,
                isDark: isDark,
                dropletY: sz.height * 0.5,
                dropletRadius: 5.4
            )
        }
    }
}
