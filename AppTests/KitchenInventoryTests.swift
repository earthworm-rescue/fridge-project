import Foundation
import SwiftData
import Testing
@testable import Fridge

@MainActor
@Suite("Kitchen data model")
struct KitchenInventoryTests {
    let container: ModelContainer
    let context: ModelContext
    let inventory: KitchenInventory

    init() throws {
        container = Persistence.memoryContainer()
        context = ModelContext(container)
        try KitchenSeeder.seed(into: context)
        inventory = KitchenInventory(context: context)
    }

    @Test("시드: 공간 4 · 칸 19, 칸은 자기 공간에 매달려 있어요")
    func seedCounts() throws {
        let spaces = try context.fetch(FetchDescriptor<KitchenSpace>())
        let compartments = try context.fetch(FetchDescriptor<KitchenCompartment>())
        #expect(spaces.count == 4)
        #expect(compartments.count == 19)
        #expect(IngredientCatalog.bundled.ingredients.count == 232)
        for compartment in compartments {
            #expect(compartment.space?.key == compartment.spaceKey)
        }
        #expect(inventory.compartments(in: .fridge).map(\.key)
                == ["dairyEgg", "drinks", "meatFish", "vegetablesFruit", "others"])
        #expect(inventory.compartments(in: .fridge).first?.displayName == "유제품·계란")
    }

    @Test("시드를 여러 번 해도 늘어나지 않아요")
    func seedIsIdempotent() throws {
        try KitchenSeeder.seed(into: context)
        try KitchenSeeder.seed(into: context)
        #expect(try context.fetchCount(FetchDescriptor<KitchenSpace>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<KitchenCompartment>()) == 19)
    }

    @Test("동기화로 생긴 중복 공간·칸·재료는 하나만 남아요 (바꾼 이름 · 먼저 넣은 재료 우선)")
    func syncDuplicatesAreMerged() throws {
        // 다른 기기가 따로 시드한 것처럼 한 벌 더 넣어요.
        let other = ModelContext(container)
        let renamed = KitchenCompartment(spaceKey: "fridge", key: "dairyEgg", displayName: "우유 칸", sortIndex: 0)
        other.insert(renamed)
        other.insert(KitchenSpace(key: "fridge", displayName: "냉장", sortIndex: 0))
        let early = OwnedItem(ingredientKey: "milk", spaceKey: "fridge", compartmentKey: "dairyEgg",
                              amount: .low, addedAt: Date(timeIntervalSince1970: 100))
        let late = OwnedItem(ingredientKey: "milk", spaceKey: "fridge", compartmentKey: "dairyEgg",
                             amount: .plenty, addedAt: Date(timeIntervalSince1970: 200))
        other.insert(early)
        other.insert(late)
        try other.save()

        try KitchenSeeder.removeDuplicates(in: context)
        try KitchenSeeder.seed(into: context)

        #expect(try context.fetchCount(FetchDescriptor<KitchenSpace>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<KitchenCompartment>()) == 19)
        #expect(inventory.compartments(in: .fridge).first?.displayName == "우유 칸")
        let milks = inventory.items(in: .fridge).filter { $0.ingredientKey == "milk" }
        #expect(milks.count == 1)
        #expect(milks.first?.amountLevel == .low)
    }

    @Test("공간 표시 이름: 양념 공간은 '양념', 키는 seasoning 그대로")
    func seasoningDisplayName() throws {
        #expect(SpaceKey.seasoning.rawValue == "seasoning")
        #expect(SpaceKey.seasoning.defaultName == "양념")
        let spaces = try context.fetch(FetchDescriptor<KitchenSpace>())
        #expect(spaces.first { $0.key == "seasoning" }?.displayName == "양념")
        #expect(SpaceKey.allCases.map(\.defaultName) == ["냉장", "냉동", "실온", "양념"])
    }

    @Test("예전 기본 이름 '조미료'로 저장된 공간은 다음 시드에서 '양념'으로 바뀌어요")
    func retiredSeasoningNameIsMigrated() throws {
        let seasoning = try #require(try context.fetch(FetchDescriptor<KitchenSpace>()).first { $0.key == "seasoning" })
        seasoning.displayName = "조미료"  // 이름을 바꾸기 전 버전이 저장한 값
        try context.save()

        try KitchenSeeder.seed(into: context)
        #expect(seasoning.displayName == "양념")
        #expect(try context.fetchCount(FetchDescriptor<KitchenSpace>()) == 4)
    }

    @Test("유저가 바꾼 공간 이름은 그대로, 동기화로 온 옛 이름 '조미료' 중복은 정리되고 '양념'이 돼요")
    func retiredNameAndCustomNames() throws {
        let fridge = try #require(try context.fetch(FetchDescriptor<KitchenSpace>()).first { $0.key == "fridge" })
        fridge.displayName = "우리 냉장고"
        try context.save()
        try KitchenSeeder.seed(into: context)
        #expect(fridge.displayName == "우리 냉장고")

        // 예전 버전 기기가 따로 시드한 '조미료' 공간이 동기화로 들어온 상황
        let other = ModelContext(container)
        other.insert(KitchenSpace(key: "seasoning", displayName: "조미료", sortIndex: 3))
        try other.save()

        try KitchenSeeder.removeDuplicates(in: context)
        let seasonings = try context.fetch(FetchDescriptor<KitchenSpace>()).filter { $0.key == "seasoning" }
        #expect(seasonings.count == 1)
        #expect(seasonings.first?.displayName == "양념")
        #expect(KitchenSeeder.isDefaultSpaceName("조미료", key: "seasoning"))
        #expect(!KitchenSeeder.isDefaultSpaceName("우리 냉장고", key: "fridge"))
    }

    @Test("냉장 소고기와 냉동 소고기는 따로 기록되고 양도 따로예요")
    func perSpaceItemsAreSeparate() throws {
        let fridgeBeef = try #require(try inventory.add(ingredientKey: "beef", to: .fridge))
        let freezerBeef = try #require(try inventory.add(ingredientKey: "beef", to: .freezer))
        #expect(fridgeBeef.id != freezerBeef.id)
        #expect(freezerBeef.compartmentKey == "meatFish")
        #expect(try context.fetchCount(FetchDescriptor<OwnedItem>()) == 2)

        try inventory.setAmount(.plenty, for: fridgeBeef)
        #expect(fridgeBeef.amountLevel == .plenty)
        #expect(freezerBeef.amountLevel == .normal)
    }

    @Test("같은 공간에 같은 재료는 한 번만 들어가요")
    func noDuplicateInSameSpace() throws {
        #expect(try inventory.add(ingredientKey: "milk", to: .fridge) != nil)
        #expect(try inventory.add(ingredientKey: "milk", to: .fridge) == nil)
        #expect(inventory.items(in: .fridge).count == 1)
    }

    @Test("새 재료는 기본 양 보통, 양념 공간 재료는 양이 항상 비어 있어요")
    func seasoningHasNoAmount() throws {
        let catalog = IngredientCatalog.bundled
        let seasoningKey = try #require(catalog.ingredients.first { $0.space == "seasoning" }?.key)
        let item = try #require(try inventory.add(ingredientKey: seasoningKey, to: .seasoning))
        #expect(item.amount == nil)
        try inventory.setAmount(.plenty, for: item)
        #expect(item.amount == nil)
        #expect(item.accessibilityText == item.displayName)

        let milk = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        #expect(milk.amountLevel == .normal)
        #expect(milk.accessibilityText == "우유, 보통")
    }

    @Test("칸 자동 배정: 같은 키의 칸이 있으면 그 칸, 없으면 nil (첫 칸으로 넣지 않아요)")
    func autoAssignment() throws {
        #expect(inventory.autoCompartmentKey(for: "frozen_strawberry", in: .fridge) == "vegetablesFruit")
        #expect(inventory.autoCompartmentKey(for: "milk", in: .fridge) == "dairyEgg")
        #expect(inventory.autoCompartmentKey(for: "milk", in: .pantry) == nil)
        #expect(throws: KitchenInventory.InventoryError.self) {
            try inventory.add(ingredientKey: "milk", to: .pantry)
        }
    }

    @Test("재료 추가는 집 공간 · 칸으로: 실온에서 고른 우유 → 냉장 dairyEgg (결정 2026-12-07 A)")
    func addToHomeSpace() throws {
        let milk = try #require(try inventory.addToHome(ingredientKey: "milk"))
        #expect(milk.spaceKey == "fridge")
        #expect(milk.compartmentKey == "dairyEgg")
        #expect(inventory.items(in: .pantry).isEmpty)
        let strawberry = try #require(try inventory.addToHome(ingredientKey: "frozen_strawberry"))
        #expect(strawberry.spaceKey == "freezer") // 냉장 채소·과일이 아니라 자기 공간
        #expect(throws: KitchenInventory.InventoryError.self) {
            try inventory.addToHome(ingredientKey: "no_such_ingredient")
        }
    }

    @Test("모든 재료의 집 공간 · 칸이 카탈로그와 같고 그 공간에 있는 칸이에요")
    func everyIngredientHasAHome() {
        let catalog = IngredientCatalog.bundled
        for ingredient in catalog.ingredients {
            let home = inventory.home(of: ingredient.key)
            #expect(home?.space.rawValue == ingredient.space, "\(ingredient.key)")
            #expect(home?.compartment == ingredient.compartment, "\(ingredient.key)")
            #expect(inventory.autoCompartmentKey(for: ingredient.key, in: home!.space) == ingredient.compartment)
        }
    }

    @Test("이미 추가함은 집 공간 기준: 집에 있으면 다시 넣지 않고, 다른 공간에만 있으면 아직 아님")
    func alreadyAddedUsesHomeSpace() throws {
        #expect(!inventory.isInHome(ingredientKey: "milk"))
        // 다른 공간(실온)에 직접 둔 우유는 '집에 있음'이 아니에요.
        try inventory.add(ingredientKey: "milk", to: .pantry, compartmentKey: "snacksTea")
        #expect(!inventory.isInHome(ingredientKey: "milk"))
        try inventory.addToHome(ingredientKey: "milk")
        #expect(inventory.isInHome(ingredientKey: "milk"))
        #expect(try inventory.addToHome(ingredientKey: "milk") == nil) // 중복 없음
        #expect(inventory.items(in: .fridge).filter { $0.ingredientKey == "milk" }.count == 1)
    }

    @Test("칸 옮기기는 같은 공간 안에서만, addedAt은 그대로")
    func moveWithinSpace() throws {
        let added = Date(timeIntervalSince1970: 1_000)
        let item = try #require(try inventory.add(ingredientKey: "milk", to: .fridge, at: added))
        try inventory.move(item, to: "others")
        #expect(item.compartmentKey == "others")
        #expect(item.addedAt == added)
        #expect(item.spaceKey == "fridge")

        #expect(throws: KitchenInventory.InventoryError.self) {
            try inventory.move(item, to: "snacksIce") // 냉동 칸
        }
        #expect(item.compartmentKey == "others")
    }

    @Test("삭제 후 실행취소하면 같은 칸 · 같은 양 · 같은 순서로 돌아와요")
    func deleteAndUndo() throws {
        let added = Date(timeIntervalSince1970: 5_000)
        let item = try #require(try inventory.add(ingredientKey: "egg", to: .fridge, at: added))
        try inventory.setAmount(.low, for: item)
        try inventory.move(item, to: "others")

        let removed = try inventory.remove(item)
        #expect(inventory.items(in: .fridge).isEmpty)

        let restored = try #require(try inventory.restore(removed))
        #expect(restored.ingredientKey == "egg")
        #expect(restored.compartmentKey == "others")
        #expect(restored.amountLevel == .low)
        #expect(restored.addedAt == added)
        #expect(inventory.items(in: .fridge).count == 1)
    }
}

@MainActor
@Suite("Used up → shopping list")
struct ShoppingListTests {
    let context: ModelContext
    let inventory: KitchenInventory

    init() throws {
        context = ModelContext(Persistence.memoryContainer())
        try KitchenSeeder.seed(into: context)
        inventory = KitchenInventory(context: context)
    }

    @Test("장보기 목록에 추가하고 삭제: 장보기 1개, 재료는 사라져요")
    func addToShoppingAndDelete() throws {
        let milk = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.moveToShoppingList(milk)
        #expect(inventory.items(in: .fridge).isEmpty)
        let list = inventory.shoppingItems()
        #expect(list.count == 1)
        #expect(list.first?.ingredientKey == "milk")
        #expect(list.first?.name == "우유")
    }

    @Test("같은 재료를 두 번 다 써도 장보기는 1개")
    func sameIngredientTwiceKeepsOne() throws {
        let first = try #require(try inventory.add(ingredientKey: "beef", to: .fridge))
        try inventory.moveToShoppingList(first)
        let second = try #require(try inventory.add(ingredientKey: "beef", to: .freezer))
        try inventory.moveToShoppingList(second)
        #expect(inventory.shoppingItems().count == 1)
        #expect(try context.fetchCount(FetchDescriptor<OwnedItem>()) == 0)
    }

    @Test("재료만 삭제하면 장보기 목록은 그대로")
    func deleteOnlyLeavesShoppingList() throws {
        let egg = try #require(try inventory.add(ingredientKey: "egg", to: .fridge))
        try inventory.moveToShoppingList(egg)
        let tofu = try #require(try inventory.add(ingredientKey: "tofu", to: .fridge))
        try inventory.remove(tofu)
        #expect(inventory.items(in: .fridge).isEmpty)
        #expect(inventory.shoppingItems().map(\.ingredientKey) == ["egg"])
    }
}
