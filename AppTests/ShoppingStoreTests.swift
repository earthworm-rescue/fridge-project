import Foundation
import SwiftData
import Testing
@testable import Fridge

@MainActor
@Suite("Shopping data")
struct ShoppingStoreTests {
    @Test("일요일 자정을 넘겨도 보던 주에 넣어요: 새 줄 · 이어 쓰기 · 재료 보기 담기 · 실행취소. 내 주방에서 담는 건 지금 주예요")
    func pageWeekAfterMidnight() throws {
        let monday = MealWeek.start(of: Date(timeIntervalSince1970: 1_798_000_000), calendar: MealWeek.calendar())
        let page = monday.addingTimeInterval(-60), after = monday.addingTimeInterval(60)
        let container = Persistence.memoryContainer()
        let store = ShoppingStore(context: container.mainContext, page: page)
        let old = try store.add(name: "당근", at: page)
        let draft = try #require(try store.saveDraft(nil, name: "두", at: after))
        _ = try store.saveDraft(draft, name: "두부", at: after)
        _ = try store.add(name: "쪽파", after: old, at: after)
        #expect(try store.addIngredients(["milk"], at: after).insertedIDs.count == 1)
        let rows = store.items(inWeekOf: page)
        #expect(rows.prefix(3).map(\.name) == ["당근", "쪽파", "두부"] && rows.count == 4)
        #expect(Set(rows.map(\.weekStart)) == [MealWeek.start(of: page, calendar: MealWeek.calendar())])
        #expect(draft.addedAt == after) // 시각은 진짜 시각
        _ = try store.restore(store.delete(old), at: after)
        #expect(store.items(inWeekOf: page).count == 4 && store.items(inWeekOf: after).isEmpty)
        ShoppingStore(context: container.mainContext).insertFromKitchen(ingredientKey: nil, name: "참기름", at: after)
        #expect(store.items(inWeekOf: after).map(\.name) == ["참기름"])
    }

    let container: ModelContainer
    let context: ModelContext
    let store: ShoppingStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    /// 이번 주: 2026-12-14(월)–20(일). 지난주: 12-07–13.
    let now: Date
    let lastWeek: Date

    init() throws {
        container = Persistence.memoryContainer()
        context = ModelContext(container)
        try KitchenSeeder.seed(into: context)
        store = ShoppingStore(context: context, calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9))!
        lastWeek = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 9))!
    }

    @Test("적기: 이름 자르기 · 빈 줄 남김 · 주 키 · 맨 아래 / 바로 아래 자리")
    func addRules() throws {
        let a = try store.add(name: "  당근 ", at: now)
        let blank = try store.add(name: " ", at: now)
        let b = try store.add(name: "우유", after: a, at: now)
        #expect(a.name == "당근")
        #expect(blank.name == "")
        #expect(a.weekKey == MealWeek.key(for: now, calendar: calendar))
        #expect(store.items(inWeekOf: now).map(\.name) == ["당근", "우유", ""])
        #expect(b.order > a.order && b.order < blank.order)
        let long = try store.add(name: String(repeating: "가", count: 40), at: now)
        #expect(long.name.count == 30)
    }

    @Test("분류: 똑같은 이름만 · 고른 키 · 고쳐 쓰면 다시 찾음")
    func categoryResolution() throws {
        let flour = try store.add(name: "밀가루 (박력분)", at: now)
        #expect(flour.ingredientKey == "flour")
        let cherry = try store.add(name: "방울 토마토", at: now)
        #expect(ShoppingRules.space(of: cherry.ingredientKey) == .fridge)
        let unknown = try store.add(name: "토마토소스맛", at: now)
        #expect(unknown.ingredientKey == nil)
        // 양파: 냉장(앞쪽)이 먼저, 추천에서 실온을 고르면 실온
        let onion = try store.add(name: "양파", at: now)
        #expect(onion.ingredientKey == "onion")
        let bag = try store.add(name: "양파", pickedKey: "onion_bag", at: now)
        #expect(bag.ingredientKey == "onion_bag")
        try store.update(onion, name: "당근", at: now)
        #expect(onion.ingredientKey == "carrot")
        try store.update(onion, name: "당근즙", at: now)
        #expect(onion.ingredientKey == nil)
    }

    @Test("99개 상한: 이름 있는 줄만 세고, 빈 줄은 198줄까지")
    func limits() throws {
        for index in 0..<99 { try store.add(name: "재료\(index)", at: now) }
        #expect(ShoppingStore.isFull(store.items(inWeekOf: now)))
        #expect(throws: ShoppingStore.ShoppingError.pageFull) { try store.add(name: "하나 더", at: now) }
        let blank = try store.add(name: "", at: now)
        #expect(throws: ShoppingStore.ShoppingError.pageFull) { try store.update(blank, name: "채움", at: now) }
    }

    @Test("긋기: 넣은 줄 · 빈 줄은 안 바뀜, 선 모양 값")
    func bought() throws {
        let a = try store.add(name: "당근", at: now)
        let blank = try store.add(name: "", at: now)
        try store.setBought(a, true, at: now)
        try store.setBought(blank, true, at: now)
        #expect(a.isBought && a.strokeSeed != nil && a.boughtAt == now)
        #expect(!blank.isBought)
        a.storedAt = now
        try store.setBought(a, false, at: now)
        #expect(a.isBought)
    }

    @Test("지우기 · 되돌리기: 같은 id · 자리 · 상태")
    func deleteRestore() throws {
        let a = try store.add(name: "당근", at: now)
        try store.add(name: "우유", at: now)
        try store.setBought(a, true, at: now)
        let seed = a.strokeSeed
        let id = a.id
        let removed = try store.delete(a)
        #expect(store.items(inWeekOf: now).map(\.name) == ["우유"])
        let back = try store.restore(removed)
        #expect(back.id == id && back.isBought && back.strokeSeed == seed)
        #expect(store.items(inWeekOf: now).map(\.name) == ["당근", "우유"])
    }

    @Test("담기: 마지막 적힌 줄 아래 · 고른 순서 · Added = 안 그은 같은 재료")
    func addIngredients() throws {
        let a = try store.add(name: "당근", at: now)
        try store.add(name: "", at: now)
        let result = try store.addIngredients(["milk", "egg"], at: now)
        #expect(result.insertedIDs.count == 2 && result.skipped == 0)
        #expect(store.items(inWeekOf: now).map(\.name) == ["당근", "우유", "계란", ""])
        #expect(store.unboughtKeys(inWeekOf: now) == ["carrot", "milk", "egg"])
        try store.setBought(a, true, at: now)
        #expect(!store.unboughtKeys(inWeekOf: now).contains("carrot"))
    }

    @Test("담기: 99개가 차면 넘치는 만큼 못 넣음")
    func addIngredientsCap() throws {
        for index in 0..<98 { try store.add(name: "재료\(index)", at: now) }
        let result = try store.addIngredients(["milk", "egg", "tofu"], at: now)
        #expect(result.insertedIDs.count == 1 && result.skipped == 2)
    }

    @Test("다 썼어요 → 이번 주 안 그은 같은 재료가 있으면 그대로, 그었으면 새 줄 맨 아래")
    func fromKitchen() throws {
        let inventory = KitchenInventory(context: context)
        let milk = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.moveToShoppingList(milk, at: now)
        let milk2 = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.moveToShoppingList(milk2, at: now)
        #expect(store.items(inWeekOf: now).count == 1)
        try store.setBought(store.items(inWeekOf: now)[0], true, at: now)
        let milk3 = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.moveToShoppingList(milk3, at: now)
        #expect(store.items(inWeekOf: now).map(\.isBought) == [true, false])
    }

    @Test("정리: 그은 · 분류 있는 줄만 내 주방에, 있던 재료는 양 100, 양념은 그대로, 되돌리기")
    func tidy() throws {
        let inventory = KitchenInventory(context: context)
        let existing = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.setAmount(percent: 20, for: existing)
        let milk = try store.add(name: "우유", at: now)
        let carrot = try store.add(name: "당근", at: now)
        let unknown = try store.add(name: "무언가", at: now)
        let notBought = try store.add(name: "달걀", at: now)
        for item in [milk, carrot, unknown] { try store.setBought(item, true, at: now) }
        let counts = ShoppingStore.countRows(store.items(inWeekOf: now))
        #expect(ShoppingRules.tidyCount(counts) == 3) // 분류가 없어도 세요 (결정 2026-12-27)

        let result = try store.tidy(at: now)
        #expect(result.count == 2)
        #expect(existing.amountPercent == 100)
        #expect(inventory.contains(ingredientKey: "carrot", in: .fridge))
        #expect(milk.isStored && carrot.isStored && !unknown.isStored && !notBought.isStored)
        #expect(ShoppingRules.tidyCount(ShoppingStore.countRows(store.items(inWeekOf: now))) == 1)

        try store.undoTidy(result, at: now)
        #expect(existing.amountPercent == 20)
        #expect(!inventory.contains(ingredientKey: "carrot", in: .fridge))
        #expect(!milk.isStored && !carrot.isStored)
    }

    @Test("정리: 양념은 양을 안 바꿈")
    func tidySeasoning() throws {
        let inventory = KitchenInventory(context: context)
        let sauce = try #require(try inventory.add(ingredientKey: "oyster_sauce", to: .seasoning))
        let row = try store.add(name: "굴소스", at: now)
        try store.setBought(row, true, at: now)
        let result = try store.tidy(at: now)
        #expect(result.count == 1)
        #expect(sauce.amountPercent == nil)
        #expect(row.isStored)
    }

    @Test("지난주 가져오기: 안 그은 줄 + 그었지만 안 넣은 줄, 빈 장일 때만")
    func importLastWeek() throws {
        let a = try store.add(name: "당근", at: lastWeek)
        let b = try store.add(name: "우유", at: lastWeek)
        let c = try store.add(name: "달걀", at: lastWeek)
        try store.add(name: "", at: lastWeek)
        try store.setBought(b, true, at: lastWeek)
        try store.setBought(c, true, at: lastWeek)
        c.storedAt = lastWeek
        #expect(store.pendingLastWeekItems(now: now).map(\.id) == [a.id, b.id])
        #expect(store.canImportLastWeek(now: now))
        let inserted = try store.importLastWeek(now: now)
        #expect(inserted.map(\.name) == ["당근", "우유"])
        #expect(inserted[1].isBought && inserted[1].strokeSeed == b.strokeSeed && !inserted[1].isStored)
        #expect(!store.canImportLastWeek(now: now))
        #expect(store.pendingLastWeekItems(now: now).isEmpty)
    }

    @Test("옛 기록: 주 키가 빈 줄은 담은 날의 주로")
    func migrateLegacy() throws {
        context.insert(ShoppingItem(ingredientKey: "milk", name: "우유", addedAt: lastWeek))
        context.insert(ShoppingItem(ingredientKey: "egg", name: "달걀", addedAt: now))
        try context.save()
        store.migrateLegacy()
        #expect(store.items(inWeekOf: lastWeek).map(\.name) == ["우유"])
        #expect(store.items(inWeekOf: now).map(\.name) == ["달걀"])
    }

    @Test("빈 줄 정리: 키보드를 닫을 때 그 주 빈 줄만 지워요 (결정 2026-12-14) — 이름 있는 줄 · 순서 · 다른 주는 그대로")
    func clearBlankRows() throws {
        let a = try store.add(name: "당근", at: now)
        _ = try store.add(name: "", after: a, at: now)
        let b = try store.add(name: "우유", at: now)
        try store.update(b, name: "", at: now) // 글자를 다 지운 줄
        _ = try store.add(name: "달걀", at: now)
        _ = try store.add(name: "", at: lastWeek)
        #expect(try store.clearBlankRows(inWeekOf: now) == 2)
        #expect(store.items(inWeekOf: now).map(\.name) == ["당근", "달걀"])
        #expect(store.items(inWeekOf: lastWeek).map(\.name) == [""])
        #expect(try store.clearBlankRows(inWeekOf: now) == 0)
        // 빈 줄은 세지 않으니 99개 상한 · 정리 수는 그대로예요.
        #expect(ShoppingStore.itemCount(store.items(inWeekOf: now)) == 2)
    }
}
