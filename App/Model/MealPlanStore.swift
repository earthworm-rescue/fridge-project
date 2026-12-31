import Foundation
import SwiftData

/// 식단표 줄을 넣고 · 바꾸고 · 지우는 규칙 (명세 5장 · 10장).
/// - 한 장 = 한 주(월요일 시작). 지난 장은 지우지 않고 데이터로 남겨요.
/// - 이름: 앞뒤 공백을 자르고 30자까지(넘으면 잘라요 — 화면 입력 칸은 31번째 글자부터 막아요).
///   이름 없는 빈 줄도 남겨요 — 메모장처럼 (2026-12-11 사용자 실기기 결정). 빈 줄은 카운터에서 빼요.
/// - 한 장에 요리(이름 있는 줄) 99개까지 (`maxDishesPerWeek`, 사용자 결정 2026-12-12 50 → 99). 카운터와 같은 기준이라
///   빈 줄은 세지 않아요 (2026-12-12 휴대폰 버그 "요리 99개를 못 넣음" — 빈 줄 7개가 자리를 먹어 92개에서 멈췄어요).
///   빈 줄까지 센 줄 수는 따로 안전 상한 `maxLinesPerWeek`(198, 임시)만 둬요.
@MainActor
struct MealPlanStore {
    let context: ModelContext
    var calendar: Calendar = MealWeek.calendar()
    /// 보고 있는 장(주)의 날짜. 있으면 새 줄은 지금 시각과 상관없이 그 주에 넣어요 — 일요일 자정을 넘겨 적어도 보던 장에 남게 (결정 2026-12-28).
    /// 만든 · 고친 시각은 그대로 진짜 시각이에요.
    var page: Date?

    static let maxNameLength = 30
    /// 한 주(한 장)에 적을 수 있는 요리 수 = 이름 있는 줄 수 (카운터 "적은 요리"와 같아요). 빈 줄은 안 세요.
    /// 앱에서 이 값 하나만 써요 (저장 · 요리 추천 담기 한도 · 링 · 토스트 문구 · return 나누기).
    nonisolated static let maxDishesPerWeek = 99
    /// 빈 줄까지 센 한 장의 줄 수 안전 상한 (임시, 2026-12-12) — 빈 줄만 끝없이 생기지 않게. 요리 99개 + 빈 줄 99개.
    nonisolated static let maxLinesPerWeek = maxDishesPerWeek * 2

    enum MealPlanError: Error, Equatable {
        case pageFull
    }

    /// 카운터 "다 만든 요리 / 적은 요리" (명세 10-4). 이름 없는 빈 줄은 세지 않아요.
    struct Counter: Equatable, Sendable {
        let done: Int
        let total: Int
        var isAllDone: Bool { total > 0 && done == total }
    }

    /// 지운 줄을 되돌릴 때 쓰는 값 (실행취소 토스트).
    struct RemovedEntry: Equatable, Sendable {
        let id: UUID
        let weekKey: String
        let weekStart: Date
        let name: String
        let dishKey: String?
        let weekday: Int?
        let isDone: Bool
        let doneAt: Date?
        let strokeSeed: Int?
        let order: Double
        let importedFromID: UUID?
        let createdAt: Date
    }

    // MARK: 규칙

    /// 저장할 이름: 앞뒤 공백 · 줄바꿈을 자르고 30자까지. 비면 "" (빈 줄).
    static func normalizedName(_ raw: String) -> String {
        String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    /// 카운터에 세는 줄인지 — 이름이 있는 줄만.
    static func counts(_ entry: MealPlanEntry) -> Bool { !entry.name.isEmpty }

    /// 줄 목록의 카운터 (빈 줄 빼고).
    static func counter(for list: [MealPlanEntry]) -> Counter {
        let named = list.filter(counts)
        return Counter(done: named.filter(\.isDone).count, total: named.count)
    }

    /// 쓰는 중 카운터 — 쓰는 줄은 저장된 이름 대신 **입력 칸 글자**로 세요 (사용자 결정 2026-12-14 "글자를 다 지운 줄은 카운터에서 바로 뺌").
    /// - `editingID`: 고쳐 쓰는 줄 id (새 줄이면 nil). `draft`: 입력 칸 글자. `includesNewLine`: 아직 저장 안 한 새 줄을 쓰는 중.
    /// 그은 줄은 고쳐 쓸 수 없어서 쓰는 줄은 늘 안 그은 줄로 세요.
    static func counter(for list: [MealPlanEntry], editingID: UUID?, draft: String, includesNewLine: Bool) -> Counter {
        let others = list.filter { $0.id != editingID }
        let base = counter(for: others)
        let writing = (editingID != nil && list.contains { $0.id == editingID }) || includesNewLine
        let named = writing && !normalizedName(draft).isEmpty ? 1 : 0
        return Counter(done: base.done, total: base.total + named)
    }

    /// 이름 있는 줄(요리) 수 — 99개 상한에 세는 수.
    static func dishCount(_ list: [MealPlanEntry]) -> Int { list.filter(counts).count }

    /// 더 적을 수 없는 장: 요리 99개, 또는 빈 줄까지 198줄.
    static func isFull(_ list: [MealPlanEntry]) -> Bool {
        dishCount(list) >= maxDishesPerWeek || list.count >= maxLinesPerWeek
    }

    /// 요일 1(월)–7(일)만 남겨요. 그 밖은 nil.
    static func validWeekday(_ weekday: Int?) -> Int? {
        guard let weekday, (1...7).contains(weekday) else { return nil }
        return weekday
    }

    // MARK: 읽기

    /// `date`가 속한 주의 줄, 적은 순서.
    func entries(inWeekOf date: Date = .now) -> [MealPlanEntry] {
        entries(weekKey: MealWeek.key(for: date, calendar: calendar))
    }

    func entries(weekKey: String) -> [MealPlanEntry] {
        let descriptor = FetchDescriptor<MealPlanEntry>(
            predicate: #Predicate { $0.weekKey == weekKey },
            sortBy: [SortDescriptor(\.order), SortDescriptor(\.createdAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// `id`인 줄 (없으면 nil — 실행취소 때 그사이 지워진 줄).
    func entry(id: UUID) -> MealPlanEntry? {
        var descriptor = FetchDescriptor<MealPlanEntry>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func counter(inWeekOf date: Date = .now) -> Counter {
        Self.counter(for: entries(inWeekOf: date))
    }

    // MARK: 쓰기

    /// 이번 주 장에 한 줄 넣어요. `after`가 있으면 그 줄 바로 아래, 없으면 맨 아래.
    /// 이름이 비어도 넣어요(빈 줄). 이름 있는 줄은 요리가 99개면, 빈 줄은 줄이 198개면 에러.
    @discardableResult
    func add(name: String, weekday: Int? = nil, dishKey: String? = nil, after: MealPlanEntry? = nil,
             at date: Date = .now) throws -> MealPlanEntry {
        let week = page ?? date
        let list = entries(inWeekOf: week)
        guard list.count < Self.maxLinesPerWeek else { throw MealPlanError.pageFull }
        if !Self.normalizedName(name).isEmpty, Self.dishCount(list) >= Self.maxDishesPerWeek { throw MealPlanError.pageFull }
        let order: Double
        if let after, let index = list.firstIndex(where: { $0.id == after.id }) {
            // 바로 아랫줄과의 가운데 (아랫줄이 없으면 +1).
            let next = list.dropFirst(index + 1).first(where: { $0.order > after.order })
            order = next.map { (after.order + $0.order) / 2 } ?? after.order + 1
        } else {
            order = (list.map(\.order).max() ?? -1) + 1
        }
        let entry = MealPlanEntry(
            weekKey: MealWeek.key(for: week, calendar: calendar),
            weekStart: MealWeek.start(of: week, calendar: calendar),
            name: Self.normalizedName(name), dishKey: dishKey, weekday: Self.validWeekday(weekday),
            order: order, createdAt: date)
        context.insert(entry)
        try context.save()
        return entry
    }

    /// "선택한 메뉴 보기"에서 체크로 옮긴 결과.
    struct MoveResult: Equatable {
        /// 넣은 요리 수.
        let inserted: Int
        /// 요리가 다 차서(`maxDishesPerWeek`) 넣지 못한 요리 (담은 순서).
        let skipped: [DishCatalog.Dish]
        /// 넣은 줄 ID (담은 순서 = 공책 위에서 아래 순서). 도착 강조 · 실행취소가 써요 (사용자 결정 2026-12-13 A안).
        var insertedIDs: [UUID] = []
    }

    /// 담은 요리를 넣을 자리(`order`)를 정해요 — 순수 계산 (사용자 결정 2026-12-12 "적힌 줄 아래 이어서").
    /// - 마지막으로 **이름이 적힌 줄** 바로 아래부터, 담은 순서대로 한 줄에 하나씩.
    /// - 적힌 줄 사이 · 아래의 빈 줄은 건너뛰거나 채우지 않고 그대로 둬요 (아래 빈 줄은 새 줄 밑으로 밀려요) — 임시.
    /// - 적힌 줄이 없으면 맨 위부터.
    /// - 요리(이름 있는 줄)가 `maxDishes`를, 빈 줄까지 센 줄이 `maxLines`를 넘지 않게, 넘치는 요리는 자리를 주지 않아요
    ///   (돌려주는 수가 `count`보다 적어요). 빈 줄은 요리 수에 안 세요.
    /// - Parameter rows: 지금 줄들 (위에서 아래 순서) — `order`와 이름이 있는지.
    static func insertionOrders(rows: [(order: Double, named: Bool)], count: Int,
                                maxDishes: Int = maxDishesPerWeek, maxLines: Int = maxLinesPerWeek) -> [Double] {
        let named = rows.filter(\.named).count
        let fits = max(0, min(count, maxDishes - named, maxLines - rows.count))
        guard fits > 0 else { return [] }
        let lastNamed = rows.lastIndex(where: { $0.named })
        let lower: Double
        let upper: Double?
        if let lastNamed {
            lower = rows[lastNamed].order
            upper = rows.indices.contains(lastNamed + 1) ? rows[lastNamed + 1].order : nil
        } else if let first = rows.first {
            // 적힌 줄이 없으면 맨 위(첫 빈 줄 위)부터.
            lower = first.order - Double(fits + 1)
            upper = first.order
        } else {
            lower = -1
            upper = nil
        }
        guard let upper, upper > lower else {
            return (1...fits).map { lower + Double($0) }
        }
        let step = (upper - lower) / Double(fits + 1)
        return (1...fits).map { lower + step * Double($0) }
    }

    /// 담은 요리를 이번 주 장에 옮겨요 ("선택한 메뉴 보기" 체크). 카탈로그 키와 함께, 요일 없이.
    /// 자리는 `insertionOrders` — 마지막 적힌 줄 아래부터 담은 순서대로. `maxDishesPerWeek`줄을 넘는 요리는 넣지 않고 `skipped`로 돌려줘요.
    @discardableResult
    func moveDishes(_ dishes: [DishCatalog.Dish], at date: Date = .now) throws -> MoveResult {
        let week = page ?? date
        let list = entries(inWeekOf: week)
        let orders = Self.insertionOrders(rows: list.map { (order: $0.order, named: Self.counts($0)) }, count: dishes.count)
        let weekKey = MealWeek.key(for: week, calendar: calendar)
        let weekStart = MealWeek.start(of: week, calendar: calendar)
        var ids: [UUID] = []
        for (offset, order) in orders.enumerated() {
            let dish = dishes[offset]
            // 같은 시각이면 `order`로만 줄이 서요. 담은 순서가 흔들리지 않게 1ms씩 늦춰요.
            let entry = MealPlanEntry(weekKey: weekKey, weekStart: weekStart, name: Self.normalizedName(dish.name),
                                      dishKey: dish.key, weekday: nil, order: order,
                                      createdAt: date.addingTimeInterval(Double(offset) / 1000))
            context.insert(entry)
            ids.append(entry.id)
        }
        if !orders.isEmpty { try context.save() }
        return MoveResult(inserted: orders.count, skipped: Array(dishes.dropFirst(orders.count)), insertedIDs: ids)
    }

    /// 줄 다시 쓰기 (이름 · 요일). 이름을 바꾸면 직접 쓴 요리가 돼요(카탈로그 키를 지워요). 이름을 다 지우면 빈 줄로 남아요.
    /// 빈 줄에 이름을 쓰면 요리가 하나 늘어서, 이미 99개면 에러 (화면은 꽉 찬 장의 빈 줄을 고쳐 쓰지 못하게 막아요).
    func update(_ entry: MealPlanEntry, name: String, weekday: Int?, at date: Date = .now) throws {
        let name = Self.normalizedName(name)
        if entry.name.isEmpty, !name.isEmpty,
           Self.dishCount(entries(weekKey: entry.weekKey)) >= Self.maxDishesPerWeek {
            throw MealPlanError.pageFull
        }
        if name != entry.name { entry.dishKey = nil }
        entry.name = name
        entry.weekday = Self.validWeekday(weekday)
        entry.updatedAt = date
        try context.save()
    }

    /// 쓰는 중인 줄을 그 자리에서 저장해요 — 키보드는 그대로 (앱이 뒤로 갈 때, 사용자 결정 2026-12-11:
    /// 쓰다가 앱을 강제로 꺼도 한글 조합 중인 글자 말고는 잃지 않게).
    /// - `entry`가 있으면(고쳐 쓰는 줄) 이름 · 요일을 바꿔요.
    /// - 없으면(새 줄) 글자나 요일이 있을 때만 맨 아래에 넣고 그 줄을 돌려줘요 — 화면은 이제 그 줄을 고쳐 쓰는 걸로 바꿔요
    ///   (다음에 또 저장해도 줄이 두 번 생기지 않게). 아무것도 없으면 `nil`.
    @discardableResult
    func saveDraft(_ entry: MealPlanEntry?, name: String, weekday: Int?, at date: Date = .now) throws -> MealPlanEntry? {
        if let entry {
            try update(entry, name: name, weekday: weekday, at: date)
            return entry
        }
        guard !Self.normalizedName(name).isEmpty || Self.validWeekday(weekday) != nil else { return nil }
        return try add(name: name, weekday: weekday, at: date)
    }

    /// 연필로 긋기(true) · 지우개로 선 지우기(false).
    func setDone(_ entry: MealPlanEntry, _ done: Bool, at date: Date = .now) throws {
        guard entry.isDone != done else { return }
        entry.isDone = done
        entry.doneAt = done ? date : nil
        entry.strokeSeed = done ? Int.random(in: 0..<Int(Int32.max)) : nil
        entry.updatedAt = date
        try context.save()
    }

    /// 실행취소: 지우개로 지운 선을 그 전 모습(같은 그은 시각 · 같은 선 모양)으로 되돌려요.
    func restoreDone(_ entry: MealPlanEntry, doneAt: Date?, strokeSeed: Int?, at date: Date = .now) throws {
        entry.isDone = true
        entry.doneAt = doneAt ?? date
        entry.strokeSeed = strokeSeed ?? Int.random(in: 0..<Int(Int32.max))
        entry.updatedAt = date
        try context.save()
    }

    /// 줄 지우기. 되돌리기 값을 돌려줘요.
    @discardableResult
    func delete(_ entry: MealPlanEntry) throws -> RemovedEntry {
        let removed = RemovedEntry(
            id: entry.id, weekKey: entry.weekKey, weekStart: entry.weekStart, name: entry.name,
            dishKey: entry.dishKey, weekday: entry.weekday, isDone: entry.isDone, doneAt: entry.doneAt,
            strokeSeed: entry.strokeSeed, order: entry.order, importedFromID: entry.importedFromID,
            createdAt: entry.createdAt)
        context.delete(entry)
        try context.save()
        return removed
    }

    /// 실행취소: 지운 줄을 같은 자리 · 같은 값으로 되돌려요.
    @discardableResult
    func restore(_ removed: RemovedEntry, at date: Date = .now) throws -> MealPlanEntry {
        let entry = MealPlanEntry(
            weekKey: removed.weekKey, weekStart: removed.weekStart, name: removed.name,
            dishKey: removed.dishKey, weekday: removed.weekday, order: removed.order,
            importedFromID: removed.importedFromID, createdAt: removed.createdAt)
        entry.id = removed.id
        entry.isDone = removed.isDone
        entry.doneAt = removed.doneAt
        entry.strokeSeed = removed.strokeSeed
        entry.updatedAt = date
        context.insert(entry)
        try context.save()
        return entry
    }

    // MARK: 지난주 요리 가져오기 (명세 10-2)

    /// 이번 주로 아직 안 가져온, 지난주의 안 그은 줄 (지난주 순서). 이름 없는 빈 줄은 가져오지 않아요.
    /// "가져왔다" = 이번 주 장에 `importedFromID`가 그 줄 `id`인 줄이 지금 있음.
    func pendingLastWeekEntries(now: Date = .now) -> [MealPlanEntry] {
        let lastWeekKey = MealWeek.key(for: MealWeek.previousStart(of: now, calendar: calendar), calendar: calendar)
        let imported = Set(entries(inWeekOf: now).compactMap(\.importedFromID))
        return entries(weekKey: lastWeekKey).filter { !$0.isDone && !$0.name.isEmpty && !imported.contains($0.id) }
    }

    /// 가져오기 카드를 보일지 (사용자 결정 2026-12-11): **이번 주 장이 비어 있고** 지난주에 안 그은 줄이 있을 때만.
    /// 그 주 카드가 끝났는지(× · 가져오기 · 요리 저장)는 화면이 따로 봐요 (`MealImportCardRecord`).
    func canImportLastWeek(now: Date = .now) -> Bool {
        Self.isBlankPage(entries(inWeekOf: now)) && !pendingLastWeekEntries(now: now).isEmpty
    }

    /// "빈 장": 이름 있는 줄이 하나도 없음 — 이름 없는 빈 줄(태그만 있는 줄 포함)만 있어도 빈 장으로 봐요
    /// (임시 결정 2026-12-11, `docs/decisions.md` 미정). 카운터와 같은 기준(`counts`).
    static func isBlankPage(_ list: [MealPlanEntry]) -> Bool {
        !list.contains(where: counts)
    }

    /// 요리(이름 있는 줄)가 하나도 없는 장이면 남은 빈 줄을 모두 지워 처음처럼 완전히 빈 장으로 돌려요
    /// (사용자 결정 2026-12-14 "요리를 다 지워 빈 줄만 남은 장은 처음처럼"). 요리가 하나라도 있으면 아무것도 안 해요.
    /// 키보드를 닫을 때, 그리고 키보드 없이(지우개 · 줄 밀기 · VoiceOver) 지운 뒤 불러요 (2026-12-14 "모두 추천대로").
    /// 지운 줄 수를 돌려줘요.
    @discardableResult
    func clearBlankPage(inWeekOf date: Date = .now) throws -> Int {
        let list = entries(inWeekOf: date)
        guard !list.isEmpty, Self.isBlankPage(list) else { return 0 }
        for entry in list { context.delete(entry) }
        try context.save()
        return list.count
    }

    /// 지난주의 안 그은 줄을 이번 주 장 맨 아래로 복사해요 (순서 · 이름 · 카탈로그 키 유지, 안 그은 상태).
    /// 요일은 가져오지 않고 모두 요일 미정이에요 (사용자 결정 2026-12-30).
    /// 이번 주 장에 요리 없이 빈 줄만 있으면 빈 줄은 먼저 지워요(`clearBlankPage`).
    /// 이미 가져온 줄은 건너뛰어서 두 번 눌러도 겹치지 않아요. 요리 `maxDishesPerWeek`개(빈 줄까지 `maxLinesPerWeek`줄)를 넘는 줄은 넣지 않아요.
    /// 지난주 장은 그대로 둬요. 넣은 줄을 돌려줘요.
    /// `ids`: 시트에서 고른 지난주 줄들 (nil = 모두). 고르는 사이 지워지거나 다 만든 줄은 빠져요.
    @discardableResult
    func importLastWeek(ids: Set<UUID>? = nil, now: Date = .now) throws -> [MealPlanEntry] {
        let pending = pendingLastWeekEntries(now: now).filter { ids?.contains($0.id) ?? true }
        guard !pending.isEmpty else { return [] }
        // 빈 장에 남은 빈 줄은 먼저 지워요 — 가져온 요리 위에 빈 줄이 남지 않게 (사용자 결정 2026-12-14).
        try clearBlankPage(inWeekOf: now)
        let current = entries(inWeekOf: now)
        let room = max(0, min(Self.maxDishesPerWeek - Self.dishCount(current), Self.maxLinesPerWeek - current.count))
        guard room > 0 else { return [] }
        let weekKey = MealWeek.key(for: now, calendar: calendar)
        let weekStart = MealWeek.start(of: now, calendar: calendar)
        var order = (current.map(\.order).max() ?? -1) + 1
        var inserted: [MealPlanEntry] = []
        for source in pending.prefix(room) {
            let entry = MealPlanEntry(
                weekKey: weekKey, weekStart: weekStart, name: source.name, dishKey: source.dishKey,
                weekday: nil, order: order, importedFromID: source.id, createdAt: now)
            context.insert(entry)
            inserted.append(entry)
            order += 1
        }
        try context.save()
        return inserted
    }
}
