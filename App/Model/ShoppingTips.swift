import Foundation

/// 장보기 빈 화면 툴팁 ① → ② 를 이미 보여 줬는지 (명세 3-5, 미정 15 A: 설치 뒤 처음 빈 장에서 한 번만).
/// (임시) 기기 `UserDefaults`.
enum ShoppingTooltipRecord {
    static let key = "shopping.firstTooltipsShown"
    static let first = "필요한 재료를 입력해보세요!"
    static let second = "여기에서 재료를 보고\n추가할 수도 있어요!"
}

/// 목록 정렬 (적은 순서 · 분류별) — 기기에 기억, 주가 바뀌어도 그대로 (명세 4-10). 값은 `ShoppingRules.SortOrder.rawValue`.
enum ShoppingSortRecord {
    static let key = "shopping.sortOrder"
}

/// '지난주에 못 산 재료' 시트를 닫은 주 (명세 4-7 — 시트 화면은 체크 목록 줄 디자인 · OK 뒤에 만들어요). 기기 `UserDefaults`.
struct ShoppingImportSheetDismissal {
    var defaults: UserDefaults = .standard

    static let keyPrefix = "shopping.importSheetDismissed."

    func isDismissed(weekKey: String) -> Bool { defaults.bool(forKey: Self.keyPrefix + weekKey) }

    func dismiss(weekKey: String) { defaults.set(true, forKey: Self.keyPrefix + weekKey) }
}
