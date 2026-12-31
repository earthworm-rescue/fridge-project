import SwiftUI
import DesignSystem

/// 빈 요일의 `+`로 여는 시트의 내용 — 연 순간의 `요일 미정` 요리들. 옮긴 뒤 시트가 내려가는 동안 목록이 바뀌지 않게 따로 들고 있어요.
struct MealMoveTarget: Equatable {
    struct Dish: Equatable, Identifiable {
        let id: UUID
        let name: String
        /// 다 만든 요리의 선 모양 (안 만들었으면 nil).
        let strikeSeed: Int?
    }

    /// 1(월)–7(일).
    let weekday: Int
    let dishes: [Dish]
    /// 처음 고른 요리 (확인용 — 보통은 비어 있어요).
    var selected: Set<UUID> = []

    @MainActor
    init(weekday: Int, entries: [MealPlanEntry]) {
        self.weekday = weekday
        dishes = entries.map { Dish(id: $0.id, name: $0.name, strikeSeed: $0.isDone ? ($0.strokeSeed ?? 0) : nil) }
    }
}

/// 이 기능의 글자 — 시트 · 빈 요일 `+` · 토스트.
enum MealMoveText {
    private static func place(_ weekday: Int) -> String { MealDayText.weekdays[weekday - 1] + "로" }

    static func title(_ weekday: Int) -> String { place(weekday) + " 옮기기" }
    static func button(count: Int) -> String { count == 0 ? "옮기기" : "\(count)개 옮기기" }
    /// 옮긴 토스트 (메뉴 · 떼어 내기 · 빈 요일 시트가 같이 써요). nil = 요일 미정.
    static func moved(count: Int, weekday: Int?) -> String {
        (count == 1 ? "요리를" : "요리 \(CountText.count(count, "개를"))") + " \(weekday.map(place) ?? "미정으로") 이동했어요."
    }
    static func addLabel(_ weekday: Int) -> String { place(weekday) + " 요리 옮기기" }
    static let addHint = "요일 미정 요리를 골라요"
}

/// 요일 미정 요리를 골라 그 요일로 옮기는 시트 (Figma `Floating Sheet` `1929:50506` · 요리가 많을 때 `1929:50711`).
struct MealMoveSheet: View {
    let target: MealMoveTarget
    /// 고른 요리들 (적은 순서).
    let onMove: ([UUID]) -> Void
    let onCancel: () -> Void

    var body: some View {
        MealDishPickSheet(title: MealMoveText.title(target.weekday), dishes: target.dishes, selected: target.selected,
                          button: MealMoveText.button, onPick: onMove, onCancel: onCancel)
    }
}

/// 요리를 여러 개 고르는 시트 — 옮기기(`MealMoveSheet`) · 지난주 요리 가져오기(`MealImportSheet`)가 같이 써요.
/// 띄우기 · 뒤 어둡게 · 닫기는 `dsFloatingSheet`가 맡아요.
struct MealDishPickSheet: View {
    typealias Dish = MealMoveTarget.Dish

    let title: String
    let dishes: [Dish]
    /// 고른 개수마다 오른쪽 버튼 글자 (0개면 꺼져 있어요).
    let button: (Int) -> String
    /// 왼쪽 버튼 글자 — 있으면 모두 골라요.
    let allButton: String?
    /// 고른 요리들 (적은 순서).
    let onPick: ([UUID]) -> Void
    let onCancel: () -> Void
    @State private var selected: Set<UUID>
    @AccessibilityFocusState private var focus: UUID?

    init(title: String, dishes: [Dish], selected: Set<UUID> = [], button: @escaping (Int) -> String, allButton: String? = nil,
         onPick: @escaping ([UUID]) -> Void, onCancel: @escaping () -> Void) {
        self.title = title
        self.dishes = dishes
        self.button = button
        self.allButton = allButton
        self.onPick = onPick
        self.onCancel = onCancel
        _selected = State(initialValue: selected)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title) {
                IconButton(.close, label: "닫기", action: onCancel)
                    .padding(.trailing, -SheetHeader<EmptyView>.touchOutset)
            }
            VStack(spacing: DSSpacing.s5) {
                SheetList {
                    ForEach(dishes) { row($0) }
                }
                ButtonGroup(primary: .init(button(selected.count), icon: .arrowCurl) {
                    onPick(dishes.map(\.id).filter(selected.contains))
                }, secondary: allButton.map { title in .init(title) { onPick(dishes.map(\.id)) } },
                isPrimaryEnabled: !selected.isEmpty)
            }
            .padding(.top, DSSpacing.s3)
            .padding(.horizontal, DSSpacing.s5)
            .padding(.bottom, DSSpacing.s6)
        }
        .sheetListHeightLimit() // 화면의 70%까지 (결정 2026-12-28)
        .dsFloatingSheetPanel(onCancel: onCancel)
        .accessibilityLabel(title)
        .task {
            // 시트가 다 올라온 다음에야 초점이 옮겨 가요.
            try? await Task.sleep(for: .seconds(FloatingSheetMotion.duration))
            focus = dishes.first?.id
        }
    }

    private func row(_ dish: Dish) -> some View {
        let isOn = selected.contains(dish.id)
        return Button {
            selected.formSymmetricDifference([dish.id])
        } label: {
            ListOptionRow(dish.name, branch: nil, strikeSeed: dish.strikeSeed, maxLines: 2) { SelectionCheckbox(isOn: isOn) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dish.strikeSeed == nil ? dish.name : "\(dish.name), 다 만들었어요")
        .accessibilityValue(isOn ? "선택됨" : "선택 안 됨")
        .accessibilityFocused($focus, equals: dish.id)
    }
}
