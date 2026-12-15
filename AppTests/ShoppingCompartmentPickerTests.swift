import Foundation
import SwiftData
import Testing
import DesignSystem
@testable import Fridge

/// 장보기 앱에 없는 재료 `칸 고르기` (결정 2026-12-14 · 12-15) — 데이터 · 정리 · 되돌리기 · 가져오기 · 내 주방에서 돌아오기.
@MainActor
@Suite("Shopping compartment picker")
struct ShoppingCompartmentPickerTests {
    let container: ModelContainer
    let context: ModelContext
    let store: ShoppingStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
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

    private var inventory: KitchenInventory { KitchenInventory(context: context) }

    @Test("고를 수 있는 줄: 이름 있고 · 앱에 없고 · 안 넣은 줄만")
    func canPick() throws {
        let custom = try store.add(name: "곤드레나물", at: now)
        let known = try store.add(name: "오렌지주스", at: now)
        let blank = try store.add(name: "", at: now)
        #expect(ShoppingStore.canPickCompartment(custom))
        #expect(!ShoppingStore.canPickCompartment(known))
        #expect(!ShoppingStore.canPickCompartment(blank))
        custom.storedAt = now
        #expect(!ShoppingStore.canPickCompartment(custom))
    }

    @Test("고르면 공간 · 칸 저장 → 분류(공간) · 정리 수에 들어가요, 카탈로그에 없는 칸은 무시")
    func setAndCount() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        #expect(ShoppingStore.space(of: item) == nil)
        try store.setCustomCompartment(item, space: .freezer, compartment: "nope", at: now)
        #expect(item.customSpaceKey == nil)
        try store.setCustomCompartment(item, space: .freezer, compartment: "snacksIce", at: now)
        #expect(ShoppingStore.space(of: item) == .freezer)
        #expect(item.customCompartmentKey == "snacksIce")
        try store.setBought(item, true, at: now)
        #expect(ShoppingRules.tidyCount(ShoppingStore.countRows(store.items(inWeekOf: now))) == 1)
    }

    @Test("분류별 정렬도 고른 공간을 따라요")
    func sortFollowsCustomSpace() throws {
        let custom = try store.add(name: "곤드레나물", at: now)
        let pantry = try store.add(name: "밀가루", at: now)
        try store.setCustomCompartment(custom, space: .freezer, compartment: "snacksIce", at: now)
        let keys = store.items(inWeekOf: now).map {
            ShoppingRules.SortKey(id: $0.id, order: $0.order, space: ShoppingStore.space(of: $0), isBlank: $0.name.isEmpty)
        }
        #expect(ShoppingRules.displayOrder(keys, by: .category) == [custom.id, pantry.id])
    }

    @Test("앱 재료 이름으로 고치면 고른 칸을 지워요, 다른 모르는 이름이면 남겨요")
    func renameClears() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        try store.setCustomCompartment(item, space: .freezer, compartment: "snacksIce", at: now)
        try store.update(item, name: "곤드레 나물밥", at: now)
        #expect(item.customCompartmentKey == "snacksIce")
        try store.update(item, name: "당근", at: now)
        #expect(item.ingredientKey == "carrot")
        #expect(item.customSpaceKey == nil && item.customCompartmentKey == nil)
        #expect(ShoppingStore.space(of: item) == .fridge)
    }

    @Test("정리: 고른 칸에 이름으로 넣어요 (양 100, 양념은 nil) · 되돌리면 지워요")
    func tidyCreatesCustom() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        let sauce = try store.add(name: "할머니 쌈장", at: now)
        try store.setCustomCompartment(item, space: .freezer, compartment: "snacksIce", at: now)
        try store.setCustomCompartment(sauce, space: .seasoning, compartment: "pastesSauces", at: now)
        try store.setBought(item, true, at: now)
        try store.setBought(sauce, true, at: now)
        let result = try store.tidy(at: now)
        #expect(result.count == 2)
        let owned = try #require(inventory.customItem(named: "곤드레나물", in: .freezer))
        #expect(owned.compartmentKey == "snacksIce" && owned.ingredientKey == nil)
        #expect(owned.amountPercent == Amount.defaultPercent)
        #expect(owned.displayName == "곤드레나물")
        #expect(inventory.customItem(named: "할머니 쌈장", in: .seasoning)?.amountPercent == nil)
        #expect(item.isStored)
        try store.undoTidy(result, at: now)
        #expect(inventory.customItem(named: "곤드레나물", in: .freezer) == nil)
        #expect(!item.isStored)
    }

    @Test("정리: 같은 공간에 같은 이름이 있으면 양만 채우고, 되돌리면 전 양으로")
    func tidyFillsExisting() throws {
        let existing = try #require(try inventory.addCustom(name: "곤드레나물", space: .freezer, compartment: "riceBread", at: now))
        existing.setAmountPercent(20)
        let item = try store.add(name: "곤드레나물", at: now)
        try store.setCustomCompartment(item, space: .freezer, compartment: "snacksIce", at: now)
        try store.setBought(item, true, at: now)
        let result = try store.tidy(at: now)
        #expect(inventory.items(in: .freezer).filter { $0.customName == "곤드레나물" }.count == 1)
        #expect(existing.amountPercent == 100)
        #expect(existing.compartmentKey == "riceBread")
        try store.undoTidy(result, at: now)
        #expect(existing.amountPercent == 20)
    }

    @Test("정리: 칸을 안 고른 앱에 없는 줄은 그대로 빠져요")
    func tidySkipsUnpicked() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        try store.setBought(item, true, at: now)
        #expect(try store.tidy(at: now).count == 0)
        #expect(!item.isStored)
    }

    @Test("지우기 · 실행취소, 지난주 가져오기는 고른 칸도 같이")
    func deleteRestoreImport() throws {
        let item = try store.add(name: "곤드레나물", at: lastWeek)
        try store.setCustomCompartment(item, space: .pantry, compartment: "driedSeafood", at: lastWeek)
        let removed = try store.delete(item)
        let restored = try store.restore(removed, at: lastWeek)
        #expect(restored.customSpaceKey == "pantry" && restored.customCompartmentKey == "driedSeafood")
        let imported = try store.importLastWeek(now: now)
        #expect(imported.first?.customSpaceKey == "pantry")
        #expect(imported.first?.customCompartmentKey == "driedSeafood")
    }

    @Test("내 주방 `장보기로 옮기기`: 앱에 없는 재료는 놓여 있던 칸을 줄에 남겨요")
    func moveBackFromKitchen() throws {
        let owned = try #require(try inventory.addCustom(name: "곤드레나물", space: .freezer, compartment: "snacksIce", at: now))
        try inventory.moveToShoppingList(owned, at: now)
        let row = try #require(store.items(inWeekOf: now).first)
        #expect(row.name == "곤드레나물" && row.ingredientKey == nil)
        #expect(row.customSpace == .freezer && row.customCompartmentKey == "snacksIce")
    }

    @Test("시트 처음 값: 고른 적 없으면 nil, 골랐으면 그 칸 (현재칸)")
    func pickerCurrent() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        #expect(ShoppingView.pickerCurrent(item) == nil)
        try store.setCustomCompartment(item, space: .freezer, compartment: "snacksIce", at: now)
        #expect(ShoppingView.pickerCurrent(item) == .init(group: "freezer", option: "snacksIce"))
    }

    @Test("다시 열기: 지금 칸은 현재칸 + 회색(Disabled), 고르지 않은 채 시작 · 버튼 꺼짐 → 다른 칸을 고르면 켜짐 (Figma 1116:36922)")
    func reopenStartsDisabled() throws {
        let current = CompartmentPickerState.Choice(group: "freezer", option: "snacksIce")
        var state = CompartmentPickerState(current: current, disabled: ShoppingView.pickerDisabled(current))
        #expect(state.isExpanded("freezer") && state.isCurrent(current))
        #expect(state.radio(for: current) == .disabled)
        #expect(state.selection == nil && !state.canConfirm)
        let again = state.select(current)
        #expect(!again && !state.canConfirm)
        state.select(.init(group: "freezer", option: "riceBread"))
        #expect(state.canConfirm)
        #expect(ShoppingView.pickerDisabled(nil).isEmpty)
    }

    @Test("칸 이름은 쉼표 뒤 띄어쓰기 (결정 2026-12-15)")
    func commaNames() {
        let names = IngredientCatalog.bundled.spaces.flatMap(\.compartments).map(\.name)
        #expect(names.contains("간식, 얼음") && names.contains("밥, 면, 빵") && names.contains("유제품, 계란"))
        #expect(!names.contains { $0.contains("·") })
        #expect(!names.contains { $0.contains(",") && !$0.contains(", ") })
    }

    @Test("칸 상세 제목만 쉼표 뒤 붙여쓰기, 나머지는 원래 이름(띄어쓰기) 그대로 (결정 2026-12-15)")
    func compactTitleOnlyInDetail() {
        #expect(CompartmentName.compact("유제품, 계란") == "유제품,계란")
        #expect(CompartmentName.compact("밥, 면, 빵") == "밥,면,빵")
        #expect(CompartmentName.compact("음료") == "음료")
        #expect(inventory.compartments(in: .freezer).map(\.displayName).contains("밥, 면, 빵"))
    }

    @Test("저장된 예전 기본 칸 이름(가운뎃점 · 붙인 쉼표)은 켤 때 쉼표+띄어쓰기로, 유저가 바꾼 이름은 그대로")
    func migrateStoredCompartmentNames() throws {
        let compartments = try context.fetch(FetchDescriptor<KitchenCompartment>())
        let dairy = try #require(compartments.first { $0.spaceKey == "fridge" && $0.key == "dairyEgg" })
        let rice = try #require(compartments.first { $0.spaceKey == "freezer" && $0.key == "riceBread" })
        let snacks = try #require(compartments.first { $0.spaceKey == "freezer" && $0.key == "snacksIce" })
        dairy.displayName = "유제품·계란"
        snacks.displayName = "간식,얼음"
        rice.displayName = "우리집 밥칸"
        try KitchenSeeder.seed(into: context)
        #expect(dairy.displayName == "유제품, 계란")
        #expect(snacks.displayName == "간식, 얼음")
        #expect(rice.displayName == "우리집 밥칸")
    }

    @Test("VoiceOver 분류 동작 이름")
    func voiceOverNames() {
        #expect(ShoppingView.pickerActionName(category: nil) == "분류 고르기")
        #expect(ShoppingView.pickerActionName(category: "냉장") == "냉장, 분류 바꾸기")
    }
}
