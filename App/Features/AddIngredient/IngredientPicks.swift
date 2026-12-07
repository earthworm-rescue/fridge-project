import Foundation

/// 재료 추가 화면에서 지금 고른 재료 (재료 키). 고른 순서를 지켜요 — 칩 줄 · 넣는 순서가 이 순서예요.
struct IngredientPicks: Equatable {
    private(set) var keys: [String] = []

    init(_ keys: [String] = []) {
        for key in keys where !self.keys.contains(key) { self.keys.append(key) }
    }

    var count: Int { keys.count }
    var isEmpty: Bool { keys.isEmpty }

    func contains(_ key: String) -> Bool { keys.contains(key) }

    /// 없으면 맨 뒤에 넣고, 있으면 빼요.
    mutating func toggle(_ key: String) {
        if contains(key) { unpick(key) } else { keys.append(key) }
    }

    /// 칩 ✕ · 카드 다시 누름. 나머지 순서는 그대로예요.
    mutating func unpick(_ key: String) {
        keys.removeAll { $0 == key }
    }

    /// 고른 재료가 있는 공간 (카탈로그 공간 키) — 왼쪽 목록의 주황 점.
    func spaceKeys(in catalog: IngredientCatalog) -> Set<String> {
        Set(keys.compactMap { catalog.ingredient(forKey: $0)?.space })
    }

    /// `초기화`
    mutating func clear() { keys.removeAll() }

    /// Figma `898:54565` "2개 추가하기" / 0개는 `770:70384` "추가하기".
    var addButtonTitle: String { count >= 1 ? "\(count)개 추가하기" : "추가하기" }
}
