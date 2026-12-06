import SwiftUI

enum AppLang: String, CaseIterable, Identifiable {
    case ko, en, ja
    var id: String { rawValue }
    var badge: String {
        switch self {
        case .ko: return "한국어"
        case .en: return "EN"
        case .ja: return "日本語"
        }
    }
}

enum AppMode: String, CaseIterable, Identifiable {
    case drift, globe, maps
    var id: String { rawValue }
}

enum ThemeChoice: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum CloudPreset: String, CaseIterable, Identifiable {
    case off, subtle, vivid
    var id: String { rawValue }
    var coverage: Float {
        switch self {
        case .off: return 0.0
        case .subtle: return 0.34
        case .vivid: return 0.52
        }
    }
}

/// 3-way Continent & Terrain Rendering Style:
/// - stepped: rectilinear Grid Globe cells preserved from the earliest birth of continents
/// - curved: realistic smooth curved coastlines without 3D elevation displacement
/// - relief: realistic 3D topographic relief with elevation contour lines (등고선), mountain displacement & bathymetry
enum ContinentStyle: String, CaseIterable, Identifiable {
    case stepped
    case curved
    case relief

    var id: String { rawValue }

    var shaderIndex: Float {
        switch self {
        case .stepped: return 0.0
        case .curved:  return 1.0
        case .relief:  return 2.0
        }
    }

    var sfSymbol: String {
        switch self {
        case .stepped: return "square.grid.2x2"
        case .curved:  return "globe.americas"
        case .relief:  return "mountain.2.fill"
        }
    }

    func shortLabel(_ lang: AppLang) -> String {
        switch (self, lang) {
        case (.stepped, .ko): return "직선"
        case (.stepped, .en): return "Grid"
        case (.stepped, .ja): return "直線"
        case (.curved, .ko):  return "곡선외곽"
        case (.curved, .en):  return "Curved"
        case (.curved, .ja):  return "曲線輪郭"
        case (.relief, .ko):  return "사실적 지형"
        case (.relief, .en):  return "Relief"
        case (.relief, .ja):  return "リアル地形"
        }
    }

    func fullLabel(_ lang: AppLang) -> String {
        switch (self, lang) {
        case (.stepped, .ko): return "직선 대륙 (그리드 방식 고수)"
        case (.stepped, .en): return "Stepped Grid Continents (All Eras)"
        case (.stepped, .ja): return "直線大陸（グリッド方式）"
        case (.curved, .ko):  return "사실적 곡선 외곽"
        case (.curved, .en):  return "Realistic Curved Coastline"
        case (.curved, .ja):  return "リアル曲線輪郭"
        case (.relief, .ko):  return "사실적 지형 (등고선 · 3D 높낮이)"
        case (.relief, .en):  return "Realistic Relief (Contours & 3D Elevation)"
        case (.relief, .ja):  return "リアル地形（等高線・3D起伏）"
        }
    }
}

struct GeoPeriod: Identifiable {
    let id: Int
    let start: Double
    let end: Double
    let ko: String
    let en: String
    let ja: String
    let eraKo: String
    let eraEn: String
    let eraJa: String
    let hex: UInt32
    let darkText: Bool

    func name(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
    func era(_ l: AppLang) -> String {
        switch l { case .ko: return eraKo; case .en: return eraEn; case .ja: return eraJa }
    }
    var color: Color { Color(hex: hex) }
}

struct GeoEon: Identifiable {
    let id: Int
    let start: Double
    let end: Double
    let ko: String
    let en: String
    let ja: String
    let hex: UInt32
    let darkText: Bool

    func name(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
    var color: Color { Color(hex: hex) }
}

struct Supercontinent: Identifiable {
    let id: Int
    let start: Double
    let end: Double
    let ko: String
    let en: String
    let ja: String

    func name(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
}

struct GeoEvent {
    let start: Double
    let end: Double
    let ko: String
    let en: String
    let ja: String

    func text(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
}

struct RegionPreset: Identifiable {
    let id: String
    let lon: Double
    let lat: Double
    let ko: String
    let en: String
    let ja: String

    func name(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
}

struct ReferenceLink: Identifiable {
    let id = UUID()
    let title: String
    let url: String
}

enum GeoCatalog {
    static let maxT: Double = 320.0
    static let earthAge: Double = 4600.0

    static let periods: [GeoPeriod] = [
        GeoPeriod(id: 0, start: 0, end: 2.58, ko: "제4기", en: "Quaternary", ja: "第四紀", eraKo: "신생대", eraEn: "Cenozoic", eraJa: "新生代", hex: 0xF9F97F, darkText: true),
        GeoPeriod(id: 1, start: 2.58, end: 23.03, ko: "신제3기", en: "Neogene", ja: "新第三紀", eraKo: "신생대", eraEn: "Cenozoic", eraJa: "新生代", hex: 0xFFE619, darkText: true),
        GeoPeriod(id: 2, start: 23.03, end: 66, ko: "고제3기", en: "Paleogene", ja: "古第三紀", eraKo: "신생대", eraEn: "Cenozoic", eraJa: "新生代", hex: 0xFD9A52, darkText: true),
        GeoPeriod(id: 3, start: 66, end: 145, ko: "백악기", en: "Cretaceous", ja: "白亜紀", eraKo: "중생대", eraEn: "Mesozoic", eraJa: "中生代", hex: 0x7FC64E, darkText: true),
        GeoPeriod(id: 4, start: 145, end: 201.4, ko: "쥐라기", en: "Jurassic", ja: "ジュラ紀", eraKo: "중생대", eraEn: "Mesozoic", eraJa: "中生代", hex: 0x34B2C9, darkText: true),
        GeoPeriod(id: 5, start: 201.4, end: 251.9, ko: "트라이아스기", en: "Triassic", ja: "三畳紀", eraKo: "중생대", eraEn: "Mesozoic", eraJa: "中生代", hex: 0x812B92, darkText: false),
        GeoPeriod(id: 6, start: 251.9, end: 298.9, ko: "페름기", en: "Permian", ja: "ペルム紀", eraKo: "고생대", eraEn: "Paleozoic", eraJa: "古生代", hex: 0xF04028, darkText: true),
        GeoPeriod(id: 7, start: 298.9, end: 320, ko: "석탄기", en: "Carboniferous", ja: "石炭紀", eraKo: "고생대", eraEn: "Paleozoic", eraJa: "古生代", hex: 0x67A599, darkText: true),
    ]

    static let eons: [GeoEon] = [
        GeoEon(id: 0, start: 320, end: 538.8, ko: "현생누대", en: "Phanerozoic", ja: "顕生代", hex: 0x9AD9DD, darkText: true),
        GeoEon(id: 1, start: 538.8, end: 2500, ko: "원생누대", en: "Proterozoic", ja: "原生代", hex: 0xF73563, darkText: false),
        GeoEon(id: 2, start: 2500, end: 4000, ko: "시생누대", en: "Archean", ja: "太古代", hex: 0xF0047F, darkText: false),
        GeoEon(id: 3, start: 4000, end: 4600, ko: "명왕누대", en: "Hadean", ja: "冥王代", hex: 0xAE027E, darkText: false),
    ]

    static let supercontinents: [Supercontinent] = [
        Supercontinent(id: 0, start: 195, end: 320, ko: "판게아", en: "Pangaea", ja: "パンゲア"),
        Supercontinent(id: 1, start: 750, end: 1100, ko: "로디니아", en: "Rodinia", ja: "ロディニア"),
        Supercontinent(id: 2, start: 1300, end: 1800, ko: "컬럼비아", en: "Columbia", ja: "コロンビア"),
    ]

    static let events: [GeoEvent] = [
        GeoEvent(start: 0, end: 1, ko: "오늘날의 대륙 배치", en: "Present-day continental arrangement", ja: "現在の大陸配置"),
        GeoEvent(start: 1, end: 3, ko: "약 280만 년 전 파나마 지협이 완성되어 남북 아메리카가 이어짐", en: "Around 2.8 Ma, the Isthmus of Panama closed, linking North and South America", ja: "約280万年前、パナマ地峡が完成し南北アメリカ大陸が陸続きになる"),
        GeoEvent(start: 3, end: 34, ko: "약 3400만 년 전 무렵 태즈먼 해협과 드레이크 해협이 열려 남극이 고립됨", en: "Around 34 Ma, the Tasmanian and Drake passages opened, isolating Antarctica", ja: "約3,400万年前頃、タスマニア海峡とドレーク海峡が開き南極大陸が孤立する"),
        GeoEvent(start: 34, end: 50, ko: "인도–아시아 충돌이 진행되며 히말라야가 솟아오름. 호주가 남극에서 멀어짐", en: "India–Asia collision uplifts the Himalayas; Australia drifts away from Antarctica", ja: "インドとアジアの衝突が進みヒマラヤ山脈が隆起。オーストラリアが南極から離れる"),
        GeoEvent(start: 50, end: 66, ko: "인도가 빠르게 북상. 약 5000만 년 전 아시아와 충돌 시작(시기는 논쟁 중). 그린란드–유럽 사이 북대서양이 열림(약 5500만 년 전)", en: "India races northward; collision with Asia begins ~50 Ma (timing debated). The North Atlantic opens between Greenland and Europe (~55 Ma)", ja: "インドが急速に北上し、約5,000万年前にアジアと衝突開始（時期には議論あり）。約5,500万年前、グリーンランドとヨーロッパの間で北大西洋が開く"),
        GeoEvent(start: 66, end: 88, ko: "약 8800만 년 전 인도가 마다가스카르에서 떨어져 북상. 6600만 년 전 백악기 말 대멸종", en: "India rifts from Madagascar (~88 Ma) and heads north; end-Cretaceous mass extinction at 66 Ma", ja: "約8,800万年前、インドがマダガスカルから分離して北上。6,600万年前に白亜紀末の大量絶滅"),
        GeoEvent(start: 88, end: 110, ko: "남대서양이 북쪽 적도 구간까지 완전히 열림(약 1억 300만 년 전)", en: "The South Atlantic opens fully across the equatorial gateway (~103 Ma)", ja: "南大西洋が赤道域まで完全に開通する（約1億300万年前）"),
        GeoEvent(start: 110, end: 140, ko: "남대서양이 남쪽부터 열림(약 1억 3500만~1억 3000만 년 전). 인도가 남극·호주에서 떨어지기 시작", en: "The South Atlantic unzips from the south (~135–130 Ma); India begins rifting from Antarctica and Australia", ja: "南大西洋が南側から開き始める（約1億3,500万〜1億3,000万年前）。インドが南極・オーストラリアから分離開始"),
        GeoEvent(start: 140, end: 183, ko: "동곤드와나(남극·인도·호주)와 서곤드와나(아프리카·남아메리카)가 갈라짐. 약 1억 8300만 년 전 카루–페라 화산 활동", en: "East Gondwana (Antarctica, India, Australia) separates from West Gondwana (Africa, South America); Karoo–Ferrar volcanism (~183 Ma)", ja: "東ゴンドワナ（南極・インド・オーストラリア）と西ゴンドワナ（アフリカ・南米）が分離。約1億8,300万年前にカルー・フェラー火山活動"),
        GeoEvent(start: 183, end: 201, ko: "중앙 대서양이 열리며 판게아 분열 시작(약 1억 9500만 년 전). 북아메리카가 아프리카에서 멀어짐", en: "The Central Atlantic opens (~195 Ma), beginning the breakup of Pangaea as North America drifts from Africa", ja: "中央大西洋が開きパンゲアの分裂が始まる（約1億9,500万年前）。北アメリカがアフリカから離れ始める"),
        GeoEvent(start: 201, end: 252, ko: "초대륙 판게아 시대(트라이아스기). 2억 100만 년 전 중앙대서양 마그마 지역(CAMP) 분출", en: "Supercontinent Pangaea (Triassic); Central Atlantic Magmatic Province (CAMP) eruptions at 201 Ma", ja: "超大陸パンゲアの時代（三畳紀）。2億100万年前に中央大西洋マグマ地域（CAMP）が大噴火"),
        GeoEvent(start: 252, end: 300, ko: "판게아 완성. 시베리아가 합류(초기 페름기). 2억 5200만 년 전 페름기 말 대멸종", en: "Pangaea is assembled as Siberia docks (Early Permian); end-Permian mass extinction at 252 Ma", ja: "パンゲアが完成し、シベリアが合流（ペルム紀前期）。2億5,200万年前にペルム紀末の大量絶滅"),
        GeoEvent(start: 300, end: 321, ko: "곤드와나와 로라시아가 충돌해 판게아가 형성됨(약 3억 2천만 년 전)", en: "Gondwana and Laurasia collide to form Pangaea (~320 Ma)", ja: "ゴンドワナとローラシアが衝突し、超大陸パンゲアが形成される（約3億2,000万年前）"),
    ]

    static let regions: [RegionPreset] = [
        RegionPreset(id: "eu", lon: 10, lat: 50, ko: "유럽", en: "Europe", ja: "ヨーロッパ"),
        RegionPreset(id: "ea", lon: 125, lat: 35, ko: "동아시아", en: "East Asia", ja: "東アジア"),
        RegionPreset(id: "af", lon: 20, lat: 0, ko: "아프리카", en: "Africa", ja: "アフリカ"),
        RegionPreset(id: "am", lon: -85, lat: 25, ko: "아메리카", en: "Americas", ja: "アメリカ"),
        RegionPreset(id: "oc", lon: 150, lat: -20, ko: "오세아니아", en: "Oceania", ja: "オセアニア"),
        RegionPreset(id: "np", lon: 0, lat: 89, ko: "북극", en: "N. Pole", ja: "北極"),
        RegionPreset(id: "sp", lon: 0, lat: -89, ko: "남극", en: "S. Pole", ja: "南極"),
    ]

    static let references: [ReferenceLink] = [
        ReferenceLink(title: "Torsvik (2013), Pangea formation and break-up", url: "https://meetingorganizer.copernicus.org/EGU2013/EGU2013-2515.pdf"),
        ReferenceLink(title: "Peace et al. (2020), A review of Pangaea dispersal and LIPs", url: "https://mantleplumes.awh.durham.ac.uk/NAWorkshop/PaperPDFs/ESR_PDFs/A-review-of-Pangaea-dispersal-and-Large-Igneous-Provinces-_2020_Earth-Scienc.pdf"),
        ReferenceLink(title: "Müller et al. (2019), Tectonics 38", url: "https://www.earthbyte.org/muller-et-al-2019-deforming-plate-reconstruction-and-seafloor-age-grids-tectonics/"),
        ReferenceLink(title: "Kent & Olsen (2008), Early Jurassic paleolatitudes", url: "https://www.ldeo.columbia.edu/~polsen/nbcp/Kent+Olsen2008.pdf"),
        ReferenceLink(title: "Heine et al. (2013), South Atlantic rift kinematics", url: "https://se.copernicus.org/articles/4/215/2013/se-4-215-2013.pdf"),
        ReferenceLink(title: "Tuck-Martin et al. (2018), Indian Ocean basin evolution", url: "https://epic2-clone.awi.de/47675/1/TuckMartin_etal_2018_BR.pdf"),
        ReferenceLink(title: "Searle, India–Asia collision timing", url: "https://www.earth.ox.ac.uk/node/3830481"),
        ReferenceLink(title: "O'Dea et al. (2016), Formation of the Isthmus of Panama", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4988774"),
    ]

    static func period(at t: Double) -> GeoPeriod {
        periods.first(where: { t >= $0.start && t < $0.end }) ?? periods.last!
    }

    static func event(at t: Double) -> GeoEvent {
        events.first(where: { t >= $0.start && t < $0.end }) ?? events.last!
    }
}

struct L10n {
    let lang: AppLang

    func pick(_ ko: String, _ en: String, _ ja: String) -> String {
        switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
    }

    var modeDrift: String { pick("대륙 이동", "Continental Drift", "大陸移動") }
    var modeGlobe: String { pick("현재 지구본", "Present Globe", "現在の地球儀") }
    var modeMaps: String { pick("평면 지도", "Flat Maps", "平面地図") }

    var play: String { pick("재생", "Play", "再生") }
    var pause: String { pick("일시정지", "Pause", "一時停止") }
    var replay: String { pick("다시 재생", "Replay", "もう一度") }
    var restart: String { pick("판게아부터", "Pangaea", "パンゲアから") }

    var clouds: String { pick("구름", "Clouds", "雲") }
    var cloudsOff: String { pick("구름 끄기", "Clouds Off", "雲オフ") }
    var cloudsSubtle: String { pick("은은한 구름", "Museum Wisps", "繊細な雲") }
    var cloudsVivid: String { pick("풍부한 기상", "Vivid Weather", "豊かな気象") }
    var atmosphere: String { pick("대기 산란", "Atmosphere", "大気散乱") }
    var spin: String { pick("자동 회전", "Auto-rotate", "自動回転") }
    var graticule: String { pick("경위선", "Graticule", "経緯線") }
    var capitals: String { pick("수도 197", "197 Capitals", "首都 197") }
    var clearFlags: String { pick("모두 뽑기", "Clear flags", "すべて外す") }

    var legLand: String { pick("오늘날 육지", "Present-day land", "現在の陸地") }
    var legCrust: String { pick("대륙붕·가장자리 (과거)", "Continental crust (past)", "大陸地殻（過去）") }
    var legSea: String { pick("바다", "Ocean", "海") }

    var tickNow: String { pick("현재", "Now", "現在") }
    var tickUnit: String { pick("백만 년", "Ma", "百万年") }
    var earthBirth: String { pick("지구 탄생", "Earth forms", "地球誕生") }

    var hintLimit: String {
        pick(
            "3억 2천만 년 전보다 오래된 시기는 이 애니메이션에 들어 있지 않습니다.",
            "Times older than 320 Ma are not included in this animation.",
            "3億2,000万年前より古い時代はこのアニメーションに含まれていません。"
        )
    }

    var searchPlaceholder: String { pick("나라 또는 수도 검색 (197개국)…", "Search country or capital (197)…", "国名・首都を検索（197か国）…") }
    var searchTitle: String { pick("수도 찾기", "Find Capital", "首都を検索") }
    var infoTitle: String { pick("데이터 및 과학적 검증", "Data & Scientific Verification", "データと科学的検証") }
    var exportPNG: String { pick("고해상도 PNG 저장…", "Export High-Res PNG…", "高解像度PNGを保存…") }
    var saveFile: String { pick("저장…", "Save…", "保存…") }
    var themeTitle: String { pick("화면 테마", "Appearance", "外観") }
    var themeSystem: String { pick("시스템", "System", "システム") }
    var themeLight: String { pick("라이트", "Light", "ライト") }
    var themeDark: String { pick("다크", "Dark", "ダーク") }

    var capLabel: String { pick("수도", "Capital", "首都") }
    var posPresent: String { pick("현재 위치", "Present location", "現在の位置") }
    func posPast(_ a: String) -> String { pick("\(a) 위치", "Location (\(a))", "\(a)の位置") }
    func noteFrom(_ f: Int) -> String {
        pick(
            "이 땅은 약 \(f)백만 년 전 이후 지금의 판에 붙었습니다. 이전 위치는 판 모델 추정입니다.",
            "This terrane accreted after ~\(f) Ma. Earlier positions are plate-model estimates.",
            "この地域は約\(f)百万年前以降に現在のプレートへ付加しました。それ以前は推定値です。"
        )
    }
    var noteOcean: String {
        pick(
            "바다 위의 섬나라라, 아주 오래전에는 이 자리에 섬이 없었을 수 있습니다.",
            "An oceanic island nation; the island may not have existed in the deep past.",
            "海洋上の島国のため、遠い過去には島が存在しなかった可能性があります。"
        )
    }
    var tipPlant: String { pick("클릭해 깃발 꽂기 · 경로 추적", "Click to plant flag & trace path", "クリックして旗を立て経路を表示") }
    var tipUnplant: String { pick("클릭해 깃발 뽑기", "Click to remove flag", "クリックして旗を外す") }

    func followText(count: Int, capital: String, coords: String) -> String {
        switch lang {
        case .ko: return "깃발 \(count)개 · \(capital) \(coords)"
        case .en: return "\(count) \(count == 1 ? "flag" : "flags") · \(capital) \(coords)"
        case .ja: return "旗 \(count)本 · \(capital) \(coords)"
        }
    }

    func cellReadout(cx: Int, cy: Int) -> String {
        switch lang {
        case .ko: return "칸 (\(cx), \(cy))"
        case .en: return "cell (\(cx), \(cy))"
        case .ja: return "セル (\(cx), \(cy))"
        }
    }

    func ageText(_ t: Double) -> String {
        let r = Int(t.rounded())
        if r <= 0 { return pick("현재", "Present", "現在") }
        switch lang {
        case .ko:
            let eok = r / 100
            let man = r % 100
            let e = eok > 0 ? "\(eok)억 " : ""
            let m = man > 0 ? "\(NumberFormatter.localizedString(from: NSNumber(value: man * 100), number: .decimal))만 " : ""
            return "\(e)\(m)년 전"
        case .en:
            return "\(r) million years ago"
        case .ja:
            let oku = r / 100
            let man = r % 100
            let o = oku > 0 ? "\(oku)億" : ""
            let m = man > 0 ? "\(NumberFormatter.localizedString(from: NSNumber(value: man * 100), number: .decimal))万" : ""
            return "\(o)\(m)年前"
        }
    }

    var verificationSummary: [String] {
        switch lang {
        case .ko:
            return [
                "판 복원: PALEOMAP 판 모델(C. R. Scotese)의 회전 자료와 대륙 판 다각형을 GPlates pygplates로 3억 2천만 년 전부터 현재까지 100만 년마다 복원해 1.4° 격자로 변환했습니다.",
                "수도: 197개국(유엔 회원국 193 + 바티칸·팔레스타인·대만·코소보) 수도를 각자 놓인 판에 붙여 동일한 회전으로 과거 위치를 계산했습니다.",
                "위도 검증: 북아메리카 뉴어크 분지의 2억 100만 년 전 위도는 본 모델 20.7°N, 고지자기 기준극(Kent & Olsen 2008) 17.9°N으로 약 3° 차이입니다.",
                "모델 비교: Müller 외(2019)와 9개 기준 지점 비교 시 5천만 년 전 1~7°, 1억 년 전 2~12°, 2억 5천만 년 전 1~6° 차이. 1억 5천만~2억 년 전은 기준 틀 차이(맨틀 vs 고지자기)로 7~27° 벌어지며, 뉴어크 검증에서는 PALEOMAP이 더 가깝습니다.",
                "하늘·구름 렌더링: Metal 4× MSAA 위에서 Nishita/Bruneton Rayleigh + Mie 물리 대기 산란과 3차원 구면 Curl-Noise + 대기 대순환(무역풍·편서풍·극동풍) + Beer-Lambert 구름 자체 음영 및 지표 투영 그림자를 실시간 계산합니다."
            ]
        case .en:
            return [
                "Plate reconstruction: PALEOMAP (C. R. Scotese) rotations and continental polygons were reconstructed every 1 Myr from 320 Ma to the present using GPlates pygplates onto a 1.4° grid.",
                "Capitals: 197 national capitals (193 UN members plus Vatican City, Palestine, Taiwan, and Kosovo) ride on their respective plates through time.",
                "Paleolatitude check: At 201 Ma, the Newark Basin sits at 20.7°N in this model versus 17.9°N from the Kent & Olsen (2008) paleomagnetic pole (~3° offset).",
                "Model intercomparison: Across 9 reference points versus Müller et al. (2019), differences are 1–7° at 50 Ma, 2–12° at 100 Ma, and 1–6° at 250 Ma. Between 150–200 Ma, mantle vs paleomagnetic reference frames diverge by 7–27°, where PALEOMAP better matches Newark paleolatitude.",
                "Sky & Cloud Rendering: Pure Metal 4× MSAA pipeline combining Nishita/Bruneton Rayleigh + Mie physical atmospheric scattering with 3D spherical curl-noise clouds advected by zonal wind belts (trade winds, westerlies, polar easterlies), Beer-Lambert self-shadowing, and projected surface shadows."
            ]
        case .ja:
            return [
                "プレート復元：PALEOMAPモデル（C. R. Scotese）の回転データと大陸ポリゴンをGPlates（pygplates）で3億2,000万年前から現在まで100万年刻みで復元し、1.4°格子に変換しました。",
                "首都：197か国（国連加盟193＋バチカン・パレスチナ・台湾・コソボ）の首都をそれぞれのプレートに固定し、同じ回転で過去の位置を算出しています。",
                "古緯度検証：北米ニューアーク盆地の2億100万年前の緯度は本モデルで20.7°N、古地磁気基準極（Kent & Olsen 2008）は17.9°Nで約3°の差です。",
                "モデル比較：Müllerら（2019）との9地点比較では5,000万年前1〜7°、1億年前2〜12°、2億5,000万年前1〜6°の差。1億5,000万〜2億年前は座標系（マントル基準 vs 古地磁気基準）の差で7〜27°開きますが、ニューアーク検証ではPALEOMAPの方が一致します。",
                "大気・雲の描画：Metal 4× MSAA上でNishita/Bruneton Rayleigh＋Mie物理大気散乱と、3次元球面カールノイズ＋大気大循環（貿易風・偏西風・極東風）＋Beer-Lambert自己陰影および地表投影影をリアルタイム計算しています。"
            ]
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
