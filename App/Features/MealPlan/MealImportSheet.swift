import SwiftUI

/// 가져오기 시트의 내용 — 연 순간의 지난주에 못 만든 요리들 (지난주 순서).
struct MealImportTarget: Equatable {
    let dishes: [MealMoveTarget.Dish]
    /// 처음 고른 요리 (확인용 — 보통은 비어 있어요).
    var selected: Set<UUID> = []

    @MainActor
    init(entries: [MealPlanEntry]) {
        dishes = entries.map { .init(id: $0.id, name: $0.name, strikeSeed: nil) }
    }
}

/// "앞으로도 월요일마다 …여쭤볼까요?"를 띄우는 중.
struct MealImportAsk: Equatable {
    let id = UUID()
}

/// 지난주 요리 가져오기의 글자 (Figma 1990:59264).
enum MealImportText {
    static let card = "지난주에 못 만든\n요리가 있어요!"
    static let open = "요리보기"
    static let openHint = "이번 주로 가져올 요리를 골라요"
    static let title = "지난주에 못 만든 요리"
    static let all = "모두 가져오기"
    static func button(count: Int) -> String { count == 0 ? "가져오기" : "\(count)개 가져오기" }
    static func imported(count: Int) -> String { "요리 \(CountText.count(count, "개를")) 가져왔어요" }
    static let ask = "앞으로도 월요일마다\n지난주에 못 만든 요리를 여쭤볼까요?"
    static let askYes = "좋아!"
    static let askNo = "이제 안물어봐도 돼"
}

/// 지난주에 못 만든 요리를 골라 이번 주로 가져오는 시트 (Figma `1990:56973` 안 고름 · `1990:57594` 고름).
struct MealImportSheet: View {
    let target: MealImportTarget
    /// 고른 요리들 (지난주 순서).
    let onImport: ([UUID]) -> Void
    let onCancel: () -> Void

    var body: some View {
        MealDishPickSheet(title: MealImportText.title, dishes: target.dishes, selected: target.selected,
                          button: MealImportText.button, allButton: MealImportText.all, onPick: onImport, onCancel: onCancel)
    }
}
