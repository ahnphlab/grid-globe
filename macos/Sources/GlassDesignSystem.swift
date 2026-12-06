import SwiftUI
import AppKit

// MARK: - Luminous Sky-Blue & Rose-Pink Optical Glass Palettes

/// Harmonious sky-blue and rose-pink translucent crystal glass palettes
/// used across moving time playhead bars, specular glass droplets, scrubbers,
/// and dimensional opaque frosted-glass chronology panels.
enum GlassPalette: Equatable {
    case sky
    case pink

    /// Core translucent glass tint
    var core: Color {
        switch self {
        case .sky:  return Color(hex: 0x38BDF8)
        case .pink: return Color(hex: 0xF472B6)
        }
    }

    /// Pale pastel specular highlight inside glass refraction
    var highlight: Color {
        switch self {
        case .sky:  return Color(hex: 0xBAE6FD)
        case .pink: return Color(hex: 0xFBCFE8)
        }
    }

    /// Soft mid-body translucent tint
    var tintLight: Color {
        switch self {
        case .sky:  return Color(hex: 0x7DD3FC)
        case .pink: return Color(hex: 0xF9A8D4)
        }
    }

    /// Deeper Fresnel rim tint for crisp optical edge definition
    func deep(isDark: Bool) -> Color {
        switch self {
        case .sky:  return isDark ? Color(hex: 0x38BDF8) : Color(hex: 0x0284C7)
        case .pink: return isDark ? Color(hex: 0xF472B6) : Color(hex: 0xDB2777)
        }
    }

    /// Caustic glow pooled beneath transparent glass
    var glow: Color {
        switch self {
        case .sky:  return Color(hex: 0x0EA5E9)
        case .pink: return Color(hex: 0xEC4899)
        }
    }

    /// Delicate frosted porcelain/obsidian glass panel blush
    func panelTint(isDark: Bool) -> Color {
        switch self {
        case .sky:  return isDark ? Color(hex: 0x38BDF8) : Color(hex: 0xE0F2FE)
        case .pink: return isDark ? Color(hex: 0xF472B6) : Color(hex: 0xFCE7F3)
        }
    }

    /// Context-aware glass palette:
    /// - Deep Space / Pre-Earth Cosmos / Ice Ages / Glacial Future -> luminous Sky-Blue glass
    /// - Earth Eons / Phanerozoic Life / Present / Warming & Red Giant -> luminous Rose-Pink glass
    static func forCosmic(ga: Double, scale: Double = 0.0, futureScenario: FutureClimateScenario = .present) -> GlassPalette {
        if scale > 0.35 { return .sky }
        if futureScenario.isIceAge { return .sky }
        if futureScenario.isWarming { return .pink }
        if ga < -4.56 { return .sky }
        // Snowball Earth glaciations (Huronian & Cryogenian)
        if (ga >= -2.45 && ga <= -2.10) || (ga >= -0.74 && ga <= -0.62) { return .sky }
        // Future Milankovitch Ice Age phase during unbroken auto-play
        if ga > 0.025 && ga < 0.22 { return .sky }
        return .pink
    }
}

// MARK: - Dimensional Opaque Frosted 3D Glass Panel Modifier

/// Transforms chronology columns, panels, and floating HUD cards into
/// thick, sculpted, opaque frosted 3D glass slabs with:
///  1. Frosted architectural ceramic/obsidian opaque-glass body over `.thickMaterial`
///  2. Soft diagonal surface sheen for convex 3D glass depth
///  3. Dual-bevel physical glass rim (outer specular edge + recessed inner chamfer)
///  4. Layered 3D contact shadow + ambient float shadow + delicate sky/pink caustic lift
struct DimensionalFrostedGlassModifier: ViewModifier {
    var cornerRadius: CGFloat
    var palette: GlassPalette
    var isDark: Bool
    var elevated: Bool = true
    var isCapsule: Bool = false

    func body(content: Content) -> some View {
        if isCapsule {
            content
                .background(capsuleSlab)
                .overlay(capsuleBevel)
                .shadow(color: Color.black.opacity(isDark ? 0.44 : 0.11), radius: 3, y: 1.5)
                .shadow(color: Color.black.opacity(isDark ? 0.48 : 0.14), radius: elevated ? 20 : 12, y: elevated ? 9 : 5)
                .shadow(color: palette.glow.opacity(isDark ? 0.14 : 0.08), radius: 14, y: 3)
        } else {
            content
                .background(roundedSlab)
                .overlay(roundedBevel)
                .shadow(color: Color.black.opacity(isDark ? 0.44 : 0.10), radius: 3, y: 1.5)
                .shadow(color: Color.black.opacity(isDark ? 0.50 : 0.15), radius: elevated ? 22 : 12, y: elevated ? 10 : 5)
                .shadow(color: palette.glow.opacity(isDark ? 0.14 : 0.08), radius: 16, y: 4)
        }
    }

    private var frostedBodyGradient: LinearGradient {
        if isDark {
            return LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x263042).opacity(0.84), location: 0.0),
                    .init(color: Color(hex: 0x171D2A).opacity(0.88), location: 0.46),
                    .init(color: Color(hex: 0x101520).opacity(0.92), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.90), location: 0.0),
                    .init(color: Color(hex: 0xF5F8FC).opacity(0.84), location: 0.52),
                    .init(color: palette.panelTint(isDark: false).opacity(0.86), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var surfaceSheenGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color.white.opacity(isDark ? 0.11 : 0.58), location: 0.0),
                .init(color: Color.white.opacity(isDark ? 0.03 : 0.16), location: 0.24),
                .init(color: Color.clear, location: 0.52),
                .init(color: palette.core.opacity(isDark ? 0.07 : 0.06), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var cornerAuraGradient: RadialGradient {
        RadialGradient(
            colors: [
                palette.core.opacity(isDark ? 0.13 : 0.11),
                Color.clear
            ],
            center: .topLeading,
            startRadius: 4,
            endRadius: 210
        )
    }

    private var outerBevelGradient: LinearGradient {
        if isDark {
            return LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.42), location: 0.0),
                    .init(color: palette.highlight.opacity(0.28), location: 0.28),
                    .init(color: Color.white.opacity(0.10), location: 0.62),
                    .init(color: Color.black.opacity(0.52), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.98), location: 0.0),
                    .init(color: palette.tintLight.opacity(0.52), location: 0.36),
                    .init(color: Color.white.opacity(0.65), location: 0.68),
                    .init(color: Color(hex: 0x64748B).opacity(0.30), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var innerChamferGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color.white.opacity(isDark ? 0.16 : 0.80), location: 0.0),
                .init(color: Color.clear, location: 0.42),
                .init(color: palette.highlight.opacity(isDark ? 0.18 : 0.28), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var roundedSlab: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return ZStack {
            shape.fill(.thickMaterial)
            shape.fill(frostedBodyGradient)
            shape.fill(cornerAuraGradient)
            shape.fill(surfaceSheenGradient)
        }
        .clipShape(shape)
    }

    private var roundedBevel: some View {
        let outer = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let inner = RoundedRectangle(cornerRadius: max(2, cornerRadius - 1.5), style: .continuous)
        return ZStack {
            outer.strokeBorder(outerBevelGradient, lineWidth: 1.25)
            inner.strokeBorder(innerChamferGradient, lineWidth: 0.85)
                .padding(1.25)
        }
        .allowsHitTesting(false)
    }

    private var capsuleSlab: some View {
        ZStack {
            Capsule().fill(.thickMaterial)
            Capsule().fill(frostedBodyGradient)
            Capsule().fill(cornerAuraGradient)
            Capsule().fill(surfaceSheenGradient)
        }
        .clipShape(Capsule())
    }

    private var capsuleBevel: some View {
        ZStack {
            Capsule().strokeBorder(outerBevelGradient, lineWidth: 1.25)
            Capsule().strokeBorder(innerChamferGradient, lineWidth: 0.8)
                .padding(1.25)
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// Dimensional opaque frosted 3D glass container for chronology columns & cards
    func dimensionalFrostedGlass(
        cornerRadius: CGFloat = 16,
        palette: GlassPalette = .pink,
        isDark: Bool,
        elevated: Bool = true
    ) -> some View {
        modifier(DimensionalFrostedGlassModifier(
            cornerRadius: cornerRadius,
            palette: palette,
            isDark: isDark,
            elevated: elevated,
            isCapsule: false
        ))
    }

    /// Dimensional opaque frosted 3D glass capsule for floating transport pills
    func dimensionalFrostedCapsule(
        palette: GlassPalette = .pink,
        isDark: Bool,
        elevated: Bool = true
    ) -> some View {
        modifier(DimensionalFrostedGlassModifier(
            cornerRadius: 999,
            palette: palette,
            isDark: isDark,
            elevated: elevated,
            isCapsule: true
        ))
    }

    /// Subtle sculpted opaque frosted-glass inset subcard inside a chronology panel
    func frostedSubcard(
        cornerRadius: CGFloat = 9,
        tint: Color? = nil,
        isDark: Bool
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(
                ZStack {
                    shape.fill(
                        isDark
                        ? Color.white.opacity(0.065)
                        : Color.white.opacity(0.68)
                    )
                    if let tint = tint {
                        shape.fill(tint.opacity(isDark ? 0.10 : 0.08))
                    }
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.06 : 0.45),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.18 : 0.85),
                            (tint ?? Color.primary).opacity(isDark ? 0.14 : 0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
            )
            .shadow(color: Color.black.opacity(isDark ? 0.22 : 0.045), radius: 4, y: 1.5)
    }
}

// MARK: - Interactive Transparent Liquid-Glass Scrubber (Replaces Native Sliders)

/// Interactive translucent 3D liquid-glass horizontal scrubber with:
///  - Recessed frosted-glass channel rail
///  - Luminous translucent sky-blue or rose-pink glass fill bar
///  - Gleaming 3D transparent crystal glass droplet thumb (with specular crescent & internal caustic glow)
struct LiquidGlassScrubber: View {
    @Binding var value: Double
    var range: ClosedRange<Double> = 0.0...1.0
    var palette: GlassPalette = .sky
    var isDark: Bool
    var trackHeight: CGFloat = 8
    var dropletDiameter: CGFloat = 17
    var onChanged: ((Double) -> Void)? = nil

    @State private var isDragging: Bool = false
    @State private var isHovering: Bool = false

    private var normalized: CGFloat {
        let span = max(1e-9, range.upperBound - range.lowerBound)
        return CGFloat(max(0.0, min(1.0, (value - range.lowerBound) / span)))
    }

    var body: some View {
        GeometryReader { geo in
            let W = max(24, geo.size.width)
            let H = geo.size.height
            let r = dropletDiameter * 0.5
            let usableW = max(1, W - dropletDiameter)
            let thumbX = r + normalized * usableW
            let fillW = max(trackHeight, thumbX)

            ZStack(alignment: .leading) {
                // 1. Recessed opaque frosted-glass groove track
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [Color.black.opacity(0.45), Color.white.opacity(0.08)]
                                : [Color(hex: 0xCBD5E1).opacity(0.55), Color.white.opacity(0.75)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(isDark ? 0.45 : 0.14),
                                        Color.white.opacity(isDark ? 0.20 : 0.85)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.8
                            )
                    )
                    .frame(height: trackHeight)

                // 2. Translucent luminous sky/pink liquid-glass fill bar
                ZStack(alignment: .top) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: palette.highlight.opacity(isDark ? 0.72 : 0.82), location: 0.0),
                                    .init(color: palette.core.opacity(isDark ? 0.56 : 0.62), location: 0.55),
                                    .init(color: palette.deep(isDark: isDark).opacity(isDark ? 0.78 : 0.72), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    // Specular gloss line running along the top of the liquid-glass bar
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.85), Color.white.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: trackHeight * 0.42)
                        .padding(.horizontal, 2)
                        .padding(.top, 0.8)
                }
                .frame(width: min(W, fillW), height: trackHeight)
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.85), palette.deep(isDark: isDark).opacity(0.45)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.7
                        )
                        .frame(width: min(W, fillW), height: trackHeight)
                )
                .shadow(color: palette.glow.opacity(isDark ? 0.50 : 0.34), radius: 6, y: 1.5)

                // 3. 3D Transparent Crystal Glass Droplet Thumb
                GlassDropletView(palette: palette, diameter: dropletDiameter, isDark: isDark)
                    .scaleEffect(isDragging ? 1.16 : (isHovering ? 1.07 : 1.0))
                    .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isDragging)
                    .animation(.easeOut(duration: 0.14), value: isHovering)
                    .position(x: thumbX, y: H * 0.5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        isDragging = true
                        let frac = max(0.0, min(1.0, Double((g.location.x - r) / usableW)))
                        let next = range.lowerBound + frac * (range.upperBound - range.lowerBound)
                        value = next
                        onChanged?(next)
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
            .onHover { inside in
                isHovering = inside
                if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
        }
        .frame(height: max(22, dropletDiameter + 5))
    }
}

/// Standalone SwiftUI Transparent 3D Glass Droplet Orb (for scrubber thumbs & active pill indicators)
struct GlassDropletView: View {
    var palette: GlassPalette
    var diameter: CGFloat = 17
    var isDark: Bool

    var body: some View {
        ZStack {
            // Caustic light pool cast under the transparent glass droplet
            Circle()
                .fill(
                    RadialGradient(
                        colors: [palette.glow.opacity(isDark ? 0.62 : 0.42), Color.clear],
                        center: .center,
                        startRadius: diameter * 0.10,
                        endRadius: diameter * 0.78
                    )
                )
                .frame(width: diameter * 1.48, height: diameter * 1.48)
                .offset(x: 0.5, y: 2.0)

            // Main translucent glass sphere: clearest at center, richer chromatic Fresnel meniscus at rim
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color.white.opacity(isDark ? 0.42 : 0.58), location: 0.0),
                            .init(color: palette.tintLight.opacity(isDark ? 0.24 : 0.22), location: 0.36),
                            .init(color: palette.core.opacity(isDark ? 0.54 : 0.48), location: 0.78),
                            .init(color: palette.deep(isDark: isDark).opacity(isDark ? 0.78 : 0.68), location: 1.0)
                        ],
                        center: UnitPoint(x: 0.36, y: 0.32),
                        startRadius: 0.5,
                        endRadius: diameter * 0.58
                    )
                )
                .frame(width: diameter, height: diameter)

            // Internal bottom-right refracted caustic bounce crescent
            Circle()
                .fill(
                    RadialGradient(
                        colors: [palette.highlight.opacity(isDark ? 0.75 : 0.85), Color.clear],
                        center: UnitPoint(x: 0.72, y: 0.76),
                        startRadius: 0.2,
                        endRadius: diameter * 0.34
                    )
                )
                .frame(width: diameter, height: diameter)
                .clipShape(Circle())

            // Crisp glossy white specular catchlight bean (top-left)
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.96), Color.white.opacity(0.18)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: diameter * 0.42, height: diameter * 0.22)
                .rotationEffect(.degrees(-28))
                .offset(x: -diameter * 0.16, y: -diameter * 0.21)

            // Tiny secondary star-glint dot
            Circle()
                .fill(Color.white.opacity(0.92))
                .frame(width: max(1.8, diameter * 0.11), height: max(1.8, diameter * 0.11))
                .offset(x: diameter * 0.14, y: -diameter * 0.24)

            // Dual Fresnel luminous glass rim
            Circle()
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.95), location: 0.0),
                            .init(color: palette.highlight.opacity(0.65), location: 0.42),
                            .init(color: palette.deep(isDark: isDark).opacity(0.55), location: 0.78),
                            .init(color: Color.white.opacity(0.75), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.15
                )
                .frame(width: diameter, height: diameter)
        }
        .frame(width: diameter, height: diameter)
    }
}

// MARK: - High-Performance Canvas Drawing Helpers (60/120 Hz Zero-Overhead Liquid Glass)

/// Vector-drawn 3D liquid-glass bars, translucent crystal droplets, and sculpted
/// opaque frosted-glass chronology strips for SwiftUI `Canvas` views.
enum GlassCanvas {

    /// Renders a dimensional opaque frosted-glass era band with subtle cylindrical sheen and crisp glass seam
    static func drawFrostedEraBand(
        ctx: inout GraphicsContext,
        rect: CGRect,
        color: Color,
        vertical: Bool,
        isDark: Bool
    ) {
        let p = Path(rect)
        // Rich opaque base with soft ceramic frost blend
        ctx.fill(p, with: .color(color.opacity(isDark ? 0.90 : 0.94)))

        // Sculpted 3D frosted satin highlight & underside curvature shade
        if vertical {
            let sheen = Gradient(stops: [
                .init(color: Color.white.opacity(isDark ? 0.30 : 0.42), location: 0.0),
                .init(color: Color.white.opacity(isDark ? 0.12 : 0.18), location: 0.22),
                .init(color: Color.clear, location: 0.54),
                .init(color: Color.black.opacity(isDark ? 0.22 : 0.14), location: 1.0)
            ])
            ctx.fill(p, with: .linearGradient(sheen,
                                              startPoint: CGPoint(x: rect.minX, y: rect.midY),
                                              endPoint: CGPoint(x: rect.maxX, y: rect.midY)))
            // Crisp hairline glass divider between vertical bands
            var seam = Path()
            seam.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            seam.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            ctx.stroke(seam, with: .color(Color.white.opacity(isDark ? 0.26 : 0.50)), lineWidth: 0.65)
        } else {
            let sheen = Gradient(stops: [
                .init(color: Color.white.opacity(isDark ? 0.34 : 0.46), location: 0.0),
                .init(color: Color.white.opacity(isDark ? 0.10 : 0.16), location: 0.34),
                .init(color: Color.clear, location: 0.60),
                .init(color: Color.black.opacity(isDark ? 0.24 : 0.15), location: 1.0)
            ])
            ctx.fill(p, with: .linearGradient(sheen,
                                              startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                              endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
            // Crisp hairline glass seam between horizontal era segments
            var seam = Path()
            seam.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            seam.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            ctx.stroke(seam, with: .color(Color.white.opacity(isDark ? 0.24 : 0.48)), lineWidth: 0.6)
        }
    }

    /// Finishes an entire chronology strip (vertical spine or horizontal tier bar)
    /// with a 3D beveled opaque glass casing rim and specular top gloss edge.
    static func drawBeveledStripFrame(
        ctx: inout GraphicsContext,
        rect: CGRect,
        cornerRadius: CGFloat,
        vertical: Bool,
        isDark: Bool
    ) {
        let shape = Path(roundedRect: rect, cornerRadius: cornerRadius)

        // Subtle curved frosted gloss reflection band
        var clipped = ctx
        clipped.clip(to: shape)
        if vertical {
            let glossRect = CGRect(x: rect.minX + 1, y: rect.minY, width: max(3, rect.width * 0.26), height: rect.height)
            clipped.fill(
                Path(glossRect),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.22 : 0.34), Color.clear]),
                    startPoint: CGPoint(x: glossRect.minX, y: glossRect.midY),
                    endPoint: CGPoint(x: glossRect.maxX, y: glossRect.midY)
                )
            )
        } else {
            let glossRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: max(3, rect.height * 0.42))
            clipped.fill(
                Path(glossRect),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.26 : 0.38), Color.clear]),
                    startPoint: CGPoint(x: glossRect.midX, y: glossRect.minY),
                    endPoint: CGPoint(x: glossRect.midX, y: glossRect.maxY)
                )
            )
        }

        // 3D chamfered glass rim stroke
        let rim = Gradient(stops: [
            .init(color: Color.white.opacity(isDark ? 0.55 : 0.92), location: 0.0),
            .init(color: Color.white.opacity(isDark ? 0.16 : 0.40), location: 0.48),
            .init(color: Color.black.opacity(isDark ? 0.45 : 0.22), location: 1.0)
        ])
        ctx.stroke(
            shape,
            with: .linearGradient(rim,
                                  startPoint: CGPoint(x: rect.minX, y: rect.minY),
                                  endPoint: CGPoint(x: rect.maxX, y: rect.maxY)),
            lineWidth: 1.15
        )
    }

    /// Draws a gleaming, genuinely transparent 3D crystal glass droplet orb in Canvas
    static func drawGlassDroplet(
        ctx: inout GraphicsContext,
        center: CGPoint,
        radius r: CGFloat,
        palette: GlassPalette,
        isDark: Bool
    ) {
        let dropRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        let dropPath = Path(ellipseIn: dropRect)

        // 1. Soft colored caustic glow & shadow underneath
        let haloR = r * 1.95
        let haloCenter = CGPoint(x: center.x + 0.5, y: center.y + 1.6)
        let haloRect = CGRect(x: haloCenter.x - haloR, y: haloCenter.y - haloR, width: haloR * 2, height: haloR * 2)
        ctx.fill(
            Path(ellipseIn: haloRect),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: palette.glow.opacity(isDark ? 0.58 : 0.38), location: 0.0),
                    .init(color: palette.core.opacity(isDark ? 0.24 : 0.16), location: 0.48),
                    .init(color: Color.clear, location: 1.0)
                ]),
                center: haloCenter,
                startRadius: r * 0.2,
                endRadius: haloR
            )
        )

        // 2. Transparent Fresnel glass body (clear glass window inside, richer sky/pink meniscus near edge)
        let bodyCenter = CGPoint(x: center.x - r * 0.24, y: center.y - r * 0.26)
        ctx.fill(
            dropPath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(isDark ? 0.44 : 0.60), location: 0.0),
                    .init(color: palette.tintLight.opacity(isDark ? 0.24 : 0.22), location: 0.38),
                    .init(color: palette.core.opacity(isDark ? 0.54 : 0.48), location: 0.78),
                    .init(color: palette.deep(isDark: isDark).opacity(isDark ? 0.80 : 0.70), location: 1.0)
                ]),
                center: bodyCenter,
                startRadius: 0.3,
                endRadius: r * 1.25
            )
        )

        // 3. Internal bottom-right refracted caustic bounce light (clipped inside sphere)
        var clipped = ctx
        clipped.clip(to: dropPath)
        let causticCenter = CGPoint(x: center.x + r * 0.34, y: center.y + r * 0.40)
        clipped.fill(
            dropPath,
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: palette.highlight.opacity(isDark ? 0.78 : 0.88), location: 0.0),
                    .init(color: Color.clear, location: 1.0)
                ]),
                center: causticCenter,
                startRadius: 0.1,
                endRadius: r * 0.78
            )
        )

        // 4. Glossy top-left tilted specular catchlight oval
        var specCtx = clipped
        specCtx.translateBy(x: center.x - r * 0.26, y: center.y - r * 0.32)
        specCtx.rotate(by: .degrees(-30))
        let specW = r * 0.72
        let specH = r * 0.36
        let specRect = CGRect(x: -specW * 0.5, y: -specH * 0.5, width: specW, height: specH)
        specCtx.fill(
            Path(ellipseIn: specRect),
            with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.96), Color.white.opacity(0.18)]),
                startPoint: CGPoint(x: 0, y: -specH * 0.5),
                endPoint: CGPoint(x: 0, y: specH * 0.5)
            )
        )

        // Secondary pinpoint glint
        let glintR = max(0.85, r * 0.12)
        let glintRect = CGRect(x: center.x + r * 0.20 - glintR, y: center.y - r * 0.36 - glintR, width: glintR * 2, height: glintR * 2)
        ctx.fill(Path(ellipseIn: glintRect), with: .color(Color.white.opacity(0.92)))

        // 5. Luminous Fresnel glass rim stroke
        ctx.stroke(
            dropPath,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(0.96), location: 0.0),
                    .init(color: palette.highlight.opacity(0.72), location: 0.42),
                    .init(color: palette.deep(isDark: isDark).opacity(0.65), location: 0.78),
                    .init(color: Color.white.opacity(0.72), location: 1.0)
                ]),
                startPoint: CGPoint(x: dropRect.minX, y: dropRect.minY),
                endPoint: CGPoint(x: dropRect.maxX, y: dropRect.maxY)
            ),
            lineWidth: max(0.9, min(1.35, r * 0.17))
        )
    }

    /// Draws a translucent 3D horizontal Liquid-Glass lens bar with a crystal glass droplet (Left vertical timeline!)
    static func drawHorizontalGlassPlayhead(
        ctx: inout GraphicsContext,
        x0: CGFloat,
        x1: CGFloat,
        y: CGFloat,
        thickness: CGFloat = 9.0,
        palette: GlassPalette,
        isDark: Bool,
        dropletX: CGFloat,
        dropletRadius: CGFloat = 7.2
    ) {
        let halfH = thickness * 0.5
        let barRect = CGRect(x: x0, y: y - halfH, width: max(8, x1 - x0), height: thickness)
        let barPath = Path(roundedRect: barRect, cornerRadius: halfH)

        // 1. Soft colored optical glow pooled behind the transparent glass bar
        let glowRect = barRect.insetBy(dx: -3, dy: -3).offsetBy(dx: 0, dy: 1.5)
        ctx.fill(
            Path(roundedRect: glowRect, cornerRadius: glowRect.height * 0.5),
            with: .linearGradient(
                Gradient(colors: [
                    palette.glow.opacity(isDark ? 0.34 : 0.22),
                    palette.core.opacity(isDark ? 0.12 : 0.08)
                ]),
                startPoint: CGPoint(x: glowRect.midX, y: glowRect.minY),
                endPoint: CGPoint(x: glowRect.midX, y: glowRect.maxY)
            )
        )

        // 2. Translucent cylindrical glass tube body (crystal clear middle so era bands shine right through!)
        ctx.fill(
            barPath,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(isDark ? 0.62 : 0.80), location: 0.0),
                    .init(color: palette.highlight.opacity(isDark ? 0.28 : 0.24), location: 0.25),
                    .init(color: palette.core.opacity(isDark ? 0.16 : 0.14), location: 0.52),
                    .init(color: palette.core.opacity(isDark ? 0.44 : 0.38), location: 0.84),
                    .init(color: palette.deep(isDark: isDark).opacity(isDark ? 0.68 : 0.56), location: 1.0)
                ]),
                startPoint: CGPoint(x: barRect.midX, y: barRect.minY),
                endPoint: CGPoint(x: barRect.midX, y: barRect.maxY)
            )
        )

        // 3. Top glossy specular highlight filament inside capsule
        let specRect = CGRect(x: barRect.minX + 3, y: barRect.minY + 1.0, width: max(2, barRect.width - 6), height: max(1.6, thickness * 0.26))
        ctx.fill(
            Path(roundedRect: specRect, cornerRadius: specRect.height * 0.5),
            with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.92), Color.white.opacity(0.10)]),
                startPoint: CGPoint(x: specRect.midX, y: specRect.minY),
                endPoint: CGPoint(x: specRect.midX, y: specRect.maxY)
            )
        )

        // 4. Precision center reading hairline (razor-clean exact time reference)
        var hair = Path()
        hair.move(to: CGPoint(x: barRect.minX + 2, y: y))
        hair.addLine(to: CGPoint(x: barRect.maxX - 2, y: y))
        ctx.stroke(hair, with: .color(palette.deep(isDark: isDark).opacity(isDark ? 0.60 : 0.50)), lineWidth: 0.85)

        // 5. 3D Fresnel glass capsule rim
        ctx.stroke(
            barPath,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(0.96), location: 0.0),
                    .init(color: palette.highlight.opacity(0.62), location: 0.48),
                    .init(color: palette.deep(isDark: isDark).opacity(0.68), location: 1.0)
                ]),
                startPoint: CGPoint(x: barRect.minX, y: barRect.minY),
                endPoint: CGPoint(x: barRect.minX, y: barRect.maxY)
            ),
            lineWidth: 1.15
        )

        // 6. Luminous crystal glass droplet centered on the lens bar!
        drawGlassDroplet(ctx: &ctx, center: CGPoint(x: dropletX, y: y), radius: dropletRadius, palette: palette, isDark: isDark)
    }

    /// Draws a translucent 3D vertical Liquid-Glass lens bar with a crystal glass droplet (Right horizontal timelines!)
    static func drawVerticalGlassPlayhead(
        ctx: inout GraphicsContext,
        x: CGFloat,
        y0: CGFloat,
        y1: CGFloat,
        thickness: CGFloat = 7.0,
        palette: GlassPalette,
        isDark: Bool,
        dropletY: CGFloat,
        dropletRadius: CGFloat = 5.4
    ) {
        let halfW = thickness * 0.5
        let barRect = CGRect(x: x - halfW, y: y0, width: thickness, height: max(8, y1 - y0))
        let barPath = Path(roundedRect: barRect, cornerRadius: halfW)

        // 1. Soft colored refraction halo
        let glowRect = barRect.insetBy(dx: -2.4, dy: -2.0).offsetBy(dx: 0.6, dy: 1.0)
        ctx.fill(
            Path(roundedRect: glowRect, cornerRadius: glowRect.width * 0.5),
            with: .linearGradient(
                Gradient(colors: [
                    palette.glow.opacity(isDark ? 0.36 : 0.24),
                    palette.core.opacity(isDark ? 0.10 : 0.06)
                ]),
                startPoint: CGPoint(x: glowRect.minX, y: glowRect.midY),
                endPoint: CGPoint(x: glowRect.maxX, y: glowRect.midY)
            )
        )

        // 2. Translucent cylindrical glass prism fill
        ctx.fill(
            barPath,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(isDark ? 0.62 : 0.80), location: 0.0),
                    .init(color: palette.highlight.opacity(isDark ? 0.28 : 0.24), location: 0.28),
                    .init(color: palette.core.opacity(isDark ? 0.16 : 0.14), location: 0.54),
                    .init(color: palette.core.opacity(isDark ? 0.46 : 0.40), location: 0.84),
                    .init(color: palette.deep(isDark: isDark).opacity(isDark ? 0.70 : 0.58), location: 1.0)
                ]),
                startPoint: CGPoint(x: barRect.minX, y: barRect.midY),
                endPoint: CGPoint(x: barRect.maxX, y: barRect.midY)
            )
        )

        // 3. Left specular glass catchlight highlight
        let specRect = CGRect(x: barRect.minX + 0.9, y: barRect.minY + 2.0, width: max(1.4, thickness * 0.26), height: max(2, barRect.height - 4))
        ctx.fill(
            Path(roundedRect: specRect, cornerRadius: specRect.width * 0.5),
            with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.92), Color.white.opacity(0.10)]),
                startPoint: CGPoint(x: specRect.minX, y: specRect.midY),
                endPoint: CGPoint(x: specRect.maxX, y: specRect.midY)
            )
        )

        // 4. Precision vertical hairline at exact x
        var hair = Path()
        hair.move(to: CGPoint(x: x, y: barRect.minY + 1.5))
        hair.addLine(to: CGPoint(x: x, y: barRect.maxY - 1.5))
        ctx.stroke(hair, with: .color(palette.deep(isDark: isDark).opacity(isDark ? 0.56 : 0.46)), lineWidth: 0.8)

        // 5. Fresnel rim
        ctx.stroke(
            barPath,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(0.95), location: 0.0),
                    .init(color: palette.highlight.opacity(0.65), location: 0.45),
                    .init(color: palette.deep(isDark: isDark).opacity(0.65), location: 1.0)
                ]),
                startPoint: CGPoint(x: barRect.minX, y: barRect.minY),
                endPoint: CGPoint(x: barRect.maxX, y: barRect.maxY)
            ),
            lineWidth: 1.05
        )

        // 6. Translucent crystal glass droplet perched on the vertical glass bar
        drawGlassDroplet(ctx: &ctx, center: CGPoint(x: x, y: dropletY), radius: dropletRadius, palette: palette, isDark: isDark)
    }
}
