import Foundation
import simd

// MARK: - Navigation & Cosmic Zoom Modes

enum RightPanelTab: String, CaseIterable, Identifiable {
    case astronomy
    case timeline
    case future
    case lineage
    var id: String { rawValue }
}

enum CosmicJourneyDirection: Equatable {
    case none
    case descentToEarth    // Big Bang (s=8.0, -13.8 Ga) -> Present Earth (s=0.0, 0 Ma)
    case rewindToBigBang   // Earth (s=0.0) -> Big Bang (s=8.0, -13.8 Ga)
}

enum CosmicDataBasis {
    case measured          // Direct astrometry / radiometric / spacecraft measurements
    case modeled           // Physically grounded observational/cosmological visualization

    func label(_ lang: AppLang) -> String {
        switch (self, lang) {
        case (.measured, .ko): return "실측 데이터 기반"
        case (.measured, .en): return "Measured Data"
        case (.measured, .ja): return "実測データ"
        case (.modeled, .ko):  return "관측 모델 시각화"
        case (.modeled, .en):  return "Observational Model"
        case (.modeled, .ja):  return "観測モデル可視化"
        }
    }
}

struct AstronomicalFact: Identifiable {
    let id: String
    let metric: String
    let ko: String
    let en: String
    let ja: String

    func text(_ lang: AppLang) -> String {
        switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
}

struct AstronomicalDiscovery: Identifiable {
    let id: String
    let year: String
    let sourceKo: String
    let sourceEn: String
    let sourceJa: String
    let detailKo: String
    let detailEn: String
    let detailJa: String

    func source(_ lang: AppLang) -> String {
        switch lang { case .ko: return sourceKo; case .en: return sourceEn; case .ja: return sourceJa }
    }
    func detail(_ lang: AppLang) -> String {
        switch lang { case .ko: return detailKo; case .en: return detailEn; case .ja: return detailJa }
    }
}

struct CosmicScaleTierInfo: Identifiable {
    let id: Int                 // 0..7
    let sAnchor: Double         // canonical s coordinate
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let shortKo: String
    let shortEn: String
    let shortJa: String
    let genesisEraKo: String
    let genesisEraEn: String
    let genesisEraJa: String
    let spanLabel: String
    let lightLabelKo: String
    let lightLabelEn: String
    let lightLabelJa: String
    let accentHex: UInt32
    let basis: CosmicDataBasis
    let facts: [AstronomicalFact]
    let discoveries: [AstronomicalDiscovery]
    let narrativeKo: String
    let narrativeEn: String
    let narrativeJa: String

    func name(_ lang: AppLang) -> String {
        switch lang { case .ko: return nameKo; case .en: return nameEn; case .ja: return nameJa }
    }
    func short(_ lang: AppLang) -> String {
        switch lang { case .ko: return shortKo; case .en: return shortEn; case .ja: return shortJa }
    }
    func genesisEra(_ lang: AppLang) -> String {
        switch lang { case .ko: return genesisEraKo; case .en: return genesisEraEn; case .ja: return genesisEraJa }
    }
    func lightLabel(_ lang: AppLang) -> String {
        switch lang { case .ko: return lightLabelKo; case .en: return lightLabelEn; case .ja: return lightLabelJa }
    }
    func narrative(_ lang: AppLang) -> String {
        switch lang { case .ko: return narrativeKo; case .en: return narrativeEn; case .ja: return narrativeJa }
    }
}

// MARK: - 3D Astrophysical Object Specs

struct PlanetSpec: Identifiable {
    let id: String
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let au: Double             // real semi-major axis in AU
    let periodYr: Double       // real sidereal orbital period in Earth years
    let orbitRadius: Float     // display radius in Tier 2 normalized units
    let bodyRadius: Float      // display sphere radius
    let inclinationDeg: Float  // orbital inclination
    let phaseRad: Float        // starting orbital phase
    let color: SIMD3<Float>
    let hasRings: Bool
    let isEarth: Bool

    func name(_ lang: AppLang) -> String {
        switch lang { case .ko: return nameKo; case .en: return nameEn; case .ja: return nameJa }
    }
}

struct NearbyStarSpec: Identifiable {
    let id: String
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let distLy: Double
    let raHours: Double        // J2000 Right Ascension (0..24 h)
    let decDeg: Double         // J2000 Declination (-90..+90 deg)
    let spectral: String
    let color: SIMD3<Float>
    let brightness: Float      // relative display size/luminosity
    let showLabel: Bool

    func name(_ lang: AppLang) -> String {
        switch lang { case .ko: return nameKo; case .en: return nameEn; case .ja: return nameJa }
    }

    /// Converts real equatorial (RA, Dec, distance) to log-compressed 3D display coordinates for Tier 3
    var position3D: SIMD3<Float> {
        let ra = Float(raHours * 15.0 * Double.pi / 180.0)
        let dec = Float(decDeg * Double.pi / 180.0)
        // Smooth log radius: 4.2 ly -> 1.15, 100 ly -> 3.6, 1344 ly -> 6.3, 2615 ly -> 7.2
        let r = Float(0.75 + log10(max(1.0, distLy)) * 1.92)
        let cd = cos(dec)
        return SIMD3<Float>(r * cd * cos(ra), r * sin(dec), r * cd * sin(ra))
    }
}

struct GalaxyNodeSpec: Identifiable {
    let id: String
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let distMly: Double
    let sglDeg: Double         // Supergalactic longitude (deg)
    let sgbDeg: Double         // Supergalactic latitude (deg)
    let color: SIMD3<Float>
    let size: Float
    let isCluster: Bool
    let showLabel: Bool

    func name(_ lang: AppLang) -> String {
        switch lang { case .ko: return nameKo; case .en: return nameEn; case .ja: return nameJa }
    }

    /// Real Supergalactic 3D direction with smooth logarithmic radial mapping for Tier 5
    var position3D: SIMD3<Float> {
        if distMly < 0.001 { return .zero }
        let l = Float(sglDeg * Double.pi / 180.0)
        let b = Float(sgbDeg * Double.pi / 180.0)
        // 0.16 Mly -> 0.55, 2.54 Mly -> 1.65, 54 Mly -> 3.8, 220 Mly -> 5.0, 520 Mly -> 6.0
        let r = Float(0.65 + log10(1.0 + distMly * 2.2) * 1.85)
        let cb = cos(b)
        return SIMD3<Float>(r * cb * cos(l), r * sin(b), r * cb * sin(l))
    }
}

/// 2D Screen-space projected label emitted by MetalGlobeRenderer for crisp Retina SwiftUI overlay
struct CosmicScreenLabel: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let position: CGPoint
    let accentHex: UInt32
    let alpha: Double
    let prominent: Bool
}

// MARK: - Master Astronomical Catalog & Scale Math

enum CosmicScaleCatalog {
    static let maxScale: Double = 8.0

    // Monotonic scale s (0..8) <-> genesis formation epoch Ga (0..-13.80)
    // Strictly monotonic so zooming out rewinds cosmic history smoothly and zooming in descends forward in time.
    private static let genesisKnots: [(s: Double, ga: Double)] = [
        (0.00,   0.000),   // Present Earth
        (0.35,  -0.320),   // Pangaea boundary (connects seamlessly to verified PALEOMAP drift)
        (0.82,  -3.800),   // Early Archean Ocean Earth
        (1.15,  -4.510),   // Earth–Moon Theia Giant Impact
        (2.00,  -4.567),   // Solar Nebula & Protoplanetary Disk (CAI 4.5673 Ga)
        (3.00,  -4.850),   // Birth Star Cluster & Supernova Enrichment
        (4.00, -10.200),   // Milky Way Barred Disk & Gaia-Enceladus Assembly
        (5.00, -12.200),   // Local Group & Supercluster Potential Wells
        (6.00, -13.400),   // Cosmic Dawn, Reionization & Cosmic Web (JWST era)
        (7.25, -13.7996),  // Recombination / Planck CMB Surface (t = 380,000 yr, z ≈ 1089)
        (8.00, -13.8000)   // Big Bang & Cosmic Inflation (t ≈ 10^-36 s)
    ]

    // Monotonic scale s (0..8) <-> physical diameter in meters (log10 meters)
    private static let logMetersKnots: [(s: Double, logM: Double)] = [
        (0.0,  7.105),   // 12,742 km (Earth diameter)
        (1.0,  8.886),   // ~768,800 km (Earth–Moon orbital diameter)
        (2.0, 12.950),   // ~60 AU (~9×10^12 m, Solar System & Kuiper Belt)
        (3.0, 18.450),   // ~300 ly (~2.8×10^18 m, Local Interstellar Neighborhood)
        (4.0, 21.000),   // 105,700 ly (~1.0×10^21 m, Milky Way diameter)
        (5.0, 24.692),   // 520 Mly (~4.9×10^24 m, Laniakea Supercluster)
        (6.0, 26.050),   // ~12 Gly (~1.1×10^26 m, Cosmic Web)
        (7.3, 26.944),   // 93 Gly (~8.8×10^26 m, Observable Universe comoving diameter)
        (8.0, 26.944)    // Observable Horizon & Big Bang Origin
    ]

    // Descent-specific knots so auto-play lands smoothly on Hadean Earth (-4.40 Ga) at s=0.0,
    // then plays full-size Earth evolution (-4.40 Ga -> -0.32 Ga -> 0 Ma) with zero time jumps!
    private static let descentKnots: [(s: Double, ga: Double)] = [
        (0.00,  -4.400),   // Full-size Hadean Earth (hands off seamlessly into Phase 2 Archean -> Proterozoic -> Pangaea -> Present!)
        (1.05,  -4.510),   // Earth–Moon Theia Giant Impact
        (2.00,  -4.567),   // Solar Nebula & Protoplanetary Disk (CAI 4.5673 Ga)
        (3.00,  -4.850),   // Birth Star Cluster & Supernova Enrichment
        (4.00, -10.200),   // Milky Way Barred Disk & Gaia-Enceladus Assembly
        (5.00, -12.200),   // Local Group & Supercluster Potential Wells
        (6.00, -13.400),   // Cosmic Dawn, Reionization & Cosmic Web (JWST era)
        (7.25, -13.7996),  // Recombination / Planck CMB Surface (t = 380,000 yr, z ≈ 1089)
        (8.00, -13.8000)   // Big Bang & Cosmic Inflation (t ≈ 10^-36 s)
    ]

    /// Fritsch-Carlson Monotone Cubic Hermite (PCHIP) interpolation:
    /// Preserves exact scientific anchor knots & strict monotonicity while making velocity C¹-continuous
    /// (eliminating abrupt speed kinks on the moving glass playhead bars & cosmic descent timeline!).
    private static func monotoneCubicEval(knots: [(s: Double, ga: Double)], s: Double) -> Double {
        let n = knots.count
        guard n >= 2 else { return knots.first?.ga ?? -13.80 }
        let clamped = max(knots[0].s, min(knots[n - 1].s, s))
        if clamped <= knots[0].s { return knots[0].ga }
        if clamped >= knots[n - 1].s { return knots[n - 1].ga }

        // Compute secant slopes d[i] = Δga / Δs
        var h = [Double](repeating: 0, count: n - 1)
        var d = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            h[i] = max(1e-9, knots[i + 1].s - knots[i].s)
            d[i] = (knots[i + 1].ga - knots[i].ga) / h[i]
        }

        // Compute C¹ monotone tangents m[i] via weighted harmonic mean
        var m = [Double](repeating: 0, count: n)
        m[0] = d[0]
        m[n - 1] = d[n - 2]
        for i in 1..<(n - 1) {
            if d[i - 1] * d[i] <= 0.0 {
                m[i] = 0.0
            } else {
                let w1 = 2.0 * h[i] + h[i - 1]
                let w2 = h[i] + 2.0 * h[i - 1]
                m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
            }
        }

        // Clamp endpoint tangents to prevent any overshoot near s=0 or s=8
        if abs(d[0]) > 1e-9 { m[0] = max(-3.0 * abs(d[0]), min(3.0 * abs(d[0]), m[0])) }
        if abs(d[n - 2]) > 1e-9 { m[n - 1] = max(-3.0 * abs(d[n - 2]), min(3.0 * abs(d[n - 2]), m[n - 1])) }

        // Locate segment and evaluate cubic Hermite polynomial
        for i in 0..<(n - 1) {
            if clamped <= knots[i + 1].s {
                let t = (clamped - knots[i].s) / h[i]
                let t2 = t * t
                let t3 = t2 * t
                let h00 = 2.0 * t3 - 3.0 * t2 + 1.0
                let h10 = t3 - 2.0 * t2 + t
                let h01 = -2.0 * t3 + 3.0 * t2
                let h11 = t3 - t2
                return h00 * knots[i].ga + h10 * h[i] * m[i] + h01 * knots[i + 1].ga + h11 * h[i] * m[i + 1]
            }
        }
        return knots[n - 1].ga
    }

    static func genesisTimeGa(forScale s: Double) -> Double {
        monotoneCubicEval(knots: genesisKnots, s: s)
    }

    static func descentTimeGa(forScale s: Double) -> Double {
        monotoneCubicEval(knots: descentKnots, s: s)
    }

    static func log10Meters(forScale s: Double) -> Double {
        let clamped = max(0.0, min(maxScale, s))
        for i in 0..<(logMetersKnots.count - 1) {
            let a = logMetersKnots[i], b = logMetersKnots[i + 1]
            if clamped <= b.s {
                let f = (clamped - a.s) / max(1e-6, b.s - a.s)
                return a.logM + (b.logM - a.logM) * f
            }
        }
        return 26.944
    }

    static func formatPhysicalSpan(s: Double, lang: AppLang) -> String {
        let logM = log10Meters(forScale: s)
        let meters = pow(10.0, logM)
        let km = meters / 1e3
        let au = meters / 1.495978707e11
        let ly = meters / 9.4607304725808e15

        if s >= 7.15 {
            switch lang {
            case .ko: return "930억 광년 (93 Gly)"
            case .en: return "93 Gly (Observable)"
            case .ja: return "930億光年 (93 Gly)"
            }
        }
        if ly >= 1e9 {
            let v = ly / 1e9
            switch lang {
            case .ko: return String(format: "%.1f억 광년 (%.1f Gly)", v * 10.0, v)
            case .en: return String(format: "%.1f Gly", v)
            case .ja: return String(format: "%.1f億光年 (%.1f Gly)", v * 10.0, v)
            }
        } else if ly >= 1e6 {
            let v = ly / 1e6
            switch lang {
            case .ko: return String(format: "%.0f만 광년 (%.1f Mly)", v * 100.0, v)
            case .en: return String(format: "%.1f Mly", v)
            case .ja: return String(format: "%.0f万光年 (%.1f Mly)", v * 100.0, v)
            }
        } else if ly >= 1.0 {
            let num = Int(ly.rounded())
            switch lang {
            case .ko: return "\(num.formatted()) 광년"
            case .en: return "\(num.formatted()) ly"
            case .ja: return "\(num.formatted()) 光年"
            }
        } else if au >= 0.2 {
            return String(format: "%.1f AU", au)
        } else {
            let k = Int(km.rounded())
            return "\(k.formatted()) km"
        }
    }

    static func formatMetersSci(s: Double) -> String {
        let logM = log10Meters(forScale: s)
        let exp = Int(floor(logM))
        let mant = pow(10.0, logM - Double(exp))
        return String(format: "%.1f×10^%d m", mant, exp)
    }

    /// Approximate cosmological redshift z for lookback time in flat ΛCDM (Planck 2018: H0=67.4, Ωm=0.315, ΩΛ=0.685)
    static func approximateRedshift(ga: Double) -> Double {
        let lookback = max(0.0, -ga)
        if lookback < 0.01 { return 0.0 }
        if lookback >= 13.799 { return 1089.0 }
        // Smooth piecewise fit to Planck 2018 lookback-time vs redshift curve
        let knots: [(lb: Double, z: Double)] = [
            (0.00, 0.0), (1.30, 0.10), (3.50, 0.30), (4.60, 0.43),
            (7.90, 1.00), (10.50, 2.00), (12.20, 4.00), (13.00, 7.00),
            (13.40, 11.5), (13.65, 22.0), (13.795, 200.0), (13.7996, 1089.0)
        ]
        for i in 0..<(knots.count - 1) {
            let a = knots[i], b = knots[i + 1]
            if lookback <= b.lb {
                let f = (lookback - a.lb) / max(1e-6, b.lb - a.lb)
                return a.z + (b.z - a.z) * f
            }
        }
        return 1089.0
    }

    static func formatRedshift(ga: Double, scale s: Double) -> String {
        if s >= 7.72 { return "z → ∞ (t ≈ 10⁻³⁶ s)" }
        if s >= 7.15 && ga <= -13.75 { return "z ≈ 1,089 (CMB)" }
        let z = approximateRedshift(ga: ga)
        if z < 0.005 { return "z = 0.000" }
        if z < 10.0 { return String(format: "z ≈ %.2f", z) }
        return String(format: "z ≈ %.0f", z)
    }

    static func activeTierIndex(forScale s: Double) -> Int {
        if s < 0.52 { return 0 }
        if s < 1.52 { return 1 }
        if s < 2.58 { return 2 }
        if s < 3.58 { return 3 }
        if s < 4.58 { return 4 }
        if s < 5.58 { return 5 }
        if s < 6.65 { return 6 }
        return 7
    }

    static func activeTier(forScale s: Double) -> CosmicScaleTierInfo {
        tiers[activeTierIndex(forScale: s)]
    }

    // MARK: - 8 Verified Astronomical Scale Tiers

    static let tiers: [CosmicScaleTierInfo] = [
        // TIER 0: Earth
        CosmicScaleTierInfo(
            id: 0, sAnchor: 0.0,
            nameKo: "지구와 대륙 이동", nameEn: "Earth & Continental Drift", nameJa: "地球と大陸移動",
            shortKo: "지구", shortEn: "Earth", shortJa: "地球",
            genesisEraKo: "현생누대 · 현재 (0–320 Ma)", genesisEraEn: "Phanerozoic · Present (0–320 Ma)", genesisEraJa: "顕生代・現在 (0–320 Ma)",
            spanLabel: "12,742 km",
            lightLabelKo: "0.042 광초", lightLabelEn: "0.042 light-sec", lightLabelJa: "0.042 光秒",
            accentHex: 0x81D8D0,
            basis: .measured,
            facts: [
                AstronomicalFact(id: "e1", metric: "12,742 km", ko: "적도 지름 12,756 km, 평균 밀도 5.51 g/cm³ — 태양계에서 가장 밀도가 높은 암석 행성", en: "Mean diameter 12,742 km, bulk density 5.51 g/cm³ — densest planet in the Solar System", ja: "平均直径 12,742 km・平均密度 5.51 g/cm³（太陽系で最も高密度の岩石惑星）"),
                AstronomicalFact(id: "e2", metric: "1.000 AU", ko: "태양으로부터 1억 4,960만 km(빛으로 8분 19초), 액체 물이 유지되는 생명가능지대(HZ) 중심", en: "149.6 million km from the Sun (8m 19s light travel), inside the liquid-water habitable zone", ja: "太陽から1億4,960万km（光で8分19秒）、液体の水が安定するハビタブルゾーン内"),
                AstronomicalFact(id: "e3", metric: "23.44°", ko: "달의 중력으로 안정화된 자전축 기울기가 계절 순환과 장기 기후 안정성을 유지", en: "23.44° axial obliquity stabilized by the Moon drives temperate seasons", ja: "月の重力で安定した23.44°の自転軸傾斜が四季と気候の安定を維持")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "de1", year: "1912", sourceKo: "알프레트 베게너", sourceEn: "Alfred Wegener", sourceJa: "アルフレート・ヴェーゲナー",
                                      detailKo: "대륙이동설과 초대륙 판게아(Pangaea) 개념 최초 제시", detailEn: "Proposed continental drift and the supercontinent Pangaea", detailJa: "大陸移動説と超大陸パンゲアを提唱"),
                AstronomicalDiscovery(id: "de2", year: "1957–63", sourceKo: "마리 사프 · 해리 헤스", sourceEn: "Marie Tharp · Harry Hess", sourceJa: "マリー・サープ・ハリー・ヘス",
                                      detailKo: "중앙해령 지도와 해저 확장설로 현대 판구조론 확립", detailEn: "Mid-ocean ridge mapping and seafloor spreading established plate tectonics", detailJa: "中央海嶺地図と海洋底拡大説によりプレートテクトニクスを確立"),
                AstronomicalDiscovery(id: "de3", year: "1972", sourceKo: "아폴로 17호", sourceEn: "Apollo 17", sourceJa: "アポロ17号",
                                      detailKo: "‘푸른 구슬(Blue Marble)’ 촬영 — 얇은 대기층과 해양 행성의 실재 확인", detailEn: "Captured ‘The Blue Marble’, revealing Earth’s fragile biosphere from space", detailJa: "『ブルーマーブル』撮影—宇宙から見た海洋惑星・地球の姿")
            ],
            narrativeKo: "현재의 지구는 3억 2천만 년 전 판게아에서 갈라져 나온 대륙들과 액체 해양, 질소-산소 대기가 공존하는 살아 있는 행성입니다. 여기서 화면을 축소하면 지구의 탄생과 우주 기원까지 거슬러 올라갈 수 있습니다.",
            narrativeEn: "Present-day Earth hosts active plate tectonics, liquid oceans, and an oxygen-rich atmosphere. Zoom out continuously to rewind through Earth’s birth, the protoplanetary disk, our galaxy, and the edge of the observable universe.",
            narrativeJa: "現在の地球はパンゲアから分裂した大陸と液体の海、酸素に富む大気を持つ生きている惑星です。ここから縮小すると、地球の誕生から宇宙の果てまで形成史を遡ることができます。"
        ),

        // TIER 1: Earth-Moon & Hadean Birth
        CosmicScaleTierInfo(
            id: 1, sAnchor: 1.0,
            nameKo: "지구–달 계와 지구의 탄생", nameEn: "Earth–Moon System & Hadean Birth", nameJa: "地球–月系と地球の誕生",
            shortKo: "달·탄생", shortEn: "Moon", shortJa: "月・誕生",
            genesisEraKo: "명왕누대 · 테이아 충돌 (-4.56 ~ -4.40 Ga)", genesisEraEn: "Hadean · Theia Giant Impact (-4.56 to -4.40 Ga)", genesisEraJa: "冥王代・テイア巨大衝突 (-4.56〜-4.40 Ga)",
            spanLabel: "384,400 km",
            lightLabelKo: "1.28 광초", lightLabelEn: "1.28 light-sec", lightLabelJa: "1.28 光秒",
            accentHex: 0xFB923C,
            basis: .modeled,
            facts: [
                AstronomicalFact(id: "m1", metric: "4.51 Ga", ko: "화성 크기 원시행성 ‘테이아(Theia)’가 원시지구와 비스듬히 충돌해 분출된 맨틀 파편 원반에서 달이 응집", en: "Mars-sized protoplanet Theia struck proto-Earth ~4.51 Ga, ejecting a silicate debris disk that coalesced into the Moon", ja: "約45.1億年前、火星サイズの原始惑星テイアの斜め衝突で飛び散った破片円盤から月が凝集"),
                AstronomicalFact(id: "m2", metric: "4.404 Ga", ko: "서호주 잭 힐스(Jack Hills) 지르콘의 산소 동위원소 분석으로 지구 탄생 1.6억 년 만에 액체 바다가 존재했음이 입증", en: "Jack Hills zircon (4.404 Ga) oxygen isotopes prove liquid surface water existed within 160 Myr of Earth’s formation", ja: "西豪ジャック・ヒルズ産ジルコン(44.04億年前)により誕生から1.6億年で液体の海が存在と証明"),
                AstronomicalFact(id: "m3", metric: "3.8 cm/년", ko: "달은 조석 마찰로 매년 3.8 cm씩 지구에서 멀어지고 있으며, 탄생 직후에는 지금보다 약 15배 가까웠음", en: "Tidal dissipation pushes the Moon away at 3.8 cm/yr; at birth it orbited ~15× closer inside Earth’s sky", ja: "潮汐摩擦により月は毎年3.8cmずつ遠ざかっており、誕生直後は現在の約15倍近かった")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "dm1", year: "1969–72", sourceKo: "아폴로 월석 분석", sourceEn: "Apollo Lunar Samples", sourceJa: "アポロ月面岩石分析",
                                      detailKo: "달 암석의 산소 동위원소비(Δ¹⁷O)가 지구 맨틀과 거의 완벽히 일치 — 거대충돌설의 결정적 증거", detailEn: "Moon rocks match Earth’s mantle oxygen isotopes (Δ¹⁷O), cementing the Giant Impact model", detailJa: "月の石の酸素同位体比が地球マントルと一致—巨大衝突説の決定的証拠"),
                AstronomicalDiscovery(id: "dm2", year: "1969–현재", sourceKo: "달 레이저 거리측정 (LLR)", sourceEn: "Lunar Laser Ranging", sourceJa: "月レーザー測距 (LLR)",
                                      detailKo: "아폴로 역반사경으로 지구–달 거리를 밀리미터 정밀도로 측정해 후퇴 속도 규명", detailEn: "Apollo retroreflectors measured Moon recession to millimeter precision", detailJa: "アポロ反射鏡で地球–月距離をミリ単位で計測し後退速度を解明"),
                AstronomicalDiscovery(id: "dm3", year: "2001", sourceKo: "와일드 등 · Nature", sourceEn: "Wilde et al. · Nature", sourceJa: "ワイルドら・Nature",
                                      detailKo: "44억 400만 년 된 잭 힐스 지르콘 발견 — 차가운 초기 지구와 원시 해양의 증거", detailEn: "4.404 Ga zircon crystal revealed early crust and oceans during the Hadean", detailJa: "44.04億年前のジルコン発見—冥王代初期の地殻と海の証拠")
            ],
            narrativeKo: "약 45억 6천만 년 전 미행성들의 격렬한 충돌로 원시지구가 뭉쳤고, 곧이어 테이아와의 거대 충돌이 마그마 바다와 달을 탄생시켰습니다. 이 충돌은 지구의 철 핵을 키우고 자전축을 안정시켜 후일 생명이 번성할 토대를 마련했습니다.",
            narrativeEn: "Accreted from colliding planetesimals 4.56 Ga ago, molten proto-Earth endured the oblique Theia impact that forged the Moon. The Moon’s tidal torque then stabilized Earth’s tilt and drove early ocean mixing.",
            narrativeJa: "約45.6億年前、微惑星の集積で原始地球が生まれ、続くテイアとの巨大衝突がマグマオーシャンと月を生み出しました。月は地球の自転軸を安定させ、生命誕生の土台となりました。"
        ),

        // TIER 2: Solar System & Protoplanetary Disk
        CosmicScaleTierInfo(
            id: 2, sAnchor: 2.0,
            nameKo: "태양계와 원시행성계 원반", nameEn: "Solar System & Protoplanetary Disk", nameJa: "太陽系と原始惑星系円盤",
            shortKo: "태양계", shortEn: "Solar Sys", shortJa: "太陽系",
            genesisEraKo: "태양 성운 수축 · 원반 형성 (-4.567 Ga)", genesisEraEn: "Solar Nebula & Disk Accretion (-4.567 Ga)", genesisEraJa: "太陽星雲収縮・円盤形成 (-4.567 Ga)",
            spanLabel: "1 – 120 AU",
            lightLabelKo: "8.3 광분 ~ 16.6 광시간", lightLabelEn: "8.3 light-min – 16.6 hr", lightLabelJa: "8.3光分〜16.6光時間",
            accentHex: 0xF6D32D,
            basis: .modeled,
            facts: [
                AstronomicalFact(id: "s1", metric: "4.5673 Ga", ko: "운석 속 칼슘-알루미늄 풍부 포유물(CAI)의 납-납 동위원소 연대 = 태양계 최초 고체 응축 시점", en: "Pb–Pb radiometric age of meteorite CAIs pins the first Solar System solids to 4,567.30 ± 0.16 Ma", ja: "隕石中のCAIの鉛–鉛年代が太陽系最古の固体凝縮を45億6,730万年前と特定"),
                AstronomicalFact(id: "s2", metric: "99.86%", ko: "태양 혼자 태양계 전체 질량의 99.86%를 차지하며, 나머지 0.14%의 가스와 먼지에서 8개 행성이 탄생", en: "The Sun holds 99.86% of total Solar System mass; all 8 planets formed from the remaining 0.14%", ja: "太陽が太陽系全質量の99.86%を占め、残り0.14%の塵とガスから8惑星が形成"),
                AstronomicalFact(id: "s3", metric: "눈선 (2.7 AU)", ko: "물·얼음이 응축되는 ‘눈선(Frost Line)’ 안쪽에는 암석 행성(수~화), 바깥쪽에는 거대 가스·얼음 행성(목~해)이 형성", en: "Inside the ~2.7 AU frost line rocky planets formed; beyond it abundant water ice built gas & ice giants", ja: "約2.7 AUの雪線の内側に岩石惑星、外側に豊富な氷から巨大ガス・氷惑星が形成")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "ds1", year: "2014", sourceKo: "ALMA 전파망원경 (HL Tauri)", sourceEn: "ALMA Observatory (HL Tauri)", sourceJa: "ALMA電波望遠鏡 (おうし座HL星)",
                                      detailKo: "아기 별 주위 원시행성계 원반에서 행성이 먼지를 쓸어내며 만든 동심원 간극을 사상 최초로 선명 촬영", detailEn: "Captured unprecedented concentric planet-carved dust rings around young star HL Tauri", detailJa: "若い星の周囲に惑星形成の隙間が刻まれた原始惑星系円盤を史上初の高解像度撮影"),
                AstronomicalDiscovery(id: "ds2", year: "2012", sourceKo: "코넬리 등 · Science", sourceEn: "Connelly et al. · Science", sourceJa: "コネリーら・Science",
                                      detailKo: "알렌데·에프레모프카 운석 CAI 정밀 연대 측정으로 태양계 탄생 시점을 45억 6,730만 년 전으로 확정", detailEn: "Precision Pb–Pb dating of CAIs locked Solar System birth to 4.5673 Ga", detailJa: "CAIの精密年代測定により太陽系誕生を45.673億年前と確定"),
                AstronomicalDiscovery(id: "ds3", year: "1990 / 2012", sourceKo: "보이저 1호 (Voyager 1)", sourceEn: "Voyager 1", sourceJa: "ボイジャー1号",
                                      detailKo: "40.5 AU에서 ‘창백한 푸른 점’ 촬영 후, 121 AU 태양권 계면을 넘어 인류 최초로 성간 공간 진입", detailEn: "Imaged the ‘Pale Blue Dot’ at 40.5 AU and crossed the heliopause at 121 AU into interstellar space", detailJa: "40.5 AUから『ペイル・ブルー・ドット』を撮影し、121 AUで人類初の星間空間到達")
            ],
            narrativeKo: "생성 연동 모드에서는 ALMA가 관측한 HL Tauri처럼 빛나는 원시행성계 먼지 원반 속에서 동심원 간극을 파며 행성이 태어나는 과정을 보여줍니다. 현재 스냅샷으로 전환하면 8개 행성과 토성 고리, 카이퍼벨트의 실제 궤도 구조를 볼 수 있습니다.",
            narrativeEn: "In Genesis mode, observe a glowing ALMA HL Tauri-like protoplanetary disk carving concentric planetary gaps 4.57 Ga ago; toggle Present Snapshot to inspect the 8 Keplerian planets, Saturn’s rings, and the Kuiper Belt.",
            narrativeJa: "形成連動モードではALMAが捉えたHL Tauriのような原始惑星系円盤から惑星が生まれる姿を表示し、現在スナップショットでは8惑星と土星の環・カイパーベルトを観察できます。"
        ),

        // TIER 3: Local Interstellar Neighborhood & Orion Arm
        CosmicScaleTierInfo(
            id: 3, sAnchor: 3.0,
            nameKo: "태양 근방 항성과 오리온 팔", nameEn: "Local Interstellar Neighborhood", nameJa: "太陽近傍の恒星とオリオン腕",
            shortKo: "성간", shortEn: "Stars", shortJa: "近傍星",
            genesisEraKo: "태양 탄생 성단 · 초신성 충격파 (-4.85 Ga)", genesisEraEn: "Birth Star Cluster & Supernova (-4.85 Ga)", genesisEraJa: "誕生星団・超新星衝撃波 (-4.85 Ga)",
            spanLabel: "4.2 – 3,000 ly",
            lightLabelKo: "4.2 ~ 3,000 광년", lightLabelEn: "4.2 – 3,000 light-yr", lightLabelJa: "4.2〜3,000 光年",
            accentHex: 0x38BDF8,
            basis: .measured,
            facts: [
                AstronomicalFact(id: "n1", metric: "4.24 광년", ko: "태양에서 가장 가까운 별 프록시마 센타우리 — 빛으로도 4년 3개월, 보이저 속도로 약 7만 년 거리", en: "Proxima Centauri lies 4.24 ly away — 4.2 years at lightspeed, ~70,000 years at Voyager speed", ja: "太陽に最も近い恒星プロキシマ・ケンタウリまで4.24光年（ボイジャー速度で約7万年）"),
                AstronomicalFact(id: "n2", metric: "²⁶Al 동위원소", ko: "원시 운석 속 소멸 방사성 동위원소(²⁶Al, ⁶⁰Fe)는 약 46억 년 전 인근 초신성 폭발이 태양 성운 수축을 촉발했음을 시사", en: "Extinct short-lived isotopes (²⁶Al, ⁶⁰Fe) in meteorites indicate a nearby supernova enriched and triggered the Solar Nebula", ja: "隕石中の短寿命放射性同位体(²⁶Al・⁶⁰Fe)は近傍超新星が太陽星雲の収縮を促した証拠"),
                AstronomicalFact(id: "n3", metric: "국부 거품 (300 ly)", ko: "태양계는 약 1,400만 년 전 연쇄 초신성 폭발이 파낸 지름 1,000광년 ‘국부 거품(Local Bubble)’ 내부를 통과 중", en: "The Solar System currently glides through the ~1,000 ly Local Bubble carved by ancient supernovae", ja: "太陽系は約1,400万年前の連続超新星爆発が穿った『局所泡』の中を通過中")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "dn1", year: "1838", sourceKo: "프리드리히 베셀", sourceEn: "Friedrich Bessel", sourceJa: "フリードリヒ・ベッセル",
                                      detailKo: "백조자리 61번 별의 연주시차를 최초 측정해 항성까지의 실제 거리를 인류 최초로 계산", detailEn: "First stellar parallax measurement (61 Cygni), unlocking true interstellar distances", detailJa: "はくちょう座61番星の年周視差を初測定し恒星までの実距離を算出"),
                AstronomicalDiscovery(id: "dn2", year: "2022", sourceKo: "유럽우주국 Gaia DR3", sourceEn: "ESA Gaia DR3", sourceJa: "ESA ガイア DR3",
                                      detailKo: "18억 개 이상 항성의 3차원 위치·시차·고유운동을 마이크로각초 정밀도로 지도화", detailEn: "Mapped 3D positions, parallaxes, and velocities of >1.8 billion stars", detailJa: "18億個以上の恒星の3次元位置・視差・固有運動を精密マッピング"),
                AstronomicalDiscovery(id: "dn3", year: "1993–2023", sourceKo: "허블 · JWST (오리온 대성운 M42)", sourceEn: "Hubble & JWST (Orion Nebula M42)", sourceJa: "ハッブル・JWST (オリオン大星雲)",
                                      detailKo: "1,344광년 떨어진 오리온 성운에서 수백 개의 탄생 중인 원시행성계 원반(Proplyds) 직접 관측", detailEn: "Directly imaged hundreds of newborn protoplanetary disks (proplyds) in Orion Nebula (1,344 ly)", detailJa: "1,344光年先のオリオン大星雲で誕生直後の原始惑星系円盤群を直接観測")
            ],
            narrativeKo: "화면에 표시된 28개의 근방 항성과 오리온 대성운은 실제 Gaia/Hipparcos 적경·적위 3차원 방향을 반영합니다. 지구를 이루는 철·산소·탄소·금 같은 무거운 원소는 모두 태양 탄생 이전 이 성간 공간에서 죽어간 초신성과 중성자별 병합의 유산입니다.",
            narrativeEn: "These 28 nearby stars and M42 use real Hipparcos/Gaia 3D equatorial directions and spectral color temperatures. Every heavy atom in Earth — iron, oxygen, silicon, carbon — was forged in earlier supernovae and kilonovae across this interstellar nursery.",
            narrativeJa: "表示される近傍の恒星とオリオン大星雲はGaia/Hipparcosの実測3次元方向を反映しています。地球を作る鉄・酸素・炭素などの重元素はすべて、太陽誕生前にこの星間空間で起きた超新星爆発の遺産です。"
        ),

        // TIER 4: Milky Way Galaxy
        CosmicScaleTierInfo(
            id: 4, sAnchor: 4.0,
            nameKo: "우리은하 (Milky Way)", nameEn: "The Milky Way Galaxy", nameJa: "天の川銀河 (Milky Way)",
            shortKo: "우리은하", shortEn: "Milky Way", shortJa: "天の川",
            genesisEraKo: "막대나선 원반 조립 · 은하 병합 (-10.2 Ga)", genesisEraEn: "Disk Assembly & Gaia-Enceladus Merger (-10.2 Ga)", genesisEraJa: "棒渦巻円盤形成・銀河合体 (-10.2 Ga)",
            spanLabel: "105,700 ly",
            lightLabelKo: "10만 5,700 광년", lightLabelEn: "105,700 light-yr", lightLabelJa: "10万5,700 光年",
            accentHex: 0xFBBF24,
            basis: .modeled,
            facts: [
                AstronomicalFact(id: "g1", metric: "26,670 ly", ko: "태양계는 은하 중심에서 약 26,670광년 떨어진 오리온 지류에 위치하며, 초속 230 km로 약 2.3억 년마다 1회 공전", en: "The Solar System orbits 26,670 ly from the galactic center at ~230 km/s, completing one galactic year every ~230 Myr", ja: "太陽系は銀河中心から26,670光年のオリオン腕にあり、秒速230kmで約2.3億年かけて1公転"),
                AstronomicalFact(id: "g2", metric: "4.30×10⁶ M☉", ko: "은하 중심 궁수자리 A*(Sgr A*)에는 태양 질량의 430만 배에 달하는 초대질량 블랙홀이 자리함", en: "Sagittarius A* at the galactic core hosts a supermassive black hole of 4.30 million solar masses", ja: "銀河中心『いて座A*』には太陽質量の430万倍の超大質量ブラックホールが存在"),
                AstronomicalFact(id: "g3", metric: "1,000–4,000억 별", ko: "막대나선 원반(페르세우스·방패-센타우루스 등)과 암흑물질 헤일로로 구성되며 총 질량은 약 1.15조 태양질량", en: "Barred spiral hosting 100–400 billion stars embedded in a ~1.15 trillion M☉ dark-matter halo", ja: "1,000〜4,000億個の星を抱く棒渦巻銀河で、暗黒物質ハローを含む総質量は約1.15兆太陽質量")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "dg1", year: "2022", sourceKo: "사건지평선망원경 (EHT)", sourceEn: "Event Horizon Telescope (EHT)", sourceJa: "イベント・ホライズン・テレスコープ",
                                      detailKo: "지구 크기 전파간섭계로 우리은하 중심 블랙홀 궁수자리 A*(Sgr A*)의 그림자를 인류 최초로 직접 촬영", detailEn: "Captured the first direct horizon-scale image of Milky Way’s central black hole, Sgr A*", detailJa: "地球規模の電波干渉計で天の川銀河中心ブラックホール『いて座A*』を史上初の直接撮像"),
                AstronomicalDiscovery(id: "dg2", year: "2020", sourceKo: "라인하르트 겐첼 · 앤드리아 게즈", sourceEn: "R. Genzel · A. Ghez (Nobel Prize)", sourceJa: "ゲンツェル・ゲズ（ノーベル賞）",
                                      detailKo: "은하 중심을 16년 주기로 공전하는 별 S2의 궤도를 30년간 추적해 초대질량 블랙홀의 실재 증명", detailEn: "30-year adaptive-optics tracking of star S2 proved Sgr A* is a 4.3M M☉ black hole", detailJa: "銀河中心を周回する星S2の軌道を30年追跡し超大質量ブラックホールの存在を証明"),
                AstronomicalDiscovery(id: "dg3", year: "2018", sourceKo: "헬미 등 · Gaia 은하 고고학", sourceEn: "Helmi et al. · Gaia Archaeology", sourceJa: "ヘルミら・ガイア銀河考古学",
                                      detailKo: "약 100억 년 전 ‘가이아-엔셀라두스’ 왜소은하와의 대충돌이 우리은하의 두꺼운 원반을 형성했음을 규명", detailEn: "Uncovered the ~10 Ga Gaia–Enceladus dwarf-galaxy merger that built our thick disk and inner halo", detailJa: "約100億年前の『ガイア・エンケラドゥス』矮小銀河合体が厚い円盤を作ったと解明")
            ],
            narrativeKo: "3만여 개의 GPU 항성 입자와 볼류메트릭 막대나선 원반으로 우리은하를 구현했습니다. 약 125억 년 전 원시 성단과 왜소은하들이 잇따라 병합하며 원반이 자라났고, 시안색 표식으로 표시된 오리온 팔 변두리에서 46억 년 전 태양계가 탄생했습니다.",
            narrativeEn: "Rendered with 30,000 GPU stars and a volumetric barred-spiral disk. Assembled over 12+ billion years through hierarchical mergers such as Gaia–Enceladus, our galaxy birthed the Sun 26,670 ly out along the Orion Spur (marked in cyan).",
            narrativeJa: "3万個のGPU恒星と棒渦巻円盤で天の川銀河を再現。125億年以上前からの矮小銀河の合体を経て円盤が成長し、シアン色で示す中心から26,670光年のオリオン腕で太陽系が生まれました。"
        ),

        // TIER 5: Local Group & Laniakea Supercluster
        CosmicScaleTierInfo(
            id: 5, sAnchor: 5.0,
            nameKo: "국부은하군과 라니아케아 초은하단", nameEn: "Local Group & Laniakea Supercluster", nameJa: "局部銀河群とラニアケア超銀河団",
            shortKo: "라니아케아", shortEn: "Laniakea", shortJa: "ラニアケア",
            genesisEraKo: "은하단 중력 우물 형성 (-12.2 Ga)", genesisEraEn: "Supercluster Gravitational Wells (-12.2 Ga)", genesisEraJa: "超銀河団の重力井戸形成 (-12.2 Ga)",
            spanLabel: "2.5 – 520 Mly",
            lightLabelKo: "250만 ~ 5.2억 광년", lightLabelEn: "2.5 – 520 million ly", lightLabelJa: "250万〜5.2億 光年",
            accentHex: 0xC084FC,
            basis: .measured,
            facts: [
                AstronomicalFact(id: "l1", metric: "2.54 Mly", ko: "안드로메다 은하(M31)는 초속 110 km로 우리은하를 향해 접근 중이며 약 45억 년 후 거대 타원은하로 병합 예정", en: "Andromeda (M31, 2.54 Mly) approaches at 110 km/s and will merge with the Milky Way in ~4.5 Gyr", ja: "アンドロメダ銀河(M31・254万光年)は秒速110kmで接近中、約45億年後に合体予定"),
                AstronomicalFact(id: "l2", metric: "520 Mly", ko: "라니아케아(하와이어 ‘헤아릴 수 없는 하늘’)는 약 10만 개 은하가 거대 인력체(Great Attractor)로 흐르는 중력 분지", en: "Laniakea (‘immeasurable heaven’) spans 520 Mly and ~100,000 galaxies flowing toward the Great Attractor", ja: "ラニアケア（『計り知れない天』）は直径5.2億光年、約10万銀河がグレート・アトラクターへ流れる重力流域"),
                AstronomicalFact(id: "l3", metric: "54 Mly", ko: "처녀자리 은하단(Virgo Cluster, 중심 M87 블랙홀 65억 M☉)이 국부은하군을 당기는 가장 가까운 거대 은하단", en: "Virgo Cluster (54 Mly, centered on M87’s 6.5B M☉ black hole) dominates our local gravitational neighborhood", ja: "おとめ座銀河団（5,400万光年、中心M87の65億太陽質量ブラックホール）が最寄りの大銀河団")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "dl1", year: "1923", sourceKo: "에드윈 허블 (M31)", sourceEn: "Edwin Hubble (M31 Cepheids)", sourceJa: "エドウィン・ハッブル",
                                      detailKo: "안드로메다 성운 속 세페이드 변광성 관측으로 우리은하 밖에 수많은 독립 은하가 존재함을 입증", detailEn: "Measured Cepheids in M31, proving galaxies exist far beyond the Milky Way", detailJa: "M31のセファイド変光星観測により天の川の外に無数の銀河が存在することを証明"),
                AstronomicalDiscovery(id: "dl2", year: "1970", sourceKo: "베라 루빈 · 켄트 포드", sourceEn: "Vera Rubin · Kent Ford", sourceJa: "ヴェラ・ルービン・フォード",
                                      detailKo: "안드로메다 등 나선은하 외곽의 평탄한 회전곡선을 관측해 보이지 않는 ‘암흑물질 헤일로’의 존재 확립", detailEn: "Flat galactic rotation curves provided decisive observational proof of Dark Matter halos", detailJa: "渦巻銀河外縁の平坦な回転曲線から暗黒物質ハローの存在を確立"),
                AstronomicalDiscovery(id: "dl3", year: "2014", sourceKo: "브렌트 툴리 등 · Nature", sourceEn: "R. Brent Tully et al. · Nature", sourceJa: "ブレント・タリーら・Nature",
                                      detailKo: "8,000여 개 은하의 특이속도 흐름을 분석해 우리은하가 속한 초은하단 ‘라니아케아’의 경계를 최초 규명", detailEn: "Mapped peculiar velocities of 8,000+ galaxies to define our home supercluster Laniakea", detailJa: "8,000以上の銀河の固有速度場から私たちが属する『ラニアケア超銀河団』を初定義")
            ],
            narrativeKo: "우리은하와 안드로메다(M31), 처녀자리 은하단, 거대 인력체의 실제 초은하좌표계(Supergalactic) 3D 상대 위치와 라니아케아 중력 유선을 시각화했습니다. 은하들은 흩어진 섬이 아니라 암흑물질의 중력 강줄기를 따라 모여듭니다.",
            narrativeEn: "Plotted in real Supergalactic 3D directions, our Local Group rides along Laniakea’s gravitational rivers toward the Virgo Cluster and the Great Attractor — a vast dark-matter watershed of 100,000 galaxies.",
            narrativeJa: "超銀河座標の実測3次元方向に基づき、局部銀河群・おとめ座銀河団・グレートアトラクターとラニアケア重力流線を可視化。銀河群は暗黒物質の重力の川に沿って集まります。"
        ),

        // TIER 6: Cosmic Web
        CosmicScaleTierInfo(
            id: 6, sAnchor: 6.0,
            nameKo: "거대 우주 거미줄 (Cosmic Web)", nameEn: "The Cosmic Web (Large-Scale Structure)", nameJa: "宇宙の大規模構造 (コズミック・ウェブ)",
            shortKo: "거대구조", shortEn: "Cosmic Web", shortJa: "大規模構造",
            genesisEraKo: "우주 새벽 · 최초 은하 & 재이온화 (-13.4 Ga)", genesisEraEn: "Cosmic Dawn & First Galaxies (-13.4 Ga)", genesisEraJa: "宇宙の夜明け・初代銀河 (-13.4 Ga)",
            spanLabel: "1 – 20 Gly",
            lightLabelKo: "10억 ~ 200억 광년", lightLabelEn: "1 – 20 billion ly", lightLabelJa: "10億〜200億 光年",
            accentHex: 0xF472B6,
            basis: .modeled,
            facts: [
                AstronomicalFact(id: "w1", metric: "4.9억 광년 (BAO)", ko: "초기 우주 플라즈마 음파가 얼어붙은 ‘중입자 음향 진동(BAO)’이 약 4.9억 광년 간격의 우주 표준 자(Standard Ruler)를 새김", en: "Frozen primordial sound waves (Baryon Acoustic Oscillations) imprint a ~490 Mly cosmic standard ruler", ja: "初期宇宙の音波が凍結したバリオン音響振動(BAO)が約4.9億光年の標準ものさしを刻む"),
                AstronomicalFact(id: "w2", metric: "공동 (Voids ~80%)", ko: "우주 부피의 약 80%는 은하가 거의 없는 거대 공동(Cosmic Voids)이며, 물질은 암흑물질 필라멘트와 교차 노드에 집중", en: "~80% of cosmic volume consists of vast Cosmic Voids; galaxies trace dark-matter filaments and dense nodes", ja: "宇宙体積の約80%は銀河の乏しい超空洞(ボイド)で、物質はフィラメントと結節点に集中"),
                AstronomicalFact(id: "w3", metric: "z = 14.32 (2.9억 년)", ko: "제임스 웹(JWST)이 빅뱅 후 불과 2억 9천만 년 만에 빛난 최원거리 은하 JADES-GS-z14-0을 분광 확인(2024)", en: "JWST spectroscopically confirmed JADES-GS-z14-0 (z = 14.32), shining just 290 Myr after the Big Bang", ja: "JWSTがビッグバンからわずか2.9億年後に輝いた最遠銀河JADES-GS-z14-0(z=14.32)を分光確認")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "dw1", year: "1989", sourceKo: "마거릿 겔러 · 존 후크라 (CfA2)", sourceEn: "Geller & Huchra (CfA2 Great Wall)", sourceJa: "ゲラー＆ハクラ (グレートウォール)",
                                      detailKo: "은하들이 균일하지 않고 거대한 벽·필라멘트와 비어 있는 거품(공동)으로 얽혀 있음을 최초 발견", detailEn: "Discovered the Great Wall and cosmic voids, revealing the foam-like Cosmic Web", detailJa: "銀河が一様ではなく巨大な壁・フィラメントと空洞からなる網目構造であることを初発見"),
                AstronomicalDiscovery(id: "dw2", year: "2000–2024", sourceKo: "SDSS · DESI 우주 3D 지도", sourceEn: "SDSS & DESI 3D Surveys", sourceJa: "SDSS・DESI 3次元宇宙地図",
                                      detailKo: "수천만 개 은하와 퀘이사의 적색편이를 측정해 110억 년간의 암흑에너지 팽창 역사와 BAO를 정밀 복원", detailEn: "Mapped tens of millions of galaxies across 11 billion years, measuring BAO and dark energy evolution", detailJa: "数千万個の銀河・クエーサーの赤方偏移から110億年の宇宙膨張史とBAOを精密復元"),
                AstronomicalDiscovery(id: "dw3", year: "2024", sourceKo: "제임스 웹 우주망원경 (JWST)", sourceEn: "James Webb Space Telescope", sourceJa: "ジェイムズ・ウェッブ宇宙望遠鏡",
                                      detailKo: "JADES-GS-z14-0 등 초기 은하 관측으로 최초의 별과 암흑물질 골격이 예상보다 훨씬 빠르게 조립됐음을 발견", detailEn: "Observed bright galaxies (z > 14) only 290 Myr post-Big Bang, reshaping Cosmic Dawn models", detailJa: "ビッグバン後2.9億年の明るい銀河(z>14)を捉え、宇宙の夜明けの形成史を刷新")
            ],
            narrativeKo: "수십억 광년 스케일에서 우주는 암흑물질이 짠 거대한 3차원 거미줄(Cosmic Web) 모습을 드러냅니다. 태초의 미세한 양자 밀도 요동이 중력으로 증폭되며 필라멘트가 형성되고, 그 교차점에서 수천억 개의 은하가 점등되었습니다.",
            narrativeEn: "Across billions of light-years, gravity sculpted microscopic primordial density ripples into a luminous 3D Voronoi-like Cosmic Web of dark-matter filaments, galaxy-cluster nodes, and vast cosmic voids.",
            narrativeJa: "数十億光年のスケールでは、太古の微小な密度揺らぎが重力で成長した3次元コズミック・ウェブ（暗黒物質フィラメントとボイド）が現れ、その結節点で無数の銀河が灯ります。"
        ),

        // TIER 7: Observable Universe Edge, CMB & Big Bang
        CosmicScaleTierInfo(
            id: 7, sAnchor: 7.6,
            nameKo: "관측 가능한 우주의 끝 · CMB · 빅뱅", nameEn: "Observable Universe Edge · CMB · Big Bang", nameJa: "観測可能な宇宙の果て・CMB・ビッグバン",
            shortKo: "우주끝·CMB", shortEn: "CMB / BB", shortJa: "宇宙果て",
            genesisEraKo: "빅뱅 · 급팽창 · 우주배경복사 (-13.80 Ga)", genesisEraEn: "Big Bang · Inflation · CMB (-13.80 Ga)", genesisEraJa: "ビッグバン・インフレーション・CMB (-13.80 Ga)",
            spanLabel: "93 Gly (지름)",
            lightLabelKo: "나이 137.87억 년 (반지름 465억 광년)", lightLabelEn: "Age 13.787 Ga (Radius 46.5 Gly)", lightLabelJa: "年齢137.87億年（半径465億光年）",
            accentHex: 0x38BDF8,
            basis: .measured,
            facts: [
                AstronomicalFact(id: "u1", metric: "930억 광년", ko: "우주 나이는 137.87 ± 0.20억 년이지만 공간 자체의 가속 팽창 때문에 관측 가능한 우주 공변 지름은 약 930억 광년(반지름 465억 광년)", en: "Cosmic age is 13.787 ± 0.020 Ga, yet metric expansion stretches the observable comoving diameter to ~93 Gly (radius 46.5 Gly)", ja: "宇宙年齢は137.87億年だが、空間自体の膨張により観測可能な宇宙の共動直径は約930億光年（半径465億光年）"),
                AstronomicalFact(id: "u2", metric: "2.7255 K (z≈1089)", ko: "빅뱅 후 38만 년, 전자와 양성자가 결합해 우주가 처음 투명해진 순간 방출된 빛이 오늘날 2.7255 K 우주배경복사(CMB)로 관측됨", en: "Released 380,000 yr post-Big Bang at recombination (z ≈ 1089), the CMB today glows at 2.7255 K with ΔT/T ~ 10⁻⁵ seeds of all galaxies", ja: "ビッグバン後38万年（宇宙の晴れ上がり・z≈1089）に放たれた最古の光が2.7255 KのCMBとして全天から届く"),
                AstronomicalFact(id: "u3", metric: "68.5 / 26.5 / 4.9%", ko: "Planck 2018 정밀 우주론: 암흑에너지 68.5%, 암흑물질 26.5%, 별·행성·생명을 이루는 일반 물질(바리온)은 단 4.9%", en: "Planck 2018 cosmology: 68.5% Dark Energy, 26.5% Dark Matter, and just 4.9% ordinary baryonic matter", ja: "Planck 2018 精密宇宙論：ダークエネルギー68.5%・暗黒物質26.5%・通常の物質はわずか4.9%")
            ],
            discoveries: [
                AstronomicalDiscovery(id: "du1", year: "1927–29", sourceKo: "조르주 르메트르 · 에드윈 허블", sourceEn: "Lemaître & Hubble", sourceJa: "ルメートル＆ハッブル",
                                      detailKo: "은하의 적색편이-거리 법칙으로 우주가 팽창하며 ‘태초의 원시 원자(빅뱅)’에서 시작됐음을 제시", detailEn: "Established Hubble–Lemaître expansion, pointing back to a hot Big Bang origin", detailJa: "ハッブル–ルメートルの法則により膨張宇宙とビッグバン起源を発見"),
                AstronomicalDiscovery(id: "du2", year: "1964", sourceKo: "아노 펜지어스 · 로버트 윌슨", sourceEn: "Penzias & Wilson (1978 Nobel)", sourceJa: "ペンジアス＆ウィルソン",
                                      detailKo: "벨 연구소 혼 안테나로 전 천구에서 균일하게 쏟아지는 빅뱅의 잔광, 우주배경복사(CMB) 최초 검출", detailEn: "Detected the isotropic microwave afterglow of the Big Bang across the entire sky", detailJa: "全天から一様に降り注ぐビッグバンの残光・宇宙マイクロ波背景放射(CMB)を初検出"),
                AstronomicalDiscovery(id: "du3", year: "1998 / 2018", sourceKo: "초신성 우주론 · ESA Planck", sourceEn: "Dark Energy (1998) · ESA Planck (2018)", sourceJa: "加速膨張(1998)・ESA Planck(2018)",
                                      detailKo: "Ia형 초신성으로 암흑에너지 가속 팽창 발견(2011 노벨상); Planck 위성이 CMB 요동을 10만분의 1 정밀도로 측정해 ΛCDM 표준 우주론 완성", detailEn: "Type Ia supernovae proved accelerating expansion; Planck 2018 measured CMB anisotropies to lock in ΛCDM parameters (H₀ = 67.4)", detailJa: "Ia型超新星で加速膨張を発見、Planck衛星がCMB温度揺らぎを精密計測し標準宇宙論ΛCDMを確立")
            ],
            narrativeKo: "관측 가능한 우주의 가장자리는 공간의 물리적 벽이 아니라, 138억 년 전 빅뱅 직후 38만 년 시점의 빛(우주배경복사, CMB)이 도달하는 ‘시간의 지평선’입니다. 여기서 ‘태초 → 현재 지구 생성 하강’을 누르면 이 태초의 빛에서 출발해 현재의 지구까지 전 과정을 따라 내려옵니다.",
            narrativeEn: "The edge of the observable universe is not a spatial wall, but a horizon in time — the Cosmic Microwave Background released 380,000 years after the Big Bang. Press ‘Genesis Descent’ to fall forward through 13.8 billion years all the way down to present-day Earth.",
            narrativeJa: "観測可能な宇宙の果ては空間の壁ではなく、138億年前・誕生38万年後の最古の光（CMB）が届く『時間の地平線』です。『太古→現在 形成降下』を押すと、この始まりから現在の地球まで一気に辿り降りられます。"
        )
    ]

    // MARK: - Solar System 8 Planets Catalog (Tier 2)

    static let planets: [PlanetSpec] = [
        PlanetSpec(id: "mercury", nameKo: "수성", nameEn: "Mercury", nameJa: "水星",
                   au: 0.387, periodYr: 0.241, orbitRadius: 1.05, bodyRadius: 0.055, inclinationDeg: 7.0, phaseRad: 0.6,
                   color: SIMD3<Float>(0.72, 0.70, 0.68), hasRings: false, isEarth: false),
        PlanetSpec(id: "venus", nameKo: "금성", nameEn: "Venus", nameJa: "金星",
                   au: 0.723, periodYr: 0.615, orbitRadius: 1.48, bodyRadius: 0.088, inclinationDeg: 3.4, phaseRad: 2.1,
                   color: SIMD3<Float>(0.94, 0.80, 0.54), hasRings: false, isEarth: false),
        PlanetSpec(id: "earth", nameKo: "지구 (창백한 푸른 점)", nameEn: "Earth (Pale Blue Dot)", nameJa: "地球",
                   au: 1.000, periodYr: 1.000, orbitRadius: 1.98, bodyRadius: 0.098, inclinationDeg: 0.0, phaseRad: 0.85,
                   color: SIMD3<Float>(0.36, 0.78, 0.96), hasRings: false, isEarth: true),
        PlanetSpec(id: "mars", nameKo: "화성", nameEn: "Mars", nameJa: "火星",
                   au: 1.524, periodYr: 1.881, orbitRadius: 2.52, bodyRadius: 0.072, inclinationDeg: 1.85, phaseRad: 4.0,
                   color: SIMD3<Float>(0.88, 0.44, 0.28), hasRings: false, isEarth: false),
        PlanetSpec(id: "jupiter", nameKo: "목성", nameEn: "Jupiter", nameJa: "木星",
                   au: 5.204, periodYr: 11.86, orbitRadius: 3.68, bodyRadius: 0.245, inclinationDeg: 1.3, phaseRad: 1.4,
                   color: SIMD3<Float>(0.88, 0.74, 0.56), hasRings: false, isEarth: false),
        PlanetSpec(id: "saturn", nameKo: "토성", nameEn: "Saturn", nameJa: "土星",
                   au: 9.582, periodYr: 29.45, orbitRadius: 4.85, bodyRadius: 0.205, inclinationDeg: 2.48, phaseRad: 3.55,
                   color: SIMD3<Float>(0.93, 0.85, 0.62), hasRings: true, isEarth: false),
        PlanetSpec(id: "uranus", nameKo: "천왕성", nameEn: "Uranus", nameJa: "天王星",
                   au: 19.20, periodYr: 84.02, orbitRadius: 5.95, bodyRadius: 0.135, inclinationDeg: 0.77, phaseRad: 5.2,
                   color: SIMD3<Float>(0.62, 0.88, 0.92), hasRings: false, isEarth: false),
        PlanetSpec(id: "neptune", nameKo: "해왕성", nameEn: "Neptune", nameJa: "海王星",
                   au: 30.05, periodYr: 164.8, orbitRadius: 6.95, bodyRadius: 0.132, inclinationDeg: 1.77, phaseRad: 0.2,
                   color: SIMD3<Float>(0.32, 0.54, 0.96), hasRings: false, isEarth: false)
    ]

    // MARK: - Real Hipparcos / Gaia DR3 Nearby Stars & Nebulae (Tier 3)

    static let nearbyStars: [NearbyStarSpec] = [
        NearbyStarSpec(id: "proxima", nameKo: "프록시마 센타우리", nameEn: "Proxima Centauri", nameJa: "プロキシマ・ケンタウリ",
                       distLy: 4.24, raHours: 14.495, decDeg: -62.68, spectral: "M5.5Ve", color: SIMD3(1.0, 0.54, 0.36), brightness: 1.15, showLabel: true),
        NearbyStarSpec(id: "alphacen", nameKo: "알파 센타우리 A/B", nameEn: "Alpha Centauri A/B", nameJa: "アルファ・ケンタウリ",
                       distLy: 4.37, raHours: 14.660, decDeg: -60.83, spectral: "G2V", color: SIMD3(1.0, 0.94, 0.78), brightness: 1.65, showLabel: false),
        NearbyStarSpec(id: "barnard", nameKo: "바너드 별", nameEn: "Barnard's Star", nameJa: "バーナード星",
                       distLy: 5.96, raHours: 17.963, decDeg: 4.69, spectral: "M4V", color: SIMD3(1.0, 0.52, 0.34), brightness: 0.95, showLabel: false),
        NearbyStarSpec(id: "sirius", nameKo: "시리우스", nameEn: "Sirius", nameJa: "シリウス",
                       distLy: 8.60, raHours: 6.752, decDeg: -16.72, spectral: "A1V", color: SIMD3(0.76, 0.89, 1.0), brightness: 2.15, showLabel: true),
        NearbyStarSpec(id: "epseri", nameKo: "에리다누스 ε", nameEn: "Epsilon Eridani", nameJa: "エリダヌス座ε星",
                       distLy: 10.5, raHours: 3.549, decDeg: -9.46, spectral: "K2V", color: SIMD3(1.0, 0.80, 0.58), brightness: 1.15, showLabel: false),
        NearbyStarSpec(id: "procyon", nameKo: "프로키온", nameEn: "Procyon", nameJa: "プロキオン",
                       distLy: 11.46, raHours: 7.655, decDeg: 5.22, spectral: "F5IV", color: SIMD3(0.98, 0.96, 0.88), brightness: 1.55, showLabel: false),
        NearbyStarSpec(id: "tauceti", nameKo: "고래자리 τ", nameEn: "Tau Ceti", nameJa: "くじら座τ星",
                       distLy: 11.9, raHours: 1.734, decDeg: -15.94, spectral: "G8V", color: SIMD3(1.0, 0.90, 0.72), brightness: 1.15, showLabel: false),
        NearbyStarSpec(id: "altair", nameKo: "알타이르 (견우성)", nameEn: "Altair", nameJa: "アルタイル",
                       distLy: 16.73, raHours: 19.846, decDeg: 8.87, spectral: "A7V", color: SIMD3(0.86, 0.93, 1.0), brightness: 1.65, showLabel: true),
        NearbyStarSpec(id: "vega", nameKo: "베가 (직녀성)", nameEn: "Vega", nameJa: "ベガ",
                       distLy: 25.04, raHours: 18.616, decDeg: 38.78, spectral: "A0V", color: SIMD3(0.74, 0.88, 1.0), brightness: 1.85, showLabel: true),
        NearbyStarSpec(id: "fomalhaut", nameKo: "포말하우트", nameEn: "Fomalhaut", nameJa: "フォーマルハウト",
                       distLy: 25.13, raHours: 22.961, decDeg: -29.62, spectral: "A3V", color: SIMD3(0.82, 0.91, 1.0), brightness: 1.45, showLabel: false),
        NearbyStarSpec(id: "pollux", nameKo: "폴룩스", nameEn: "Pollux", nameJa: "ポルックス",
                       distLy: 33.78, raHours: 7.755, decDeg: 28.03, spectral: "K0III", color: SIMD3(1.0, 0.82, 0.56), brightness: 1.45, showLabel: false),
        NearbyStarSpec(id: "arcturus", nameKo: "아크투루스", nameEn: "Arcturus", nameJa: "アークトゥルス",
                       distLy: 36.7, raHours: 14.261, decDeg: 19.18, spectral: "K1.5III", color: SIMD3(1.0, 0.74, 0.44), brightness: 1.85, showLabel: true),
        NearbyStarSpec(id: "capella", nameKo: "카펠라", nameEn: "Capella", nameJa: "カペラ",
                       distLy: 42.9, raHours: 5.278, decDeg: 46.00, spectral: "G8III", color: SIMD3(1.0, 0.92, 0.70), brightness: 1.55, showLabel: false),
        NearbyStarSpec(id: "aldebaran", nameKo: "알데바란", nameEn: "Aldebaran", nameJa: "アルデバラン",
                       distLy: 65.3, raHours: 4.599, decDeg: 16.51, spectral: "K5III", color: SIMD3(1.0, 0.66, 0.38), brightness: 1.65, showLabel: false),
        NearbyStarSpec(id: "regulus", nameKo: "레굴루스", nameEn: "Regulus", nameJa: "レグルス",
                       distLy: 79.3, raHours: 10.139, decDeg: 11.97, spectral: "B8IV", color: SIMD3(0.68, 0.84, 1.0), brightness: 1.45, showLabel: false),
        NearbyStarSpec(id: "hyades", nameKo: "히아데스 성단", nameEn: "Hyades Cluster", nameJa: "ヒアデス星団",
                       distLy: 153.0, raHours: 4.45, decDeg: 15.87, spectral: "Cluster", color: SIMD3(0.95, 0.92, 0.82), brightness: 1.75, showLabel: false),
        NearbyStarSpec(id: "spica", nameKo: "스피카", nameEn: "Spica", nameJa: "スピカ",
                       distLy: 250.0, raHours: 13.420, decDeg: -11.16, spectral: "B1III", color: SIMD3(0.62, 0.80, 1.0), brightness: 1.65, showLabel: false),
        NearbyStarSpec(id: "polaris", nameKo: "북극성 (폴라리스)", nameEn: "Polaris", nameJa: "ポラリス（北極星）",
                       distLy: 433.0, raHours: 2.530, decDeg: 89.26, spectral: "F7Ib", color: SIMD3(1.0, 0.95, 0.82), brightness: 1.70, showLabel: true),
        NearbyStarSpec(id: "pleiades", nameKo: "플레이아데스 성단 (M45)", nameEn: "Pleiades (M45)", nameJa: "プレアデス星団 (M45)",
                       distLy: 444.0, raHours: 3.783, decDeg: 24.12, spectral: "B6III", color: SIMD3(0.58, 0.82, 1.0), brightness: 2.25, showLabel: true),
        NearbyStarSpec(id: "betelgeuse", nameKo: "베텔게우스", nameEn: "Betelgeuse", nameJa: "ベテルギウス",
                       distLy: 548.0, raHours: 5.919, decDeg: 7.41, spectral: "M1-2Ia", color: SIMD3(1.0, 0.46, 0.24), brightness: 2.15, showLabel: true),
        NearbyStarSpec(id: "antares", nameKo: "안타레스", nameEn: "Antares", nameJa: "アンタレス",
                       distLy: 550.0, raHours: 16.490, decDeg: -26.43, spectral: "M1.5Iab", color: SIMD3(1.0, 0.44, 0.24), brightness: 1.95, showLabel: false),
        NearbyStarSpec(id: "rigel", nameKo: "리겔", nameEn: "Rigel", nameJa: "リゲル",
                       distLy: 863.0, raHours: 5.242, decDeg: -8.20, spectral: "B8Ia", color: SIMD3(0.64, 0.84, 1.0), brightness: 1.95, showLabel: false),
        NearbyStarSpec(id: "orion_m42", nameKo: "오리온 대성운 (M42)", nameEn: "Orion Nebula (M42)", nameJa: "オリオン大星雲 (M42)",
                       distLy: 1344.0, raHours: 5.588, decDeg: -5.39, spectral: "H II Nebula", color: SIMD3(0.96, 0.52, 0.78), brightness: 3.10, showLabel: true),
        NearbyStarSpec(id: "deneb", nameKo: "데네브", nameEn: "Deneb", nameJa: "デネブ",
                       distLy: 2615.0, raHours: 20.690, decDeg: 45.28, spectral: "A2Ia", color: SIMD3(0.84, 0.92, 1.0), brightness: 1.90, showLabel: false)
    ]

    // MARK: - Real Local Group & Laniakea Galaxies / Clusters (Tier 5)

    static let localGroupAndLaniakea: [GalaxyNodeSpec] = [
        GalaxyNodeSpec(id: "mw", nameKo: "우리은하", nameEn: "Milky Way", nameJa: "天の川銀河",
                       distMly: 0.0, sglDeg: 0.0, sgbDeg: 0.0, color: SIMD3(0.51, 0.85, 0.82), size: 2.6, isCluster: false, showLabel: true),
        GalaxyNodeSpec(id: "lmc", nameKo: "대마젤란은하 (LMC)", nameEn: "Large Magellanic Cloud", nameJa: "大マゼラン雲",
                       distMly: 0.163, sglDeg: 215.8, sgbDeg: -34.1, color: SIMD3(0.75, 0.88, 1.0), size: 1.15, isCluster: false, showLabel: false),
        GalaxyNodeSpec(id: "smc", nameKo: "소마젤란은하 (SMC)", nameEn: "Small Magellanic Cloud", nameJa: "小マゼラン雲",
                       distMly: 0.200, sglDeg: 224.2, sgbDeg: -14.8, color: SIMD3(0.75, 0.88, 1.0), size: 0.95, isCluster: false, showLabel: false),
        GalaxyNodeSpec(id: "m31", nameKo: "안드로메다 은하 (M31)", nameEn: "Andromeda (M31)", nameJa: "アンドロメダ銀河 (M31)",
                       distMly: 2.54, sglDeg: 336.2, sgbDeg: 12.6, color: SIMD3(1.0, 0.88, 0.64), size: 3.1, isCluster: false, showLabel: true),
        GalaxyNodeSpec(id: "m33", nameKo: "삼각형자리 은하 (M33)", nameEn: "Triangulum (M33)", nameJa: "さんかく座銀河 (M33)",
                       distMly: 2.73, sglDeg: 328.5, sgbDeg: -0.1, color: SIMD3(0.84, 0.92, 1.0), size: 1.65, isCluster: false, showLabel: true),
        GalaxyNodeSpec(id: "m81", nameKo: "M81 은하군", nameEn: "M81 Group", nameJa: "M81銀河群",
                       distMly: 11.8, sglDeg: 41.1, sgbDeg: 0.6, color: SIMD3(0.95, 0.88, 0.72), size: 1.85, isCluster: false, showLabel: false),
        GalaxyNodeSpec(id: "cena", nameKo: "센타우루스 A", nameEn: "Centaurus A", nameJa: "ケンタウルス座A",
                       distMly: 12.4, sglDeg: 159.8, sgbDeg: -5.2, color: SIMD3(0.98, 0.76, 0.60), size: 2.1, isCluster: false, showLabel: false),
        GalaxyNodeSpec(id: "sombrero", nameKo: "솜브레로 은하 (M104)", nameEn: "Sombrero (M104)", nameJa: "ソンブレロ銀河",
                       distMly: 31.1, sglDeg: 124.9, sgbDeg: -5.4, color: SIMD3(1.0, 0.90, 0.72), size: 1.9, isCluster: false, showLabel: false),
        GalaxyNodeSpec(id: "virgo", nameKo: "처녀자리 은하단 (Virgo)", nameEn: "Virgo Cluster (M87)", nameJa: "おとめ座銀河団",
                       distMly: 53.8, sglDeg: 102.9, sgbDeg: -2.3, color: SIMD3(1.0, 0.78, 0.42), size: 4.0, isCluster: true, showLabel: true),
        GalaxyNodeSpec(id: "fornax", nameKo: "화로자리 은하단", nameEn: "Fornax Cluster", nameJa: "ろ座銀河団",
                       distMly: 62.0, sglDeg: 262.5, sgbDeg: -42.1, color: SIMD3(0.92, 0.80, 0.98), size: 2.8, isCluster: true, showLabel: false),
        GalaxyNodeSpec(id: "hydra", nameKo: "바다뱀자리 은하단", nameEn: "Hydra Cluster", nameJa: "うみへび座銀河団",
                       distMly: 158.0, sglDeg: 139.4, sgbDeg: -37.6, color: SIMD3(0.86, 0.74, 1.0), size: 3.1, isCluster: true, showLabel: false),
        GalaxyNodeSpec(id: "great_attractor", nameKo: "거대 인력체 (Great Attractor)", nameEn: "Great Attractor (Norma)", nameJa: "グレート・アトラクター",
                       distMly: 220.0, sglDeg: 189.0, sgbDeg: -10.5, color: SIMD3(0.98, 0.46, 0.68), size: 4.6, isCluster: true, showLabel: true),
        GalaxyNodeSpec(id: "perseus_pisces", nameKo: "페르세우스-물고기 초은하단", nameEn: "Perseus–Pisces", nameJa: "ペルセウス–うお座超銀河団",
                       distMly: 240.0, sglDeg: 347.0, sgbDeg: -14.0, color: SIMD3(0.68, 0.82, 1.0), size: 3.6, isCluster: true, showLabel: false),
        GalaxyNodeSpec(id: "coma", nameKo: "머리털자리 은하단 (Coma)", nameEn: "Coma Cluster", nameJa: "かみのけ座銀河団",
                       distMly: 321.0, sglDeg: 89.6, sgbDeg: 8.1, color: SIMD3(1.0, 0.84, 0.54), size: 3.8, isCluster: true, showLabel: true),
        GalaxyNodeSpec(id: "shapley", nameKo: "섀플리 초은하단", nameEn: "Shapley Supercluster", nameJa: "シャプレー超銀河団",
                       distMly: 650.0, sglDeg: 148.0, sgbDeg: -1.5, color: SIMD3(0.96, 0.56, 0.82), size: 4.4, isCluster: true, showLabel: true)
    ]
}
