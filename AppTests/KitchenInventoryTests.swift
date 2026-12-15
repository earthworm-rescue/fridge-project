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
        #expect(inventory.compartments(in: .fridge).first?.displayName == "유제품, 계란")
    }

    @Test("시드를 여러 번 해도 늘어나지 않아요")
    func seedIsIdempotent() throws {
        try KitchenSeeder.seed(into: context)
        try KitchenSeeder.seed(into: context)
        #expect(try context.fetchCount(FetchDescriptor<KitchenSpace>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<KitchenCompartment>()) == 19)
    }

    @Test("동기화 중복 칸: 예전 기본 이름(가운뎃점 · 붙인 쉼표)은 기본값으로 쳐서 지우고, 남은 칸은 쉼표+띄어쓰기 이름")
    func syncDuplicatesWithRetiredCompartmentNames() throws {
        let other = ModelContext(container)
        other.insert(KitchenCompartment(spaceKey: "fridge", key: "dairyEgg", displayName: "유제품·계란", sortIndex: 0))
        other.insert(KitchenCompartment(spaceKey: "freezer", key: "snacksIce", displayName: "간식,얼음", sortIndex: 0))
        other.insert(KitchenCompartment(spaceKey: "freezer", key: "riceBread", displayName: "우리 밥칸", sortIndex: 1))
        try other.save()

        try KitchenSeeder.removeDuplicates(in: context)
        try KitchenSeeder.seed(into: context)

        #expect(try context.fetchCount(FetchDescriptor<KitchenCompartment>()) == 19)
        #expect(inventory.compartments(in: .fridge).first?.displayName == "유제품, 계란")
        let freezer = inventory.compartments(in: .freezer).map(\.displayName)
        #expect(freezer.contains("간식, 얼음") && freezer.contains("우리 밥칸"))
        #expect(!freezer.contains("밥, 면, 빵"))
    }

    @Test("동기화로 생긴 중복 공간·칸·재료는 하나만 남아요 (바꾼 이름 · 먼저 넣은 재료 우선)")
    func syncDuplicatesAreMerged() throws {
        // 다른 기기가 따로 시드한 것처럼 한 벌 더 넣어요.
        let other = ModelContext(container)
        let renamed = KitchenCompartment(spaceKey: "fridge", key: "dairyEgg", displayName: "우유 칸", sortIndex: 0)
        other.insert(renamed)
        other.insert(KitchenSpace(key: "fridge", displayName: "냉장", sortIndex: 0))
        let early = OwnedItem(ingredientKey: "milk", spaceKey: "fridge", compartmentKey: "dairyEgg",
                              amountPercent: 20, addedAt: Date(timeIntervalSince1970: 100))
        let late = OwnedItem(ingredientKey: "milk", spaceKey: "fridge", compartmentKey: "dairyEgg",
                             amountPercent: 85, addedAt: Date(timeIntervalSince1970: 200))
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

        try inventory.setAmount(percent: 90, for: fridgeBeef)
        #expect(fridgeBeef.amountPercent == 90)
        #expect(fridgeBeef.amountLevel == .plenty)
        #expect(freezerBeef.amountPercent == 100)
        #expect(freezerBeef.amountLevel == .plenty)
    }

    @Test("같은 공간에 같은 재료는 한 번만 들어가요")
    func noDuplicateInSameSpace() throws {
        #expect(try inventory.add(ingredientKey: "milk", to: .fridge) != nil)
        #expect(try inventory.add(ingredientKey: "milk", to: .fridge) == nil)
        #expect(inventory.items(in: .fridge).count == 1)
    }

    @Test("새 재료는 기본 양 넉넉 100, 양념 공간 재료는 양이 항상 비어 있어요")
    func seasoningHasNoAmount() throws {
        let catalog = IngredientCatalog.bundled
        let seasoningKey = try #require(catalog.ingredients.first { $0.space == "seasoning" }?.key)
        let item = try #require(try inventory.add(ingredientKey: seasoningKey, to: .seasoning))
        #expect(item.amount == nil)
        #expect(item.amountPercent == nil)
        try inventory.setAmount(percent: 90, for: item)
        #expect(item.amount == nil)
        #expect(item.amountPercent == nil)
        #expect(item.accessibilityText == item.displayName)

        let milk = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        #expect(milk.amountPercent == 100)
        #expect(milk.amount == "plenty")
        #expect(milk.amountLevel == .plenty)
        #expect(milk.accessibilityText == "우유, 넉넉")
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
        // 재료 추가 화면 · 첫 방문 7번 경로도 새 재료는 넉넉 100 (2026-12-11 사용자 결정)
        #expect(milk.amountPercent == 100)
        #expect(strawberry.amountPercent == 100)
        #expect(strawberry.amountLevel == .plenty)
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
        try inventory.setAmount(percent: 27, for: item)
        try inventory.move(item, to: "others")

        let removed = try inventory.remove(item)
        #expect(inventory.items(in: .fridge).isEmpty)

        let restored = try #require(try inventory.restore(removed))
        #expect(restored.ingredientKey == "egg")
        #expect(restored.compartmentKey == "others")
        #expect(restored.amountPercent == 27)
        #expect(restored.amountLevel == .low)
        #expect(restored.addedAt == added)
        #expect(inventory.items(in: .fridge).count == 1)
    }

    // MARK: 양 0–100 (기능 명세 3-6)

    @Test("값 → 단계 경계: 0–33 조금 · 34–66 보통 · 67–100 넉넉", arguments: [
        (0, Amount.low), (33, .low), (34, .normal), (50, .normal), (66, .normal), (67, .plenty), (100, .plenty),
        (-5, .low), (130, .plenty),
    ])
    func percentToLevel(percent: Int, level: Amount) {
        #expect(Amount(percent: percent) == level)
    }

    @Test("양 바꾸기: 0–100으로 자르고 단계도 함께 저장해요", arguments: [
        (33, 33, "low"), (34, 34, "normal"), (66, 66, "normal"), (67, 67, "plenty"),
        (0, 0, "low"), (100, 100, "plenty"), (-20, 0, "low"), (140, 100, "plenty"),
    ])
    func setAmountClampsAndStoresLevel(input: Int, stored: Int, level: String) throws {
        let item = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.setAmount(percent: input, for: item)
        #expect(item.amountPercent == stored)
        #expect(item.amount == level)
        let label = Amount(rawValue: level)?.label ?? ""
        #expect(item.accessibilityText == "우유, \(label)")
    }

    @Test("47로 두면 47 그대로 저장되고, 다시 읽어도(재실행) 47 · 보통")
    func releaseAt47IsKeptAcrossReload() throws {
        let item = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.setAmount(percent: 47, for: item)
        #expect(item.amountPercent == 47)
        #expect(item.amount == "normal")

        // 새 컨텍스트 = 앱을 다시 켜서 저장소에서 읽는 것과 같아요. 켤 때 하는 일(중복 정리 · 옮기기 · 시드)도 거쳐요.
        let reloaded = ModelContext(container)
        KitchenSeeder.bootstrap(reloaded)
        let milk = try #require(KitchenInventory(context: reloaded).items(in: .fridge).first { $0.ingredientKey == "milk" })
        #expect(milk.amountPercent == 47)
        #expect(milk.amountLevel == .normal)
        #expect(CompartmentDetail.statusLevel(for: milk) == .normal)
    }

    @Test("옛 기록 옮기기: amount만 있는 기록은 low 20 · normal 50 · plenty 85, 양념 · 이미 값 있는 기록은 그대로")
    func migrateLegacyAmount() throws {
        func legacy(_ key: String, _ space: SpaceKey, _ compartment: String, _ amount: String?) -> OwnedItem {
            // 2026-12-07 전 버전이 저장한 모양: amountPercent 없이 amount 문자열만
            let item = OwnedItem(ingredientKey: key, spaceKey: space.rawValue, compartmentKey: compartment, amountPercent: nil)
            item.amount = amount
            context.insert(item)
            return item
        }
        let egg = legacy("egg", .fridge, "dairyEgg", "low")
        let milk = legacy("milk", .fridge, "dairyEgg", "normal")
        let beef = legacy("beef", .freezer, "meatFish", "plenty")
        let gochujang = legacy("gochujang", .seasoning, "pastesSauces", nil)
        let strayKetchup = legacy("ketchup", .seasoning, "pastesSauces", "plenty") // 양념에 잘못 남은 값
        let current = try #require(try inventory.add(ingredientKey: "tofu", to: .fridge))
        try inventory.setAmount(percent: 77, for: current)
        try context.save()

        #expect(egg.amountLevel == .low) // 옮기기 전에도 옛 값으로 읽혀요
        #expect(try KitchenSeeder.migrateAmountPercent(in: context) == 3)

        #expect(egg.amountPercent == 20)
        #expect(egg.amount == "low")
        #expect(milk.amountPercent == 50)
        #expect(milk.amount == "normal")
        #expect(beef.amountPercent == 85)
        #expect(beef.amount == "plenty")
        #expect(gochujang.amountPercent == nil)
        #expect(gochujang.amount == nil)
        #expect(strayKetchup.amountPercent == nil)
        #expect(current.amountPercent == 77)

        // 여러 번 불러도 같아요 (다시 켜도, 동기화 정리 때도)
        #expect(try KitchenSeeder.migrateAmountPercent(in: context) == 0)
        try KitchenSeeder.removeDuplicates(in: context)
        #expect(egg.amountPercent == 20)
    }

    @Test("동기화 정리(removeDuplicates)도 옛 기록을 옮겨요 — 예전 버전 기기에서 들어온 기록")
    func removeDuplicatesMigratesSyncedLegacyItems() throws {
        let other = ModelContext(container)
        let synced = OwnedItem(ingredientKey: "egg", spaceKey: "fridge", compartmentKey: "dairyEgg", amountPercent: nil)
        synced.amount = "plenty"
        other.insert(synced)
        try other.save()

        try KitchenSeeder.removeDuplicates(in: context)
        let egg = try #require(inventory.items(in: .fridge).first { $0.ingredientKey == "egg" })
        #expect(egg.amountPercent == 85)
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
