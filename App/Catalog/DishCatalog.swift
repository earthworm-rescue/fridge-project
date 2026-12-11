import Foundation

/// 요리 카드 고르기에 쓰는 요리 목록 (명세 10-14: 한식 집밥 30개, `docs/meal-dishes.md`).
/// 앱에 넣은 읽기 전용 목록이라 동기화하지 않아요. 식단표 줄에는 `key`만 저장해요.
///
/// 재료 연결(요리 → 재료)은 2단계라 아직 넣지 않았어요.
/// TODO(디자인): 요리 일러스트가 오면 `illustrationAsset`을 채워요.
struct DishCatalog: Sendable {
    let dishes: [Dish]

    struct Dish: Sendable, Identifiable, Hashable {
        /// 저장 키 (표의 key, snake_case). 줄에 저장되니 한 번 정하면 바꾸지 않아요.
        let key: String
        /// 카드에 보이는 이름 (30자 이하).
        let name: String
        let category: Category
        /// 요리 일러스트 에셋 이름. 그림이 오기 전엔 nil.
        let illustrationAsset: String?
        var id: String { key }
        /// 카드 색 — 요리마다 무작위지만 늘 같아요 (`CardColor.stable(forKey:)`).
        var cardColor: CardColor { CardColor.stable(forKey: key) }
    }

    /// 요리 분류 (`docs/meal-dishes.md` 표의 "분류").
    enum Category: String, Sendable, CaseIterable {
        case soupStew, stirFry, braised, grilled, namulSide, panFried, riceNoodle

        /// 표에 쓰인 이름.
        var label: String {
            switch self {
            case .soupStew: "국/찌개"
            case .stirFry: "볶음"
            case .braised: "조림"
            case .grilled: "구이"
            case .namulSide: "나물/반찬"
            case .panFried: "전/부침"
            case .riceNoodle: "밥/면"
            }
        }
    }

    /// 카드 색 (Figma 요리 카드 세 가지 — 분홍 `semantic/bg/accent`, 노랑 `primitive/yellow/200`, 하늘 `primitive/cyan/100`).
    /// 실제 색은 화면에서 DesignSystem 토큰으로 바꿔요.
    enum CardColor: String, Sendable, CaseIterable {
        case pink
        case yellow
        case cyan

        /// 요리 키로 고른 색 (사용자 결정 2026-12-11: 무작위지만 카드가 보일 때마다 바뀌지 않음).
        /// 키 글자를 FNV-1a 해시(앱을 다시 켜도 · 기기가 달라도 같은 값 — Swift `hashValue`는 실행마다 바뀌어서 안 써요)로
        /// 섞어 세 색 중 하나를 골라요. 키는 한 번 정하면 안 바뀌니 색도 그대로예요.
        static func stable(forKey key: String) -> CardColor {
            var hash: UInt64 = 0xcbf29ce484222325
            for byte in key.utf8 {
                hash ^= UInt64(byte)
                hash &*= 0x100000001b3
            }
            return allCases[Int(hash % UInt64(allCases.count))]
        }
    }

    func dish(forKey key: String) -> Dish? { dishes.first { $0.key == key } }

    /// 원본: `docs/meal-dishes.md` 표 (사용자 확정 2026-12-11). 표를 바꾸면 여기도 같이 바꿔요 —
    /// `MealPlanStoreTests.dishCatalogMatchesDoc`가 둘이 같은지 확인해요.
    /// 카드 색은 표에 없어서 요리 키로 고른 고정 무작위 색이에요 (`CardColor.stable(forKey:)`).
    static let bundled = DishCatalog(dishes: [
        Dish(key: "kimchi_jjigae", name: "김치찌개", category: .soupStew, illustrationAsset: nil),
        Dish(key: "doenjang_jjigae", name: "된장찌개", category: .soupStew, illustrationAsset: nil),
        Dish(key: "sundubu_jjigae", name: "순두부찌개", category: .soupStew, illustrationAsset: nil),
        Dish(key: "miyeok_guk", name: "미역국", category: .soupStew, illustrationAsset: nil),
        Dish(key: "gyeran_guk", name: "계란국", category: .soupStew, illustrationAsset: nil),
        Dish(key: "kongnamul_guk", name: "콩나물국", category: .soupStew, illustrationAsset: nil),
        Dish(key: "tteok_guk", name: "떡국", category: .soupStew, illustrationAsset: nil),
        Dish(key: "jeyuk_bokkeum", name: "제육볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "eomuk_bokkeum", name: "어묵볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "gamja_bokkeum", name: "감자볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "aehobak_bokkeum", name: "애호박볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "myeolchi_bokkeum", name: "멸치볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "chaeso_bokkeum", name: "채소볶음", category: .stirFry, illustrationAsset: nil),
        Dish(key: "godeungeo_jorim", name: "고등어조림", category: .braised, illustrationAsset: nil),
        Dish(key: "dubu_jorim", name: "두부조림", category: .braised, illustrationAsset: nil),
        Dish(key: "gyeran_jangjorim", name: "계란장조림", category: .braised, illustrationAsset: nil),
        Dish(key: "bulgogi", name: "불고기", category: .grilled, illustrationAsset: nil),
        Dish(key: "samgyeopsal_gui", name: "삼겹살구이", category: .grilled, illustrationAsset: nil),
        Dish(key: "godeungeo_gui", name: "고등어구이", category: .grilled, illustrationAsset: nil),
        Dish(key: "sigeumchi_namul", name: "시금치나물", category: .namulSide, illustrationAsset: nil),
        Dish(key: "kongnamul_muchim", name: "콩나물무침", category: .namulSide, illustrationAsset: nil),
        Dish(key: "oi_muchim", name: "오이무침", category: .namulSide, illustrationAsset: nil),
        Dish(key: "gyeranmari", name: "계란말이", category: .namulSide, illustrationAsset: nil),
        Dish(key: "kimchi_jeon", name: "김치전", category: .panFried, illustrationAsset: nil),
        Dish(key: "buchu_jeon", name: "부추전", category: .panFried, illustrationAsset: nil),
        Dish(key: "dubu_buchim", name: "두부부침", category: .panFried, illustrationAsset: nil),
        Dish(key: "kimchi_bokkeumbap", name: "김치볶음밥", category: .riceNoodle, illustrationAsset: nil),
        Dish(key: "bibimbap", name: "비빔밥", category: .riceNoodle, illustrationAsset: nil),
        Dish(key: "curry_rice", name: "카레라이스", category: .riceNoodle, illustrationAsset: nil),
        Dish(key: "janchi_guksu", name: "잔치국수", category: .riceNoodle, illustrationAsset: nil),
    ])
}
