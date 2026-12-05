import SwiftUI
import AppKit

struct TimeColumnView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var lastBoundaryHit: Int = -1

    private let upperFraction: CGFloat = 0.74
    private let topPad: CGFloat = 14
    private let botPad: CGFloat = 22
    private let gapHeight: CGFloat = 20

    // Major geological boundaries that trigger Force Touch trackpad haptic detents
    private let hapticBoundaries: [Double] = [0, 66, 145, 201.4, 251.9, 320]

    private var accentColor: Color {
        colorScheme == .dark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let avail = max(120, H - topPad - botPad - gapHeight)
            let upH = avail * upperFraction
            let loH = avail * (1.0 - upperFraction)
            let bx: CGFloat = 40
            let bw: CGFloat = max(44, W - bx - 28)

            let yUpper: (Double) -> CGFloat = { t in
                topPad + CGFloat(t / GeoCatalog.maxT) * upH
            }
            let yLower: (Double) -> CGFloat = { t in
                topPad + upH + gapHeight + CGFloat((t - GeoCatalog.maxT) / (GeoCatalog.earthAge - GeoCatalog.maxT)) * loH
            }
            let yOf: (Double) -> CGFloat = { t in
                t <= GeoCatalog.maxT ? yUpper(t) : yLower(t)
            }
            let tOf: (CGFloat) -> Double = { y in
                if y <= topPad + upH + gapHeight * 0.5 {
                    return max(0, min(GeoCatalog.maxT, Double((y - topPad) / upH) * GeoCatalog.maxT))
                } else {
                    let frac = max(0, min(1, Double((y - topPad - upH - gapHeight) / loH)))
                    return GeoCatalog.maxT + frac * (GeoCatalog.earthAge - GeoCatalog.maxT)
                }
            }

            let l10n = state.l10n
            let lang = state.lang
            let inkColor: Color = colorScheme == .dark ? Color(hex: 0xE9EDF2) : Color(hex: 0x111418)
            let muteColor: Color = colorScheme == .dark ? Color(hex: 0x9AA4B1) : Color(hex: 0x5D6672)
            let bgColor: Color = colorScheme == .dark ? Color(hex: 0x0E1116) : .white

            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    // 1. Upper periods (0..320 Ma)
                    for p in GeoCatalog.periods {
                        let y0 = yUpper(p.start), y1 = yUpper(p.end), h = y1 - y0
                        let rect = CGRect(x: bx, y: y0, width: bw, height: h)
                        ctx.fill(Path(rect), with: .color(p.color))
                        if h > 14 {
                            let labelCol: Color = p.darkText ? Color(hex: 0x111418) : .white
                            let text = Text(p.name(lang))
                                .font(.system(size: 11, weight: p.darkText ? .medium : .semibold))
                                .foregroundColor(labelCol)
                            ctx.draw(text, at: CGPoint(x: bx + 6, y: (y0 + y1) * 0.5), anchor: .leading)
                        }
                    }

                    // 2. Clean scale break slashes in the empty gap
                    let yb = topPad + upH + gapHeight * 0.5
                    var brk = Path()
                    brk.move(to: CGPoint(x: bx - 4, y: yb - 4))
                    brk.addLine(to: CGPoint(x: bx + bw + 4, y: yb - 8))
                    brk.move(to: CGPoint(x: bx - 4, y: yb + 4))
                    brk.addLine(to: CGPoint(x: bx + bw + 4, y: yb))
                    ctx.stroke(brk, with: .color(muteColor), lineWidth: 1.2)

                    // 3. Lower eons (320..4600 Ma, cleanly below the gap!)
                    for e in GeoCatalog.eons {
                        let y0 = yLower(e.start), y1 = yLower(e.end), h = y1 - y0
                        let rect = CGRect(x: bx, y: y0, width: bw, height: h)
                        ctx.fill(Path(rect), with: .color(e.color))
                        if h > 14 {
                            let labelCol: Color = e.darkText ? Color(hex: 0x111418) : .white
                            let text = Text(e.name(lang))
                                .font(.system(size: 11, weight: e.darkText ? .medium : .semibold))
                                .foregroundColor(labelCol)
                            let ty = (e.start == 538.8) ? (y1 - 9) : ((y0 + y1) * 0.5)
                            ctx.draw(text, at: CGPoint(x: bx + 6, y: ty), anchor: .leading)
                        }
                    }

                    // 4. Supercontinent brackets (right side)
                    let sx = bx + bw + 4
                    for sc in GeoCatalog.supercontinents {
                        let y0 = sc.start <= GeoCatalog.maxT ? yUpper(sc.start) : yLower(sc.start)
                        let y1 = sc.end <= GeoCatalog.maxT ? yUpper(sc.end) : yLower(sc.end)
                        var bpath = Path()
                        bpath.move(to: CGPoint(x: sx, y: y0))
                        bpath.addLine(to: CGPoint(x: sx + 4, y: y0))
                        bpath.addLine(to: CGPoint(x: sx + 4, y: y1))
                        bpath.addLine(to: CGPoint(x: sx, y: y1))
                        ctx.stroke(bpath, with: .color(accentColor), lineWidth: 1.5)

                        if (y1 - y0) > 55 {
                            let cx = sx + 12, cy = (y0 + y1) * 0.5
                            var rotCtx = ctx
                            rotCtx.translateBy(x: cx, y: cy)
                            rotCtx.rotate(by: .degrees(90))
                            let t = Text(sc.name(lang))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(accentColor)
                            rotCtx.draw(t, at: .zero, anchor: .center)
                        } else {
                            let t = Text(sc.name(lang))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.white)
                            ctx.draw(t, at: CGPoint(x: bx + bw - 4, y: (y0 + y1) * 0.5), anchor: .trailing)
                        }
                    }

                    // 5. Left Ma ticks
                    let ticks: [(Double, String)] = [
                        (0, l10n.tickNow), (66, "66"), (145, "145"), (201, "201"),
                        (252, "252"), (320, "320"), (1000, "1000"), (2500, "2500"), (4600, "4600")
                    ]
                    for (tVal, lbl) in ticks {
                        let y = yOf(tVal)
                        var tp = Path()
                        tp.move(to: CGPoint(x: bx - 4, y: y))
                        tp.addLine(to: CGPoint(x: bx, y: y))
                        ctx.stroke(tp, with: .color(muteColor), lineWidth: 1)
                        let txt = Text(lbl).font(.system(size: 10, weight: .regular).monospacedDigit()).foregroundColor(muteColor)
                        ctx.draw(txt, at: CGPoint(x: bx - 6, y: y), anchor: .trailing)
                    }

                    let unitTxt = Text(l10n.tickUnit).font(.system(size: 9.5)).foregroundColor(muteColor)
                    ctx.draw(unitTxt, at: CGPoint(x: bx - 6, y: H - 7), anchor: .trailing)
                    let birthTxt = Text(l10n.earthBirth).font(.system(size: 10)).foregroundColor(muteColor)
                    ctx.draw(birthTxt, at: CGPoint(x: bx + bw * 0.5, y: yLower(4600) + 12), anchor: .center)

                    // 6. Playhead bar & circular handle
                    let py = yOf(state.timeMa)
                    var ph = Path()
                    ph.move(to: CGPoint(x: bx - 6, y: py))
                    ph.addLine(to: CGPoint(x: bx + bw + 6, y: py))
                    ctx.stroke(ph, with: .color(inkColor), lineWidth: 2.5)

                    let knobRect = CGRect(x: bx + bw * 0.5 - 7, y: py - 7, width: 14, height: 14)
                    ctx.fill(Path(ellipseIn: knobRect), with: .color(bgColor))
                    ctx.stroke(Path(ellipseIn: knobRect), with: .color(inkColor), lineWidth: 2.4)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        let newT = tOf(val.location.y)
                        state.scrubTime(to: newT)
                        triggerHapticIfCrossingBoundary(newT)
                    }
                    .onEnded { _ in
                        lastBoundaryHit = -1
                    }
            )
            .onHover { inside in
                if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
            }
        }
        .frame(width: 176)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.10), radius: 16, y: 6)
    }

    private func triggerHapticIfCrossingBoundary(_ t: Double) {
        let clamped = min(GeoCatalog.maxT, max(0, t))
        for (idx, b) in hapticBoundaries.enumerated() {
            if abs(clamped - b) < 1.8 {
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
