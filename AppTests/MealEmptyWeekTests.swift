import Foundation
import SwiftData
import Testing
@testable import Fridge

/// 식단표 빈 줄 · 빈 주 (사용자 결정 2026-12-14, ⌫ 길게 누르기 버그 조사 뒤 "이걸로 결정").
/// ② 요리를 다 지워 빈 줄만 남은 장은 완전히 빈 장으로 · ③ 가져오기는 × · 가져오기 · 요리 저장 전까지 탭을 열 때마다 (2026-12-14 "모두 추천대로")
/// · ④ 쓰는 줄은 입력 칸 글자로 셈 · ⑤ 키보드 없이 지워도 빈 장 정리.
@MainActor
@Suite("Meal empty week")
struct MealEmptyWeekTests {
    let container: ModelContainer
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date
    let lastWeek: Date

    init() {
        container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
        lastWeek = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9))!
    }

    // MARK: ② 빈 장 정리

    @Test("요리 없이 빈 줄(태그만 있는 줄 포함)만 남은 장은 모두 지워 완전히 빈 장으로")
    func clearsBlankOnlyPage() throws {
        _ = try store.add(name: "", at: now)
        _ = try store.add(name: "", weekday: 5, at: now)
        _ = try store.add(name: "지난주 요리", at: lastWeek)
        #expect(try store.clearBlankPage(inWeekOf: now) == 2)
        #expect(store.entries(inWeekOf: now).isEmpty)
        // 다른 주는 건드리지 않아요.
        #expect(store.entries(inWeekOf: lastWeek).map(\.name) == ["지난주 요리"])
    }

    @Test("요리가 한 줄이라도 있으면 빈 줄을 지우지 않아요")
    func keepsBlankRowsWhenDishesRemain() throws {
        _ = try store.add(name: "", at: now)
        _ = try store.add(name: "부추전", at: now)
        _ = try store.add(name: "", at: now)
        #expect(try store.clearBlankPage(inWeekOf: now) == 0)
        #expect(store.entries(inWeekOf: now).map(\.name) == ["", "부추전", ""])
    }

    @Test("사용자 녹화 상황: 맨 위 빈 줄 + 요리를 ⌫로 다 지운 뒤 닫으면 빈 장")
    func recordingScenario() throws {
        let top = try store.add(name: "", at: now)
        let dish = try store.add(name: "오이무침", weekday: 5, at: now)
        // ⌫로 오이무침을 다 지우고 빈 첫 줄로 올라감 (오이무침 줄 삭제) → 빈 첫 줄을 쓰던 채로 닫기(commit = 빈 이름 저장).
        try store.delete(dish)
        try store.update(top, name: "", weekday: nil, at: now)
        try store.clearBlankPage(inWeekOf: now)
        #expect(store.entries(inWeekOf: now).isEmpty)
    }

    // MARK: ③ 가져오기 카드 — ×, 가져오기, 요리 저장 전까지는 탭을 열 때마다 (사용자 결정 2026-12-14 "모두 추천대로")

    private func freshDefaults(_ suite: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test("요리를 저장하기 전에는 탭을 다시 열어도 · 앱을 다시 켜도 카드가 끝나지 않아요")
    func recordStaysOpenUntilDishSaved() throws {
        let defaults = freshDefaults("MealImportCardRecordTests1")
        _ = try store.add(name: "카레", at: lastWeek)
        // 빈 줄만 있는 장은 빈 장 — 요리 저장이 아니에요.
        _ = try store.add(name: "", at: now)
        let record = MealImportCardRecord(defaults: defaults)
        for _ in 0..<3 {
            // 탭을 열 때마다 (새 기록 = 앱 재실행도 같은 저장소).
            #expect(!MealImportCardRecord(defaults: defaults).note(page: store.entries(inWeekOf: now), weekKey: "2026-W50"))
        }
        #expect(MealPlanView.showsImportCard(finished: record.isFinished(weekKey: "2026-W50"),
                                             page: store.entries(inWeekOf: now), canImport: store.canImportLastWeek(now: now)))
        defaults.removePersistentDomain(forName: "MealImportCardRecordTests1")
    }

    @Test("요리를 한 번 저장하면 그 주는 끝 — 다 지워 빈 장이 돼도 다시 안 떠요")
    func dishSavedFinishesWeek() throws {
        let defaults = freshDefaults("MealImportCardRecordTests2")
        let record = MealImportCardRecord(defaults: defaults)
        _ = try store.add(name: "카레", at: lastWeek)
        let dish = try store.add(name: "오이무침", at: now)
        #expect(record.note(page: store.entries(inWeekOf: now), weekKey: "2026-W50"))
        try store.delete(dish)
        #expect(store.canImportLastWeek(now: now))
        #expect(record.note(page: store.entries(inWeekOf: now), weekKey: "2026-W50"))
        #expect(!MealPlanView.showsImportCard(finished: true, page: store.entries(inWeekOf: now), canImport: true))
        // 다른 주는 따로.
        #expect(!record.isFinished(weekKey: "2026-W51"))
        defaults.removePersistentDomain(forName: "MealImportCardRecordTests2")
    }

    @Test("× · 가져오기로 끝 · 전 '닫음' 기록도 끝으로 봐요 · 초기화하면 다시")
    func finishAndLegacyAndReset() {
        let defaults = freshDefaults("MealImportCardRecordTests3")
        let record = MealImportCardRecord(defaults: defaults)
        record.finish(weekKey: "2026-W50")
        #expect(record.isFinished(weekKey: "2026-W50"))
        defaults.set(true, forKey: MealImportCardRecord.legacyDismissedPrefix + "2026-W49")
        #expect(record.isFinished(weekKey: "2026-W49"))
        defaults.set(true, forKey: MealImportCardRecord.legacyOfferedPrefix + "2026-W48")
        // 전 '첫 방문' 기록은 끝이 아니에요.
        #expect(!record.isFinished(weekKey: "2026-W48"))
        record.removeAll()
        #expect(!record.isFinished(weekKey: "2026-W50"))
        #expect(!record.isFinished(weekKey: "2026-W49"))
        #expect(!defaults.dictionaryRepresentation().keys.contains { key in
            MealImportCardRecord.allPrefixes.contains(where: key.hasPrefix)
        })
        defaults.removePersistentDomain(forName: "MealImportCardRecordTests3")
    }

    @Test("시트 버튼 · 토스트 글자")
    func importTexts() {
        #expect([0, 1, 12].map(MealImportText.button) == ["가져오기", "1개 가져오기", "12개 가져오기"])
        #expect(CountText.visible(MealImportText.imported(count: 3)) == "요리 3개를 가져왔어요")
        let ids = [UUID(), UUID()]
        let toast = MealToast(importing: ids)
        #expect(toast.icon == .pencil && toast.undo == ids.map { .imported($0) })
    }

    @Test("실행취소하면 그 주만 다시 열려요 — 다른 주 · 전 × 기록은 그대로")
    func reopensWeek() {
        let defaults = freshDefaults("MealImportCardRecordTests5")
        let record = MealImportCardRecord(defaults: defaults)
        record.finish(weekKey: "2026-W50")
        record.finish(weekKey: "2026-W51")
        record.reopen(weekKey: "2026-W50")
        #expect(!record.isFinished(weekKey: "2026-W50") && record.isFinished(weekKey: "2026-W51"))
        defaults.set(true, forKey: MealImportCardRecord.legacyDismissedPrefix + "2026-W49")
        record.reopen(weekKey: "2026-W49")
        #expect(record.isFinished(weekKey: "2026-W49"))
        defaults.removePersistentDomain(forName: "MealImportCardRecordTests5")
    }

    @Test("다이얼로그는 한 번만 — 전부터 쓰던 사람(카드 기록 있음)도 새 버전에서 한 번")
    func asksOnce() {
        let defaults = freshDefaults("MealImportAskRecordTests")
        MealImportCardRecord(defaults: defaults).finish(weekKey: "2026-W49")
        let record = MealImportAskRecord(defaults: defaults)
        #expect(record.consume() && !record.consume() && !record.isCardOff)
        record.turnCardOff()
        #expect(MealImportAskRecord(defaults: defaults).isCardOff)
        record.removeAll()
        #expect(!record.isCardOff && record.consume())
        defaults.removePersistentDomain(forName: "MealImportAskRecordTests")
    }

    @Test("카드 보이기: 안 끝났고 · 빈 장 · 가져올 요리 있음")
    func showsImportCardRule() throws {
        let blank: [MealPlanEntry] = []
        #expect(MealPlanView.showsImportCard(finished: false, page: blank, canImport: true))
        #expect(!MealPlanView.showsImportCard(finished: true, page: blank, canImport: true))
        #expect(!MealPlanView.showsImportCard(finished: false, page: blank, canImport: false))
        let dish = try store.add(name: "김치", at: now)
        #expect(!MealPlanView.showsImportCard(finished: false, page: [dish], canImport: true))
    }

    @Test("카드가 떠 있을 때 글자를 쳤다가 다 지우고 닫으면 다시 보여요 (저장된 요리 없음)")
    func typedThenClearedShowsAgain() throws {
        let defaults = freshDefaults("MealImportCardRecordTests4")
        let record = MealImportCardRecord(defaults: defaults)
        _ = try store.add(name: "카레", at: lastWeek)
        // 새 줄에 "미역"을 쳤다가 다 지움 → 닫기(commit은 빈 새 줄을 버려요) → 장은 그대로 빈 장.
        let counter = MealPlanStore.counter(for: store.entries(inWeekOf: now), editingID: nil, draft: "미역", includesNewLine: true)
        #expect(counter.total == 1)
        #expect(!record.note(page: store.entries(inWeekOf: now), weekKey: "2026-W50"))
        #expect(MealPlanView.showsImportCard(finished: false, page: store.entries(inWeekOf: now),
                                             canImport: store.canImportLastWeek(now: now)))
        // 고쳐 쓰던 빈 줄에 쳤다가 다 지우고 닫아도 (빈 이름 저장 → 빈 장 정리) 같아요.
        let row = try store.add(name: "", at: now)
        try store.update(row, name: "", weekday: nil, at: now)
        try store.clearBlankPage(inWeekOf: now)
        #expect(!record.note(page: store.entries(inWeekOf: now), weekKey: "2026-W50"))
        defaults.removePersistentDomain(forName: "MealImportCardRecordTests4")
    }

    // MARK: ⑤ 키보드 없이 지워도 빈 장 정리 (사용자 결정 2026-12-14 "모두 추천대로")

    @Test("지우개 · 줄 밀기로 마지막 요리를 지우면 빈 줄도 모두 지워 빈 장으로")
    func tidyAfterLastDishDeleted() throws {
        _ = try store.add(name: "", at: now)
        let dish = try store.add(name: "오이무침", weekday: 2, at: now)
        _ = try store.add(name: "", weekday: 4, at: now)
        let removed = try store.delete(dish)
        #expect(MealPlanView.tidyAfterDelete(in: store, now: now, editing: false) == 2)
        #expect(store.entries(inWeekOf: now).isEmpty)
        // 실행취소는 지운 요리만 되돌려요 (같은 id · 요일).
        try store.restore(removed)
        let page = store.entries(inWeekOf: now)
        #expect(page.map(\.name) == ["오이무침"])
        #expect(page.first?.id == dish.id && page.first?.weekday == 2)
    }

    @Test("요리가 남아 있으면 빈 줄을 지우지 않아요 · 쓰는 중이면 정리는 키보드를 닫을 때")
    func tidyKeepsRowsWhenDishRemainsOrEditing() throws {
        _ = try store.add(name: "", at: now)
        let a = try store.add(name: "부추전", at: now)
        let b = try store.add(name: "계란국", at: now)
        try store.delete(a)
        #expect(MealPlanView.tidyAfterDelete(in: store, now: now, editing: false) == 0)
        #expect(store.entries(inWeekOf: now).map(\.name) == ["", "계란국"])
        try store.delete(b)
        #expect(MealPlanView.tidyAfterDelete(in: store, now: now, editing: true) == 0)
        #expect(store.entries(inWeekOf: now).count == 1)
        #expect(MealPlanView.tidyAfterDelete(in: store, now: now, editing: false) == 1)
        #expect(store.entries(inWeekOf: now).isEmpty)
    }

    // MARK: ④ 쓰는 줄 카운터

    @Test("고쳐 쓰는 줄은 입력 칸 글자로 세요 — 다 지우면 바로 빠짐")
    func counterUsesDraftForEditingRow() throws {
        let a = try store.add(name: "오이무침", at: now)
        let b = try store.add(name: "부추전", at: now)
        try store.setDone(b, true)
        let list = store.entries(inWeekOf: now)
        #expect(MealPlanStore.counter(for: list, editingID: a.id, draft: "오이무", includesNewLine: false)
                == MealPlanStore.Counter(done: 1, total: 2))
        #expect(MealPlanStore.counter(for: list, editingID: a.id, draft: "", includesNewLine: false)
                == MealPlanStore.Counter(done: 1, total: 1))
        #expect(MealPlanStore.counter(for: list, editingID: a.id, draft: "   ", includesNewLine: false).total == 1)
    }

    @Test("빈 줄을 고쳐 쓰기 시작하면 글자를 치는 순간 셈")
    func counterCountsBlankRowWhenTyping() throws {
        let blank = try store.add(name: "", at: now)
        let list = store.entries(inWeekOf: now)
        #expect(MealPlanStore.counter(for: list, editingID: blank.id, draft: "", includesNewLine: false).total == 0)
        #expect(MealPlanStore.counter(for: list, editingID: blank.id, draft: "미", includesNewLine: false).total == 1)
    }

    @Test("새 줄(아직 저장 전)도 입력 칸 글자가 있으면 셈 · 쓰는 중이 아니면 저장된 줄만")
    func counterNewLineAndIdle() throws {
        _ = try store.add(name: "계란국", at: now)
        let list = store.entries(inWeekOf: now)
        #expect(MealPlanStore.counter(for: list, editingID: nil, draft: "떡", includesNewLine: true).total == 2)
        #expect(MealPlanStore.counter(for: list, editingID: nil, draft: "", includesNewLine: true).total == 1)
        #expect(MealPlanStore.counter(for: list, editingID: nil, draft: "", includesNewLine: false)
                == MealPlanStore.counter(for: list))
    }
}
