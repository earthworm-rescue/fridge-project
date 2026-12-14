import Foundation

/// '지난주 요리 가져오기' 카드를 닫은 주 (사용자 결정 2026-12-11: 닫으면 그 주엔 다시 안 나와요).
/// (임시) 기기 `UserDefaults`에만 저장해요 — iCloud로 다른 기기와 맞추지 않아요. 키는 주마다 하나라 쌓여도 작아요.
struct MealImportCardDismissal {
    var defaults: UserDefaults = .standard

    static let keyPrefix = "mealPlan.importCardDismissed."

    func isDismissed(weekKey: String) -> Bool {
        defaults.bool(forKey: Self.keyPrefix + weekKey)
    }

    func dismiss(weekKey: String) {
        defaults.set(true, forKey: Self.keyPrefix + weekKey)
    }
}

/// '지난주 요리 가져오기' 카드를 그 주에 이미 보여 줄 차례가 지났는지 (사용자 결정 2026-12-14: **새 주에 식단표 탭을 처음 열 때만**).
/// 그 주에 탭을 처음 여는 순간 한 번 판단하고 기록해요 — 그때 빈 장이고 가져올 요리가 있으면 카드를 띄우고, 아니면 그 주엔 끝.
/// 같은 주에 탭을 다시 열거나 앱을 다시 켜도 다시 판단하지 않아요 (임시 — `docs/decisions.md` 미정).
/// 띄운 카드는 그 방문 동안 ×, 가져오기, 요리 적기 전까지 남아요. (임시) 기기 `UserDefaults`.
struct MealImportCardOffer {
    var defaults: UserDefaults = .standard

    static let keyPrefix = "mealPlan.importCardOffered."

    func wasOffered(weekKey: String) -> Bool {
        defaults.bool(forKey: Self.keyPrefix + weekKey)
    }

    /// 탭을 열 때 부르기: 이 주에 처음이면 기록하고 `canImport`(빈 장 · 가져올 요리 있음 · 닫지 않음)를 돌려줘요.
    /// 두 번째부터는 늘 false.
    func consume(weekKey: String, canImport: Bool) -> Bool {
        guard !wasOffered(weekKey: weekKey) else { return false }
        defaults.set(true, forKey: Self.keyPrefix + weekKey)
        return canImport
    }
}

/// 식단표 `+` 툴팁 "요리가 떠오르지 않을 때는 여기서!"를 이미 보여 줬는지 (명세 10-17: 첫 방문 · 첫 입력 때 한 번만).
/// (임시) 기기 `UserDefaults`.
enum MealPlanTooltipRecord {
    static let key = "mealPlan.addTooltipShown"
}

/// 앱 설치 후 식단표 탭에 처음 들어갈 때 한 번만, 공책 대신 요리 추천 화면을 먼저 보여 줘요 (사용자 결정 2026-12-12 "앱 설치 후 딱 한 번").
/// 보여 준 순간 기록해요 — 그 뒤로는 공책부터 보여요 (카드 고르기는 공책 `+`로).
struct DishPickerIntroRecord {
    var defaults: UserDefaults = .standard

    static let key = "mealPlan.dishPickerIntroShown"

    /// 아직 한 번도 안 보여 줬으면 true.
    var shouldShow: Bool { !defaults.bool(forKey: Self.key) }

    /// 보여 줬다고 기록해요.
    func markShown() { defaults.set(true, forKey: Self.key) }

    /// 처음 들어가는 순간 부르기: 보여 줄 차례면 기록하고 true, 아니면 false (두 번째부터는 늘 false).
    func consume() -> Bool {
        guard shouldShow else { return false }
        markShown()
        return true
    }
}

/// 카드 고르기에서 앱 설치 후 처음 요리를 담으면 숫자(Progress Counter) 아래에 한 번 뜨는 툴팁 "담은 요리는 여기서 볼 수 있어요!"
/// (사용자 결정 2026-12-12). 뜨는 순간 기록해요 — 그 뒤로는 다시 안 떠요. 사라지는 건 공통 규칙대로 사용자 동작으로만(시간 없음).
/// (임시) 기기 `UserDefaults`.
struct DishPickerAddTooltipRecord {
    var defaults: UserDefaults = .standard

    static let key = "mealPlan.dishPickerAddTooltipShown"
    static let message = "담은 요리는 여기서 볼 수 있어요!"

    /// 아직 한 번도 안 보여 줬으면 true.
    var shouldShow: Bool { !defaults.bool(forKey: Self.key) }

    /// 담을 때 부르기: 보여 줄 차례면 기록하고 true, 아니면 false (두 번째부터는 늘 false).
    func consume() -> Bool {
        guard shouldShow else { return false }
        defaults.set(true, forKey: Self.key)
        return true
    }
}
