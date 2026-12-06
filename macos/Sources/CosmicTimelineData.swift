import SwiftUI

/// Signed cosmic time in Gigayears (Ga):
/// -13.8 = Big Bang, -4.56 = Birth of Earth, -0.32 = Pangaea (320 Ma), 0.0 = Present, +5.0 = Sun Red Giant & Milky Way–Andromeda Merger.

enum AccordionFocus: String, CaseIterable, Identifiable {
    case cosmic        // Full -13.8 .. +5.0 Ga true linear proportion
    case earth         // Expand -4.56 .. 0 Ga (Earth's 4 Eons)
    case proterozoic   // Expand -2.50 .. -0.54 Ga (10 Periods + Korean Gneiss + Ozone + BIF)
    case phanerozoic   // Expand -0.54 .. 0 Ga (Paleozoic / Mesozoic / Cenozoic + 0-320 Ma drift)
    case cenozoic      // Expand -0.066 .. 0 Ga (Paleogene / Neogene / Quaternary epochs)

    var id: String { rawValue }

    func shortLabel(_ l: AppLang) -> String {
        switch (self, l) {
        case (.cosmic, .ko): return "우주 전체"
        case (.cosmic, .en): return "Cosmic"
        case (.cosmic, .ja): return "宇宙全体"
        case (.earth, .ko): return "지구사"
        case (.earth, .en): return "Earth"
        case (.earth, .ja): return "地球史"
        case (.proterozoic, .ko): return "원생누대"
        case (.proterozoic, .en): return "Proterozoic"
        case (.proterozoic, .ja): return "原生代"
        case (.phanerozoic, .ko): return "현생·대륙"
        case (.phanerozoic, .en): return "Phanerozoic"
        case (.phanerozoic, .ja): return "顕生・大陸"
        case (.cenozoic, .ko): return "신생·제4기"
        case (.cenozoic, .en): return "Cenozoic"
        case (.cenozoic, .ja): return "新生・第四"
        }
    }

    var focusRangeGa: ClosedRange<Double> {
        switch self {
        case .cosmic: return -13.8...5.0
        case .earth: return -4.56...0.0
        case .proterozoic: return -2.50 ... -0.5388
        case .phanerozoic: return -0.5388...0.0
        case .cenozoic: return -0.066...0.0
        }
    }
}

struct CosmicMilestone: Identifiable {
    let id: String
    let ga: Double // negative = past, 0 = present, positive = future
    let tier: Int  // 1=Cosmic, 2=Hadean/Archean, 3=Proterozoic, 4=Phanerozoic, 5=Future
    let titleKo: String
    let titleEn: String
    let titleJa: String
    let detailKo: String
    let detailEn: String
    let detailJa: String
    let accentHex: UInt32

    func title(_ l: AppLang) -> String {
        switch l { case .ko: return titleKo; case .en: return titleEn; case .ja: return titleJa }
    }
    func detail(_ l: AppLang) -> String {
        switch l { case .ko: return detailKo; case .en: return detailEn; case .ja: return detailJa }
    }
}

struct SubPeriodSpan: Identifiable {
    let id: String
    let startGa: Double // older (more negative)
    let endGa: Double   // younger (closer to 0)
    let shortKo: String
    let fullKo: String
    let fullEn: String
    let shortEn: String
    let fullJa: String
    let shortJa: String
    let hex: UInt32
    let darkText: Bool

    func full(_ l: AppLang) -> String {
        switch l { case .ko: return fullKo; case .en: return fullEn; case .ja: return fullJa }
    }
    func short(_ l: AppLang) -> String {
        switch l { case .ko: return shortKo; case .en: return shortEn; case .ja: return shortJa }
    }
}

struct EraSpecimen: Identifiable {
    let id: String
    let startGa: Double // older (e.g. -0.145)
    let endGa: Double   // younger (e.g. -0.066)
    let plateName: String
    let eraKo: String
    let eraEn: String
    let eraJa: String
    let primaryKo: String
    let primaryEn: String
    let primaryJa: String
    let scientificName: String
    let subtitleKo: String
    let subtitleEn: String
    let subtitleJa: String
    let tempC: String
    let o2Pct: String
    let co2Ppm: String
    let habitatKo: String
    let habitatEn: String
    let habitatJa: String
    let storyKo: String
    let storyEn: String
    let storyJa: String
    let companionKo: [String]
    let companionEn: [String]
    let companionJa: [String]

    func era(_ l: AppLang) -> String { switch l { case .ko: return eraKo; case .en: return eraEn; case .ja: return eraJa } }
    func primary(_ l: AppLang) -> String { switch l { case .ko: return primaryKo; case .en: return primaryEn; case .ja: return primaryJa } }
    func subtitle(_ l: AppLang) -> String { switch l { case .ko: return subtitleKo; case .en: return subtitleEn; case .ja: return subtitleJa } }
    func habitat(_ l: AppLang) -> String { switch l { case .ko: return habitatKo; case .en: return habitatEn; case .ja: return habitatJa } }
    func story(_ l: AppLang) -> String { switch l { case .ko: return storyKo; case .en: return storyEn; case .ja: return storyJa } }
    func companions(_ l: AppLang) -> [String] { switch l { case .ko: return companionKo; case .en: return companionEn; case .ja: return companionJa } }
}

/// Visual mood sent to Shaders.metal for conceptual cosmic / deep-past / deep-future eras outside 0–320 Ma
enum CosmicVisualMood: Int32 {
    case verifiedPlate = 0   // 0..320 Ma verified PALEOMAP stepped globe
    case preEarthCosmic = 1  // -13.8..-4.56 Ga Big Bang / Supernova / Solar Nebula
    case hadeanMagma = 2     // -4.56..-4.0 Ga Hadean molten proto-Earth, Moon, ABEL
    case archeanOcean = 3    // -4.0..-2.5 Ga Archean greenish iron-rich ocean & methane haze
    case goeBif = 4          // -2.5..-1.6 Ga Great Oxidation, BIF iron seas, Korean gneiss, ozone
    case snowballEarth = 5   // ~2.45..2.22 Ga (1st) & ~0.72..0.635 Ga (2nd) glaciated white planet
    case proterozoic = 6     // -1.6..-0.32 Ga Rodinia / Ediacaran / Early Paleozoic blue Earth
    case futureWarming = 7   // +0.01..+2.0 Ga Final supercontinent, plate tectonics stops, arid Earth
    case redGiantMerger = 8  // +2.0..+5.0 Ga Sun Red Giant phase & Milky Way–Andromeda merger

    func badge(_ l: AppLang) -> String? {
        switch self {
        case .verifiedPlate: return nil
        case .preEarthCosmic:
            return L10n(lang: l).pick("개념 연출 · 지구 탄생 이전 우주사", "Conceptual · Pre-Earth Cosmic Era", "概念演出・地球誕生以前の宇宙史")
        case .hadeanMagma:
            return L10n(lang: l).pick("개념 연출 · 명왕누대 원시 지구", "Conceptual · Hadean Proto-Earth", "概念演出・冥王代の原始地球")
        case .archeanOcean:
            return L10n(lang: l).pick("개념 연출 · 시생누대 원시 해양", "Conceptual · Archean Ocean World", "概念演出・太古代の原始海洋")
        case .goeBif:
            return L10n(lang: l).pick("개념 연출 · 대산화 사건 & BIF", "Conceptual · Great Oxidation & BIF", "概念演出・大酸化イベントとBIF")
        case .snowballEarth:
            return L10n(lang: l).pick("개념 연출 · 눈덩이 지구 빙하기", "Conceptual · Snowball Earth", "概念演出・スノーボールアース")
        case .proterozoic:
            return L10n(lang: l).pick("개념 연출 · 판 복원(0–320 Ma) 이전", "Conceptual · Pre-320 Ma Earth", "概念演出・320 Ma以前の地球")
        case .futureWarming:
            return L10n(lang: l).pick("개념 연출 · 먼 미래의 지구", "Conceptual · Deep Future Earth", "概念演出・遠い未来の地球")
        case .redGiantMerger:
            return L10n(lang: l).pick("개념 연출 · 태양 적색거성 & 은하 병합", "Conceptual · Red Giant & Merger", "概念演出・赤色巨星と銀河合体")
        }
    }
}

/// Continuous dual-phase blending descriptor so every geological & cosmic map transition
/// begins anticipating smoothly before boundaries with zero abrupt pops.
struct CosmicPhaseBlend {
    var moodA: CosmicVisualMood
    var moodB: CosmicVisualMood
    var moodBlend: Float       // 0.0 = 100% moodA, 1.0 = 100% moodB
    var snowWeight: Float      // 0.0..1.0 polar-to-equator Snowball Earth glaciation overlay
    var verifiedWeight: Float  // 0.0..1.0 smooth PALEOMAP verified plate / coastline / capital weight
}

enum CosmicCatalog {
    static let minGa: Double = -13.8
    static let maxGa: Double = 5.0
    static let spanGa: Double = 18.8

    static func mood(at ga: Double) -> CosmicVisualMood {
        if ga >= -0.32 && ga <= 0.0005 { return .verifiedPlate }
        if ga < -4.56 { return .preEarthCosmic }
        if ga < -4.00 { return .hadeanMagma }
        if ga < -2.50 { return .archeanOcean }
        if (ga >= -2.45 && ga <= -2.20) || (ga >= -0.73 && ga <= -0.63) { return .snowballEarth }
        if ga < -1.60 { return .goeBif }
        if ga < -0.32 { return .proterozoic }
        if ga < 2.20 { return .futureWarming }
        return .redGiantMerger
    }

    private static func smoothD(_ e0: Double, _ e1: Double, _ x: Double) -> Float {
        let t = max(0.0, min(1.0, (x - e0) / max(1e-6, e1 - e0)))
        return Float(t * t * (3.0 - 2.0 * t))
    }

    /// Computes C1-continuous anticipation phase weights across the entire 18.8 Ga timeline
    /// (-13.80 Ga Big Bang -> Hadean -> Archean -> GOE/BIF -> Snowball -> Proterozoic -> Pangaea 320 Ma -> Present -> Future -> Red Giant).
    static func phaseBlend(at ga: Double) -> CosmicPhaseBlend {
        // Independent polar-to-equator Snowball Earth glaciation envelopes (Huronian & Cryogenian)
        let snow1 = smoothD(-2.50, -2.37, ga) * (1.0 - smoothD(-2.28, -2.14, ga))
        let snow2 = smoothD(-0.84, -0.71, ga) * (1.0 - smoothD(-0.66, -0.54, ga))
        let snowW = max(snow1, snow2)

        // Smooth verified PALEOMAP readiness (pre-blends over -0.48..-0.320 Ga and exits over +0.0062..+0.44 Ga
        // so +0.0002..+0.0062 Ga showcases full-resolution Near-Future Warming +66m & Ice Age -130m before Supercontinent convergence!)
        let verIn  = smoothD(-0.48, -0.320, ga)
        let verOut = 1.0 - smoothD(0.0062, 0.44, ga)
        let verW   = verIn * verOut

        if ga <= -4.66 {
            return CosmicPhaseBlend(moodA: .preEarthCosmic, moodB: .preEarthCosmic, moodBlend: 0, snowWeight: 0, verifiedWeight: 0)
        } else if ga < -4.46 {
            return CosmicPhaseBlend(moodA: .preEarthCosmic, moodB: .hadeanMagma, moodBlend: smoothD(-4.66, -4.46, ga), snowWeight: 0, verifiedWeight: 0)
        } else if ga <= -4.22 {
            return CosmicPhaseBlend(moodA: .hadeanMagma, moodB: .hadeanMagma, moodBlend: 0, snowWeight: 0, verifiedWeight: 0)
        } else if ga < -3.82 {
            return CosmicPhaseBlend(moodA: .hadeanMagma, moodB: .archeanOcean, moodBlend: smoothD(-4.22, -3.82, ga), snowWeight: 0, verifiedWeight: 0)
        } else if ga <= -2.85 {
            return CosmicPhaseBlend(moodA: .archeanOcean, moodB: .archeanOcean, moodBlend: 0, snowWeight: 0, verifiedWeight: 0)
        } else if ga < -2.50 {
            return CosmicPhaseBlend(moodA: .archeanOcean, moodB: .goeBif, moodBlend: smoothD(-2.85, -2.50, ga), snowWeight: 0, verifiedWeight: 0)
        } else if ga <= -1.88 {
            return CosmicPhaseBlend(moodA: .goeBif, moodB: .goeBif, moodBlend: 0, snowWeight: snowW, verifiedWeight: 0)
        } else if ga < -1.44 {
            return CosmicPhaseBlend(moodA: .goeBif, moodB: .proterozoic, moodBlend: smoothD(-1.88, -1.44, ga), snowWeight: 0, verifiedWeight: 0)
        } else if ga <= -0.48 {
            return CosmicPhaseBlend(moodA: .proterozoic, moodB: .proterozoic, moodBlend: 0, snowWeight: snowW, verifiedWeight: 0)
        } else if ga < -0.320 {
            let b = smoothD(-0.48, -0.320, ga)
            return CosmicPhaseBlend(moodA: .proterozoic, moodB: .verifiedPlate, moodBlend: b, snowWeight: 0, verifiedWeight: b)
        } else if ga <= 0.0062 {
            return CosmicPhaseBlend(moodA: .verifiedPlate, moodB: .verifiedPlate, moodBlend: 0, snowWeight: 0, verifiedWeight: 1.0)
        } else if ga < 0.44 {
            let b = smoothD(0.0062, 0.44, ga)
            return CosmicPhaseBlend(moodA: .verifiedPlate, moodB: .futureWarming, moodBlend: b, snowWeight: 0, verifiedWeight: verW)
        } else if ga <= 1.60 {
            return CosmicPhaseBlend(moodA: .futureWarming, moodB: .futureWarming, moodBlend: 0, snowWeight: 0, verifiedWeight: 0)
        } else if ga < 2.65 {
            return CosmicPhaseBlend(moodA: .futureWarming, moodB: .redGiantMerger, moodBlend: smoothD(1.60, 2.65, ga), snowWeight: 0, verifiedWeight: 0)
        } else {
            return CosmicPhaseBlend(moodA: .redGiantMerger, moodB: .redGiantMerger, moodBlend: 0, snowWeight: 0, verifiedWeight: 0)
        }
    }

    /// Continuous Near-Future Climate GPU Morph Envelope (+0.0003 .. +0.0062 Ga) during unified playback/scrubbing:
    /// +0.0003..+0.0029 Ga: Global Warming (+1 m -> +12 m -> +66 m Ice-Free Earth)
    /// +0.0031..+0.0061 Ga: Future Milankovitch Ice Age (-45 m -> -130 m Glacial Maximum -> melt into Deep Future)
    static func futurePlaybackClimateParams(at ga: Double) -> SIMD4<Float> {
        guard ga > 0.00025 && ga < 0.0063 else { return .zero }
        if ga < 0.0031 {
            let rise = smoothD(0.0003, 0.0020, ga)
            let fall = 1.0 - smoothD(0.00255, 0.00308, ga)
            let w = rise * fall
            return SIMD4<Float>(w, w, 0.0, smoothD(0.00025, 0.0006, ga) * fall)
        } else {
            let rise = smoothD(0.00315, 0.0046, ga)
            let fall = 1.0 - smoothD(0.00525, 0.00615, ga)
            let ice = rise * fall
            return SIMD4<Float>(-ice, 0.0, ice, smoothD(0.0031, 0.00345, ga) * fall)
        }
    }

    /// Live scientific stage metadata for continuous Future Playback (+0.0003 .. +5.00 Ga)
    static func futureStageInfo(at ga: Double, lang: AppLang) -> (badge: String, title: String, subtitle: String, hex: UInt32)? {
        guard ga > 0.00025 else { return nil }
        let l = L10n(lang: lang)
        if ga < 0.0031 {
            let p = futurePlaybackClimateParams(at: ga)
            let slm = Int((p.x * 66.0).rounded())
            return (
                badge: l.pick("미래 지형 변화 · 지구온난화 해빙", "Near Future · Global Warming Melt", "近未来・温暖化融解"),
                title: l.pick("온난화 해빙기 (+\(slm) m)", "Ice-Free Warming (+\(slm) m)", "温暖化融解期 (+\(slm) m)"),
                subtitle: l.pick("그린란드·남극 빙상 융해 → 플로리다·네덜란드·방글라데시·서해안 저지대 침수",
                                 "Greenland & Antarctic melt floods Florida, Netherlands, Bangladesh & coastal deltas",
                                 "グリーンランド・南極氷床が融解し、世界各地の沿岸低地が浸水"),
                hex: 0xEF4444
            )
        } else if ga < 0.0062 {
            let p = futurePlaybackClimateParams(at: ga)
            let slm = Int((p.x * 130.0).rounded())
            return (
                badge: l.pick("미래 지형 변화 · 밀란코비치 빙하기", "Near Future · Milankovitch Ice Age", "近未来・ミランコビッチ氷河期"),
                title: l.pick("차기 극대 빙하기 (\(slm) m)", "Next Glacial Maximum (\(slm) m)", "次期極大氷河期 (\(slm) m)"),
                subtitle: l.pick("서해·도거랜드·베링 육교 노출 · 북미 로렌타이드 & 북유럽 페노스칸디아 빙상 피복",
                                 "Yellow Sea, Doggerland & Beringia emerge; Laurentide & Fennoscandian ice sheets expand",
                                 "黄海・ドッガーランド・ベーリング陸橋が露出し、北米・北欧に巨大氷床"),
                hex: 0x60A5FA
            )
        } else if ga < 0.78 {
            return (
                badge: l.pick("먼 미래 · 대륙 재합체 (+2.5~5억 년)", "Deep Future · Final Supercontinent", "遠い未来・最終超大陸"),
                title: l.pick("마지막 초대륙 · 판구조 둔화", "Final Supercontinent (Pangaea Proxima)", "最後の超大陸・プレート減速"),
                subtitle: l.pick("대서양이 닫히며 모든 대륙이 하나의 건조한 초대륙으로 재결합하고 판구조 운동이 서서히 멈춤",
                                 "Oceans close as continents fuse into a single arid supercontinent while mantle cooling slows tectonics",
                                 "大西洋が閉じ全大陸が最後の超大陸へ再結合し、プレート運動が減速"),
                hex: 0xF59E0B
            )
        } else if ga < 1.85 {
            return (
                badge: l.pick("생물권 종말 · 태양 광도 +10% (+10억 년)", "End of Biosphere · +10% Brighter Sun", "生物圏の終焉・太陽光度+10%"),
                title: l.pick("해양 증발 & 생명체 절멸", "Moist Greenhouse & Ocean Loss", "海洋蒸発と生命の絶滅"),
                subtitle: l.pick("태양 광도 증가로 습윤 온실 폭주가 일어나 바다가 우주로 증발하고 다세포 생명이 종말을 맞음",
                                 "Rising solar luminosity triggers moist-greenhouse ocean evaporation, ending complex life on Earth",
                                 "太陽光度増大で湿潤温室暴走が起き、海が蒸発して複雑な生命が終焉"),
                hex: 0xEA580C
            )
        } else if ga < 3.45 {
            return (
                badge: l.pick("태양 적색거성화 · 은하 병합 개시", "Red Giant Phase · Milkomeda Merger", "赤色巨星化・銀河合体開始"),
                title: l.pick("작열하는 사막 지구 & 은하 충돌", "Scorched Planet & Galactic Merger", "灼熱の砂漠地球と銀河合体"),
                subtitle: l.pick("바다가 완전히 증발한 적갈색 지각 위 하늘에서 우리은하와 안드로메다은하의 충돌이 진행됨",
                                 "Across a parched crimson crust, the Sun swells as the Milky Way and Andromeda collide overhead",
                                 "海が消えた赤褐色の地殻の上空で、天の川銀河とアンドロメダ銀河が衝突"),
                hex: 0xF97316
            )
        } else {
            return (
                badge: l.pick("지구 종말 · +50억 년 (태양 적색거성)", "End of Earth · +5.0 Ga Red Giant", "地球の終焉・+50億年 赤色巨星"),
                title: l.pick("적색거성 팽창 & 지구 지각 재용융", "Red Giant Engulfment & Magma Remelt", "赤色巨星膨張と地殻再溶融"),
                subtitle: l.pick("거대하게 팽창한 적색거성 태양 아래 지구 대기가 벗겨지고 암석 지각이 다시 용암 바다로 녹아내림",
                                 "Beneath the swollen Red Giant Sun, Earth’s atmosphere strips away and crust remelts into magma",
                                 "膨張した赤色巨星の太陽のもと、大気が剥ぎ取られ地殻が再びマグマの海へ"),
                hex: 0xDC2626
            )
        }
    }

    /// Bimodal Banded Iron Formation (BIF) curve matching the PDF (-2.5 Ga primary peak, -1.8 Ga secondary peak)
    static func bifIntensity(at ga: Double) -> Double {
        let p1 = exp(-pow((ga - (-2.50)) / 0.24, 2.0)) * 1.00
        let p2 = exp(-pow((ga - (-1.82)) / 0.22, 2.0)) * 0.42
        return min(1.0, p1 + p2)
    }

    static func formatCosmicTime(_ ga: Double, lang: AppLang) -> String {
        if abs(ga) < 0.00025 {
            return L10n(lang: lang).pick("현재", "Present", "現在")
        }
        // Within 0..320 Ma -> reuse exact Ma formatting
        if ga >= -0.3205 && ga < 0 {
            return L10n(lang: lang).ageText(-ga * 1000.0)
        }
        if ga < 0 {
            let absGa = -ga
            if absGa >= 1.0 {
                switch lang {
                case .ko: return String(format: "%.2f억 년 전", absGa * 10.0)
                    .replacingOccurrences(of: ".00억", with: "억")
                case .en: return String(format: "%.2f billion years ago", absGa)
                case .ja: return String(format: "%.2f億年前", absGa * 10.0)
                    .replacingOccurrences(of: ".00億", with: "億")
                }
            } else {
                let ma = absGa * 1000.0
                return L10n(lang: lang).ageText(ma)
            }
        } else {
            // Near-Future Anthropocene & Milankovitch Climate Epoch (+0.00025 .. +0.0062 Ga)
            if ga < 0.0031 {
                return L10n(lang: lang).pick("가까운 미래 · 온난화 (+수천 년)", "Near Future · Warming (+kyr)", "近未来・温暖化（+数千年）")
            } else if ga < 0.0062 {
                return L10n(lang: lang).pick("미래 빙하기 (+10만 년)", "Future Ice Age (+100 kyr)", "未来氷河期（+10万年）")
            }
            // Deep Future (+0.0062 .. +5.00 Ga)
            if ga >= 1.0 {
                switch lang {
                case .ko: return String(format: "%.1f억 년 후 (미래)", ga * 10.0).replacingOccurrences(of: ".0억", with: "억")
                case .en: return String(format: "+%.2f billion years (Future)", ga)
                case .ja: return String(format: "%.1f億年後（未来）", ga * 10.0).replacingOccurrences(of: ".0億", with: "億")
                }
            } else {
                let ma = max(1, Int((ga * 1000.0).rounded()))
                switch lang {
                case .ko: return "\(ma)백만 년 후 (미래)"
                case .en: return "+\(ma) million years (Future)"
                case .ja: return "\(ma)百万年後（未来）"
                }
            }
        }
    }

    static func shortGaTag(_ ga: Double) -> String {
        if abs(ga) < 0.0005 { return "0" }
        if ga > 0 { return String(format: "+%.2f Ga", ga) }
        if ga > -1.0 { return String(format: "%.0f Ma", -ga * 1000.0) }
        return String(format: "%.2f Ga", ga)
    }

    // MARK: - All Milestones from the User's PDF
    static let milestones: [CosmicMilestone] = [
        CosmicMilestone(id: "bigbang", ga: -13.80, tier: 1,
            titleKo: "우주의 탄생 (빅뱅)", titleEn: "Birth of the Universe", titleJa: "宇宙の誕生（ビッグバン）",
            detailKo: "약 138억 년 전(-13,800,000,000년) 빅뱅으로 시공간과 수소·헬륨이 탄생했습니다.",
            detailEn: "13.8 billion years ago, the Big Bang gave birth to spacetime, hydrogen, and helium.",
            detailJa: "約138億年前、ビッグバンにより時空と水素・ヘリウムが誕生しました。",
            accentHex: 0x38BDF8),
        CosmicMilestone(id: "supernova", ga: -5.00, tier: 1,
            titleKo: "태양계의 씨앗이 된 초신성", titleEn: "Supernova Seeding Solar System", titleJa: "太陽系誕生の種となった超新星",
            detailKo: "인근 초신성 폭발이 중원소를 뿌리고 분자운을 압축해 태양계 형성의 방아쇠를 당겼습니다.",
            detailEn: "A nearby supernova enriched the molecular cloud with heavy elements and triggered its collapse.",
            detailJa: "近傍の超新星爆発が重元素を供給し、分子雲の収縮を促して太陽系形成の引き金となりました。",
            accentHex: 0xF59E0B),
        CosmicMilestone(id: "sun", ga: -4.60, tier: 1,
            titleKo: "태양과 태양계 형성", titleEn: "Formation of Sun & Solar System", titleJa: "太陽と太陽系の形成",
            detailKo: "약 46억 년 전 원시 태양과 행성계 원반이 응축되었습니다.",
            detailEn: "Around 4.6 Ga, the protosun and protoplanetary disk condensed.",
            detailJa: "約46億年前、原始太陽と原始惑星系円盤が形成されました。",
            accentHex: 0xFBBF24),
        CosmicMilestone(id: "earth", ga: -4.56, tier: 2,
            titleKo: "지구의 탄생 (45.6억 년 전)", titleEn: "Birth of Earth (4.56 Ga)", titleJa: "地球の誕生（45.6億年前）",
            detailKo: "미행성체 충돌과 강착으로 원시 지구(4,560,000,000년 전)가 형성되며 명왕누대가 시작되었습니다.",
            detailEn: "Proto-Earth accreted at 4.56 Ga, inaugurating the Hadean Eon.",
            detailJa: "微惑星の衝突合体により約45.6億年前に原始地球が誕生し、冥王代が始まりました。",
            accentHex: 0xAE027E),
        CosmicMilestone(id: "moon", ga: -4.55, tier: 2,
            titleKo: "달 형성 (4.55 Ga)", titleEn: "Formation of the Moon (4.55 Ga)", titleJa: "月の形成（4.55 Ga）",
            detailKo: "화성 크기 천체(테이아)와의 거대 충돌로 달이 형성되어 지구 자전축을 안정시켰습니다.",
            detailEn: "Giant impact with Mars-sized Theia formed the Moon, stabilizing Earth’s axial tilt.",
            detailJa: "火星サイズの天体テイアとの巨大衝突で月が形成され、地球の自転軸が安定しました。",
            accentHex: 0xCBD5E1),
        CosmicMilestone(id: "solar_pos", ga: -4.48, tier: 2,
            titleKo: "태양계 위치 정립 (4.48 Ga)", titleEn: "Solar System Orbital Settling (4.48 Ga)", titleJa: "太陽系の軌道配置（4.48 Ga）",
            detailKo: "초기 태양계 거대 행성들의 궤도 배치와 내행성 지대의 안정화가 진행되었습니다.",
            detailEn: "Early planetary orbital architecture settled across the inner Solar System.",
            detailJa: "初期太陽系の惑星軌道配置と地球軌道帯の安定化が進みました。",
            accentHex: 0xC084FC),
        CosmicMilestone(id: "abel", ga: -4.28, tier: 2,
            titleKo: "ABEL 생명 원소 도래기 (4.37~4.20 Ga)", titleEn: "ABEL Era: Advent of Bio-Elements (4.37–4.20 Ga)", titleJa: "ABEL 生命元素到来期（4.37〜4.20 Ga）",
            detailKo: "후기 운석 폭격(ABEL 모델)으로 물·탄소·질소 등 생명 필수 원소가 지구 표면에 공급되어 원시 해양과 생명의 토대가 마련되었습니다.",
            detailEn: "The ABEL (Advent of Bio-Elements) bombardment delivered water, carbon, and volatile nutrients essential for life.",
            detailJa: "ABELモデルにおける後期重爆撃により、水・炭素・窒素などの生命必須元素が地球表層へ供給されました。",
            accentHex: 0xEC4899),
        CosmicMilestone(id: "early_life", ga: -3.85, tier: 2,
            titleKo: "생명의 최초 흔적", titleEn: "Earliest Signs of Life", titleJa: "生命の最古の痕跡",
            detailKo: "시생누대 초기 심해 열수구와 원시 바다에서 최초의 미생물 대사 흔적이 나타났습니다.",
            detailEn: "Earliest isotopic and microbial signatures of life appear in Archean oceans.",
            detailJa: "太古代初期の原始海洋に最古の微生物生命の痕跡が現れます。",
            accentHex: 0xF0047F),
        CosmicMilestone(id: "first_reefs", ga: -3.40, tier: 2,
            titleKo: "최초의 암초 (스트로마톨라이트)", titleEn: "First Reefs (Stromatolites)", titleJa: "最古の礁（ストロマトライト）",
            detailKo: "광합성 남세균 군집이 얕은 바다에 층상 스트로마톨라이트 암초를 쌓기 시작했습니다.",
            detailEn: "Photosynthetic microbial mats built Earth’s earliest stromatolite reefs.",
            detailJa: "光合成を行うシアノバクテリアが浅海に最古のストロマトライト礁を築きました。",
            accentHex: 0x14B8A6),
        CosmicMilestone(id: "goe", ga: -2.45, tier: 3,
            titleKo: "대산화 사건 · 1차 눈덩이 지구 · BIF 정점", titleEn: "Great Oxidation Event · 1st Snowball Earth · BIF Peak", titleJa: "大酸化イベント・第1次スノーボールアース・BIF最盛期",
            detailKo: "산소 축적으로 바닷속 철이 대량 침전되어 호상철광층(BIF)이 절정에 달했고, 메탄 온실효과 붕괴로 휴로니안 1차 눈덩이 지구 빙하기가 찾아왔습니다.",
            detailEn: "Rising oxygen precipitated vast Banded Iron Formations (BIF) and triggered the Huronian 1st Snowball Earth glaciation.",
            detailJa: "酸素の急増で海洋鉄が縞状鉄鉱層（BIF）として大量沈殿し、メタン減少により第1次スノーボールアースが発生しました。",
            accentHex: 0xEF4444),
        CosmicMilestone(id: "ozone", ga: -2.40, tier: 3,
            titleKo: "오존층 형성 (24억 년 전)", titleEn: "Ozone Layer Formation (2.4 Ga)", titleJa: "オゾン層形成（24億年前）",
            detailKo: "대기 중 유리 산소 증가로 성층권 오존층이 형성되기 시작해 유해 자외선을 차단했습니다.",
            detailEn: "Accumulating atmospheric oxygen began forming the stratospheric ozone shield against UV radiation.",
            detailJa: "大気中の遊離酸素の増加により成層圏オゾン層が形成され始め、有害な紫外線を遮断しました。",
            accentHex: 0x38BDF8),
        CosmicMilestone(id: "korea_gneiss", ga: -2.35, tier: 3,
            titleKo: "한반도 기반암 편마암 · 대륙의 성장 (25~22억 년 전)", titleEn: "Korean Peninsula Basement Gneiss & Crustal Growth (2.5–2.2 Ga)", titleJa: "韓半島基盤岩片麻岩・大陸地殻の成長（25〜22億年前）",
            detailKo: "경기육괴·영남육괴 등 한반도의 가장 오래된 선캄브리아기 변성 기반암(편마암)이 형성되고 전 지구적 대륙 지각이 급격히 성장했습니다.",
            detailEn: "Ancient Paleoproterozoic basement gneisses of the Korean Peninsula formed during major global continental crustal growth.",
            detailJa: "京畿陸塊・嶺南陸塊など韓半島最古の原生代片麻岩基盤が形成され、地球規模で大陸地殻が急成長しました。",
            accentHex: 0xD97706),
        CosmicMilestone(id: "multicellular", ga: -1.80, tier: 3,
            titleKo: "최초의 다세포 생물 & 2차 BIF", titleEn: "Earliest Multicellular Life & 2nd BIF", titleJa: "最古の多細胞生物と第2次BIF",
            detailKo: "고원생대 말 진핵 다세포 생물(그리파니아 등)이 등장하고 18억 년 전 무렵 두 번째 호상철광층(BIF) 정점이 나타납니다.",
            detailEn: "Early eukaryotic multicellular organisms emerged alongside a secondary Banded Iron Formation pulse around 1.8 Ga.",
            detailJa: "古原生代末に初期の真核多細胞生物が登場し、約18億年前にBIFの第2ピークが見られます。",
            accentHex: 0xF97316),
        CosmicMilestone(id: "algae_fungi", ga: -1.10, tier: 3,
            titleKo: "조류와 균류의 다양화 (로디니아)", titleEn: "Algae & Fungi Diversify (Rodinia)", titleJa: "藻類と菌類の多様化（ロディニア）",
            detailKo: "초대륙 로디니아가 모이는 시기, 유성생식 조류와 균류가 다양화되었습니다.",
            detailEn: "As supercontinent Rodinia assembled, sexually reproducing algae and early fungi diversified.",
            detailJa: "超大陸ロディニアが形成される時代、有性生殖を行う藻類や菌類が多様化しました。",
            accentHex: 0x84CC16),
        CosmicMilestone(id: "snowball2", ga: -0.70, tier: 3,
            titleKo: "로디니아 분열 · 2차 눈덩이 지구", titleEn: "Breakup of Rodinia · 2nd Snowball Earth", titleJa: "ロディニア分裂・第2次スノーボールアース",
            detailKo: "초대륙 로디니아가 갈라지며 크리오게니아기(Cryogenian) 전 지구적 2차 눈덩이 지구 빙하기가 찾아왔습니다.",
            detailEn: "Rodinia rifted apart during the Cryogenian, plunging Earth into the 2nd Snowball Earth glaciations.",
            detailJa: "超大陸ロディニアの分裂に伴い、クライオジェニアン紀の第2次スノーボールアースが地球を覆いました。",
            accentHex: 0x60A5FA),
        CosmicMilestone(id: "ediacaran", ga: -0.58, tier: 3,
            titleKo: "에디아카라 생물군", titleEn: "Ediacaran Biota", titleJa: "エディアカラ生物群",
            detailKo: "빙하기 직후 디킨소니아·카르니아 같은 최초의 대형 연체 다세포 동물군이 출현했습니다.",
            detailEn: "Following Snowball Earth thaw, the first large soft-bodied animals (Dickinsonia, Charnia) flourished.",
            detailJa: "氷河期終結後、ディッキンソニアやチャルニアなど最古の大型軟体動物群が出現しました。",
            accentHex: 0xF59E0B),
        CosmicMilestone(id: "cambrian", ga: -0.54, tier: 4,
            titleKo: "캄브리아기 대폭발 (5.4억 년 전)", titleEn: "Cambrian Explosion (540 Ma)", titleJa: "カンブリア爆発（5.4億年前）",
            detailKo: "현생누대의 개막과 함께 삼엽충·아노말로카리스 등 현생 동물문의 거의 모든 체제가 폭발적으로 분화했습니다.",
            detailEn: "Opening the Phanerozoic, almost all modern animal phyla rapidly diversified in ancient seas.",
            detailJa: "顕生代の幕開けとともに、三葉虫やアノマロカリスなど現代に繋がる動物門が一気に分化しました。",
            accentHex: 0x7FA056),
        CosmicMilestone(id: "land_plants", ga: -0.44, tier: 4,
            titleKo: "육상 식물의 출현", titleEn: "Earlier Plants on Land", titleJa: "陸上植物の出現",
            detailKo: "오르도비스기–실루리아기 무렵 녹조류에서 진화한 최초의 관다발 식물(쿡소니아 등)이 대륙을 푸르게 덮기 시작했습니다.",
            detailEn: "Early vascular plants colonized barren continents, transforming soils and atmospheric oxygen.",
            detailJa: "オルドビス紀〜シルル紀に初期の陸上植物が大陸へ進出し、大気と土壌を一変させました。",
            accentHex: 0x22C55E),
        CosmicMilestone(id: "pangaea_form", ga: -0.32, tier: 4,
            titleKo: "판게아 형성 (3.2억 년 전 · 복원 시작)", titleEn: "Pangaea Assembles (320 Ma · Model Start)", titleJa: "パンゲア形成（3.2億年前・復元開始）",
            detailKo: "곤드와나와 로라시아가 충돌해 초대륙 판게아가 완성됩니다. 여기서부터 PALEOMAP 검증 격자 대륙 이동이 재생됩니다.",
            detailEn: "Gondwana and Laurasia collide into Pangaea—starting point of the verified PALEOMAP grid animation.",
            detailJa: "ゴンドワナとローラシアが衝突しパンゲアが形成。ここから検証済みプレート復元アニメーションが始まります。",
            accentHex: 0x67A599),
        CosmicMilestone(id: "permian_ext", ga: -0.252, tier: 4,
            titleKo: "페름기 말 대멸종 (2.52억 년 전)", titleEn: "End-Permian Mass Extinction (252 Ma)", titleJa: "ペルム紀末の大量絶滅（2.52億年前）",
            detailKo: "시베리아 트랩 화산 분출로 해양 생물의 90% 이상이 사라진 지구 역사상 최대의 대멸종 사건입니다.",
            detailEn: "Siberian Traps volcanism drove Earth’s largest mass extinction, wiping out >90% of marine species.",
            detailJa: "シベリアトラップの大噴火により海洋生物の9割以上が絶滅した地球史上最大の大量絶滅です。",
            accentHex: 0xF04028),
        CosmicMilestone(id: "kpg_ext", ga: -0.066, tier: 4,
            titleKo: "백악기 말 대멸종 · 신생대 개막 (66 Ma)", titleEn: "End-Cretaceous Extinction · Cenozoic (66 Ma)", titleJa: "白亜紀末の大量絶滅・新生代開始（66 Ma）",
            detailKo: "칙술루브 소행성 충돌로 비조류 공룡이 멸종하고 포유류의 신생대가 열렸습니다.",
            detailEn: "The Chicxulub asteroid impact ended non-avian dinosaurs, opening the Cenozoic age of mammals.",
            detailJa: "チクシュルーブ小惑星衝突により非鳥類恐竜が絶滅し、哺乳類の新生代が始まりました。",
            accentHex: 0xFD9A52),
        CosmicMilestone(id: "quaternary", ga: -0.00258, tier: 4,
            titleKo: "제4기 빙하기 · 인류 시대 (2.58 Ma)", titleEn: "Quaternary Ice Ages & Humanity (2.58 Ma)", titleJa: "第四紀氷河時代と人類（2.58 Ma）",
            detailKo: "파나마 지협 완성 이후 플라이스토세 빙하기–간빙기 순환과 현생 인류의 확산이 이어졌습니다.",
            detailEn: "Pleistocene glacial cycles and the rise of Homo sapiens lead into the Holocene.",
            detailJa: "パナマ地峡の完成後、更新世の氷期・間氷期サイクルと現生人類の拡散が進みました。",
            accentHex: 0xF9F97F),
        CosmicMilestone(id: "present", ga: 0.0, tier: 4,
            titleKo: "현재 (홀로세)", titleEn: "Present Day (Holocene)", titleJa: "現在（完新世）",
            detailKo: "오늘날의 7대륙 배치와 197개국, 풍부한 생물권이 숨 쉬는 현재입니다.",
            detailEn: "Today’s continental arrangement, 197 nations, and living biosphere.",
            detailJa: "現在の大陸配置と197か国、豊かな生物圏が広がる現代です。",
            accentHex: 0xC2185B),
        CosmicMilestone(id: "final_super", ga: 0.50, tier: 5,
            titleKo: "마지막 초대륙 · 판구조 운동 종료", titleEn: "Final Supercontinent · Plate Tectonics Stops", titleJa: "最後の超大陸・プレートテクトニクス停止",
            detailKo: "약 2.5~10억 년 후 대륙이 다시 하나의 마지막 초대륙으로 모이고, 지구 내부 냉각으로 판구조 운동이 서서히 멈춥니다.",
            detailEn: "Continents reassemble into a final supercontinent before mantle cooling gradually halts plate tectonics.",
            detailJa: "約2.5〜10億年後、大陸が最後の超大陸へ再集合し、内部冷却によりプレート運動が停止へ向かいます。",
            accentHex: 0xF59E0B),
        CosmicMilestone(id: "life_extinct", ga: 1.10, tier: 5,
            titleKo: "지구 생명체의 절멸 (+10억 년 후)", titleEn: "Extinctions of Life on Earth (+1 Ga)", titleJa: "地球生命の絶滅（+10億年後）",
            detailKo: "태양 광도가 약 10% 밝아지며 온실 폭주와 해양 증발이 시작되어 다세포 생명이 사라집니다.",
            detailEn: "A ~10% brighter Sun triggers moist-greenhouse ocean loss, ending complex life on Earth.",
            detailJa: "太陽の光度が約10%増大して海洋蒸発が始まり、地球上の複雑な生命が途絶えます。",
            accentHex: 0xEA580C),
        CosmicMilestone(id: "red_giant", ga: 5.00, tier: 5,
            titleKo: "태양 적색거성 & 우리은하–안드로메다 병합 (+50억 년)", titleEn: "Sun Red Giant & Milky Way–Andromeda Merger (+5 Ga)", titleJa: "太陽の赤色巨星化・天の川とアンドロメダ合体（+50億年）",
            detailKo: "약 50억 년 후 태양은 거대한 적색거성으로 팽창하고, 우리은하와 안드로메다은하가 충돌·병합해 새로운 타원은하를 이룹니다.",
            detailEn: "In ~5 billion years, the Sun expands into a Red Giant while the Milky Way and Andromeda merge.",
            detailJa: "約50億年後、太陽は赤色巨星へと膨張し、天の川銀河とアンドロメダ銀河が衝突・合体します。",
            accentHex: 0xDC2626),
    ]

    // MARK: - Sub-Period Cascades from the PDF
    static let proterozoicPeriods: [SubPeriodSpan] = [
        // Paleoproterozoic (-2.5 .. -1.6)
        SubPeriodSpan(id: "sid", startGa: -2.50, endGa: -2.30, shortKo: "시데", fullKo: "시데리아기", fullEn: "Siderian", shortEn: "Sid", fullJa: "シデリアン", shortJa: "シデ", hex: 0xF74F7C, darkText: false),
        SubPeriodSpan(id: "rhy", startGa: -2.30, endGa: -2.05, shortKo: "리아", fullKo: "리아시아기", fullEn: "Rhyacian", shortEn: "Rhy", fullJa: "リアキアン", shortJa: "リア", hex: 0xF75B89, darkText: false),
        SubPeriodSpan(id: "oro", startGa: -2.05, endGa: -1.80, shortKo: "오로", fullKo: "오로시리아기", fullEn: "Orosirian", shortEn: "Oro", fullJa: "オロシリアン", shortJa: "オロ", hex: 0xF76898, darkText: false),
        SubPeriodSpan(id: "sta", startGa: -1.80, endGa: -1.60, shortKo: "스타", fullKo: "스타테리아기", fullEn: "Statherian", shortEn: "Sta", fullJa: "スタテリアン", shortJa: "スタ", hex: 0xF875A7, darkText: false),
        // Mesoproterozoic (-1.6 .. -1.0)
        SubPeriodSpan(id: "cal", startGa: -1.60, endGa: -1.40, shortKo: "칼리", fullKo: "칼리미아기", fullEn: "Calymmian", shortEn: "Cal", fullJa: "カリミアン", shortJa: "カリ", hex: 0xFDC07A, darkText: true),
        SubPeriodSpan(id: "ect", startGa: -1.40, endGa: -1.20, shortKo: "엑타", fullKo: "엑타시아기", fullEn: "Ectasian", shortEn: "Ect", fullJa: "エクタシアン", shortJa: "エク", hex: 0xFDCC8A, darkText: true),
        SubPeriodSpan(id: "ste", startGa: -1.20, endGa: -1.00, shortKo: "스테", fullKo: "스테니아기", fullEn: "Stenian", shortEn: "Ste", fullJa: "ステニアン", shortJa: "ステ", hex: 0xFED99A, darkText: true),
        // Neoproterozoic (-1.0 .. -0.5388)
        SubPeriodSpan(id: "ton", startGa: -1.00, endGa: -0.72, shortKo: "토니", fullKo: "토니아기", fullEn: "Tonian", shortEn: "Ton", fullJa: "トニアン", shortJa: "トニ", hex: 0xFEBF4E, darkText: true),
        SubPeriodSpan(id: "cry", startGa: -0.72, endGa: -0.635, shortKo: "크리", fullKo: "크리오게니아기", fullEn: "Cryogenian", shortEn: "Cry", fullJa: "クライオジェニアン", shortJa: "氷", hex: 0xFECC5C, darkText: true),
        SubPeriodSpan(id: "edi", startGa: -0.635, endGa: -0.5388, shortKo: "에디", fullKo: "에디아카라기", fullEn: "Ediacaran", shortEn: "Edi", fullJa: "エディアカラン", shortJa: "エデ", hex: 0xFED96A, darkText: true),
    ]

    static let phanerozoicPeriods: [SubPeriodSpan] = [
        SubPeriodSpan(id: "cam", startGa: -0.5388, endGa: -0.4854, shortKo: "캄", fullKo: "캄브리아기", fullEn: "Cambrian", shortEn: "Cm", fullJa: "カンブリア紀", shortJa: "カ", hex: 0x7FA056, darkText: true),
        SubPeriodSpan(id: "ord", startGa: -0.4854, endGa: -0.4438, shortKo: "오", fullKo: "오르도비스기", fullEn: "Ordovician", shortEn: "O", fullJa: "オルドビス紀", shortJa: "オ", hex: 0x009270, darkText: false),
        SubPeriodSpan(id: "sil", startGa: -0.4438, endGa: -0.4192, shortKo: "실", fullKo: "실루리아기", fullEn: "Silurian", shortEn: "S", fullJa: "シルル紀", shortJa: "シ", hex: 0xB3E1B6, darkText: true),
        SubPeriodSpan(id: "dev", startGa: -0.4192, endGa: -0.3589, shortKo: "데", fullKo: "데본기", fullEn: "Devonian", shortEn: "D", fullJa: "デボン紀", shortJa: "デ", hex: 0xCB8C37, darkText: true),
        SubPeriodSpan(id: "car", startGa: -0.3589, endGa: -0.2989, shortKo: "석", fullKo: "석탄기", fullEn: "Carboniferous", shortEn: "C", fullJa: "石炭紀", shortJa: "石", hex: 0x67A599, darkText: true),
        SubPeriodSpan(id: "per", startGa: -0.2989, endGa: -0.2519, shortKo: "페", fullKo: "페름기", fullEn: "Permian", shortEn: "P", fullJa: "ペルム紀", shortJa: "ペ", hex: 0xF04028, darkText: true),
        SubPeriodSpan(id: "tri", startGa: -0.2519, endGa: -0.2014, shortKo: "트", fullKo: "트라이아스기", fullEn: "Triassic", shortEn: "Tr", fullJa: "三畳紀", shortJa: "三", hex: 0x812B92, darkText: false),
        SubPeriodSpan(id: "jur", startGa: -0.2014, endGa: -0.1450, shortKo: "쥐", fullKo: "쥐라기", fullEn: "Jurassic", shortEn: "J", fullJa: "ジュラ紀", shortJa: "ジ", hex: 0x34B2C9, darkText: true),
        SubPeriodSpan(id: "cre", startGa: -0.1450, endGa: -0.0660, shortKo: "백", fullKo: "백악기", fullEn: "Cretaceous", shortEn: "K", fullJa: "白亜紀", shortJa: "白", hex: 0x7FC64E, darkText: true),
        SubPeriodSpan(id: "pg",  startGa: -0.0660, endGa: -0.02303, shortKo: "고", fullKo: "고제3기", fullEn: "Paleogene", shortEn: "Pg", fullJa: "古第三紀", shortJa: "古", hex: 0xFD9A52, darkText: true),
        SubPeriodSpan(id: "ng",  startGa: -0.02303, endGa: -0.00258, shortKo: "신", fullKo: "신제3기", fullEn: "Neogene", shortEn: "N", fullJa: "新第三紀", shortJa: "新", hex: 0xFFE619, darkText: true),
        SubPeriodSpan(id: "q",   startGa: -0.00258, endGa: 0.0, shortKo: "4", fullKo: "제4기", fullEn: "Quaternary", shortEn: "Q", fullJa: "第四紀", shortJa: "四", hex: 0xF9F97F, darkText: true),
    ]

    static let cenozoicEpochs: [SubPeriodSpan] = [
        SubPeriodSpan(id: "pal", startGa: -0.0660, endGa: -0.0560, shortKo: "팔", fullKo: "팔레오세", fullEn: "Paleocene", shortEn: "Pal", fullJa: "暁新世", shortJa: "暁", hex: 0xFDA75F, darkText: true),
        SubPeriodSpan(id: "eoc", startGa: -0.0560, endGa: -0.0339, shortKo: "에", fullKo: "에오세", fullEn: "Eocene", shortEn: "Eoc", fullJa: "始新世", shortJa: "始", hex: 0xFDB46C, darkText: true),
        SubPeriodSpan(id: "oli", startGa: -0.0339, endGa: -0.02303, shortKo: "오", fullKo: "올리고세", fullEn: "Oligocene", shortEn: "Oli", fullJa: "漸新世", shortJa: "漸", hex: 0xFDC07A, darkText: true),
        SubPeriodSpan(id: "mio", startGa: -0.02303, endGa: -0.00533, shortKo: "마", fullKo: "마이오세", fullEn: "Miocene", shortEn: "Mio", fullJa: "中新世", shortJa: "中", hex: 0xFFFF00, darkText: true),
        SubPeriodSpan(id: "pli", startGa: -0.00533, endGa: -0.00258, shortKo: "플", fullKo: "플라이오세", fullEn: "Pliocene", shortEn: "Pli", fullJa: "鮮新世", shortJa: "鮮", hex: 0xFFFF99, darkText: true),
        SubPeriodSpan(id: "ple", startGa: -0.00258, endGa: -0.0000117, shortKo: "플", fullKo: "플라이스토세", fullEn: "Pleistocene", shortEn: "Ple", fullJa: "更新世", shortJa: "更", hex: 0xFFF2AE, darkText: true),
        SubPeriodSpan(id: "hol", startGa: -0.0000117, endGa: 0.0, shortKo: "홀", fullKo: "홀로세", fullEn: "Holocene", shortEn: "Hol", fullJa: "完新世", shortJa: "完", hex: 0xFEF2E0, darkText: true),
    ]

    // MARK: - 19 Era Fauna & Natural History Encyclopedia Specimens
    static let specimens: [EraSpecimen] = [
        EraSpecimen(id: "cosmic", startGa: -13.80, endGa: -4.56, plateName: "era_cosmic",
            eraKo: "초기 우주 · 태양계 이전", eraEn: "Cosmic Era · Pre-Solar", eraJa: "初期宇宙・太陽系以前",
            primaryKo: "초신성 & 원시 태양계 성운", primaryEn: "Supernova & Solar Nebula", primaryJa: "超新星と原始太陽系星雲",
            scientificName: "Big Bang → Protoplanetary Disk",
            subtitleKo: "지구와 생명의 원소를 빚은 별들의 시대", subtitleEn: "Stellar nucleosynthesis forging Earth’s elements", subtitleJa: "地球と生命の元素を育んだ星々の時代",
            tempC: "3 K – 10⁷ K", o2Pct: "0%", co2Ppm: "—",
            habitatKo: "성간 분자운 · 초기 은하", habitatEn: "Interstellar molecular clouds", habitatJa: "星間分子雲・初期銀河",
            storyKo: "빅뱅(138억 년 전)에서 만들어진 수소와 헬륨이 수많은 세대의 별 내부에서 탄소·산소·철로 융합되었고, 약 50억 년 전 초신성 폭발이 태양계의 씨앗이 되었습니다.",
            storyEn: "Hydrogen and helium from the Big Bang fused into carbon, oxygen, and iron inside generations of stars, until a ~5 Ga supernova seeded our Solar System.",
            storyJa: "ビッグバンで生まれた水素とヘリウムは恒星内部で炭素・酸素・鉄へと合成され、約50億年前の超新星爆発が太陽系誕生の種となりました。",
            companionKo: ["최초의 항성 (Population III)", "우리은하 원반 형성", "원시 태양 성운"],
            companionEn: ["First Stars (Population III)", "Milky Way disk assembly", "Proto-solar nebula"],
            companionJa: ["初代星（種族III）", "天の川銀河円盤形成", "原始太陽系星雲"]),

        EraSpecimen(id: "hadean", startGa: -4.56, endGa: -4.00, plateName: "era_hadean",
            eraKo: "명왕누대 (Hadean)", eraEn: "Hadean Eon", eraJa: "冥王代",
            primaryKo: "원시 지구 · 달 · ABEL 유기 분자", primaryEn: "Proto-Earth · Moon · ABEL Organics", primaryJa: "原始地球・月・ABEL有機分子",
            scientificName: "4.55 Ga Moon · 4.37–4.20 Ga ABEL",
            subtitleKo: "마그마 바다에서 물과 생명 원소가 도래한 시대", subtitleEn: "From magma oceans to water and bio-elements", subtitleJa: "マグマオーシャンから水と生命元素が到来した時代",
            tempC: "80 – 200°C+", o2Pct: "< 0.001%", co2Ppm: "> 100,000",
            habitatKo: "마그마 바다 · 초기 원시 해양", habitatEn: "Magma ocean & nascent primordial seas", habitatJa: "マグマ海・最古の原始海洋",
            storyKo: "45.5억 년 전 거대 충돌로 달이 태어나고, 44.8억 년 전 태양계 궤도가 안정된 뒤 43.7~42억 년 전 ABEL(생명 원소 도래기) 운석 폭격으로 물과 유기 분자가 공급되었습니다.",
            storyEn: "After the Moon-forming impact (4.55 Ga) and orbital settling (4.48 Ga), the ABEL bombardment (4.37–4.20 Ga) supplied oceans and prebiotic ingredients.",
            storyJa: "45.5億年前の巨大衝突で月が誕生し、44.8億年前の軌道安定化を経て、43.7〜42億年前のABEL期に水と生命の材料が供給されました。",
            companionKo: ["거대 충돌 천체 테이아", "지르콘 광물 (44억 년 전)", "심해 열수 분출공"],
            companionEn: ["Theia impactor", "Jack Hills zircons (4.4 Ga)", "Hydrothermal vents"],
            companionJa: ["巨大衝突天体テイア", "ジャックヒルズ・ジルコン（44億年前）", "深海熱水噴出孔"]),

        EraSpecimen(id: "archean", startGa: -4.00, endGa: -2.50, plateName: "era_archean",
            eraKo: "시생누대 (Archean)", eraEn: "Archean Eon", eraJa: "太古代",
            primaryKo: "스트로마톨라이트 & 남세균", primaryEn: "Stromatolites & Cyanobacteria", primaryJa: "ストロマトライトとシアノバクテリア",
            scientificName: "Cyanobacteria (Microbial Reefs)",
            subtitleKo: "최초의 암초를 쌓고 산소 광합성을 시작한 생명", subtitleEn: "Earth’s first reef-builders and oxygen pioneers", subtitleJa: "最古の礁を築き酸素発生型光合成を始めた生命",
            tempC: "30 – 55°C", o2Pct: "< 0.01%", co2Ppm: "~20,000",
            habitatKo: "얕은 원시 해안 · 열수구", habitatEn: "Shallow sunlit coastal seas", habitatJa: "浅い原始沿岸海域・熱水域",
            storyKo: "지구의 첫 생명이 등장하고, 남세균 군집이 탄산염을 겹겹이 쌓아 올린 스트로마톨라이트 암초를 만들며 지구 산소화의 씨앗을 뿌렸습니다.",
            storyEn: "Microbial mats of photosynthetic cyanobacteria built layered stromatolite reefs, slowly preparing the Great Oxidation.",
            storyJa: "地球最初の生命が誕生し、シアノバクテリアの群体がストロマトライト礁を形成して後の大酸化の土台を築きました。",
            companionKo: ["메탄생성 고세균", "원시 무산소 광합성 세균", "최초의 대륙 핵(크라톤)"],
            companionEn: ["Methanogenic archaea", "Anoxygenic phototrophs", "Early continental cratons"],
            companionJa: ["メタン生成古細菌", "初期光合成細菌", "最古の大陸核（クラトン）"]),

        EraSpecimen(id: "proterozoic", startGa: -2.50, endGa: -0.635, plateName: "era_proterozoic",
            eraKo: "고·중·신원생대 (BIF · 대산화)", eraEn: "Proterozoic (GOE · BIF)", eraJa: "古・中・新原生代（大酸化・BIF）",
            primaryKo: "그리파니아 (최초의 대형 진핵 조류)", primaryEn: "Grypania spiralis (Early Eukaryote)", primaryJa: "グリパニア（初期真核多細胞藻類）",
            scientificName: "Grypania spiralis",
            subtitleKo: "호상철광층(BIF)·한반도 편마암·오존층이 형성된 시대", subtitleEn: "Age of Banded Iron, ozone shield, and early eukaryotes", subtitleJa: "縞状鉄鉱層・韓半島片麻岩・オゾン層の時代",
            tempC: "-30°C (빙기) ~ 25°C", o2Pct: "0.2 – 3%", co2Ppm: "~3,000",
            habitatKo: "철분 풍부 대륙붕 바다", habitatEn: "Iron-rich continental shelf seas", habitatJa: "鉄分に富む大陸棚海域",
            storyKo: "25~22억 년 전 한반도 기반암 편마암과 대륙 지각이 크게 성장했고, 대산화(24억 년 전 오존층)와 두 차례 눈덩이 지구를 거쳐 나선형 다세포 생물 그리파니아·조류·균류가 등장했습니다.",
            storyEn: "Following the Great Oxidation, BIF deposition, ozone formation (2.4 Ga), and continental growth (including Korea’s basement gneiss), coiled multicellular algae like Grypania emerged.",
            storyJa: "25〜22億年前の韓半島片麻岩基盤形成、大酸化・BIF・オゾン層形成（24億年前）、スノーボールアースを経て、らせん状の初期多細胞生物グリパニアが登場しました。",
            companionKo: ["방기오모르파 (최초 유성생식 홍조류)", "아크리타르크 진핵 플랑크톤", "초대륙 컬럼비아·로디니아"],
            companionEn: ["Bangiomorpha (earliest sexual red algae)", "Acritarch eukaryotes", "Columbia & Rodinia"],
            companionJa: ["バンギオモルファ（最古の有性生殖紅藻）", "アクリターク真核プランクトン", "超大陸コロンビア・ロディニア"]),

        EraSpecimen(id: "ediacaran", startGa: -0.635, endGa: -0.5388, plateName: "era_ediacaran",
            eraKo: "에디아카라기 (신원생대 말)", eraEn: "Ediacaran Period", eraJa: "エディアカラン（新原生代末）",
            primaryKo: "디킨소니아 & 카르니아", primaryEn: "Dickinsonia & Charnia", primaryJa: "ディッキンソニアとチャルニア",
            scientificName: "Dickinsonia costata",
            subtitleKo: "2차 눈덩이 지구 직후 꽃핀 최초의 대형 동물군", subtitleEn: "First large macroscopic animals after Snowball Earth", subtitleJa: "第2次スノーボールアース直後に花開いた最古の大型動物群",
            tempC: "16 – 20°C", o2Pct: "~8%", co2Ppm: "~2,500",
            habitatKo: "포식자 없는 고요한 미생물 매트 해저", habitatEn: "Quiet microbial-mat seafloors", habitatJa: "捕食者のいない静かな微生物マット海底",
            storyKo: "2차 눈덩이 지구가 녹고 산소가 늘어나자 껍데기도 이빨도 없는 부드러운 퀼트 모양 동물 디킨소니아(최대 1.4m)와 잎 모양 카르니아가 해저를 채웠습니다.",
            storyEn: "As Snowball Earth thawed and oxygen climbed, quilted soft-bodied Dickinsonia (up to 1.4 m) and frond-like Charnia carpeted peaceful seafloors.",
            storyJa: "氷河期が解け酸素が増えると、殻も歯もない柔らかなキルト状のディッキンソニアや葉状のチャルニアが海底を彩りました。",
            companionKo: ["카르니아 (Charnia)", "킴베렐라 (Kimberella)", "스프리게나 (Spriggina)"],
            companionEn: ["Charnia masoni", "Kimberella", "Spriggina"],
            companionJa: ["チャルニア", "キンベレラ", "スプリギナ"]),

        EraSpecimen(id: "cambrian", startGa: -0.5388, endGa: -0.4854, plateName: "era_cambrian",
            eraKo: "캄브리아기 (고생대)", eraEn: "Cambrian Period", eraJa: "カンブリア紀（古生代）",
            primaryKo: "아노말로카리스 & 삼엽충", primaryEn: "Anomalocaris & Trilobites", primaryJa: "アノマロカリスと三葉虫",
            scientificName: "Anomalocaris canadensis",
            subtitleKo: "눈·껍데기·포식이 시작된 캄브리아기 대폭발", subtitleEn: "The Cambrian Explosion of eyes, shells, and predation", subtitleJa: "眼・殻・捕食が始まったカンブリア爆発",
            tempC: "21°C", o2Pct: "~12%", co2Ppm: "~4,500",
            habitatKo: "따뜻한 얕은 대륙붕 바다", habitatEn: "Warm shallow epicontinental seas", habitatJa: "温暖な浅海・大陸棚",
            storyKo: "5억 4천만 년 전, 정교한 겹눈과 앞발을 가진 최초의 최상위 포식자 아노말로카리스(약 1m)와 단단한 외골격의 삼엽충이 바다의 군비경쟁을 열었습니다.",
            storyEn: "Around 540 Ma, compound-eyed apex predator Anomalocaris (~1 m) and armored trilobites ignited the evolutionary arms race.",
            storyJa: "約5.4億年前、複眼と前肢を持つ最古の頂点捕食者アノマロカリスと硬い外骨格の三葉虫が海洋の進化競争を切り開きました。",
            companionKo: ["삼엽충 (Trilobita)", "할루키게니아 (Hallucigenia)", "피카이아 (초기 척삭동물)"],
            companionEn: ["Trilobites", "Hallucigenia", "Pikaia (early chordate)"],
            companionJa: ["三葉虫", "ハルキゲニア", "ピカイア（初期脊索動物）"]),

        EraSpecimen(id: "ordovician", startGa: -0.4854, endGa: -0.4438, plateName: "era_ordovician",
            eraKo: "오르도비스기 (고생대)", eraEn: "Ordovician Period", eraJa: "オルドビス紀（古生代）",
            primaryKo: "카메로케라스 (거대 직각 앵무조개)", primaryEn: "Cameroceras (Giant Orthocone)", primaryJa: "カメロケラス（巨大直角貝）",
            scientificName: "Cameroceras trentonense",
            subtitleKo: "길이 6m 직각 껍데기 두족류가 지배한 바다", subtitleEn: "Seas ruled by 6-meter straight-shelled cephalopods", subtitleJa: "体長6mの直角貝が海を支配した時代",
            tempC: "18°C", o2Pct: "~13%", co2Ppm: "~4,200",
            habitatKo: "광활한 고생대 산호·바다나리 해역", habitatEn: "Expansive Paleozoic reefs", habitatJa: "広大な古生代サンゴ・ウミユリ礁",
            storyKo: "오르도비스기 생물 대방산으로 해양 다양성이 3배 폭증했고, 거대한 원뿔 껍데기의 두족류 카메로케라스가 최상위 포식자로 군림했습니다. 육지에는 최초의 이끼류 식물이 상륙했습니다.",
            storyEn: "Marine biodiversity tripled during the Great Ordovician Biodiversification Event, led by giant orthocone Cameroceras, while earliest non-vascular plants reached land.",
            storyJa: "海洋生物の多様性が急増し、巨大な直角貝カメロケラスが頂点に君臨。陸上では最古のコケ類が上陸を始めました。",
            companionKo: ["바다나리 (Crinoids)", "초기 무악어류 (Astraspis)", "필석 (Graptolites)"],
            companionEn: ["Sea lilies (Crinoids)", "Early jawless fish", "Graptolites"],
            companionJa: ["ウミユリ類", "初期無顎魚類", "筆石（グラプトライト）"]),

        EraSpecimen(id: "silurian", startGa: -0.4438, endGa: -0.4192, plateName: "era_silurian",
            eraKo: "실루리아기 (고생대)", eraEn: "Silurian Period", eraJa: "シルル紀（古生代）",
            primaryKo: "프테리고투스 & 쿡소니아", primaryEn: "Pterygotus & Cooksonia", primaryJa: "プテリゴトゥスとクックソニア",
            scientificName: "Pterygotus · Cooksonia",
            subtitleKo: "거대 바다전갈과 최초의 육상 관다발 식물", subtitleEn: "Giant sea scorpions and the first vascular land plants", subtitleJa: "巨大ウミサソリと最古の維管束陸上植物",
            tempC: "17°C", o2Pct: "~14%", co2Ppm: "~3,000",
            habitatKo: "기수역 석호 · 습윤한 해안 습지", habitatEn: "Brackish lagoons & damp coastal flats", habitatJa: "汽水域のラグーン・湿潤な沿岸湿地",
            storyKo: "몸길이 2m가 넘는 거대 바다전갈 프테리고투스가 연안을 누비는 동안, 육지 해안가에는 최초의 관다발 식물 쿡소니아와 초기 절지동물이 터전을 잡았습니다.",
            storyEn: "While 2-meter eurypterid Pterygotus patrolled lagoons, tiny branching Cooksonia plants pioneered vascular life on land.",
            storyJa: "体長2m超の巨大ウミサソリが沿岸を泳ぐ一方、陸地では最古の維管束植物クックソニアが緑の第一歩を刻みました。",
            companionKo: ["최초의 턱을 가진 어류 (Entelognathus)", "산호초 대번성", "최초 육상 노래기 (Pneumodesmus)"],
            companionEn: ["Earliest jawed fish", "Tabulate coral reefs", "Earliest land millipedes"],
            companionJa: ["最古の有顎魚類", "サンゴ礁の大繁栄", "最古の陸上ヤスデ"]),

        EraSpecimen(id: "devonian", startGa: -0.4192, endGa: -0.3589, plateName: "era_devonian",
            eraKo: "데본기 (어류의 시대)", eraEn: "Devonian Period", eraJa: "デボン紀（魚類の時代）",
            primaryKo: "둔클레오스테우스 & 틱타알릭", primaryEn: "Dunkleosteus & Tiktaalik", primaryJa: "ダンクルオステウスとティクターリク",
            scientificName: "Dunkleosteus · Tiktaalik roseae",
            subtitleKo: "갑주어 괴물과 물에서 육지로 걸어 나온 네발동물 조상", subtitleEn: "Armored apex placoderms and the fish that stepped onto land", subtitleJa: "巨大板皮類と陸へ歩み出した四肢動物の祖先",
            tempC: "20°C", o2Pct: "~16%", co2Ppm: "~2,200",
            habitatKo: "데본기 대산호초 · 얕은 강 삼각주", habitatEn: "Devonian reefs & shallow river deltas", habitatJa: "デボン紀大サンゴ礁・浅い河川デルタ",
            storyKo: "면도날 같은 뼈 턱을 지닌 6m 갑주어 둔클레오스테우스가 바다를 지배했고, 얕은 강가에서는 손목 관절과 폐를 갖춘 틱타알릭이 육지로 첫발을 내디뎠습니다.",
            storyEn: "Bone-shearing placoderm Dunkleosteus ruled the seas while lobe-finned Tiktaalik bridged the evolutionary leap from water to land.",
            storyJa: "強靭な骨の顎を持つダンクルオステウスが海を支配し、浅瀬では手首と肺を備えたティクターリクが陸への一歩を踏み出しました。",
            companionKo: ["아칸토스테가 (Acanthostega)", "최초의 숲 (아르카이옵테리스)", "암모나이트 등장"],
            companionEn: ["Acanthostega", "First forests (Archaeopteris)", "Early ammonoids"],
            companionJa: ["アカントステガ", "最古の森林（アーケオプテリス）", "初期アンモナイト"]),

        EraSpecimen(id: "carboniferous", startGa: -0.3589, endGa: -0.2989, plateName: "era_carboniferous",
            eraKo: "석탄기 (판게아 형성 시작)", eraEn: "Carboniferous Period", eraJa: "石炭紀（パンゲア形成期）",
            primaryKo: "메가네우라 (거대 잠자리)", primaryEn: "Meganeura (Giant Dragonfly)", primaryJa: "メガネウラ（巨大トンボ）",
            scientificName: "Meganeura monyi",
            subtitleKo: "산소 35% 대기와 거대 석탄 숲이 키운 날개폭 70cm 곤충", subtitleEn: "35% oxygen coal swamps and 70 cm-wingspan insects", subtitleJa: "酸素35%の大気と巨大湿地林が育んだ翼開長70cmの昆虫",
            tempC: "14 – 20°C", o2Pct: "~30–35%", co2Ppm: "~350–800",
            habitatKo: "적도 거대 양치식물·인목 석탄 늪지", habitatEn: "Equatorial giant fern & lycopod coal swamps", habitatJa: "赤道域の巨大シダ・リンボク湿地林",
            storyKo: "곤드와나와 로라시아가 충돌해 판게아를 만들던 석탄기(3억 2천만 년 전), 엄청난 산소 농도 덕분에 날개폭 70cm 잠자리 메가네우라와 2m 지네 아르트로플레우라가 번성했습니다.",
            storyEn: "As Pangaea assembled (~320 Ma), lush coal forests drove atmospheric oxygen above 30%, allowing 70 cm Meganeura dragonflies to rule the air.",
            storyJa: "パンゲアが形成される石炭紀、巨大な湿地林が生んだ高酸素大気のもと、翼開長70cmのメガネウラが空を舞いました。",
            companionKo: ["아르트로플레우라 (2m 거대 노래기)", "최초의 양막류 파충류 (Hylonomus)", "인목 (Lepidodendron) 숲"],
            companionEn: ["Arthropleura (2 m millipede)", "Earliest reptiles (Hylonomus)", "Lepidodendron forests"],
            companionJa: ["アースロプレウラ（巨大ヤスデ）", "最古の爬虫類（ヒロノムス）", "リンボクの森林"]),

        EraSpecimen(id: "permian", startGa: -0.2989, endGa: -0.2519, plateName: "era_permian",
            eraKo: "페름기 (판게아 완성)", eraEn: "Permian Period", eraJa: "ペルム紀（パンゲア完成）",
            primaryKo: "디메트로돈 (돛단 단궁류)", primaryEn: "Dimetrodon (Sail-Backed Synapsid)", primaryJa: "ディメトロドン（帆を持つ単弓類）",
            scientificName: "Dimetrodon grandis",
            subtitleKo: "공룡보다 먼저 판게아를 지배한 포유류의 먼 친척", subtitleEn: "Mammal-line apex predator of unified Pangaea", subtitleJa: "恐竜より前にパンゲアを支配した哺乳類の遠い祖先群",
            tempC: "16 – 24°C", o2Pct: "~23 → 15%", co2Ppm: "~400 → 2,500",
            habitatKo: "초대륙 판게아의 건조 내륙과 하천 평원", habitatEn: "Pangaea river plains & arid interiors", habitatJa: "超大陸パンゲアの乾燥内陸・河川平野",
            storyKo: "등에 체온 조절용 돛을 세운 디메트로돈은 공룡이 아니라 포유류 계통(단궁류)의 최상위 포식자였습니다. 페름기 말 2억 5,200만 년 전 대멸종으로 고생대가 막을 내립니다.",
            storyEn: "Sail-backed Dimetrodon—closer to mammals than to dinosaurs—dominated Pangaea before the catastrophic 252 Ma End-Permian extinction.",
            storyJa: "背に帆を持つディメトロドンは恐竜ではなく哺乳類系統の頂点捕食者でした。2億5,200万年前の大量絶滅で古生代が終わります。",
            companionKo: ["고르고놉스 (검치 단궁류)", "리스트로사우루스 (대멸종 생존자)", "에다포사우루스"],
            companionEn: ["Gorgonopsids", "Lystrosaurus (extinction survivor)", "Edaphosaurus"],
            companionJa: ["ゴルゴノプス類", "リストロサウルス（絶滅生存者）", "エダフォサウルス"]),

        EraSpecimen(id: "triassic", startGa: -0.2519, endGa: -0.2014, plateName: "era_triassic",
            eraKo: "트라이아스기 (초기 공룡)", eraEn: "Triassic Period", eraJa: "三畳紀（初期恐竜）",
            primaryKo: "코엘로피시스 (초기 공룡)", primaryEn: "Coelophysis (Early Dinosaur)", primaryJa: "コエロフィシス（初期恐竜）",
            scientificName: "Coelophysis bauri",
            subtitleKo: "대멸종 이후 빈 생태계에서 탄생한 날렵한 초기 공룡", subtitleEn: "Agile early dinosaurs rising across arid Pangaea", subtitleJa: "大量絶滅後の空白を埋めた俊敏な初期恐竜",
            tempC: "19 – 22°C", o2Pct: "~15%", co2Ppm: "~1,800",
            habitatKo: "판게아 계절풍 범람원", habitatEn: "Monsoonal Pangaean floodplains", habitatJa: "パンゲアのモンスーン氾濫原",
            storyKo: "페름기 대멸종 이후 날렵한 두 발 공룡 코엘로피시스와 최초의 원시 포유류, 익룡이 등장했습니다. 2억 100만 년 전 CAMP 화산 분출과 함께 판게아 분열이 시작됩니다.",
            storyEn: "Swift bipedal Coelophysis, early pterosaurs, and the first true mammals appeared before the 201 Ma CAMP eruptions initiated Pangaea’s breakup.",
            storyJa: "俊敏な二足歩行恐竜コエロフィシスや最古の哺乳類・翼竜が登場。2億100万年前のCAMP噴火でパンゲア分裂が始まります。",
            companionKo: ["플라테오사우루스", "포스토수쿠스 (거대 악어류)", "모르가누코돈 (초기 포유류)"],
            companionEn: ["Plateosaurus", "Postosuchus", "Morganucodon (early mammal)"],
            companionJa: ["プラテオサウルス", "ポストスクス", "モルガヌコドン（初期哺乳類）"]),

        EraSpecimen(id: "jurassic", startGa: -0.2014, endGa: -0.1450, plateName: "era_jurassic",
            eraKo: "쥐라기 (판게아 분열)", eraEn: "Jurassic Period", eraJa: "ジュラ紀（パンゲア分裂）",
            primaryKo: "브라키오사우루스 & 시조새", primaryEn: "Brachiosaurus & Archaeopteryx", primaryJa: "ブラキオサウルスと始祖鳥",
            scientificName: "Brachiosaurus · Archaeopteryx",
            subtitleKo: "초대형 용각류와 하늘로 날아오른 깃털 공룡", subtitleEn: "Towering sauropods and the first feathered fliers", subtitleJa: "巨大竜脚類と空へ羽ばたいた羽毛恐竜",
            tempC: "18 – 21°C", o2Pct: "~18–21%", co2Ppm: "~1,600",
            habitatKo: "습윤한 침엽수·소철 숲과 테티스 해안", habitatEn: "Lush conifer-cycad forests & Tethys islands", habitatJa: "針葉樹・ソテツの森とテチス海沿岸",
            storyKo: "중앙 대서양이 열리고 동·서곤드와나가 갈라지던 쥐라기, 키 13m 브라키오사우루스가 숲을 거닐고 깃털과 날개를 지닌 시조새가 하늘로 도약했습니다.",
            storyEn: "As the Central Atlantic opened and Gondwana rifted, towering Brachiosaurus browsed conifer canopies while feathered Archaeopteryx took flight.",
            storyJa: "中央大西洋が開きゴンドワナが分離する中、巨大なブラキオサウルスが森を歩き、羽毛を持つ始祖鳥が空へ飛び立ちました。",
            companionKo: ["스테고사우루스", "알로사우루스", "플레시오사우루스 (수장룡)"],
            companionEn: ["Stegosaurus", "Allosaurus", "Plesiosaurus"],
            companionJa: ["ステゴサウルス", "アロサウルス", "プレシオサウルス"]),

        EraSpecimen(id: "cretaceous", startGa: -0.1450, endGa: -0.0660, plateName: "era_cretaceous",
            eraKo: "백악기 (대서양 확장 · 꽃식물)", eraEn: "Cretaceous Period", eraJa: "白亜紀（大西洋拡大・被子植物）",
            primaryKo: "티라노사우루스 렉스", primaryEn: "Tyrannosaurus rex", primaryJa: "ティラノサウルス・レックス",
            scientificName: "Tyrannosaurus rex",
            subtitleKo: "꽃 피는 대륙의 제왕과 6,600만 년 전 소행성 충돌", subtitleEn: "Apex tyrant of flowering continents until 66 Ma", subtitleJa: "花咲く大陸の王者と6,600万年前の小惑星衝突",
            tempC: "21 – 24°C", o2Pct: "~23–25%", co2Ppm: "~1,100",
            habitatKo: "속씨식물이 번성한 온난 대륙 숲", habitatEn: "Warm flowering-plant coastal plains", habitatJa: "被子植物が繁栄する温暖な大陸平野",
            storyKo: "남대서양이 열리고 인도가 북상하던 백악기, 속씨식물(꽃)과 벌·나비가 함께 진화했고 티라노사우루스·트리케라톱스가 전성기를 누리다 6,600만 년 전 대멸종을 맞았습니다.",
            storyEn: "With the South Atlantic unzipping and India racing north, flowering plants and T. rex thrived until the 66 Ma Chicxulub impact.",
            storyJa: "南大西洋が開きインドが北上する白亜紀、被子植物とティラノサウルスが繁栄しましたが、6,600万年前の衝突で幕を閉じました。",
            companionKo: ["트리케라톱스", "케찰코아틀루스 (초대형 익룡)", "모사사우루스"],
            companionEn: ["Triceratops", "Quetzalcoatlus", "Mosasaurus"],
            companionJa: ["トリケラトプス", "ケツァルコアトルス", "モササウルス"]),

        EraSpecimen(id: "paleogene", startGa: -0.0660, endGa: -0.02303, plateName: "era_paleogene",
            eraKo: "고제3기 (팔레오세·에오세·올리고세)", eraEn: "Paleogene (Pal · Eoc · Oli)", eraJa: "古第三紀（暁新・始新・漸新世）",
            primaryKo: "바실로사우루스 (원시 거대 고래)", primaryEn: "Basilosaurus (Early Giant Whale)", primaryJa: "バシロサウルス（原始巨大クジラ）",
            scientificName: "Basilosaurus isis",
            subtitleKo: "인도–아시아 충돌과 육지 포유류의 바다 재진출", subtitleEn: "India–Asia collision and mammals returning to the sea", subtitleJa: "インド–アジア衝突と哺乳類の海への再進出",
            tempC: "18 – 26°C → 냉각", o2Pct: "~21%", co2Ppm: "~1,000 → 450",
            habitatKo: "따뜻한 테티스 해와 초기 열대림", habitatEn: "Warm Tethys seaways & early rainforests", habitatJa: "温暖なテチス海と初期熱帯林",
            storyKo: "공룡 이후 포유류가 하늘(박쥐)·육지(인드리코테리움)·바다로 폭발적 분화를 이루었습니다. 길이 18m 원시 고래 바실로사우루스가 테티스 해를 누볐고, 3,400만 년 전 남극이 빙하로 덮였습니다.",
            storyEn: "Mammals radiated across land, sky, and sea—including 18 m early whale Basilosaurus—while India collided with Asia and Antarctica froze (~34 Ma).",
            storyJa: "哺乳類が陸・空・海へ大放散し、体長18mの原始クジラ・バシロサウルスがテチス海を泳ぎました。約3,400万年前に南極が氷床に覆われます。",
            companionKo: ["파라케라테리움 (최대 육상 포유류)", "초기 영장류", "공포새 (Gastornis)"],
            companionEn: ["Paraceratherium", "Early primates", "Gastornis"],
            companionJa: ["パラケラテリウム", "初期霊長類", "ガストルニス"]),

        EraSpecimen(id: "neogene", startGa: -0.02303, endGa: -0.00258, plateName: "era_neogene",
            eraKo: "신제3기 (마이오세·플라이오세)", eraEn: "Neogene (Miocene · Pliocene)", eraJa: "新第三紀（中新世・鮮新世）",
            primaryKo: "메갈로돈 (초대형 상어)", primaryEn: "Otodus megalodon", primaryJa: "メガロドン（超巨大サメ）",
            scientificName: "Otodus megalodon",
            subtitleKo: "초원이 확장되고 파나마 지협이 닫히던 대양의 포식자", subtitleEn: "Expanding grasslands, Panama closing, and giant sharks", subtitleJa: "草原拡大とパナマ地峡形成、大洋の超巨大捕食者",
            tempC: "15 – 18°C", o2Pct: "21%", co2Ppm: "~350–420",
            habitatKo: "전 세계 온난 대양과 아프리카 사바나", habitatEn: "Global warm oceans & emerging savannas", habitatJa: "温暖な外洋と拡大するサバンナ",
            storyKo: "길이 15~20m의 초대형 상어 메갈로돈이 바다를 지배하는 동안, 대륙에서는 초원이 넓어지고 아프리카에서 최초의 직립 인류 조상(오스트랄로피테쿠스)이 등장했습니다.",
            storyEn: "While 15–20 m Megalodon patrolled global oceans, spreading grasslands nurtured grazing herds and early upright hominins (Australopithecus) in Africa.",
            storyJa: "体長15〜20mのメガロドンが海を支配する一方、大陸では草原が広がりアフリカで初期人類アウストラロピテクスが立ち上がりました。",
            companionKo: ["오스트랄로피테쿠스 (인류 조상)", "리비아탄 멜빌레이 (거대 향유고래)", "초기 말·초원 포유류"],
            companionEn: ["Australopithecus", "Livyatan melvillei", "Grazing savanna mammals"],
            companionJa: ["アウストラロピテクス", "リヴァイアサン（巨大マッコウクジラ）", "草原の草食哺乳類"]),

        EraSpecimen(id: "pleistocene", startGa: -0.00258, endGa: -0.0000117, plateName: "era_pleistocene",
            eraKo: "제4기 플라이스토세 (빙하기)", eraEn: "Quaternary · Pleistocene", eraJa: "第四紀・更新世（氷河時代）",
            primaryKo: "털매머드 & 검치호", primaryEn: "Woolly Mammoth & Smilodon", primaryJa: "ケナガマンモスとサーベルタイガー",
            scientificName: "Mammuthus primigenius",
            subtitleKo: "빙하기 스텝을 누빈 대형 포유류와 현생 인류의 출현", subtitleEn: "Ice Age megafauna and the rise of Homo sapiens", subtitleJa: "氷河期のステップを駆けた大型哺乳類と現生人類の誕生",
            tempC: "9 – 14°C", o2Pct: "21%", co2Ppm: "180 – 280",
            habitatKo: "북반구 빙하 스텝(매머드 초원)", habitatEn: "Northern mammoth steppe tundra", habitatJa: "北半球のマンモス・ステップ",
            storyKo: "258만 년 전 시작된 빙하기–간빙기 순환 속에서 털매머드와 검치호가 번성했고, 약 30만 년 전 아프리카에서 탄생한 현생 인류(호모 사피엔스)가 전 대륙으로 퍼졌습니다.",
            storyEn: "Across repeated glacial cycles since 2.58 Ma, woolly mammoths roamed northern steppes while Homo sapiens emerged ~300 ka and spread worldwide.",
            storyJa: "258万年前からの氷期・間氷期サイクルの中、ケナガマンモスが繁栄し、約30万年前に誕生したホモ・サピエンスが世界へ広がりました。",
            companionKo: ["스밀로돈 (검치호)", "호모 사피엔스 & 네안데르탈인", "거대 땅늘보 (Megatherium)"],
            companionEn: ["Smilodon (saber-toothed cat)", "Homo sapiens & Neanderthals", "Giant ground sloth"],
            companionJa: ["スミロドン", "ホモ・サピエンスとネアンデルタール人", "メガテリウム（巨大ナマケモノ）"]),

        EraSpecimen(id: "holocene", startGa: -0.0000117, endGa: 0.0005, plateName: "era_holocene",
            eraKo: "제4기 홀로세 (현재)", eraEn: "Quaternary · Holocene (Present)", eraJa: "第四紀・完新世（現在）",
            primaryKo: "대왕고래 & 현생 생물권", primaryEn: "Blue Whale & Living Biosphere", primaryJa: "シロナガスクジラと現代の生物圏",
            scientificName: "Balaenoptera musculus · Homo sapiens",
            subtitleKo: "지구 역사상 가장 거대한 동물과 문명이 공존하는 현재", subtitleEn: "Earth’s largest-ever animal and human civilization today", subtitleJa: "地球史上最大の動物と人類文明が共存する現在",
            tempC: "~15°C", o2Pct: "20.9%", co2Ppm: "~420",
            habitatKo: "오늘날의 5대양 7대륙", habitatEn: "Present-day oceans & 7 continents", habitatJa: "現在の五大洋・七大陸",
            storyKo: "1만 1,700년 전 시작된 온화한 간빙기 홀로세에는 지구 역사상 가장 큰 동물 대왕고래(최대 30m)와 인류 문명, 870만 종의 생명이 푸른 행성을 함께 나누고 있습니다.",
            storyEn: "In the mild Holocene interglacial since 11.7 ka, Earth’s largest-ever creature—the 30 m Blue Whale—shares our blue planet with human civilization.",
            storyJa: "約1万1,700年前に始まった温暖な完新世では、地球史上最大の動物シロナガスクジラと人類文明が青い惑星を共有しています。",
            companionKo: ["현생 인류 (Homo sapiens)", "열대우림·산호초 생태계", "197개국 도시 문명"],
            companionEn: ["Homo sapiens", "Rainforests & coral reefs", "197 nations"],
            companionJa: ["ホモ・サピエンス", "熱帯雨林・サンゴ礁生態系", "197か国の都市文明"]),

        EraSpecimen(id: "future", startGa: 0.0005, endGa: 5.00, plateName: "era_future",
            eraKo: "먼 미래 (+0.25 ~ +5.0 Ga)", eraEn: "Deep Future (+0.25 to +5.0 Ga)", eraJa: "遠い未来（+0.25〜+5.0 Ga）",
            primaryKo: "적색거성 태양 & 안드로메다 은하 병합", primaryEn: "Red Giant Sun & Galactic Merger", primaryJa: "赤色巨星の太陽と銀河合体",
            scientificName: "Milkomeda · +5.0 Ga",
            subtitleKo: "최종 초대륙, 생명 절멸, 그리고 별과 은하의 새로운 장", subtitleEn: "Final supercontinent, end of biosphere, and cosmic merger", subtitleJa: "最後の超大陸・生命の終焉、そして星と銀河の新たな章",
            tempC: "50°C → 1,000°C+", o2Pct: "→ 0%", co2Ppm: "< 10 → 극한",
            habitatKo: "극한 고온 지각 → 적색거성 태양계", habitatEn: "Arid final supercontinent → Red Giant system", habitatJa: "灼熱の最終超大陸 → 赤色巨星太陽系",
            storyKo: "수억 년 뒤 마지막 초대륙이 모이고 판구조가 멈춘 뒤, 약 10억 년 후에는 극한미생물만 남았다가 사라집니다. 50억 년 후에는 태양이 적색거성이 되고 우리은하와 안드로메다은하가 하나로 병합됩니다.",
            storyEn: "After a final supercontinent forms and plate tectonics halts, rising solar luminosity ends life by ~1 Ga; by +5 Ga the Sun turns Red Giant as the Milky Way merges with Andromeda.",
            storyJa: "数億年後に最後の超大陸とプレート運動停止を迎え、約10億年後に地球生命は終焉。約50億年後には太陽が赤色巨星となり、天の川銀河とアンドロメダ銀河が合体します。",
            companionKo: ["최종 초대륙 (판게아 프록시마 / 아마시아)", "극한호열 미생물 (최후의 생명)", "밀코메다 (병합 타원은하)"],
            companionEn: ["Final supercontinent (Pangaea Proxima)", "Last extremophile microbes", "Milkomeda elliptical galaxy"],
            companionJa: ["最後の超大陸（パンゲア・プロキシマ）", "最後の極限環境微生物", "ミルコメダ楕円銀河"]),
    ]

    static func specimen(at ga: Double) -> EraSpecimen {
        for s in specimens {
            if ga >= s.startGa && ga < s.endGa { return s }
        }
        if ga >= 0.0005 { return specimens.last! }
        if ga >= -0.0000117 { return specimens.first(where: { $0.id == "holocene" })! }
        return specimens.first!
    }

    static func nearestMilestone(to ga: Double) -> CosmicMilestone {
        milestones.min(by: { abs($0.ga - ga) < abs($1.ga - ga) }) ?? milestones[0]
    }
}
