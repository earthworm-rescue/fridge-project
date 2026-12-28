#if DEBUG
import Foundation
import SwiftData

/// 장보기 QA 실행 인자 (Debug 빌드에서만, `docs/features/shopping.md` QA와 같이 써요). 탭은 `-openTab shopping`.
/// - `-shoppingSeed <empty|list|struck|stored|full|long|lastWeek>`: 이번 주 · 지난주 장을 지우고 샘플을 넣어요.
///   `list` = Figma 목록 7줄(당근 · 토마토 · 사과 · 바나나 · 브로콜리 · 밀가루 (박력분) · 굴소스), `struck` = 그중 4줄 그음(`1680:32492`),
///   `stored` = 2줄 넣음 + 2줄 그음(`1687:32414`), `full` = 99줄, `long` = 30자 이름 한 줄 + 분류 없는 줄,
///   `lastWeek` = 이번 주 비움 · 지난주 남은 줄 3개(가져오기 데이터 확인용 — 시트 화면은 아직 없음), `empty` = 비움,
///   `picker` = 오렌지주스 + 앱에 없는 곤드레나물(분류 비움, 칸 고르기 `1756:33998`), `pickerDone` = 곤드레나물을 냉동 간식·얼음으로 고른 뒤(`1756:35001`),
///   `tidyMove` = 내 주방 냉장 음료 오렌지주스 · 냉장 유제품 우유가 있고, 장보기에서 냉장 기타 · 냉동 간식·얼음으로 바꿔 그은 두 줄 + 당근(정리 얼럿 2장).
///   `tidyMany` = 정리 얼럿 N장(`-tidyCount N`, 기본 20), `tidyLong` = 긴 칸 이름 한 장, `tidyEtc` = 앱에 없는 재료(곤드레나물) 한 장.
///   `tidySheet` = `정리` 시트 (`1918:47317`): 산 재료 6줄 + 칸 없는 재료 M개(`-tidyMissing M`, 기본 1). `-tidyCount N`이면 칸 있는 재료 N개,
///   `-tidyLongNames`면 30자 이름을 섞어요.
/// - `-openTidySheet`: 장보기 탭을 열면 바로 `정리・n`을 눌러요. `-tidySelected <수>` = 위에서부터 고른 채로,
///   `-tidyStep <번호>` = 칸 없는 재료 중 그 번호(0부터)의 칸 고르기(`1904:47441`)로 열어요.
/// - `-tidyPage <쪽>`: `-openShoppingTidy`로 띄운 얼럿을 그 쪽(1부터)까지 `원래 칸에 두기`로 넘겨요.
/// - `-openShoppingPicker <줄 번호>`: 그 줄(보이는 순서, 0부터)의 `칸 고르기` 시트를 띄워요.
/// - `-resetShoppingTips`: 빈 화면 툴팁 기록 · 정렬 기억 · 가져오기 시트 닫음 기록을 지워요.
/// - `-shoppingSort <written|category>`: 정렬을 그 값으로 저장하고 켜요.
/// - `-shoppingSwipeOpen <줄 번호>:<leading|trailing>`: 그 줄(보이는 순서, 0부터)의 밀기 버튼을 열어 둬요 (화면 캡처용).
/// - `-openShoppingSheet`: 장보기 탭을 열면 바로 `재료 보기` 시트를 띄워요.
/// - `-shoppingEdit <줄 번호|new>` + `-shoppingDraft <글자>`: 그 줄(또는 새 줄)을 쓰는 중으로 열고 글자를 넣어 둬요 (추천 목록 캡처용).
extension DebugLaunchOptions {
    static var shoppingSwipeOpen: (index: Int, leading: Bool)? {
        guard let raw = value(after: "-shoppingSwipeOpen") else { return nil }
        let parts = raw.split(separator: ":")
        guard let index = Int(parts.first ?? "") else { return nil }
        return (index, parts.count > 1 && parts[1] == "leading")
    }

    static var opensShoppingSheet: Bool { arguments.contains("-openShoppingSheet") }
    /// `-openShoppingTidy`: 장보기 탭을 열면 산 재료를 모두 정리하는 것으로 하고 얼럿을 띄워요 (정리 얼럿 캡처용, `-shoppingSeed tidyMove`와 같이).
    static var opensShoppingTidy: Bool { arguments.contains("-openShoppingTidy") }
    static var opensTidySheet: Bool { arguments.contains("-openTidySheet") }
    static var tidySheetInitial: TidySheetState.Initial {
        .init(selectedCount: value(after: "-tidySelected").flatMap { Int($0) } ?? 0,
              stepIndex: value(after: "-tidyStep").flatMap { Int($0) })
    }
    static var tidyPage: Int? { value(after: "-tidyPage").flatMap { Int($0) } }
    static var shoppingPickerRow: Int? { value(after: "-openShoppingPicker").flatMap { Int($0) } }
    static var shoppingEdit: String? { value(after: "-shoppingEdit") }
    static var shoppingDraft: String? { value(after: "-shoppingDraft") }

    static let sampleShoppingNames = ["당근", "토마토", "사과", "바나나", "브로콜리", "밀가루 (박력분)", "굴소스"]

    @MainActor
    static func applyShopping(to context: ModelContext) {
        let defaults = UserDefaults.standard
        if arguments.contains("-resetShoppingTips") {
            defaults.removeObject(forKey: ShoppingTooltipRecord.key)
            defaults.removeObject(forKey: ShoppingSortRecord.key)
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(ShoppingImportSheetDismissal.keyPrefix) {
                defaults.removeObject(forKey: key)
            }
        }
        if let sort = value(after: "-shoppingSort").flatMap(ShoppingRules.SortOrder.init(rawValue:)) {
            defaults.set(sort.rawValue, forKey: ShoppingSortRecord.key)
        }
        guard let seed = value(after: "-shoppingSeed") else { return }
        let store = ShoppingStore(context: context)
        let now = Date.now
        let lastWeek = MealWeek.previousStart(of: now).addingTimeInterval(3600)
        for item in store.items(inWeekOf: now) + store.items(inWeekOf: lastWeek) { context.delete(item) }
        try? context.save()
        func add(_ names: [String], at date: Date) -> [ShoppingItem] {
            names.enumerated().compactMap { index, name in
                try? store.add(name: name, at: date.addingTimeInterval(Double(index)))
            }
        }
        switch seed {
        case "list":
            _ = add(sampleShoppingNames, at: now)
        case "struck":
            let rows = add(sampleShoppingNames, at: now)
            for row in rows[1...4] { try? store.setBought(row, true) }
        case "stored":
            let rows = add(sampleShoppingNames, at: now)
            for row in rows[1...4] { try? store.setBought(row, true) }
            for row in rows[1...2] { row.storedAt = now }
            try? context.save()
        case "full":
            _ = add((1...ShoppingStore.maxItemsPerWeek).map { "재료 \($0)" }, at: now)
        case "long":
            _ = add(["할머니가 알려 주신 아주 특별한 김치 양념 재료 모음", "동네 시장 반찬"], at: now)
        case "lastWeek":
            let rows = add(["카레 가루", "우유", "계란"], at: lastWeek)
            if let milk = rows.dropFirst().first { try? store.setBought(milk, true, at: lastWeek) }
        case "picker", "pickerDone":
            let rows = add(["오렌지주스", "곤드레나물"], at: now)
            if seed == "pickerDone", let custom = rows.last {
                try? store.setCustomCompartment(custom, space: .freezer, compartment: "snacksIce")
            }
        case "tidyMove":
            let inventory = KitchenInventory(context: context)
            for (key, space, compartment) in [("orange_juice", SpaceKey.fridge, "drinks"), ("milk", .fridge, "dairyEgg")]
            where !SpaceKey.allCases.contains(where: { inventory.contains(ingredientKey: key, in: $0) }) {
                _ = try? inventory.add(ingredientKey: key, to: space, compartmentKey: compartment)
            }
            let rows = add(["오렌지주스", "우유", "당근"], at: now)
            let picks: [(SpaceKey, String)] = [(.fridge, "others"), (.freezer, "snacksIce")]
            for (row, pick) in zip(rows, picks) { try? store.setCustomCompartment(row, space: pick.0, compartment: pick.1) }
            for row in rows { try? store.setBought(row, true) }
        case "tidySheet":
            let named = ["당근", "토마토", "사과", "바나나", "브로콜리", "굴소스"]
            let count = value(after: "-tidyCount").flatMap { Int($0) } ?? named.count
            var ready = count <= named.count ? Array(named.prefix(count))
                : named + IngredientCatalog.bundled.ingredients.map(\.name).filter { !named.contains($0) }.prefix(count - named.count)
            let missingCount = value(after: "-tidyMissing").flatMap { Int($0) } ?? 1
            let samples = ["곤드레나물", "두메부추", "방아잎", "세발나물", "눈개승마", "어수리나물"]
            var missing = (0..<missingCount).map { $0 < samples.count ? samples[$0] : "나물 \($0 + 1)" }
            if arguments.contains("-tidyLongNames") {
                if ready.count > 1 { ready[1] = "할머니가 알려 주신 아주 특별한 김치 양념 재료 모음" }
                if !missing.isEmpty { missing[0] = "동네 시장에서 산 이름이 아주 긴 봄나물 한 바구니" }
            }
            for row in add(ready + missing, at: now) {
                if ready.contains(row.name), ShoppingStore.compartment(of: row) == nil {
                    try? store.setCustomCompartment(row, space: .seasoning, compartment: "pastesSauces")
                }
                try? store.setBought(row, true)
            }
        case "tidyEtc":
            // 앱에 없는 재료 정리 얼럿: 곤드레나물이 냉장 음료에 있고, 장보기에서 냉장 기타로 바꿔 그음 (시안 1791:36614와 같은 값).
            let inventory = KitchenInventory(context: context)
            if inventory.customItem(named: "곤드레나물", in: .fridge) == nil {
                _ = try? inventory.addCustom(name: "곤드레나물", space: .fridge, compartment: "drinks")
            }
            let rows = add(["곤드레나물"], at: now)
            for row in rows {
                try? store.setCustomCompartment(row, space: .fridge, compartment: "others")
                try? store.setBought(row, true)
            }
        case "tidyMany", "tidyLong":
            // 정리 얼럿 캡처: `tidyMany` = 냉장 재료 N개(`-tidyCount`, 기본 20, 오렌지주스 먼저)를 원래 칸에 두고 장보기에서 냉장 기타로 바꿔 그음.
            // `tidyLong` = 우유(냉장 유제품, 계란) → 실온 건어물, 말린 것 (긴 칸 이름 두 줄).
            let inventory = KitchenInventory(context: context)
            let catalog = IngredientCatalog.bundled
            let picks: [(IngredientCatalog.Ingredient, SpaceKey, String)]
            if seed == "tidyLong" {
                picks = catalog.ingredient(forKey: "milk").map { [($0, .pantry, "driedSeafood")] } ?? []
            } else {
                let count = value(after: "-tidyCount").flatMap { Int($0) } ?? 20
                let fridge = catalog.ingredients.filter { $0.space == SpaceKey.fridge.rawValue && $0.compartment != "others" }
                let ordered = fridge.filter { $0.key == "orange_juice" } + fridge.filter { $0.key != "orange_juice" }
                picks = ordered.prefix(count).map { ($0, .fridge, "others") }
            }
            for (ingredient, _, _) in picks
            where !SpaceKey.allCases.contains(where: { inventory.contains(ingredientKey: ingredient.key, in: $0) }) {
                _ = try? inventory.add(ingredientKey: ingredient.key, to: .fridge, compartmentKey: ingredient.compartment)
            }
            let rows = add(picks.map(\.0.name), at: now)
            for (row, pick) in zip(rows, picks) { try? store.setCustomCompartment(row, space: pick.1, compartment: pick.2) }
            for row in rows { try? store.setBought(row, true) }
        default: break
        }
    }
}
#endif
