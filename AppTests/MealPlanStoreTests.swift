import Foundation
import SwiftData
import Testing
@testable import Fridge

@MainActor
@Suite("Meal plan data")
struct MealPlanStoreTests {
    @Test("일요일 자정을 넘겨도 보던 주에 넣어요: 새 줄 · 이어 쓰기 · 담기. 이미 있던 요리는 안 옮기고, 완료 · 실행취소도 그 주예요")
    func pageWeekAfterMidnight() throws {
        let calendar = MealWeek.calendar()
        let monday = MealWeek.start(of: Date(timeIntervalSince1970: 1_798_000_000), calendar: calendar)
        let page = monday.addingTimeInterval(-60), after = monday.addingTimeInterval(60)
        let container = Persistence.memoryContainer()
        let store = MealPlanStore(context: container.mainContext, page: page)
        let old = try store.add(name: "김밥", weekday: 7, at: page)
        let draft = try #require(try store.saveDraft(nil, name: "우", weekday: 7, at: after))
        _ = try store.saveDraft(draft, name: "우동", weekday: 7, at: after)
        _ = try store.add(name: "잡채", weekday: nil, after: old, at: after)
        #expect(MealPlanView.returnOnNewLine(name: "나물", weekday: nil, in: store, at: after) == .nextLine)
        #expect(try store.moveDishes(Array(DishCatalog.bundled.dishes.prefix(1)), at: after).inserted == 1)
        let rows = store.entries(inWeekOf: page)
        #expect(rows.prefix(4).map(\.name) == ["김밥", "잡채", "우동", "나물"] && rows.count == 5)
        #expect(Set(rows.map(\.weekStart)) == [MealWeek.start(of: page, calendar: calendar)])
        #expect(draft.createdAt == after) // 시각은 진짜 시각
        try store.setDone(old, true, at: after)
        #expect(store.counter(inWeekOf: page) == .init(done: 1, total: 5))
        try store.restore(store.delete(old), at: after)
        #expect(store.entries(inWeekOf: page).count == 5 && store.entries(inWeekOf: after).isEmpty)
    }

    let container: ModelContainer
    let context: ModelContext
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    /// 이번 주: 2026-12-07(월)–13(일). 지난주: 11-30–12-06.
    let now: Date
    let lastWeek: Date

    init() {
        container = Persistence.memoryContainer()
        context = ModelContext(container)
        store = MealPlanStore(context: context, calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
        lastWeek = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9))!
    }

    @Test("이름: 앞뒤 공백 자름 · 빈 줄도 남김(메모장) · 30자까지")
    func nameRules() throws {
        #expect(MealPlanStore.normalizedName("  김치찌개 \n") == "김치찌개")
        #expect(MealPlanStore.normalizedName("   ") == "")
        let blank = try store.add(name: " ", at: now)
        #expect(blank.name == "")
        #expect(MealPlanStore.maxNameLength == 30)
        let long = String(repeating: "가", count: 35)
        let entry = try store.add(name: long, at: now)
        #expect(entry.name.count == 30)
        try store.update(entry, name: "", weekday: 2, at: now)
        #expect(entry.name == "")
        #expect(entry.weekday == 2)
        #expect(store.entries(inWeekOf: now).count == 2)
    }

    @Test("빈 줄은 카운터에서도 · 요리 99개 상한에서도 빼요")
    func blankRowsCounterAndCap() throws {
        _ = try store.add(name: "", at: now)
        #expect(store.counter(inWeekOf: now) == .init(done: 0, total: 0))
        let a = try store.add(name: "카레", at: now)
        _ = try store.add(name: "", weekday: 3, at: now)
        try store.setDone(a, true, at: now)
        #expect(store.counter(inWeekOf: now) == .init(done: 1, total: 1))
        #expect(store.counter(inWeekOf: now).isAllDone)
        // 빈 줄이 아무리 많아도 요리는 99개까지 들어가요 (2026-12-12 휴대폰 버그: 빈 줄 7개 때문에 92개에서 멈춤).
        for _ in 0..<10 { try store.add(name: "", at: now) }
        for i in 0..<98 { try store.add(name: "요리\(i)", at: now) }
        #expect(store.counter(inWeekOf: now).total == 99)
        #expect(MealPlanStore.isFull(store.entries(inWeekOf: now)))
        #expect(throws: MealPlanStore.MealPlanError.pageFull) { try store.add(name: "하나 더", at: now) }
        #expect(store.counter(inWeekOf: now).total == 99)
    }

    @Test("요리 99개면 빈 줄에 이름을 써도 안 들어가요 · 빈 줄 그대로 · 이름 바꾸기는 돼요")
    func blankRowCannotBecome100th() throws {
        let blank = try store.add(name: "", at: now)
        var named: [MealPlanEntry] = []
        for i in 0..<99 { named.append(try store.add(name: "요리\(i)", at: now)) }
        #expect(throws: MealPlanStore.MealPlanError.pageFull) { try store.update(blank, name: "백번째", weekday: nil, at: now) }
        #expect(blank.name == "")
        try store.update(named[0], name: "바꾼 이름", weekday: 2, at: now)
        #expect(store.counter(inWeekOf: now).total == 99)
    }

    @Test("쓰기 + return으로 요리 정확히 99개 (사이사이 빈 줄 return 포함) · 99번째에서 멈춰요")
    func typingReturnReaches99() throws {
        // 휴대폰 녹화(2026-12-12): 글자 한두 개 + return을 빠르게 — 가끔 빈 줄에서 return이 눌려 빈 줄이 생겨요.
        var dishes = 0
        var step = 0
        var stayed: MealPlanEntry?
        while stayed == nil {
            step += 1
            #expect(step < 300)
            let typed = step % 8 == 0 ? "" : "r\(step)"
            // 글자 끝 return (현재 줄이 맨 아래 새 줄) — 화면 `submit`과 같은 규칙.
            let action = MealLineEditing.returnPressed(current: .init(name: typed, weekday: nil), selection: typed.count..<typed.count,
                                                       dishCount: dishes + (typed.isEmpty ? 0 : 1))
            #expect(action == .newLineBelow)
            switch MealPlanView.returnOnNewLine(name: typed, weekday: nil, in: store, at: now) {
            case .nextLine: if !typed.isEmpty { dishes += 1 }
            case .stay(let saved): stayed = saved; dishes += 1
            case nil: Issue.record("저장 안 됨 \(step)"); return
            }
        }
        let list = store.entries(inWeekOf: now)
        #expect(MealPlanStore.dishCount(list) == 99)
        #expect(list.count > 99)  // 빈 줄도 있어요.
        #expect(stayed?.name == list.last?.name)
        // 꽉 찬 뒤: 새 줄 없음 · 나누기 없음 · 빈 줄 고쳐 쓰기 막힘.
        #expect(MealPlanView.returnOnNewLine(name: "100", weekday: nil, in: store, at: now) == nil)
        #expect(MealLineEditing.returnPressed(current: .init(name: "찜닭샐러드"), selection: 2..<2, dishCount: 99) == .keep)
        #expect(MealPlanView.blocksBlankRow(list))
        #expect(!MealPlanView.blocksBlankRow(Array(list.dropLast())))
    }

    @Test("빈 줄까지 센 안전 상한 198줄")
    func lineSafetyCap() throws {
        #expect(MealPlanStore.maxLinesPerWeek == 198)
        for _ in 0..<198 { try store.add(name: "", at: now) }
        #expect(MealPlanStore.isFull(store.entries(inWeekOf: now)))
        #expect(throws: MealPlanStore.MealPlanError.pageFull) { try store.add(name: "", at: now) }
        #expect(throws: MealPlanStore.MealPlanError.pageFull) { try store.add(name: "카레", at: now) }
    }

    @Test("return: 고쳐 쓰던 줄 바로 아래에 새 줄을 끼워요")
    func insertAfter() throws {
        let a = try store.add(name: "a", at: now)
        let c = try store.add(name: "c", at: now)
        let b = try store.add(name: "", after: a, at: now)
        let d = try store.add(name: "d", after: c, at: now)
        let first: [PersistentIdentifier] = store.entries(inWeekOf: now).map(\.persistentModelID)
        let firstExpected: [PersistentIdentifier] = [a, b, c, d].map(\.persistentModelID)
        #expect(first == firstExpected)
        let b2 = try store.add(name: "b2", after: b, at: now)
        let second: [PersistentIdentifier] = store.entries(inWeekOf: now).map(\.persistentModelID)
        let secondExpected: [PersistentIdentifier] = [a, b, b2, c, d].map(\.persistentModelID)
        #expect(second == secondExpected)
    }

    @Test("지난주의 빈 줄은 가져오지 않아요")
    func importSkipsBlankRows() throws {
        _ = try store.add(name: "", at: lastWeek)
        _ = try store.add(name: "카레", at: lastWeek)
        #expect(store.pendingLastWeekEntries(now: now).map(\.name) == ["카레"])
    }

    @Test("줄은 적은 순서 · 요일은 1–7만 · 이 주 장에 들어가요")
    func addAndOrder() throws {
        let a = try store.add(name: "카레", weekday: 1, at: now)
        _ = try store.add(name: "김치찌개", weekday: 9, dishKey: "kimchi_jjigae", at: now.addingTimeInterval(60))
        _ = try store.add(name: "카레", weekday: 4, at: now.addingTimeInterval(120)) // 같은 요리 두 번 허용
        let list = store.entries(inWeekOf: now)
        #expect(list.map(\.name) == ["카레", "김치찌개", "카레"])
        #expect(list.map(\.weekday) == [1, nil, 4])
        #expect(list[1].source == .catalog(dishKey: "kimchi_jjigae"))
        #expect(a.source == .typed)
        #expect(a.weekKey == "2026-W50")
        #expect(store.entries(inWeekOf: lastWeek).isEmpty)
    }

    @Test("앱이 뒤로 갈 때 쓰던 줄 저장: 새 줄은 한 번만 생기고, 다음 저장은 그 줄을 고쳐요")
    func saveDraftInPlace() throws {
        // 아무것도 안 쓴 새 줄은 남기지 않아요.
        #expect(try store.saveDraft(nil, name: "  ", weekday: nil, at: now) == nil)
        #expect(store.entries(inWeekOf: now).isEmpty)
        // 새 줄 → 넣고, 그 줄을 돌려줘요.
        let saved = try #require(try store.saveDraft(nil, name: "된장찌", weekday: 2, at: now))
        // 계속 쓰다가 또 뒤로 가면 같은 줄을 고쳐요 (두 줄이 되지 않아요).
        let again = try store.saveDraft(saved, name: "된장찌개", weekday: 2, at: now)
        #expect(again?.id == saved.id)
        let list = store.entries(inWeekOf: now)
        #expect(list.count == 1)
        #expect(list.first?.name == "된장찌개")
        #expect(list.first?.weekday == 2)
        // 요일만 고른 새 줄도 남아요.
        #expect(try store.saveDraft(nil, name: "", weekday: 5, at: now) != nil)
    }

    @Test("다시 쓰기: 이름을 바꾸면 직접 쓴 요리가 돼요")
    func updateClearsDishKey() throws {
        let e = try store.add(name: "김치찌개", dishKey: "kimchi_jjigae", at: now)
        try store.update(e, name: "김치찌개", weekday: 2, at: now)
        #expect(e.dishKey == "kimchi_jjigae")
        try store.update(e, name: "참치김치찌개", weekday: 2, at: now.addingTimeInterval(5))
        #expect(e.dishKey == nil)
        #expect(e.updatedAt == now.addingTimeInterval(5))
    }

    @Test("카운터: 다 만든 요리 / 적은 요리, 긋기 · 풀기")
    func counter() throws {
        #expect(store.counter(inWeekOf: now) == .init(done: 0, total: 0))
        let a = try store.add(name: "a", at: now)
        let b = try store.add(name: "b", at: now)
        try store.setDone(a, true, at: now)
        #expect(a.doneAt == now)
        #expect(a.strokeSeed != nil)
        #expect(store.counter(inWeekOf: now) == .init(done: 1, total: 2))
        try store.setDone(b, true, at: now)
        #expect(store.counter(inWeekOf: now).isAllDone)
        try store.setDone(a, false, at: now)
        #expect(a.doneAt == nil)
        #expect(store.counter(inWeekOf: now) == .init(done: 1, total: 2))
    }

    @Test("지우개로 지운 선 실행취소: 같은 그은 시각 · 같은 선 모양으로")
    func restoreDone() throws {
        let entry = try store.add(name: "카레", at: now)
        try store.setDone(entry, true, at: now)
        let doneAt = entry.doneAt, seed = entry.strokeSeed
        #expect(seed != nil)
        try store.setDone(entry, false, at: now)
        #expect(entry.strokeSeed == nil)
        try store.restoreDone(entry, doneAt: doneAt, strokeSeed: seed, at: now)
        #expect(entry.isDone && entry.doneAt == doneAt && entry.strokeSeed == seed)
        #expect(store.counter(inWeekOf: now) == .init(done: 1, total: 1))
    }

    @Test("99줄 안전 상한")
    func cap() throws {
        #expect(MealPlanStore.maxDishesPerWeek == 99)
        for i in 0..<MealPlanStore.maxDishesPerWeek { try store.add(name: "요리\(i)", at: now) }
        #expect(throws: MealPlanStore.MealPlanError.pageFull) { try store.add(name: "하나 더", at: now) }
        // 다음 주 장은 따로
        _ = try store.add(name: "다음주", at: now.addingTimeInterval(7 * 86_400))
    }

    @Test("지우기 · 실행취소는 같은 자리로")
    func deleteRestore() throws {
        _ = try store.add(name: "a", at: now)
        let b = try store.add(name: "b", weekday: 3, at: now)
        _ = try store.add(name: "c", at: now)
        let removed = try store.delete(b)
        #expect(store.entries(inWeekOf: now).map(\.name) == ["a", "c"])
        try store.restore(removed, at: now)
        #expect(store.entries(inWeekOf: now).map(\.name) == ["a", "b", "c"])
        #expect(store.entries(inWeekOf: now)[1].weekday == 3)
    }

    @Test("지우개 한 번 끌기로 지운 여러 줄: 토스트 하나, 실행취소는 모두 같은 자리 · 같은 값으로 (사용자 결정 2026-12-12)")
    func eraseManyUndoAll() throws {
        _ = try store.add(name: "a", at: now)
        let b = try store.add(name: "b", weekday: 3, at: now)
        _ = try store.add(name: "c", at: now)
        let d = try store.add(name: "d", at: now)
        try store.setDone(d, true, at: now)
        let seed = d.strokeSeed
        let e = try store.add(name: "e", at: now)
        // 판정 순서대로 지워요 (아래 줄을 먼저 지운 경우 포함).
        var changes: [MealUndo] = []
        for entry in [d, b, e] { changes.append(.deleted(try store.delete(entry))) }
        #expect(store.entries(inWeekOf: now).map(\.name) == ["a", "c"])
        let toast = MealToast(erasing: changes)
        #expect(CountText.visible(toast.message) == "요리 3개를 삭제했어요.")
        #expect(toast.icon == .trash)
        MealUndo.undoAll(toast.undo, in: store)
        let back = store.entries(inWeekOf: now)
        #expect(back.map(\.name) == ["a", "b", "c", "d", "e"])
        #expect(back[1].weekday == 3)
        #expect(back[3].isDone)
        #expect(back[3].strokeSeed == seed)
    }

    @Test("지우개 토스트 문구: 한 줄은 지금 문구 그대로, 여러 줄은 \"요리 n개를 삭제했어요.\"")
    func eraseToastCopy() throws {
        #expect(MealPlanView.erasedMessage(count: 1) == "요리를 삭제했어요.")
        #expect(CountText.visible(MealPlanView.erasedMessage(count: 2)) == "요리 2개를 삭제했어요.")
        #expect(MealPlanView.erasedMessage(deleted: 0, restored: 1) == "안 만든 상태로 되돌렸어요.")
        #expect(CountText.visible(MealPlanView.erasedMessage(deleted: 0, restored: 3)) == "요리 3개를 안 만든 상태로 되돌렸어요.")
        #expect(CountText.visible(MealPlanView.erasedMessage(deleted: 2, restored: 1)) == "요리 2개를 삭제하고 1개를 되돌렸어요.")
        // 그림: 되돌리기만 하면 되돌리기, 삭제가 섞이면 삭제 토스트와 같은 휴지통 (결정 2026-12-28).
        let removed = MealUndo.deleted(try store.delete(try store.add(name: "b", at: now)))
        let restored = MealUndo.restored(UUID(), doneAt: now, strokeSeed: 1)
        #expect(MealToast(erasing: [removed], restoring: [restored]).icon == .trash)
        #expect(MealToast(erasing: [], restoring: [restored]).icon == .change)
        guard case .recolored = MealToast(erasing: [], restoring: [restored]).itemIcon else { Issue.record("위 화살표가 흰색이 아니에요"); return }
        let one = MealToast(erasing: [.deleted(try store.delete(try store.add(name: "a", at: now)))])
        let single = MealToast(undoing: one.undo)
        #expect(one.message == single.message)
        #expect(one.icon == single.icon)
        #expect(one.undo == single.undo)
    }

    @Test("지난주 요리 가져오기: 안 그은 줄만 순서대로, 요일은 모두 미정, 지난 장은 그대로 (2026-12-30)")
    func importLastWeek() throws {
        _ = try store.add(name: "카레", weekday: 1, at: lastWeek)
        let done = try store.add(name: "다 만든 것", at: lastWeek)
        try store.setDone(done, true, at: lastWeek)
        _ = try store.add(name: "김치찌개", weekday: 5, dishKey: "kimchi_jjigae", at: lastWeek)

        #expect(store.canImportLastWeek(now: now))
        let inserted = try store.importLastWeek(now: now)
        #expect(inserted.count == 2)
        let list = store.entries(inWeekOf: now)
        #expect(list.map(\.name) == ["카레", "김치찌개"])
        #expect(list.allSatisfy { $0.weekday == nil })
        #expect(store.entries(inWeekOf: lastWeek).map(\.weekday) == [1, nil, 5])
        // 이미 가져와 요일을 정한 요리는 다시 가져와도 그대로예요.
        list[0].weekday = 3
        try store.importLastWeek(now: now)
        #expect(store.entries(inWeekOf: now).map(\.weekday) == [3, nil])
        #expect(list.map(\.dishKey) == [nil, "kimchi_jjigae"])
        #expect(list.allSatisfy { !$0.isDone && $0.weekKey == "2026-W50" })
        #expect(store.entries(inWeekOf: lastWeek).count == 3)
    }

    @Test("두 번 눌러도 겹치지 않고, 가져올 게 없으면 카드가 없어요")
    func importIdempotent() throws {
        #expect(!store.canImportLastWeek(now: now)) // 지난주가 비었음
        let done = try store.add(name: "다 만든 것", at: lastWeek)
        try store.setDone(done, true, at: lastWeek)
        #expect(!store.canImportLastWeek(now: now)) // 다 그었음
        _ = try store.add(name: "카레", at: lastWeek)
        try store.importLastWeek(now: now)
        #expect(!store.canImportLastWeek(now: now))
        #expect(try store.importLastWeek(now: now).isEmpty)
        #expect(store.entries(inWeekOf: now).map(\.name) == ["카레"])
        // 지난주에 새 줄이 생겨도(다른 기기) 이번 주 장이 비어 있지 않으니 카드는 없어요. 함수로는 그 줄만 가져와요.
        _ = try store.add(name: "부대찌개", at: lastWeek.addingTimeInterval(60))
        #expect(!store.canImportLastWeek(now: now))
        #expect(try store.importLastWeek(now: now).map(\.name) == ["부대찌개"])
    }

    @Test("고른 요리만 지난주 순서대로 — 나머지는 지난주 장에 그대로, 고르는 사이 다 만들거나 지운 줄은 빠져요")
    func importPicked() throws {
        let rows = try (0..<5).map { try store.add(name: "지난\($0)", weekday: $0 + 1, at: lastWeek.addingTimeInterval(Double($0))) }
        let ids = Set([rows[4], rows[0], rows[2], rows[3]].map(\.id))
        try store.setDone(rows[2], true, at: lastWeek)
        try store.delete(rows[3])
        #expect(try store.importLastWeek(ids: [], now: now).isEmpty)
        #expect(try store.importLastWeek(ids: ids, now: now).map(\.name) == ["지난0", "지난4"])
        #expect(try store.importLastWeek(ids: ids, now: now).isEmpty) // 두 번 눌러도 한 번
        #expect(store.entries(inWeekOf: now).allSatisfy { $0.weekday == nil })
        #expect(store.entries(inWeekOf: lastWeek).map(\.name) == ["지난0", "지난1", "지난2", "지난4"])
        #expect(store.pendingLastWeekEntries(now: now).map(\.name) == ["지난1"])
    }

    @Test("가져오기 카드는 이번 주 장이 비어 있을 때만 (사용자 결정 2026-12-11)")
    func importCardOnlyOnEmptyPage() throws {
        _ = try store.add(name: "카레", at: lastWeek)
        #expect(store.canImportLastWeek(now: now))
        let mine = try store.add(name: "이번주에 쓴 것", at: now)
        #expect(!store.canImportLastWeek(now: now))
        try store.delete(mine)
        #expect(store.canImportLastWeek(now: now))
    }

    @Test("빈 줄(태그만 있는 줄 포함)만 있는 장도 빈 장 — 가져오기 카드가 떠요 (임시 결정 2026-12-11)")
    func importCardOnBlankRowsOnlyPage() throws {
        _ = try store.add(name: "카레", at: lastWeek)
        _ = try store.add(name: "", at: now)
        _ = try store.add(name: "", weekday: 3, at: now)
        #expect(MealPlanStore.isBlankPage(store.entries(inWeekOf: now)))
        #expect(store.canImportLastWeek(now: now))
        let named = try store.add(name: "김치", at: now)
        #expect(!MealPlanStore.isBlankPage(store.entries(inWeekOf: now)))
        #expect(!store.canImportLastWeek(now: now))
        try store.delete(named)
        // 가져오면 남은 빈 줄은 먼저 지워져 가져온 요리만 남고 (사용자 결정 2026-12-14), 그다음엔 카드가 없어요.
        #expect(try store.importLastWeek(now: now).map(\.name) == ["카레"])
        #expect(store.entries(inWeekOf: now).map(\.name) == ["카레"])
        #expect(!store.canImportLastWeek(now: now))
    }

    @Test("가져오기 카드를 닫으면 그 주엔 다시 안 나와요")
    func importCardDismissal() {
        let defaults = UserDefaults(suiteName: "MealImportCardDismissalTests")!
        defaults.removePersistentDomain(forName: "MealImportCardDismissalTests")
        let record = MealImportCardRecord(defaults: defaults)
        #expect(!record.isFinished(weekKey: "2026-W50"))
        record.finish(weekKey: "2026-W50")
        #expect(record.isFinished(weekKey: "2026-W50"))
        #expect(!record.isFinished(weekKey: "2026-W51"))
        defaults.removePersistentDomain(forName: "MealImportCardDismissalTests")
    }

    @Test("가져오기도 요리 99개를 넘지 않아요")
    func importRespectsCap() throws {
        for i in 0..<3 { _ = try store.add(name: "지난\(i)", at: lastWeek) }
        for i in 0..<(MealPlanStore.maxDishesPerWeek - 1) { _ = try store.add(name: "이번\(i)", at: now) }
        #expect(try store.importLastWeek(now: now).map(\.name) == ["지난0"])
        #expect(store.entries(inWeekOf: now).count == MealPlanStore.maxDishesPerWeek)
        #expect(!store.canImportLastWeek(now: now))
        // 빈 줄은 자리를 먹지 않아요.
        _ = try store.add(name: "", at: now)
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 99)
    }

    @Test("요리 카탈로그 30개: 키는 겹치지 않고 이름은 30자 이하")
    func dishCatalog() {
        let dishes = DishCatalog.bundled.dishes
        #expect(dishes.count == 30)
        #expect(Set(dishes.map(\.key)).count == dishes.count)
        #expect(dishes.allSatisfy { $0.name.count <= MealPlanStore.maxNameLength })
        #expect(DishCatalog.bundled.dish(forKey: "chaeso_bokkeum")?.name == "채소볶음")
    }

    @Test("요리 카탈로그 = docs/meal-dishes.md 표 (순서 · 이름 · 분류 · key)")
    func dishCatalogMatchesDoc() throws {
        let doc = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/meal-dishes.md")
        let text = try String(contentsOf: doc, encoding: .utf8)
        let rows: [[String]] = text.split(separator: "\n").compactMap { line in
            let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard line.hasPrefix("| "), cells.count >= 5, Int(cells[0]) != nil else { return nil }
            return [cells[1], cells[2], cells[4]]
        }
        let code = DishCatalog.bundled.dishes.map { [$0.name, $0.category.label, $0.key] }
        #expect(rows.count == 30)
        #expect(code == rows)
    }
}
