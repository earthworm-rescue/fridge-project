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
    static func moved(count: Int, weekday: Int) -> String {
        (count == 1 ? "요리를" : "요리 \(CountText.count(count, "개를"))") + " \(place(weekday)) 옮겼어요."
    }
    static func addLabel(_ weekday: Int) -> String { place(weekday) + " 요리 옮기기" }
    static let addHint = "요일 미정 요리를 골라요"
}

/// 요일 미정 요리를 골라 그 요일로 옮기는 시트 (Figma `1898:47764` · 요리가 많을 때 `1898:49336`).
/// 띄우기 · 뒤 어둡게 · 닫기는 `dsFloatingSheet`가 맡아요.
struct MealMoveSheet: View {
    /// 시안에서 가장 큰 높이. 넘으면 제목 · 버튼은 그대로 있고 목록이 스크롤돼요.
    static let maxHeight: CGFloat = 622

    let target: MealMoveTarget
    /// 고른 요리들 (적은 순서).
    let onMove: ([UUID]) -> Void
    let onCancel: () -> Void
    @State private var selected: Set<UUID>
    @AccessibilityFocusState private var focus: UUID?

    init(target: MealMoveTarget, onMove: @escaping ([UUID]) -> Void, onCancel: @escaping () -> Void) {
        self.target = target
        self.onMove = onMove
        self.onCancel = onCancel
        _selected = State(initialValue: target.selected)
    }

    var body: some View {
        FitHeightLayout(maxHeight: Self.maxHeight) {
            VStack(spacing: 0) {
                SheetHeader(MealMoveText.title(target.weekday)) {
                    IconButton(.close, label: "닫기", action: onCancel)
                        .padding(.trailing, -SheetHeader<EmptyView>.touchOutset)
                }
                VStack(spacing: DSSpacing.s5) {
                    FitHeightLayout {
                        ScrollView { list }.scrollBounceBehavior(.basedOnSize)
                    }
                    ButtonGroup(primary: .init(MealMoveText.button(count: selected.count), icon: .arrowCurl) {
                        onMove(target.dishes.map(\.id).filter(selected.contains))
                    }, isPrimaryEnabled: !selected.isEmpty)
                }
                .padding(.top, DSSpacing.s3)
                .padding(.horizontal, DSSpacing.s5)
                .padding(.bottom, DSSpacing.s6)
            }
        }
        .dsFloatingSheetPanel(onCancel: onCancel)
        .accessibilityLabel(MealMoveText.title(target.weekday))
        .task {
            // 시트가 다 올라온 다음에야 초점이 옮겨 가요.
            try? await Task.sleep(for: .seconds(FloatingSheetMotion.duration))
            focus = target.dishes.first?.id
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(target.dishes) { row($0) }
        }
    }

    private func row(_ dish: MealMoveTarget.Dish) -> some View {
        let isOn = selected.contains(dish.id)
        return Button {
            selected.formSymmetricDifference([dish.id])
        } label: {
            ListOptionRow(dish.name, branch: nil, strikeSeed: dish.strikeSeed) { SelectionCheckbox(isOn: isOn) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dish.strikeSeed == nil ? dish.name : "\(dish.name), 다 만들었어요")
        .accessibilityValue(isOn ? "선택됨" : "선택 안 됨")
        .accessibilityFocused($focus, equals: dish.id)
    }
}
