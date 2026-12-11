import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Fridge

/// 요리 카드 고르기 (명세 10-14 · 10-15, 3단계) — 섞기 · 돌아가기 · 넣기 · 50줄 상한.
@MainActor
@Suite("Dish picker")
struct DishPickerTests {
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        let container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    @Test("섞기: 30개 모두 한 번씩 · 씨앗이 같으면 같은 순서 · 다르면 다른 순서")
    func seededShuffle() {
        let a = DishPickerDeck(seed: 42)
        let b = DishPickerDeck(seed: 42)
        let c = DishPickerDeck(seed: 7)
        #expect(a.dishes.count == 30)
        #expect(Set(a.dishes.map(\.key)) == Set(DishCatalog.bundled.dishes.map(\.key)))
        #expect(a.dishes.map(\.key) == b.dishes.map(\.key))
        #expect(a.dishes.map(\.key) != c.dishes.map(\.key))
        #expect(a.dishes.map(\.key) != DishCatalog.bundled.dishes.map(\.key))
        #expect(a.index == 0)
    }

    @Test("넘기기: 끝 다음은 처음, 처음 이전은 끝 · 양옆 카드도 돌아요")
    func wrapsAround() {
        var deck = DishPickerDeck(seed: 1)
        let first = deck.dishes[0]
        let last = deck.dishes[29]
        #expect(deck.dish(at: -1) == last)
        #expect(deck.dish(at: 1) == deck.dishes[1])
        deck.move(by: -1)
        #expect(deck.current == last)
        #expect(deck.dish(at: 1) == first)
        deck.move(by: 1)
        #expect(deck.current == first)
        for _ in 0..<30 { deck.move(by: 1) }
        #expect(deck.current == first)
        #expect(DishPickerDeck.wrap(-31, count: 30) == 29)
    }

    @Test("빈 카탈로그: 카드 없음, 넘겨도 멈추지 않음")
    func emptyDeck() {
        var deck = DishPickerDeck(catalog: DishCatalog(dishes: []), seed: 1)
        #expect(deck.isEmpty)
        #expect(deck.current == nil)
        deck.move(by: 1)
        #expect(deck.index == 0)
    }

    @Test("넣기: 맨 아래 · 요일 없음 · 카탈로그 키 · 같은 요리 두 번 가능")
    func addDish() throws {
        _ = try store.add(name: "직접 쓴 요리", weekday: 3, at: now)
        let dish = DishCatalog.bundled.dishes[0]
        let first = try store.addDish(dish, at: now)
        let second = try store.addDish(dish, at: now.addingTimeInterval(1))
        let list = store.entries(inWeekOf: now)
        #expect(list.count == 3)
        #expect(list.last?.id == second.id)
        #expect(list[1].id == first.id)
        for entry in [first, second] {
            #expect(entry.name == dish.name)
            #expect(entry.weekday == nil)
            #expect(entry.dishKey == dish.key)
            #expect(entry.source == .catalog(dishKey: dish.key))
            #expect(!entry.isDone)
        }
        #expect(store.counter(inWeekOf: now) == .init(done: 0, total: 3))
    }

    @Test("카운터 링: 메인과 같은 이번 주 다 만든 ÷ 적은(빈 줄 뺌) · 넣으면 줄어요 · 0이면 숨김")
    func counterRing() throws {
        #expect(DishPickerView.ringFraction(store.counter(inWeekOf: now)) == 0)
        let first = try store.add(name: "김치찌개", at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))
        #expect(DishPickerView.ringFraction(store.counter(inWeekOf: now)) == 0)
        try store.setDone(first, true, at: now)
        #expect(DishPickerView.ringFraction(store.counter(inWeekOf: now)) == 1)
        _ = try store.addDish(DishCatalog.bundled.dishes[0], at: now.addingTimeInterval(2))
        #expect(DishPickerView.ringFraction(store.counter(inWeekOf: now)) == 0.5)
        _ = try store.addDish(DishCatalog.bundled.dishes[1], at: now.addingTimeInterval(3))
        #expect(DishPickerView.ringFraction(store.counter(inWeekOf: now)) == 1.0 / 3.0)
    }

    @Test("50줄 상한: 꽉 차면 pageFull, 줄은 더 안 생겨요")
    func capAt50() throws {
        for index in 0..<MealPlanStore.maxRowsPerWeek - 1 {
            _ = try store.add(name: "요리 \(index)", at: now.addingTimeInterval(Double(index)))
        }
        let dish = DishCatalog.bundled.dishes[1]
        _ = try store.addDish(dish, at: now.addingTimeInterval(100))
        #expect(store.entries(inWeekOf: now).count == 50)
        #expect(throws: MealPlanStore.MealPlanError.pageFull) {
            try store.addDish(dish, at: now.addingTimeInterval(101))
        }
        #expect(store.entries(inWeekOf: now).count == 50)
    }

    @Test("빠른 연속 누르기: 손 뗄 때마다 딱 한 번 넣기 — 판정은 상태 없이 같은 결과")
    func rapidTapsEachAddOnce() throws {
        // 누르기(작은 떨림 포함) · 끌어 내리기 = 넣기, 좌우 밀기 = 넘기기, 애매한 짧은 끌기 = 아무 일 없음.
        #expect(DishPickerGesture.outcome(translation: .zero) == .add)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 6, height: -8)) == .add)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 0, height: 81)) == .add)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: -61, height: 5)) == .next)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 61, height: 5)) == .previous)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 20, height: 30)) == .none)
        // 아주 빠른 누르기 6번(사이 기다림 없음) → 6줄, 겹치거나 빠지지 않아요.
        let dish = DishCatalog.bundled.dishes[0]
        var added = 0
        for _ in 0..<6 where DishPickerGesture.outcome(translation: .zero) == .add {
            _ = try store.addDish(dish, at: now)
            added += 1
        }
        #expect(added == 6)
        #expect(store.entries(inWeekOf: now).count == 6)
    }

    @Test("카드 색: 카탈로그 고정 색 → DS 색 (분홍 · 노랑 · 하늘)")
    func cardColor() {
        #expect(DishCatalog.CardColor.pink.dishCardColor == .pink)
        #expect(DishCatalog.CardColor.yellow.dishCardColor == .yellow)
        #expect(DishCatalog.CardColor.cyan.dishCardColor == .sky)
        // 그림이 없는 요리는 빈 자리 (에셋 없음).
        #expect(DishPickerView.illustration(for: DishCatalog.bundled.dishes[0]) == nil)
    }

    /// 디자인 QA: 오른쪽 모눈 종이는 화면 오른쪽 끝 기준 — 넓은 폰(430 · 440)에서도 오른쪽 틈이 없어요.
    @Test("Grid paper is anchored to the right edge", arguments: [
        (CGFloat(402), CGFloat(874)), (430, 932), (440, 956),
    ])
    func gridPaperAnchoredRight(width: CGFloat, height: CGFloat) {
        let paper = DishPickerDecor.gridPaperFrame(width: width, bottom: height)
        // 보이는 폭은 늘 260.12 — 402에서의 모습 그대로 오른쪽으로 옮겨져요.
        #expect(abs((width - paper.minX) - 260.123) < 0.01)
        // 그림 오른쪽 끝이 화면 밖 → 틈 없음.
        #expect(paper.maxX > width + 20)
        // 아래 끝 기준 위 끝 (874 화면에서 726.23).
        #expect(abs((height - paper.minY) - (874 - 726.23)) < 0.01)
        if width == 402 {
            // 402폭에서는 예전 자리(왼쪽 위 141.88, 726.23)와 같아요.
            #expect(abs(paper.minX - 141.88) < 0.01)
            #expect(abs(paper.minY - 726.23) < 0.01)
        }
    }
}
