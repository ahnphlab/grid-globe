import Foundation
import simd
import CoreGraphics

// MARK: - Future Climate Scenarios (Global Warming & Milankovitch Ice Age)

enum FutureClimateScenario: String, CaseIterable, Identifiable {
    case present
    case warming2100
    case warming2300
    case iceFree66m
    case iceAgeOnset
    case iceAgeMax

    var id: String { rawValue }

    var isWarming: Bool { self == .warming2100 || self == .warming2300 || self == .iceFree66m }
    var isIceAge: Bool  { self == .iceAgeOnset || self == .iceAgeMax }

    /// Real physical sea-level anomaly in meters relative to present (0 m)
    var seaLevelMeters: Double {
        switch self {
        case .present:     return 0
        case .warming2100: return 1.0
        case .warming2300: return 12.0
        case .iceFree66m:  return 66.0
        case .iceAgeOnset: return -45.0
        case .iceAgeMax:   return -130.0
        }
    }

    /// GPU terrain shader uniform vector: (seaLevelNorm, warmingIntensity, iceAgeIntensity, scenarioActive)
    var gpuParams: SIMD4<Float> {
        switch self {
        case .present:     return SIMD4( 0.00, 0.00, 0.00, 0.0)
        case .warming2100: return SIMD4( 0.16, 0.28, 0.00, 1.0)
        case .warming2300: return SIMD4( 0.48, 0.62, 0.00, 1.0)
        case .iceFree66m:  return SIMD4( 1.00, 1.00, 0.00, 1.0)
        case .iceAgeOnset: return SIMD4(-0.46, 0.00, 0.42, 1.0)
        case .iceAgeMax:   return SIMD4(-1.00, 0.00, 1.00, 1.0)
        }
    }

    var accentHex: UInt32 {
        switch self {
        case .present:     return 0x81D8D0
        case .warming2100: return 0xF59E0B
        case .warming2300: return 0xF97316
        case .iceFree66m:  return 0xEF4444
        case .iceAgeOnset: return 0x38BDF8
        case .iceAgeMax:   return 0x60A5FA
        }
    }

    var seaLevelLabel: String {
        switch self {
        case .present:     return "0 m"
        case .warming2100: return "+1.0 m (최대 ~2 m)"
        case .warming2300: return "+12 m"
        case .iceFree66m:  return "+66 m"
        case .iceAgeOnset: return "-45 m"
        case .iceAgeMax:   return "-130 m"
        }
    }

    func seaLevelShort(_ lang: AppLang) -> String {
        switch self {
        case .present:     return "0 m"
        case .warming2100: return "+1 m"
        case .warming2300: return "+12 m"
        case .iceFree66m:  return "+66 m"
        case .iceAgeOnset: return "-45 m"
        case .iceAgeMax:   return "-130 m"
        }
    }

    var tempDeltaLabel: String {
        switch self {
        case .present:     return "+1.2°C"
        case .warming2100: return "+4.4°C"
        case .warming2300: return "+5.5°C"
        case .iceFree66m:  return "+8.0°C+"
        case .iceAgeOnset: return "-3.5°C"
        case .iceAgeMax:   return "-6.0°C"
        }
    }

    var co2Label: String {
        switch self {
        case .present:     return "~425 ppm"
        case .warming2100: return "~1,135 ppm"
        case .warming2300: return "~950+ ppm"
        case .iceFree66m:  return "1,200+ ppm"
        case .iceAgeOnset: return "~220 ppm"
        case .iceAgeMax:   return "~185 ppm"
        }
    }

    func horizon(_ lang: AppLang) -> String {
        switch self {
        case .present:     return pick(lang, "현재 (2026)", "Present (2026)", "現在 (2026)")
        case .warming2100: return pick(lang, "2100년 (SSP5-8.5)", "2100 (SSP5-8.5)", "2100年 (SSP5-8.5)")
        case .warming2300: return pick(lang, "2300–3000년", "2300–3000 CE", "2300–3000年")
        case .iceFree66m:  return pick(lang, "+5,000–10,000년", "+5–10 kyr", "+5,000–10,000年")
        case .iceAgeOnset: return pick(lang, "+1만–5만 년 (자연 궤도)", "+10–50 kyr (Orbital)", "+1万–5万年（自然軌道）")
        case .iceAgeMax:   return pick(lang, "+8만–10만 년 (극대기)", "+80–100 kyr (Maximum)", "+8万–10万年（極大期）")
        }
    }

    func title(_ lang: AppLang) -> String {
        switch self {
        case .present:     return pick(lang, "현재 기준 지형", "Present Baseline", "現在基準地形")
        case .warming2100: return pick(lang, "온난화 2100 (고배출)", "Warming 2100 (SSP5-8.5)", "温暖化 2100 (高排出)")
        case .warming2300: return pick(lang, "서남극·그린란드 붕괴", "WAIS & Greenland Collapse", "西南極・グリーンランド崩壊")
        case .iceFree66m:  return pick(lang, "완전 해빙 지구 (+66 m)", "Ice-Free Earth (+66 m)", "完全融解地球 (+66 m)")
        case .iceAgeOnset: return pick(lang, "미래 빙하기 개시", "Future Glacial Inception", "未来氷河期の開始")
        case .iceAgeMax:   return pick(lang, "극대 빙하기 (-130 m)", "Next Glacial Maximum", "極大氷河期 (-130 m)")
        }
    }

    func shortPill(_ lang: AppLang) -> String {
        switch self {
        case .present:     return pick(lang, "현재 0m", "Now 0m", "現在 0m")
        case .warming2100: return pick(lang, "2100 +1m", "2100 +1m", "2100 +1m")
        case .warming2300: return pick(lang, "붕괴 +12m", "WAIS +12m", "崩壊 +12m")
        case .iceFree66m:  return pick(lang, "완전해빙 +66m", "IceFree +66m", "全融解 +66m")
        case .iceAgeOnset: return pick(lang, "빙기개시 -45m", "Glacial -45m", "氷期開始 -45m")
        case .iceAgeMax:   return pick(lang, "극대빙기 -130m", "IceAge -130m", "極大氷期 -130m")
        }
    }

    func summary(_ lang: AppLang) -> String {
        switch self {
        case .present:
            return pick(lang,
                "현재 지구(2026)의 해안선과 대륙붕·빙상 분포입니다. 아래 온난화 또는 빙하기 시나리오를 선택하면 3D 지구본의 해안선, 빙상, 사막화, 그리고 세계 주요 16개 도시의 미래 변화가 실시간으로 반영됩니다.",
                "Present-day Earth coastlines, shelves, and ice sheets. Select a Global Warming or Ice Age scenario below to morph sea level, ice sheets, arid belts, and explore 16 major cities in real time.",
                "現在の地球の海岸線と大陸棚・氷床分布です。下の温暖化または氷河期シナリオを選ぶと、3D地球の地形と主要16都市の未来変化がリアルタイムに反映されます。")
        case .warming2100:
            return pick(lang,
                "IPCC AR6 고배출(SSP5-8.5) 경로에서 2100년 전 지구 평균 해수면은 +0.63~1.01 m 상승하며, 남극 빙상 불안정성 포함 시 ~2 m에 근접할 수 있습니다. CoastalDEM 분석(Kulp & Strauss 2019)에 따르면 연례 연안 홍수 취약 인구가 최대 6억 3천만 명으로 급증하고, 지반침하가 겹친 아시아 삼각주 대도시의 상대 해수면 상승 속도는 전 지구 평균의 3~4배에 달합니다.",
                "Under IPCC AR6 SSP5-8.5, global sea level rises 0.63–1.01 m by 2100 (approaching ~2 m if Antarctic instabilities trigger). CoastalDEM (Kulp & Strauss 2019) projects up to 630M people below annual coastal flood levels, amplified 3–4× by urban land subsidence in Asian deltas (Nicholls et al. 2021).",
                "IPCC AR6 高排出(SSP5-8.5)では2100年に+0.63〜1.01m（南極不安定時は約2m近く）上昇。CoastalDEM解析では年次高潮浸水リスク人口が最大6.3億人に達し、アジアのデルタ都市では地盤沈下により相対上昇速度が3〜4倍に増幅されます。")
        case .warming2300:
            return pick(lang,
                "장기 +4~5.5°C 온난화가 지속되면 서남극 빙상(WAIS, ~3.3~5 m)과 그린란드 빙상(7.4 m, Morlighem et al. 2017)의 비가역적 히스테리시스 붕괴가 촉발됩니다(Garbe et al. 2020). 해수면 +12 m에서는 방글라데시, 네덜란드, 플로리다 남부, 상하이, 방콕, 자카르타, 인천·김포 저지대 등 세계 핵심 삼각주와 항만 도시가 영구 침수권에 들어갑니다.",
                "Sustained +4–5.5°C warming crosses irreversible hysteresis thresholds in West Antarctica and Greenland (Garbe et al. 2020; Morlighem et al. 2017). At +12 m sea level, Bangladesh, the Netherlands, South Florida, Shanghai, Bangkok, Jakarta, and the Han River estuary enter permanent inundation.",
                "長期の+4〜5.5°C温暖化により西南極氷床とグリーンランド氷床(7.4m)の不可逆な崩壊が進行。海面+12mではバングラデシュ、オランダ、フロリダ南部、上海、バンコク、ジャカルタ、仁川・金浦低地帯が恒久浸水域に入ります。")
        case .iceFree66m:
            return pick(lang,
                "그린란드(+7.4 m, BedMachine)와 남극 빙상 전체(+58.3 m, Bedmap2, Fretwell et al. 2013)가 수천 년에 걸쳐 완전 융해된 극한 온실 지구(+66 m)입니다. 플로리다·네덜란드·덴마크·방글라데시·화북평원·메콩 삼각주·아마존 하구·서해안 저지대가 내해로 변하고, 그린란드와 남극은 빙하가 사라진 녹색·암석 대륙으로 드러납니다.",
                "Complete loss of Greenland (+7.4 m, Morlighem 2017) and Antarctica (+58.3 m, Fretwell 2013 Bedmap2) raises oceans +66 m over millennia. Florida, the Netherlands, Denmark, Bangladesh, the North China Plain, Mekong Delta, and Amazon estuary flood deeply while Greenland and Antarctica emerge ice-free.",
                "グリーンランド(+7.4m)と南極氷床全体(+58.3m, Bedmap2)が数千年かけて完全融解した+66mの無氷地球。フロリダ・オランダ・バングラデシュ・華北平原・メコンデルタ・西海岸低地が内海化し、南極とグリーンランドは氷のない大陸となります。")
        case .iceAgeOnset:
            return pick(lang,
                "밀란코비치 궤도 주기(세차+자전축 경사)만 보면 자연적 빙하기는 ~1만~5만 년 내 개시될 수 있으나(Barker et al. 2025, Science), 인류 누적 탄소 배출(500~1,000 PgC)이 이를 5만~10만 년 지연시킵니다(Ganopolski et al. 2016, Nature). CO₂가 ~220 ppm 이하로 하강해 빙기가 개시되면 해수면이 -45 m 하강하며 서해·북해(도거랜드)·순다 대륙붕이 드러나기 시작합니다.",
                "Natural Milankovitch orbital pacing points to glacial inception within ~10–50 kyr (Barker et al. 2025, Science), though 500–1,000 PgC human CO₂ emissions postpone it by 50–100 kyr (Ganopolski et al. 2016, Nature). Once CO₂ falls below ~220 ppm, sea level drops -45 m, exposing shallow shelves.",
                "ミランコビッチ軌道周期のみでは約1万〜5万年後に自然氷期が始まりますが(Barker et al. 2025)、人類のCO₂排出が5万〜10万年遅延させます(Ganopolski et al. 2016)。氷期開始で海面が-45m低下すると黄海・ドッガーランド・スンダ大陸棚が露出し始めます。")
        case .iceAgeMax:
            return pick(lang,
                "최종 빙기 극대기(LGM)와 동급의 차기 극대 빙하기(+8만~10만 년)에는 약 5,200만 km³의 육상 빙상이 쌓여 전 지구 해수면이 -130~-134 m 하강합니다(Lambeck et al. 2014, PNAS). 서해(황해)·도거랜드·베링 육교·순다랜드·사훌 대륙이 완전 육지화되는 반면, 북미(로렌타이드)와 북유럽(페노스칸디아)에는 두께 2~3 km의 거대 빙상이 도시들을 덮습니다(Peltier et al. 2015).",
                "At the next Glacial Maximum (~52×10⁶ km³ extra land ice), global sea level falls -130 to -134 m (Lambeck et al. 2014, PNAS). The Yellow Sea, Doggerland, Beringia, Sundaland, and Sahul emerge as vast land bridges, while 2–3 km Laurentide & Fennoscandian ice sheets bury Canada, NYC, and Northern Europe (Peltier et al. 2015).",
                "次期極大氷河期では約5,200万km³の陸上氷床が蓄積し、海面が-130〜-134m低下(Lambeck et al. 2014)。黄海・ドッガーランド・ベーリング陸橋・スンダランド・サフル大陸が完全陸地化する一方、北米と北欧は厚さ2〜3kmの巨大氷床に覆われます。")
        }
    }

    func terrainHighlights(_ lang: AppLang) -> [String] {
        switch self {
        case .present:
            return [
                pick(lang, "현재 1024×512 실측 지형·대륙붕·삼각주 아틀라스 기반", "Based on 1024×512 terrain, continental shelf & delta atlas", "1024×512地形・大陸棚・デルタ地図ベース"),
                pick(lang, "서해 평균 수심 ~44 m, 북해 도거랜드 ~50 m, 방글라데시·네덜란드 저지대 정밀 반영", "Encodes shallow shelves (Yellow Sea ~44 m, Doggerland ~50 m) & major coastal deltas", "黄海(平均44m)・ドッガーランド・主要低地デルタを反映")
            ]
        case .warming2100:
            return [
                pick(lang, "만조·폭풍해일 침수권 3배 확대 (CoastalDEM, 최대 6.3억 명 노출)", "Coastal flood zone triples (CoastalDEM, up to 630M exposed)", "高潮浸水リスク人口が3倍増（最大6.3億人）"),
                pick(lang, "아열대 건조대 극향 확장 · 연평균 29°C+ 극한 폭염대 확대", "Subtropical arid belt shifts poleward; >29°C heat zones expand", "亜熱帯乾燥帯の極方向拡大・年平均29°C超の猛暑域拡大"),
                pick(lang, "삼각주 지반침하 도시(자카르타·방콕·상하이) 상대 해수면 3~4배 가속", "Delta subsidence amplifies relative SLR 3–4× (Jakarta, Bangkok, Shanghai)", "デルタ地盤沈下都市で相対海面上昇が3〜4倍加速")
            ]
        case .warming2300:
            return [
                pick(lang, "방글라데시·네덜란드·플로리다 남단·메콩/나일 삼각주 광범위 침수", "Deep inundation of Bangladesh, Netherlands, S. Florida, Mekong & Nile deltas", "バングラデシュ・オランダ・フロリダ南部・メコン/ナイル広域浸水"),
                pick(lang, "서남극(WAIS) 및 그린란드 주변부 빙상 붕괴·후퇴 가시화", "West Antarctic & Greenland peripheral ice-sheet retreat", "西南極・グリーンランド縁辺部の氷床後退が顕在化"),
                pick(lang, "서해안 인천·김포·한강 하구 및 상하이·도쿄만 저지대 침수선 내륙 진입", "Incheon/Han River estuary, Shanghai & Tokyo Bay lowlands flooded", "仁川・漢江河口・上海・東京湾の低地へ海進")
            ]
        case .iceFree66m:
            return [
                pick(lang, "플로리다·덴마크·네덜란드·방글라데시·화북평원(상하이·톈진) 대거 수몰", "Florida, Denmark, Netherlands, Bangladesh & North China Plain submerged", "フロリダ・デンマーク・オランダ・バングラデシュ・華北平原が大規模水没"),
                pick(lang, "그린란드·남극 빙상 100% 해빙 → 암석·녹색 극지 대륙 노출", "100% ice-free Greenland & Antarctica exposed as rocky/green continents", "グリーンランド・南極が100%無氷化し陸地が露出"),
                pick(lang, "아마존 저지대 내해화 · 한반도 서해안/낙동강 하구 깊숙이 만입", "Amazon Basin inland sea; deep marine embayments across West Korea", "アマゾン低地の内海化・朝鮮半島西岸の深い湾入")
            ]
        case .iceAgeOnset:
            return [
                pick(lang, "캐나다 허드슨만·스칸디나비아 반도에서 대륙 빙상 핵 성장 개시", "Ice sheet nucleation across Hudson Bay & Scandinavia", "ハドソン湾・スカンジナビア半島で大陸氷床が成長開始"),
                pick(lang, "서해(황해) 북부·보하이만·순다 대륙붕·베링 해협 얕은 바다 육지화 시작", "Northern Yellow Sea, Bohai, Sunda & Bering shelves begin emerging", "黄海北部・スンダ大陸棚・ベーリング海峡が陸地化開始"),
                pick(lang, "고산 빙하(알프스·히말라야·안데스) 설선 하강 및 중위도 건조화", "Alpine/Himalayan snowline drops; mid-latitude climates cool & dry", "高山氷河の雪線低下と中緯度の寒冷・乾燥化")
            ]
        case .iceAgeMax:
            return [
                pick(lang, "서해 완전 육지화(한반도–중국–제주–규슈 육교) · 도거랜드(영국–유럽) 연결", "Yellow Sea fully dry (Korea–China–Japan bridge) & Doggerland (UK–Europe)", "黄海が完全陸地化（韓中日陸橋）・ドッガーランド（英欧連結）"),
                pick(lang, "베링 육교(아시아–북미) · 순다랜드(동남아) · 사훌 대륙(호주–뉴기니) 출현", "Beringia, Sundaland & Sahul mega-landmasses emerge at -130 m", "ベーリング陸橋・スンダランド・サフル大陸が出現"),
                pick(lang, "북미 로렌타이드(뉴욕·토론토)·북유럽 페노스칸디아(오슬로) 2–3 km 빙상 피복", "2–3 km Laurentide (NYC/Toronto) & Fennoscandian (Oslo) ice sheets; East Asia stays dry steppe", "北米ローレンタイド・北欧フェノスカンジアに厚さ2–3kmの氷床（東アジアは乾燥ステップ）")
            ]
        }
    }

    var primaryPaperIds: [String] {
        switch self {
        case .present:     return ["ipcc_ar6", "kulp_strauss_2019", "ganopolski_2016"]
        case .warming2100: return ["ipcc_ar6", "kulp_strauss_2019", "nicholls_2021", "xu_2020"]
        case .warming2300: return ["garbe_2020", "ipcc_ar6", "fretwell_morlighem", "nicholls_2021"]
        case .iceFree66m:  return ["fretwell_morlighem", "garbe_2020", "xu_2020", "ipcc_ar6"]
        case .iceAgeOnset: return ["barker_2025", "ganopolski_2016", "lambeck_2014"]
        case .iceAgeMax:   return ["lambeck_2014", "peltier_2015", "ganopolski_2016", "barker_2025"]
        }
    }
}

// MARK: - Present Cities Future Status & Dossiers

enum FutureCityStatus: String {
    case baseline
    case submerged
    case criticalDefense
    case heatStress
    case iceCovered
    case shelfInland
    case refuge

    var hex: UInt32 {
        switch self {
        case .baseline:        return 0x81D8D0
        case .submerged:       return 0xEF4444
        case .criticalDefense: return 0xF97316
        case .heatStress:      return 0xEAB308
        case .iceCovered:      return 0x38BDF8
        case .shelfInland:     return 0xD97706
        case .refuge:          return 0x10B981
        }
    }

    func label(_ lang: AppLang) -> String {
        switch self {
        case .baseline:        return pick(lang, "현재 기준", "Baseline", "現在基準")
        case .submerged:       return pick(lang, "광역 침수·수몰", "Submerged", "広域浸水・水没")
        case .criticalDefense: return pick(lang, "방조제·이주 필요", "Defense / Retreat", "防潮堤・移転必須")
        case .heatStress:      return pick(lang, "극한 폭염·니치 이탈", "Extreme Heat", "極限猛暑・適域逸脱")
        case .iceCovered:      return pick(lang, "대륙 빙상 피복", "Under Ice Sheet", "大陸氷床に被覆")
        case .shelfInland:     return pick(lang, "해안 후퇴·내륙화", "Inland (Dry Shelf)", "海岸後退・内陸化")
        case .refuge:          return pick(lang, "상대적 안전·피난처", "Climate Refuge", "相対的安全・避難地")
        }
    }
}

enum FutureCityRegion: String, CaseIterable, Identifiable {
    case all, eastAsia, europeAfrica, americasOceania
    var id: String { rawValue }
    func label(_ lang: AppLang) -> String {
        switch self {
        case .all:             return pick(lang, "전 세계 (16)", "Global (16)", "全世界 (16)")
        case .eastAsia:        return pick(lang, "동·동남아", "Asia", "アジア")
        case .europeAfrica:    return pick(lang, "유럽·아프리카", "Europe·Africa", "欧州・アフリカ")
        case .americasOceania: return pick(lang, "미주·오세아니아", "Americas·AU", "米州・豪州")
        }
    }
}

struct FutureCityProjection: Identifiable {
    let id: String
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let countryKo: String
    let countryEn: String
    let countryJa: String
    let region: FutureCityRegion
    let lat: Double
    let lon: Double
    let elevationLabel: String
    let metroPop: String

    let status2100: FutureCityStatus
    let status2300: FutureCityStatus
    let status66m: FutureCityStatus
    let statusIceOnset: FutureCityStatus
    let statusIceMax: FutureCityStatus

    let warming2100Ko: String
    let warming2300Ko: String
    let warming66mKo: String
    let iceAgeOnsetKo: String
    let iceAgeMaxKo: String

    let warmingEn: String
    let iceAgeEn: String

    let paperIds: [String]

    func name(_ lang: AppLang) -> String {
        switch lang { case .ko: return nameKo; case .en: return nameEn; case .ja: return nameJa }
    }
    func country(_ lang: AppLang) -> String {
        switch lang { case .ko: return countryKo; case .en: return countryEn; case .ja: return countryJa }
    }
    func status(for s: FutureClimateScenario) -> FutureCityStatus {
        switch s {
        case .present:     return .baseline
        case .warming2100: return status2100
        case .warming2300: return status2300
        case .iceFree66m:  return status66m
        case .iceAgeOnset: return statusIceOnset
        case .iceAgeMax:   return statusIceMax
        }
    }
    func impact(for s: FutureClimateScenario, lang: AppLang) -> String {
        if lang == .ko {
            switch s {
            case .present:     return "현재 표고 \(elevationLabel) · 광역권 인구 약 \(metroPop). 온난화 또는 빙하기 시나리오를 선택하면 상세 변화를 볼 수 있습니다."
            case .warming2100: return warming2100Ko
            case .warming2300: return warming2300Ko
            case .iceFree66m:  return warming66mKo
            case .iceAgeOnset: return iceAgeOnsetKo
            case .iceAgeMax:   return iceAgeMaxKo
            }
        }
        switch s {
        case .present: return "Elevation \(elevationLabel) · Metro ~\(metroPop)."
        case .warming2100, .warming2300, .iceFree66m: return warmingEn
        case .iceAgeOnset, .iceAgeMax: return iceAgeEn
        }
    }
}

/// 2D Screen-space projected beacon emitted by MetalGlobeRenderer when Future Climate Mode is active
struct FutureCityScreenLabel: Identifiable {
    let id: String
    let cityId: String
    let title: String
    let statusLabel: String
    let position: CGPoint
    let accentHex: UInt32
    let selected: Bool
}

// MARK: - Peer-Reviewed Scientific Paper Reference

struct ScientificPaperRef: Identifiable {
    let id: String
    let citationShort: String
    let authors: String
    let year: String
    let journal: String
    let title: String
    let doi: String
    let findingKo: String
    let findingEn: String

    func finding(_ lang: AppLang) -> String {
        lang == .ko ? findingKo : findingEn
    }
}

// MARK: - Verified Academic Papers & 16 World Cities Catalog

enum FutureClimateCatalog {

    static let papers: [ScientificPaperRef] = [
        ScientificPaperRef(
            id: "ipcc_ar6",
            citationShort: "IPCC AR6 WGI (2021)",
            authors: "Fox-Kemper, B., Hewitt, H. T., Xiao, C., et al.",
            year: "2021",
            journal: "IPCC AR6 Working Group I, Chapter 9 (Cambridge Univ. Press)",
            title: "Ocean, Cryosphere and Sea Level Change",
            doi: "10.1017/9781009157896.011",
            findingKo: "1995–2014 대비 2100년 전 지구 평균 해수면은 저배출(SSP1-1.9) +0.28~0.55 m, 고배출(SSP5-8.5) +0.63~1.01 m 상승하며, 남극 빙상 불안정성(MICI) 발생 시 2100년 ~2 m, 2300년 +1.7~6.8 m(극한 시 >15 m)까지 도달할 수 있음을 정량 평가.",
            findingEn: "Projects global mean sea level rise of 0.28–0.55 m (SSP1-1.9) to 0.63–1.01 m (SSP5-8.5) by 2100, approaching ~2 m under deep ice-sheet instability, and 1.7–6.8 m (or >15 m low-likelihood) by 2300."
        ),
        ScientificPaperRef(
            id: "kulp_strauss_2019",
            citationShort: "Kulp & Strauss (2019)",
            authors: "Kulp, S. A. & Strauss, B. H.",
            year: "2019",
            journal: "Nature Communications 10, 4844",
            title: "New elevation data triple estimates of global vulnerability to sea-level rise and coastal flooding",
            doi: "10.1038/s41467-019-12808-z",
            findingKo: "신경망 기반 CoastalDEM으로 기존 NASA SRTM의 건물·수목 고도 오차를 보정해 연안 침수 취약 인구가 기존 추정보다 3배 많음을 입증. 2050년 연례 홍수권 3억 명, 고배출 2100년 최대 6.3억 명(중국·방글라데시·인도·베트남·인도네시아·태국 집중).",
            findingEn: "Corrected SRTM canopy/building bias with CoastalDEM, tripling global coastal flood exposure estimates: ~300M below annual flood lines by 2050 and up to 630M by 2100 under high emissions, concentrated in Asia."
        ),
        ScientificPaperRef(
            id: "nicholls_2021",
            citationShort: "Nicholls et al. (2021)",
            authors: "Nicholls, R. J., Lincke, D., Hinkel, J., et al.",
            year: "2021",
            journal: "Nature Climate Change 11, 338–342",
            title: "A global analysis of subsidence, relative sea-level change and coastal flood exposure",
            doi: "10.1038/s41558-021-00993-z",
            findingKo: "전 세계 연안 인구가 충적 삼각주에 집중되어 있어 지반침하를 포함한 체감(상대) 해수면 상승 속도가 연 7.8~9.9 mm로 기후 기인 평균(2.5 mm/년)의 3~4배에 달함. 자카르타·방콕·상하이가 대표 위험지이며, 도쿄는 강력한 지하수 규제로 침하를 억제한 성공 사례로 제시.",
            findingEn: "Shows coastal populations experience relative sea-level rise of 7.8–9.9 mm/yr (3–4× global climate mean) due to alluvial delta subsidence—highlighting Jakarta, Bangkok, Shanghai, and Tokyo's groundwater regulation success."
        ),
        ScientificPaperRef(
            id: "garbe_2020",
            citationShort: "Garbe et al. (2020)",
            authors: "Garbe, J., Albrecht, T., Levermann, A., Donges, J. F. & Winkelmann, R.",
            year: "2020",
            journal: "Nature 585, 538–544",
            title: "The hysteresis of the Antarctic Ice Sheet",
            doi: "10.1038/s41586-020-2727-5",
            findingKo: "남극 빙상 전체의 다중 안정성·히스테리시스 곡선을 최초 규명. 약 +2°C 지속 온난화에서 서남극(WAIS)의 비가역 붕괴가 촉발되고, +6~9°C 이상에서는 동남극 분지까지 연쇄 붕괴하며, 이후 기온을 산업화 이전으로 되돌려도 빙상이 원상 복구되지 않음을 입증.",
            findingEn: "Mapped Antarctic Ice Sheet hysteresis: sustained ~2°C warming commits West Antarctica to irreversible collapse and higher thresholds destabilize East Antarctic basins—remaining ice-free even if temperatures later return."
        ),
        ScientificPaperRef(
            id: "fretwell_morlighem",
            citationShort: "Fretwell (2013) & Morlighem (2017)",
            authors: "Fretwell, P. et al. (Bedmap2) / Morlighem, M. et al. (BedMachine v3)",
            year: "2013 / 2017",
            journal: "The Cryosphere 7:375–393 / Geophys. Res. Lett. 44:11051–11061",
            title: "Bedmap2 Antarctic bed topography & BedMachine v3 Greenland ice thickness",
            doi: "10.5194/tc-7-375-2013 · 10.1002/2017GL074954",
            findingKo: "남극(Bedmap2)과 그린란드(BedMachine v3) 빙하 하부 지형을 정밀 측정하여 완전 해빙 시 해수면 상승 잠재량을 남극 ~58.3 m, 그린란드 ~7.4 m, 산악빙하 ~0.4 m(합계 약 +66 m)로 정밀 산정. 그린란드 해저 깊은 협곡을 통한 온수 침투 취약성도 규명.",
            findingEn: "Bedmap2 and BedMachine v3 quantify full ice-sheet sea-level equivalents: Antarctica ~58.3 m + Greenland ~7.4 m + mountain glaciers ~0.4 m ≈ +66 m total Ice-Free Earth rise."
        ),
        ScientificPaperRef(
            id: "xu_2020",
            citationShort: "Xu et al. (2020)",
            authors: "Xu, C., Kohler, T. A., Lenton, T. M., Svenning, J.-C. & Scheffer, M.",
            year: "2020",
            journal: "PNAS 117(21), 11350–11355",
            title: "Future of the human climate niche",
            doi: "10.1073/pnas.1910114117",
            findingKo: "지난 6,000년간 인류 문명·농업이 연평균 기온 11~15°C의 좁은 '기후 니치'에 집중되어 왔음을 분석. 고배출 경로에서 향후 50년 내 기후대가 지난 6,000년보다 더 크게 이동해 10억~30억 명이 역사적 적합 기후권 밖(연평균 >29°C 극한 폭염대)에 놓일 수 있음을 경고.",
            findingEn: "Demonstrates humanity clustered in an 11–15°C mean annual temperature niche for 6,000 years; under high emissions, 1–3 billion people could experience >29°C mean annual heat by 2070 without migration or mitigation."
        ),
        ScientificPaperRef(
            id: "ganopolski_2016",
            citationShort: "Ganopolski et al. (2016)",
            authors: "Ganopolski, A., Winkelmann, R. & Schellnhuber, H. J.",
            year: "2016",
            journal: "Nature 529, 200–203",
            title: "Critical insolation–CO₂ relation for diagnosing past and future glacial inception",
            doi: "10.1038/nature16494",
            findingKo: "북반구 여름 일사량과 대기 CO₂ 임계 관계식으로 과거 8번의 빙하기 개시를 재현. 자연적으로도 현 홀로세 간빙기는 이례적으로 길어(~5만 년) 빙기 진입이 늦은데, 인류의 500 PgC 누적 배출만으로도 차기 빙하기 1주기가 건너뛰어지고 1,000 PgC 시 약 10만 년 지연됨을 규명.",
            findingEn: "Derived the insolation–CO₂ threshold law for glacial inception: even 500 PgC cumulative human carbon skips the next glacial cycle, while 1,000 PgC postpones glaciation by ~100,000 years."
        ),
        ScientificPaperRef(
            id: "barker_2025",
            citationShort: "Barker et al. (2025)",
            authors: "Barker, S., Lisiecki, L. E., Tzedakis, P. C., et al.",
            year: "2025",
            journal: "Science 387, eabp8425",
            title: "Distinct roles for precession, obliquity, and eccentricity in Pleistocene 100-kyr glacial cycles",
            doi: "10.1126/science.abp8425",
            findingKo: "100만 년 심해 유공충 산소 동위원소 기록에서 세차운동(2.1만 년)과 자전축 경사(4.1만 년)의 역할을 분리 규명. 인위적 온실가스 교란이 없다면 자연 궤도 역학상 차기 빙하기 개시 시점이 약 10,000~11,000년 뒤로 예측됨을 제시.",
            findingEn: "Disentangled precession and obliquity over 1 Myr of marine records, showing natural orbital pacing would initiate the next ice age in ~10–11 kyr absent anthropogenic greenhouse forcing."
        ),
        ScientificPaperRef(
            id: "lambeck_2014",
            citationShort: "Lambeck et al. (2014)",
            authors: "Lambeck, K., Rouby, H., Purcell, A., Sun, Y. & Sambridge, M.",
            year: "2014",
            journal: "PNAS 111(43), 15296–15303",
            title: "Sea level and global ice volumes from the Last Glacial Maximum to the Holocene",
            doi: "10.1073/pnas.1411762111",
            findingKo: "전 세계 약 1,000개 고해수면 관측 역산으로 최종 빙기 극대기(LGM, 29–21 ka) 해수면이 현재보다 약 -130~-134 m 낮았고, 현재보다 약 5,200만 km³ 많은 대륙 빙상이 존재했음을 정밀 복원. 차기 극대 빙하기 해안선·육교(서해·도거랜드·베링·순다·사훌) 재구성의 핵심 근거.",
            findingEn: "Inverted ~1,000 paleo-sea-level records showing LGM oceans stood -130 to -134 m lower (~52×10⁶ km³ extra land ice)—establishing the physical baseline for Glacial Maximum coastlines and land bridges."
        ),
        ScientificPaperRef(
            id: "peltier_2015",
            citationShort: "Peltier et al. (2015)",
            authors: "Peltier, W. R., Argus, D. F. & Drummond, R.",
            year: "2015",
            journal: "J. Geophys. Res. Solid Earth 120, 450–487",
            title: "Space geodesy constrains ice age terminal deglaciation: The global ICE-6G_C (VM5a) model",
            doi: "10.1002/2014JB011176",
            findingKo: "GPS·GRACE 위성 측지 자료로 빙하기 거대 빙상 분포(ICE-6G_C)를 정밀 제약. 북미 로렌타이드 빙상(토론토·뉴욕 부근 남하, 두께 2–3 km)과 북유럽 페노스칸디아 빙상(오슬로·스톡홀름 매몰)의 비대칭 분포 및 빙하 지각 평형 융기(GIA)를 규명.",
            findingEn: "Space-geodesy-constrained ICE-6G_C reconstruction of asymmetric LGM ice sheets—2–3 km Laurentide dome reaching NYC/Toronto and Fennoscandian dome over Scandinavia while East Asia stayed largely ice-free."
        )
    ]

    static func paper(id: String) -> ScientificPaperRef? {
        papers.first(where: { $0.id == id })
    }

    static let cities: [FutureCityProjection] = [
        // --- EAST & SOUTHEAST ASIA ---
        FutureCityProjection(
            id: "seoul", nameKo: "서울 · 인천", nameEn: "Seoul · Incheon", nameJa: "ソウル・仁川",
            countryKo: "대한민국", countryEn: "South Korea", countryJa: "大韓民国",
            region: .eastAsia, lat: 37.56, lon: 126.98, elevationLabel: "인천·김포 2–9 m / 도심 38 m", metroPop: "2,600만",
            status2100: .criticalDefense, status2300: .criticalDefense, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "해수면 +1 m 및 태풍 폭풍해일 결합 시 인천 송도·영종도·김포·한강 하구 저지대의 침수 위험이 크게 증가하며 대형 조석 방벽·배수 펌프 증설이 필수적입니다.",
            warming2300Ko: "+12 m 상승 시 인천공항·송도·김포평야·여의도·잠실 등 한강 하구 저지대가 상시 침수되어 바다가 서울 서부 깊숙이 밀려들며, 도심은 북한산·남산 주변 고지대로 재편됩니다.",
            warming66mKo: "+66 m 완전 해빙 시 한강 유역과 경기 서부·호남평야가 거대한 서해 내만으로 잠겨 서울 저지대 대부분이 수몰되고, 백두대간 및 관악·북한산 능선이 섬·반도 지형으로 남습니다.",
            iceAgeOnsetKo: "해수면 -45 m 하강 시 평균 수심 44 m인 서해(황해) 북부·중부가 광범위하게 드러나 인천·경기 앞바다가 습지·초원 평야로 바뀌고 기온이 약 3.5°C 하락합니다.",
            iceAgeMaxKo: "해수면 -130 m 극대 빙하기에는 서해 전체가 완전히 마른 육지(황하–한강 대평원)가 되어 중국 산둥반도·일본 규슈와 육로로 연결됩니다. 동아시아는 건조한 대륙풍 덕분에 빙상에 덮이지 않고 영구동토·한랭 스텝 내륙 도시가 됩니다.",
            warmingEn: "Incheon, Gimpo, and Han River estuary lowlands face severe storm-surge flooding at +1–12 m and deep inland embayment at +66 m.",
            iceAgeEn: "Yellow Sea (~44 m avg depth) dries completely at -130 m, turning Seoul–Incheon into an ice-free cold-steppe inland hub linked by land to China and Kyushu.",
            paperIds: ["kulp_strauss_2019", "ipcc_ar6", "lambeck_2014", "peltier_2015"]
        ),
        FutureCityProjection(
            id: "busan", nameKo: "부산", nameEn: "Busan", nameJa: "釜山",
            countryKo: "대한민국", countryEn: "South Korea", countryJa: "大韓民国",
            region: .eastAsia, lat: 35.18, lon: 129.07, elevationLabel: "낙동강 삼각주 2–8 m", metroPop: "770만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "강서구·명지·김해 낙동강 삼각주와 해운대·광안리 해안 저지대가 +1 m 해수면 상승 + 초대형 태풍 해일에 직접 노출됩니다.",
            warming2300Ko: "+12 m 시 낙동강 삼각주 평야와 부산항 북항·신항 전역이 영구 침수되고 금정산·황령산 산지 기슭으로 시가지가 축소됩니다.",
            warming66mKo: "+66 m 시 낙동강 하구가 내륙 깊숙이 거대 협만으로 변하며 부산 해안 평지와 항만 인프라가 완전히 수몰됩니다.",
            iceAgeOnsetKo: "-45 m 하강 시 남해안 다도해와 거제·가덕도가 육지로 이어지며 대한해협 폭이 크게 좁아집니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 대한해협이 거의 닫혀 한반도–쓰시마–규슈를 잇는 좁은 해협 또는 육교가 형성되고, 부산은 동해(울릉분지)를 굽어보는 한랭 연안 고지대가 됩니다.",
            warmingEn: "Nakdong River Delta and port infrastructure face escalating typhoon surge risk (+1 m) and permanent inundation at +12 to +66 m.",
            iceAgeEn: "Korea Strait narrows drastically to near-landbridge width with Kyushu at -130 m as South Sea shelves emerge.",
            paperIds: ["ipcc_ar6", "kulp_strauss_2019", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "tokyo", nameKo: "도쿄", nameEn: "Tokyo", nameJa: "東京",
            countryKo: "일본", countryEn: "Japan", countryJa: "日本",
            region: .eastAsia, lat: 35.68, lon: 139.77, elevationLabel: "동부 0 m 지대 (-1~4 m)", metroPop: "3,700만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "고토·에도가와 등 도쿄 동부 '제로미터 지대'에 수백만 명이 거주합니다. 과거 지하수 규제로 지반침하를 성공적으로 막았으나(Nicholls et al. 2021), +1 m 이상 해수면 상승과 슈퍼 태풍 해일 방어가 핵심 과제입니다.",
            warming2300Ko: "+12 m 시 도쿄만 연안 간토 평야 남부(요코하마·지바·긴자·아사쿠사)가 대규모 침수되어 도시는 무사시노 대지(표고 30–50 m) 서부로 후퇴합니다.",
            warming66mKo: "+66 m 완전 해빙 시 간토 평야 중심부가 조몬 해진기보다 훨씬 넓은 거대 내해로 잠기고, 도쿄 대도시권의 대부분이 수몰됩니다.",
            iceAgeOnsetKo: "-45 m 시 도쿄만 대부분이 육지화되어 아라카와·도네강이 합류하는 거대 하천 계곡이 형성됩니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 도쿄만이 완전한 평야가 되고 혼슈–규슈–시코쿠가 하나로 연결되며, 일본 알프스에는 산악 빙하가 발달합니다.",
            warmingEn: "Tokyo's eastern zero-meter wards rely on super-levees after halting groundwater subsidence (Nicholls 2021); +12–66 m floods the southern Kanto Plain.",
            iceAgeEn: "Tokyo Bay dries into an alluvial valley at -130 m while Honshu, Shikoku, and Kyushu fuse into a single landmass.",
            paperIds: ["nicholls_2021", "kulp_strauss_2019", "ipcc_ar6", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "shanghai", nameKo: "상하이", nameEn: "Shanghai", nameJa: "上海",
            countryKo: "중국", countryEn: "China", countryJa: "中国",
            region: .eastAsia, lat: 31.23, lon: 121.47, elevationLabel: "양쯔 삼각주 평균 4 m", metroPop: "2,900만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "CoastalDEM(Kulp & Strauss 2019) 기준 세계 최대 침수 노출 인구 집중지 중 하나. 양쯔강 삼각주의 자연·인위적 지반침하와 +1 m 해수면 상승이 결합해 막대한 제방 보강이 요구됩니다.",
            warming2300Ko: "+12 m 상승 시 상하이 전역과 장쑤성·저장성 연안 평야가 완전히 수몰되어 양쯔강 하구가 난징 부근 내륙으로 수백 km 후퇴합니다.",
            warming66mKo: "+66 m 완전 해빙 시 상하이·톈진·베이징 동부를 포함한 거대한 화북평원 전체가 바다로 잠겨 중국 동부 해안선이 산시성·허난성 산지까지 물러납니다.",
            iceAgeOnsetKo: "-45 m 하강 시 동중국해 대륙붕이 드러나 상하이 동쪽 해안선이 수백 km 동쪽으로 전진합니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 동중국해·황해 전체가 광활한 육지가 되어 상하이는 해안에서 약 500 km 떨어진 완전 내륙 대평원 도시로 변모합니다.",
            warmingEn: "At ~4 m mean elevation with delta subsidence, Shanghai ranks among the world's highest-exposure megacities (Kulp & Strauss 2019); +66 m floods the entire North China Plain.",
            iceAgeEn: "East China Sea shelf dries out at -130 m, pushing the coastline ~500 km eastward across a vast dry continental plain.",
            paperIds: ["kulp_strauss_2019", "nicholls_2021", "fretwell_morlighem"]
        ),
        FutureCityProjection(
            id: "dhaka", nameKo: "다카 (방글라데시)", nameEn: "Dhaka · Ganges Delta", nameJa: "ダッカ（ガンジスデルタ）",
            countryKo: "방글라데시", countryEn: "Bangladesh", countryJa: "バングラデシュ",
            region: .eastAsia, lat: 23.81, lon: 90.41, elevationLabel: "갠지스 삼각주 2–6 m", metroPop: "2,300만",
            status2100: .submerged, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .refuge, statusIceMax: .shelfInland,
            warming2100Ko: "방글라데시 국토의 상당 부분이 만조 수위 1–2 m 이내이며(Kulp & Strauss 2019), 극한 습구온도 폭염(Xu et al. 2020)과 사이클론 해일이 겹쳐 수천만 명의 기후 이주가 우려됩니다.",
            warming2300Ko: "+12 m 상승 시 방글라데시 국토의 70% 이상과 다카·콜카타가 영구 수몰되어 벵골만이 히말라야 산기슭 앞까지 북상합니다.",
            warming66mKo: "+66 m 완전 해빙 시 갠지스–브라마푸트라 대삼각주 전체가 소멸해 방글라데시 전역과 인도 서벵골이 거대한 해양 분지로 바뀝니다.",
            iceAgeOnsetKo: "-45 m 하강 시 벵골만 북부 대륙붕이 노출되며 몬순 강우가 약화되어 다소 건조하고 서늘한 기후가 됩니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 빙상 영향 없이 온화한 아열대 피난처 역할을 하며 해안선이 남쪽으로 확장됩니다.",
            warmingEn: "Faces severe compounding sea-level flooding (Kulp & Strauss 2019) and extreme >29°C heat stress (Xu et al. 2020); +12–66 m submerges most of Bangladesh.",
            iceAgeEn: "Remains ice-free with drier monsoon climate as northern Bay of Bengal shelves emerge southward.",
            paperIds: ["kulp_strauss_2019", "xu_2020", "ipcc_ar6"]
        ),
        FutureCityProjection(
            id: "bangkok", nameKo: "방콕", nameEn: "Bangkok", nameJa: "バンコク",
            countryKo: "태국", countryEn: "Thailand", countryJa: "タイ",
            region: .eastAsia, lat: 13.76, lon: 100.50, elevationLabel: "차오프라야 삼각주 1.5 m", metroPop: "1,100만",
            status2100: .submerged, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "평균 표고 1.5 m의 연약 점토 삼각주와 지반침하가 겹쳐(Nicholls et al. 2021; Kulp & Strauss 2019), 2050–2100년 사이 도심 핵심부가 상시 연안 홍수 수위 아래로 내려갑니다.",
            warming2300Ko: "+12 m 상승 시 방콕과 차오프라야 평야 전체, 그리고 베트남 메콩 삼각주(호치민)가 완전히 바닷속으로 사라집니다.",
            warming66mKo: "+66 m 시 태국만이 내륙 깊숙이 확장되어 중부 태국과 캄보디아 저지대가 거대한 열대 내해가 됩니다.",
            iceAgeOnsetKo: "-45 m 하강 시 평균 수심 45 m인 태국만 대부분이 육지화되어 방콕은 내륙 하천 도시가 됩니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 태국만·남중국해·자바해가 합쳐진 거대 '순다랜드(Sundaland)' 아대륙이 출현해, 방콕에서 보르네오·자바까지 육로로 연결됩니다.",
            warmingEn: "At 1.5 m elevation with historic subsidence, Bangkok falls below annual flood lines by mid-to-late century (Kulp & Strauss 2019; Nicholls 2021).",
            iceAgeEn: "Gulf of Thailand dries into the giant Sundaland subcontinent at -130 m, linking Thailand, Sumatra, Java, and Borneo by land.",
            paperIds: ["nicholls_2021", "kulp_strauss_2019", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "jakarta", nameKo: "자카르타", nameEn: "Jakarta", nameJa: "ジャカルタ",
            countryKo: "인도네시아", countryEn: "Indonesia", countryJa: "インドネシア",
            region: .eastAsia, lat: -6.21, lon: 106.85, elevationLabel: "북부 해안 -2~3 m", metroPop: "3,400만",
            status2100: .submerged, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "지하수 과다 취수로 세계에서 가장 빠르게 침하하는 메가시티로(Nicholls et al. 2021), 북부 해안 상당수가 이미 해수면 아래입니다. 이 위기가 보르네오 누산타라 수도 이전을 촉발했습니다.",
            warming2300Ko: "+12 m 상승 시 자카르타 북부·중부 전역과 자바섬 북안·수마트라 동부 저지대가 영구 수몰됩니다.",
            warming66mKo: "+66 m 시 인도네시아 군도의 저지대 평야가 대거 수몰되고 화산 산지들만 좁은 섬으로 남습니다.",
            iceAgeOnsetKo: "-45 m 하강 시 얕은 자바해가 드러나 자바섬과 수마트라·보르네오가 거대한 육지로 이어지기 시작합니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 순다랜드(Sundaland) 육지화로 자카르타가 바다에서 수백 km 떨어진 내륙 사바나 지대로 바뀝니다.",
            warmingEn: "World's fastest-sinking coastal megacity due to groundwater extraction (Nicholls 2021), already driving Indonesia's capital relocation.",
            iceAgeEn: "Java Sea drains into Sundaland at -130 m, merging Java, Sumatra, and Borneo into mainland Southeast Asia.",
            paperIds: ["nicholls_2021", "kulp_strauss_2019", "lambeck_2014"]
        ),

        // --- EUROPE & AFRICA ---
        FutureCityProjection(
            id: "amsterdam", nameKo: "암스테르담", nameEn: "Amsterdam", nameJa: "アムステルダム",
            countryKo: "네덜란드", countryEn: "Netherlands", countryJa: "オランダ",
            region: .europeAfrica, lat: 52.37, lon: 4.90, elevationLabel: "간척지 평균 -2 m", metroPop: "250만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "국토의 1/3이 해수면 아래이며 세계 최고 수준의 델타 워크스 방조제로 방어 중이나, +1~2 m 이상에서는 초대형 북해 댐(NEED 구상) 또는 내륙 이주 논의가 현실화됩니다(IPCC AR6).",
            warming2300Ko: "+12 m 상승 시 기존 제방 한계를 완전히 초과해 네덜란드·벨기에 플랑드르·덴마크 대부분이 북해로 잠깁니다.",
            warming66mKo: "+66 m 완전 해빙 시 암스테르담·로테르담·코펜하겐·함부르크·베를린 북부까지 북유럽 대평원이 광활한 바다로 변합니다.",
            iceAgeOnsetKo: "-45 m 하강 시 북해 남부 '도거랜드(Doggerland)'가 드러나며 네덜란드와 영국 동부가 육지로 연결됩니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 페노스칸디아 빙상이 북독일·덴마크·북해 북부 바로 코앞까지 내려오고, 암스테르담 일대는 빙하 전방의 동토 툰드라·도거랜드 대평원이 됩니다.",
            warmingEn: "Already -2 m below sea level behind Delta Works; +1–2 m demands extreme engineering while +12–66 m inundates the Netherlands and Northern European Plain.",
            iceAgeEn: "North Sea drains into Doggerland connecting directly to Britain, sitting just south of the Fennoscandian ice margin.",
            paperIds: ["ipcc_ar6", "fretwell_morlighem", "lambeck_2014", "peltier_2015"]
        ),
        FutureCityProjection(
            id: "london", nameKo: "런던", nameEn: "London", nameJa: "ロンドン",
            countryKo: "영국", countryEn: "United Kingdom", countryJa: "イギリス",
            region: .europeAfrica, lat: 51.51, lon: -0.13, elevationLabel: "템스 하구 5–11 m", metroPop: "1,480만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "템스 배리어(Thames Barrier)의 설계 수명과 방어 한계가 2070–2100년경 도래하여 신형 하구 대방조제 건설이 필수적입니다(IPCC AR6).",
            warming2300Ko: "+12 m 상승 시 웨스트민스터·시티오브런던·카나리워프 등 템스강 유역 핵심 도심이 영구 침수됩니다.",
            warming66mKo: "+66 m 완전 해빙 시 런던과 잉글랜드 동부(펜스·이스트앵글리아) 전체가 수몰되고, 영국은 웨일스·스코틀랜드·페나인 산지 중심의 다도해로 축소됩니다.",
            iceAgeOnsetKo: "-45 m 하강 시 영국해협과 북해가 마르며 브리튼 섬이 유럽 대륙과 다시 육지로 이어집니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 영국-아일랜드 빙상이 런던 바로 북쪽(잉글랜드 중부)까지 남하하고, 런던은 도거랜드 툰드라와 빙하 경계에 인접한 극한 한랭지대가 됩니다(Peltier et al. 2015).",
            warmingEn: "Thames estuary requires next-generation surge barriers by late century; +12–66 m floods central London and eastern England.",
            iceAgeEn: "English Channel and North Sea drain into Doggerland while the British–Irish Ice Sheet advances to just north of London (Peltier 2015).",
            paperIds: ["ipcc_ar6", "fretwell_morlighem", "peltier_2015", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "venice", nameKo: "베네치아", nameEn: "Venice", nameJa: "ヴェネツィア",
            countryKo: "이탈리아", countryEn: "Italy", countryJa: "イタリア",
            region: .europeAfrica, lat: 45.44, lon: 12.32, elevationLabel: "석호 평균 1 m", metroPop: "26만 (포 평원 1,600만)",
            status2100: .submerged, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "석호 표고 ~1 m와 자연 침하가 결합해 +0.6~1.0 m 상승 시 MOSE 이동식 방조제를 연중 대부분 닫아야 해 석호 생태계와 항만 기능이 마비됩니다(IPCC AR6).",
            warming2300Ko: "+12 m 상승 시 베네치아 전역과 이탈리아 포(Po) 평원 동부가 아드리아해로 영구 편입됩니다.",
            warming66mKo: "+66 m 완전 해빙 시 포 평원 전체가 밀라노 인근 알프스 기슭까지 거대한 아드리아 내해로 잠깁니다.",
            iceAgeOnsetKo: "-45 m 하강 시 얕은 북부 아드리아해가 드러나 석호가 육지로 바뀝니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 아드리아해 북부 절반이 거대한 '포 대평원'으로 육지화되고, 북쪽 알프스에서는 강력한 산악 빙하가 평원 경계까지 밀려 내려옵니다.",
            warmingEn: "At ~1 m elevation, +1 m overwhelms MOSE lagoon barriers; +12–66 m turns the entire Po Valley into an Adriatic embayment.",
            iceAgeEn: "Northern Adriatic drains completely into an extended Po Valley plain bordered by expanded Alpine glaciers.",
            paperIds: ["ipcc_ar6", "kulp_strauss_2019", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "cairo", nameKo: "카이로 (나일 삼각주)", nameEn: "Cairo · Nile Delta", nameJa: "カイロ（ナイルデルタ）",
            countryKo: "이집트", countryEn: "Egypt", countryJa: "エジプト",
            region: .europeAfrica, lat: 30.04, lon: 31.24, elevationLabel: "나일 삼각주 1–23 m", metroPop: "2,200만",
            status2100: .heatStress, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .refuge, statusIceMax: .refuge,
            warming2100Ko: "해수면 +1 m로 알렉산드리아·나일 삼각주 북부 비옥 농경지가 염수화·침수되며(Kulp & Strauss 2019), 극한 폭염으로 인류 기후 니치(>29°C) 이탈 위험이 급증합니다(Xu et al. 2020).",
            warming2300Ko: "+12 m 상승 시 나일 삼각주 대부분이 지중해로 잠겨 이집트 식량 생산의 심장부가 소멸하고 해안선이 카이로 북부까지 밀려옵니다.",
            warming66mKo: "+66 m 완전 해빙 시 지중해 바닷물이 나일 계곡을 따라 카이로를 완전히 덮고 상이집트 깊숙이 침투합니다.",
            iceAgeOnsetKo: "-45 m 하강 시 지중해 해안선이 북쪽으로 후퇴하며 기온이 낮아져 극한 폭염 스트레스가 완화됩니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 더 건조한 사하라가 확장되지만, 나일강 본류 유역은 북반구 빙상에서 벗어난 핵심 인류 거주 회랑으로 유지됩니다.",
            warmingEn: "Faces severe Nile Delta salinization/flooding (Kulp & Strauss 2019) plus >29°C extreme heat stress (Xu et al. 2020); +66 m floods up the Nile Valley.",
            iceAgeEn: "Cooler Mediterranean coast expands northward while the Nile corridor remains an ice-free habitable refuge.",
            paperIds: ["xu_2020", "kulp_strauss_2019", "ipcc_ar6"]
        ),
        FutureCityProjection(
            id: "oslo", nameKo: "오슬로", nameEn: "Oslo", nameJa: "オスロ",
            countryKo: "노르웨이", countryEn: "Norway", countryJa: "ノルウェー",
            region: .europeAfrica, lat: 59.91, lon: 10.75, elevationLabel: "피오르드 10–150 m (지각 융기)", metroPop: "110만",
            status2100: .refuge, status2300: .refuge, status66m: .criticalDefense,
            statusIceOnset: .iceCovered, statusIceMax: .iceCovered,
            warming2100Ko: "과거 빙하기 이후 계속되는 빙하 지각 평형 융기(GIA, 연 +4–5 mm)가 해수면 상승을 상당 부분 상쇄하며, 온난화 시대 북방 기후 피난처로 부상합니다(Xu et al. 2020; Peltier et al. 2015).",
            warming2300Ko: "+12 m 상승 시 해안 항만 저지대는 침수되지만 배후 구릉지와 온화해진 북유럽 기후 덕분에 거주 적성이 높게 유지됩니다.",
            warming66mKo: "+66 m 시 오슬로 피오르드 저지대 도심은 잠기지만 노르웨이 고원 내륙은 온대 기후대의 주요 정착지가 됩니다.",
            iceAgeOnsetKo: "빙하기 개시(+1만~5만 년) 시 스칸디나비아 산맥에서 가장 먼저 빙상이 자라나 오슬로 피오르드를 향해 빙하가 전진합니다(Ganopolski et al. 2016).",
            iceAgeMaxKo: "극대 빙하기에는 두께 2~3 km의 거대한 페노스칸디아 빙상(Fennoscandian Ice Sheet) 아래 도시 전체가 완전히 매몰되고, 지각이 수백 m 눌려 내려앉습니다(Peltier et al. 2015).",
            warmingEn: "Post-glacial crustal rebound (GIA) offsets near-term sea-level rise, positioning Scandinavia as a northern climate refuge (Xu 2020).",
            iceAgeEn: "Completely buried beneath the 2–3 km thick Fennoscandian Ice Sheet during glacial onset and maximum (Ganopolski 2016; Peltier 2015).",
            paperIds: ["ganopolski_2016", "peltier_2015", "xu_2020", "barker_2025"]
        ),

        // --- AMERICAS & OCEANIA ---
        FutureCityProjection(
            id: "newyork", nameKo: "뉴욕", nameEn: "New York", nameJa: "ニューヨーク",
            countryKo: "미국", countryEn: "United States", countryJa: "アメリカ",
            region: .americasOceania, lat: 40.71, lon: -74.01, elevationLabel: "맨해튼 남단 2–10 m", metroPop: "2,000만",
            status2100: .criticalDefense, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .iceCovered,
            warming2100Ko: "북미 대서양 연안은 빙하기 이후 지각 침강(GIA)과 걸프 스트림 약화로 전 지구 평균보다 해수면이 더 빠르게 올라(IPCC AR6), 샌디급 폭풍해일 방어를 위한 초대형 방벽이 필수적입니다.",
            warming2300Ko: "+12 m 상승 시 로어 맨해튼·브루클린·퀸즈·JFK/라과디아 공항·뉴저지 연안이 영구 침수됩니다.",
            warming66mKo: "+66 m 완전 해빙 시 뉴욕·보스턴·필라델피아·워싱턴 D.C.를 포함한 미국 대서양 연안 평야 전체가 대서양에 잠기고 자유의 여신상도 발밑부터 잠깁니다.",
            iceAgeOnsetKo: "-45 m 하강 시 롱아일랜드 앞 대서양 대륙붕이 드러나고 겨울 기후가 아북극권으로 급랭합니다.",
            iceAgeMaxKo: "극대 빙하기에는 북미 로렌타이드 빙상(Laurentide Ice Sheet)의 최남단 종퇴석(현재 롱아일랜드·스태튼아일랜드 형성!)이 정확히 뉴욕 도심을 직격해 거대한 빙벽이 맨해튼을 덮습니다(Peltier et al. 2015).",
            warmingEn: "Experiences above-average regional SLR from glacial forebulge subsidence; +12–66 m submerges Manhattan and the entire US Atlantic Coastal Plain.",
            iceAgeEn: "Directly hit by the southern terminus of the Laurentide Ice Sheet (which built Long Island's terminal moraine; Peltier 2015).",
            paperIds: ["ipcc_ar6", "garbe_2020", "peltier_2015", "fretwell_morlighem"]
        ),
        FutureCityProjection(
            id: "miami", nameKo: "마이애미 (플로리다)", nameEn: "Miami · Florida", nameJa: "マイアミ（フロリダ）",
            countryKo: "미국", countryEn: "United States", countryJa: "アメリカ",
            region: .americasOceania, lat: 25.76, lon: -80.19, elevationLabel: "다공성 석회암 1–2 m", metroPop: "620만",
            status2100: .submerged, status2300: .submerged, status66m: .submerged,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "해발 2 m 미만의 다공성 석회암(oölitic limestone) 지반 위에 세워져 있어 방조제를 쌓아도 바닷물이 땅밑으로 스며듭니다. +1~2 m만으로도 상수도 염수화 및 상시 침수가 발생합니다(IPCC AR6).",
            warming2300Ko: "+12 m 상승 시 마이애미·에버글레이즈·플로리다 남부 절반이 대서양과 멕시코만 속으로 완전히 사라집니다.",
            warming66mKo: "+66 m 완전 해빙 시 플로리다 반도 전체와 미국 걸프만 연안(뉴올리언스·휴스턴)이 지도에서 완전히 지워집니다(Fretwell et al. 2013).",
            iceAgeOnsetKo: "-45 m 하강 시 플로리다 서부 멕시코만 대륙붕과 바하마 대지가 넓게 드러나 반도 폭이 두 배로 넓어집니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 플로리다 반도가 현재의 2배 면적으로 확장되고, 북쪽 로렌타이드 빙상을 피해 온화한 아열대 기후 피난처가 됩니다.",
            warmingEn: "Built on porous limestone (~2 m elevation) that defeats seawalls; +1–2 m triggers chronic flooding and +12–66 m erases the Florida Peninsula.",
            iceAgeEn: "Florida doubles in width at -130 m as Gulf shelves and the Bahama Banks emerge, serving as a warm glacial refuge.",
            paperIds: ["ipcc_ar6", "kulp_strauss_2019", "fretwell_morlighem", "lambeck_2014"]
        ),
        FutureCityProjection(
            id: "toronto", nameKo: "토론토", nameEn: "Toronto", nameJa: "トロント",
            countryKo: "캐나다", countryEn: "Canada", countryJa: "カナダ",
            region: .americasOceania, lat: 43.65, lon: -79.38, elevationLabel: "내륙 오대호 76 m", metroPop: "670만",
            status2100: .refuge, status2300: .refuge, status66m: .refuge,
            statusIceOnset: .iceCovered, statusIceMax: .iceCovered,
            warming2100Ko: "표고 76 m의 담수 오대호 연안에 위치해 해수면 상승에서 완전히 자유롭고, 기후대 북상(Xu et al. 2020)으로 21세기 핵심 북미 기후 피난처로 꼽힙니다.",
            warming2300Ko: "+12 m 해수면 상승에도 직접 침수 피해가 없으며, 온화해진 북방 곡창·수자원 거점 역할을 합니다.",
            warming66mKo: "+66 m 완전 해빙 지구에서도 세인트로렌스 내해와 인접한 고지대 담수 도시로 살아남아 북미의 중심지가 됩니다.",
            iceAgeOnsetKo: "빙하기 개시 시 허드슨만에서 발원한 로렌타이드 빙상이 캐나다 순상지를 타고 오대호 북단으로 빠르게 남하합니다(Ganopolski et al. 2016).",
            iceAgeMaxKo: "극대 빙하기에는 두께 2 km 이상의 로렌타이드 대륙 빙상이 오대호와 토론토 전체를 완전히 덮어 100% 거주 불가능한 빙하 세계로 바뀝니다(Peltier et al. 2015).",
            warmingEn: "At 76 m elevation on freshwater Great Lakes, Toronto is a premier warming-era refuge as the human climate niche shifts north (Xu 2020).",
            iceAgeEn: "Completely buried under >2 km of Laurentide continental ice during the Glacial Maximum (Peltier 2015).",
            paperIds: ["xu_2020", "ganopolski_2016", "peltier_2015"]
        ),
        FutureCityProjection(
            id: "sydney", nameKo: "시드니", nameEn: "Sydney", nameJa: "シドニー",
            countryKo: "호주", countryEn: "Australia", countryJa: "オーストラリア",
            region: .americasOceania, lat: -33.87, lon: 151.21, elevationLabel: "사암 구릉 15–60 m", metroPop: "540만",
            status2100: .heatStress, status2300: .criticalDefense, status66m: .criticalDefense,
            statusIceOnset: .shelfInland, statusIceMax: .shelfInland,
            warming2100Ko: "해안 사암 구릉 지형 덕분에 저지대 삼각주보다 직접 침수는 덜하지만, 본다이·보타니만 공항 저지대 침식과 극한 산불·폭염 일수 급증이 핵심 위협입니다(IPCC AR6).",
            warming2300Ko: "+12 m 시 시드니 항구·오페라하우스 주변·파라마타강 하구·보타니만이 넓게 침수되나 배후 구릉지는 안전하게 남습니다.",
            warming66mKo: "+66 m 완전 해빙 시 호주 내륙 저지대(에어호 분지)에 내해가 생기고 시드니 도심 항만이 크게 잠기며, 내륙 사막이 더욱 확장됩니다.",
            iceAgeOnsetKo: "-45 m 하강 시 호주 본토와 태즈메이니아·뉴기니 사이 얕은 해협이 드러나기 시작합니다.",
            iceAgeMaxKo: "-130 m 극대 빙하기에는 호주–뉴기니–태즈메이니아가 하나로 합쳐진 거대 '사훌(Sahul) 대륙'이 부활하며, 호주 내륙은 건조·냉량해집니다(Lambeck et al. 2014).",
            warmingEn: "Sandstone headlands protect inland suburbs while harbors flood at +12–66 m and extreme heat/wildfire risks intensify (IPCC AR6).",
            iceAgeEn: "Bass and Torres Straits dry out at -130 m, reuniting Australia, Tasmania, and New Guinea into the Sahul continent (Lambeck 2014).",
            paperIds: ["ipcc_ar6", "fretwell_morlighem", "lambeck_2014"]
        )
    ]
}

private func pick(_ lang: AppLang, _ ko: String, _ en: String, _ ja: String) -> String {
    switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
}
