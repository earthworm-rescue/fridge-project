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

    @Test("요일마다 색이 달라요 · 토 · 일만 흰 글자 · 머리 줄과 여백선은 금요일만 없어요")
    func dayStyles() {
        let styles = (1...7).map(MealDayStyle.weekday)
        #expect(Set(styles.map(\.paper)).count == 7)
        #expect(Set(styles.map(\.fold)).count == 7)
        #expect(styles.map { $0.ink == DSColor.Text.inverse } == [false, false, false, false, false, true, true])
        #expect(styles.map(\.pattern) == [.ruled, .plain, .grid, .ruled, .staff, .dots, .ruled])
        #expect(styles.map { $0.headerLine == nil } == [false, false, false, false, true, false, false])
        #expect(styles.map { $0.margin == nil } == [false, false, false, false, true, false, false])
        // 시안의 빈 화요일만 동그라미가 한 단계 옅어요.
        #expect(styles.compactMap(\.emptyCircle) == [DSColor.Primitive.yellow400])
    }

    @Test("금요일 오선: 시안 세 묶음 그대로, 네 번째부터 요리 줄처럼 44씩 · 종이가 꽉 차면 남는 묶음 없음")
    func staffGrows() {
        #expect(MealDayStaff.tops(height: 182) == [55, 101, 147])
        #expect(MealDayStaff.tops(height: 270) == [55, 101, 147, 191, 235])
        for height in [CGFloat(182), 226, 270, 314] {
            #expect((MealDayStaff.tops(height: height).last ?? 0) + 28 < height + 0.01)
        }
    }

    @Test("화요일 낙서: 빈 줄이 있을 때만 · 이름과 겹치는 낙서만 하나씩 숨겨요")
    func doodles() {
        func show(_ widths: [CGFloat], height: CGFloat = 182, weekday: Int = 2) -> [Bool] {
            let result = MealDayDoodles.visible(weekday: weekday, lineWidths: widths, paperHeight: height)
            return [result.showsSmiley, result.showsMessage]
        }
        #expect(show([90, 60]) == [true, true]) // 시안
        #expect(show([90, 60], weekday: 3) == [false, false])
        #expect(show([]) == [false, false]) // 빈 요일
        #expect(show([90, 60, 70]) == [false, false]) // 꽉 참
        #expect(show([90, 60, 70, 80], height: 226) == [false, false])
        #expect(show([226]) == [true, true]) // 얼굴(x 262) 바로 앞까지
        #expect(show([227]) == [false, true]) // 첫 줄이 얼굴까지 닿음
        #expect(show([90, 240]) == [false, true])
        #expect(show([270, 60, 90], height: 226) == [false, true]) // 줄바꿈된 이름 + 하나
        // 글자는 늘 맨 아랫줄 칸.
        #expect(MealDayDoodles.message(paperHeight: 182).minY == 139)
        #expect(MealDayDoodles.message(paperHeight: 226).minY == 183)
    }

    @Test("요일 미정 줄 간격: 세 줄까지 시안 40, 네 줄부터 점선과 같은 44")
    func unsetPitch() {
        #expect(MealUnsetPaper.linePitch(lineCounts: [1, 1, 1]) == 40)
        #expect(MealUnsetPaper.linePitch(lineCounts: [2, 1]) == 40)
        #expect(MealUnsetPaper.linePitch(lineCounts: [1, 1, 1, 1]) == 44)
        #expect(MealUnsetPaper.linePitch(lineCounts: [2, 1, 1]) == 44)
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

    @Test("요일 고르기가 누른 줄을 가리면 줄 칸이 그 위에 닿을 만큼만 스크롤 · 안 가리면 그대로")
    func revealsAssigningRow() throws {
        let viewport = CGRect(x: 0, y: 118, width: 402, height: 756) // 아래 끝 874, 요일 고르기 위 끝 726
        func anchor(_ y: CGFloat, height: CGFloat = 28) -> CGFloat? {
            MealPlannerView.revealAnchorY(row: CGRect(x: 60, y: y, width: 300, height: height),
                                          viewport: viewport, pickerInset: 148)
        }
        #expect(anchor(300) == nil)
        #expect(anchor(690) == nil) // 칸 아래 끝이 딱 726
        // 한 줄 이름 · 두 줄 이름(28 + 44) · 탭 바 바로 위 줄: 옮긴 뒤 칸 아래 끝은 늘 726.
        for (y, height) in [(CGFloat(691), CGFloat(28)), (757, 28), (690, 72), (800, 28)] {
            let ratio = try #require(anchor(y, height: height))
            let top = viewport.minY + ratio * (viewport.height - height)
            #expect(abs(top + height + 8 - 726) < 0.01)
            #expect(top < y)
        }
    }

    /// 실제 화면에 올려 스크롤 위치를 재요: 가려진 줄은 요일 고르기 위로, 안 가려진 줄은 그대로.
    @Test("긴 요일 미정 목록: 가려진 한 줄 · 두 줄 이름만 요일 고르기 바로 위로 올라와요")
    func scrollsCoveredRowAbovePicker() async throws {
        let entries = try (1...30).map {
            try store.add(name: $0 == 15 ? "할머니가 알려 주신 아주 특별한 김치찌개와 계란말이 정식" : "요리 \($0)", at: now)
        }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 756)
        defer { window.isHidden = true }

        func offsets(selecting index: Int) async throws -> CGFloat {
            func planner(_ id: UUID?) -> AnyView {
                AnyView(MealPlannerView(days: week(), unset: entries, assigningID: id, pickerInset: 148, startsExpanded: true)
                    .ignoresSafeArea())
            }
            let host = UIHostingController(rootView: planner(nil))
            window.rootViewController = host
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(500))
            let scroll = try #require(Self.scrollView(in: host.view))
            let before = scroll.contentOffset.y
            host.rootView = planner(entries[index].id)
            try await Task.sleep(for: .milliseconds(900))
            return scroll.contentOffset.y - before
        }
        // 줄 칸 아래 끝 = 종이 위 8 + 첫 줄 위 끝 57 − 8 + 줄마다 44. 요일 고르기 위 끝 = 756 − 148 = 608.
        #expect(try await offsets(selecting: 3) == 0)
        let one = try await offsets(selecting: 13) // 요리 14
        #expect(abs(one - (CGFloat(57 + 14 * 44) - 608)) < 1, "요리 14: \(one)")
        let two = try await offsets(selecting: 14) // 두 줄 이름
        #expect(abs(two - (CGFloat(57 + 16 * 44) - 608)) < 1, "두 줄 이름: \(two)")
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
