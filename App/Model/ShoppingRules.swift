import Foundation

/// 장보기 순수 계산 (명세 `docs/features/shopping.md` 3 · 4 · 5장). 화면 · 저장소와 떨어져 있어 테스트로 확인해요.
enum ShoppingRules {
    // MARK: 분류 (4-2)

    /// 이름을 비교할 모양: 공백을 모두 빼요.
    static func compact(_ text: String) -> String {
        text.filter { !$0.isWhitespace }
    }

    /// 끝의 괄호 부분을 뺀 이름. 예: "밀가루 (박력분)" → "밀가루 ". 괄호가 끝에 없으면 그대로.
    static func strippingTrailingParentheses(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix(")") || trimmed.hasSuffix("）"),
              let open = trimmed.lastIndex(where: { $0 == "(" || $0 == "（" }) else { return text }
        return String(trimmed[..<open])
    }

    /// 고르지 않고 저장한 이름의 재료 — 공백을 모두 빼고 끝 괄호를 뺀 뒤 재료 이름과 **똑같을 때만** (결정 ② A).
    /// 이름이 같은 재료가 둘이면 카탈로그 앞쪽(냉장 먼저)을 써요 (임시, 명세 4-2).
    static func exactMatch(_ name: String, in catalog: IngredientCatalog) -> IngredientCatalog.Ingredient? {
        let target = compact(strippingTrailingParentheses(name))
        guard !target.isEmpty else { return nil }
        return catalog.ingredients.first { compact($0.name) == target }
    }

    /// 쓰는 중 추천 (결정 ② · 미정 17 · 20): 한 글자부터, 이름 앞부분이 같은 재료 먼저 → 이름 안에 들어 있는 재료, 최대 `limit`개.
    /// 비교는 공백을 뺀 모양으로 해요. 같은 무리 안 순서는 이름 가나다순, 이름이 같으면 카탈로그 순서(냉장 먼저) — 개발 임시.
    static func suggestions(for query: String, in catalog: IngredientCatalog,
                            limit: Int = 5) -> [IngredientCatalog.Ingredient] {
        let key = compact(query)
        guard !key.isEmpty, limit > 0 else { return [] }
        var prefix: [(Int, IngredientCatalog.Ingredient)] = []
        var contains: [(Int, IngredientCatalog.Ingredient)] = []
        for (index, ingredient) in catalog.ingredients.enumerated() {
            let name = compact(ingredient.name)
            if name.hasPrefix(key) {
                prefix.append((index, ingredient))
            } else if name.contains(key) {
                contains.append((index, ingredient))
            }
        }
        func ordered(_ list: [(Int, IngredientCatalog.Ingredient)]) -> [IngredientCatalog.Ingredient] {
            list.sorted { a, b in
                if a.1.name != b.1.name { return a.1.name < b.1.name }
                return a.0 < b.0
            }.map(\.1)
        }
        return Array((ordered(prefix) + ordered(contains)).prefix(limit))
    }

    // MARK: 분류 칸 · 정렬 (3-4 · 4-10)

    /// 분류별 순서: 냉장 · 냉동 · 실온 · 양념.
    static let spaceOrder: [SpaceKey] = [.fridge, .freezer, .pantry, .seasoning]

    /// 재료 키의 공간 (분류 칸). 카탈로그에 없으면 nil.
    static func space(of ingredientKey: String?, in catalog: IngredientCatalog = .bundled) -> SpaceKey? {
        guard let ingredientKey, let ingredient = catalog.ingredient(forKey: ingredientKey) else { return nil }
        return SpaceKey(rawValue: ingredient.space)
    }

    /// 보이는 순서 (기기에 기억, `shopping.sortOrder`).
    enum SortOrder: String, CaseIterable, Sendable {
        /// 적은 순서 (기본).
        case written
        /// 분류별.
        case category

        var toggled: SortOrder { self == .written ? .category : .written }

        /// VoiceOver 값 — 머리 제목의 괄호 속 말과 같아요 ("정렬, 등록순" / "정렬, 카테고리순").
        var spokenName: String { self == .written ? "등록순" : "카테고리순" }

        /// 목록 머리 제목: 기본 `ITEM(등록순)`, 분류별 `ITEM(카테고리순)` (결정 29b8f19, 사용자 "그렇게 해").
        /// 글꼴은 머리 그대로 IBM Plex Mono 12 (한글은 시스템 대체 글꼴 — Figma와 같음).
        var headerTitle: String { "ITEM(\(spokenName))" }
    }

    /// 정렬할 줄 하나 (순수 계산용).
    struct SortKey: Equatable, Sendable {
        var id: UUID
        var order: Double
        var space: SpaceKey?
        var isBlank: Bool
    }

    /// 보이는 순서의 ID. 적은 순서는 `order` 그대로 (받은 순서). 분류별은 냉장 · 냉동 · 실온 · 양념 → 분류 없는 줄 → 빈 줄,
    /// 같은 무리 안은 적은 순서 (임시 · 명세 4-10). 줄 데이터의 `order`는 바꾸지 않아요.
    static func displayOrder(_ rows: [SortKey], by sort: SortOrder) -> [UUID] {
        guard sort == .category else { return rows.map(\.id) }
        func rank(_ row: SortKey) -> Int {
            if row.isBlank { return spaceOrder.count + 1 }
            guard let space = row.space, let index = spaceOrder.firstIndex(of: space) else { return spaceOrder.count }
            return index
        }
        return rows.enumerated().sorted { a, b in
            let ra = rank(a.element), rb = rank(b.element)
            if ra != rb { return ra < rb }
            return a.offset < b.offset
        }.map(\.element.id)
    }

    // MARK: 수량 줄 · 정리 수 (3-2 · 3-3)

    /// 세는 데 쓰는 줄 모양.
    struct CountRow: Equatable, Sendable {
        var isNamed: Bool
        var isBought: Bool
        var isStored: Bool
        var hasCategory: Bool
    }

    /// `** QTY : NEED n ITEM, BUY n ITEM.` — NEED = 이름 있는 줄, BUY = 그은 줄(넣은 줄 포함) (결정 미정 22).
    static func quantity(_ rows: [CountRow]) -> (need: Int, buy: Int) {
        let named = rows.filter(\.isNamed)
        return (named.count, named.filter(\.isBought).count)
    }

    /// `정리・n`의 n = 그었고 · 아직 안 넣었고 · 분류가 있는 줄 수 (3-3).
    static func tidyCount(_ rows: [CountRow]) -> Int {
        rows.filter { $0.isNamed && $0.isBought && !$0.isStored && $0.hasCategory }.count
    }

    // MARK: 아스키 그림 (3-2 · 8)

    /// 이번 주 그림 번호 — 주마다 다음 그림, 같은 주엔 같은 그림 (저장 없음). `weekStart` = 그 주 월요일 0시.
    /// 기준 월요일(2026-01-05)에서 몇 주 지났는지로 셈해요.
    static func asciiArtIndex(weekStart: Date, count: Int, calendar: Calendar = MealWeek.calendar()) -> Int {
        guard count > 0 else { return 0 }
        let reference = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5)) ?? .distantPast
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reference),
                                           to: calendar.startOfDay(for: weekStart)).day ?? 0
        let weeks = Int((Double(days) / 7).rounded(.down))
        return ((weeks % count) + count) % count
    }
}
