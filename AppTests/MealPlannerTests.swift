import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Fridge

/// 식단표 플래너 · 귀퉁이 종이 (명세 "요일별 화면 = 포스트잇 판" · "귀퉁이 종이 탭으로 구체화").
@MainActor
@Suite("Meal planner")
struct MealPlannerTests {
    let container: ModelContainer
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    private func week() -> [MealPlannerDay] {
        MealPlannerDay.week(of: now, entries: store.entries(inWeekOf: now), calendar: calendar)
    }

    // MARK: 종이 높이

    @Test("종이 높이: 빈 날 50 · 1–3개 182 · 4개부터 44씩", arguments: [
        (0, 50), (1, 182), (2, 182), (3, 182), (4, 226), (5, 270), (6, 314),
    ] as [(Int, CGFloat)])
    func dayHeight(dishes: Int, height: CGFloat) {
        #expect(MealPlannerView.dayHeight(lineCounts: Array(repeating: 1, count: dishes)) == height)
    }

    @Test("줄바꿈된 이름은 늘어난 줄마다 44씩 더 (시안 토요일 226)")
    func wrappedHeight() {
        #expect(MealPlannerView.dayHeight(lineCounts: [2, 1]) == 226)
        #expect(MealPlannerView.dayHeight(lineCounts: [1, 1, 1, 2]) == 270)
        #expect(MealPlannerView.dayHeight(lineCounts: [3]) == 270)
    }

    // MARK: 요일 묶기

    @Test("빈 주도 월~일 7장, 날짜는 그 주 월요일부터")
    func alwaysSevenDays() {
        let days = week()
        #expect(days.map(\.weekday) == [1, 2, 3, 4, 5, 6, 7])
        #expect(days.map { calendar.component(.day, from: $0.date) } == [7, 8, 9, 10, 11, 12, 13])
        #expect(days.allSatisfy { $0.entries.isEmpty })
    }

    @Test("요일마다 적은 순서대로 · 요일 없는 요리와 빈 줄은 요일 종이에 안 나와요")
    func groupsByWeekday() throws {
        _ = try store.add(name: "잡채", weekday: 7, at: now)
        _ = try store.add(name: "카레", weekday: 3, at: now)
        _ = try store.add(name: "요일 없음", at: now)
        _ = try store.add(name: "", weekday: 3, at: now)
        _ = try store.add(name: "미역국", weekday: 3, at: now)
        let days = week()
        #expect(days[2].entries.map(\.name) == ["카레", "미역국"])
        #expect(days[6].entries.map(\.name) == ["잡채"])
        #expect(days.flatMap(\.entries).count == 3)
    }

    // MARK: 요일 미정

    private func unset() -> [MealPlanEntry] { MealPlannerDay.unset(entries: store.entries(inWeekOf: now)) }

    @Test("요일 미정: 요일 없는 요리만 적은 순서로 모으고 빈 줄은 안 세요 · 없으면 비어요 (종이 안 보임)")
    func unsetGroup() throws {
        #expect(unset().isEmpty)
        _ = try store.add(name: "카레", weekday: 3, at: now)
        _ = try store.add(name: "", at: now)
        #expect(unset().isEmpty)
        _ = try store.add(name: "김치볶음밥", at: now)
        _ = try store.add(name: "감자전", at: now)
        #expect(unset().map(\.name) == ["김치볶음밥", "감자전"])
        #expect(MealUnsetPaper.countText(unset().count) == "2개")
    }

    @Test("요일 미정 높이: 접힘 50 · 펼침 3개 182 · 4개부터 44씩 · 줄바꿈도 44씩")
    func unsetHeight() {
        #expect(MealUnsetPaper.height(isExpanded: false, lineCounts: [1, 1, 1]) == 50)
        #expect(MealUnsetPaper.height(isExpanded: true, lineCounts: [1, 1, 1]) == 182)
        #expect(MealUnsetPaper.height(isExpanded: true, lineCounts: [1, 1, 1, 1]) == 226)
        #expect(MealUnsetPaper.height(isExpanded: true, lineCounts: [2, 1, 1]) == 226)
    }

    @Test("요일을 고르면 그 요일 종이로 옮겨 가고 리스트 줄도 같은 요일 · 이름과 카탈로그 키는 그대로")
    func assignWeekday() throws {
        let dish = try store.add(name: "김치볶음밥", dishKey: "kimchi_fried_rice", at: now)
        let other = try store.add(name: "감자전", at: now)
        MealPlanView.assign(3, to: dish, in: store)
        #expect(unset().map(\.id) == [other.id])
        #expect(week()[2].entries.map(\.id) == [dish.id])
        let row = try #require(store.entries(inWeekOf: now).first { $0.id == dish.id })
        #expect(row.weekday == 3)
        #expect(row.name == "김치볶음밥")
        #expect(row.dishKey == "kimchi_fried_rice")
        #expect(store.entries(inWeekOf: now).map(\.id) == [dish.id, other.id])

        MealPlanView.assign(1, to: other, in: store)
        #expect(unset().isEmpty)
    }

    // MARK: 같은 데이터

    @Test("리스트에서 긋기 · 고치기 · 지우기 · 되돌리기가 플래너에 그대로 보여요")
    func sharesEntries() throws {
        let dish = try store.add(name: "카레", weekday: 3, at: now)
        _ = MealPlanView.markDone([dish], in: store)
        #expect(week()[2].entries.first?.isDone == true)
        #expect(week()[2].entries.first?.strokeSeed == dish.strokeSeed)
        #expect(week()[2].entries.first === dish)

        try store.update(dish, name: "카레라이스", weekday: 5, at: now)
        #expect(week()[2].entries.isEmpty)
        #expect(week()[4].entries.map(\.name) == ["카레라이스"])

        let removed = try store.delete(dish)
        #expect(week()[4].entries.isEmpty)
        _ = try store.restore(removed)
        #expect(week()[4].entries.map(\.name) == ["카레라이스"])
        #expect(week()[4].entries.first?.isDone == true)
    }

    // MARK: 귀퉁이 종이

    @Test("들썩임: 누르기 전엔 들어올 때마다, 한 번 누르면 다시 안 해요 (저장돼요)")
    func hintStopsAfterFirstTap() throws {
        let suite = "MealPlannerTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let record = MealSwitchHintRecord(defaults: defaults)
        #expect(record.shouldHint(reduceMotion: false))
        #expect(record.shouldHint(reduceMotion: false))
        #expect(!record.shouldHint(reduceMotion: true))
        record.markTapped()
        #expect(!record.shouldHint(reduceMotion: false))
        #expect(!MealSwitchHintRecord(defaults: defaults).shouldHint(reduceMotion: false))
        #expect((2...3).contains(MealSwitchHint.count))
        #expect(MealSwitchHint.pose(phase: 0.5).y == -MealSwitchHint.lift)
        #expect(MealSwitchHint.pose(phase: Double(MealSwitchHint.count)).y == 0)
    }

    @Test("누르는 곳 80×152 · VoiceOver는 바꿔 갈 화면을 말해요")
    func switchPaper() {
        #expect(MealSwitchPaper.hitSize == CGSize(width: 80, height: 152))
        #expect(MealSwitchPaper.accessibilityLabel(from: .list) == "플래너로 바꾸기")
        #expect(MealSwitchPaper.accessibilityLabel(from: .planner) == "리스트로 바꾸기")
        #expect(MealPlannerView.Layout.bottom > MealSwitchPaper.hitSize.height)
    }

    @Test("전환: 귀퉁이 앞 종이 자리에서 화면 영역 전체로 · 손 움직임 줄이기면 바로")
    func switchMotion() {
        let size = CGSize(width: 402, height: 756)
        #expect(MealSwitchMotion.rect(progress: 0, in: size) == CGRect(x: -70, y: 618, width: 124, height: 124))
        #expect(MealSwitchMotion.rect(progress: 1, in: size) == CGRect(origin: .zero, size: size))
        #expect(MealSwitchMotion.paperOpacity(progress: 0) == 1)
        #expect(MealSwitchMotion.paperOpacity(progress: 1) == 0)
        #expect(MealSwitchMotion.animation(reduceMotion: true) == nil)
        #expect(MealSwitchMotion.animation(reduceMotion: false) != nil)
    }
}
