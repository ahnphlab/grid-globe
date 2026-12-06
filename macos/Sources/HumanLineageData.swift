import Foundation
import simd
import CoreGraphics

// MARK: - Human Lineage View Modes & Filters

enum LineageViewMode: String, CaseIterable, Identifiable {
    case combined    // Global human migrations (subtle) + Ahn & Lee family routes (highlighted) — DEFAULT
    case familyOnly  // Dedicated Ahn (male) & Lee (female) phylogeographic schematic
    case globalOnly  // Universal Homo sapiens global migration tree

    var id: String { rawValue }

    func label(_ lang: AppLang) -> String {
        switch self {
        case .combined:   return pick(lang, "전 인류 + 가계", "Global + Family", "全人類＋家系")
        case .familyOnly: return pick(lang, "Ahn·Lee 가계만", "Ahn & Lee Only", "Ahn・Leeのみ")
        case .globalOnly: return pick(lang, "전 인류만", "Global Only", "全人類のみ")
        }
    }
}

enum LineageTrackFilter: String, CaseIterable, Identifiable {
    case all
    case paternalY
    case maternalMt
    case archaic

    var id: String { rawValue }

    func label(_ lang: AppLang) -> String {
        switch self {
        case .all:        return pick(lang, "전체", "All", "すべて")
        case .paternalY:  return pick(lang, "부계 Y", "Y-DNA", "父系 Y")
        case .maternalMt: return pick(lang, "모계 mt", "mtDNA", "母系 mt")
        case .archaic:    return pick(lang, "고인류 혼혈", "Archaic", "古人類混血")
        }
    }
}

enum LineageCategory: String {
    case sharedTrunk
    case paternalY
    case maternalMt
    case combinedGlobal
}

enum LineageFamilyBranch: String, CaseIterable, Identifiable {
    case sharedTrunk
    case ahnPaternalY
    case ahnMaternalMt
    case leeMaternalMt

    var id: String { rawValue }

    var colorHex: UInt32 {
        switch self {
        case .sharedTrunk:   return 0x94A3B8 // Silver-gray Out-of-Africa trunk
        case .ahnPaternalY:  return 0x3B82F6 // Sapphire Blue — Ahn (♂) Y-DNA
        case .ahnMaternalMt: return 0xF43F5E // Rose Coral — Ahn (♂) mtDNA
        case .leeMaternalMt: return 0x10B981 // Emerald Green — Lee (♀) mtDNA (shared by children)
        }
    }

    func shortTitle(_ lang: AppLang) -> String {
        switch self {
        case .sharedTrunk:   return pick(lang, "공통 출아프리카 줄기", "Shared Out-of-Africa Trunk", "共通出アフリカ幹")
        case .ahnPaternalY:  return pick(lang, "Ahn(남) 부계 · Y-DNA", "Ahn (♂) Paternal · Y-DNA", "Ahn(男) 父系・Y-DNA")
        case .ahnMaternalMt: return pick(lang, "Ahn(남) 모계 · mtDNA", "Ahn (♂) Maternal · mtDNA", "Ahn(男) 母系・mtDNA")
        case .leeMaternalMt: return pick(lang, "Lee(여) 모계 · mtDNA (자녀 공유)", "Lee (♀) Maternal · mtDNA (Children)", "Lee(女) 母系・mtDNA (子共有)")
        }
    }

    var haplogroupChain: String {
        switch self {
        case .sharedTrunk:   return "East Africa: Y CT (~88 kya) · mt L3 (~72 kya)"
        case .ahnPaternalY:  return "CT → F → K → NO → O-M175 → M122 → M134 → M117 → F8 (잠정)"
        case .ahnMaternalMt: return "L3 → M → M7 → M7a → M7a1 → M7a1a"
        case .leeMaternalMt: return "L3 → N → N9 → Y → Y1"
        }
    }

    var terminalHaplogroup: String {
        switch self {
        case .sharedTrunk:   return "CT / L3"
        case .ahnPaternalY:  return "O-F8 (잠정)"
        case .ahnMaternalMt: return "M7a1a"
        case .leeMaternalMt: return "Y1"
        }
    }
}

// MARK: - Core Data Models

struct LineageWaypoint {
    let lon: Double
    let lat: Double
    let ageKya: Double
}

struct LineageRoute: Identifiable {
    let id: String
    let chapterId: String
    let category: LineageCategory
    let familyBranch: LineageFamilyBranch?
    let colorHex: UInt32
    let dashed: Bool
    let waypoints: [LineageWaypoint]
    let nameKo: String
    let nameEn: String
    let nameJa: String
    let haplogroups: String

    var isFamily: Bool { familyBranch != nil }
    var startKya: Double { waypoints.first?.ageKya ?? 70.0 }
    var endKya: Double { waypoints.last?.ageKya ?? 0.0 }

    func name(_ lang: AppLang) -> String { pick(lang, nameKo, nameEn, nameJa) }
}

struct LineageNode: Identifiable {
    let id: String
    let routeId: String
    let chapterId: String
    let familyBranch: LineageFamilyBranch?
    let lon: Double
    let lat: Double
    let ageKya: Double
    let haplogroup: String
    let ageLabel: String
    let colorHex: UInt32
    let prominent: Bool
    let isConvergenceStar: Bool
    let isArchaic: Bool
    let category: LineageCategory
    let titleKo: String
    let titleEn: String
    let titleJa: String
    let regionKo: String
    let regionEn: String
    let regionJa: String
    let detailKo: String
    let detailEn: String
    let detailJa: String
    let modernKo: String
    let modernEn: String
    let modernJa: String
    let debateKo: String?
    let debateEn: String?
    let debateJa: String?
    let paperIds: [String]

    var isFamily: Bool { familyBranch != nil || isConvergenceStar }

    func title(_ lang: AppLang) -> String { pick(lang, titleKo, titleEn, titleJa) }
    func region(_ lang: AppLang) -> String { pick(lang, regionKo, regionEn, regionJa) }
    func detail(_ lang: AppLang) -> String { pick(lang, detailKo, detailEn, detailJa) }
    func modern(_ lang: AppLang) -> String { pick(lang, modernKo, modernEn, modernJa) }
    func debate(_ lang: AppLang) -> String? {
        guard let k = debateKo, let e = debateEn, let j = debateJa else { return nil }
        return pick(lang, k, e, j)
    }
}

struct LineageChapter: Identifiable {
    let id: String
    let number: Int
    let accentHex: UInt32
    let focusLon: Double
    let focusLat: Double
    let focusZoom: Double
    let targetKya: Double
    let spanLabel: String
    let titleKo: String
    let titleEn: String
    let titleJa: String
    let yMarkers: String
    let mtMarkers: String
    let summaryKo: String
    let summaryEn: String
    let summaryJa: String
    let paperIds: [String]

    func title(_ lang: AppLang) -> String { pick(lang, titleKo, titleEn, titleJa) }
    func summary(_ lang: AppLang) -> String { pick(lang, summaryKo, summaryEn, summaryJa) }
}

struct LineagePaper: Identifiable {
    let id: String
    let shortCitation: String
    let authors: String
    let year: String
    let journal: String
    let title: String
    let doi: String
    let findingKo: String
    let findingEn: String
    let findingJa: String

    func finding(_ lang: AppLang) -> String { pick(lang, findingKo, findingEn, findingJa) }
}

struct LineageScreenLabel: Identifiable {
    let id: String
    let nodeId: String
    let badgeText: String
    let subtitle: String
    let position: CGPoint
    let accentHex: UInt32
    let isFamily: Bool
    let isStar: Bool
    let isArchaic: Bool
    let selected: Bool
}

// MARK: - Complete Human Phylogeography & Ahn/Lee Family Catalog

enum HumanLineageCatalog {
    static let maxKya: Double = 300.0

    /// Non-linear slider mapping (0..1 -> 300 kya..0 kya) giving rich resolution to 70..0 kya!
    static func kyaFromSlider(_ u: Double) -> Double {
        let c = max(0.0, min(1.0, u))
        if c <= 0.30 {
            // 0.00 -> 300 kya, 0.30 -> 90 kya
            let t = c / 0.30
            return 300.0 - 210.0 * t
        } else {
            // 0.30 -> 90 kya, 1.00 -> 0 kya
            let t = (c - 0.30) / 0.70
            return 90.0 * (1.0 - t)
        }
    }

    static func sliderFromKya(_ kya: Double) -> Double {
        let k = max(0.0, min(300.0, kya))
        if k >= 90.0 {
            return (300.0 - k) / 210.0 * 0.30
        } else {
            return 0.30 + (1.0 - k / 90.0) * 0.70
        }
    }

    static func formatKya(_ kya: Double, lang: AppLang) -> String {
        if kya < 0.4 {
            return pick(lang, "오늘 (0 kya)", "Present (0 kya)", "現在 (0 kya)")
        } else if kya < 10.0 {
            let s = String(format: "%.1f", kya)
            return pick(lang, "약 \(s)천 년 전 (\(s) kya)", "~\(s) kya", "約\(s)千年前 (\(s) kya)")
        } else {
            let n = Int(kya.rounded())
            return pick(lang, "약 \(n)천 년 전 (\(n) kya)", "~\(n) kya", "約\(n)千年前 (\(n) kya)")
        }
    }

    /// Physical Lambeck et al. (2014) sea-level curve for Paleocoastline Sync (-130 m at LGM 22 kya -> 0 m Holocene)
    static func estimatedSeaLevelMeters(atKya kya: Double) -> Double {
        let pts: [(Double, Double)] = [
            (300, -55), (250, -80), (200, -45), (140, -120), (125, 0),
            (100, -40), (70, -75), (60, -72), (45, -75), (30, -98),
            (22, -130), (19, -126), (15, -95), (12, -58), (8, -16), (6, -3), (0, 0)
        ]
        if kya >= pts[0].0 { return pts[0].1 }
        if kya <= 0 { return 0 }
        for i in 0..<(pts.count - 1) {
            let (k0, s0) = pts[i]
            let (k1, s1) = pts[i + 1]
            if kya <= k0 && kya >= k1 {
                let f = (k0 - kya) / max(0.001, k0 - k1)
                return s0 + (s1 - s0) * f
            }
        }
        return 0
    }

    static func paleoClimateParams(forKya kya: Double) -> SIMD4<Float> {
        let sl = estimatedSeaLevelMeters(atKya: kya) // 0 .. -130
        if sl > -3.5 { return .zero }
        let norm = Float(max(-1.0, min(0.0, sl / 130.0)))
        let ice = Float(max(0.0, min(0.96, (-sl - 15.0) / 115.0)))
        let active = Float(min(1.0, -sl / 22.0))
        return SIMD4<Float>(norm, 0.0, ice, active)
    }

    // MARK: - 7 Global Human Migration Chapters

    static let chapters: [LineageChapter] = [
        LineageChapter(
            id: "ch1_africa", number: 1, accentHex: 0xF59E0B,
            focusLon: 26.0, focusLat: 4.0, focusZoom: 0.78, targetKya: 120.0,
            spanLabel: "300–70 kya",
            titleKo: "아프리카 기원과 초기 분화", titleEn: "Pan-African Origins & Early Divergence", titleJa: "アフリカ起源と初期分化",
            yMarkers: "A00 → A0-T → BT → CT, E, B", mtMarkers: "L0 → L1 → L2 → L3",
            summaryKo: "호모 사피엔스는 약 30만 년 전 모로코(제벨 이르후드)와 동·남아프리카에 걸친 범아프리카 네트워크에서 출현했습니다. 현생 인류의 Y-MRCA(A00, ~254 kya)와 mt-MRCA(L0, ~150–200 kya)가 아프리카에서 분화했고, 약 7–9만 년 전 동아프리카에서 비아프리카 인류 전체의 공통 줄기인 Y: CT와 mtDNA: L3가 형성되었습니다.",
            summaryEn: "Homo sapiens emerged across a Pan-African network ~300 kya (Jebel Irhoud, Omo Kibish). Both Y-MRCA (A00, ~254 kya) and mt-MRCA (L0) diversified inside Africa before Y: CT (~88 kya) and mt: L3 (~72 kya) arose in East Africa as the shared trunk of all non-Africans.",
            summaryJa: "ホモ・サピエンスは約30万年前に汎アフリカ的なネットワークの中で出現。Y-MRCA(A00)とmt-MRCA(L0)がアフリカ内で分化し、約7〜9万年前に東アフリカで非アフリカ人共通の幹(Y: CT, mt: L3)が形成されました。",
            paperIds: ["karmin_2015", "poznik_2016", "soares_2009"]
        ),
        LineageChapter(
            id: "ch2_ooa", number: 2, accentHex: 0x94A3B8,
            focusLon: 48.0, focusLat: 22.0, focusZoom: 0.68, targetKya: 62.0,
            spanLabel: "70–50 kya",
            titleKo: "출아프리카와 네안데르탈인 조우", titleEn: "Out of Africa & Neanderthal Admixture", titleJa: "出アフリカとネアンデルタール人との交雑",
            yMarkers: "CT → CF/DE → C, D, F", mtMarkers: "L3 → M, N, R",
            summaryKo: "약 5.5–7만 년 전 소규모 인류 집단이 바브엘만데브 해협(남부 해안) 또는 시나이·레반트(북부 경로)를 통해 아프리카를 떠났습니다. 서남아시아에서 네안데르탈인과 혼혈(~50–60 kya)하여 모든 비아프리카 인류 유전체에 약 1.5–2.1%의 흔적을 남겼으며, 여기서 Ahn 부계(F) · Ahn 모계(M) · Lee 모계(N)의 거대 갈래가 처음으로 분리되었습니다.",
            summaryEn: "Between 55–70 kya, founder populations dispersed out of Africa via Bab-el-Mandeb (southern) or Sinai/Levant (northern). In Southwest Asia they admixed with Neanderthals (~50–60 kya, ~1.5–2.1% of non-African genomes), where Y: F and mt: M/N split into the major Eurasian trunks.",
            summaryJa: "約5.5〜7万年前に人類はアフリカを出て西アジアでネアンデルタール人と交雑（非アフリカ人ゲノムの約1.5〜2.1%）。ここでY: Fとmt: M・Nというユーラシア主要系統が分岐しました。",
            paperIds: ["soares_2009", "karmin_2015", "karafet_2015"]
        ),
        LineageChapter(
            id: "ch3_sahul", number: 3, accentHex: 0x06B6D4,
            focusLon: 118.0, focusLat: -8.0, focusZoom: 0.72, targetKya: 52.0,
            spanLabel: "65–45 kya",
            titleKo: "남부 해안 급행과 사훌(호주) 도달", titleEn: "Southern Coastal Express to Sahul", titleJa: "南部沿岸ルートとサフル大陸到達",
            yMarkers: "C1b2, K2b → S, M", mtMarkers: "M42, P, Q, O",
            summaryKo: "인도양 해안을 따라 빠르게 동진한 초기 현생 인류는 빙하기 낮은 해수면으로 드러난 순다랜드(동남아 대륙붕)를 건너고 월리시아 해협을 항해하여 약 5–6.5만 년 전 사훌 대륙(호주·뉴기니)에 도달했습니다. 이 여정에서 동남아·오세아니아 조상들은 데니소바인과 혼혈(파푸아·호주 원주민 ~3–5%)했습니다.",
            summaryEn: "Moving rapidly along the Indian Ocean rim across exposed Sundaland shelves and crossing Wallacea by watercraft, modern humans reached Sahul (Australia & New Guinea) by 50–65 kya, acquiring 3–5% Denisovan ancestry along the way.",
            summaryJa: "インド洋沿岸を急速に東進した人類は氷河期に露出したスンダランドを渡り、約5〜6.5万年前にサフル大陸（豪州・ニューギニア）へ到達。道中でデニソワ人とも交雑しました。",
            paperIds: ["karafet_2015", "karmin_2015"]
        ),
        LineageChapter(
            id: "ch4_europe", number: 4, accentHex: 0xA855F7,
            focusLon: 18.0, focusLat: 47.0, focusZoom: 0.66, targetKya: 30.0,
            spanLabel: "48–4 kya",
            titleKo: "서유라시아·유럽 3대 조상 형성", titleEn: "West Eurasia & Europe's Three Ancestries", titleJa: "西ユーラシア・欧州の3大祖先形成",
            yMarkers: "C1a2, I → G2a, J2 → R1b, R1a", mtMarkers: "U, K, H, V, J, T",
            summaryKo: "유럽 인류는 세 차례의 거대한 물결로 형성되었습니다. ① 약 4.5만 년 전 후기 구석기 수렵채집인(Y: I, C1a2 / mt: U), ② 약 9천 년 전 아나톨리아 신석기 농경민(Y: G2a, J2 / mt: H, K), ③ 약 5천 년 전 흑해-카스피 스텝의 얌나야 유목민(Y: R1b, R1a)이 인도유럽어족과 함께 확산했습니다.",
            summaryEn: "Modern Europeans arose from three major waves: Upper Paleolithic hunter-gatherers (~45 kya; Y: I / mt: U), Anatolian Neolithic farmers (~9 kya; Y: G2a, J2 / mt: H, K), and Pontic-Caspian Steppe Yamnaya pastoralists (~5 kya; Y: R1b, R1a).",
            summaryJa: "欧州人類は①約4.5万年前の後期旧石器狩猟採集民(I/U)、②約9千年前のアナトリア新石器農耕民(G2a/H)、③約5千年前のステップ・ヤムナヤ牧畜民(R1b・R1a)の3波で形成されました。",
            paperIds: ["karmin_2015", "poznik_2016", "soares_2009"]
        ),
        LineageChapter(
            id: "ch5_eastasia", number: 5, accentHex: 0x3B82F6,
            focusLon: 118.0, focusLat: 36.0, focusZoom: 0.60, targetKya: 20.0,
            spanLabel: "45–3 kya",
            titleKo: "동아시아·시베리아와 한반도 형성", titleEn: "East Asia, Siberia & Korean Synthesis", titleJa: "東アジア・シベリアと韓半島の形成",
            yMarkers: "O-M175 (O-M122/F8, O-M176), C2, N1, D1a", mtMarkers: "M7a1a, N9/Y1, D4, B4, F1, A, G",
            summaryKo: "동아시아는 남방 해안·아열대 북상 경로(O-M175→M122→F8, M7→M7a)와 북방 초원·아무르·오호츠크 경로(C2, N1, N9→Y→Y1)가 만나는 교차로입니다. 한반도 집단은 아무르·동북아 수렵채집인, 서요하·황하 조·기장 신석기 농경민(Yan 2014; Robbeets 2021), 그리고 동중국해·양쯔강 연안 집단이 융합해 형성되었으며, Ahn·Lee 가계의 세 경로가 바로 이 세 축을 고스란히 보여줍니다.",
            summaryEn: "East Asia unites southern coastal/subtropical expansions (O-M175→M122→F8, M7→M7a) with northern Amur–Okhotsk lineages (C2, N1, N9→Y→Y1). Korean ancestry blends Amur hunter-gatherers, West Liao/Yellow River millet farmers, and coastal/rice-farming populations — vividly echoed by the three Ahn & Lee branches.",
            summaryJa: "東アジアは南方北上ルート(O-M175・M7a)と北方アムール・オホーツク系統(C2・Y1)の交差点。韓半島集団はアムール狩猟採集民・西遼河/黄河農耕民・沿岸集団の融合で成立し、Ahn・Lee家の3系統がまさにこの3軸を体現します。",
            paperIds: ["shi_2005", "yan_2014", "robbeets_2021", "wang_2021", "kim_2011", "tanaka_2004", "starikovskaya_2005", "derenko_2020"]
        ),
        LineageChapter(
            id: "ch6_americas", number: 6, accentHex: 0xEC4899,
            focusLon: -115.0, focusLat: 36.0, focusZoom: 0.76, targetKya: 16.0,
            spanLabel: "25–12 kya",
            titleKo: "베링 육교와 아메리카 대륙 개척", titleEn: "Beringia & Peopling of the Americas", titleJa: "ベーリング陸橋とアメリカ大陸への移住",
            yMarkers: "Q-M242 → Q-M3, C2b", mtMarkers: "A2, B2, C1, D1, X2a",
            summaryKo: "최종 빙하기(-130 m)에 시베리아와 알래스카를 잇는 거대한 베링 육교(베링기아)가 드러났습니다. 고대 북유라시아인과 동아시아인의 혼혈로 형성된 아메리카 원주민 조상은 베링기아에서 수천 년 정체(Beringian Standstill)한 뒤, 약 1.6–1.4만 년 전 태평양 연안 켈프 하이웨이와 내륙 무빙하 회랑을 따라 남아메리카 끝단(몬테 베르데 ~14.5 kya)까지 신속히 확산했습니다.",
            summaryEn: "During the -130 m LGM, exposed Beringia bridged Siberia and Alaska. After a multi-millennial Beringian Standstill, ancestors carrying Y: Q-M3 and mt: A2/B2/C1/D1 moved rapidly down the Pacific Kelp Highway and Ice-Free Corridor, reaching southern Chile by ~14.5 kya.",
            summaryJa: "最終氷期(-130m)に露出したベーリング陸橋で停滞した後、約1.6〜1.4万年前に太平洋沿岸ルートと無氷回廊を経て、Y: Q-M3およびmt: A2/B2/C1/D1を持つ集団が南米南端まで急速に拡散しました。",
            paperIds: ["poznik_2016", "soares_2009"]
        ),
        LineageChapter(
            id: "ch7_polynesia", number: 7, accentHex: 0x14B8A6,
            focusLon: 158.0, focusLat: -8.0, focusZoom: 0.78, targetKya: 2.0,
            spanLabel: "5.5–0.8 kya",
            titleKo: "오스트로네시아와 폴리네시아 대항해", titleEn: "Austronesian & Polynesian Voyaging", titleJa: "オーストロネシアとポリネシア大航海",
            yMarkers: "O1a-M119, C2a", mtMarkers: "B4a1a1 (Polynesian motif), E1",
            summaryKo: "약 5.5천 년 전 대만(Out of Taiwan)에서 출발한 오스트로네시아 항해민은 필리핀·인도네시아와 마다가스카르(서쪽)까지 퍼졌고, 동쪽으로는 라피타 문화를 거쳐 별과 해류만으로 태평양을 횡단해 하와이·이스터섬·뉴질랜드(~1250 CE)에 정착하며 인류의 마지막 대이주를 완성했습니다.",
            summaryEn: "Launching Out of Taiwan ~5.5 kya, Austronesian navigators spread across Island Southeast Asia westward to Madagascar and eastward across the Pacific via Lapita voyaging, settling Hawaiʻi, Rapa Nui, and Aotearoa/New Zealand by ~0.8 kya.",
            summaryJa: "約5,500年前に台湾を出発したオーストロネシア航海民は西はマダガスカル、東はラピタ文化を経てハワイ・イースター島・ニュージーランドまで到達し、人類最後の大移住を完遂しました。",
            paperIds: ["wang_2021", "soares_2009"]
        )
    ]

    // MARK: - Complete Global + Ahn & Lee Personal Migration Routes

    static let routes: [LineageRoute] = [
        // ═══════════════════════════════════════════════════════════════════
        // PART A: PERSONAL FAMILY LINEAGES (AHN ♂ & LEE ♀ — UPLOADED SCHEMATIC)
        // ═══════════════════════════════════════════════════════════════════

        // 0. Shared Out-of-Africa Trunk (Gray)
        LineageRoute(
            id: "fam_shared_trunk", chapterId: "ch2_ooa", category: .sharedTrunk, familyBranch: .sharedTrunk,
            colorHex: 0x94A3B8, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 37.5, lat: 4.5,  ageKya: 88.0), // East Africa (Y: CT ~88, mt: L3 ~72)
                LineageWaypoint(lon: 43.3, lat: 12.6, ageKya: 70.0), // Bab-el-Mandeb crossing
                LineageWaypoint(lon: 51.8, lat: 17.6, ageKya: 66.0)  // Southern Arabian crossroads
            ],
            nameKo: "공통 출아프리카 줄기 (CT / L3)", nameEn: "Shared Out-of-Africa Trunk (CT / L3)", nameJa: "共通出アフリカ幹 (CT / L3)",
            haplogroups: "Y: CT (~88 kya) · mt: L3 (~72 kya)"
        ),

        // 1A. Ahn (♂) Paternal Y-DNA: CT -> F -> K -> NO -> O-M175 -> M122 -> M134 -> M117 -> O-F8 (solid up to Yellow River)
        LineageRoute(
            id: "fam_ahn_y_main", chapterId: "ch5_eastasia", category: .paternalY, familyBranch: .ahnPaternalY,
            colorHex: 0x3B82F6, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 51.8, lat: 17.6, ageKya: 66.0),
                LineageWaypoint(lon: 58.2, lat: 24.4, ageKya: 66.0), // F (~66 kya, 63-69)
                LineageWaypoint(lon: 74.0, lat: 26.5, ageKya: 56.0), // South Asia transit
                LineageWaypoint(lon: 87.5, lat: 24.2, ageKya: 51.0), // Ganges rim
                LineageWaypoint(lon: 98.5, lat: 19.2, ageKya: 47.0), // K (~47 kya, 45-50, SE Asia hub)
                LineageWaypoint(lon: 106.5, lat: 22.2, ageKya: 42.0), // NO (~42 kya, 37-46)
                LineageWaypoint(lon: 111.5, lat: 24.2, ageKya: 37.0), // O-M175 (~37 kya, 34-39)
                LineageWaypoint(lon: 114.6, lat: 26.8, ageKya: 31.0), // O-M122 (~31 kya, 29-32, northward 25-30 kya)
                LineageWaypoint(lon: 113.5, lat: 32.0, ageKya: 19.0), // O-M134 (~19 kya, 18-20)
                LineageWaypoint(lon: 111.8, lat: 35.0, ageKya: 17.0), // O-M117 (~17 kya, 15-19)
                LineageWaypoint(lon: 115.6, lat: 36.2, ageKya: 12.0)  // O-F8 (tentative ~12 kya; Neolithic expansion 5-7 kya)
            ],
            nameKo: "Ahn(남) 부계 Y염색체 (CT→O-F8)", nameEn: "Ahn (♂) Paternal Y-DNA (CT→O-F8)", nameJa: "Ahn(男) 父系 Y染色体 (CT→O-F8)",
            haplogroups: "CT → F → K → NO → O-M175 → M122 → M134 → M117 → F8(잠정)"
        ),
        // 1B. Ahn (♂) Paternal Y-DNA: Uncertain timing Korean arrival (Dashed!) -> Seoul
        LineageRoute(
            id: "fam_ahn_y_korea", chapterId: "ch5_eastasia", category: .paternalY, familyBranch: .ahnPaternalY,
            colorHex: 0x3B82F6, dashed: true,
            waypoints: [
                LineageWaypoint(lon: 115.6, lat: 36.2, ageKya: 7.0),
                LineageWaypoint(lon: 121.0, lat: 37.8, ageKya: 4.5), // Shandong / Bohai / Liaodong corridor
                LineageWaypoint(lon: 126.98, lat: 37.57, ageKya: 0.0) // Today: Seoul
            ],
            nameKo: "Ahn(남) 부계 한반도 유입 (시기 미상)", nameEn: "Ahn (♂) Y-DNA Arrival in Korea (Uncertain)", nameJa: "Ahn(男) 父系の韓半島流入（時期未詳）",
            haplogroups: "O-F8 → 한반도(신석기~청동기 추정) → 서울"
        ),

        // 2. Ahn (♂) Maternal mtDNA: L3 -> M -> M7 -> M7a (East China Sea shelf) -> M7a1 -> M7a1a -> Seoul
        LineageRoute(
            id: "fam_ahn_mt", chapterId: "ch5_eastasia", category: .maternalMt, familyBranch: .ahnMaternalMt,
            colorHex: 0xF43F5E, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 51.8, lat: 17.6, ageKya: 65.0),
                LineageWaypoint(lon: 63.0, lat: 19.8, ageKya: 59.0),
                LineageWaypoint(lon: 78.5, lat: 15.2, ageKya: 55.0), // M (~49-61 kya, South/East Asia)
                LineageWaypoint(lon: 99.5, lat: 12.2, ageKya: 52.0), // SE Asia coastal transit
                LineageWaypoint(lon: 111.5, lat: 20.4, ageKya: 48.0), // M7 (~55 kya, 42-68, S China / SE Asia)
                LineageWaypoint(lon: 122.2, lat: 27.0, ageKya: 28.0), // M7a (~28 kya, 17-38, exposed East China Sea shelf!)
                LineageWaypoint(lon: 127.6, lat: 30.6, ageKya: 19.0), // M7a1 (~19 kya, 11-27)
                LineageWaypoint(lon: 130.6, lat: 33.4, ageKya: 14.0), // M7a1a (~12-17 kya, Japan & Korea)
                LineageWaypoint(lon: 126.98, lat: 37.57, ageKya: 0.0) // Today: Seoul
            ],
            nameKo: "Ahn(남) 모계 mtDNA (L3→M7a1a)", nameEn: "Ahn (♂) Maternal mtDNA (L3→M7a1a)", nameJa: "Ahn(男) 母系 mtDNA (L3→M7a1a)",
            haplogroups: "L3 → M → M7 → M7a → M7a1 → M7a1a"
        ),

        // 3A. Lee (♀) Maternal mtDNA (Shared by Children): L3 -> N -> N9 -> Y (Amur) -> Y1 (Okhotsk)
        LineageRoute(
            id: "fam_lee_mt_main", chapterId: "ch5_eastasia", category: .maternalMt, familyBranch: .leeMaternalMt,
            colorHex: 0x10B981, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 51.8, lat: 17.6, ageKya: 65.0),
                LineageWaypoint(lon: 54.5, lat: 27.0, ageKya: 63.0), // N (~58-71 kya, SW Asia)
                LineageWaypoint(lon: 66.5, lat: 35.0, ageKya: 56.0), // Inner Asian steppe arc
                LineageWaypoint(lon: 85.0, lat: 35.8, ageKya: 52.0), // Tarim / Hexi rim
                LineageWaypoint(lon: 103.5, lat: 35.0, ageKya: 48.0), // N9 (~48 kya, 34-63, S Mongolian Plateau)
                LineageWaypoint(lon: 118.0, lat: 44.2, ageKya: 34.0), // Mongolian / Manchurian transit
                LineageWaypoint(lon: 131.8, lat: 50.2, ageKya: 22.0), // Y (~22 kya, 12-33, Amur basin)
                LineageWaypoint(lon: 140.8, lat: 53.6, ageKya: 13.0)  // Y1 (~13 kya, 5-22, Okhotsk coast / Sakhalin)
            ],
            nameKo: "Lee(여) 모계 mtDNA (L3→Y1 · 자녀 공유)", nameEn: "Lee (♀) Maternal mtDNA (L3→Y1 · Children)", nameJa: "Lee(女) 母系 mtDNA (L3→Y1・子共有)",
            haplogroups: "L3 → N → N9 → Y → Y1"
        ),
        // 3B. Lee (♀) Maternal mtDNA: Y1 Southward migration (timing unknown, dashed) -> Seoul
        LineageRoute(
            id: "fam_lee_mt_south", chapterId: "ch5_eastasia", category: .maternalMt, familyBranch: .leeMaternalMt,
            colorHex: 0x10B981, dashed: true,
            waypoints: [
                LineageWaypoint(lon: 140.8, lat: 53.6, ageKya: 12.0),
                LineageWaypoint(lon: 134.8, lat: 46.2, ageKya: 7.5),  // Primorye / Lower Amur southward
                LineageWaypoint(lon: 129.6, lat: 41.2, ageKya: 3.5),  // East Sea / NE Korean coast
                LineageWaypoint(lon: 126.98, lat: 37.57, ageKya: 0.0) // Today: Seoul
            ],
            nameKo: "Lee(여) 모계 Y1 남하 (시기 미상)", nameEn: "Lee (♀) Y1 Southward to Korea (Uncertain)", nameJa: "Lee(女) Y1南下（時期未詳）",
            haplogroups: "Y1 (오호츠크·아무르) → 남하 → 서울"
        ),

        // ═══════════════════════════════════════════════════════════════════
        // PART B: COMPLETE GLOBAL HUMAN PHYLOGEOGRAPHY ROUTES (300 -> 0.8 kya)
        // ═══════════════════════════════════════════════════════════════════

        // G1. Pan-African Internal Dispersals (West, South & North Africa)
        LineageRoute(
            id: "glb_africa_south", chapterId: "ch1_africa", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xF59E0B, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 37.5, lat: 4.5, ageKya: 230.0),
                LineageWaypoint(lon: 30.0, lat: -8.0, ageKya: 185.0),
                LineageWaypoint(lon: 22.0, lat: -24.0, ageKya: 150.0) // L0 Khoe-San / Southern Africa
            ],
            nameKo: "아프리카 남부 기원 분화 (L0 / A)", nameEn: "Southern African Deep Divergence (L0 / A)", nameJa: "南部アフリカ初期分岐 (L0 / A)",
            haplogroups: "Y: A00/A1 · mt: L0"
        ),
        LineageRoute(
            id: "glb_africa_west", chapterId: "ch1_africa", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xF59E0B, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 37.5, lat: 4.5, ageKya: 200.0),
                LineageWaypoint(lon: 16.0, lat: 5.0, ageKya: 140.0),  // Central/Cameroon A00
                LineageWaypoint(lon: -4.0, lat: 12.0, ageKya: 75.0), // West Africa (E1b1a / L1, L2)
                LineageWaypoint(lon: -8.5, lat: 31.8, ageKya: 280.0) // Jebel Irhoud pan-African arc
            ],
            nameKo: "서·북아프리카 범아프리카 확산", nameEn: "West & North Pan-African Network", nameJa: "西・北アフリカ拡散ネットワーク",
            haplogroups: "Y: A00, E · mt: L1, L2"
        ),

        // G2. Northern Out-of-Africa (Sinai / Levant — debated alternative)
        LineageRoute(
            id: "glb_ooa_north", chapterId: "ch2_ooa", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xCBD5E1, dashed: true,
            waypoints: [
                LineageWaypoint(lon: 37.5, lat: 4.5, ageKya: 72.0),
                LineageWaypoint(lon: 32.5, lat: 18.0, ageKya: 66.0),
                LineageWaypoint(lon: 34.8, lat: 30.5, ageKya: 60.0), // Sinai / Levant corridor
                LineageWaypoint(lon: 45.0, lat: 33.0, ageKya: 55.0)  // Mesopotamia / Zagros (Neanderthal admixture)
            ],
            nameKo: "출아프리카 북부 경로 (시나이·레반트 논쟁)", nameEn: "Northern Out-of-Africa Route (Sinai/Levant)", nameJa: "出アフリカ北部ルート（シナイ・レバント）",
            haplogroups: "CT / L3 → 네안데르탈인 혼혈 (~50–60 kya)"
        ),

        // G3. Southern Coastal Express -> Sundaland -> Sahul (Australia & New Guinea)
        LineageRoute(
            id: "glb_sahul_express", chapterId: "ch3_sahul", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0x06B6D4, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 51.8, lat: 17.6, ageKya: 65.0),
                LineageWaypoint(lon: 76.0, lat: 11.0, ageKya: 60.0),
                LineageWaypoint(lon: 98.0, lat: 7.5,  ageKya: 56.0),
                LineageWaypoint(lon: 112.0, lat: -3.5, ageKya: 53.0), // Sundaland exposed shelf
                LineageWaypoint(lon: 126.0, lat: -8.5, ageKya: 51.0), // Wallacea maritime crossing
                LineageWaypoint(lon: 133.5, lat: -14.5, ageKya: 50.0), // Northern Australia (Madjedbebe)
                LineageWaypoint(lon: 141.0, lat: -29.0, ageKya: 44.0)  // Interior Australia
            ],
            nameKo: "남부 해안 급행 → 순다랜드 → 사훌(호주)", nameEn: "Southern Coastal Express → Sundaland → Sahul", nameJa: "南部沿岸ルート → スンダランド → サフル大陸",
            haplogroups: "Y: C1b2, K2b/S/M · mt: M42, P, Q (데니소바 혼혈)"
        ),
        LineageRoute(
            id: "glb_sahul_newguinea", chapterId: "ch3_sahul", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0x06B6D4, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 126.0, lat: -8.5, ageKya: 51.0),
                LineageWaypoint(lon: 142.0, lat: -5.5, ageKya: 48.0), // New Guinea highlands
                LineageWaypoint(lon: 152.0, lat: -6.0, ageKya: 40.0)  // Bismarck Archipelago
            ],
            nameKo: "뉴기니·멜라네시아 초기 정착", nameEn: "New Guinea & Near Oceania", nameJa: "ニューギニア・メラネシア初期定着",
            haplogroups: "Y: M, S · mt: P, Q"
        ),

        // G4. West Eurasia & Europe (Paleolithic + Anatolian Neolithic + Yamnaya Steppe)
        LineageRoute(
            id: "glb_europe_paleo", chapterId: "ch4_europe", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xA855F7, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 45.0, lat: 33.0, ageKya: 50.0),
                LineageWaypoint(lon: 33.0, lat: 39.5, ageKya: 46.0), // Anatolia
                LineageWaypoint(lon: 21.0, lat: 44.5, ageKya: 43.0), // Danube / Balkans (Bacho Kiro)
                LineageWaypoint(lon: 8.0,  lat: 47.5, ageKya: 38.0), // Central Europe
                LineageWaypoint(lon: -4.0, lat: 41.5, ageKya: 34.0)  // Iberia
            ],
            nameKo: "유럽 후기 구석기 & 아나톨리아 신석기 확산", nameEn: "European Paleolithic & Anatolian Neolithic", nameJa: "欧州後期旧石器・アナトリア新石器拡散",
            haplogroups: "Y: I, G2a, J2 · mt: U, H, V, K"
        ),
        LineageRoute(
            id: "glb_steppe_yamnaya", chapterId: "ch4_europe", category: .paternalY, familyBranch: nil,
            colorHex: 0xC084FC, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 66.0, lat: 43.0, ageKya: 28.0), // Ancient North Eurasian / Steppe roots
                LineageWaypoint(lon: 46.0, lat: 48.5, ageKya: 5.5),  // Pontic-Caspian Steppe (Yamnaya)
                LineageWaypoint(lon: 24.0, lat: 51.0, ageKya: 4.8),  // Corded Ware (R1a)
                LineageWaypoint(lon: 2.0,  lat: 49.0, ageKya: 4.3),  // Bell Beaker (R1b)
                LineageWaypoint(lon: -3.0, lat: 54.0, ageKya: 4.0)   // Britain
            ],
            nameKo: "폰토스-카스피 스텝 얌나야 확산 (R1b/R1a)", nameEn: "Steppe Yamnaya Expansion (R1b / R1a)", nameJa: "ステップ・ヤムナヤ牧畜民拡散 (R1b/R1a)",
            haplogroups: "Y: R1b, R1a (인도유럽어족 확산 ~5 kya)"
        ),

        // G5. Northern Eurasian & Siberian Corridor (N1, C2, Q-M242) + Korean O-M176
        LineageRoute(
            id: "glb_siberia_north", chapterId: "ch5_eastasia", category: .paternalY, familyBranch: nil,
            colorHex: 0x6366F1, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 66.0, lat: 43.0, ageKya: 38.0),
                LineageWaypoint(lon: 86.0, lat: 53.0, ageKya: 32.0), // Altai / Mal'ta-Buret ANE
                LineageWaypoint(lon: 112.0, lat: 58.0, ageKya: 26.0), // Central Siberia (N1 / Q / C2)
                LineageWaypoint(lon: 142.0, lat: 64.0, ageKya: 23.0), // Yana / NE Siberia
                LineageWaypoint(lon: 170.0, lat: 66.5, ageKya: 21.0)  // Chukotka / Beringia gateway
            ],
            nameKo: "북유라시아·시베리아 대이동 (ANE → 베링기아)", nameEn: "North Eurasian & Siberian Corridor", nameJa: "北ユーラシア・シベリア大移動",
            haplogroups: "Y: P → Q/R, N1, C2 · mt: A, C, D, G"
        ),
        LineageRoute(
            id: "glb_korea_om176", chapterId: "ch5_eastasia", category: .paternalY, familyBranch: nil,
            colorHex: 0x60A5FA, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 118.0, lat: 39.5, ageKya: 9.0),  // West Liao / Bohai Neolithic (Robbeets 2021)
                LineageWaypoint(lon: 124.5, lat: 40.2, ageKya: 5.5),  // Liaodong -> Korean Peninsula
                LineageWaypoint(lon: 127.8, lat: 36.4, ageKya: 3.5),  // Korean Peninsula (~30% O-M176, Kim 2011)
                LineageWaypoint(lon: 131.5, lat: 33.8, ageKya: 2.7),  // Yayoi migration to Kyushu
                LineageWaypoint(lon: 136.5, lat: 35.2, ageKya: 2.2)   // Honshu
            ],
            nameKo: "서요하·한반도·야요이 농경 확산 (O-M176)", nameEn: "West Liao → Korea → Yayoi Expansion (O-M176)", nameJa: "西遼河・韓半島・弥生拡散 (O-M176)",
            haplogroups: "Y: O1b2-M176 (한국 ~30%, 일본 ~32%)"
        ),

        // G6. Peopling of the Americas (Beringia -> Pacific Kelp Highway + Ice-Free Corridor)
        LineageRoute(
            id: "glb_americas_pacific", chapterId: "ch6_americas", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xEC4899, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 170.0, lat: 66.5, ageKya: 22.0), // Beringia west
                LineageWaypoint(lon: -168.0, lat: 65.5, ageKya: 20.0), // Beringian Standstill
                LineageWaypoint(lon: -152.0, lat: 59.0, ageKya: 16.5), // Southern Alaska coast
                LineageWaypoint(lon: -130.0, lat: 51.0, ageKya: 15.8), // Pacific Kelp Highway
                LineageWaypoint(lon: -119.0, lat: 35.0, ageKya: 15.2), // California coast
                LineageWaypoint(lon: -99.0, lat: 18.0, ageKya: 14.8),  // Mesoamerica
                LineageWaypoint(lon: -80.0, lat: 2.0,  ageKya: 14.6),  // NW South America
                LineageWaypoint(lon: -73.0, lat: -41.5, ageKya: 14.2), // Monte Verde, Chile
                LineageWaypoint(lon: -68.5, lat: -53.5, ageKya: 12.5)  // Tierra del Fuego
            ],
            nameKo: "베링기아 → 태평양 연안 켈프 하이웨이 (아메리카)", nameEn: "Beringia → Pacific Kelp Highway (Americas)", nameJa: "ベーリング陸橋 → 太平洋沿岸（アメリカ大陸）",
            haplogroups: "Y: Q-M242 → Q-M3 · mt: A2, B2, C1, D1"
        ),
        LineageRoute(
            id: "glb_americas_interior", chapterId: "ch6_americas", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0xF472B6, dashed: false,
            waypoints: [
                LineageWaypoint(lon: -152.0, lat: 59.0, ageKya: 14.2),
                LineageWaypoint(lon: -118.0, lat: 52.0, ageKya: 13.4), // Ice-Free Corridor (between Laurentide & Cordilleran)
                LineageWaypoint(lon: -98.0, lat: 38.0, ageKya: 13.0),  // Clovis / North American Plains
                LineageWaypoint(lon: -78.0, lat: 36.0, ageKya: 12.2)   // Eastern North America
            ],
            nameKo: "북미 무빙하 회랑·내륙 확산 (클로비스)", nameEn: "Ice-Free Corridor & North American Interior", nameJa: "北米無氷回廊・内陸拡散",
            haplogroups: "Y: Q-M3, C2b · mt: X2a, A2"
        ),

        // G7. Austronesian & Polynesian Maritime Expansion (Out of Taiwan -> Pacific & Madagascar)
        LineageRoute(
            id: "glb_austronesian_pacific", chapterId: "ch7_polynesia", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0x14B8A6, dashed: false,
            waypoints: [
                LineageWaypoint(lon: 121.0, lat: 23.7, ageKya: 5.5), // Taiwan (Out of Taiwan)
                LineageWaypoint(lon: 122.0, lat: 14.0, ageKya: 4.2), // Philippines
                LineageWaypoint(lon: 148.0, lat: -3.5, ageKya: 3.3), // Lapita Bismarck
                LineageWaypoint(lon: 178.0, lat: -17.5, ageKya: 3.0), // Fiji / Samoa / Tonga
                LineageWaypoint(lon: -149.5, lat: -17.5, ageKya: 1.1), // Society Islands / Tahiti
                LineageWaypoint(lon: -156.5, lat: 20.5, ageKya: 0.9)   // Hawai'i
            ],
            nameKo: "오스트로네시아 → 폴리네시아 태평양 대항해", nameEn: "Austronesian → Polynesian Pacific Voyaging", nameJa: "オーストロネシア → ポリネシア大航海",
            haplogroups: "Y: O1a-M119, C2a · mt: B4a1a1 (폴리네시아 모티프)"
        ),
        LineageRoute(
            id: "glb_polynesia_south", chapterId: "ch7_polynesia", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0x14B8A6, dashed: false,
            waypoints: [
                LineageWaypoint(lon: -149.5, lat: -17.5, ageKya: 1.1),
                LineageWaypoint(lon: -109.4, lat: -27.1, ageKya: 0.85) // Rapa Nui (Easter Island)
            ],
            nameKo: "폴리네시아 동부 → 라파누이(이스터섬)", nameEn: "East Polynesia → Rapa Nui (Easter Island)", nameJa: "東ポリネシア → ラパヌイ",
            haplogroups: "mt: B4a1a1"
        ),
        LineageRoute(
            id: "glb_polynesia_nz", chapterId: "ch7_polynesia", category: .combinedGlobal, familyBranch: nil,
            colorHex: 0x14B8A6, dashed: false,
            waypoints: [
                LineageWaypoint(lon: -149.5, lat: -17.5, ageKya: 1.1),
                LineageWaypoint(lon: 175.0, lat: -38.5, ageKya: 0.75) // Aotearoa / New Zealand
            ],
            nameKo: "폴리네시아 남하 → 아오테아로아(뉴질랜드)", nameEn: "Polynesia → Aotearoa (New Zealand)", nameJa: "ポリネシア → アオテアロア（NZ）",
            haplogroups: "Y: C2a · mt: B4a1a1"
        )
    ]

    // MARK: - Interactive 3D Haplogroup & Landmark Nodes

    static let nodes: [LineageNode] = [
        // ═══════════════════════════════════════════════════════════════════
        // FAMILY CONVERGENCE STAR + FAMILY NODES (ALL VERIFIED FROM UPLOADED MAP)
        // ═══════════════════════════════════════════════════════════════════
        LineageNode(
            id: "fam_seoul", routeId: "fam_ahn_y_korea", chapterId: "ch5_eastasia", familyBranch: nil,
            lon: 126.98, lat: 37.57, ageKya: 0.0,
            haplogroup: "★ 오늘 · 서울", ageLabel: "0 kya · 3갈래 재회",
            colorHex: 0xFBBF24, prominent: true, isConvergenceStar: true, isArchaic: false, category: .sharedTrunk,
            titleKo: "★ 오늘 · 서울 — Ahn(남) · Lee(여) 3갈래 재회", titleEn: "★ Today: Seoul — Convergence of Ahn & Lee", titleJa: "★ 現在・ソウル — Ahn・Lee 3系統の再会",
            regionKo: "대한민국 서울 (37.57°N, 126.98°E)", regionEn: "Seoul, South Korea", regionJa: "大韓民国ソウル",
            detailKo: "약 6~7만 년 전 동아프리카를 떠나 서남아시아에서 갈라진 세 계통 — ① 북방 아무르·오호츠크 호를 돌아 남하한 Lee(여) 모계 mtDNA Y1, ② 남아시아·동남아·황하 신석기 농경지를 거쳐 북상한 Ahn(남) 부계 Y-DNA O-F8(잠정), ③ 빙하기 드러난 동중국해 대륙붕을 거쳐 한·일에 자리 잡은 Ahn(남) 모계 mtDNA M7a1a — 이 오늘 서울에서 하나로 만났습니다.",
            detailEn: "After diverging ~60–70 kya outside Africa, three vast Eurasian arcs reunite in Seoul today: (1) Lee's northern Amur–Okhotsk mtDNA Y1 (passed directly to the children), (2) Ahn's central Yellow River Neolithic Y-DNA O-F8 (tentative), and (3) Ahn's southern East China Sea shelf mtDNA M7a1a.",
            detailJa: "約6〜7万年前にアフリカを出て分岐した3系統——①北方アムール・オホーツク経由のLee(女)母系mtDNA Y1、②黄河新石器農耕拡張のAhn(男)父系Y-DNA O-F8(暫定)、③東シナ海大陸棚経由のAhn(男)母系mtDNA M7a1a——が今日ソウルで再会しました。",
            modernKo: "자녀 유전 계승: 자녀 모두 어머니 Lee의 mtDNA Y1을 계승하며, 아들은 아버지 Ahn의 Y-DNA O-F8을 함께 계승합니다.",
            modernEn: "Inheritance: Children inherit maternal mtDNA Y1 from Lee; sons additionally inherit paternal Y-DNA O-F8 from Ahn.",
            modernJa: "継承: 子ども全員が母LeeのmtDNA Y1を受け継ぎ、息子は父AhnのY-DNA O-F8も受け継ぎます。",
            debateKo: "본 지도는 연구 문헌의 계통지리 추정에 근거한 모식도이며 개별 조상의 실제 이동 기록이 아닙니다. 하플로그룹 명칭만 사용하며 원시 유전형 데이터는 포함하지 않습니다.",
            debateEn: "A schematic based on published phylogeography; shows population spread over thousands of generations, not individual journeys. No raw genotype data shown.",
            debateJa: "系統地理研究の推定に基づく模式図であり、個別祖先の記録ではありません。遺伝子型データは含みません。",
            paperIds: ["yfull_v14", "soares_2009", "yan_2014", "robbeets_2021"]
        ),

        // Shared Trunk Nodes
        LineageNode(
            id: "fam_east_africa", routeId: "fam_shared_trunk", chapterId: "ch1_africa", familyBranch: .sharedTrunk,
            lon: 37.5, lat: 4.5, ageKya: 88.0,
            haplogroup: "CT · L3", ageLabel: "Y ~88 / mt ~72 kya",
            colorHex: 0x94A3B8, prominent: true, isConvergenceStar: false, isArchaic: false, category: .sharedTrunk,
            titleKo: "공통 줄기 · 동아프리카 (Y: CT / mt: L3)", titleEn: "Shared Trunk · East Africa (Y: CT / mt: L3)", titleJa: "共通幹・東アフリカ (Y: CT / mt: L3)",
            regionKo: "동아프리카 (에티오피아·케냐 일대)", regionEn: "East Africa", regionJa: "東アフリカ",
            detailKo: "Ahn(부계·모계)과 Lee(모계)를 포함한 모든 비아프리카 인류의 공통 출발점입니다. 부계 Y염색체 CT는 약 88 kya(YFull YTree v14.07 형성 추정), 모계 mtDNA L3는 약 72 kya(Soares et al. 2009)에 동아프리카에서 형성된 것으로 추정됩니다.",
            detailEn: "The shared ancestral root of Ahn (paternal & maternal), Lee (maternal), and all non-African populations: Y-DNA CT (~88 kya, YFull v14.07) and mtDNA L3 (~72 kya, Soares et al. 2009).",
            detailJa: "Ahn家・Lee家を含む全非アフリカ人類の共通出発点。Y染色体CT(約88 kya)とmtDNA L3(約72 kya)が東アフリカで形成されました。",
            modernKo: "전 세계 비아프리카 인류 전체와 아프리카 일부 집단이 CT와 L3의 후손입니다.",
            modernEn: "All non-African humans worldwide descend from Y: CT and mtDNA: L3.",
            modernJa: "世界中の非アフリカ人類全体がCTとL3の子孫です。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["yfull_v14", "soares_2009", "karmin_2015"]
        ),
        LineageNode(
            id: "fam_ooa", routeId: "fam_shared_trunk", chapterId: "ch2_ooa", familyBranch: .sharedTrunk,
            lon: 51.8, lat: 17.6, ageKya: 66.0,
            haplogroup: "Out of Africa", ageLabel: "~55–70 kya",
            colorHex: 0x94A3B8, prominent: true, isConvergenceStar: false, isArchaic: false, category: .sharedTrunk,
            titleKo: "아프리카 밖으로 · 아라비아 분기점", titleEn: "Out of Africa · Arabian Crossroads", titleJa: "出アフリカ・アラビア分岐点",
            regionKo: "바브엘만데브 · 아라비아 남부", regionEn: "Bab-el-Mandeb & Southern Arabia", regionJa: "バブ・エル・マンデブ／南アラビア",
            detailKo: "약 5.5–7만 년 전 인류가 아프리카를 빠져나온 핵심 분기점입니다. 이 무렵 서남아시아에서 네안데르탈인과의 혼혈이 일어났으며, 이후 Ahn 부계(F→K→O), Ahn 모계(M→M7), Lee 모계(N→N9→Y)가 각기 다른 유라시아 대장정으로 갈라집니다.",
            detailEn: "Major dispersal gateway ~55–70 kya. Near this crossroads, early Eurasians admixed with Neanderthals before diverging into the F (Ahn Y), M (Ahn mt), and N (Lee mt) macro-lineages.",
            detailJa: "約5.5〜7万年前の出アフリカ分岐点。この周辺でネアンデルタール人と交雑し、F(Ahn父系)・M(Ahn母系)・N(Lee母系)へ分岐します。",
            modernKo: "모든 비아프리카 인류 집단의 공동 병목 구간.",
            modernEn: "Shared founder bottleneck of all non-African populations.",
            modernJa: "全非アフリカ集団の共通ボトルネック区間。",
            debateKo: "출아프리카 경로는 남부 해안(바브엘만데브 해협)설과 북부(시나이·레반트)설이 학계에서 여전히 활발히 논쟁 중입니다.",
            debateEn: "Whether the main exit followed the southern Bab-el-Mandeb coast or northern Sinai/Levant corridor remains actively debated.",
            debateJa: "出アフリカ経路は南部沿岸説（紅海）と北部シナイ説が現在も議論されています。",
            paperIds: ["soares_2009", "karafet_2015", "karmin_2015"]
        ),

        // ── Ahn (♂) Paternal Y-DNA Nodes (Blue) ──
        LineageNode(
            id: "fam_y_f", routeId: "fam_ahn_y_main", chapterId: "ch2_ooa", familyBranch: .ahnPaternalY,
            lon: 58.2, lat: 24.4, ageKya: 66.0,
            haplogroup: "Y: F", ageLabel: "~66 kya (63–69)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · F (~66 kya)", titleEn: "Ahn (♂) Y-DNA · F (~66 kya)", titleJa: "Ahn(男) 父系 · F (~66 kya)",
            regionKo: "서남아시아 / 이란고원 연안 추정", regionEn: "Southwest Asia / Iranian Plateau", regionJa: "西南アジア・イラン高原付近",
            detailKo: "비아프리카 남성의 약 90% 이상이 속하는 거대 부계 계통 F가 약 66 kya(95% CI: 63–69 kya)에 형성되었습니다. 유라시아·아메리카·오세아니아 주요 Y 계통(G, H, I, J, K→NO, P→Q/R)이 모두 F에서 뻗어 나갑니다.",
            detailEn: "Macro-haplogroup F (~66 kya, 95% CI 63–69 kya) is ancestral to >90% of non-African paternal lineages worldwide, branching into West Eurasian (G, I, J, R) and East Asian (K→NO→O) trees.",
            detailJa: "非アフリカ男性の9割以上が属する大系統Fが約66 kya(63–69)に形成されました。",
            modernKo: "유라시아·아메리카·오세아니아 남성의 압도적 다수.",
            modernEn: "Ancestral to >90% of non-African males worldwide.",
            modernJa: "ユーラシア・米州・オセアニア男性の大多数。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["yfull_v14", "karafet_2015", "poznik_2016"]
        ),
        LineageNode(
            id: "fam_y_k", routeId: "fam_ahn_y_main", chapterId: "ch3_sahul", familyBranch: .ahnPaternalY,
            lon: 98.5, lat: 19.2, ageKya: 47.0,
            haplogroup: "Y: K", ageLabel: "~47 kya (45–50)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · K (~47 kya, 동남아 다발지)", titleEn: "Ahn (♂) Y-DNA · K (~47 kya, SE Asia)", titleJa: "Ahn(男) 父系 · K (~47 kya, 東南アジア)",
            regionKo: "동남아시아 다발지 추정", regionEn: "Southeast Asia Diversification Hub", regionJa: "東南アジア多様化ハブ",
            detailKo: "약 47 kya(45–50 kya) 동남아시아 일대에서 폭발적으로 분기한 K 계통(Karafet et al. 2015)입니다. 여기서 동아시아·북유라시아로 가는 NO(K2a)와 오세아니아·유럽·아메리카(M, S, P→Q/R)로 뻗는 K2b가 갈라졌습니다.",
            detailEn: "Haplogroup K (~47 kya, 45–50 kya) underwent rapid diversification in Southeast Asia (Karafet et al. 2015), splitting into K2a (NO → East/North Asia) and K2b (Oceania & P→Q/R).",
            detailJa: "約47 kya(45–50)に東南アジアで急速に分岐したK系統(Karafet et al. 2015)。NOとK2bへ分かれます。",
            modernKo: "동아시아(O), 북유라시아(N), 오세아니아(M/S), 유럽·아메리카(R/Q)의 공통 조상.",
            modernEn: "Common ancestor of East Asian O, Siberian N, Oceanian M/S, and Eurasian/American R/Q.",
            modernJa: "東アジアO・北方N・オセアニアM/S・欧米R/Qの共通祖先。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["karafet_2015", "yfull_v14"]
        ),
        LineageNode(
            id: "fam_y_no", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 106.5, lat: 22.2, ageKya: 42.0,
            haplogroup: "Y: NO", ageLabel: "~42 kya (37–46)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · NO (~42 kya)", titleEn: "Ahn (♂) Y-DNA · NO (~42 kya)", titleJa: "Ahn(男) 父系 · NO (~42 kya)",
            regionKo: "동남아 북부 · 남중국 경계 추정", regionEn: "Northern SE Asia / South China", regionJa: "東南アジア北部・南中国",
            detailKo: "약 42 kya(37–46 kya)에 형성된 NO 계통에서 북방 시베리아·핀우그르로 향하는 N과, 동아시아·동남아시아의 핵심 부계 계통인 O(O-M175)가 분기합니다.",
            detailEn: "Formed ~42 kya (37–46 kya), NO split into haplogroup N (spreading across Siberia and Northern Europe) and O-M175 (dominant across East and Southeast Asia).",
            detailJa: "約42 kya(37–46)に形成。北方シベリアのN系統と東アジア主力のO系統に分かれます。",
            modernKo: "동아시아(O) 및 시베리아·우랄(N) 남성의 핵심 뿌리.",
            modernEn: "Root of both East Asian O and Siberian/Uralic N.",
            modernJa: "東アジアOとシベリア・ウラルNの共通の根。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["yfull_v14", "karafet_2015"]
        ),
        LineageNode(
            id: "fam_y_om175", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 111.5, lat: 24.2, ageKya: 37.0,
            haplogroup: "O-M175", ageLabel: "~37 kya (34–39)",
            colorHex: 0x3B82F6, prominent: true, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · O-M175 (~37 kya)", titleEn: "Ahn (♂) Y-DNA · O-M175 (~37 kya)", titleJa: "Ahn(男) 父系 · O-M175 (~37 kya)",
            regionKo: "남중국 · 동남아 추정 (기원지 논쟁)", regionEn: "South China / SE Asia (Debated)", regionJa: "南中国・東南アジア（起源地議論中）",
            detailKo: "한국·중국·일본·동남아시아 남성의 약 70–85%를 차지하는 동아시아 대표 Y-DNA 계통 O-M175가 약 37 kya(34–39 kya)에 형성되었습니다.",
            detailEn: "O-M175 (~37 kya, 34–39 kya) accounts for ~70–85% of paternal lineages across Korea, China, Japan, and Southeast Asia.",
            detailJa: "東アジア・東南アジア男性の約70〜85%を占める代表系統O-M175が約37 kya(34–39)に形成。",
            modernKo: "한국인 남성의 ~75–80%가 O-M175 하위 계통(O-M122, O-M176 등)에 속합니다.",
            modernEn: "~75–80% of Korean males belong to O-M175 subclades (chiefly O-M122 and O-M176).",
            modernJa: "韓国人男性の約75〜80%がO-M175下位系統に属します。",
            debateKo: "O-M175와 O-M122의 정확한 기원지는 남부 기원설(Shi et al. 2005)과 북부·중부 기원설이 학계에서 논의되고 있습니다.",
            debateEn: "The geographic homeland of O-M175 and O-M122 (Southern origin vs. Central/Northern East Asia) remains debated.",
            debateJa: "O-M175・O-M122の起源地は南方起源説と中部・北方説で議論があります。",
            paperIds: ["shi_2005", "wang_li_2013", "yfull_v14"]
        ),
        LineageNode(
            id: "fam_y_om122", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 114.6, lat: 26.8, ageKya: 31.0,
            haplogroup: "O-M122", ageLabel: "~31 kya (29–32)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · O-M122 (~31 kya)", titleEn: "Ahn (♂) Y-DNA · O-M122 (~31 kya)", titleJa: "Ahn(男) 父系 · O-M122 (~31 kya)",
            regionKo: "남중국 → 양쯔강 이북 북상", regionEn: "South China → Northward Expansion", regionJa: "南中国 → 北上拡散",
            detailKo: "약 31 kya(29–32 kya)에 형성된 O-M122(현 명명법 O2)는 Shi et al. (2005) 분석에 따르면 남부 동아시아에서 높은 다양성을 보인 뒤 약 25–30 kya에 양쯔강·황하 방향으로 북상했습니다.",
            detailEn: "O-M122 (~31 kya, 29–32 kya; modern O2) exhibits peak diversity in southern East Asia and expanded northward around 25–30 kya (Shi et al. 2005).",
            detailJa: "約31 kya(29–32)に形成。Shi et al.(2005)は25〜30 kya頃の南方からの北上を推定しています。",
            modernKo: "동아시아 전역에서 평균 ~44%, 한국인 남성의 ~40–45%를 차지하는 최대 부계 계통입니다.",
            modernEn: "Averages ~44% across East Asia and ~40–45% of modern Korean males.",
            modernJa: "東アジア平均約44%、韓国人男性の約40〜45%を占める最大父系系統。",
            debateKo: "현대 분포만으로 과거 기원을 추정하므로 고대 DNA(aDNA) 연구 축적에 따라 세부 이동 경로는 갱신될 수 있습니다.",
            debateEn: "Inferences from modern diversity may be refined as more Paleolithic East Asian aDNA is sequenced.",
            debateJa: "現代分布からの推定は今後の古代DNA研究により更新される可能性があります。",
            paperIds: ["shi_2005", "kim_2011", "jin_2009"]
        ),
        LineageNode(
            id: "fam_y_om134", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 113.5, lat: 32.0, ageKya: 19.0,
            haplogroup: "O-M134", ageLabel: "~19 kya (18–20)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · O-M134 (~19 kya)", titleEn: "Ahn (♂) Y-DNA · O-M134 (~19 kya)", titleJa: "Ahn(男) 父系 · O-M134 (~19 kya)",
            regionKo: "양쯔강·황하 중류 사이 (화중)", regionEn: "Central China / Mid Yellow–Yangtze", regionJa: "華中（長江〜黄河中流域）",
            detailKo: "최종 빙기 극대기(LGM) 말기인 약 19 kya(18–20 kya)에 분기한 O-M134 계통으로, 이후 중국티베트어족과 동아시아 신석기 농경민의 핵심 부계 축을 이룹니다.",
            detailEn: "Arose near the end of the LGM (~19 kya, 18–20 kya), forming a cornerstone paternal lineage of Sino-Tibetan and East Asian Neolithic farmers.",
            detailJa: "最終氷期極大期(LGM)末の約19 kya(18–20)に分岐し、東アジア新石器農耕民の中核系統となりました。",
            modernKo: "한국·중국·티베트·동남아 북부에 광범위하게 분포합니다.",
            modernEn: "Widespread across Korea, China, Tibet, and northern Southeast Asia.",
            modernJa: "韓国・中国・チベット・東南アジア北部に広く分布。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["yan_2014", "wang_li_2013", "kim_2011"]
        ),
        LineageNode(
            id: "fam_y_om117", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 111.8, lat: 35.0, ageKya: 17.0,
            haplogroup: "O-M117", ageLabel: "~17 kya (15–19)",
            colorHex: 0x3B82F6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 · O-M117 (~17 kya)", titleEn: "Ahn (♂) Y-DNA · O-M117 (~17 kya)", titleJa: "Ahn(男) 父系 · O-M117 (~17 kya)",
            regionKo: "황하 중상류 유역", regionEn: "Middle–Upper Yellow River Basin", regionJa: "黄河中上流域",
            detailKo: "약 17 kya(15–19 kya)에 형성된 O-M117(Oα 상위 계통)은 황하 유역 조·기장 농경(양사오·다원커우 문화 등)과 밀접하게 연관되어 있습니다.",
            detailEn: "Formed ~17 kya (15–19 kya), O-M117 (upstream of Oα) is closely linked with Yellow River millet agriculture and Sino-Tibetan dispersals.",
            detailJa: "約17 kya(15–19)に形成。黄河流域の粟・黍農耕と密接に関連します。",
            modernKo: "오늘날 O-M117은 한족 및 티베트버마어 집단에서 매우 우세하며, 한국인에서도 주요 O-M122 하위 분파입니다.",
            modernEn: "Today O-M117 is especially common in Han Chinese and Tibeto-Burman groups, and represents a major O-M122 branch in Korea.",
            modernJa: "現在O-M117は漢族やチベット・ビルマ語族に多く、韓国でも主要O-M122分岐です。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["yan_2014", "wang_2021", "yfull_v14"]
        ),
        LineageNode(
            id: "fam_y_of8", routeId: "fam_ahn_y_main", chapterId: "ch5_eastasia", familyBranch: .ahnPaternalY,
            lon: 115.6, lat: 36.2, ageKya: 12.0,
            haplogroup: "O-F8 (잠정)", ageLabel: "~12 kya · 확장 ~5–7 kya",
            colorHex: 0x3B82F6, prominent: true, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "Ahn(남) 부계 말단 · O-F8 (잠정)", titleEn: "Ahn (♂) Terminal Y-DNA · O-F8 (Tentative)", titleJa: "Ahn(男) 父系末端 · O-F8 (暫定)",
            regionKo: "황하 유역 신석기 확장 → 한반도", regionEn: "Yellow River Neolithic Expansion → Korea", regionJa: "黄河流域新石器拡張 → 韓半島",
            detailKo: "O-F8은 약 12 kya 무렵 분기한 뒤, Yan et al. (2014, PLoS ONE)이 규명한 ‘신석기 3대 슈퍼 조상(Oα)’의 핵심 축으로서 약 5–7 kya(중기 신석기) 황하 유역에서 폭발적인 별 모양(star-like) 인구 확장을 겪었습니다. 이후 신석기~청동기 농경민 이동의 일부로 한반도에 유입된 것으로 추정됩니다.",
            detailEn: "Formed ~12 kya and undergoing explosive star-like Neolithic expansion ~5–7 kya in the Yellow River basin (one of Yan et al. 2014's three Neolithic super-grandfathers, Oα), later entering the Korean Peninsula during Neolithic–Bronze Age farming dispersals.",
            detailJa: "約12 kyaに分岐し、Yan et al.(2014)が示した「新石器3大スーパー祖先(Oα)」の中核として約5〜7 kyaに黄河流域で爆発的に拡大。その後、新石器〜青銅器時代に韓半島へ流入したと推定されます。",
            modernKo: "현대 중국 남성의 ~15% 및 한국 남성의 주요 O2-M117 하위 계통에 해당합니다.",
            modernEn: "Accounts for ~15% of modern Chinese males and a notable share of Korean O-M117 lineages.",
            modernJa: "現代中国人男性の約15%、韓国O-M117系統の主要分枝を占めます。",
            debateKo: "유의: O-F8은 정의 표지자 2개로만 잡힌 잠정(tentative) 판정이며, 정확한 한반도 유입 시기는 미상입니다.",
            debateEn: "Note: O-F8 is a tentative call based on 2 defining markers, and the exact timing of arrival in Korea is uncertain.",
            debateJa: "注意: O-F8は定義マーカー2個による暫定判定であり、韓半島への正確な流入時期は未詳です。",
            paperIds: ["yan_2014", "yfull_v14", "wang_2021", "kim_2011"]
        ),

        // ── Ahn (♂) Maternal mtDNA Nodes (Rose Coral) ──
        LineageNode(
            id: "fam_mt_m", routeId: "fam_ahn_mt", chapterId: "ch2_ooa", familyBranch: .ahnMaternalMt,
            lon: 78.5, lat: 15.2, ageKya: 55.0,
            haplogroup: "mt: M", ageLabel: "~49–61 kya",
            colorHex: 0xF43F5E, prominent: false, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Ahn(남) 모계 · M (~49–61 kya)", titleEn: "Ahn (♂) mtDNA · M (~49–61 kya)", titleJa: "Ahn(男) 母系 · M (~49–61 kya)",
            regionKo: "남아시아 / 동아시아 추정지", regionEn: "South Asia / East Asia", regionJa: "南アジア・東アジア推定地",
            detailKo: "출아프리카 직후 L3에서 갈라진 두 거대 모계 줄기 중 남부 해안 경로를 따라 빠르게 동진한 매크로 하플로그룹 M(~49–61 kya, Soares et al. 2009)입니다.",
            detailEn: "Macro-haplogroup M (~49–61 kya, Soares et al. 2009) was one of two foundational non-African mtDNA branches from L3, spreading rapidly along the southern Asian rim.",
            detailJa: "出アフリカ直後にL3から分岐し、南部沿岸ルートで急速に東進したマクロ系統M(~49–61 kya)。",
            modernKo: "남아시아·동아시아·동남아시아 여성 모계의 절반 이상을 차지합니다.",
            modernEn: "Accounts for over half of maternal lineages across South, East, and Southeast Asia.",
            modernJa: "南アジア・東アジア・東南アジア母系の半数以上を占めます。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["soares_2009", "tanaka_2004"]
        ),
        LineageNode(
            id: "fam_mt_m7", routeId: "fam_ahn_mt", chapterId: "ch5_eastasia", familyBranch: .ahnMaternalMt,
            lon: 111.5, lat: 20.4, ageKya: 55.0,
            haplogroup: "mt: M7", ageLabel: "~55 kya (42–68)",
            colorHex: 0xF43F5E, prominent: false, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Ahn(남) 모계 · M7 (~55 kya)", titleEn: "Ahn (♂) mtDNA · M7 (~55 kya)", titleJa: "Ahn(男) 母系 · M7 (~55 kya)",
            regionKo: "남중국 · 동남아시아 기원 추정", regionEn: "South China / Southeast Asia", regionJa: "南中国・東南アジア起源推定",
            detailKo: "동아시아 해안·도서 지역에 특유한 M7 계통이 약 55 kya(95% CI: 42–68 kya) 남중국·동남아시아 연안에서 형성되어 M7a(한·일), M7b/M7c(남중국·동남아·오스트로네시아)로 분화했습니다.",
            detailEn: "M7 (~55 kya, 95% CI 42–68 kya) arose along coastal South China / Southeast Asia, splitting into M7a (Korea & Japan) and M7b/M7c (South China & Island SE Asia).",
            detailJa: "約55 kya(42–68)に南中国・東南アジア沿岸で形成され、M7a(韓日)やM7b/cへ分化しました。",
            modernKo: "동아시아 연안 및 열도 집단 전반에 널리 분포합니다.",
            modernEn: "Widespread across coastal East Asia, Korea, Japan, and Southeast Asia.",
            modernJa: "東アジア沿岸および列島集団に広く分布。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["soares_2009", "tanaka_2004"]
        ),
        LineageNode(
            id: "fam_mt_m7a", routeId: "fam_ahn_mt", chapterId: "ch5_eastasia", familyBranch: .ahnMaternalMt,
            lon: 122.2, lat: 27.0, ageKya: 28.0,
            haplogroup: "mt: M7a", ageLabel: "~28 kya (17–38)",
            colorHex: 0xF43F5E, prominent: true, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Ahn(남) 모계 · M7a (~28 kya · 대륙붕)", titleEn: "Ahn (♂) mtDNA · M7a (~28 kya · Exposed Shelf)", titleJa: "Ahn(男) 母系 · M7a (~28 kya・露出した大陸棚)",
            regionKo: "LGM 당시 드러난 동중국해 대륙붕 추정", regionEn: "Exposed East China Sea Shelf (LGM)", regionJa: "当時露出した東シナ海大陸棚と推定",
            detailKo: "약 28 kya(17–38 kya) 최종 빙하기 해수면이 100~130 m 하강했을 때 육지로 드러나 있던 동중국해·서해 대륙붕 일대에서 형성된 것으로 추정됩니다. 상단의 ‘빙하기 해안선 연동’을 켜면 당시 M7a 조상들이 걸어 다녔던 드넓은 대륙붕 평원이 3D 지구본 위에 그대로 나타납니다!",
            detailEn: "Arose ~28 kya (17–38 kya) on the vast East China Sea continental shelf exposed when LGM sea levels fell -100 to -130 m. Enable 'Ice Age Coast Sync' to see the dry shelf beneath this node!",
            detailJa: "約28 kya(17–38)、氷河期の海面低下で陸地化していた東シナ海大陸棚上で形成されたと推定されます。「氷河期海岸線連動」をONにすると当時の陸棚が3D地球上に再現されます。",
            modernKo: "오늘날 M7a는 일본(조몬·류큐·본토)과 한국에 집중 분포합니다(Tanaka et al. 2004).",
            modernEn: "Today M7a is heavily concentrated in Japan (including Ryukyu & Jomon ancestry) and Korea.",
            modernJa: "現在M7aは日本と韓国に集中して分布しています(Tanaka et al. 2004)。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["tanaka_2004", "soares_2009"]
        ),
        LineageNode(
            id: "fam_mt_m7a1", routeId: "fam_ahn_mt", chapterId: "ch5_eastasia", familyBranch: .ahnMaternalMt,
            lon: 127.6, lat: 30.6, ageKya: 19.0,
            haplogroup: "M7a1", ageLabel: "~19 kya (11–27)",
            colorHex: 0xF43F5E, prominent: false, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Ahn(남) 모계 · M7a1 (~19 kya)", titleEn: "Ahn (♂) mtDNA · M7a1 (~19 kya)", titleJa: "Ahn(男) 母系 · M7a1 (~19 kya)",
            regionKo: "동중국해 북부 · 류큐/규슈 연안", regionEn: "Northern East China Sea / Ryukyu–Kyushu", regionJa: "東シナ海北部・琉球〜九州沿岸",
            detailKo: "최종 빙기 극대기 직후 해수면 상승이 시작되던 약 19 kya(11–27 kya)에 분화한 하위 계통 M7a1입니다. 대륙붕이 점차 잠기면서 한반도 남단·규슈·류큐 열도 연안으로 확산했습니다.",
            detailEn: "Diverged ~19 kya (11–27 kya) as post-LGM sea levels began rising across the East China Sea shelf, dispersing toward Kyushu, the Ryukyus, and southern Korea.",
            detailJa: "LGM直後の約19 kya(11–27)に分化し、大陸棚の水没に伴い九州・琉球・韓半島南部へ広がりました。",
            modernKo: "일본 열도와 한국 남부·전역에 걸쳐 나타나는 핵심 M7a 하위 분파.",
            modernEn: "Principal M7a subbranch across Japan and Korea.",
            modernJa: "日本列島と韓国に広く見られる主要M7a下位系統。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["tanaka_2004", "soares_2009"]
        ),
        LineageNode(
            id: "fam_mt_m7a1a", routeId: "fam_ahn_mt", chapterId: "ch5_eastasia", familyBranch: .ahnMaternalMt,
            lon: 130.6, lat: 33.4, ageKya: 14.0,
            haplogroup: "M7a1a", ageLabel: "~12–17 kya",
            colorHex: 0xF43F5E, prominent: true, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Ahn(남) 모계 말단 · M7a1a (~12–17 kya)", titleEn: "Ahn (♂) Terminal mtDNA · M7a1a (~12–17 kya)", titleJa: "Ahn(男) 母系末端 · M7a1a (~12–17 kya)",
            regionKo: "대한해협 · 일본·한국 연안 → 서울", regionEn: "Korea Strait / Japan & Korea → Seoul", regionJa: "対馬海峡・日韓沿岸 → ソウル",
            detailKo: "후기 빙하기~홀로세 초입(약 12–17 kya) 대한해협·일본·한반도 권역에서 형성된 Ahn(남) 모계 말단 계통입니다. 해안 어로·수렵채집 집단의 유서 깊은 동아시아 해양 모계 유산을 보여줍니다.",
            detailEn: "Ahn's terminal maternal lineage M7a1a (~12–17 kya) arose across the Japan–Korea maritime sphere during the terminal Pleistocene, reflecting deep coastal Paleolithic roots in Northeast Asia.",
            detailJa: "約12〜17 kyaに日韓海域で形成されたAhn(男)の母系末端系統。東アジア沿岸集団の深い歴史を映します。",
            modernKo: "오늘날 M7a 및 M7a1a는 일본과 한국에 집중 분포합니다(Tanaka et al. 2004).",
            modernEn: "Today M7a/M7a1a is concentrated predominantly in Japan and Korea (Tanaka et al. 2004).",
            modernJa: "今日M7a・M7a1aは日本と韓国に集中しています(Tanaka et al. 2004)。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["tanaka_2004", "jin_2009", "soares_2009"]
        ),

        // ── Lee (♀) Maternal mtDNA Nodes — Shared by Children (Emerald Green) ──
        LineageNode(
            id: "fam_lee_n", routeId: "fam_lee_mt_main", chapterId: "ch2_ooa", familyBranch: .leeMaternalMt,
            lon: 54.5, lat: 27.0, ageKya: 63.0,
            haplogroup: "mt: N", ageLabel: "~58–71 kya",
            colorHex: 0x10B981, prominent: false, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Lee(여) 모계 · N (~58–71 kya)", titleEn: "Lee (♀) mtDNA · N (~58–71 kya)", titleJa: "Lee(女) 母系 · N (~58–71 kya)",
            regionKo: "서남아시아 추정", regionEn: "Southwest Asia", regionJa: "西南アジア推定",
            detailKo: "L3에서 갈라진 또 하나의 거대 모계 줄기 N(~58–71 kya, 서남아시아 추정)입니다. Ahn 모계(M)가 인도양 남부 해안으로 향한 반면, Lee 모계(N→N9)는 유라시아 내륙·북부 초원 벨트를 따라 북동진했습니다.",
            detailEn: "Macro-haplogroup N (~58–71 kya, SW Asia) diverged from L3 opposite M. While Ahn's maternal line (M) followed the southern Indian Ocean rim, Lee's line (N→N9) traveled inland across northern/central Eurasia.",
            detailJa: "L3から分岐したもう一つの大母系系統N(~58–71 kya)。南岸を進んだMに対し、Lee母系(N→N9)はユーラシア内陸・北方ベルトを北東進しました。",
            modernKo: "유럽(R→H/U), 북아시아(A/N9/Y), 아메리카(A2/X2a) 모계의 거대 뿌리입니다.",
            modernEn: "Ancestral to European (H/U), North/East Asian (A/N9/Y), and Native American (A2/X2a) maternal lines.",
            modernJa: "欧州・北アジア・米州母系の巨大な根幹です。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["soares_2009", "derenko_2020"]
        ),
        LineageNode(
            id: "fam_lee_n9", routeId: "fam_lee_mt_main", chapterId: "ch5_eastasia", familyBranch: .leeMaternalMt,
            lon: 103.5, lat: 35.0, ageKya: 48.0,
            haplogroup: "mt: N9", ageLabel: "~48 kya (34–63)",
            colorHex: 0x10B981, prominent: false, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Lee(여) 모계 · N9 (~48 kya)", titleEn: "Lee (♀) mtDNA · N9 (~48 kya)", titleJa: "Lee(女) 母系 · N9 (~48 kya)",
            regionKo: "몽골고원 남부 · 내륙 동아시아", regionEn: "Southern Mongolian Plateau / Inner Asia", regionJa: "モンゴル高原南部・内陸アジア",
            detailKo: "약 48 kya(34–63 kya)에 형성된 동·동북아시아 특유 모계 계통 N9입니다. N9a(한·중·일 널리 분포), N9b(일본·연해주), 그리고 아무르·오호츠크 극동으로 향한 하플로그룹 Y로 분화했습니다.",
            detailEn: "East/Northeast Asian haplogroup N9 (~48 kya, 34–63 kya) branched into N9a, N9b, and haplogroup Y which moved northeast into the Amur basin.",
            detailJa: "約48 kya(34–63)に形成された東・北東アジア特有系統N9。N9a・N9bおよびアムール川へ向かうY系統に分かれました。",
            modernKo: "한국·일본·만주·시베리아 동부 전역에 걸쳐 나타납니다.",
            modernEn: "Distributed across Korea, Japan, Manchuria, and the Russian Far East.",
            modernJa: "韓国・日本・満州・極東シベリアに分布。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["soares_2009", "derenko_2020", "tanaka_2004"]
        ),
        LineageNode(
            id: "fam_lee_y", routeId: "fam_lee_mt_main", chapterId: "ch5_eastasia", familyBranch: .leeMaternalMt,
            lon: 131.8, lat: 50.2, ageKya: 22.0,
            haplogroup: "mt: Y", ageLabel: "~22 kya (12–33)",
            colorHex: 0x10B981, prominent: true, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Lee(여) 모계 · Y (~22 kya · 아무르 유역)", titleEn: "Lee (♀) mtDNA · Y (~22 kya · Amur Basin)", titleJa: "Lee(女) 母系 · Y (~22 kya・アムール流域)",
            regionKo: "아무르강(흑룡강) 유역 추정", regionEn: "Amur River Basin", regionJa: "アムール川流域推定",
            detailKo: "최종 빙기 극대기(LGM) 무렵인 약 22 kya(12–33 kya) 아무르강(흑룡강) 유역에서 형성된 독특한 북동아시아 모계 계통 Y입니다. 혹독한 빙하기 극동 피난처(refugium)에서 살아남은 어로·수렵 집단의 흔적을 간직하고 있습니다.",
            detailEn: "Arose around the LGM (~22 kya, 12–33 kya) in the Amur River basin — a distinctive Northeast Asian maternal lineage shaped in Ice Age Far Eastern refugia.",
            detailJa: "最終氷期極大期頃の約22 kya(12–33)にアムール川流域で形成された北東アジア特有の母系系統Y。",
            modernKo: "오늘날 Y 계통 집중 분포(약): 니브흐 66% · 울치 38% · 아이누 20% (Starikovskaya; Derenko).",
            modernEn: "Peak modern frequencies of Y: Nivkh ~66%, Ulch ~38%, Ainu ~20% (Starikovskaya; Derenko).",
            modernJa: "現在のY系統集中（約）：ニヴフ66%・ウリチ38%・アイヌ20%。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["starikovskaya_2005", "derenko_2020", "robbeets_2021"]
        ),
        LineageNode(
            id: "fam_lee_y1", routeId: "fam_lee_mt_main", chapterId: "ch5_eastasia", familyBranch: .leeMaternalMt,
            lon: 140.8, lat: 53.6, ageKya: 13.0,
            haplogroup: "mt: Y1 (자녀공유)", ageLabel: "~13 kya (5–22)",
            colorHex: 0x10B981, prominent: true, isConvergenceStar: false, isArchaic: false, category: .maternalMt,
            titleKo: "Lee(여) 모계 말단 · Y1 (~13 kya · 자녀 공유)", titleEn: "Lee (♀) Terminal mtDNA · Y1 (~13 kya · Children)", titleJa: "Lee(女) 母系末端 · Y1 (~13 kya・子共有)",
            regionKo: "오호츠크해 연안 · 사할린 → 남하 → 서울", regionEn: "Okhotsk Coast / Sakhalin → Southward → Seoul", regionJa: "オホーツク海沿岸・サハリン → 南下 → ソウル",
            detailKo: "약 13 kya(95% CI: 5–22 kya) 오호츠크해 연안·사할린·아무르 하류 권역에서 형성된 Lee(여) 모계 말단 계통 Y1입니다. 고대 오호츠크 문화·아무르 신석기인(악마문 동굴 등)과 연결되며, 이후 연해주·동해안을 따라 한반도로 남하했습니다. 미토콘드리아 DNA는 어머니에게서만 유전되므로 자녀분들 역시 이 Y1 계통을 그대로 물려받습니다.",
            detailEn: "Lee's terminal maternal lineage Y1 (~13 kya, 5–22 kya) formed along the Okhotsk coast / Sakhalin / Lower Amur before spreading southward to the Korean Peninsula. Because mtDNA is strictly maternally inherited, all of Lee's children carry this exact Y1 lineage.",
            detailJa: "約13 kya(5–22)にオホーツク海沿岸・サハリン周辺で形成されたLee(女)の母系末端系統Y1。後に韓半島へ南下し、母系遺伝のため子ども全員もこのY1系統を受け継ぎます。",
            modernKo: "니브흐(66%)·울치(38%)·아이누(20%)에서 최고 빈도이며, 한국인(~2%)과 일본인에서도 북방 아무르 유산으로 확인됩니다.",
            modernEn: "Peaks in Nivkh (~66%), Ulch (~38%), and Ainu (~20%), and persists in modern Koreans (~2%) and Japanese as an Amur–Okhotsk maternal signature.",
            modernJa: "ニヴフ66%・ウリチ38%・アイヌ20%で最高頻度。現代韓国人(約2%)にも北方アムール遺産として見られます。",
            debateKo: "Y1의 정확한 한반도 남하 시기는 미상이며, 고대 동북아·신석기 한반도 aDNA 연구가 진전되면서 더 정교해지고 있습니다.",
            debateEn: "The exact timing of Y1's southward arrival in Korea is unknown and continues to be clarified by Northeast Asian ancient DNA.",
            debateJa: "Y1の韓半島南下の正確な時期は未詳であり、古代DNA研究により解明が進んでいます。",
            paperIds: ["starikovskaya_2005", "derenko_2020", "robbeets_2021", "wang_2021"]
        ),

        // ═══════════════════════════════════════════════════════════════════
        // GLOBAL HUMAN PHYLOGEOGRAPHY LANDMARK & ARCHAIC ADMIXTURE NODES
        // ═══════════════════════════════════════════════════════════════════
        LineageNode(
            id: "glb_jebel", routeId: "glb_africa_west", chapterId: "ch1_africa", familyBranch: nil,
            lon: -8.5, lat: 31.8, ageKya: 280.0,
            haplogroup: "H. sapiens ~300k", ageLabel: "~300 kya",
            colorHex: 0xF59E0B, prominent: false, isConvergenceStar: false, isArchaic: false, category: .combinedGlobal,
            titleKo: "제벨 이르후드 · 초기 호모 사피엔스", titleEn: "Jebel Irhoud · Earliest H. sapiens", titleJa: "ジェベル・イルード最古級サピエンス",
            regionKo: "모로코 (북아프리카)", regionEn: "Morocco, North Africa", regionJa: "モロッコ（北アフリカ）",
            detailKo: "약 30만 년 전 화석으로, 현생 인류가 동아프리카 한 지점이 아니라 아프리카 대륙 전체가 연결된 ‘범아프리카(Pan-African)’ 집단 구조에서 진화했음을 보여줍니다.",
            detailEn: "~300 kya fossils demonstrating that Homo sapiens evolved across an interconnected Pan-African population network rather than a single Garden of Eden.",
            detailJa: "約30万年前の化石。ホモ・サピエンスが単一地点ではなくアフリカ全土のネットワークで進化したことを示します。",
            modernKo: "아프리카 대륙은 인류 전체 유전 다양성의 80% 이상을 보유합니다.",
            modernEn: "Africa retains >80% of all human genetic diversity today.",
            modernJa: "アフリカは全人類の遺伝的多様性の80%以上を保持しています。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["karmin_2015"]
        ),
        LineageNode(
            id: "glb_neanderthal", routeId: "glb_ooa_north", chapterId: "ch2_ooa", familyBranch: nil,
            lon: 45.0, lat: 33.0, ageKya: 55.0,
            haplogroup: "🧬 네안데르탈 혼혈", ageLabel: "~50–60 kya",
            colorHex: 0xF97316, prominent: true, isConvergenceStar: false, isArchaic: true, category: .combinedGlobal,
            titleKo: "네안데르탈인 혼혈 (Neanderthal Admixture)", titleEn: "Neanderthal Admixture Event", titleJa: "ネアンデルタール人との交雑",
            regionKo: "서남아시아 · 레반트·자그로스", regionEn: "Southwest Asia / Levant & Zagros", regionJa: "西南アジア・レバント〜ザグロス",
            detailKo: "출아프리카 직후 현생 인류가 서남아시아에서 네안데르탈인과 교배했습니다. 이로 인해 오늘날 유럽인·동아시아인·아메리카 원주민 등 모든 비아프리카 인류 유전체에 약 1.5–2.1%(동아시아인은 약간 더 높은 ~2%)의 네안데르탈 DNA가 남아 면역·피부·고지대 적응에 영향을 미칩니다.",
            detailEn: "Shortly after leaving Africa (~50–60 kya), modern humans interbred with Neanderthals in West Asia, leaving ~1.5–2.1% Neanderthal ancestry in all present-day non-African populations (slightly higher ~2% in East Asians).",
            detailJa: "出アフリカ直後に西アジアでネアンデルタール人と交雑。現代の全非アフリカ人ゲノムに約1.5〜2.1%（東アジア人は約2%）の痕跡が残ります。",
            modernKo: "Y염색체와 mtDNA에는 네안데르탈 계통이 남아있지 않지만, 상염색체 전역에 약 2%가 보존되어 있습니다.",
            modernEn: "Absent from modern Y-DNA and mtDNA, yet preserved across ~2% of non-African autosomes.",
            modernJa: "Y・mtDNAには残存しませんが、常染色体の約2%に保存されています。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["wang_2021", "karmin_2015"]
        ),
        LineageNode(
            id: "glb_denisovan", routeId: "glb_sahul_express", chapterId: "ch3_sahul", familyBranch: nil,
            lon: 112.0, lat: -3.5, ageKya: 50.0,
            haplogroup: "🧬 데니소바 혼혈", ageLabel: "~45–52 kya",
            colorHex: 0xFB923C, prominent: true, isConvergenceStar: false, isArchaic: true, category: .combinedGlobal,
            titleKo: "데니소바인 혼혈 & 사훌(호주) 이주", titleEn: "Denisovan Admixture & Sahul Crossing", titleJa: "デニソワ人との交雑とサフル横断",
            regionKo: "순다랜드 · 월리시아 · 사훌", regionEn: "Sundaland, Wallacea & Sahul", regionJa: "スンダランド・ワラセア・サフル",
            detailKo: "남부 해안 급행 경로를 따라 동남아·월리시아를 건넌 현생 인류는 서로 다른 데니소바인 집단과 최소 두 차례 혼혈했습니다. 티베트인의 고산 저산소 적응 유전자(EPAS1) 역시 데니소바인에서 유래했습니다.",
            detailEn: "Modern humans crossing Sundaland and Wallacea interbred with multiple Denisovan populations, contributing ~3–5% ancestry to Papuans/Aboriginal Australians and the high-altitude EPAS1 allele in Tibetans.",
            detailJa: "スンダランド・ワラセアを通過した人類はデニソワ人と交雑。パプア・豪州先住民に3〜5%、チベット人の高地適応遺伝子EPAS1をもたらしました。",
            modernKo: "파푸아·호주 원주민 ~3–5%, 필리핀 아이타 ~5%, 동아시아인 ~0.1–0.2%.",
            modernEn: "Papuans/Aboriginal Australians ~3–5%; East Asians ~0.1–0.2%.",
            modernJa: "パプア・豪州先住民3〜5%、東アジア人0.1〜0.2%。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["karafet_2015", "wang_2021"]
        ),
        LineageNode(
            id: "glb_sahul_node", routeId: "glb_sahul_express", chapterId: "ch3_sahul", familyBranch: nil,
            lon: 133.5, lat: -14.5, ageKya: 50.0,
            haplogroup: "Sahul (C/S/P)", ageLabel: "~50–65 kya",
            colorHex: 0x06B6D4, prominent: false, isConvergenceStar: false, isArchaic: false, category: .combinedGlobal,
            titleKo: "사훌 대륙 최초 도달 (호주·뉴기니)", titleEn: "First Peopling of Sahul (Australia)", titleJa: "サフル大陸到達（豪州・ニューギニア）",
            regionKo: "북호주 마제드베베 (Madjedbebe)", regionEn: "Northern Australia (Madjedbebe)", regionJa: "北オーストラリア",
            detailKo: "외해 항해 기술을 이용해 월리시아 해협을 건너 사훌 대륙에 도달한 인류는 이후 약 5만 년간 독자적인 대륙 문화를 이어왔습니다.",
            detailEn: "Reaching Sahul via open-sea watercraft crossings over Wallacea, Aboriginal Australians and Papuans maintained continuous presence for >50,000 years.",
            detailJa: "外洋航海によりワラセア海峡を越え、約5万年以上にわたり独自の文化を築きました。",
            modernKo: "Y: C1b2, S, M · mt: M42, P, Q, O.",
            modernEn: "Y: C1b2, S, M · mt: M42, P, Q, O.",
            modernJa: "Y: C1b2, S, M · mt: M42, P, Q, O.",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["karafet_2015"]
        ),
        LineageNode(
            id: "glb_yamnaya", routeId: "glb_steppe_yamnaya", chapterId: "ch4_europe", familyBranch: nil,
            lon: 46.0, lat: 48.5, ageKya: 5.5,
            haplogroup: "R1b · R1a", ageLabel: "~5 kya (Yamnaya)",
            colorHex: 0xC084FC, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "스텝 얌나야 유목민 확장 (R1b / R1a)", titleEn: "Steppe Yamnaya Expansion (R1b / R1a)", titleJa: "ステップ・ヤムナヤ牧畜民拡張",
            regionKo: "흑해-카스피해 북부 초원", regionEn: "Pontic-Caspian Steppe", regionJa: "黒海・カスピ海ステップ",
            detailKo: "약 5천 년 전 말과 바퀴 달린 수레를 이용한 얌나야 목축민이 유럽과 중앙·남아시아로 폭발적으로 확산하며 인도유럽어족과 Y-DNA R1b·R1a를 전파했습니다.",
            detailEn: "Around 5 kya, mobile Yamnaya horse-and-wagon pastoralists expanded across Europe and South Asia, spreading Indo-European languages and Y-DNA R1b/R1a.",
            detailJa: "約5千年前に馬と車輪を用いたヤムナヤ牧畜民が欧州・南アジアへ拡大し、印欧語族とR1b・R1aを広めました。",
            modernKo: "서유럽 남성의 ~60–80%(R1b), 동유럽·북인도의 ~40–50%(R1a).",
            modernEn: "~60–80% of Western European males (R1b) and ~40–50% in Eastern Europe / North India (R1a).",
            modernJa: "西欧男性の60〜80%(R1b)、東欧・北インドの40〜50%(R1a)。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["karmin_2015", "poznik_2016"]
        ),
        LineageNode(
            id: "glb_korea_om176_node", routeId: "glb_korea_om176", chapterId: "ch5_eastasia", familyBranch: nil,
            lon: 124.5, lat: 40.2, ageKya: 5.5,
            haplogroup: "O-M176 (O1b2)", ageLabel: "~5–9 kya (서요하→한·일)",
            colorHex: 0x60A5FA, prominent: false, isConvergenceStar: false, isArchaic: false, category: .paternalY,
            titleKo: "서요하·한반도·야요이 축 (O-M176)", titleEn: "West Liao → Korea → Yayoi (O-M176)", titleJa: "西遼河・韓半島・弥生 (O-M176)",
            regionKo: "요동 · 한반도 · 일본 규슈", regionEn: "Liaodong, Korea & Kyushu", regionJa: "遼東・韓半島・九州",
            detailKo: "한국 남성의 또 다른 대표 Y 계통인 O-M176(O1b2, 약 30%, Kim et al. 2011)은 서요하·만주·한반도에서 성장해 기원전 1천년기 야요이 이주를 통해 일본 열도(~32%)로도 확산했습니다. Robbeets et al. (2021)은 서요하 조·기장 농경 확산과 트랜스유라시아 어족의 연관을 제시했습니다.",
            detailEn: "Alongside O-M122, Y-DNA O-M176 (O1b2) represents ~30% of Korean males (Kim et al. 2011) and ~32% of Japanese males via Yayoi migrations, linked with West Liao / Korean agricultural dispersals (Robbeets et al. 2021).",
            detailJa: "韓国男性の約30%、日本男性の約32%を占めるO-M176(O1b2)系統。西遼河・韓半島農耕と弥生移住を結びつけます。",
            modernKo: "한국 ~30%, 일본 ~32%, 만주·연해주 일부 집중 분포.",
            modernEn: "Highly specific to Korea (~30%), Japan (~32%), and adjacent Manchuria.",
            modernJa: "韓国約30%、日本約32%に集中分布。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["kim_2011", "robbeets_2021", "jin_2009"]
        ),
        LineageNode(
            id: "glb_beringia", routeId: "glb_americas_pacific", chapterId: "ch6_americas", familyBranch: nil,
            lon: -168.0, lat: 65.5, ageKya: 20.0,
            haplogroup: "Beringia (Q / A2)", ageLabel: "~25–16 kya",
            colorHex: 0xEC4899, prominent: true, isConvergenceStar: false, isArchaic: false, category: .combinedGlobal,
            titleKo: "베링기아 정체기 (Beringian Standstill)", titleEn: "Beringian Standstill (LGM Land Bridge)", titleJa: "ベーリング陸橋停滞期",
            regionKo: "베링 육교 (LGM -130 m 노출)", regionEn: "Exposed Beringia Shelf", regionJa: "露出したベーリング陸橋",
            detailKo: "최종 빙기 극대기에 육지로 연결된 베링기아에서 아메리카 원주민 조상 집단이 수천 년간 고립되며 고유 변이(Y: Q-M3 / mt: A2, B2, C1, D1)를 축적한 뒤 빙하 후퇴와 함께 아메리카 대륙으로 남하했습니다.",
            detailEn: "Isolated on the exposed Beringian land bridge during the LGM, ancestral Native Americans accumulated unique Y (Q-M3) and mtDNA (A2, B2, C1, D1) lineages before dispersing south after 16 kya.",
            detailJa: "LGMに露出したベーリング陸橋で数千年間孤立し、固有系統(Q-M3, A2/B2/C1/D1)を蓄積した後にアメリカ大陸へ南下しました。",
            modernKo: "북미·중남미 아메리카 원주민 전체의 공통 조상 계통.",
            modernEn: "Ancestral to Indigenous peoples across North, Central, and South America.",
            modernJa: "北中南米の先住民全体の共通祖先系統。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["poznik_2016", "soares_2009"]
        ),
        LineageNode(
            id: "glb_polynesia_node", routeId: "glb_austronesian_pacific", chapterId: "ch7_polynesia", familyBranch: nil,
            lon: -149.5, lat: -17.5, ageKya: 1.1,
            haplogroup: "Polynesia (B4a1a1)", ageLabel: "~5.5–0.8 kya",
            colorHex: 0x14B8A6, prominent: false, isConvergenceStar: false, isArchaic: false, category: .combinedGlobal,
            titleKo: "폴리네시아 대항해 허브 (타히티·태평양)", titleEn: "Polynesian Voyaging Hub (Tahiti / Pacific)", titleJa: "ポリネシア大航海ハブ（タヒチ）",
            regionKo: "소시에테 제도 · 폴리네시아 삼각형", regionEn: "Society Islands / Polynesian Triangle", regionJa: "ソシエテ諸島・ポリネシア",
            detailKo: "대만에서 출발한 오스트로네시아 항해민이 쌍동선 카누와 천문 항법으로 하와이, 라파누이(이스터섬), 뉴질랜드까지 지구 마지막 미개척 대륙·섬들에 정착했습니다.",
            detailEn: "Double-hulled voyaging canoes launched from central Polynesia to settle Hawaiʻi, Rapa Nui, and Aotearoa/New Zealand — completing humanity's global settlement.",
            detailJa: "台湾発の航海民が双胴カヌーと天文航法でハワイ・イースター島・NZへ到達し、人類の地球到達を完結させました。",
            modernKo: "폴리네시아 전역의 mtDNA B4a1a1(폴리네시아 모티프) 및 Y-DNA O1a/C2a.",
            modernEn: "Polynesian motif mtDNA B4a1a1 and Y-DNA O1a/C2a across Oceania.",
            modernJa: "ポリネシア全域のmtDNA B4a1a1およびY-DNA O1a/C2a。",
            debateKo: nil, debateEn: nil, debateJa: nil,
            paperIds: ["wang_2021", "soares_2009"]
        )
    ]

    // MARK: - 14 Peer-Reviewed Scientific Sources (Matching Uploaded Map + Global Phylogeography)

    static let papers: [LineagePaper] = [
        LineagePaper(
            id: "yfull_v14", shortCitation: "YFull YTree v14.07 & MTree",
            authors: "YFull Phylogeny Team", year: "2026", journal: "YFull YTree v14.07 & MTree",
            title: "High-Resolution Human Y-Chromosome & Mitochondrial Phylogenetic Age Estimates",
            doi: "https://www.yfull.com/tree/",
            findingKo: "Ahn 부계 Y염색체 각 분기점(CT ~88, F ~66, K ~47, NO ~42, O-M175 ~37, M122 ~31, M134 ~19, M117 ~17, O-F8 ~12 kya)의 형성 연대 및 95% 신뢰구간 산출 근거.",
            findingEn: "Formation age estimates and 95% CIs for Ahn paternal Y-DNA nodes CT (~88) through O-F8 (~12 kya).",
            findingJa: "Ahn父系Y染色体各分岐点(CT〜O-F8)の形成年代および95%信頼区間の根拠。"
        ),
        LineagePaper(
            id: "soares_2009", shortCitation: "Soares et al. 2009 (AJHG)",
            authors: "Soares, P. et al.", year: "2009", journal: "American Journal of Human Genetics",
            title: "Correcting for Purifying Selection: An Improved Human Mitochondrial Molecular Clock",
            doi: "10.1016/j.ajhg.2009.05.001",
            findingKo: "정화 선택(purifying selection)을 보정한 전장 mtDNA 분자시계 구축. L3(~72), M(~49–61), N(~58–71), M7(~55), M7a(~28), N9(~48), Y(~22), Y1(~13 kya) 연대 및 95% CI의 표준 근거.",
            findingEn: "Recalibrated whole-mtDNA molecular clock accounting for purifying selection; baseline dating for L3, M, N, M7a, N9, Y, and Y1.",
            findingJa: "純化選択を補正した全mtDNA分子時計。L3・M・N・M7a・N9・Y・Y1年代推定の標準根拠。"
        ),
        LineagePaper(
            id: "shi_2005", shortCitation: "Shi et al. 2005 (AJHG)",
            authors: "Shi, H. et al.", year: "2005", journal: "American Journal of Human Genetics",
            title: "Y-Chromosome Evidence of Southern Origin of the East Asian-Specific Haplogroup O3-M122",
            doi: "10.1086/444436",
            findingKo: "동아시아 2,300여 명 Y염색체 분석을 통해 O-M122(평균 ~44.3%)가 남부 동아시아에서 가장 높은 다양성을 보이며 약 25–30 kya에 북상했음을 제시.",
            findingEn: "Analyzed >2,300 East Asian Y chromosomes showing peak O-M122 diversity in southern East Asia and northward migration ~25–30 kya.",
            findingJa: "2,300名超のY染色体解析によりO-M122の南方起源と約25〜30 kyaの北上を提案。"
        ),
        LineagePaper(
            id: "yan_2014", shortCitation: "Yan et al. 2014 (PLoS ONE)",
            authors: "Yan, S., Wang, C.-C., Jin, L. et al.", year: "2014", journal: "PLoS ONE",
            title: "Y Chromosomes of 40% Chinese Descend from Three Neolithic Super-Grandfathers",
            doi: "10.1371/journal.pone.0105691",
            findingKo: "동아시아 Y염색체 정밀 시퀀싱으로 약 5–7 kya(중기 신석기) 황하·양쯔강 유역에서 Oα(O-M117/O-F8 포함) 등 3대 부계 조상의 별 모양(star-like) 폭발적 확장을 규명.",
            findingEn: "Sequenced 3.9 Mbp of East Asian Y chromosomes revealing three mid-Neolithic star-like bursts (~5–7 kya), including Oα (O-M117 / O-F8).",
            findingJa: "約5〜7 kyaの中期新石器時代にOα(O-F8含む)など3大父系祖先の爆発的拡大を解明。"
        ),
        LineagePaper(
            id: "tanaka_2004", shortCitation: "Tanaka et al. 2004 (Genome Res.)",
            authors: "Tanaka, M. et al.", year: "2004", journal: "Genome Research",
            title: "Mitochondrial Genome Variation in Eastern Asia and the Peopling of Japan",
            doi: "10.1101/gr.2286304",
            findingKo: "동아시아 대규모 전장 mtDNA 계통수 구축. Ahn 모계인 M7a 및 M7a1a가 일본 열도와 한반도에 집중 분포하는 고유 동아시아 해양·연안 계통임을 규명.",
            findingEn: "Mapped complete East Asian mitogenomes showing M7a and M7a1a as distinctive maternal lineages concentrated in Japan and Korea.",
            findingJa: "大規模東アジアmtDNA系統樹を構築し、M7a・M7a1aが日本と韓国に集中する系統であることを解明。"
        ),
        LineagePaper(
            id: "starikovskaya_2005", shortCitation: "Starikovskaya et al. 2005 (Ann. Hum. Genet.)",
            authors: "Starikovskaya, E. B. et al.", year: "2005", journal: "Annals of Human Genetics",
            title: "Mitochondrial DNA Diversity in Indigenous Populations of the Southern Extent of Siberia, and the Origins of Native American Haplogroups",
            doi: "10.1046/j.1529-8817.2003.00127.x",
            findingKo: "극동 시베리아·아무르·오호츠크해 연안 원주민(니브흐·울치 등)의 mtDNA 하플로그룹 Y/Y1 고빈도 집중 분포와 동북아 계통지리 규명.",
            findingEn: "Documented peak frequencies of mtDNA haplogroup Y/Y1 among indigenous Amur–Okhotsk peoples (Nivkh, Ulch) and Northeast Asian phylogeography.",
            findingJa: "極東シベリア・アムール・オホーツク海先住民におけるmtDNA Y/Y1の高頻度分布を報告。"
        ),
        LineagePaper(
            id: "derenko_2020", shortCitation: "Derenko et al. (Amur–Okhotsk mtDNA)",
            authors: "Derenko, M., Malyarchuk, B. et al.", year: "2020", journal: "PLoS ONE / Am. J. Phys. Anthropol.",
            title: "Complete Mitochondrial DNA Diversity in Northeast Asian & Okhotsk-Amur Populations (Haplogroups N9 & Y1)",
            doi: "10.1371/journal.pone.0032179",
            findingKo: "아무르 유역·사할린·오호츠크 연안의 N9 → Y → Y1 계통 분화와 니브흐(66%)·울치(38%)·아이누(20%) 및 고대 오호츠크 문화와의 유전적 연속성을 입증.",
            findingEn: "Traced N9 → Y → Y1 divergence in the Amur–Sakhalin–Okhotsk region, linking modern Nivkh/Ulch/Ainu frequencies with ancient Okhotsk populations.",
            findingJa: "アムール・サハリンにおけるN9→Y→Y1の分化と現代ニヴフ・ウリチ・アイヌおよび古代オホーツク文化との連続性を立証。"
        ),
        LineagePaper(
            id: "robbeets_2021", shortCitation: "Robbeets et al. 2021 (Nature)",
            authors: "Robbeets, M. et al.", year: "2021", journal: "Nature",
            title: "Triangulation Supports Agricultural Spread of the Transeurasian Languages",
            doi: "10.1038/s41586-021-04108-8",
            findingKo: "언어학·고고학·고대 유전체 삼각검증을 통해 약 9천 년 전 서요하 조·기장 농경과 아무르 수렵채집인 계통의 결합이 한국어·일본어·퉁구스어 등 트랜스유라시아 집단 형성에 기여했음을 제시.",
            findingEn: "Triangulated linguistics, archaeology, and aDNA linking ~9 kya West Liao millet farmers and Amur ancestry to Transeurasian (Koreanic, Japonic, Tungusic) expansions.",
            findingJa: "言語学・考古学・古代DNAの三角測量により、西遼河農耕とアムール系譜の結合が韓国・日本などの集団形成に寄与したと提示。"
        ),
        LineagePaper(
            id: "wang_2021", shortCitation: "Wang et al. 2021 (Nature)",
            authors: "Wang, C.-C., Yeh, H.-Y., Reich, D. et al.", year: "2021", journal: "Nature",
            title: "Genomic Insights into the Formation of Human Populations in East Asia",
            doi: "10.1038/s41586-021-03336-2",
            findingKo: "기원전 6000년~서기 1000년 고대 동아시아인 166명의 전장 유전체 분석. 아무르 수렵채집인·황하 농경민·양쯔강/대만 연안 집단의 다층적 융합으로 현대 동아시아와 오스트로네시아 인류 형성을 재구성.",
            findingEn: "Sequenced 166 ancient East Asians reconstructing how Amur hunter-gatherers, Yellow River farmers, and coastal/Taiwan lineages formed modern East Asians and Austronesians.",
            findingJa: "古代東アジア人166体の全ゲノム解析により、アムール狩猟採集民・黄河農耕民・沿岸集団の融合史を再構築。"
        ),
        LineagePaper(
            id: "karafet_2015", shortCitation: "Karafet et al. 2015 (EJHG)",
            authors: "Karafet, T. M. et al.", year: "2015", journal: "European Journal of Human Genetics",
            title: "Improved Phylogenetic Resolution and Rapid Diversification of Y-Chromosome Haplogroup K-M526 in Southeast Asia",
            doi: "10.1038/ejhg.2014.106",
            findingKo: "Y염색체 하플로그룹 K(K-M526)가 약 4.7만 년 전 동남아시아 다발지에서 급속히 분기하여 동아시아(NO)·오세아니아(M, S)·유라시아/아메리카(P→Q/R)로 뻗었음을 규명.",
            findingEn: "Resolved rapid diversification of Y-DNA K-M526 in Southeast Asia ~47 kya into NO (East Asia), M/S (Oceania), and P (Eurasia/Americas).",
            findingJa: "Y染色体K系統が約4.7万年前に東南アジアで急速に分岐し、NO・オセアニア・P(R/Q)へ広がったことを解明。"
        ),
        LineagePaper(
            id: "kim_2011", shortCitation: "Kim et al. 2011 (Investig. Genet.)",
            authors: "Kim, S.-H. et al.", year: "2011", journal: "Investigative Genetics",
            title: "High Frequencies of Y-Chromosome Haplogroup O2b-SRY465 Lineages in Korea: A Genetic Perspective on the Peopling of Korea",
            doi: "10.1186/2041-2223-2-10",
            findingKo: "한국인 남성 Y염색체 고해상도 분석으로 O-M122(~40–45%)와 O-M176/O1b2(~30%)의 양대 핵심 구조 및 높은 내부 동질성을 규명.",
            findingEn: "High-resolution Korean Y-chromosome survey establishing the dual predominance of O-M122 (~40–45%) and O-M176/O1b2 (~30%).",
            findingJa: "韓国人男性Y染色体の高解像度解析により、O-M122(約40〜45%)とO-M176(約30%)の二大構造を解明。"
        ),
        LineagePaper(
            id: "jin_2009", shortCitation: "Jin et al. 2009 (Am. J. Phys. Anthropol.)",
            authors: "Jin, H.-J., Tyler-Smith, C. & Kim, W.", year: "2009", journal: "American Journal of Physical Anthropology",
            title: "The Peopling of Korea Revealed by Analyses of Mitochondrial DNA and Y-Chromosomal Markers",
            doi: "10.1002/ajpa.20964",
            findingKo: "한국인의 mtDNA와 Y염색체 통합 분석을 통해 남방·북방 동아시아 계통이 한반도에서 중첩 유입된 이중 기원 구조를 규명.",
            findingEn: "Combined mtDNA and Y-DNA analyses demonstrating dual northern and southern East Asian genetic contributions to the peopling of Korea.",
            findingJa: "韓国人のmtDNAとY染色体統合解析により、北方・南方東アジア系統の重層的流入を解明。"
        ),
        LineagePaper(
            id: "wang_li_2013", shortCitation: "Wang & Li 2013 (Investig. Genet.)",
            authors: "Wang, C.-C. & Li, H.", year: "2013", journal: "Investigative Genetics",
            title: "Inferring Human History in East Asia from Y Chromosomes",
            doi: "10.1186/2041-2223-4-11",
            findingKo: "동아시아 Y염색체 4대 주요 계통(O, C, D, N)의 기원, 분기 연대 및 남·북부 이동 경로를 종합 정리.",
            findingEn: "Comprehensive synthesis of East Asia's four major Y-DNA lineages (O, C, D, N), divergence times, and migration corridors.",
            findingJa: "東アジアの4大Y染色体系統(O, C, D, N)の起源と移動経路を総括。"
        ),
        LineagePaper(
            id: "karmin_2015", shortCitation: "Karmin et al. 2015 (Genome Res.)",
            authors: "Karmin, M. et al.", year: "2015", journal: "Genome Research",
            title: "A Recent Bottleneck of Y Chromosome Diversity Coincides with a Global Change in Culture",
            doi: "10.1101/gr.186684.114",
            findingKo: "전 세계 456개 고해상도 Y염색체 시퀀싱으로 Y-MRCA(~254 kya), 출아프리카 분기(~50 kya), 그리고 신석기 사회 변화에 따른 전 지구적 남성 병목 현상을 규명.",
            findingEn: "High-coverage sequencing of 456 global Y chromosomes dating Y-MRCA (~254 kya), Out-of-Africa founder burst (~50 kya), and the Holocene Y-chromosome bottleneck.",
            findingJa: "世界456体のY染色体解析によりY-MRCA(約254 kya)・出アフリカ分岐・完新世の父系ボトルネックを解明。"
        ),
        LineagePaper(
            id: "poznik_2016", shortCitation: "Poznik et al. 2016 (Nature Genetics)",
            authors: "Poznik, G. D. et al.", year: "2016", journal: "Nature Genetics",
            title: "Punctuated Bursts in Human Male Demography Inferred from 1,244 Worldwide Y-Chromosome Sequences",
            doi: "10.1038/ng.3559",
            findingKo: "1000 Genomes 1,244개 Y염색체 계통수에서 5대륙에 걸친 기술 혁신·농경·유목(R1b, O-M122, Q-M3 등)과 맞물린 단속적 남성 인구 폭발(punctuated bursts)을 입증.",
            findingEn: "1,244 worldwide Y chromosomes revealing punctuated bursts of male demographic expansion across five continents tied to migration, farming, and pastoralism.",
            findingJa: "1,244体のY染色体系統樹から、農耕・牧畜・移住に連動した5大陸での間欠的な父系人口爆発を実証。"
        )
    ]

    static func paper(id: String) -> LineagePaper? {
        papers.first { $0.id == id }
    }

    static func node(id: String) -> LineageNode? {
        nodes.first { $0.id == id }
    }

    static func familyNodes(for branch: LineageFamilyBranch) -> [LineageNode] {
        let base = nodes.filter { $0.familyBranch == branch }.sorted { $0.ageKya > $1.ageKya }
        if let seoul = nodes.first(where: { $0.isConvergenceStar }), branch != .sharedTrunk {
            return base + [seoul]
        }
        return base
    }
}

private func pick(_ lang: AppLang, _ ko: String, _ en: String, _ ja: String) -> String {
    switch lang {
    case .ko: return ko
    case .en: return en
    case .ja: return ja
    }
}
