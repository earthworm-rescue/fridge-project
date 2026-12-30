import CoreGraphics
import Foundation
import SwiftUI
import UIKit
import SwiftData
import Testing
import DesignSystem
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

    // MARK: 종이 무늬 · 낙서 (Figma `Section 1` 1882:50845)

    @Test("요일마다 색이 달라요 · 어두운 종이(목 · 일)만 흰 글자 · 머리 줄과 여백선은 토요일 오선지만 없어요")
    func dayStyles() {
        let styles = (1...7).map(MealDayStyle.weekday)
        #expect(Set(styles.map(\.paper)).count == 7)
        #expect(Set(styles.map(\.fold)).count == 7)
        // 종이 순서 (결정 2026-12-30): 베이지 줄 · 노랑 · 하늘 모눈 · 갈색 줄 · 분홍 줄 · 연두 오선지 · 파랑 점.
        typealias P = DSColor.Primitive
        #expect(styles.map(\.paper) == [P.amber100, P.yellow200, P.cyan100, P.amber800, P.rose200, P.green100, P.blue600])
        #expect(styles.map(\.fold) == [P.amber200, P.yellow300, P.cyan200, P.amber700, P.rose100, P.green200, P.blue500])
        #expect(styles.map(\.circle) == [P.red400, P.yellow500, P.cyan300, P.rose400, P.red500, P.green500, P.yellow500])
        let dark = [false, false, false, true, false, false, true]
        #expect(styles.map { $0.ink == DSColor.Text.inverse } == dark)
        #expect(styles.map { $0.emptyText == DSColor.Text.inverse } == dark)
        #expect(styles.map { $0.emptyIcon == DSColor.Icon.inverse } == dark)
        #expect(styles.map(\.pattern) == [.ruled, .plain, .grid, .ruled, .ruled, .staff, .dots])
        #expect(styles.map { $0.headerLine == nil } == [false, false, false, false, false, true, false])
        #expect(styles.map { $0.margin == nil } == [false, false, false, false, false, true, false])
        // 시안의 빈 화요일만 동그라미가 한 단계 옅어요.
        #expect(styles.compactMap(\.emptyCircle) == [DSColor.Primitive.yellow400])
    }

    @Test("토요일 오선: 시안 세 묶음 그대로, 네 번째부터 요리 줄처럼 44씩 · 종이가 꽉 차면 남는 묶음 없음")
    func staffGrows() {
        #expect(MealDayStaff.tops(height: 182) == [55, 101, 147])
        #expect(MealDayStaff.tops(height: 270) == [55, 101, 147, 191, 235])
        for height in [CGFloat(182), 226, 270, 314] {
            #expect((MealDayStaff.tops(height: height).last ?? 0) + 28 < height + 0.01)
        }
    }

    @Test("화요일 낙서: 빈 줄이 없어도 보이고, 글자가 닿은 낙서만 하나씩 숨어요")
    func doodles() {
        func show(_ widths: [CGFloat], height: CGFloat = 182, paperWidth: CGFloat = 354, weekday: Int = 2) -> [Bool] {
            let result = MealDayDoodles.visible(weekday: weekday, lines: widths.map { .init(width: $0) }, paper: CGSize(width: paperWidth, height: height))
            return [result.smiley == .shown, result.message == .shown]
        }
        #expect(show([90, 60]) == [true, true]) // 시안
        #expect(show([90, 60], weekday: 3) == [false, false])
        #expect(show([]) == [false, false]) // 빈 요일
        #expect(show([90, 60, 0]) == [true, true]) // 셋째 줄을 시작함
        #expect(show([90, 60, 70]) == [true, true]) // 꽉 차도 안 닿으면 그대로
        #expect(show([90, 60, 207]) == [true, true]) // 글자 그림(x 243) 바로 앞까지
        #expect(show([90, 60, 208]) == [true, false])
        #expect(show([90, 60, 207]) == [true, true]) // 지우면 다시
        // 좁은 종이(327)에선 27 당겨진 자리(x 216)로 세요.
        #expect(show([90, 60, 180], paperWidth: 327) == [true, true] && show([90, 60, 181], paperWidth: 327) == [true, false])
        #expect(show([226]) == [true, true]) // 얼굴(x 262) 바로 앞까지
        #expect(show([227]) == [false, true]) // 첫 줄이 얼굴까지 닿음
        #expect(show([90, 240]) == [false, true]) // 둘째 줄은 얼굴에만
        // 종이가 길어지면 글자 그림은 맨 아랫줄로: 셋째 줄이 길어도 넷째 줄이 짧으면 보여요.
        #expect(show([90, 60, 280, 80], height: 226) == [true, true])
        #expect(show([90, 60, 70, 280], height: 226) == [true, false])
        #expect(MealDayDoodles.message(paper: CGSize(width: 354, height: 182)) == CGRect(x: 243, y: 139, width: 90, height: 50))
        #expect(MealDayDoodles.message(paper: CGSize(width: 354, height: 226)).minY == 183)
    }

    @Test("화요일 낙서: 치는 글자엔 짧게 흐려지고, 다 적은 이름이 한꺼번에 나타나면 바로 숨고, 동작 줄이기면 늘 바로")
    func doodleMotion() {
        func message(_ settled: Bool) -> MealDayDoodles.State {
            MealDayDoodles.visible(weekday: 2, lines: [.init(width: 90), .init(width: 60), .init(width: 250, isSettled: settled)], paper: CGSize(width: 354, height: 182)).message
        }
        #expect(message(false) == .hidden(atOnce: false) && message(true) == .hidden(atOnce: true))
        #expect(MealDayDoodles.animation(to: message(false), reduceMotion: false) != nil)
        #expect(MealDayDoodles.animation(to: message(true), reduceMotion: false) == nil)
        #expect(MealDayDoodles.animation(to: .shown, reduceMotion: false) != nil)
        #expect(MealDayDoodles.animation(to: .shown, reduceMotion: true) == nil)
        #expect(MealDayDoodles.animation(to: message(false), reduceMotion: true) == nil)
    }

    @Test("화요일 글자 그림: 좁은 종이에선 오른쪽 여백이 iPhone 17과 같게 당겨지고, 넓은 종이는 그대로")
    func doodlesFitPaper() {
        func message(_ screen: CGFloat) -> (rect: CGRect, margin: CGFloat) {
            let width = screen - MealPlannerView.Layout.side * 2
            let rect = MealDayDoodles.message(paper: CGSize(width: width, height: 182))
            return (rect, width - rect.maxX)
        }
        #expect(message(402).rect.minX == 243 && message(402).margin == 21)
        for narrow in [375, 390, 393] as [CGFloat] { #expect(message(narrow).margin == 21) }
        for wide in [420, 430, 440] as [CGFloat] { #expect(message(wide).rect.minX == 243) }
        #expect(message(375).rect.minX == 216 && message(375).rect.minY == 139)
        #expect(MealDayDoodles.smiley.maxX <= 375 - MealPlannerView.Layout.side * 2)
    }

    @Test("요일 미정 점선: 이름과 같은 44마다, 종이 아래 끝에는 없어요")
    func unsetRules() {
        #expect(MealUnsetLayout.ruleYs(height: 96).isEmpty)
        #expect(MealUnsetLayout.ruleYs(height: 182) == [93.5, 137.5])
        #expect(MealUnsetLayout.ruleYs(height: 226) == [93.5, 137.5, 181.5])
    }

    @Test("요일 미정 요리 이름: 요일 종이와 같은 18/28, 첫 줄 y 59 (글자 가운데는 줄 칸 가운데보다 1 아래), 종이 높이는 그대로")
    func unsetNames() {
        typealias L = MealPlannerView.Layout
        #expect(MealUnsetLayout.nameStyle == DSFont.bodyLarge)
        #expect(MealUnsetLayout.nameStyle.size == 18 && MealUnsetLayout.nameStyle.lineHeight == L.rowHeight)
        let rules = MealUnsetLayout.ruleYs(height: 226).map { $0 + 0.5 }
        for (index, rule) in rules.enumerated() { // 줄 아래 점선에서 반 칸(22) 위
            #expect(MealUnsetLayout.rowY + CGFloat(index) * L.lineSpacing + L.rowHeight / 2 == rule - L.lineSpacing / 2 + 1)
        }
        #expect(MealUnsetLayout.height(isExpanded: true, lineCounts: [1, 1, 1]) == 182)
        #expect(MealUnsetLayout.height(isExpanded: true, lineCounts: [1, 1, 1, 1]) == 226)
        #expect(MealUnsetLayout.height(isExpanded: false, lineCounts: [1]) == 50)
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
        #expect(MealUnsetLayout.countText(unset().count) == "2개")
    }

    @Test("요일 미정 높이: 접힘 50 · 펼침 3개 182 · 4개부터 44씩 · 줄바꿈도 44씩")
    func unsetHeight() {
        #expect(MealUnsetLayout.height(isExpanded: false, lineCounts: [1, 1, 1]) == 50)
        #expect(MealUnsetLayout.height(isExpanded: true, lineCounts: [1, 1, 1]) == 182)
        #expect(MealUnsetLayout.height(isExpanded: true, lineCounts: [1, 1, 1, 1]) == 226)
        #expect(MealUnsetLayout.height(isExpanded: true, lineCounts: [2, 1, 1]) == 226)
    }

    private static func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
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

    @Test("다시 요일 미정으로 · 다 만든 요리도 요일이 바뀌고 선 · 완료 시각 · 개수는 그대로")
    func unassignAndDone() throws {
        let dish = try store.add(name: "카레", weekday: 3, dishKey: "curry", at: now)
        #expect(MealPlanView.assign(nil, to: dish, in: store))
        #expect(unset().map(\.id) == [dish.id])
        #expect(dish.dishKey == "curry")
        #expect(MealPlanView.assign(6, to: dish, in: store))
        try store.setDone(dish, true)
        let seed = try #require(dish.strokeSeed), doneAt = try #require(dish.doneAt)
        for weekday in [2, nil] {
            #expect(MealPlanView.assign(weekday, to: dish, in: store))
            #expect(dish.weekday == weekday && dish.isDone && dish.strokeSeed == seed && dish.doneAt == doneAt)
            let counter = MealPlanStore.counter(for: store.entries(inWeekOf: now), editingID: nil, draft: "", includesNewLine: false)
            #expect(counter.done == 1 && counter.total == 1)
        }
    }

    // MARK: 빈 요일 `+`

    @Test("빈 요일로 옮기기: 고른 미정 요리만 · 순서와 그은 선은 그대로 · 실행취소 한 번에 미정으로")
    func moveToDay() throws {
        for (index, name) in ["카레", "김밥", "잡채", "우동"].enumerated() {
            _ = try store.add(name: name, weekday: index == 3 ? 6 : nil, at: now.addingTimeInterval(Double(index)))
        }
        let all = store.entries(inWeekOf: now), jap = all[2], udon = all[3]
        try store.setDone(jap, true, at: now)
        let seed = jap.strokeSeed, orders = all.map(\.order)
        let toast = try #require(MealPlanView.setWeekday(4, to: [all[0], jap, udon], in: store))
        #expect(week()[3].entries.map(\.name) == ["카레", "잡채"] && unset().map(\.name) == ["김밥"])
        #expect(udon.weekday == 6) // 이미 요일이 있으면 건드리지 않아요
        #expect(jap.isDone && jap.strokeSeed == seed && store.entries(inWeekOf: now).map(\.order) == orders)
        #expect(CountText.visible(toast.message) == "요리 2개를 목요일로 이동했어요." && toast.icon == .weekdayThu)
        try store.update(jap, name: jap.name, weekday: 2) // 그 사이 다른 요일로 옮긴 요리는 그대로 둬요
        MealUndo.undoAll(toast.undo, in: store)
        #expect(unset().map(\.name) == ["카레", "김밥"] && jap.weekday == 2)
        #expect(MealPlanView.setWeekday(4, to: [udon], in: store) == nil)
    }

    @Test("메뉴로 요일 옮기기: 그 요일 그림 토스트 · 실행취소하면 요일 · 순서 · 그은 선이 그대로 · 같은 요일이면 토스트 없음")
    func moveBetweenDays() throws {
        for (index, name) in ["카레", "김밥", "잡채"].enumerated() {
            _ = try store.add(name: name, weekday: index == 2 ? nil : 1, at: now.addingTimeInterval(Double(index)))
        }
        let all = store.entries(inWeekOf: now), curry = all[0], jap = all[2]
        try store.setDone(curry, true, at: now)
        func snapshot() -> [String] {
            store.entries(inWeekOf: now).map { "\($0.name) \($0.weekday ?? 0) \($0.order) \($0.isDone) \($0.strokeSeed ?? -1) \($0.doneAt?.timeIntervalSince1970 ?? 0)" }
        }
        let before = snapshot()
        for (dish, day, icon, message) in [(curry, 3, DSIcon.weekdayWed, "요리를 수요일로 이동했어요."),
                                           (curry, nil, .memo, "요리를 미정으로 이동했어요."),
                                           (jap, 7, .weekdaySun, "요리를 일요일로 이동했어요.")] as [(MealPlanEntry, Int?, DSIcon, String)] {
            let toast = try #require(MealPlanView.move([dish], to: day, in: store))
            #expect(dish.weekday == day && toast.message == message && toast.icon == icon)
            #expect(snapshot() != before)
            MealUndo.undoAll(toast.undo, in: store)
            #expect(snapshot() == before)
        }
        #expect(MealPlanView.move([curry], to: 1, in: store) == nil && MealPlanView.move([jap], to: nil, in: store) == nil)
    }

    @Test("옮기기 글자: 제목은 요일, 버튼은 고른 개수 (없으면 개수 없이)")
    func moveText() {
        #expect(MealMoveText.title(2) == "화요일로 옮기기")
        #expect([0, 1, 12].map(MealMoveText.button) == ["옮기기", "1개 옮기기", "12개 옮기기"])
        #expect(MealMoveText.moved(count: 1, weekday: 2) == "요리를 화요일로 이동했어요.")
        #expect(CountText.visible(MealMoveText.moved(count: 3, weekday: 7)) == "요리 3개를 일요일로 이동했어요.")
    }

    @Test("새 줄은 글자나 고른 요일이 있을 때만 남겨요")
    func keepsNewLine() {
        #expect(!MealPlanView.keepsNewLine(name: " ", weekday: nil))
        #expect(MealPlanView.keepsNewLine(name: "카레", weekday: nil) && MealPlanView.keepsNewLine(name: "", weekday: 5))
    }

    @Test("빈 일요일에 +가 보일 때만 아래 자리가 늘어, 맨 끝에서 +(누르는 곳 44)가 지우개 위로 나와요")
    func sundayPlusClearsTools() throws {
        #expect(MealPlannerView.bottomPadding(days: week(), showsAdd: true) == 240)
        #expect(MealPlannerView.bottomPadding(days: week(), showsAdd: false) == 140)
        let toolTop: CGFloat = 193 + 48 // 지우개 위 끝 (화면 아래 기준)
        #expect(240 + 50 - (13 + 12 + 22) >= toolTop)
        _ = try store.add(name: "카레", weekday: 7, at: now)
        #expect(MealPlannerView.bottomPadding(days: week(), showsAdd: true) == 140)
        // 일요일에 요리가 있으면 빈 토요일은 140으로도 지우개 위.
        #expect(140 + 182 + 8 + 50 - (13 + 12 + 22) >= toolTop)
    }

    // MARK: 연필 · 지우개

    @Test("연필 · 지우개 판정 줄: 요일 종이마다 따로 재고, 옮긴 요리는 새 종이 자리로 · 화면 밖은 빼요")
    func plannerJudgeRows() throws {
        let moved = try store.add(name: "카레", at: now)
        let hidden = try store.add(name: "잡채", weekday: 7, at: now)
        let frames = MealPlannerFrames()
        frames.viewport = CGRect(x: 0, y: 118, width: 402, height: 756)
        let old = CGRect(x: 60, y: 200, width: 40, height: 28), new = CGRect(x: 60, y: 400, width: 40, height: 28)
        frames.box(for: nil).frames[moved.id] = old
        frames.box(for: 7).frames[hidden.id] = CGRect(x: 60, y: 900, width: 40, height: 28)
        func rows() -> [MealStrokeJudge.RowFrame] {
            MealPlanView.judgeRows(store.entries(inWeekOf: now), viewport: frames.viewport) { frames.box(for: $0.weekday) }
        }
        #expect(rows().map(\.name) == [old])
        MealPlanView.assign(2, to: moved, in: store)
        frames.box(for: 2).frames[moved.id] = new
        frames.box(for: nil).remove(moved.id) // 옛 종이의 줄이 늦게 사라져도
        #expect(rows().map(\.name) == [new])
        let stroke = [CGPoint(x: 55, y: 414), CGPoint(x: 80, y: 414), CGPoint(x: 105, y: 414)]
        #expect(MealStrokeJudge.judgePencil(stroke: stroke, rows: rows()) == .struck([moved.id]))
    }

    /// 실제 화면에 올려: 요일 종이 · 펼친 요일 미정 줄이 모두 판정 자리에 들어오고, 접으면 빠져요. 스크롤 자리도 돌아와요.
    @Test("플래너를 올리면 이름 자리가 시안 자리에 적히고, 다시 열면 보던 스크롤 자리로 돌아와요")
    func hostedFramesAndScrollMemory() async throws {
        for (index, row) in DebugLaunchOptions.samplePlannerRows.enumerated() {
            _ = try store.add(name: row.name, weekday: row.weekday, at: now.addingTimeInterval(Double(index)))
        }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 756)
        defer { window.isHidden = true }
        let memory = MealPlanMemory()
        let frames = MealPlannerFrames()
        func open() async throws -> UIScrollView {
            let host = UIHostingController(rootView: PlannerHost(days: week(), unset: unset(), frames: frames, memory: memory))
            window.rootViewController = host
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(500))
            return try #require(Self.scrollView(in: host.view))
        }
        memory.isUnsetExpanded = true
        let scroll = try await open()
        let monday = try #require(week()[0].entries.first), first = try #require(unset().first)
        // 요일 미정 첫 줄 = 위 8 + 59, 월요일 첫 줄 = 위 8 + 182 + 8 + 59.
        #expect(abs((frames.box(for: nil).frames[first.id]?.minY ?? 0) - 67) < 0.5)
        #expect(abs((frames.box(for: 1).frames[monday.id]?.minY ?? 0) - 257) < 0.5)
        #expect(frames.box(for: 1).frames[monday.id]?.minX == 60)

        scroll.setContentOffset(CGPoint(x: 0, y: 500), animated: false)
        try await Task.sleep(for: .milliseconds(200))
        #expect(abs(memory.plannerOffset - 500) < 1)
        let again = try await open()
        #expect(again !== scroll)
        #expect(abs(again.contentOffset.y - 500) < 1, "\(again.contentOffset.y)")
        #expect(abs(memory.plannerOffset - 500) < 1)

        memory.isUnsetExpanded = false
        memory.plannerOffset = 0
        _ = try await open()
        #expect(frames.box(for: nil).frames[first.id] == nil) // 접으면 못 긋고 못 지워요
    }

    @Test("기억: 처음엔 리스트 · 접힘 · 새 주면 스크롤만 처음으로")
    func memoryRules() {
        let memory = MealPlanMemory()
        #expect(memory.screen == .list && !memory.isUnsetExpanded)
        memory.open(weekKey: "A")
        memory.screen = .planner
        memory.plannerOffset = 300
        memory.listOffset = 40
        memory.isUnsetExpanded = true
        memory.open(weekKey: "A")
        #expect(memory.plannerOffset == 300 && memory.listOffset == 40 && memory.isUnsetExpanded)
        memory.open(weekKey: "B")
        #expect(memory.plannerOffset == 0 && memory.listOffset == 0 && !memory.isUnsetExpanded)
        #expect(memory.screen == .planner)
        #expect(MealScrollMemory.anchorY(offset: 0, viewport: 700, content: 1400) == nil)
        #expect(MealScrollMemory.anchorY(offset: 350, viewport: 700, content: 1400) == 0.5)
        #expect(MealScrollMemory.anchorY(offset: 900, viewport: 700, content: 1400) == 1)
        #expect(MealScrollMemory.anchorY(offset: 900, viewport: 700, content: 600) == nil)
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
        #expect(MealSwitchHint.pose(lift: 6) == (-6, 3))
        #expect(MealSwitchHint.pose(lift: 0) == (0, 0))
    }

    @Test("귀퉁이 종이: 누를 때마다 한 번씩 새로 들썩이고, 곡선은 처음 들썩임(사인)과 같아요")
    func switchPaperPressBounce() {
        let first = MealSwitchBounce().next(isHint: false)
        let second = first.next(isHint: false)
        #expect(!first.isHint && !second.isHint && first.next(isHint: true).isHint)
        #expect(first != second)
        for t in stride(from: 0.0, through: 1, by: 0.1) {
            #expect(abs(MealSwitchHint.rise.value(at: t) - sin(.pi / 2 * t)) < 0.01)
            #expect(abs(1 - MealSwitchHint.fall.value(at: t) - cos(.pi / 2 * t)) < 0.01)
        }
    }

    @Test("귀퉁이 종이: 시작부터 끝까지 값이 멀쩡하고, 뒤 종이만 늦고, 정확히 제자리로 돌아와요", arguments: [false, true])
    func switchPaperBounceTrack(isHint: Bool) {
        func up(_ isBack: Bool, _ time: Double) -> Double {
            KeyframeTimeline(initialValue: 0.0) { MealSwitchBounceTrack(isHint: isHint, isBack: isBack, now: 0) }
                .value(time: time)
        }
        let count = isHint ? 3.0 : 1.0, once = isHint ? MealSwitchHint.duration : MealSwitchPress.duration
        let late = isHint ? MealSwitchHint.backDelay : MealSwitchPress.backDelay, lift = isHint ? 6.0 : Double(MealSwitchPress.lift)
        for time in stride(from: 0.0, through: once * count + late, by: 0.01) {
            let old = time < once * count ? lift * abs(sin(.pi * time / once)) : 0
            #expect(abs(up(false, time) - old) < 0.01 * lift, "앞 \(time)")
            #expect(abs(up(true, time + late) - old) < 0.01 * lift, "뒤 \(time)")
        }
        #expect(up(false, 0) == 0 && up(true, 0) == 0 && up(true, late / 2) == 0)
        #expect(up(false, once * count) == 0 && up(true, once * count + late) == 0)
    }

    @Test("귀퉁이 종이를 누르면: 힌트보다 세게, 두 장이 다 멈춘 뒤 0.45초 안에 바뀌어요")
    func switchPaperPressWait() {
        typealias P = MealSwitchPress
        #expect(P.lift >= MealSwitchHint.lift * 2)
        #expect(P.total >= P.duration + P.backDelay && P.total <= 0.45)
        let start = ContinuousClock.now
        #expect(P.wait(since: start, now: start) == .seconds(P.total))
        #expect(P.wait(since: start, now: start + .seconds(0.1)) == .seconds(P.total) - .seconds(0.1))
        #expect(P.wait(since: start, now: start + .seconds(2)) == .zero) // 오래 누르고 있다 뗐어요
        // 동작 줄이기 · VoiceOver는 출렁이지 않아서 바로 바뀌어요.
        #expect(P.bounces(reduceMotion: false, voiceOver: false))
        #expect(!P.bounces(reduceMotion: true, voiceOver: false) && !P.bounces(reduceMotion: false, voiceOver: true))
        #expect(P.wait(since: nil) == .zero)
    }

    @Test("귀퉁이 종이: 보이는 곳은 모두 눌리고(돌아간 뒤 종이도), 빈 곳과 탭 바는 안 눌려요", arguments: [CGFloat(375), 402, 440])
    func switchPaperHitArea(pageWidth: CGFloat) {
        let rect = CGRect(origin: .zero, size: MealSwitchPaper.hitSize)
        #expect(rect.size == CGSize(width: 92, height: 152))
        let path = MealSwitchHitShape(pageWidth: pageWidth).path(in: rect)
        #expect(path.contains(CGPoint(x: 2, y: 16)))    // 앞 종이 왼쪽 위
        #expect(path.contains(CGPoint(x: 50, y: 130)))  // 앞 종이 오른쪽 아래
        #expect(path.contains(CGPoint(x: 82, y: 40)))   // 옛 80pt 네모 밖의 뒤 종이
        #expect(path.contains(CGPoint(x: 60, y: 145)))  // 앞 종이 아래로 나온 뒤 종이
        #expect(!path.contains(CGPoint(x: 70, y: 6)))   // 뒤 종이 위 빈 곳 (옛 네모는 눌렸어요)
        #expect(!path.contains(CGPoint(x: 88, y: 145))) // 뒤 종이 오른쪽 아래 빈 곳
        // 탭 바 알약과 한 점도 안 겹쳐요.
        let bar = MealSwitchHitShape.tabBar(pageWidth: pageWidth, height: 152)
        #expect(bar.minX == (pageWidth - 236) / 2)
        let capsule = Path(roundedRect: bar.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 29.5)
        for x in stride(from: CGFloat(0.5), to: 92, by: 1) {
            for y in stride(from: CGFloat(0.5), to: 152, by: 1) where path.contains(CGPoint(x: x, y: y)) {
                #expect(!capsule.contains(CGPoint(x: x, y: y)), "\(x), \(y)")
            }
        }
    }

    @Test("VoiceOver는 바꿔 갈 화면을 말해요")
    func switchPaperLabel() {
        #expect(MealSwitchPaper.accessibilityLabel(from: .list) == "포스트잇 뷰로 바꾸기")
        #expect(MealSwitchPaper.accessibilityLabel(from: .planner) == "리스트 뷰로 바꾸기")
        #expect(MealPlannerView.Layout.bottom == 140)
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

/// 플래너만 따로 올려요 (VoiceOver 초점 자리는 화면이 들고 있어야 해요).
private struct PlannerHost: View {
    let days: [MealPlannerDay]
    let unset: [MealPlanEntry]
    let frames: MealPlannerFrames
    let memory: MealPlanMemory
    @AccessibilityFocusState var focus: MealPlannerFocus?

    var body: some View {
        MealPlannerView(days: days, unset: unset, focus: $focus, frames: frames, eraseBoard: MealEraseBoard(), memory: memory)
            .ignoresSafeArea()
    }
}
