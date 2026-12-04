import Foundation
import SwiftData

// CloudKit 동기화 규칙 (기능 명세 3-4):
// - 모든 속성은 기본값이 있거나 옵셔널
// - `@Attribute(.unique)` 쓰지 않음 → "한 공간에 같은 재료 하나"는 코드에서 지켜요 (`KitchenInventory`)
// - 관계는 옵셔널이고 반대쪽(inverse)이 있어요

/// 공간. 앱이 처음 켜질 때 카탈로그에서 한 번 넣어요 (`KitchenSeeder`).
@Model
final class KitchenSpace {
    var key: String = ""
    /// 표시 이름. 나중에 바꿀 수 있게 저장해요.
    var displayName: String = ""
    var sortIndex: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \KitchenCompartment.space)
    var compartments: [KitchenCompartment]? = []

    init(key: String, displayName: String, sortIndex: Int) {
        self.key = key
        self.displayName = displayName
        self.sortIndex = sortIndex
    }
}

/// 칸. `(spaceKey, key)` 짝으로 구분해요 (`meatFish`는 냉장에도 냉동에도 있어요).
@Model
final class KitchenCompartment {
    var spaceKey: String = ""
    var key: String = ""
    /// 표시 이름. 기본은 카탈로그 이름이고, 나중에 유저가 바꿀 수 있어요 (화면은 [나중]).
    var displayName: String = ""
    var sortIndex: Int = 0
    var space: KitchenSpace?

    init(spaceKey: String, key: String, displayName: String, sortIndex: Int) {
        self.spaceKey = spaceKey
        self.key = key
        self.displayName = displayName
        self.sortIndex = sortIndex
    }
}

/// 보유 재료. 같은 재료라도 공간이 다르면 다른 기록이에요 (결정 2026-12-02).
/// 이름·그림·셀 크기는 저장하지 않고 카탈로그에서 `ingredientKey`로 찾아요.
@Model
final class OwnedItem {
    var id: UUID = UUID()
    /// 카탈로그 재료 키. 직접 입력한 재료면 nil.
    var ingredientKey: String?
    /// 직접 입력한 재료 이름 (1차에는 안 씀, 자리만).
    var customName: String?
    var spaceKey: String = ""
    var compartmentKey: String = ""
    /// `Amount.rawValue`. 조미료 공간이면 항상 nil.
    var amount: String?
    /// 보유중이 된 시각. 장면 정렬("최근 담은 순")에 써요. 칸 옮기기로 바뀌지 않아요.
    var addedAt: Date = Date.now
    var updatedAt: Date = Date.now

    init(ingredientKey: String?, spaceKey: String, compartmentKey: String,
         amount: Amount?, addedAt: Date = .now) {
        self.id = UUID()
        self.ingredientKey = ingredientKey
        self.spaceKey = spaceKey
        self.compartmentKey = compartmentKey
        self.amount = amount?.rawValue
        self.addedAt = addedAt
        self.updatedAt = addedAt
    }

    var space: SpaceKey? { SpaceKey(rawValue: spaceKey) }

    var amountLevel: Amount? {
        get { amount.flatMap(Amount.init(rawValue:)) }
        set { amount = newValue?.rawValue }
    }

    var ingredient: IngredientCatalog.Ingredient? {
        ingredientKey.flatMap { IngredientCatalog.bundled.ingredient(forKey: $0) }
    }

    var displayName: String { ingredient?.name ?? customName ?? "" }

    /// VoiceOver: "이름, 양" (조미료는 이름만).
    var accessibilityText: String {
        if let amountLevel { return "\(displayName), \(amountLevel.label)" }
        return displayName
    }
}

/// 장보기 항목. `다 썼어요` → `장보기 목록에 추가하고 삭제`로 담겨요 (결정 2026-12-04).
/// 1차에는 데이터만 쌓이고 장보기 화면은 나중이에요. 같은 재료는 하나만 둬요 (코드에서 지킴).
@Model
final class ShoppingItem {
    var id: UUID = UUID()
    /// 카탈로그 재료 키. 직접 입력한 항목이면 nil.
    var ingredientKey: String?
    /// 담을 때의 표시 이름.
    var name: String = ""
    var addedAt: Date = Date.now

    init(ingredientKey: String?, name: String, addedAt: Date = .now) {
        self.id = UUID()
        self.ingredientKey = ingredientKey
        self.name = name
        self.addedAt = addedAt
    }
}
