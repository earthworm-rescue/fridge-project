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

    @Test("카드 색: 카탈로그 고정 색 → DS 색 (분홍 · 노랑 · 하늘)")
    func cardColor() {
        #expect(DishCatalog.CardColor.pink.dishCardColor == .pink)
        #expect(DishCatalog.CardColor.yellow.dishCardColor == .yellow)
        #expect(DishCatalog.CardColor.cyan.dishCardColor == .sky)
        // 그림이 없는 요리는 빈 자리 (에셋 없음).
        #expect(DishPickerView.illustration(for: DishCatalog.bundled.dishes[0]) == nil)
    }
}
