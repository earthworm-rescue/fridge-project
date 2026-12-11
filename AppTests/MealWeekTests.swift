import Foundation
import Testing
@testable import Fridge

@Suite("Meal plan week math")
struct MealWeekTests {
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)

    func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    @Test("주는 월요일 0시에 시작하고, 일요일은 그 앞 월요일 주예요")
    func mondayStart() {
        #expect(MealWeek.start(of: day(2026, 12, 11), calendar: calendar) == day(2026, 12, 7, hour: 0))
        #expect(MealWeek.start(of: day(2026, 12, 13, hour: 23), calendar: calendar) == day(2026, 12, 7, hour: 0))
        #expect(MealWeek.start(of: day(2026, 12, 14, hour: 0), calendar: calendar) == day(2026, 12, 14, hour: 0))
    }

    @Test("Figma 예시: 2026-10-08 → 26.10 / 2주차")
    func figmaExample() {
        #expect(MealWeek.label(for: day(2026, 10, 8), calendar: calendar) == "26.10 / 2주차")
        #expect(MealWeek.accessibilityLabel(for: day(2026, 10, 8), calendar: calendar) == "2026년 10월 2주차")
    }

    @Test("달이 걸친 주는 목요일이 있는 달로 한 번만 세요")
    func monthCrossing() {
        // 9/28(월)–10/4(일): 목요일 10/1 → 10월 1주차
        #expect(MealWeek.label(for: day(2026, 9, 28), calendar: calendar) == "26.10 / 1주차")
        #expect(MealWeek.label(for: day(2026, 9, 30), calendar: calendar) == "26.10 / 1주차")
        #expect(MealWeek.label(for: day(2026, 10, 4), calendar: calendar) == "26.10 / 1주차")
        // 10/26(월)–11/1(일): 목요일 10/29 → 10월 5주차
        #expect(MealWeek.label(for: day(2026, 11, 1), calendar: calendar) == "26.10 / 5주차")
        // 11/2(월) → 11월 1주차
        #expect(MealWeek.label(for: day(2026, 11, 2), calendar: calendar) == "26.11 / 1주차")
    }

    @Test("해가 바뀌는 주")
    func yearBoundary() {
        // 2025-12-29(월)–2026-01-04: 목요일 2026-01-01 → 26.01 / 1주차, 2026-W01
        #expect(MealWeek.label(for: day(2025, 12, 30), calendar: calendar) == "26.01 / 1주차")
        #expect(MealWeek.key(for: day(2025, 12, 30), calendar: calendar) == "2026-W01")
        #expect(MealWeek.key(for: day(2026, 1, 4), calendar: calendar) == "2026-W01")
        // 2026-12-28(월)–2027-01-03: 목요일 2026-12-31 → 26.12 / 5주차, 2026-W53
        #expect(MealWeek.label(for: day(2027, 1, 1), calendar: calendar) == "26.12 / 5주차")
        #expect(MealWeek.key(for: day(2027, 1, 1), calendar: calendar) == "2026-W53")
        #expect(MealWeek.key(for: day(2027, 1, 4), calendar: calendar) == "2027-W01")
    }

    @Test("지난주 시작")
    func previousWeek() {
        #expect(MealWeek.previousStart(of: day(2026, 1, 1), calendar: calendar) == day(2025, 12, 22, hour: 0))
        #expect(MealWeek.previousStart(of: day(2026, 12, 7, hour: 0), calendar: calendar) == day(2026, 11, 30, hour: 0))
    }
}
