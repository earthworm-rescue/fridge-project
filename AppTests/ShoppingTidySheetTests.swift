import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// 장보기 `정리` 시트의 상태 (명세 4-6, 결정 2026-12-28).
@Suite("Shopping tidy sheet state")
struct TidySheetStateTests {
    private typealias Row = TidySheetState.Row
    private func ready(_ name: String) -> Row { Row(id: UUID(), name: name, category: "냉장", needsCompartment: false) }
    private func missing(_ name: String) -> Row { Row(id: UUID(), name: name, category: nil, needsCompartment: true) }

    @Test("처음엔 아무것도 안 골라요 · 고르고 풀기 · 칸 없는 재료는 못 골라요 · 넣는 순서는 보이는 순서")
    func selection() {
        let a = ready("당근"), b = missing("곤드레나물"), c = ready("토마토")
        var state = TidySheetState(rows: [a, b, c])
        #expect(state.selectedIDs.isEmpty && state.ready == [a, c] && state.missing == [b] && !state.canTidyAll)
        #expect(TidySheetText.primary(count: 0) == "재료 정리하기")
        state.toggle(c.id)
        state.toggle(a.id)
        state.toggle(b.id)
        #expect(state.selectedIDs == [a.id, c.id])
        #expect(TidySheetText.primary(count: 2) == "2개 정리하기")
        state.toggle(a.id)
        #expect(state.selectedIDs == [c.id])
        #expect(TidySheetState(rows: [a, c]).canTidyAll)
        #expect(!TidySheetState(rows: []).canTidyAll)
    }

    @Test("모두 칸 없는 재료: 위쪽 목록 없음 · 고른 것 없음")
    func allMissing() {
        let state = TidySheetState(rows: [missing("가"), missing("나")])
        #expect(state.ready.isEmpty && state.missing.count == 2 && state.selectedIDs.isEmpty && !state.canTidyAll)
    }

    @Test("가운데서 시작: 누른 재료가 1, 아래로, 그다음 맨 위 남은 재료 · 전체 수 그대로 · 고르면 위로 올라가 체크")
    func stepFromTheMiddle() {
        let rows = [missing("가"), ready("당근"), missing("나"), missing("다"), missing("라")]
        var state = TidySheetState(rows: rows)
        state.startStep(at: rows[3].id)
        var seen: [String] = []
        while let step = state.step, let row = state.stepRow {
            seen.append("\(row.name) \(step.pageText)")
            state.assigned(row.id, category: "냉동")
        }
        #expect(seen == ["다 1/4", "라 2/4", "가 3/4", "나 4/4"])
        #expect(state.missing.isEmpty && state.canTidyAll && state.returnTo == rows[2].id)
        #expect(state.selectedIDs == [rows[0], rows[2], rows[3], rows[4]].map(\.id)) // 당근은 안 골랐어요
        #expect(state.ready.map(\.category) == ["냉동", "냉장", "냉동", "냉동", "냉동"])
    }

    @Test("뒤로: 고른 칸은 그대로 · 다시 들어가면 남은 수로 새로 세요 · 지난 재료에 두 번 정하기는 무시")
    func backAndAgain() {
        let rows = [missing("가"), missing("나"), missing("다")]
        var state = TidySheetState(rows: rows)
        state.startStep(at: rows[1].id)
        state.assigned(rows[1].id, category: "실온")
        state.assigned(rows[1].id, category: "냉동") // 두 번 누름
        #expect(state.step?.pageText == "2/3" && state.stepRow?.id == rows[2].id)
        state.back()
        #expect(state.step == nil && state.selectedIDs == [rows[1].id] && state.ready.first?.category == "실온")
        state.startStep(at: rows[0].id)
        #expect(state.step?.pageText == "1/2")
        state.startStep(at: rows[2].id) // 이미 고르는 중
        #expect(state.stepRow?.id == rows[0].id)
    }

    @Test("떠 있는 동안 바뀜: 사라진 줄은 고른 것에서 빠지고, 새 이름을 따르고, 고르던 재료가 없어지면 다음으로")
    func sync() {
        var a = ready("당근")
        let b = ready("토마토"), c = missing("가"), d = missing("나"), e = missing("다")
        var state = TidySheetState(rows: [a, b, c, d, e])
        state.toggle(a.id)
        state.toggle(b.id)
        a.name = "햇당근"
        state.sync([a, c, d, e])
        #expect(state.selectedIDs == [a.id] && state.ready.map(\.name) == ["햇당근"])
        state.startStep(at: c.id)
        state.sync([a, d, e]) // 고르던 재료를 다른 기기에서 지움
        #expect(state.stepRow?.id == d.id && state.step?.pageText == "2/3")
        var assigned = d
        assigned.category = "냉동"
        assigned.needsCompartment = false
        state.sync([a, assigned, e]) // 다른 기기에서 칸을 정함 — 고르지는 않아요
        #expect(state.stepRow?.id == e.id && state.selectedIDs == [a.id])
        state.sync([a, assigned])
        #expect(state.step == nil)
    }
}

/// "칸을 먼저 골라 주세요" 3초.
@MainActor
@Suite("Shopping tidy tooltip")
struct TidyTooltipTests {
    private func until(_ condition: () async -> Bool) async {
        for _ in 0..<200 where await !condition() { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("3초 뒤 사라지고, 다시 누르면 3초를 새로 세고, 닫으면 바로")
    func timer() async {
        let clock = ManualSleeper()
        let tooltip = TidyTooltip { try await clock.sleep(Double($0.components.seconds)) }
        #expect(TidyTooltip.duration == .seconds(3))
        tooltip.show()
        await until { await clock.pending == [3] }
        tooltip.show() // 앞의 3초는 취소돼요
        await until { await clock.pending == [3] }
        #expect(tooltip.isShown)
        await clock.fire(3)
        await until { !tooltip.isShown }
        #expect(!tooltip.isShown)
        tooltip.show()
        tooltip.hide()
        #expect(!tooltip.isShown)
        await until { await clock.pending.isEmpty }
        #expect(await clock.pending.isEmpty)
    }
}

/// 저장 규칙: 시트에서 고른 줄만 · 칸 정하기 · 실행취소.
@MainActor
@Suite("Shopping tidy sheet store")
struct ShoppingTidySheetStoreTests {
    let context: ModelContext
    let store: ShoppingStore
    let container: ModelContainer
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() throws {
        container = Persistence.memoryContainer()
        context = ModelContext(container)
        try KitchenSeeder.seed(into: context)
        store = ShoppingStore(context: context, calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9))!
    }

    private func bought(_ name: String) throws -> ShoppingItem {
        let item = try store.add(name: name, at: now)
        try store.setBought(item, true, at: now)
        return item
    }

    @Test("고른 줄만 넣고 나머지는 산 채로 · 두 번 눌러도 한 번 · 그사이 체크를 풀거나 지운 줄은 빠져요")
    func onlyChosen() throws {
        let a = try bought("당근"), b = try bought("토마토"), c = try bought("사과"), d = try bought("바나나")
        try store.setBought(c, false, at: now)
        let ids = [a.id, c.id, d.id]
        try store.delete(d)
        let result = try store.tidy(ids: ids, at: now)
        #expect(result.count == 1 && a.isStored && !b.isStored && b.isBought && !c.isStored)
        #expect(try store.tidy(ids: ids, at: now).count == 0)
        try store.undoTidy(result, at: now)
        #expect(!a.isStored && a.isBought && b.isBought)
    }

    @Test("칸 정하기: 산 줄 · 칸 없는 줄만, 이미 정한 칸은 안 바뀌어요 · 정리와 실행취소 뒤에도 칸은 남아요")
    func assign() throws {
        let item = try bought("곤드레나물"), known = try bought("당근")
        #expect(try store.tidy(ids: [item.id], at: now).count == 0) // 칸이 없으면 못 넣어요
        #expect(try store.assignTidyCompartment(item.id, space: .freezer, compartment: "없는칸", at: now) == false)
        #expect(try store.assignTidyCompartment(item.id, space: .freezer, compartment: "snacksIce", at: now))
        #expect(try store.assignTidyCompartment(item.id, space: .fridge, compartment: "others", at: now) == false)
        #expect(try store.assignTidyCompartment(known.id, space: .freezer, compartment: "snacksIce", at: now) == false)
        #expect(try store.assignTidyCompartment(UUID(), space: .freezer, compartment: "snacksIce", at: now) == false)
        let result = try store.tidy(ids: [item.id], at: now)
        #expect(result.count == 1 && item.isStored)
        try store.undoTidy(result, at: now)
        #expect(!item.isStored && item.isBought && item.customCompartmentKey == "snacksIce")
        #expect(ShoppingStore.compartment(of: item)?.space == .freezer)
        try store.setBought(item, false, at: now)
        #expect(try store.assignTidyCompartment(item.id, space: .fridge, compartment: "others", at: now) == false)
    }

    @Test("시트를 연 채 주가 바뀌어도 고른 줄은 넣어요")
    func weekChanges() throws {
        let item = try bought("당근")
        #expect(try store.tidy(ids: [item.id], at: now.addingTimeInterval(8 * 86_400)).count == 1)
        #expect(item.isStored)
    }
}

/// 진짜 장보기 화면에서 시트를 열고 눌러 봐요 (접근성 트리로 누름 — 손가락은 아니에요).
@MainActor
@Suite("Shopping tidy sheet screen", .serialized)
struct ShoppingTidySheetScreenTests {
    @MainActor final class Screen {
        let container = Persistence.memoryContainer()
        let window: UIWindow
        var store: ShoppingStore { ShoppingStore(context: container.mainContext) }

        init(ready: [String], missing: [String], size: CGSize = CGSize(width: 402, height: 874)) async throws {
            ToastSpokenTextTests.enableAccessibilityTree()
            KitchenSeeder.bootstrap(container.mainContext)
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size)
            for (index, name) in (ready + missing).enumerated() {
                let item = try store.add(name: name, at: .now + Double(index) * 0.01)
                try store.setBought(item, true)
            }
            window.rootViewController = UIHostingController(rootView: ShoppingTab().hostedToastLayer(tabBarTop: nil, tabBarHidden: true)
                .modelContainer(container))
            window.makeKeyAndVisible()
            try await wait(500)
        }

        func close() {
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            window.rootViewController = nil
        }

        func wait(_ milliseconds: Int) async throws { try await Task.sleep(for: .milliseconds(milliseconds)) }

        private func walk(_ root: NSObject, depth: Int = 0) -> [NSObject] {
            guard depth < 60 else { return [] }
            var found = [root]
            for case let child as NSObject in root.accessibilityElements ?? [] { found += walk(child, depth: depth + 1) }
            if let view = root as? UIView { for child in view.subviews { found += walk(child, depth: depth + 1) } }
            return found
        }

        func element(_ label: String, trait: UIAccessibilityTraits = []) -> NSObject? {
            walk(window).last { $0.accessibilityLabel == label && $0.accessibilityTraits.isSuperset(of: trait) }
        }
        func has(_ label: String) -> Bool { element(label) != nil }
        /// 시트에 보이는 고를 수 있는 줄 (뒤 영수증의 줄은 이름이 같아도 `선택` 값이 없어요).
        var sheetRows: [String] {
            walk(window).filter { ["선택됨", "선택 안 됨"].contains($0.accessibilityValue) }.compactMap(\.accessibilityLabel)
        }

        func press(_ label: String) async throws {
            let element = try #require(element(label), "\(label)")
            #expect(element.accessibilityActivate(), "\(label)")
            try await wait(700)
        }

        func open() async throws {
            let count = ShoppingRules.tidyCount(ShoppingStore.countRows(try items()))
            try await press("산 재료 \(CountText.visible(CountText.count(count))) 내 주방에 넣기")
        }

        func items() throws -> [ShoppingItem] {
            try container.mainContext.fetch(FetchDescriptor<ShoppingItem>(sortBy: [SortDescriptor(\.order)]))
        }
        func stored() throws -> [String] { try items().filter(\.isStored).map(\.name) }
    }

    @Test("VoiceOver 닫기(두 손가락 문지르기): 쓰던 재료를 저장하고 칸이 닫혀요")
    func escapeClosesWriting() async throws {
        let screen = try await Screen(ready: ["당근"], missing: [])
        defer { screen.close() }
        func field(_ view: UIView) -> MealLineField.Field? {
            (view as? MealLineField.Field) ?? view.subviews.lazy.compactMap(field).first
        }
        try await screen.press("새 재료 적기")
        let writing = try #require(field(screen.window))
        writing.setMarkedText("두부", selectedRange: NSRange(location: 2, length: 0))
        #expect(writing.accessibilityPerformEscape())
        try await screen.wait(700)
        #expect(field(screen.window) == nil)
        #expect(try screen.items().map(\.name).sorted() == ["당근", "두부"])
    }

    @Test("고른 것만 정리 → 시트 닫힘 · 실행취소 → 장보기로 돌아옴")
    func tidySelected() async throws {
        let screen = try await Screen(ready: ["당근", "토마토", "사과"], missing: [])
        defer { screen.close() }
        try await screen.open()
        #expect(try screen.stored().isEmpty) // 시트만 떠요
        let primary = try #require(screen.element("재료 정리하기", trait: .button))
        #expect(primary.accessibilityTraits.contains(.notEnabled) && screen.has("모두 정리하기"))
        try await screen.press("토마토, 냉장")
        try await screen.press("1개 정리하기")
        #expect(try screen.stored() == ["토마토"])
        #expect(screen.sheetRows.isEmpty) // 시트가 닫혔어요
        try await screen.press("실행취소")
        #expect(try screen.stored().isEmpty)
        #expect(try screen.items().allSatisfy(\.isBought))
    }

    @Test("모두 정리하기: 칸 없는 재료가 있으면 꺼진 버튼으로 읽히고 까닭을 말해요 · 눌러도 안 넣어요 · 칸을 다 고르면 켜져요")
    func tidyAllAndSteps() async throws {
        let screen = try await Screen(ready: ["당근"], missing: ["곤드레나물", "두메부추", "방아잎"])
        defer { screen.close() }
        try await screen.open()
        let all = try #require(screen.element("모두 정리하기"))
        #expect(all.accessibilityTraits.contains(.notEnabled) && all.accessibilityTraits.contains(.button))
        #expect(all.accessibilityValue == "칸을 먼저 골라 주세요")
        try await screen.press("모두 정리하기")
        #expect(try screen.stored().isEmpty && screen.has("당근, 냉장"))

        try await screen.press("두메부추, 칸 고르기") // 가운데서 시작
        #expect(screen.has("두메부추 칸 고르기 · 1/3"))
        try await screen.press("냉동")
        try await screen.press("냉동 간식, 얼음")
        try await screen.press("이 칸으로 정하기")
        #expect(screen.has("방아잎 칸 고르기 · 2/3"))
        try await screen.press("닫기") // 중간에 닫아도 고른 칸은 남아요
        #expect(screen.sheetRows.isEmpty)
        #expect(try screen.items().map { $0.customCompartmentKey != nil } == [false, false, true, false])

        try await screen.open() // 다시 열면 고른 칸 그대로, 체크는 처음부터
        #expect(screen.element("두메부추, 냉동")?.accessibilityValue == "선택 안 됨")
        try await screen.press("방아잎, 칸 고르기")
        #expect(screen.has("방아잎 칸 고르기 · 1/2"))
        for _ in 0..<2 {
            try await screen.press("냉장")
            try await screen.press("냉장 기타")
            try await screen.press("이 칸으로 정하기")
        }
        #expect(screen.element("곤드레나물, 냉장")?.accessibilityValue == "선택됨")
        #expect(screen.has("2개 정리하기"))
        #expect(screen.element("모두 정리하기")?.accessibilityTraits.contains(.notEnabled) == false)
        try await screen.press("모두 정리하기")
        #expect(try screen.stored().count == 4)
    }

    @Test("다른 칸에 있는 재료: 시트가 내려간 뒤 얼럿이 떠요")
    func dialogAndEmptied() async throws {
        let screen = try await Screen(ready: ["당근"], missing: [])
        defer { screen.close() }
        let juice = try screen.store.add(name: "오렌지주스", at: .now + 1)
        try screen.store.setCustomCompartment(juice, space: .fridge, compartment: "others")
        try screen.store.setBought(juice, true)
        let inventory = KitchenInventory(context: screen.container.mainContext)
        _ = try inventory.add(ingredientKey: "orange_juice", to: .fridge, compartmentKey: "drinks", at: .now)
        try await screen.wait(300)
        try await screen.open()
        try await screen.press("모두 정리하기")
        try await screen.wait(500)
        #expect(try screen.stored().isEmpty) // 답하기 전엔 저장하지 않아요
        #expect(screen.has(TidyDialogState.baseTitle))
        screen.window.rootViewController?.dismiss(animated: false)
    }

    @Test("떠 있는 동안 다른 기기에서 체크를 모두 풀면 시트가 닫혀요")
    func emptiedWhileOpen() async throws {
        let screen = try await Screen(ready: ["당근", "토마토"], missing: [])
        defer { screen.close() }
        try await screen.open()
        try await screen.press("당근, 냉장")
        #expect(screen.has("1개 정리하기") && Set(screen.sheetRows) == ["당근, 냉장", "토마토, 냉장"])
        let items = try screen.items()
        try screen.store.setBought(items[0], false)
        try await screen.wait(400)
        #expect(Set(screen.sheetRows) == ["토마토, 냉장"] && !screen.has("1개 정리하기"))
        try screen.store.setBought(items[1], false)
        try await screen.wait(800)
        #expect(screen.sheetRows.isEmpty && !screen.has("모두 정리하기"))
    }

    @Test("작은 화면 · 재료가 많거나 칸을 펼쳐도 시트는 70%까지, 제목과 버튼은 그대로 보여요")
    func heightLimit() async throws {
        let names = Array(IngredientCatalog.bundled.ingredients.map(\.name).prefix(20))
        let screen = try await Screen(ready: names, missing: ["곤드레나물"], size: CGSize(width: 375, height: 667))
        defer { screen.close() }
        func top() -> CGFloat? { screen.element("닫기")?.accessibilityFrame.minY }
        try await screen.open()
        let limit = 667 * 0.3 // 시트 위 끝은 화면 위에서 30%보다 아래
        #expect(try #require(top()) > limit)
        let all = try #require(screen.element("모두 정리하기")).accessibilityFrame
        #expect(all.maxY < 667 && all.height >= 44)
        try await screen.press("모두 정리하기") // 화면 밖의 칸 없는 재료로 스크롤
        let pick = try #require(screen.element("곤드레나물, 칸 고르기")).accessibilityFrame
        #expect(pick.maxY <= all.minY && pick.minY >= limit)
        try await screen.press("곤드레나물, 칸 고르기")
        try await screen.press("냉장")
        try await screen.press("냉동")
        #expect(try #require(top()) > limit)
        #expect(try #require(screen.element("이 칸으로 정하기")).accessibilityFrame.maxY < 667)
    }
}
