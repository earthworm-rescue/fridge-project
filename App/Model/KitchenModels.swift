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
    /// 양 0–100 (정수). 단계는 이 값에서 계산해요 (기능 명세 3-6). 양념 공간이면 항상 nil.
    /// 2026-12-07에 생긴 필드라 옛 기록은 nil이고, 켤 때 `KitchenSeeder.migrateAmountPercent`가 채워요.
    var amountPercent: Int?
    /// `Amount.rawValue` — `amountPercent`에서 계산해 함께 저장하는 값 (옛 기록 · 정렬 · 필터용).
    /// 직접 바꾸지 않고 `setAmountPercent`로 바꿔요. 양념 공간이면 항상 nil.
    var amount: String?
    /// 보유중이 된 시각. 장면 정렬("최근 담은 순")에 써요. 칸 옮기기로 바뀌지 않아요.
    var addedAt: Date = Date.now
    var updatedAt: Date = Date.now

    init(ingredientKey: String?, spaceKey: String, compartmentKey: String,
         amountPercent: Int?, addedAt: Date = .now) {
        self.id = UUID()
        self.ingredientKey = ingredientKey
        self.spaceKey = spaceKey
        self.compartmentKey = compartmentKey
        self.addedAt = addedAt
        self.updatedAt = addedAt
        setAmountPercent(amountPercent)
    }

    /// 양을 0–100으로 잘라 저장하고, 단계(`amount`)도 함께 계산해 저장해요. nil이면 둘 다 지워요.
    func setAmountPercent(_ percent: Int?) {
        let clamped = percent.map(Amount.clamp)
        amountPercent = clamped
        amount = clamped.map { Amount(percent: $0).rawValue }
    }

    var space: SpaceKey? { SpaceKey(rawValue: spaceKey) }

    /// 양 단계. `amountPercent`에서 계산하고, 없으면(옮기기 전 옛 기록) 저장된 `amount`.
    var amountLevel: Amount? {
        if let amountPercent { return Amount(percent: amountPercent) }
        return amount.flatMap(Amount.init(rawValue:))
    }

    var ingredient: IngredientCatalog.Ingredient? {
        ingredientKey.flatMap { IngredientCatalog.bundled.ingredient(forKey: $0) }
    }

    var displayName: String { ingredient?.name ?? customName ?? "" }

    /// VoiceOver: "이름, 양" (양념은 이름만).
    var accessibilityText: String {
        if let amountLevel { return "\(displayName), \(amountLevel.label)" }
        return displayName
    }
}

/// 장보기 영수증 한 줄 (명세 `docs/features/shopping.md` 5장).
/// 한 장 = 한 주 — 장은 따로 저장하지 않고 `weekKey`가 같은 줄의 묶음이에요 (식단표 `MealPlanEntry`와 같은 방식).
/// `다 썼어요` → `장보기 목록에 추가하고 삭제`로도 담겨요 (결정 2026-12-04 · 장보기 ⑦).
/// 분류 칸(냉장 · 냉동 · 실온 · 양념)은 이 줄의 칸(`customSpaceKey` · `customCompartmentKey`, `칸 고르기`로 정함)이 있으면
/// 그 공간, 없으면 `ingredientKey`로 카탈로그 공간을 보여요 (결정 2026-12-14 · 12-15, 앱 재료 줄도 12-15).
/// 2026-12-14에 `weekKey` 아래 필드가 생겼어요. 옛 줄(`weekKey` 빈 값)은 켤 때 `ShoppingStore.migrateLegacy`가 채워요.
@Model
final class ShoppingItem {
    var id: UUID = UUID()
    /// 카탈로그 재료 키. 추천 목록 · 똑같은 이름 · 담기로 채워요. 못 찾으면 nil (분류 칸 비움, `정리`에서 빠짐).
    var ingredientKey: String?
    /// 보이는 이름. 앞뒤 공백을 자르고 30자까지 (`ShoppingStore.normalizedName`). 빈 줄은 "".
    var name: String = ""
    /// 적은 · 담은 시각.
    var addedAt: Date = Date.now
    /// 이 줄이 속한 장(주)의 키. ISO 주 "2026-W50" (`MealWeek.key`).
    var weekKey: String = ""
    /// 그 주 월요일 0시.
    var weekStart: Date = Date.distantPast
    /// 적은 순서 (작은 값이 위). 정렬 바꾸기(분류별)와 상관없이 그대로예요.
    var order: Double = 0
    /// 연필로 그었는지 (샀어요).
    var isBought: Bool = false
    var boughtAt: Date?
    /// 손그림 선 모양 값. 그을 때 정하고, 가져오기 때 같이 복사해요.
    var strokeSeed: Int?
    /// `정리`로 내 주방에 넣은 시각. nil = 아직 안 넣음.
    var storedAt: Date?
    /// 지난주 가져오기로 옮긴 줄이면 원래 줄 `id`.
    var importedFromID: UUID?
    /// 이 줄의 칸 — `칸 고르기`로 정한 공간 키 (`정리` 때 그 칸에 넣어요). 2026-12-15에 생긴 필드(옛 줄 nil).
    /// 앱에 없는 재료(`ingredientKey` nil)는 고른 칸, 앱 재료는 이번 줄에만 바꾼 칸이에요(재료 기본 칸이면 nil — 결정 2026-12-15
    /// "이번 장보기 줄에만"). 이름을 다른 재료로 고치면 지워요.
    var customSpaceKey: String?
    /// 위와 같이 정한 칸 키.
    var customCompartmentKey: String?
    /// 바꿀 때마다 갱신 — 두 기기 충돌은 늦게 바꾼 쪽.
    var updatedAt: Date = Date.now

    init(ingredientKey: String?, name: String, addedAt: Date = .now,
         weekKey: String = "", weekStart: Date = .distantPast, order: Double = 0, importedFromID: UUID? = nil) {
        self.id = UUID()
        self.ingredientKey = ingredientKey
        self.name = name
        self.addedAt = addedAt
        self.weekKey = weekKey
        self.weekStart = weekStart
        self.order = order
        self.importedFromID = importedFromID
        self.updatedAt = addedAt
    }

    /// 넣은 줄 (`정리` 뒤 회색 `넣음`).
    var isStored: Bool { storedAt != nil }

    /// 칸 고르기로 정한 이 줄의 공간 (안 정했으면 nil — 앱 재료면 카탈로그 기본 칸을 써요).
    var customSpace: SpaceKey? {
        guard customCompartmentKey != nil else { return nil }
        return customSpaceKey.flatMap(SpaceKey.init(rawValue:))
    }
}
