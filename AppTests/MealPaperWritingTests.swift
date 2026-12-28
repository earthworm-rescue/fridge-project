import DesignSystem
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Fridge

/// 포스트잇 뷰에서 바로 적기 (결정 2026-12-28): 실제 창에 올리고 진짜 입력 칸에 글자를 넣어 봐요.
@MainActor
@Suite("Meal paper writing", .serialized)
struct MealPaperWritingTests {
    let container = Persistence.memoryContainer()
    let memory = MealPlanMemory()
    let window: UIWindow
    let menus = LiftedMenuPresenter()
    let introSeen: Bool

    private var store: MealPlanStore { MealPlanStore(context: container.mainContext) }

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        ToastSpokenTextTests.enableAccessibilityTree()
        introSeen = UserDefaults.standard.bool(forKey: DishPickerIntroRecord.key)
        UserDefaults.standard.set(true, forKey: DishPickerIntroRecord.key)
        memory.screen = .planner
    }

    private func close() {
        window.rootViewController = nil
        window.isHidden = true
        UserDefaults.standard.set(introSeen, forKey: DishPickerIntroRecord.key)
    }

    /// 화면이 사라지는 것(탭 바꿈)까지 볼 수 있는 틀.
    @Observable final class Shell {
        var shows = true
        var hidesTabBar = false
    }

    private struct Host: View {
        let shell: Shell
        let memory: MealPlanMemory
        var body: some View {
            ZStack {
                if shell.shows {
                    MealPlanView(now: .now, memory: memory)
                        .onPreferenceChange(AppTabBarHiddenKey.self) { value in MainActor.assumeIsolated { shell.hidesTabBar = value } }
                }
            }
        }
    }

    @discardableResult
    private func open() async throws -> Shell {
        let shell = Shell()
        window.rootViewController = UIHostingController(rootView: Host(shell: shell, memory: memory)
            .hostedToastLayer(tabBarTop: nil, tabBarHidden: false)
            .mealPeelLayer()
            .liftedMenuLayer(menus)
            .modelContainer(container))
        window.makeKeyAndVisible()
        try await settle()
        return shell
    }

    private func settle() async throws { try await Task.sleep(for: .milliseconds(700)) }

    private func elements(_ root: NSObject, depth: Int = 0) -> [NSObject] {
        guard depth < 60 else { return [] }
        var found = [root]
        if let list = root.accessibilityElements {
            for case let child as NSObject in list { found += elements(child, depth: depth + 1) }
        }
        if let view = root as? UIView {
            for child in view.subviews { found += elements(child, depth: depth + 1) }
        }
        return found
    }

    private func isShown(_ label: String) -> Bool { elements(window).contains { $0.accessibilityLabel == label } }

    private func press(_ label: String) async throws {
        let target = try #require(elements(window).first { $0.accessibilityLabel == label }, "\(label) 없음")
        #expect(target.accessibilityActivate())
        try await settle()
    }

    private func runAction(_ name: String) async throws {
        let action = try #require(elements(window).flatMap { $0.accessibilityCustomActions ?? [] }.first { $0.name == name }, "\(name) 없음")
        _ = action.actionHandler?(action)
        try await settle()
    }

    private func tap(_ weekday: Int?) async throws {
        let tap = try #require(memory.tapPaper)
        let wasWriting = field != nil
        tap(weekday)
        // 바쁜 기기에서도 흔들리지 않게 입력 칸이 생기거나 사라질 때까지 기다려요 (꽉 찬 주처럼 안 바뀌면 3초).
        for _ in 0..<30 where (field != nil) == wasWriting { try await Task.sleep(for: .milliseconds(100)) }
        try await settle()
    }

    private func goBackground() throws {
        let save = try #require(memory.saveDraft)
        save()
    }

    private var field: MealLineField.Field? {
        func all(_ view: UIView) -> [MealLineField.Field] { (view as? MealLineField.Field).map { [$0] } ?? view.subviews.flatMap(all) }
        return all(window).first
    }

    private func type(_ text: String) throws { try #require(field).insertText(text) }

    private func pressReturn() throws {
        let field = try #require(field)
        _ = field.delegate?.textFieldShouldReturn?(field)
    }

    private func rows() -> [String] { store.entries(inWeekOf: .now).map { "\($0.name) \($0.weekday ?? 0)" } }

    @Test("요리가 있는 요일: return으로 이어 적고 같은 칸이 남아요, 빈 줄 return이면 끝나요")
    func writesOnDay() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        let shell = try await open()
        #expect(field == nil && !shell.hidesTabBar && isShown("리스트 뷰로 바꾸기"))
        try await tap(1)
        let first = try #require(field)
        #expect(first.isFirstResponder && first.accessibilityLabel == "월요일, 요리 이름" && first.logicalText.isEmpty)
        // 쓰는 동안 귀퉁이 종이 · 탭 바 · 요일 띠가 없어요.
        #expect(shell.hidesTabBar && !isShown("리스트 뷰로 바꾸기") && !isShown("키보드 내리기"))
        // return 바로 뒤에 친 글자도 새 줄로 가요.
        try type("된장국 ")
        try pressReturn()
        try type("김밥")
        #expect(field === first)
        try await settle()
        #expect(field === first && first.isFirstResponder && first.logicalText == "김밥")
        #expect(rows() == ["제육덮밥 1", "된장국 1"])
        try pressReturn()
        try await settle()
        try type("  ")
        try pressReturn()
        try await settle()
        #expect(field == nil && !shell.hidesTabBar && isShown("리스트 뷰로 바꾸기"))
        #expect(rows() == ["제육덮밥 1", "된장국 1", "김밥 1"])
        #expect(memory.screen == .planner)
    }

    @Test("빈 요일: 아무것도 안 적으면 그대로, 다시 누르면 적은 글자를 저장하며 닫혀요")
    func writesOnEmptyDay() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        try await open()
        try await runAction("화요일에 요리 적기")
        #expect(field != nil)
        try await tap(2)
        #expect(field == nil && rows() == ["제육덮밥 1"])
        try await tap(2)
        try type("카레")
        try await tap(5) // 쓰는 중에 다른 종이를 누르면 닫기만 해요 (리스트 뷰와 같아요)
        #expect(field == nil && rows() == ["제육덮밥 1", "카레 2"])
    }

    @Test("요일 미정: 접힌 종이가 없던 주에도 열리고, 안 적으면 사라지고, 적으면 펼친 채로 남아요")
    func writesOnUnset() async throws {
        defer { close() }
        try await open()
        #expect(!isShown("요일 미정, 0개"))
        try await press("요리 카드 고르기")
        try await press("직접 써서 추가할래요")
        #expect(memory.screen == .planner && isShown("요일 미정, 0개"))
        #expect(field?.accessibilityLabel == "요일 미정, 요리 이름")
        try await tap(nil)
        #expect(field == nil && !isShown("요일 미정, 0개") && rows().isEmpty && !memory.isUnsetExpanded)

        try await press("요리 카드 고르기")
        try await press("직접 써서 추가할래요")
        try type("감자전")
        try await settle()
        #expect(isShown("요일 미정, 1개")) // 쓰는 글자도 세요 (시안: 요리 3개 + 쓰는 줄 = 4개)
        try await tap(nil)
        #expect(rows() == ["감자전 0"] && memory.isUnsetExpanded && isShown("감자전"))
    }

    @Test("VoiceOver: 월요일에 쓰던 중 '수요일에 요리 적기'를 하면 저장하고 수요일로 옮겨 가요")
    func movesBetweenPapers() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        try await open()
        try await tap(1)
        try type("된장국")
        try await runAction("월요일에 요리 적기") // 지금 쓰는 종이면 그대로
        #expect(field?.logicalText == "된장국")
        try await runAction("수요일에 요리 적기")
        try await settle()
        #expect(rows() == ["제육덮밥 1", "된장국 1"])
        #expect(field?.accessibilityLabel == "수요일, 요리 이름" && field?.isFirstResponder == true && field?.logicalText == "")
        try type("카레")
        try await tap(3)
        #expect(field == nil && rows() == ["제육덮밥 1", "된장국 1", "카레 3"])
    }

    @Test("⌫: 이번에 적은 줄까지만 올라가고, 전부터 있던 요리는 그대로예요")
    func backspace() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        try await open()
        try await tap(1)
        try #require(field).deleteBackward()
        try await settle()
        #expect(field?.logicalText == "" && rows() == ["제육덮밥 1"])
        try type("된장국")
        try pressReturn()
        try await settle()
        try #require(field).deleteBackward()
        try await settle()
        #expect(field?.logicalText == "된장국" && field?.isFirstResponder == true)
        // 글자를 다 지우고 한 번 더 눌러도 옛 요리로 안 가요. 닫으면 그 줄이 사라져요.
        for _ in 0..<5 { try #require(field).deleteBackward() }
        try await settle()
        #expect(field?.logicalText == "")
        try await tap(1)
        #expect(rows() == ["제육덮밥 1"])
    }

    @Test("글자 가운데 return: 두 줄로 나뉘고 둘 다 그 요일이에요")
    func splits() async throws {
        defer { close() }
        _ = try store.add(name: "김밥", weekday: 3)
        try await open()
        try await tap(1)
        try type("된장국 카레")
        let field = try #require(field)
        field.restoreSelection(utf16Offset: MealLineSentinel.utf16Offset(character: 4, in: field.text ?? ""))
        field.sendActions(for: .editingChanged)
        try await settle()
        try pressReturn()
        try await settle()
        #expect(rows() == ["김밥 3", "된장국 1", "카레 1"] && field.logicalText == "카레")
        // 맨 앞에서 ⌫면 다시 한 줄로.
        field.deleteBackward()
        try await settle()
        #expect(rows() == ["김밥 3", "된장국카레 1"])
        try await tap(1)
        #expect(rows() == ["김밥 3", "된장국카레 1"])
    }

    @Test("한글 조합 중: return · 닫기 모두 글자가 안 빠지고 두 번 안 들어가요")
    func composing() async throws {
        defer { close() }
        try await open()
        try await tap(6)
        try #require(field).setMarkedText("잡채", selectedRange: NSRange(location: 2, length: 0))
        try pressReturn()
        try await settle()
        #expect(rows() == ["잡채 6"] && field?.logicalText == "")
        try #require(field).setMarkedText("나물", selectedRange: NSRange(location: 2, length: 0))
        try await settle()
        try await tap(6)
        #expect(field == nil && rows() == ["잡채 6", "나물 6"])
    }

    @Test("키보드가 내려가면(끌어 내림) 저장하고 한 번만 남아요")
    func resigns() async throws {
        defer { close() }
        try await open()
        try await tap(7)
        try type("우동")
        try #require(field).resignFirstResponder()
        try await settle()
        #expect(field == nil && rows() == ["우동 7"])
    }

    @Test("VoiceOver 닫기(두 손가락 문지르기): 조합 중인 글자까지 저장하고 닫혀요 — 포스트잇 뷰 · 리스트 뷰", arguments: [MealPlanScreen.planner, .list])
    func escapes(screen: MealPlanScreen) async throws {
        defer { close() }
        memory.screen = screen
        _ = try store.add(name: "제육덮밥", weekday: 1)
        try await open()
        if screen == .planner { try await tap(7) } else { try await press("새 요리 적기") }
        let field = try #require(field)
        field.setMarkedText("우동", selectedRange: NSRange(location: 2, length: 0))
        #expect(field.accessibilityPerformEscape())
        try await settle()
        #expect(self.field == nil && rows() == ["제육덮밥 1", screen == .planner ? "우동 7" : "우동 0"])
        #expect(!field.accessibilityPerformEscape()) // 쓰는 중이 아니면 화면이 받게 넘겨요
    }

    @Test("화요일에 쓰다가 요일 미정 머리를 누르면 저장하고 닫기만 해요 — 접고 펴는 건 그다음부터", arguments: [false, true])
    func unsetHeaderClosesWriting(isExpanded: Bool) async throws {
        defer { close() }
        memory.isUnsetExpanded = isExpanded
        _ = try store.add(name: "제육덮밥", weekday: nil)
        try await open()
        #expect(isShown("제육덮밥") == isExpanded)
        try await tap(2)
        try type("카레")
        try await press("요일 미정, 1개")
        #expect(field == nil && rows().sorted() == ["제육덮밥 0", "카레 2"])
        #expect(memory.isUnsetExpanded == isExpanded && isShown("제육덮밥") == isExpanded)
        try await press("요일 미정, 1개")
        #expect(memory.isUnsetExpanded == !isExpanded && isShown("제육덮밥") == !isExpanded)
    }

    @Test("키보드가 내려가는 동안엔 귀퉁이 종이 · 탭 바가 안 나오고, 다 내려가면 나와요")
    func toolsWaitForKeyboard() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        let shell = try await open()
        try await tap(1)
        try type("김밥")
        // 기기에 하드웨어 키보드가 이어져 있어도 같은 길을 보게 알림을 직접 보내요.
        NotificationCenter.default.post(name: UIResponder.keyboardWillShowNotification, object: nil)
        let tapPaper = try #require(memory.tapPaper)
        tapPaper(1)
        try await Task.sleep(for: .milliseconds(60))
        #expect(rows() == ["제육덮밥 1", "김밥 1"])
        #expect(shell.hidesTabBar && !isShown("리스트 뷰로 바꾸기"))
        NotificationCenter.default.post(name: UIResponder.keyboardDidHideNotification, object: nil)
        try await settle()
        #expect(field == nil && !shell.hidesTabBar && isShown("리스트 뷰로 바꾸기"))
    }

    @Test("쓰다가 탭이 바뀌면 저장하고, 두 번 안 들어가요")
    func leaves() async throws {
        defer { close() }
        let shell = try await open()
        try await tap(4)
        try type("파스타")
        try await settle()
        shell.shows = false
        try await settle()
        #expect(rows() == ["파스타 4"])
        shell.shows = true
        try await settle()
        #expect(field == nil && !shell.hidesTabBar && rows() == ["파스타 4"])
    }

    @Test("앱이 뒤로 가면 그 자리에서 저장하고, 이어 써도 한 줄이에요")
    func backgrounds() async throws {
        defer { close() }
        try await open()
        try await tap(4)
        try type("파스")
        try await settle()
        try goBackground()
        try await settle()
        #expect(rows() == ["파스 4"] && field?.isFirstResponder == true)
        try type("타")
        try goBackground()
        try await tap(4)
        #expect(rows() == ["파스타 4"])
    }

    @Test("고쳐 쓰던 줄이 다른 기기에서 지워져도 쓰던 글자는 한 번 남아요")
    func deletedElsewhere() async throws {
        defer { close() }
        try await open()
        try await tap(4)
        try type("파스타")
        try goBackground()
        try await settle()
        let entry = try #require(store.entries(inWeekOf: .now).first)
        _ = try store.delete(entry)
        try await settle()
        #expect(field?.isFirstResponder == true && field?.logicalText == "파스타")
        try await tap(4)
        #expect(rows() == ["파스타 4"])
    }

    @Test("99개가 차면: 새로 안 열리고, 쓰다가 차면 그 줄에 남아요")
    func full() async throws {
        defer { close() }
        for index in 0..<98 { _ = try store.add(name: "요리\(index)", weekday: 1, at: .now) }
        try await open()
        try await tap(2)
        try type("카레")
        try pressReturn()
        try await settle()
        #expect(field?.logicalText == "카레" && isShown(Toast.spokenText(MealPlanView.pageFullMessage)))
        try await tap(2)
        #expect(store.entries(inWeekOf: .now).count == 99 && field == nil)
        try await tap(3)
        #expect(field == nil && store.entries(inWeekOf: .now).count == 99)
    }

    // MARK: 스크롤

    private func frame(_ label: String) throws -> CGRect {
        try #require(elements(window).last { $0.accessibilityLabel == label }, "\(label) 없음").accessibilityFrame
    }

    /// 쓰는 줄 아래 끝이 키보드(없으면 창 아래) 위에 있는지.
    private func rowIsAboveKeyboard() throws -> Bool {
        let field = try #require(field)
        let bottom = field.convert(field.bounds, to: window).maxY
        return bottom <= window.keyboardLayoutGuide.layoutFrame.minY || window.keyboardLayoutGuide.layoutFrame.isEmpty && bottom <= window.bounds.maxY
    }

    private func seedWeek(unset: Int = 2) throws {
        for index in 0..<unset { _ = try store.add(name: "미정\(index)") }
        for day in 1...7 { for index in 0..<3 { _ = try store.add(name: "요리\(day)\(index)", weekday: day) } }
    }

    @Test("맨 아래로 내린 채 직접 쓰기: 요일 미정 종이가 머리부터 보이고, 이어 써도 머리가 그대로 있어요")
    func revealsWholePaper() async throws {
        defer { close() }
        try seedWeek()
        memory.plannerOffset = 5000
        try await open()
        let bottom = memory.plannerOffset
        #expect(bottom > 300)
        try await press("요리 카드 고르기")
        try await press("직접 써서 추가할래요")
        try await settle()
        let top = try frame("요리 카드 고르기").maxY
        let header = try frame("요일 미정, 2개")
        #expect(header.minY >= top && header.minY < top + 40)
        #expect(try frame("미정0").minY > header.minY)
        #expect(try rowIsAboveKeyboard())
        for name in ["김밥", "라면", "우동"] {
            try type(name)
            try pressReturn()
            try await settle()
            #expect(abs(try frame("요일 미정, \(store.entries(inWeekOf: .now).filter { $0.weekday == nil }.count)개").minY - header.minY) < 1)
        }
    }

    @Test("머리가 위로 잘린 요일 종이에 쓰면 머리까지 내려와요")
    func revealsCutHeader() async throws {
        defer { close() }
        try seedWeek(unset: 0)
        memory.plannerOffset = 190 + 60 // 화요일 머리가 위로 가려진 자리
        try await open()
        let top = try frame("요리 카드 고르기").maxY
        #expect(try frame("화요일 \(dayNumber(2))일").minY < top)
        try await tap(2)
        #expect(try frame("화요일 \(dayNumber(2))일").minY >= top)
        #expect(try rowIsAboveKeyboard())
    }

    @Test("종이가 다 보이면 스크롤하지 않아요")
    func staysWhenVisible() async throws {
        defer { close() }
        try seedWeek(unset: 0)
        memory.plannerOffset = 100 // 화요일 종이가 다 보이는 자리
        try await open()
        let before = memory.plannerOffset
        #expect(abs(before - 100) < 1)
        try await tap(2)
        try type("김밥")
        try await settle()
        #expect(abs(memory.plannerOffset - before) < 1)
    }

    @Test("종이가 화면보다 길면 쓰는 줄이 먼저 보여요")
    func longPaper() async throws {
        defer { close() }
        try seedWeek(unset: 20)
        memory.plannerOffset = 5000
        memory.isUnsetExpanded = true
        try await open()
        try await tap(nil)
        try await settle()
        #expect(try rowIsAboveKeyboard())
        #expect(try frame("요일 미정, 20개").minY < 0)
        let y = try #require(field).convert(CGPoint.zero, to: window).y
        try type("김밥")
        try pressReturn()
        try await settle()
        #expect(abs(try #require(field).convert(CGPoint.zero, to: window).y - y) < 1)
    }

    private func dayNumber(_ weekday: Int) -> Int {
        let day = MealPlannerDay.week(of: .now, entries: [])[weekday - 1].date
        return MealWeek.calendar().component(.day, from: day)
    }

    @Test("보여 줄 자리: 들어가면 종이 전체, 안 들어가면 쓰는 줄 아래부터 위로")
    func revealRange() {
        #expect(MealPaperReveal.range(paperHeight: 182, rowTop: 147, viewport: 400) == -8...190)
        #expect(MealPaperReveal.range(paperHeight: 384, rowTop: 59, viewport: 400) == -8...392)
        #expect(MealPaperReveal.range(paperHeight: 600, rowTop: 560, viewport: 400) == 196...596)
        #expect(MealPaperReveal.range(paperHeight: 600, rowTop: 59, viewport: 400) == -8...95)
        #expect(MealPaperReveal.rowTop(firstRow: 59, lineCounts: []) == 59)
        #expect(MealPaperReveal.rowTop(firstRow: 59, lineCounts: [2, 1]) == 191)
    }

    // MARK: 순수 계산

    @Test("쓰는 동안의 종이 높이: 빈 요일 96, 자리가 남으면 그대로, 꽉 차면 한 줄 더")
    func heights() {
        #expect(MealPlannerView.writingHeight(saved: []) == 96)
        #expect(MealPlannerView.writingHeight(saved: [1, 1]) == 182)
        #expect(MealPlannerView.writingHeight(saved: [1, 1, 1]) == 226)
        #expect(MealPlannerView.writingHeight(saved: [1, 1, 1, 1, 1]) == 314)
    }

    @Test("쓰는 줄 자리: 새 줄은 맨 아래, 고쳐 쓰는 줄은 그 자리, 줄이 사라졌으면 맨 아래")
    func lines() throws {
        let entries = try ["가", "나"].map { try store.add(name: $0, weekday: 1) }
        func ids(_ editing: UUID?) -> [String] { MealPaperLine.lines(entries, isWriting: true, editing: editing).map(\.id) }
        let (a, b, editor) = (entries[0].id.uuidString, entries[1].id.uuidString, MealPaperLine.editor.id)
        #expect(ids(nil) == [a, b, editor] && ids(entries[0].id) == [editor, b] && ids(UUID()) == [a, b, editor])
        #expect(MealPaperLine.lines(entries, isWriting: false, editing: nil).map(\.id) == [a, b])
    }
}
