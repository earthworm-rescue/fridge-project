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
/// - `-inMemoryStore`: 저장하지 않는 메모리 저장소로 켜요.
/// - `-showKitchenHitAreas`: 주방 메인 그림 위에 누르는 영역 테두리 · 이름을 그려요.
/// - `-openTab <kitchen|mealPlan|shopping>`: 켜자마자 그 앱 탭을 골라요.
/// - `-resetKitchenGuide`: 첫 방문 기록 · 요정 멘트 순서를 지워요 (켤 때 한 번, 저장돼요 — 다음엔 인자 없이 켜도 첫 방문).
/// - `-forceFirstVisit`: 멘트 순서는 두고 첫 방문 기록만 지워 첫 방문 안내로 켜요.
/// - `-skipFirstVisit`: 첫 방문을 마친 것으로 저장하고 켜요 (돌려 쓰는 멘트부터 봐요).
/// - `-kitchenScrollEnd`: 부엌 그림을 오른쪽 끝(전등 · 오븐 쪽)까지 민 채로 켜요.
/// - `-startNight`: 켜자마자 조명을 꺼 밤 장면으로 시작해요 (요정이 "쉿, 불 껐어요").
/// - `-showFirstVisitBubble <fridge|freezer|pantry|seasoning>`: 첫 방문 중 그 공간을 누른 모습(반짝임 · 말풍선)에서 멈춰요. 시트는 안 열려요 (화면 캡처용).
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
    static var showsKitchenHitAreas: Bool { arguments.contains("-showKitchenHitAreas") }
    static var firstVisitBubble: SpaceKey? { value(after: "-showFirstVisitBubble").flatMap(SpaceKey.init(rawValue:)) }
    static var openTab: AppTab? { value(after: "-openTab").flatMap(AppTab.init(rawValue:)) }

    /// 앱 실행마다 한 번만 적용해요 (`RootView`가 다시 만들어져도 지우지 않게).
    @MainActor private static var appliedKitchenGuide = false

    @MainActor
    static func applyKitchenGuide(to store: FairyGuideStore) {
        guard !appliedKitchenGuide else { return }
        appliedKitchenGuide = true
        if arguments.contains("-resetKitchenGuide") { store.reset() }
        if arguments.contains("-forceFirstVisit") { store.isFirstVisitComplete = false }
        if arguments.contains("-skipFirstVisit") { store.isFirstVisitComplete = true }
    }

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
