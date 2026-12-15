import Foundation
import SwiftData

/// 카탈로그의 공간·칸을 SwiftData에 넣고, 동기화로 생긴 중복을 정리해요.
/// 여러 번 불러도 결과가 같아요 (다시 켜도, 동기화 뒤에도 늘어나지 않아요).
@MainActor
enum KitchenSeeder {
    /// 예전 카탈로그 기본 공간 이름 (공간 키 → 옛 이름들). 저장된 이름이 이 값이면 유저가 바꾼 게 아니라
    /// 예전 기본값이라, 지금 카탈로그 이름으로 바꿔요. 2026-12-07 `seasoning` 조미료 → 양념 (`docs/decisions.md`).
    static let retiredSpaceNames: [String: Set<String>] = ["seasoning": ["조미료"]]

    /// 저장된 공간 이름이 기본값(지금 카탈로그 이름 또는 예전 기본 이름)인지.
    static func isDefaultSpaceName(_ name: String, key: String, catalog: IngredientCatalog = .bundled) -> Bool {
        name == catalog.space(key)?.name || retiredSpaceNames[key]?.contains(name) == true
    }

    /// 저장된 공간 이름이 예전 기본 이름이면 지금 카탈로그 이름으로 바꿔요. 바꾼 개수를 돌려줘요.
    /// 유저가 바꾼 이름(예전 기본 이름이 아닌 값)은 그대로 둬요.
    @discardableResult
    static func renameRetiredSpaceNames(_ spaces: [KitchenSpace], catalog: IngredientCatalog = .bundled) -> Int {
        var renamed = 0
        for space in spaces where !space.isDeleted && retiredSpaceNames[space.key]?.contains(space.displayName) == true {
            guard let name = catalog.space(space.key)?.name, name != space.displayName else { continue }
            space.displayName = name
            renamed += 1
        }
        return renamed
    }

    /// 칸의 예전 기본 이름들: 지금 카탈로그 이름(`유제품, 계란`)의 `, `를 가운뎃점(`유제품·계란`, 처음 시드)과
    /// 붙인 쉼표(`유제품,계란`, 2026-12-15 첫 쉼표 결정)로 바꾼 값. 저장된 칸 이름이 이 값이면 유저가 바꾼 게 아니라
    /// 예전 기본값이라 지금 이름으로 바꿔요 (결정 2026-12-15 "쉼표 후 띄어쓰기").
    static func retiredCompartmentNames(spaceKey: String, key: String, catalog: IngredientCatalog = .bundled) -> Set<String> {
        guard let name = catalog.space(spaceKey)?.compartments.first(where: { $0.key == key })?.name,
              name.contains(", ") else { return [] }
        return [name.replacingOccurrences(of: ", ", with: "·"), name.replacingOccurrences(of: ", ", with: ",")]
    }

    /// 저장된 칸 이름이 기본값(지금 카탈로그 이름 또는 예전 기본 이름)인지.
    static func isDefaultCompartmentName(_ name: String, spaceKey: String, key: String,
                                         catalog: IngredientCatalog = .bundled) -> Bool {
        name == catalog.space(spaceKey)?.compartments.first(where: { $0.key == key })?.name
            || retiredCompartmentNames(spaceKey: spaceKey, key: key, catalog: catalog).contains(name)
    }

    /// 저장된 칸 이름이 예전 기본 이름이면 지금 카탈로그 이름으로 바꿔요. 유저가 바꾼 이름은 그대로. 바꾼 개수를 돌려줘요.
    @discardableResult
    static func renameRetiredCompartmentNames(_ compartments: [KitchenCompartment],
                                              catalog: IngredientCatalog = .bundled) -> Int {
        var renamed = 0
        for compartment in compartments where !compartment.isDeleted
            && retiredCompartmentNames(spaceKey: compartment.spaceKey, key: compartment.key, catalog: catalog)
                .contains(compartment.displayName) {
            guard let name = catalog.space(compartment.spaceKey)?.compartments.first(where: { $0.key == compartment.key })?.name
            else { continue }
            compartment.displayName = name
            renamed += 1
        }
        return renamed
    }

    /// 없는 공간·칸만 넣어요. 이미 있으면 표시 이름(유저가 바꾼 값일 수 있음)은 건드리지 않아요.
    /// 단, 공간 이름이 예전 기본 이름(`retiredSpaceNames`)이면 지금 카탈로그 이름으로 바꿔요.
    static func seed(_ catalog: IngredientCatalog = .bundled, into context: ModelContext) throws {
        var spaces = try context.fetch(FetchDescriptor<KitchenSpace>())
        let compartments = try context.fetch(FetchDescriptor<KitchenCompartment>())
        var existing = Set(compartments.map { "\($0.spaceKey).\($0.key)" })

        for (spaceIndex, catalogSpace) in catalog.spaces.enumerated() {
            let space: KitchenSpace
            if let found = spaces.first(where: { $0.key == catalogSpace.key }) {
                space = found
            } else {
                space = KitchenSpace(key: catalogSpace.key, displayName: catalogSpace.name, sortIndex: spaceIndex)
                context.insert(space)
                spaces.append(space)
            }
            for (index, catalogCompartment) in catalogSpace.compartments.enumerated() {
                let id = "\(catalogSpace.key).\(catalogCompartment.key)"
                guard !existing.contains(id) else { continue }
                let compartment = KitchenCompartment(spaceKey: catalogSpace.key, key: catalogCompartment.key,
                                                     displayName: catalogCompartment.name, sortIndex: index)
                context.insert(compartment)
                compartment.space = space
                existing.insert(id)
            }
        }
        renameRetiredSpaceNames(spaces, catalog: catalog)
        renameRetiredCompartmentNames(compartments, catalog: catalog)
        // 다른 공간에 매달려 있는 칸이 있으면 바로잡아요.
        for compartment in compartments where compartment.space?.key != compartment.spaceKey {
            compartment.space = spaces.first { $0.key == compartment.spaceKey }
        }
        try context.save()
    }

    /// 두 기기가 따로 시드하거나 같은 재료를 넣으면 CloudKit 동기화 뒤 중복이 생겨요
    /// (CloudKit은 고유 제약을 못 써요). 하나만 남기고 지워요.
    /// - 공간·칸: 같은 키 중 하나를 남겨요 (표시 이름이 기본값과 다른 쪽 = 유저가 바꾼 쪽 우선).
    /// - 보유 재료: 같은 공간 · 같은 재료 중 `addedAt`이 빠른 쪽을 남겨요 (임시, `docs/decisions.md`).
    @discardableResult
    static func removeDuplicates(_ catalog: IngredientCatalog = .bundled, in context: ModelContext) throws -> Int {
        var removed = 0

        let compartments = try context.fetch(FetchDescriptor<KitchenCompartment>())
        for (_, group) in Dictionary(grouping: compartments, by: { "\($0.spaceKey).\($0.key)" }) where group.count > 1 {
            let keep = group.first {
                !isDefaultCompartmentName($0.displayName, spaceKey: $0.spaceKey, key: $0.key, catalog: catalog)
            } ?? group[0]
            for extra in group where extra !== keep {
                context.delete(extra)
                removed += 1
            }
        }

        let spaces = try context.fetch(FetchDescriptor<KitchenSpace>())
        for (_, group) in Dictionary(grouping: spaces, by: \.key) where group.count > 1 {
            let keep = group.first { !isDefaultSpaceName($0.displayName, key: $0.key, catalog: catalog) } ?? group[0]
            for extra in group where extra !== keep {
                // 지우는 공간의 칸이 같이 지워지지 않게 남길 공간으로 옮겨요.
                for compartment in extra.compartments ?? [] where !compartment.isDeleted {
                    compartment.space = keep
                }
                extra.compartments = []
                context.delete(extra)
                removed += 1
            }
        }

        // 예전 버전 기기에서 동기화로 들어온 옛 기본 이름(예: 조미료)도 바로 바꿔요.
        let renamed = renameRetiredSpaceNames(try context.fetch(FetchDescriptor<KitchenSpace>()), catalog: catalog)
            + renameRetiredCompartmentNames(try context.fetch(FetchDescriptor<KitchenCompartment>()), catalog: catalog)

        let items = try context.fetch(FetchDescriptor<OwnedItem>())
        let catalogItems = items.filter { $0.ingredientKey != nil }
        for (_, group) in Dictionary(grouping: catalogItems, by: { "\($0.spaceKey).\($0.ingredientKey ?? "")" }) where group.count > 1 {
            let sorted = group.sorted { $0.addedAt < $1.addedAt }
            for extra in sorted.dropFirst() {
                context.delete(extra)
                removed += 1
            }
        }

        // 예전 버전 기기에서 동기화로 들어온 옛 3단계 양 기록도 바로 값으로 채워요.
        let migrated = try migrateAmountPercent(in: context, save: false)

        if removed > 0 || renamed > 0 || migrated > 0 { try context.save() }
        return removed
    }

    /// 옛 기록 옮기기 (기능 명세 3-6, 2026-12-07): `amountPercent`가 nil인데 `amount`가 있으면
    /// `low` 20 · `normal` 50 · `plenty` 85로 채워요. 양념 기록은 건드리지 않아요.
    /// 이미 값이 있는 기록은 그대로라 여러 번 불러도 같아요. 채운 개수를 돌려줘요.
    @discardableResult
    static func migrateAmountPercent(in context: ModelContext, save: Bool = true) throws -> Int {
        let descriptor = FetchDescriptor<OwnedItem>(predicate: #Predicate { $0.amountPercent == nil && $0.amount != nil })
        var migrated = 0
        for item in try context.fetch(descriptor) {
            guard item.space?.tracksAmount ?? false,
                  let old = item.amount.flatMap(Amount.init(rawValue:)) else { continue }
            item.setAmountPercent(old.migratedPercent)
            migrated += 1
        }
        if save, migrated > 0 { try context.save() }
        return migrated
    }

    /// 앱을 켤 때 한 번: 중복 정리(옛 양 기록 옮기기 포함) → 없는 것 채우기.
    static func bootstrap(_ context: ModelContext) {
        do {
            try removeDuplicates(in: context)
            try seed(into: context)
        } catch {
            print("[KitchenSeeder] 시드 실패: \(error)")
        }
    }
}
