import SwiftUI
import DesignSystem

/// 요리를 꾹 누르면 뜨는 메뉴의 내용 (Figma `완료` 1898:44292 · `되돌리기` 1898:45871). 띄우는 틀은 `LiftedMenu.swift`.
enum MealDishMenu {
    enum Action: Equatable {
        /// nil = 요일 미정으로.
        case assign(Int?)
        /// `완료` / `되돌리기`.
        case toggle(MealDoneToggle)
        case delete
    }

    /// 월~일 · 가는 줄 · `완료`(다 만든 요리는 `되돌리기`) · `요일 미정으로` · `삭제`. 지금 요일을 다시 누르면 메뉴만 닫혀요.
    /// 요일이 없는 요리엔 `요일 미정으로`가 없어요.
    static func items(for weekday: Int?, isDone: Bool, perform: @escaping (Action) -> Void) -> [LiftedMenuItem] {
        var items = MealDayText.weekdays.enumerated().map { index, name in
            let day = index + 1
            return LiftedMenuItem(id: "day-\(day)", icon: DSIcon.weekday(day) ?? .memo, title: name,
                                  state: day == weekday ? .selected : .default,
                                  action: day == weekday ? nil : { perform(.assign(day)) })
        }
        let toggle = MealDoneToggle(isDone: isDone)
        items.append(LiftedMenuItem(id: "toggle", icon: toggle.icon, title: toggle.title, startsSection: true) {
            perform(.toggle(toggle))
        })
        if weekday != nil {
            items.append(LiftedMenuItem(id: "unset", icon: .memoMono, title: "요일 미정으로") {
                perform(.assign(nil))
            })
        }
        items.append(LiftedMenuItem(id: "delete", icon: .trash, title: "삭제", state: .destructive) { perform(.delete) })
        return items
    }

    /// 떠오른 줄의 왼쪽 위: 세로로는 글자가 제자리에 있고, 가로로는 플래너는 글자 제자리(x 48), 리스트는 여백선(x 24)에 맞아요.
    static func liftedOrigin(name: CGRect, on screen: MealPlanScreen) -> CGPoint {
        CGPoint(x: name.minX - (screen == .planner ? MealLiftedRow.padding.width : DSSpacing.s2),
                y: name.minY - MealLiftedRow.padding.height)
    }
}

/// 떠오른 요리 줄 (Figma `Lifted Row`: 안쪽 12 · 8, 모서리 16, `Shadow/Float`). 플래너는 그 종이 색, 리스트는 흰색. 이름(다 만들었으면 그은 선도)만 보여요.
struct MealLiftedRow: View {
    let name: String
    /// 다 만든 요리의 선 모양 (안 그었으면 nil).
    var strikeSeed: Int?
    let weekday: Int?
    let screen: MealPlanScreen
    /// 이름이 줄바꿈되는 폭 — 떠오르기 전 줄과 같아야 줄이 안 바뀌어요.
    var nameWidth = MealNameLines.maxWidth
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    nonisolated static let padding = CGSize(width: DSSpacing.s3, height: DSSpacing.s2)

    private var paper: MealDayStyle? { screen == .planner ? weekday.map(MealDayStyle.weekday) : nil }
    /// 종이마다 같은 크기 (요일 미정도 18, 사용자 결정 2026-12-28).
    private var style: DSTextStyle { DSFont.bodyLarge }

    var body: some View {
        let width = MealNameLines.lines(name, style: style, dynamicTypeSize: dynamicTypeSize, width: nameWidth)
            .map { MealNameLines.width($0, style: style, dynamicTypeSize: dynamicTypeSize) }.max() ?? 0
        MealRow(name, strikeSeed: strikeSeed, linePitch: MealPlannerView.Layout.lineSpacing, nameWidth: nameWidth,
                style: style, ink: paper?.ink ?? DSColor.Text.primary)
            .frame(width: width.rounded(.up))
            .padding(.horizontal, Self.padding.width)
            .padding(.vertical, Self.padding.height)
            .background(paper?.paper ?? DSColor.Background.default,
                        in: RoundedRectangle(cornerRadius: DSRadius.s4, style: .circular))
            .dsShadow(DSShadow.float)
    }
}
