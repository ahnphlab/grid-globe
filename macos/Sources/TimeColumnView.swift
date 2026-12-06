import SwiftUI
import AppKit

/// Left vertical master timeline (-13.8 Ga Big Bang at bottom -> +5.0 Ga Red Giant at top)
/// Combines:
///  1. Fixed True-Linear-Proportion Ghost Spine (left 14pt) so real relative duration is ALWAYS felt
///  2. Optical Zoom Funnel Ribbon linking the true linear slice into the Accordion-expanded main bar
///  3. Elastic Accordion Main Bar that smoothly unfolds dense eras (Earth, Proterozoic, Phanerozoic, Cenozoic)
///  4. Precision drag scrubbing with Force Touch trackpad haptic detents
struct TimeColumnView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var lastBoundaryHit: Int = -1

    private let topPad: CGFloat = 12
    private let botPad: CGFloat = 14

    private var isDark: Bool { colorScheme == .dark }

    private var activePalette: GlassPalette {
        GlassPalette.forCosmic(ga: state.cosmicTimeGa, scale: state.cosmicScale, futureScenario: state.futureScenario)
    }

    private var accentColor: Color {
        activePalette.deep(isDark: isDark)
    }

    /// Piecewise-linear Accordion mapping:
    /// Maps cosmic time ga ∈ [-13.8, +5.0] to normalized vertical position u ∈ [0 (top = +5Ga), 1 (bottom = -13.8Ga)]
    /// The focused era smoothly takes ~66% of total vertical space, while older & younger eras fold cleanly into pleated margins.
    private func accordionBounds(for focus: AccordionFocus) -> (hiGa: Double, loGa: Double, uTop: CGFloat, uBot: CGFloat) {
        switch focus {
        case .cosmic:      return (5.0, -13.8, 0.0, 1.0)
        case .earth:       return (0.0, -4.56, 0.12, 0.84)
        case .proterozoic: return (-0.5388, -2.50, 0.16, 0.84)
        case .phanerozoic: return (0.0, -0.5388, 0.10, 0.82)
        case .cenozoic:    return (0.0, -0.066, 0.10, 0.82)
        }
    }

    private func yLinear(_ ga: Double, top: CGFloat, height: CGFloat) -> CGFloat {
        // +5.0 Ga at top (0.0), -13.8 Ga at bottom (1.0)
        let frac = (CosmicCatalog.maxGa - ga) / CosmicCatalog.spanGa
        return top + CGFloat(max(0.0, min(1.0, frac))) * height
    }

    private func yAccordion(_ ga: Double, focus: AccordionFocus, top: CGFloat, height: CGFloat) -> CGFloat {
        let b = accordionBounds(for: focus)
        if focus == .cosmic { return yLinear(ga, top: top, height: height) }
        let u: CGFloat
        if ga >= b.hiGa {
            let span = max(1e-6, CosmicCatalog.maxGa - b.hiGa)
            let f = CGFloat((CosmicCatalog.maxGa - ga) / span)
            u = f * b.uTop
        } else if ga >= b.loGa {
            let span = max(1e-6, b.hiGa - b.loGa)
            let f = CGFloat((b.hiGa - ga) / span)
            u = b.uTop + f * (b.uBot - b.uTop)
        } else {
            let span = max(1e-6, b.loGa - CosmicCatalog.minGa)
            let f = CGFloat((b.loGa - ga) / span)
            u = b.uBot + f * (1.0 - b.uBot)
        }
        return top + max(0, min(1, u)) * height
    }

    private func gaFromAccordionY(_ y: CGFloat, focus: AccordionFocus, top: CGFloat, height: CGFloat) -> Double {
        let u = max(0, min(1, (y - top) / max(1, height)))
        if focus == .cosmic {
            return CosmicCatalog.maxGa - Double(u) * CosmicCatalog.spanGa
        }
        let b = accordionBounds(for: focus)
        if u <= b.uTop {
            let f = Double(u / max(0.0001, b.uTop))
            return CosmicCatalog.maxGa - f * (CosmicCatalog.maxGa - b.hiGa)
        } else if u <= b.uBot {
            let f = Double((u - b.uTop) / max(0.0001, b.uBot - b.uTop))
            return b.hiGa - f * (b.hiGa - b.loGa)
        } else {
            let f = Double((u - b.uBot) / max(0.0001, 1.0 - b.uBot))
            return b.loGa - f * (b.loGa - CosmicCatalog.minGa)
        }
    }

    var body: some View {
        let l10n = state.l10n
        let lang = state.lang
        let focus = state.accordionFocus
        let dark = isDark
        let pal = activePalette
        let inkColor: Color = dark ? Color(hex: 0xE9EDF2) : Color(hex: 0x111418)
        let muteColor: Color = dark ? Color(hex: 0x9AA4B1) : Color(hex: 0x5D6672)

        VStack(spacing: 6) {
            // Header with scale ratio indicator
            HStack(spacing: 4) {
                Circle()
                    .fill(pal.core)
                    .frame(width: 6, height: 6)
                    .shadow(color: pal.glow.opacity(0.75), radius: 3)
                Text(l10n.pick("시간 축", "TIME SCALE", "時間軸"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                let zoomFactor = focus == .cosmic ? 1 : Int(round(CosmicCatalog.spanGa / max(0.001, accordionBounds(for: focus).hiGa - accordionBounds(for: focus).loGa)))
                Text(zoomFactor == 1 ? "1×" : "×\(zoomFactor)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(pal.core.opacity(dark ? 0.22 : 0.14), in: Capsule())
                    .overlay(Capsule().strokeBorder(pal.highlight.opacity(dark ? 0.45 : 0.65), lineWidth: 0.7))
            }
            .padding(.horizontal, 6)
            .padding(.top, 2)

            // Main True-Linear Spine + Optical Funnel + Accordion Rail Canvas
            GeometryReader { geo in
                let W = geo.size.width
                let H = geo.size.height
                let avail = max(120, H - topPad - botPad)

                let ghostX: CGFloat = 5
                let ghostW: CGFloat = 12
                let funnelW: CGFloat = 15
                let tickW: CGFloat = 33
                let barX: CGFloat = ghostX + ghostW + funnelW + tickW
                let barW: CGFloat = max(56, W - barX - 18)

                ZStack(alignment: .topLeading) {
                    Canvas { ctx, _ in
                        // ---------------------------------------------------------
                        // 1. TRUE LINEAR PROPORTION GHOST SPINE (-13.8 .. +5.0 Ga)
                        //    Sculpted 3D Opaque Frosted Glass Column
                        // ---------------------------------------------------------
                        let gRect = CGRect(x: ghostX, y: topPad, width: ghostW, height: avail)
                        let gPath = Path(roundedRect: gRect, cornerRadius: 5.5)

                        // Soft 3D elevation shadow behind true linear spine
                        ctx.fill(
                            Path(roundedRect: gRect.offsetBy(dx: 0.8, dy: 2.0), cornerRadius: 5.5),
                            with: .color(Color.black.opacity(dark ? 0.42 : 0.14))
                        )

                        let yLin0 = yLinear(0.0, top: topPad, height: avail)
                        let yLinEarth = yLinear(-4.56, top: topPad, height: avail)
                        let yLinPhan = yLinear(-0.5388, top: topPad, height: avail)
                        let yLinProt = yLinear(-2.50, top: topPad, height: avail)
                        let yLinArch = yLinear(-4.00, top: topPad, height: avail)

                        var gClip = ctx
                        gClip.clip(to: gPath)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: gRect, color: Color(hex: 0x38BDF8).opacity(0.68), vertical: true, isDark: dark)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: CGRect(x: ghostX, y: topPad, width: ghostW, height: yLin0 - topPad), color: Color(hex: 0xF59E0B).opacity(0.75), vertical: true, isDark: dark)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: CGRect(x: ghostX, y: yLin0, width: ghostW, height: max(2, yLinPhan - yLin0)), color: Color(hex: 0x7FC64E), vertical: true, isDark: dark)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: CGRect(x: ghostX, y: yLinPhan, width: ghostW, height: yLinProt - yLinPhan), color: Color(hex: 0xF73563), vertical: true, isDark: dark)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: CGRect(x: ghostX, y: yLinProt, width: ghostW, height: yLinArch - yLinProt), color: Color(hex: 0xF0047F), vertical: true, isDark: dark)
                        GlassCanvas.drawFrostedEraBand(ctx: &gClip, rect: CGRect(x: ghostX, y: yLinArch, width: ghostW, height: yLinEarth - yLinArch), color: Color(hex: 0xAE027E), vertical: true, isDark: dark)

                        // 1-Billion-year ticks on the true linear spine
                        for ga in stride(from: -13.0, through: 5.0, by: 1.0) {
                            let ty = yLinear(ga, top: topPad, height: avail)
                            var tp = Path()
                            tp.move(to: CGPoint(x: ghostX, y: ty))
                            tp.addLine(to: CGPoint(x: ghostX + (ga == 0 ? ghostW : 4), y: ty))
                            gClip.stroke(tp, with: .color(ga == 0 ? inkColor : Color.white.opacity(0.55)), lineWidth: ga == 0 ? 1.5 : 0.7)
                        }
                        GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: gRect, cornerRadius: 5.5, vertical: true, isDark: dark)

                        // ---------------------------------------------------------
                        // 2. OPTICAL ZOOM FUNNEL RIBBON (Frosted Glass Prism Beam)
                        // ---------------------------------------------------------
                        let b = accordionBounds(for: focus)
                        let srcTop = yLinear(b.hiGa, top: topPad, height: avail)
                        let srcBot = max(srcTop + 2.5, yLinear(b.loGa, top: topPad, height: avail))
                        let dstTop = yAccordion(b.hiGa, focus: focus, top: topPad, height: avail)
                        let dstBot = yAccordion(b.loGa, focus: focus, top: topPad, height: avail)

                        if focus != .cosmic {
                            // Translucent glass focus lens bracket on true linear spine
                            let srcBox = CGRect(x: ghostX - 1.5, y: srcTop - 0.5, width: ghostW + 3, height: max(3, srcBot - srcTop + 1))
                            ctx.stroke(Path(roundedRect: srcBox, cornerRadius: 2.5), with: .color(pal.core.opacity(0.90)), lineWidth: 1.4)

                            var funnel = Path()
                            funnel.move(to: CGPoint(x: ghostX + ghostW + 1, y: srcTop))
                            funnel.addLine(to: CGPoint(x: barX - 2, y: dstTop))
                            funnel.addLine(to: CGPoint(x: barX - 2, y: dstBot))
                            funnel.addLine(to: CGPoint(x: ghostX + ghostW + 1, y: srcBot))
                            funnel.closeSubpath()
                            ctx.fill(
                                funnel,
                                with: .linearGradient(
                                    Gradient(colors: [
                                        pal.core.opacity(dark ? 0.22 : 0.16),
                                        pal.highlight.opacity(dark ? 0.08 : 0.10)
                                    ]),
                                    startPoint: CGPoint(x: ghostX + ghostW, y: (srcTop + srcBot) * 0.5),
                                    endPoint: CGPoint(x: barX, y: (dstTop + dstBot) * 0.5)
                                )
                            )

                            var fEdge = Path()
                            fEdge.move(to: CGPoint(x: ghostX + ghostW + 1, y: srcTop))
                            fEdge.addLine(to: CGPoint(x: barX - 2, y: dstTop))
                            fEdge.move(to: CGPoint(x: ghostX + ghostW + 1, y: srcBot))
                            fEdge.addLine(to: CGPoint(x: barX - 2, y: dstBot))
                            ctx.stroke(fEdge, with: .color(pal.core.opacity(0.62)), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        }

                        // ---------------------------------------------------------
                        // 3. ACCORDION-EXPANDED MAIN VERTICAL CHRONOLOGY BAR
                        //    Sculpted 3D Opaque Frosted Glass Column
                        // ---------------------------------------------------------
                        let mainBarRect = CGRect(x: barX, y: topPad, width: barW, height: avail)
                        let mainBarPath = Path(roundedRect: mainBarRect, cornerRadius: 7)

                        // 3D depth cast shadow beneath the vertical chronology block
                        ctx.fill(
                            Path(roundedRect: mainBarRect.offsetBy(dx: 1.2, dy: 2.8), cornerRadius: 7),
                            with: .color(Color.black.opacity(dark ? 0.45 : 0.15))
                        )

                        var barClip = ctx
                        barClip.clip(to: mainBarPath)

                        func drawBand(hiGa: Double, loGa: Double, color: Color, label: String, darkText: Bool, sub: Bool = false) {
                            let y0 = yAccordion(hiGa, focus: focus, top: topPad, height: avail)
                            let y1 = yAccordion(loGa, focus: focus, top: topPad, height: avail)
                            let h = y1 - y0
                            guard h > 0.4 else { return }
                            let r = CGRect(x: barX, y: y0, width: barW, height: h)
                            GlassCanvas.drawFrostedEraBand(ctx: &barClip, rect: r, color: color, vertical: true, isDark: dark)
                            if h > 12.5 {
                                let txtCol: Color = darkText ? Color(hex: 0x111418) : .white
                                let fontSz: CGFloat = sub ? 9.5 : 10.5
                                let t = Text(label).font(.system(size: fontSz, weight: darkText ? .semibold : .bold)).foregroundColor(txtCol)
                                barClip.draw(t, at: CGPoint(x: barX + 6, y: (y0 + y1) * 0.5), anchor: .leading)
                            }
                        }

                        // Future (+5.0 .. 0.0)
                        drawBand(hiGa: 5.0, loGa: 0.0,
                                 color: Color(hex: 0xF59E0B).opacity(focus == .cosmic ? 0.88 : 0.65),
                                 label: l10n.pick("미래 (+50억)", "Future (+5 Ga)", "未来 (+5Ga)"),
                                 darkText: true)

                        // Phanerozoic / Cenozoic detail depending on focus
                        if focus == .cenozoic {
                            for ep in CosmicCatalog.cenozoicEpochs.reversed() {
                                drawBand(hiGa: ep.endGa, loGa: ep.startGa, color: Color(hex: ep.hex), label: ep.full(lang), darkText: ep.darkText, sub: true)
                            }
                            drawBand(hiGa: -0.066, loGa: -0.5388, color: Color(hex: 0x7FC64E).opacity(0.85),
                                     label: l10n.pick("중·고생대", "Meso·Paleo", "中・古生代"), darkText: true, sub: true)
                        } else if focus == .phanerozoic {
                            for p in CosmicCatalog.phanerozoicPeriods.reversed() {
                                drawBand(hiGa: p.endGa, loGa: p.startGa, color: Color(hex: p.hex), label: p.full(lang), darkText: p.darkText)
                            }
                        } else {
                            drawBand(hiGa: 0.0, loGa: -0.5388, color: Color(hex: 0x9AD9DD),
                                     label: l10n.pick("현생누대", "Phanerozoic", "顕生代"), darkText: true)
                        }

                        // Proterozoic detail
                        if focus == .proterozoic {
                            for p in CosmicCatalog.proterozoicPeriods.reversed() {
                                drawBand(hiGa: p.endGa, loGa: p.startGa, color: Color(hex: p.hex), label: p.full(lang), darkText: p.darkText, sub: true)
                            }
                        } else {
                            drawBand(hiGa: -0.5388, loGa: -2.50, color: Color(hex: 0xF73563),
                                     label: l10n.pick("원생누대", "Proterozoic", "原生代"), darkText: false)
                        }

                        // Archean & Hadean
                        drawBand(hiGa: -2.50, loGa: -4.00, color: Color(hex: 0xF0047F),
                                 label: l10n.pick("시생누대", "Archean", "太古代"), darkText: false)
                        drawBand(hiGa: -4.00, loGa: -4.56, color: Color(hex: 0xAE027E),
                                 label: l10n.pick("명왕누대", "Hadean", "冥王代"), darkText: false)

                        // Pre-Earth Universe (-4.56 .. -13.8 Ga)
                        drawBand(hiGa: -4.56, loGa: -13.8,
                                 color: Color(hex: 0x38BDF8).opacity(focus == .cosmic ? 0.88 : 0.60),
                                 label: l10n.pick("우주 (-138억)", "Cosmos (-13.8Ga)", "宇宙 (-138億)"),
                                 darkText: true)

                        // Sculpted 3D opaque glass bevel rim over the entire vertical column
                        GlassCanvas.drawBeveledStripFrame(ctx: &ctx, rect: mainBarRect, cornerRadius: 7, vertical: true, isDark: dark)

                        // Accordion pleat separator highlights when focused
                        if focus != .cosmic {
                            for foldY in [dstTop, dstBot] {
                                var pleat = Path()
                                pleat.move(to: CGPoint(x: barX - 3, y: foldY))
                                pleat.addLine(to: CGPoint(x: barX + barW + 3, y: foldY))
                                ctx.stroke(pleat, with: .color(pal.core.opacity(0.82)), lineWidth: 1.4)
                            }
                        }

                        // Highlight verified 0-320 Ma plate reconstruction bracket on right edge of bar
                        let y0 = yAccordion(0.0, focus: focus, top: topPad, height: avail)
                        let y320 = yAccordion(-0.320, focus: focus, top: topPad, height: avail)
                        if y320 - y0 > 10 {
                            let bxR = barX + barW + 3.5
                            var br = Path()
                            br.move(to: CGPoint(x: bxR, y: y0))
                            br.addLine(to: CGPoint(x: bxR + 3.5, y: y0))
                            br.addLine(to: CGPoint(x: bxR + 3.5, y: y320))
                            br.addLine(to: CGPoint(x: bxR, y: y320))
                            ctx.stroke(br, with: .color(pal.core.opacity(0.85)), lineWidth: 1.5)
                            if y320 - y0 > 54 {
                                var rot = ctx
                                rot.translateBy(x: bxR + 10, y: (y0 + y320) * 0.5)
                                rot.rotate(by: .degrees(90))
                                let tag = Text(l10n.pick("판게아→현재", "0–320 Ma", "0–320 Ma"))
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundColor(accentColor)
                                rot.draw(tag, at: .zero, anchor: .center)
                            }
                        }

                        // Adaptive tick labels on left of accordion bar
                        let ticks: [(Double, String)]
                        switch focus {
                        case .cosmic:
                            ticks = [(5.0, "+5Ga"), (0.0, l10n.tickNow), (-4.56, "-4.56"), (-10.0, "-10"), (-13.8, "-13.8")]
                        case .earth:
                            ticks = [(5.0, "+5Ga"), (0.0, l10n.tickNow), (-0.54, "-0.54"), (-2.5, "-2.5"), (-4.0, "-4.0"), (-4.56, "-4.56"), (-13.8, "-13.8")]
                        case .proterozoic:
                            ticks = [(0.0, l10n.tickNow), (-0.54, "-0.54"), (-1.0, "-1.0"), (-1.6, "-1.6"), (-2.5, "-2.5"), (-4.56, "-4.56")]
                        case .phanerozoic:
                            ticks = [(5.0, "+5Ga"), (0.0, l10n.tickNow), (-0.066, "66M"), (-0.145, "145"), (-0.201, "201"), (-0.252, "252"), (-0.320, "320"), (-0.5388, "540M"), (-4.56, "-4.6G"), (-13.8, "-13.8")]
                        case .cenozoic:
                            ticks = [(0.0, l10n.tickNow), (-0.00258, "2.6M"), (-0.023, "23M"), (-0.034, "34M"), (-0.056, "56M"), (-0.066, "66M"), (-4.56, "-4.6G")]
                        }
                        var lastTickY: CGFloat = -100
                        for (ga, lbl) in ticks {
                            let ty = yAccordion(ga, focus: focus, top: topPad, height: avail)
                            if abs(ty - lastTickY) < 11 { continue }
                            lastTickY = ty
                            var tp = Path()
                            tp.move(to: CGPoint(x: barX - 3, y: ty))
                            tp.addLine(to: CGPoint(x: barX, y: ty))
                            ctx.stroke(tp, with: .color(muteColor), lineWidth: 1)
                            let tt = Text(lbl).font(.system(size: 8.5, weight: ga == 0 ? .bold : .regular).monospacedDigit()).foregroundColor(ga == 0 ? inkColor : muteColor)
                            ctx.draw(tt, at: CGPoint(x: barX - 4.5, y: ty), anchor: .trailing)
                        }

                        // ---------------------------------------------------------
                        // 4. DUAL SYNCHRONIZED LIQUID-GLASS PLAYHEADS
                        //    Sky-Blue Crystal Droplet (Linear Spine)
                        //    + Sky/Pink Translucent 3D Liquid-Glass Bar & Droplet (Accordion)
                        // ---------------------------------------------------------
                        let pyLin = yLinear(state.cosmicTimeGa, top: topPad, height: avail)
                        let pyAcc = yAccordion(state.cosmicTimeGa, focus: focus, top: topPad, height: avail)

                        // Gleaming transparent sky-blue glass droplet gliding along the true-linear cosmic spine
                        GlassCanvas.drawGlassDroplet(
                            ctx: &ctx,
                            center: CGPoint(x: ghostX + ghostW * 0.5, y: pyLin),
                            radius: 5.2,
                            palette: .sky,
                            isDark: dark
                        )

                        // Translucent 3D Liquid-Glass horizontal lens bar + centered crystal glass droplet
                        GlassCanvas.drawHorizontalGlassPlayhead(
                            ctx: &ctx,
                            x0: barX - 6.5,
                            x1: barX + barW + 6.5,
                            y: pyAcc,
                            thickness: 9.2,
                            palette: pal,
                            isDark: dark,
                            dropletX: barX + barW * 0.5,
                            dropletRadius: 7.4
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            let newGa: Double
                            if val.location.x < ghostX + ghostW + 6 {
                                // Dragging directly on the True Linear Ghost Spine!
                                let u = max(0, min(1, (val.location.y - topPad) / max(1, avail)))
                                newGa = CosmicCatalog.maxGa - Double(u) * CosmicCatalog.spanGa
                            } else {
                                // Dragging on the Accordion Main Bar!
                                newGa = gaFromAccordionY(val.location.y, focus: focus, top: topPad, height: avail)
                            }
                            state.selectCosmicTime(newGa, pausePlayback: true, autoAccordion: false)
                            triggerHapticIfCrossing(newGa)
                        }
                        .onEnded { _ in lastBoundaryHit = -1 }
                )
                .onHover { inside in
                    if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                }
            }

            // Compact Accordion Unfold Chips at bottom of left rail (Frosted Glass Pills)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                ForEach(AccordionFocus.allCases) { f in
                    let active = (state.accordionFocus == f)
                    let chipPal: GlassPalette = (f == .cosmic) ? .sky : .pink
                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                            state.accordionFocus = f
                        }
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    } label: {
                        Text(f.shortLabel(lang))
                            .font(.system(size: 9.5, weight: active ? .bold : .medium))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active
                                              ? LinearGradient(colors: [chipPal.core.opacity(0.92), chipPal.deep(isDark: dark).opacity(0.92)], startPoint: .top, endPoint: .bottom)
                                              : LinearGradient(colors: [dark ? Color.white.opacity(0.09) : Color.white.opacity(0.72), dark ? Color.white.opacity(0.04) : Color(hex: 0xE2E8F0).opacity(0.55)], startPoint: .top, endPoint: .bottom))
                                    if active {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(LinearGradient(colors: [Color.white.opacity(0.35), Color.clear], startPoint: .top, endPoint: .center))
                                    }
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(active ? Color.white.opacity(0.65) : Color.white.opacity(dark ? 0.16 : 0.80), lineWidth: 0.8)
                            )
                            .shadow(color: active ? chipPal.glow.opacity(0.35) : Color.clear, radius: 5, y: 1.5)
                            .foregroundStyle(active ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 2)
        }
        .frame(width: 204)
        .padding(.vertical, 9)
        .padding(.horizontal, 7)
        .dimensionalFrostedGlass(cornerRadius: 18, palette: pal, isDark: dark)
    }

    private func triggerHapticIfCrossing(_ ga: Double) {
        let keyPoints: [Double] = [5.0, 1.0, 0.0, -0.00258, -0.066, -0.145, -0.2014, -0.2519, -0.320, -0.5388, -2.50, -4.00, -4.56, -13.8]
        for (idx, kp) in keyPoints.enumerated() {
            let tol = (abs(kp) < 0.6) ? 0.006 : 0.08
            if abs(ga - kp) < tol {
                if lastBoundaryHit != idx {
                    lastBoundaryHit = idx
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
                return
            }
        }
        lastBoundaryHit = -1
    }
}
