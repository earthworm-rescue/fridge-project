import Foundation

/// 식단표의 주 계산. 주는 월요일에 시작하고, 몇째 주인지는 ISO 방식(목요일 기준)으로 세요 (명세 10-2 · 10-3).
/// 시간대는 사용자 기기 설정을 따라요.
enum MealWeek {
    /// 월요일 시작 · ISO(목요일 기준) 그레고리력.
    static func calendar(timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    /// `date`가 속한 주의 월요일 0시.
    static func start(of date: Date, calendar: Calendar = calendar()) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// 바로 전 주의 월요일 0시.
    static func previousStart(of date: Date, calendar: Calendar = calendar()) -> Date {
        let start = start(of: date, calendar: calendar)
        let previous = calendar.date(byAdding: .day, value: -7, to: start) ?? start
        return self.start(of: previous, calendar: calendar)
    }

    /// 장(주) 저장 키. ISO 연도 + 주 번호, 예: "2026-W50".
    static func key(for date: Date, calendar: Calendar = calendar()) -> String {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0)
    }

    /// 날짜 칸 표시 값. 그 주 목요일이 속한 달 기준, 예: "26.10 / 2주차" (명세 10-3).
    static func label(for date: Date, calendar: Calendar = calendar()) -> String {
        let (year, month, week) = monthWeek(for: date, calendar: calendar)
        return String(format: "%02d.%02d / %d주차", year % 100, month, week)
    }

    /// VoiceOver용, 예: "2026년 10월 2주차".
    static func accessibilityLabel(for date: Date, calendar: Calendar = calendar()) -> String {
        let (year, month, week) = monthWeek(for: date, calendar: calendar)
        return "\(year)년 \(month)월 \(week)주차"
    }

    /// 목요일 기준 (연, 월, 그 달의 몇째 주).
    static func monthWeek(for date: Date, calendar: Calendar = calendar()) -> (year: Int, month: Int, week: Int) {
        let monday = start(of: date, calendar: calendar)
        let thursday = calendar.date(byAdding: .day, value: 3, to: monday) ?? monday
        let parts = calendar.dateComponents([.year, .month, .day], from: thursday)
        let day = parts.day ?? 1
        return (parts.year ?? 0, parts.month ?? 0, (day - 1) / 7 + 1)
    }
}
