import Foundation

/// '지난주 요리 가져오기' 카드가 그 주에 끝났는지 (사용자 결정 2026-12-14 "모두 추천대로", `docs/decisions.md` 89aae9a).
/// 끝나는 때: 카드의 ×를 누름 · 가져오기를 누름 · 그 주 장에 요리(이름 있는 줄)가 한 번이라도 저장됨.
/// 끝나기 전에는 그 주에 식단표 탭을 열 때마다(다른 탭에 갔다 오거나 앱을 다시 켜도) 빈 장이고 가져올 요리가 있으면 카드를 보여요.
/// 끝난 뒤에는 요리를 다 지워 빈 장이 돼도 다시 안 떠요.
/// (임시) 기기 `UserDefaults`에만 저장해요 — iCloud로 다른 기기와 맞추지 않아요. 키는 주마다 하나라 쌓여도 작아요.
struct MealImportCardRecord {
    var defaults: UserDefaults = .standard

    static let keyPrefix = "mealPlan.importCardDone."
    /// 전 기록(×로 닫음, 2026-12-11) — 이미 닫은 주는 그대로 끝난 걸로 봐요.
    static let legacyDismissedPrefix = "mealPlan.importCardDismissed."
    /// 전 기록(첫 방문만, 2026-12-14 main 2e40391) — 이제 안 써요. 디버그 초기화에서 함께 지워요.
    static let legacyOfferedPrefix = "mealPlan.importCardOffered."
    static let allPrefixes = [keyPrefix, legacyDismissedPrefix, legacyOfferedPrefix]

    func isFinished(weekKey: String) -> Bool {
        defaults.bool(forKey: Self.keyPrefix + weekKey) || defaults.bool(forKey: Self.legacyDismissedPrefix + weekKey)
    }

    /// ×, 가져오기, 요리 저장 때 불러요.
    func finish(weekKey: String) {
        defaults.set(true, forKey: Self.keyPrefix + weekKey)
    }

    /// 가져오기를 실행취소했어요 — 그 주를 끝나기 전으로 돌려요 (전 × 기록은 그대로).
    func reopen(weekKey: String) {
        defaults.removeObject(forKey: Self.keyPrefix + weekKey)
    }

    /// 장을 볼 때 부르기: 요리가 한 줄이라도 있으면 끝으로 기록해요. 끝났는지를 돌려줘요.
    @MainActor @discardableResult
    func note(page: [MealPlanEntry], weekKey: String) -> Bool {
        if !MealPlanStore.isBlankPage(page) { finish(weekKey: weekKey) }
        return isFinished(weekKey: weekKey)
    }

    /// 기록을 모두 지워요 (디버그 `-mealSeed` · `-resetMealTips`).
    func removeAll() {
        for key in defaults.dictionaryRepresentation().keys where Self.allPrefixes.contains(where: key.hasPrefix) {
            defaults.removeObject(forKey: key)
        }
    }
}

/// "앞으로도 월요일마다 …여쭤볼까요?" 다이얼로그를 이미 물었는지 · `이제 안물어봐도 돼`를 골랐는지 (결정 2026-12-30).
/// 앱에서 딱 한 번, 어느 주든 처음으로 가져오거나 카드를 ×로 닫은 바로 뒤에 물어요. 뜨는 순간 기록해서 답하지 않고 닫아도 다시 안 물어요.
/// (임시) 기기 `UserDefaults`.
struct MealImportAskRecord {
    var defaults: UserDefaults = .standard

    static let askedKey = "mealPlan.importAsked"
    static let cardOffKey = "mealPlan.importCardOff"

    /// 카드가 더는 안 나와요.
    var isCardOff: Bool { defaults.bool(forKey: Self.cardOffKey) }

    func turnCardOff() { defaults.set(true, forKey: Self.cardOffKey) }

    /// 물을 차례면 기록하고 true, 아니면 false (두 번째부터는 늘 false).
    func consume() -> Bool {
        guard !defaults.bool(forKey: Self.askedKey) else { return false }
        defaults.set(true, forKey: Self.askedKey)
        return true
    }

    func removeAll() {
        defaults.removeObject(forKey: Self.askedKey)
        defaults.removeObject(forKey: Self.cardOffKey)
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
