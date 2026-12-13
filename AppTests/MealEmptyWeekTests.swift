import Foundation
import SwiftData
import Testing
@testable import Fridge

/// 식단표 빈 줄 · 빈 주 (사용자 결정 2026-12-14, ⌫ 길게 누르기 버그 조사 뒤 "이걸로 결정").
/// ② 요리를 다 지워 빈 줄만 남은 장은 완전히 빈 장으로 · ③ 가져오기는 새 주에 탭을 처음 열 때만 · ④ 쓰는 줄은 입력 칸 글자로 셈.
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

    // MARK: ③ 가져오기는 새 주 첫 방문에만

    @Test("가져오기 카드 기회는 그 주 첫 방문 한 번 — 다시 열거나 앱을 다시 켜도 다시 안 떠요")
    func offerOncePerWeek() {
        let suite = "MealImportCardOfferTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let offer = MealImportCardOffer(defaults: defaults)
        #expect(offer.consume(weekKey: "2026-W50", canImport: true))
        #expect(!offer.consume(weekKey: "2026-W50", canImport: true))
        // 다른 기록(앱 재실행)도 같은 저장소를 봐요.
        #expect(!MealImportCardOffer(defaults: defaults).consume(weekKey: "2026-W50", canImport: true))
        // 새 주엔 다시.
        #expect(offer.consume(weekKey: "2026-W51", canImport: true))
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("첫 방문에 가져올 게 없거나 빈 장이 아니면 그 주 기회는 끝")
    func firstVisitWithoutImportEndsOffer() {
        let suite = "MealImportCardOfferTests2"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let offer = MealImportCardOffer(defaults: defaults)
        #expect(!offer.consume(weekKey: "2026-W50", canImport: false))
        // 나중에 요리를 다 지워 빈 장이 돼도 다시 안 떠요.
        #expect(!offer.consume(weekKey: "2026-W50", canImport: true))
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("카드 보이기: 첫 방문에 띄웠고 · 안 닫았고 · 빈 장 · 가져올 요리 있음")
    func showsImportCardRule() throws {
        let blank: [MealPlanEntry] = []
        #expect(MealPlanView.showsImportCard(offered: true, dismissed: false, page: blank, canImport: true))
        #expect(!MealPlanView.showsImportCard(offered: false, dismissed: false, page: blank, canImport: true))
        #expect(!MealPlanView.showsImportCard(offered: true, dismissed: true, page: blank, canImport: true))
        #expect(!MealPlanView.showsImportCard(offered: true, dismissed: false, page: blank, canImport: false))
        let dish = try store.add(name: "김치", at: now)
        #expect(!MealPlanView.showsImportCard(offered: true, dismissed: false, page: [dish], canImport: true))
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
