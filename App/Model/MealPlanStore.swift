import Foundation
import SwiftData

/// 식단표 줄을 넣고 · 바꾸고 · 지우는 규칙 (명세 5장 · 10장).
/// - 한 장 = 한 주(월요일 시작). 지난 장은 지우지 않고 데이터로 남겨요.
/// - 이름: 앞뒤 공백을 자르고, 비면 저장 안 함, 30자까지(넘으면 잘라요 — 화면 입력 칸은 31번째 글자부터 막아요).
/// - 한 장에 50줄까지 (안전 상한).
@MainActor
struct MealPlanStore {
    let context: ModelContext
    var calendar: Calendar = MealWeek.calendar()

    static let maxNameLength = 30
    static let maxRowsPerWeek = 50

    enum MealPlanError: Error, Equatable {
        case emptyName
        case pageFull
    }

    /// 카운터 "다 만든 요리 / 적은 요리" (명세 10-4).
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

    /// 저장할 이름. 비면 nil.
    static func normalizedName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maxNameLength))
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

    func counter(inWeekOf date: Date = .now) -> Counter {
        let list = entries(inWeekOf: date)
        return Counter(done: list.filter(\.isDone).count, total: list.count)
    }

    // MARK: 쓰기

    /// 이번 주 장 맨 아래에 한 줄 넣어요. 빈 이름 · 50줄이면 에러.
    @discardableResult
    func add(name: String, weekday: Int? = nil, dishKey: String? = nil, at date: Date = .now) throws -> MealPlanEntry {
        guard let name = Self.normalizedName(name) else { throw MealPlanError.emptyName }
        let list = entries(inWeekOf: date)
        guard list.count < Self.maxRowsPerWeek else { throw MealPlanError.pageFull }
        let entry = MealPlanEntry(
            weekKey: MealWeek.key(for: date, calendar: calendar),
            weekStart: MealWeek.start(of: date, calendar: calendar),
            name: name, dishKey: dishKey, weekday: Self.validWeekday(weekday),
            order: (list.map(\.order).max() ?? -1) + 1, createdAt: date)
        context.insert(entry)
        try context.save()
        return entry
    }

    /// 줄 다시 쓰기 (이름 · 요일). 이름을 바꾸면 직접 쓴 요리가 돼요(카탈로그 키를 지워요).
    func update(_ entry: MealPlanEntry, name: String, weekday: Int?, at date: Date = .now) throws {
        guard let name = Self.normalizedName(name) else { throw MealPlanError.emptyName }
        if name != entry.name { entry.dishKey = nil }
        entry.name = name
        entry.weekday = Self.validWeekday(weekday)
        entry.updatedAt = date
        try context.save()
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

    /// 이번 주로 아직 안 가져온, 지난주의 안 그은 줄 (지난주 순서).
    /// "가져왔다" = 이번 주 장에 `importedFromID`가 그 줄 `id`인 줄이 지금 있음.
    func pendingLastWeekEntries(now: Date = .now) -> [MealPlanEntry] {
        let lastWeekKey = MealWeek.key(for: MealWeek.previousStart(of: now, calendar: calendar), calendar: calendar)
        let imported = Set(entries(inWeekOf: now).compactMap(\.importedFromID))
        return entries(weekKey: lastWeekKey).filter { !$0.isDone && !imported.contains($0.id) }
    }

    /// 가져오기 카드를 보일지 (사용자 결정 2026-12-11): **이번 주 장이 비어 있고** 지난주에 안 그은 줄이 있을 때만.
    /// 카드를 닫았는지는 화면이 따로 봐요 (`MealImportCardDismissal`).
    func canImportLastWeek(now: Date = .now) -> Bool {
        entries(inWeekOf: now).isEmpty && !pendingLastWeekEntries(now: now).isEmpty
    }

    /// 지난주의 안 그은 줄을 이번 주 장 맨 아래로 복사해요 (순서 · 이름 · 요일 · 카탈로그 키 유지, 안 그은 상태).
    /// 이미 가져온 줄은 건너뛰어서 두 번 눌러도 겹치지 않아요. 50줄을 넘는 줄은 넣지 않아요.
    /// 지난주 장은 그대로 둬요. 넣은 줄을 돌려줘요.
    @discardableResult
    func importLastWeek(now: Date = .now) throws -> [MealPlanEntry] {
        let pending = pendingLastWeekEntries(now: now)
        let current = entries(inWeekOf: now)
        let room = max(0, Self.maxRowsPerWeek - current.count)
        guard !pending.isEmpty, room > 0 else { return [] }
        let weekKey = MealWeek.key(for: now, calendar: calendar)
        let weekStart = MealWeek.start(of: now, calendar: calendar)
        var order = (current.map(\.order).max() ?? -1) + 1
        var inserted: [MealPlanEntry] = []
        for source in pending.prefix(room) {
            let entry = MealPlanEntry(
                weekKey: weekKey, weekStart: weekStart, name: source.name, dishKey: source.dishKey,
                weekday: source.weekday, order: order, importedFromID: source.id, createdAt: now)
            context.insert(entry)
            inserted.append(entry)
            order += 1
        }
        try context.save()
        return inserted
    }
}
