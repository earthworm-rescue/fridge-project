import Foundation
import SwiftData
import Testing
import DesignSystem
@testable import Fridge

/// 식단표 줄 밀기 · 완료 실행취소 (사용자 결정 2026-12-12, Figma `1648:41484` 완료 · `1647:40597` 삭제).
@MainActor
@Suite("Meal row swipe")
struct MealRowSwipeTests {
    let container: ModelContainer
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    @Test("오른쪽 밀기 버튼: 안 만든 요리는 완료(연필), 다 만든 요리는 되돌리기")
    func toggle() {
        #expect(MealDoneToggle(isDone: false).title == "완료" && MealDoneToggle(isDone: false).icon == .pencil)
        #expect(MealDoneToggle(isDone: true).title == "되돌리기" && MealDoneToggle(isDone: true).icon == .change)
    }

    @Test("스크롤로 목록이 움직이면 열린 줄을 닫아요 (0.5pt 아래 떨림은 무시)")
    func scrollCloses() {
        #expect(MealPlanView.scrolled(from: 120, to: 100))
        #expect(MealPlanView.scrolled(from: 100, to: 101))
        #expect(!MealPlanView.scrolled(from: 100, to: 100.3))
    }

    @Test("연필 · 지우개를 들고 있거나 쓰는 중이면 안 밀려요")
    func enabled() {
        #expect(MealPlanView.swipeEnabled(toolHeld: false, editing: false))
        #expect(!MealPlanView.swipeEnabled(toolHeld: true, editing: false))
        #expect(!MealPlanView.swipeEnabled(toolHeld: false, editing: true))
    }

    @Test("완료(연필 · 밀기 같은 길 markDone): 긋고 토스트 \"요리를 완료했어요.\" + 실행취소 → 안 그은 그대로")
    func completeAndUndo() throws {
        let a = try store.add(name: "카레", weekday: 2, at: now)
        let toast = try #require(MealPlanView.markDone([a], in: store))
        #expect(a.isDone && a.doneAt != nil && a.strokeSeed != nil)
        #expect(toast.message == "요리를 완료했어요.")
        #expect(toast.icon == .pencil)
        #expect(toast.undo == [.completed(a.id)])
        #expect(store.counter(inWeekOf: now) == .init(done: 1, total: 1))
        MealUndo.undoAll(toast.undo, in: store)
        #expect(!a.isDone && a.doneAt == nil && a.strokeSeed == nil)
        #expect(a.weekday == 2 && a.name == "카레")
        #expect(store.counter(inWeekOf: now) == .init(done: 0, total: 1))
    }

    @Test("연필로 여러 줄: 새로 그은 줄만 세고 한 번에 되돌려요 · 이미 그은 줄은 그대로")
    func multiComplete() throws {
        let a = try store.add(name: "a", at: now)
        let b = try store.add(name: "b", at: now)
        let c = try store.add(name: "c", at: now)
        try store.setDone(c, true, at: now)
        let seed = c.strokeSeed
        let toast = try #require(MealPlanView.markDone([a, b, c], in: store))
        #expect(CountText.visible(toast.message) == "요리 2개를 완료했어요.")
        MealUndo.undoAll(toast.undo, in: store)
        #expect(!a.isDone && !b.isDone)
        #expect(c.isDone && c.strokeSeed == seed)
        // 바꾼 게 없으면 토스트도 없어요.
        #expect(MealPlanView.markDone([c], in: store) == nil)
    }

    @Test("실행취소 전에 그 줄을 지웠으면 건너뛰어요")
    func undoAfterDelete() throws {
        let a = try store.add(name: "a", at: now)
        let toast = try #require(MealPlanView.markDone([a], in: store))
        _ = try store.delete(a)
        MealUndo.undoAll(toast.undo, in: store)
        #expect(store.entries(inWeekOf: now).isEmpty)
    }
}

/// 식단표 요리 이름 줄바꿈 (결정 2026-12-22, `List Row/Meal` `1059:1888`).
@MainActor
@Suite("Meal row name wrap")
struct MealRowNameWrapTests {
    @Test("목록 아래 빈 곳 계산: 두 줄 이름 · 내려간 태그는 공책 줄 하나(44)씩 더, 한 줄 · 빈 줄은 그대로")
    func wrappedExtraHeight() {
        #expect(MealPlanView.wrappedExtraHeight(["치킨샌드위치", "", "김치치즈밥"].map { ($0, 280) }) == 0)
        #expect(MealPlanView.wrappedExtraHeight([(Self.long, 280), ("카레", 346)]) == 44)
        #expect(MealPlanView.wrappedExtraHeight([(Self.long, 280)], tagDrops: 1) == 88)
    }

    @Test("태그가 없으면 행 오른쪽 끝까지, 있으면 280에서 줄을 바꿔요")
    func nameWidth() {
        for (page, untagged) in [(402.0, 346.0), (375, 319), (440, 384), (0, 280)] as [(CGFloat, CGFloat)] {
            #expect(MealPlanView.nameWidth(hasTag: false, pageWidth: page) == untagged)
            #expect(MealPlanView.nameWidth(hasTag: true, pageWidth: page) == 280)
        }
        #expect(MealNameLines.lines(Self.long, width: 280).count == 2)
        // 넓어진 폭에 들어가는 이름은 한 줄이고, 목록 아래 빈 곳도 한 줄로 셈해요.
        let width = MealNameLines.width(Self.long)
        #expect(width > 280)
        #expect(MealNameLines.lines(Self.long, width: 384).count == (width <= 384 ? 1 : 2))
        #expect(MealPlanView.wrappedExtraHeight([(Self.long, width.rounded(.up))]) == 0)
    }

    private static let long = "소불고기 버섯 전골과 부드러운 계란찜 한 상 차림"

    #if DEBUG
    @Test("`-mealSeed wrap` 이름: 모두 30자 안, 줄바꿈 줄은 두 줄 그대로")
    func wrapSeedNames() {
        let rows = DebugLaunchOptions.sampleWrapRows
        #expect(rows.allSatisfy { $0.name.count <= MealPlanStore.maxNameLength })
        let lineCounts = rows.map { MealNameLines.lines($0.name).count }
        #expect(lineCounts == [1, 2, 1, 2, 2, 1, 1, 2])
    }
    #endif
}
