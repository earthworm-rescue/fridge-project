import Foundation
import SwiftData

/// 장보기 영수증 줄을 넣고 · 바꾸고 · 지우는 규칙 (명세 `docs/features/shopping.md` 4 · 5장).
/// - 한 장 = 한 주(월요일 시작, `MealWeek`). 지난 장은 지우지 않고 데이터로 남겨요 (1차에선 볼 수 없음).
/// - 이름: 앞뒤 공백을 자르고 30자까지. 빈 줄도 남겨요 (메모장 — 식단표와 같음).
/// - 한 장에 재료(이름 있는 줄) 99개 · 빈 줄까지 198줄 — 식단표 `MealPlanStore`와 같은 값 (4-8).
@MainActor
struct ShoppingStore {
    let context: ModelContext
    var calendar: Calendar = MealWeek.calendar()
    var catalog: IngredientCatalog = .bundled
    /// 보고 있는 장(주)의 날짜. 있으면 새 줄은 지금 시각과 상관없이 그 주에 넣어요 — 일요일 자정을 넘겨 적어도 보던 장에 남게
    /// (`MealPlanStore.page`와 같아요). 담은 · 고친 시각은 그대로 진짜 시각이에요.
    var page: Date?

    static let maxNameLength = MealPlanStore.maxNameLength
    nonisolated static let maxItemsPerWeek = MealPlanStore.maxDishesPerWeek
    nonisolated static let maxLinesPerWeek = MealPlanStore.maxLinesPerWeek

    enum ShoppingError: Error, Equatable {
        case pageFull
    }

    /// 지운 줄을 되돌릴 때 쓰는 값 (실행취소 토스트) — 같은 id · 같은 자리 · 같은 상태 · 같은 선 모양.
    struct RemovedItem: Equatable, Sendable {
        let id: UUID
        let ingredientKey: String?
        let name: String
        let addedAt: Date
        let weekKey: String
        let weekStart: Date
        let order: Double
        let isBought: Bool
        let boughtAt: Date?
        let strokeSeed: Int?
        let storedAt: Date?
        let importedFromID: UUID?
        var customSpaceKey: String? = nil
        var customCompartmentKey: String? = nil
    }

    // MARK: 규칙

    static func normalizedName(_ raw: String) -> String {
        MealPlanStore.normalizedName(raw)
    }

    /// 이름 있는 줄만 세요 (NEED · 99 상한).
    static func counts(_ item: ShoppingItem) -> Bool { !item.name.isEmpty }

    static func itemCount(_ list: [ShoppingItem]) -> Int { list.filter(counts).count }

    static func isFull(_ list: [ShoppingItem]) -> Bool {
        itemCount(list) >= maxItemsPerWeek || list.count >= maxLinesPerWeek
    }

    /// 세는 데 쓰는 모양 (`ShoppingRules.quantity` · `tidyCount`).
    static func countRows(_ list: [ShoppingItem]) -> [ShoppingRules.CountRow] {
        list.map {
            ShoppingRules.CountRow(isNamed: counts($0), isBought: $0.isBought, isStored: $0.isStored)
        }
    }

    /// 줄의 분류(공간): 칸 고르기로 정한 칸이 있으면 그 공간, 아니면 앱 재료의 카탈로그 공간, 둘 다 없으면 nil.
    static func space(of item: ShoppingItem, catalog: IngredientCatalog = .bundled) -> SpaceKey? {
        item.customSpace ?? ShoppingRules.space(of: item.ingredientKey, in: catalog)
    }

    /// 줄의 칸 (`정리` 때 넣는 곳 · 칸 고르기의 `현재칸`): 정한 칸, 없으면 앱 재료의 카탈로그 기본 칸, 둘 다 없으면 nil.
    static func compartment(of item: ShoppingItem,
                            catalog: IngredientCatalog = .bundled) -> (space: SpaceKey, compartment: String)? {
        if let space = item.customSpace, let compartment = item.customCompartmentKey { return (space, compartment) }
        return item.ingredientKey.flatMap { homeCompartment(of: $0, catalog: catalog) }
    }

    /// 앱 재료의 카탈로그 기본 공간 · 칸.
    static func homeCompartment(of ingredientKey: String,
                                catalog: IngredientCatalog = .bundled) -> (space: SpaceKey, compartment: String)? {
        guard let ingredient = catalog.ingredient(forKey: ingredientKey),
              let space = SpaceKey(rawValue: ingredient.space) else { return nil }
        return (space, ingredient.compartment)
    }

    /// 분류 칸을 눌러 `칸 고르기` 시트를 띄울 수 있는 줄: 이름 있고 · 안 산 줄 (산 줄은 체크를 풀어야 고쳐요 — 결정 2026-12-27) (결정 2026-12-14 ①,
    /// 앱 재료 줄도 2026-12-15 "원래 있던 카테고리들도 칸 옮기기 기능 있어도 될 것 같은데").
    static func canPickCompartment(_ item: ShoppingItem) -> Bool {
        counts(item) && !item.isStored && !item.isBought
    }

    /// `정리` 시트에 나오는 줄: 이름 있고 · 그었고 · 안 넣은 줄 (분류가 없어도).
    static func canTidy(_ item: ShoppingItem) -> Bool {
        counts(item) && item.isBought && !item.isStored
    }

    /// 줄에 남길 칸: 카탈로그에 있는 칸이고, 앱 재료면 기본 칸과 다를 때만 (기본 칸이면 nil = 기본).
    private func overrideValue(ingredientKey: String?, space: SpaceKey?,
                               compartment: String?) -> (space: SpaceKey, compartment: String)? {
        guard let space, let compartment,
              catalog.space(space.rawValue)?.compartments.contains(where: { $0.key == compartment }) ?? false else { return nil }
        if let ingredientKey, let home = Self.homeCompartment(of: ingredientKey, catalog: catalog),
           home.space == space, home.compartment == compartment { return nil }
        return (space, compartment)
    }

    /// 저장할 재료 키 (4-2): 추천 목록에서 고른 키가 있고 이름이 그 재료 이름 그대로면 그 키,
    /// 아니면 똑같은 이름 찾기(공백 · 끝 괄호 빼고). 못 찾으면 nil.
    static func resolvedKey(name: String, picked: String?, catalog: IngredientCatalog = .bundled) -> String? {
        let name = normalizedName(name)
        guard !name.isEmpty else { return nil }
        if let picked, let ingredient = catalog.ingredient(forKey: picked), ingredient.name == name {
            return picked
        }
        return ShoppingRules.exactMatch(name, in: catalog)?.key
    }

    // MARK: 읽기

    func weekKey(for date: Date) -> String { MealWeek.key(for: date, calendar: calendar) }

    /// `date`가 속한 주의 줄, 적은 순서.
    func items(inWeekOf date: Date = .now) -> [ShoppingItem] {
        items(weekKey: weekKey(for: date))
    }

    func items(weekKey: String) -> [ShoppingItem] {
        let descriptor = FetchDescriptor<ShoppingItem>(
            predicate: #Predicate { $0.weekKey == weekKey },
            sortBy: [SortDescriptor(\.order), SortDescriptor(\.addedAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func item(id: UUID) -> ShoppingItem? {
        var descriptor = FetchDescriptor<ShoppingItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    // MARK: 옛 기록 옮기기

    /// 2026-12-14 전 `다 썼어요`로 담긴 줄(`weekKey` 빈 값)을 담은 날의 주에 넣어요 (임시 — 미정 기록).
    /// 순서는 담은 시각 순. 여러 번 불러도 한 번만 바뀌어요.
    func migrateLegacy() {
        let descriptor = FetchDescriptor<ShoppingItem>(
            predicate: #Predicate { $0.weekKey == "" },
            sortBy: [SortDescriptor(\.addedAt)]
        )
        guard let legacy = try? context.fetch(descriptor), !legacy.isEmpty else { return }
        for item in legacy {
            let key = weekKey(for: item.addedAt)
            item.weekKey = key
            item.weekStart = MealWeek.start(of: item.addedAt, calendar: calendar)
            item.order = (items(weekKey: key).filter { $0.id != item.id }.map(\.order).max() ?? -1) + 1
            item.name = Self.normalizedName(item.name)
        }
        try? context.save()
    }

    // MARK: 쓰기

    /// 이번 주 장에 한 줄 넣어요. `after`가 있으면 그 줄 바로 아래, 없으면 맨 아래.
    /// 키는 `resolvedKey` (고른 키 또는 똑같은 이름).
    @discardableResult
    func add(name: String, pickedKey: String? = nil, after: ShoppingItem? = nil,
             at date: Date = .now) throws -> ShoppingItem {
        let week = page ?? date
        let list = items(inWeekOf: week)
        guard list.count < Self.maxLinesPerWeek else { throw ShoppingError.pageFull }
        let name = Self.normalizedName(name)
        if !name.isEmpty, Self.itemCount(list) >= Self.maxItemsPerWeek { throw ShoppingError.pageFull }
        let order: Double
        if let after, let index = list.firstIndex(where: { $0.id == after.id }) {
            let next = list.dropFirst(index + 1).first(where: { $0.order > after.order })
            order = next.map { (after.order + $0.order) / 2 } ?? after.order + 1
        } else {
            order = (list.map(\.order).max() ?? -1) + 1
        }
        let item = ShoppingItem(ingredientKey: Self.resolvedKey(name: name, picked: pickedKey, catalog: catalog),
                                name: name, addedAt: date, weekKey: weekKey(for: week),
                                weekStart: MealWeek.start(of: week, calendar: calendar), order: order)
        context.insert(item)
        try context.save()
        return item
    }

    /// 줄 다시 쓰기. 이름이 바뀌면 분류를 다시 찾아요 (4-2 "고쳐 쓰면 다시 찾아요").
    func update(_ item: ShoppingItem, name: String, pickedKey: String? = nil, at date: Date = .now) throws {
        let name = Self.normalizedName(name)
        if item.name.isEmpty, !name.isEmpty, Self.itemCount(items(weekKey: item.weekKey)) >= Self.maxItemsPerWeek {
            throw ShoppingError.pageFull
        }
        let key = Self.resolvedKey(name: name, picked: pickedKey, catalog: catalog)
        guard name != item.name || key != item.ingredientKey else { return }
        let keyChanged = key != item.ingredientKey
        item.name = name
        item.ingredientKey = key
        // 다른 재료가 됐거나(앱 재료로 맞춰짐 · 다른 앱 재료 · 앱 재료가 모르는 이름) 글자를 다 지움 → 정한 칸은 지워요.
        // 모르는 이름끼리 고친 줄은 그대로 (수기 재료 규칙 12-15).
        if keyChanged || name.isEmpty {
            item.customSpaceKey = nil
            item.customCompartmentKey = nil
        }
        item.updatedAt = date
        try context.save()
    }

    /// 쓰는 중인 줄을 그 자리에서 저장 (식단표 `saveDraft`와 같음). 새 줄은 글자가 있을 때만 맨 아래에 넣어요.
    @discardableResult
    func saveDraft(_ item: ShoppingItem?, name: String, pickedKey: String? = nil,
                   at date: Date = .now) throws -> ShoppingItem? {
        if let item {
            try update(item, name: name, pickedKey: pickedKey, at: date)
            return item
        }
        guard !Self.normalizedName(name).isEmpty else { return nil }
        return try add(name: name, pickedKey: pickedKey, at: date)
    }

    /// 연필 · `샀음`으로 긋기(true), 실행취소 · VoiceOver "안 산 걸로"(false). 넣은 줄 · 빈 줄은 바꾸지 않아요.
    func setBought(_ item: ShoppingItem, _ bought: Bool, at date: Date = .now) throws {
        guard item.isBought != bought, !item.isStored, Self.counts(item) else { return }
        item.isBought = bought
        item.boughtAt = bought ? date : nil
        item.strokeSeed = bought ? Int.random(in: 0..<Int(Int32.max)) : nil
        item.updatedAt = date
        try context.save()
    }

    /// `칸 고르기`로 고른 공간 · 칸을 이 줄에 저장해요 (카탈로그에 있는 칸만). 같은 값이면 그대로.
    /// 앱 재료 줄이 기본 칸(카탈로그)을 고르면 저장 값을 지워 기본으로 돌아가요 (결정 2026-12-15).
    /// 바뀌었으면 토스트 문구용 결과를 돌려줘요 (결정 2026-12-19): 전에 칸이 없었으면 `.assigned`, 있었으면(앱 자동 칸 포함) `.changed`.
    @discardableResult
    func setCustomCompartment(_ item: ShoppingItem, space: SpaceKey, compartment: String,
                              at date: Date = .now) throws -> CompartmentResult? {
        guard Self.canPickCompartment(item) else { return nil }
        return try saveCompartment(item, space: space, compartment: compartment, at: date)
    }

    /// `정리` 시트에서 칸이 없는 산 줄의 칸을 정해요 (4-6). 이미 정한 칸은 바꾸지 않아요 — 그러면 false.
    @discardableResult
    func assignTidyCompartment(_ id: UUID, space: SpaceKey, compartment: String, at date: Date = .now) throws -> Bool {
        guard let item = item(id: id), Self.canTidy(item), Self.compartment(of: item, catalog: catalog) == nil else { return false }
        return try saveCompartment(item, space: space, compartment: compartment, at: date) != nil
    }

    private func saveCompartment(_ item: ShoppingItem, space: SpaceKey, compartment: String, at date: Date) throws -> CompartmentResult? {
        guard catalog.space(space.rawValue)?.compartments.contains(where: { $0.key == compartment }) ?? false else { return nil }
        let value = overrideValue(ingredientKey: item.ingredientKey, space: space, compartment: compartment)
        guard item.customSpaceKey != value?.space.rawValue || item.customCompartmentKey != value?.compartment else { return nil }
        let result: CompartmentResult = Self.compartment(of: item, catalog: catalog) == nil ? .assigned : .changed
        item.customSpaceKey = value?.space.rawValue
        item.customCompartmentKey = value?.compartment
        item.updatedAt = date
        try context.save()
        return result
    }

    /// `칸 고르기` 결과 — 토스트 "정했어요"(빈 `분류` → 칸) / "바꿨어요"(칸 → 다른 칸).
    enum CompartmentResult: Equatable, Sendable {
        case assigned
        case changed
    }

    /// 그 주의 빈 줄(이름 없음)을 모두 지워요 — 키보드를 닫을 때 (결정 2026-12-14 "추천대로": 글자를 다 지운 줄은
    /// 식단표처럼 편집이 끝날 때 정리, 목록 중간에 빈 `[  ]`을 남기지 않아요). 빈 줄은 세지 않는 줄이라 99개 상한 ·
    /// `정리` 수 · 실행취소(지운 이름 있는 줄만 되살림)와 겹치지 않아요. 지운 줄 수를 돌려줘요.
    @discardableResult
    func clearBlankRows(inWeekOf date: Date = .now) throws -> Int {
        let blanks = items(inWeekOf: date).filter { !Self.counts($0) }
        guard !blanks.isEmpty else { return 0 }
        for item in blanks { context.delete(item) }
        try context.save()
        return blanks.count
    }

    @discardableResult
    func delete(_ item: ShoppingItem) throws -> RemovedItem {
        let removed = RemovedItem(
            id: item.id, ingredientKey: item.ingredientKey, name: item.name, addedAt: item.addedAt,
            weekKey: item.weekKey, weekStart: item.weekStart, order: item.order, isBought: item.isBought,
            boughtAt: item.boughtAt, strokeSeed: item.strokeSeed, storedAt: item.storedAt,
            importedFromID: item.importedFromID, customSpaceKey: item.customSpaceKey,
            customCompartmentKey: item.customCompartmentKey)
        context.delete(item)
        try context.save()
        return removed
    }

    @discardableResult
    func restore(_ removed: RemovedItem, at date: Date = .now) throws -> ShoppingItem {
        let item = ShoppingItem(ingredientKey: removed.ingredientKey, name: removed.name, addedAt: removed.addedAt,
                                weekKey: removed.weekKey, weekStart: removed.weekStart, order: removed.order,
                                importedFromID: removed.importedFromID)
        item.id = removed.id
        item.isBought = removed.isBought
        item.boughtAt = removed.boughtAt
        item.strokeSeed = removed.strokeSeed
        item.storedAt = removed.storedAt
        item.customSpaceKey = removed.customSpaceKey
        item.customCompartmentKey = removed.customCompartmentKey
        item.updatedAt = date
        context.insert(item)
        try context.save()
        return item
    }

    // MARK: 담기 (4-3)

    /// `재료 보기` 시트의 `Added`: 이번 주 장에 아직 안 그은 같은 재료가 있음.
    func unboughtKeys(inWeekOf date: Date = .now) -> Set<String> {
        Set(items(inWeekOf: date).filter { !$0.isBought }.compactMap(\.ingredientKey))
    }

    struct AddResult: Equatable {
        let insertedIDs: [UUID]
        /// 99개가 다 차서 못 넣은 수.
        let skipped: Int
    }

    /// 고른 재료를 고른 순서대로 넣어요 — 자리는 식단표 담기와 같은 규칙(`MealPlanStore.insertionOrders`, 마지막 적힌 줄 아래).
    @discardableResult
    func addIngredients(_ keys: [String], at date: Date = .now) throws -> AddResult {
        let week = page ?? date
        let list = items(inWeekOf: week)
        let ingredients = keys.compactMap { catalog.ingredient(forKey: $0) }
        let orders = MealPlanStore.insertionOrders(
            rows: list.map { (order: $0.order, named: Self.counts($0)) }, count: ingredients.count,
            maxDishes: Self.maxItemsPerWeek, maxLines: Self.maxLinesPerWeek)
        let key = weekKey(for: week)
        let start = MealWeek.start(of: week, calendar: calendar)
        var ids: [UUID] = []
        for (offset, order) in orders.enumerated() {
            let ingredient = ingredients[offset]
            let item = ShoppingItem(ingredientKey: ingredient.key, name: Self.normalizedName(ingredient.name),
                                    addedAt: date.addingTimeInterval(Double(offset) / 1000),
                                    weekKey: key, weekStart: start, order: order)
            context.insert(item)
            ids.append(item.id)
        }
        if !orders.isEmpty { try context.save() }
        return AddResult(insertedIDs: ids, skipped: ingredients.count - orders.count)
    }

    /// 내 주방 `다 썼어요` → `장보기 목록에 추가하고 삭제` (결정 ⑦): 이번 주 장에 안 그은 같은 재료가 있으면 그대로,
    /// 없으면 맨 아래에 한 줄. 99개가 차 있으면 넣지 않아요 (임시). 저장은 부르는 쪽이 해요.
    /// 놓여 있던 공간 · 칸을 줄의 칸으로 남겨요 — 앱에 없는 재료는 늘, 앱 재료는 기본 칸과 다를 때만(다시 `정리`하면 같은 칸).
    func insertFromKitchen(ingredientKey: String?, name: String, customSpaceKey: String? = nil,
                           customCompartmentKey: String? = nil, at date: Date = .now) {
        let list = items(inWeekOf: date)
        if let ingredientKey, list.contains(where: { !$0.isBought && $0.ingredientKey == ingredientKey }) { return }
        let name = Self.normalizedName(name)
        guard !Self.isFull(list), !name.isEmpty else { return }
        let item = ShoppingItem(ingredientKey: ingredientKey, name: name, addedAt: date,
                                weekKey: weekKey(for: date),
                                weekStart: MealWeek.start(of: date, calendar: calendar),
                                order: (list.map(\.order).max() ?? -1) + 1)
        if let value = overrideValue(ingredientKey: ingredientKey, space: customSpaceKey.flatMap(SpaceKey.init(rawValue:)),
                                     compartment: customCompartmentKey) {
            item.customSpaceKey = value.space.rawValue
            item.customCompartmentKey = value.compartment
        }
        context.insert(item)
    }

    // MARK: 정리 (4-6)

    /// 정리 한 번의 되돌리기 값.
    struct TidyResult: Equatable {
        struct Change: Equatable {
            let itemID: UUID
            /// 새로 만든 내 주방 재료 (되돌리면 지워요).
            let createdOwnedID: UUID?
            /// 양을 채운(옮긴) 재료와 전 양 (되돌리면 전 양으로).
            let filledOwnedID: UUID?
            let previousPercent: Int?
            let previousUpdatedAt: Date?
            /// `바꾼 칸으로 옮기기`로 옮긴 재료의 전 공간 · 칸 (되돌리면 그 자리로). 안 옮겼으면 nil.
            var previousSpaceKey: String? = nil
            var previousCompartmentKey: String? = nil
        }
        let changes: [Change]
        var count: Int { changes.count }
    }

    /// 정리 얼럿 한 장 (결정 2026-12-19): 내 주방에 이미 있는 재료인데 장보기에서 다른 칸으로 바꾼 줄.
    struct TidyQuestion: Identifiable, Equatable, Sendable {
        /// 장보기 줄 id.
        let id: UUID
        let name: String
        /// 지금 내 주방에 있는 재료와 그 자리 (원래 칸).
        let ownedID: UUID
        let from: Place
        /// 장보기에서 고른 자리 (바꾼 칸).
        let to: Place
        /// 앱 재료 키 (그림). 앱에 없는 재료면 nil.
        var ingredientKey: String? = nil

        struct Place: Equatable, Sendable {
            let space: SpaceKey
            let compartment: String
        }
    }

    /// 얼럿에서 고른 것: `바꾼 칸으로 옮기기` / `원래 칸에 두기`.
    enum TidyChoice: Equatable, Sendable {
        case move
        case keep
    }

    /// 정리할 줄: 그었고 · 안 넣었고 · 이름 있는 줄. `ids`를 주면(정리 시트에서 고른 줄) 그 줄만 —
    /// 시트를 열어 둔 사이 주가 바뀌어도 고른 줄을 넣도록 주로 거르지 않아요. 그사이 체크를 풀거나 지운 줄은 빠져요.
    private func tidyTargets(ids: [UUID]?, at date: Date) -> [ShoppingItem] {
        let list = ids.map { $0.compactMap { item(id: $0) }.sorted { $0.order < $1.order } } ?? items(inWeekOf: date)
        return list.filter(Self.canTidy)
    }

    /// 줄 하나를 어떻게 넣을지 — 저장하지 않고 정하기만 해요.
    private enum TidyStep {
        case create(space: SpaceKey, compartment: String)
        case fill(OwnedItem)
        case ask(TidyQuestion, OwnedItem)
    }

    private func tidyStep(for item: ShoppingItem, inventory: KitchenInventory) -> TidyStep? {
        guard let target = Self.compartment(of: item, catalog: catalog) else { return nil }
        let same: (OwnedItem) -> Bool = { owned in
            if let key = item.ingredientKey { return owned.ingredientKey == key }
            return owned.ingredientKey == nil && owned.customName == item.name
        }
        // 칸을 안 바꾼 줄(앱 재료 기본 칸): 지금 규칙 — 같은 공간에 있으면 양만 채움.
        guard item.customCompartmentKey != nil else {
            if let existing = inventory.items(in: target.space).first(where: same) { return .fill(existing) }
            return .create(space: target.space, compartment: target.compartment)
        }
        // 장보기에서 칸을 정한 줄: 같은 칸에 있으면 양만, 다른 칸(다른 공간 포함)에 있으면 묻기.
        let owned = ShoppingRules.spaceOrder.flatMap { inventory.items(in: $0) }.filter(same)
        if let exact = owned.first(where: { $0.spaceKey == target.space.rawValue && $0.compartmentKey == target.compartment }) {
            return .fill(exact)
        }
        // 여러 곳에 있으면 같은 공간에 있는 것 먼저, 그다음 공간 순서(냉장 · 냉동 · 실온 · 양념) · 최근에 넣은 것.
        guard let existing = owned.first(where: { $0.spaceKey == target.space.rawValue }) ?? owned.first,
              let from = existing.space else {
            return .create(space: target.space, compartment: target.compartment)
        }
        let question = TidyQuestion(id: item.id, name: item.name, ownedID: existing.id,
                                    from: .init(space: from, compartment: existing.compartmentKey),
                                    to: .init(space: target.space, compartment: target.compartment),
                                    ingredientKey: item.ingredientKey)
        return .ask(question, existing)
    }

    /// `정리`를 누르면 먼저 물어볼 줄 (목록 순서). 비어 있으면 바로 `tidy`. 아무것도 저장하지 않아요.
    func tidyQuestions(ids: [UUID]? = nil, at date: Date = .now) -> [TidyQuestion] {
        let inventory = KitchenInventory(context: context, catalog: catalog)
        return tidyTargets(ids: ids, at: date).compactMap {
            if case .ask(let question, _) = tidyStep(for: $0, inventory: inventory) { return question }
            return nil
        }
    }

    /// 이번 주 장의 그었고 · 안 넣었고 · 분류 있는 줄을 내 주방에 넣어요 — 얼럿 답(`answers`)을 다 받은 뒤 한 번에.
    /// - 칸을 안 바꾼 줄: 그 공간에 같은 재료가 있으면 양을 100으로 (양념이면 그대로), 없으면 기본 칸에 새로.
    /// - 칸을 정한 줄: 같은 칸에 있으면 양만, 다른 칸에 있으면 답대로 — `.move`는 그 재료를 고른 칸으로 옮기고 양 100
    ///   (양념 공간이면 nil, `addedAt` 그대로), `.keep`(답이 없을 때도)은 원래 칸에서 양만 채워요. 없으면 고른 칸에 새로.
    /// 앱에 없는 재료는 이름으로 넣어요 (`KitchenInventory.addCustom`).
    /// - `skipUnanswered`: 정리 얼럿을 중간에 닫았을 때(결정 2026-12-22) — 답한 장과 묻지 않는 줄은 정리하고,
    ///   아직 답하지 않은 묻는 줄은 넣지 않고 장보기에 남겨요. 다음 `정리` 때 그 줄만 다시 물어요.
    /// - `ids`: 정리 시트에서 고른 줄만 (없으면 이번 주 모두). 안 고른 줄은 산 채로 남아요.
    @discardableResult
    func tidy(ids: [UUID]? = nil, answers: [UUID: TidyChoice] = [:], skipUnanswered: Bool = false,
              at date: Date = .now) throws -> TidyResult {
        let inventory = KitchenInventory(context: context, catalog: catalog)
        var changes: [TidyResult.Change] = []
        for item in tidyTargets(ids: ids, at: date) {
            guard let step = tidyStep(for: item, inventory: inventory) else { continue }
            switch step {
            case .fill(let existing):
                changes.append(fill(existing, for: item, at: date))
            case .ask(let question, let existing):
                if skipUnanswered, answers[item.id] == nil { continue }
                if answers[item.id] == .move {
                    let change = TidyResult.Change(
                        itemID: item.id, createdOwnedID: nil, filledOwnedID: existing.id,
                        previousPercent: existing.amountPercent, previousUpdatedAt: existing.updatedAt,
                        previousSpaceKey: existing.spaceKey, previousCompartmentKey: existing.compartmentKey)
                    existing.spaceKey = question.to.space.rawValue
                    existing.compartmentKey = question.to.compartment
                    existing.setAmountPercent(question.to.space.tracksAmount ? Amount.defaultPercent : nil)
                    existing.updatedAt = date
                    changes.append(change)
                } else {
                    changes.append(fill(existing, for: item, at: date))
                }
            case .create(let space, let compartment):
                let created: OwnedItem?
                if let key = item.ingredientKey {
                    created = try inventory.add(ingredientKey: key, to: space, compartmentKey: compartment, at: date)
                } else {
                    created = try inventory.addCustom(name: item.name, space: space, compartment: compartment, at: date)
                }
                guard let created else { continue }
                changes.append(.init(itemID: item.id, createdOwnedID: created.id, filledOwnedID: nil,
                                     previousPercent: nil, previousUpdatedAt: nil))
            }
            item.storedAt = date
            item.updatedAt = date
        }
        try context.save()
        return TidyResult(changes: changes)
    }

    /// 있던 자리에서 양만 100으로 (양념 공간이면 그대로).
    private func fill(_ existing: OwnedItem, for item: ShoppingItem, at date: Date) -> TidyResult.Change {
        let change = TidyResult.Change(itemID: item.id, createdOwnedID: nil, filledOwnedID: existing.id,
                                       previousPercent: existing.amountPercent, previousUpdatedAt: existing.updatedAt)
        if existing.space?.tracksAmount ?? false, existing.amountPercent != Amount.defaultPercent {
            existing.setAmountPercent(Amount.defaultPercent)
            existing.updatedAt = date
        }
        return change
    }

    /// 정리 실행취소: 새로 만든 재료는 지우고, 옮긴 재료는 전 자리로, 양을 채운 재료는 전 양으로, 줄은 안 넣은 걸로.
    func undoTidy(_ result: TidyResult, at date: Date = .now) throws {
        for change in result.changes {
            if let id = change.createdOwnedID, let owned = owned(id: id) {
                context.delete(owned)
            }
            if let id = change.filledOwnedID, let owned = owned(id: id) {
                if let space = change.previousSpaceKey, let compartment = change.previousCompartmentKey {
                    owned.spaceKey = space
                    owned.compartmentKey = compartment
                }
                owned.setAmountPercent(change.previousPercent)
                owned.updatedAt = change.previousUpdatedAt ?? date
            }
            if let item = item(id: change.itemID) {
                item.storedAt = nil
                item.updatedAt = date
            }
        }
        try context.save()
    }

    private func owned(id: UUID) -> OwnedItem? {
        var descriptor = FetchDescriptor<OwnedItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    // MARK: 지난주 가져오기 (4-7) — 데이터만. 바텀시트 화면은 체크 목록 줄(새 컴포넌트) 디자인 · OK 뒤에 만들어요.

    /// 이번 주로 아직 안 가져온 지난주의 남은 줄 (안 그은 줄 + 그었지만 안 넣은 줄, 지난주 순서). 빈 줄 · 넣은 줄은 빼요.
    func pendingLastWeekItems(now: Date = .now) -> [ShoppingItem] {
        let lastWeekKey = weekKey(for: MealWeek.previousStart(of: now, calendar: calendar))
        let imported = Set(items(inWeekOf: now).compactMap(\.importedFromID))
        return items(weekKey: lastWeekKey).filter { Self.counts($0) && !$0.isStored && !imported.contains($0.id) }
    }

    /// 시트를 띄울 때: 이번 주 장이 비고(이름 있는 줄 0개) 지난주 남은 줄이 있을 때. 닫은 주인지는 화면이 따로 봐요.
    func canImportLastWeek(now: Date = .now) -> Bool {
        Self.itemCount(items(inWeekOf: now)) == 0 && !pendingLastWeekItems(now: now).isEmpty
    }

    /// 고른 지난주 줄을 이번 주 맨 아래로 복사 (이름 · 키 · 그은 상태 · 선 모양 유지). 99개 넘는 줄은 안 넣어요.
    @discardableResult
    func importLastWeek(ids: Set<UUID>? = nil, now: Date = .now) throws -> [ShoppingItem] {
        let pending = pendingLastWeekItems(now: now).filter { ids?.contains($0.id) ?? true }
        let current = items(inWeekOf: now)
        let room = max(0, min(Self.maxItemsPerWeek - Self.itemCount(current), Self.maxLinesPerWeek - current.count))
        guard !pending.isEmpty, room > 0 else { return [] }
        var order = (current.map(\.order).max() ?? -1) + 1
        var inserted: [ShoppingItem] = []
        for source in pending.prefix(room) {
            let item = ShoppingItem(ingredientKey: source.ingredientKey, name: source.name, addedAt: now,
                                    weekKey: weekKey(for: now), weekStart: MealWeek.start(of: now, calendar: calendar),
                                    order: order, importedFromID: source.id)
            item.isBought = source.isBought
            item.boughtAt = source.boughtAt
            item.strokeSeed = source.strokeSeed
            item.customSpaceKey = source.customSpaceKey
            item.customCompartmentKey = source.customCompartmentKey
            context.insert(item)
            inserted.append(item)
            order += 1
        }
        try context.save()
        return inserted
    }
}
