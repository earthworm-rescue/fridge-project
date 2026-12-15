import Foundation
import SwiftData

/// 보유 재료를 넣고 · 바꾸고 · 빼는 규칙 (기능 명세 3-5).
/// "한 공간에 같은 재료 하나", "칸 옮기기는 같은 공간 안에서만", "양념은 양 없음"을 여기서 지켜요.
@MainActor
struct KitchenInventory {
    let context: ModelContext
    var catalog: IngredientCatalog = .bundled

    enum InventoryError: Error, Equatable {
        case unknownIngredient(String)
        case unknownCompartment(space: String, compartment: String)
    }

    /// 지운 재료를 되돌릴 때 쓰는 값 (실행취소 토스트).
    struct RemovedItem: Equatable, Sendable {
        let ingredientKey: String?
        let customName: String?
        let spaceKey: String
        let compartmentKey: String
        let amountPercent: Int?
        let amount: String?
        let addedAt: Date
        let updatedAt: Date
    }

    // MARK: 읽기

    /// 공간의 칸 (화면 순서).
    func compartments(in space: SpaceKey) -> [KitchenCompartment] {
        let key = space.rawValue
        let descriptor = FetchDescriptor<KitchenCompartment>(
            predicate: #Predicate { $0.spaceKey == key },
            sortBy: [SortDescriptor(\.sortIndex)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// 공간의 보유 재료, 최근 담은 순.
    func items(in space: SpaceKey) -> [OwnedItem] {
        let key = space.rawValue
        let descriptor = FetchDescriptor<OwnedItem>(
            predicate: #Predicate { $0.spaceKey == key },
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func contains(ingredientKey: String, in space: SpaceKey) -> Bool {
        items(in: space).contains { $0.ingredientKey == ingredientKey }
    }

    /// 칸 자동 배정: 재료의 카탈로그 칸 키와 같은 키의 칸이 이 공간에 있으면 그 칸, 없으면 nil.
    /// 재료 추가 화면은 이걸 쓰지 않고 `addToHome`으로 재료의 집 공간 · 칸에 넣어요 (결정 2026-12-07 A).
    func autoCompartmentKey(for ingredientKey: String, in space: SpaceKey) -> String? {
        guard let ingredient = catalog.ingredient(forKey: ingredientKey) else { return nil }
        let keys = catalog.space(space.rawValue)?.compartments.map(\.key) ?? []
        return keys.contains(ingredient.compartment) ? ingredient.compartment : nil
    }

    /// 재료의 집: 카탈로그(`Data/ingredients.json`)의 `space` · `compartment`.
    func home(of ingredientKey: String) -> (space: SpaceKey, compartment: String)? {
        guard let ingredient = catalog.ingredient(forKey: ingredientKey),
              let space = SpaceKey(rawValue: ingredient.space) else { return nil }
        return (space, ingredient.compartment)
    }

    /// 집 공간에 이미 있으면 true — 재료 추가 화면의 `Added` 판정.
    func isInHome(ingredientKey: String) -> Bool {
        guard let home = home(of: ingredientKey) else { return false }
        return contains(ingredientKey: ingredientKey, in: home.space)
    }

    /// 재료 추가 화면의 `추가하기`: 열어 둔 공간과 상관없이 재료의 집 공간 · 칸에 넣어요
    /// (사용자 결정 2026-12-07 "A", 예: 실온에서 고른 우유 → 냉장 `dairyEgg`). 이미 있으면 nil.
    @discardableResult
    func addToHome(ingredientKey: String, at date: Date = .now) throws -> OwnedItem? {
        guard let home = home(of: ingredientKey) else { throw InventoryError.unknownIngredient(ingredientKey) }
        return try add(ingredientKey: ingredientKey, to: home.space, compartmentKey: home.compartment, at: date)
    }

    private func isValid(compartment: String, in space: SpaceKey) -> Bool {
        catalog.space(space.rawValue)?.compartments.contains { $0.key == compartment } ?? false
    }

    // MARK: 쓰기

    /// 재료를 공간에 넣어요. 이미 있으면 아무것도 하지 않고 nil.
    /// `compartmentKey`를 안 주면 자동 배정하고, 배정할 칸이 없으면 에러예요.
    @discardableResult
    func add(ingredientKey: String, to space: SpaceKey, compartmentKey: String? = nil,
             at date: Date = .now) throws -> OwnedItem? {
        guard catalog.ingredient(forKey: ingredientKey) != nil else {
            throw InventoryError.unknownIngredient(ingredientKey)
        }
        guard !contains(ingredientKey: ingredientKey, in: space) else { return nil }
        guard let target = compartmentKey ?? autoCompartmentKey(for: ingredientKey, in: space),
              isValid(compartment: target, in: space) else {
            throw InventoryError.unknownCompartment(space: space.rawValue, compartment: compartmentKey ?? "")
        }
        let item = OwnedItem(ingredientKey: ingredientKey, spaceKey: space.rawValue, compartmentKey: target,
                             amountPercent: space.tracksAmount ? Amount.defaultPercent : nil, addedAt: date)
        context.insert(item)
        try context.save()
        return item
    }

    /// 앱에 없는 재료(직접 쓴 이름)가 그 공간에 이미 있으면 그 기록 — 같은 공간 · 같은 이름(`customName`).
    func customItem(named name: String, in space: SpaceKey) -> OwnedItem? {
        items(in: space).first { $0.ingredientKey == nil && $0.customName == name }
    }

    /// 앱에 없는 재료를 이름으로 넣어요 (장보기 `정리`, 결정 2026-12-14 · 12-15 칸 고르기). 그림은 글자 상자(`IngredientIllustration` 자리 그림).
    /// 양은 새 재료와 같은 100, 양념이면 nil. 같은 공간에 같은 이름이 이미 있으면 아무것도 하지 않고 nil.
    @discardableResult
    func addCustom(name: String, space: SpaceKey, compartment: String, at date: Date = .now) throws -> OwnedItem? {
        guard isValid(compartment: compartment, in: space) else {
            throw InventoryError.unknownCompartment(space: space.rawValue, compartment: compartment)
        }
        guard !name.isEmpty, customItem(named: name, in: space) == nil else { return nil }
        let item = OwnedItem(ingredientKey: nil, spaceKey: space.rawValue, compartmentKey: compartment,
                             amountPercent: space.tracksAmount ? Amount.defaultPercent : nil, addedAt: date)
        item.customName = name
        context.insert(item)
        try context.save()
        return item
    }

    /// 양 바꾸기 (0–100으로 자르고, 단계 `amount`도 함께 저장). 양념 공간 재료는 항상 nil로 둬요.
    func setAmount(percent: Int, for item: OwnedItem) throws {
        guard item.space?.tracksAmount ?? false else { return }
        let clamped = Amount.clamp(percent)
        guard item.amountPercent != clamped else { return }
        item.setAmountPercent(clamped)
        item.updatedAt = .now
        try context.save()
    }

    /// 칸 옮기기 — 같은 공간 안에서만. `addedAt`은 그대로예요.
    func move(_ item: OwnedItem, to compartmentKey: String) throws {
        guard let space = item.space, isValid(compartment: compartmentKey, in: space) else {
            throw InventoryError.unknownCompartment(space: item.spaceKey, compartment: compartmentKey)
        }
        guard item.compartmentKey != compartmentKey else { return }
        item.compartmentKey = compartmentKey
        item.updatedAt = .now
        try context.save()
    }

    /// 삭제(휴지통) · `재료만 삭제할게요` — 지우고, 되돌릴 수 있는 값을 돌려줘요.
    @discardableResult
    func remove(_ item: OwnedItem) throws -> RemovedItem {
        let snapshot = RemovedItem(ingredientKey: item.ingredientKey, customName: item.customName,
                                   spaceKey: item.spaceKey, compartmentKey: item.compartmentKey,
                                   amountPercent: item.amountPercent, amount: item.amount,
                                   addedAt: item.addedAt, updatedAt: item.updatedAt)
        context.delete(item)
        try context.save()
        return snapshot
    }

    /// `다 썼어요` → `장보기 목록에 추가하고 삭제`: 이번 주 장보기 영수증에 담고 재료를 지워요.
    /// 이번 주 장에 **안 그은** 같은 재료가 이미 있으면 그대로, 없으면 맨 아래에 새 줄 (결정 2026-12-13 ⑦, `ShoppingStore.insertFromKitchen`).
    /// 실행취소는 없어요 (임시, Figma `1116:49102`).
    func moveToShoppingList(_ item: OwnedItem, at date: Date = .now) throws {
        // 앱에 없는 재료는 놓여 있던 공간 · 칸을 장보기 줄의 칸 고르기 값으로 돌려줘요 (다시 `정리`하면 같은 칸으로).
        let custom = item.ingredientKey == nil ? (space: item.spaceKey, compartment: item.compartmentKey) : nil
        ShoppingStore(context: context, catalog: catalog)
            .insertFromKitchen(ingredientKey: item.ingredientKey, name: item.displayName,
                               customSpaceKey: custom?.space, customCompartmentKey: custom?.compartment, at: date)
        context.delete(item)
        try context.save()
    }

    func shoppingItems() -> [ShoppingItem] {
        (try? context.fetch(FetchDescriptor<ShoppingItem>(sortBy: [SortDescriptor(\.addedAt)]))) ?? []
    }

    /// 실행취소: 같은 칸 · 같은 양 · 같은 `addedAt`으로 되돌려요.
    @discardableResult
    func restore(_ removed: RemovedItem) throws -> OwnedItem? {
        if let key = removed.ingredientKey, let space = SpaceKey(rawValue: removed.spaceKey),
           contains(ingredientKey: key, in: space) {
            return nil
        }
        let item = OwnedItem(ingredientKey: removed.ingredientKey, spaceKey: removed.spaceKey,
                             compartmentKey: removed.compartmentKey, amountPercent: nil, addedAt: removed.addedAt)
        item.customName = removed.customName
        item.amountPercent = removed.amountPercent
        item.amount = removed.amount
        item.updatedAt = removed.updatedAt
        context.insert(item)
        try context.save()
        return item
    }
}
