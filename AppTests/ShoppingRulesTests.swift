import Foundation
import Testing
@testable import Fridge

@Suite("Shopping rules")
struct ShoppingRulesTests {
    let catalog = IngredientCatalog.bundled

    @Test("똑같은 이름: 공백 · 끝 괄호를 빼고 같을 때만")
    func exactMatch() {
        #expect(ShoppingRules.exactMatch("밀가루 (박력분)", in: catalog)?.key == "flour")
        #expect(ShoppingRules.exactMatch("방울 토마토", in: catalog)?.key == "cherry_tomato")
        #expect(ShoppingRules.exactMatch("토마토", in: catalog)?.key == "tomato")
        #expect(ShoppingRules.exactMatch("토마", in: catalog) == nil)
        #expect(ShoppingRules.exactMatch("양파", in: catalog)?.key == "onion") // 냉장 먼저
        #expect(ShoppingRules.exactMatch("   ", in: catalog) == nil)
        #expect(ShoppingRules.strippingTrailingParentheses("우유(1L) 두 개") == "우유(1L) 두 개")
    }

    @Test("추천: 앞부분 같은 것 먼저 → 들어 있는 것, 최대 5개, 한 글자부터")
    func suggestions() {
        let tomato = ShoppingRules.suggestions(for: "토마토", in: catalog)
        #expect(tomato.first?.key == "tomato")
        #expect(tomato.count <= 5)
        let prefixCount = tomato.prefix { $0.name.hasPrefix("토마토") }.count
        #expect(tomato.dropFirst(prefixCount).allSatisfy { !$0.name.hasPrefix("토마토") && $0.name.contains("토마토") })
        #expect(ShoppingRules.suggestions(for: "양", in: catalog).count == 5)
        #expect(ShoppingRules.suggestions(for: "", in: catalog).isEmpty)
        #expect(ShoppingRules.suggestions(for: "없는재료이름", in: catalog).isEmpty)
        let onions = ShoppingRules.suggestions(for: "양파", in: catalog).map(\.key)
        #expect(Array(onions.prefix(2)) == ["onion", "onion_bag"])
    }

    @Test("분류별 정렬: 냉장 · 냉동 · 실온 · 양념 → 분류 없음 → 빈 줄, 같은 무리는 적은 순서")
    func categorySort() {
        let ids = (0..<6).map { _ in UUID() }
        let rows: [ShoppingRules.SortKey] = [
            .init(id: ids[0], order: 0, space: .seasoning, isBlank: false),
            .init(id: ids[1], order: 1, space: nil, isBlank: true),
            .init(id: ids[2], order: 2, space: .fridge, isBlank: false),
            .init(id: ids[3], order: 3, space: nil, isBlank: false),
            .init(id: ids[4], order: 4, space: .freezer, isBlank: false),
            .init(id: ids[5], order: 5, space: .fridge, isBlank: false),
        ]
        #expect(ShoppingRules.displayOrder(rows, by: .written) == ids)
        #expect(ShoppingRules.displayOrder(rows, by: .category) == [ids[2], ids[5], ids[4], ids[0], ids[3], ids[1]])
        #expect(ShoppingRules.SortOrder.written.toggled == .category)
    }

    @Test("수량 줄 · 정리 수")
    func counts() {
        let rows: [ShoppingRules.CountRow] = [
            .init(isNamed: true, isBought: true, isStored: true, hasCategory: true),
            .init(isNamed: true, isBought: true, isStored: false, hasCategory: true),
            .init(isNamed: true, isBought: true, isStored: false, hasCategory: false),
            .init(isNamed: true, isBought: false, isStored: false, hasCategory: true),
            .init(isNamed: false, isBought: false, isStored: false, hasCategory: false),
        ]
        let qty = ShoppingRules.quantity(rows)
        #expect(qty.need == 4 && qty.buy == 3)
        #expect(ShoppingRules.tidyCount(rows) == 1)
    }

    @Test("아스키 그림: 주마다 다음 그림, 같은 주엔 같은 그림, 5주에 한 바퀴")
    func asciiArt() {
        let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let next = calendar.date(byAdding: .day, value: 7, to: monday)!
        let a = ShoppingRules.asciiArtIndex(weekStart: monday, count: 5, calendar: calendar)
        let b = ShoppingRules.asciiArtIndex(weekStart: next, count: 5, calendar: calendar)
        #expect(b == (a + 1) % 5)
        let later = calendar.date(byAdding: .day, value: 35, to: monday)!
        #expect(ShoppingRules.asciiArtIndex(weekStart: later, count: 5, calendar: calendar) == a)
        let early = calendar.date(from: DateComponents(year: 2025, month: 6, day: 2))!
        #expect((0..<5).contains(ShoppingRules.asciiArtIndex(weekStart: early, count: 5, calendar: calendar)))
    }
}
