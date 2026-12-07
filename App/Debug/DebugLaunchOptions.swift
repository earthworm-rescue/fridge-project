#if DEBUG
import Foundation
import SwiftData

/// 개발·QA용 실행 인자 (Debug 빌드에서만).
/// - `-seedSampleItems`: 냉장 재료를 지우고 샘플 재료를 칸마다 넣어요 (유제품·계란 7개 → 장면 6개 · 뱃지 7).
/// - `-removeItem <재료 키>`: `-seedSampleItems` 뒤 그 재료를 냉장에서 빼요 (예: `milk` → 유제품·계란 6개).
/// - `-openSpace <fridge|freezer|pantry|seasoning>`: 켜자마자 그 공간 시트를 열어요.
/// - `-selectItem <재료 키>`: 공간 시트를 열 때 그 재료를 선택해 정보 바를 띄워요.
/// - `-showUsedUpDialog`: `-selectItem`과 같이 쓰면 그 재료의 `다 썼어요` 확인 창을 바로 띄워요.
/// - `-openAddIngredient`: 공간 시트를 열고 바로 재료 추가 화면으로 가요. `-browseSpace <공간>`으로 왼쪽 목록을 골라요.
/// - `-pickIngredients <키,키,...>`: 재료 추가 화면을 열 때 그 재료들을 이 순서로 골라 둬요 (예: `sliced_cheese,egg`).
/// - `-showAddedToast`: 재료 추가 화면에 "이미 추가한 재료예요." 토스트를 띄워 둬요 (사라지지 않음, 스크린샷용).
/// - `-inMemoryStore`: 저장하지 않는 메모리 저장소로 켜요.
/// - `-showKitchenHitAreas`: 주방 메인 그림 위에 누르는 영역 테두리 · 이름을 그려요.
/// - `-openTab <kitchen|mealPlan|shopping>`: 켜자마자 그 앱 탭을 골라요.
enum DebugLaunchOptions {
    static var arguments: [String] { ProcessInfo.processInfo.arguments }

    static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var openSpace: SpaceKey? { value(after: "-openSpace").flatMap(SpaceKey.init(rawValue:)) }
    static var selectItemKey: String? { value(after: "-selectItem") }
    static var opensAddIngredient: Bool { arguments.contains("-openAddIngredient") }
    static var browseSpace: SpaceKey? { value(after: "-browseSpace").flatMap(SpaceKey.init(rawValue:)) }
    static var pickIngredientKeys: [String] {
        (value(after: "-pickIngredients") ?? "").split(separator: ",").map(String.init)
    }
    static var showsAddedToast: Bool { arguments.contains("-showAddedToast") }
    static var showsKitchenHitAreas: Bool { arguments.contains("-showKitchenHitAreas") }
    static var openTab: AppTab? { value(after: "-openTab").flatMap(AppTab.init(rawValue:)) }

    /// (재료 키, 양) — 앞쪽이 최근에 넣은 것.
    static let sampleFridgeItems: [(String, Amount)] = [
        ("milk", .normal), ("unsalted_butter", .plenty), ("egg", .low), ("sliced_cheese", .normal),
        ("yogurt_cup", .plenty), ("cream_cheese", .low), ("pizza_cheese", .normal),
        ("water", .plenty), ("cola", .normal), ("orange_juice", .low),
        ("beef", .normal), ("pork", .low), ("sausage", .plenty),
        ("tofu", .normal), ("kimchi", .plenty),
        ("green_onion", .normal), ("carrot", .low), ("tomato", .plenty), ("broccoli", .normal),
    ]

    @MainActor
    static func apply(to context: ModelContext) {
        guard arguments.contains("-seedSampleItems") else { return }
        let inventory = KitchenInventory(context: context)
        for item in inventory.items(in: .fridge) { context.delete(item) }
        let now = Date.now
        for (index, sample) in sampleFridgeItems.enumerated() {
            let date = now.addingTimeInterval(-Double(index) * 60)
            if let item = try? inventory.add(ingredientKey: sample.0, to: .fridge, at: date) {
                item.amountLevel = sample.1
            }
        }
        if let key = value(after: "-removeItem") {
            for item in inventory.items(in: .fridge) where item.ingredientKey == key { context.delete(item) }
        }
        try? context.save()
    }
}
#endif
