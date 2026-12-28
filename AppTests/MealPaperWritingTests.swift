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
    let hintSeen: Bool

    private var store: MealPlanStore { MealPlanStore(context: container.mainContext) }

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        ToastSpokenTextTests.enableAccessibilityTree()
        introSeen = UserDefaults.standard.bool(forKey: DishPickerIntroRecord.key)
        UserDefaults.standard.set(true, forKey: DishPickerIntroRecord.key)
        hintSeen = UserDefaults.standard.bool(forKey: MealPressHintRecord.key)
        UserDefaults.standard.set(true, forKey: MealPressHintRecord.key)
        memory.screen = .planner
    }

    private func close() {
        window.rootViewController = nil
        window.isHidden = true
        UserDefaults.standard.set(introSeen, forKey: DishPickerIntroRecord.key)
        UserDefaults.standard.set(hintSeen, forKey: MealPressHintRecord.key)
    }

    /// 화면이 사라지는 것(탭 바꿈)까지 볼 수 있는 틀.
    @Observable final class Shell {
        var shows = true
        var hidesTabBar = false
        var now = Date.now
    }

    private struct Host: View {
        let shell: Shell
        let memory: MealPlanMemory
        var body: some View {
            ZStack {
                if shell.shows {
                    MealPlanView(now: shell.now, memory: memory)
                        .id(MealWeek.key(for: shell.now)) // `MealPlanTab`과 같아요
                        .onPreferenceChange(AppTabBarHiddenKey.self) { value in MainActor.assumeIsolated { shell.hidesTabBar = value } }
                }
            }
        }
    }

    @discardableResult
    private func open(now: Date = .now) async throws -> Shell {
        let shell = Shell()
        shell.now = now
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

    /// 바쁜 기기에서도 흔들리지 않게 될 때까지 기다려요 (안 되면 3초).
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<60 where !isDone() { try await Task.sleep(for: .milliseconds(50)) }
    }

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
        // 도구는 키보드가 다 내려간 다음에 나와요 — 바쁜 기기에선 0.7초를 넘겨요.
        try await wait { !shell.hidesTabBar && isShown("리스트 뷰로 바꾸기") }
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

    // MARK: 쓰는 중에 다른 요리 꾹 누르기 (사용자 2026-12-29)

    private func catcher() throws -> LongPressCatcher.CatcherView {
        func all(_ view: UIView) -> [LongPressCatcher.CatcherView] {
            (view as? LongPressCatcher.CatcherView).map { [$0] } ?? view.subviews.flatMap(all)
        }
        return try #require(all(window).first)
    }

    private func pressFrame(_ label: String) throws -> CGRect {
        let element = try #require(elements(window).first { ($0.accessibilityLabel ?? "").hasPrefix(label) }, "\(label) 없음")
        return window.convert(element.accessibilityFrame, from: window.screen.coordinateSpace)
    }

    /// 꾹 눌러요. 메뉴가 못 뜨면 `false`.
    private func longPress(_ label: String) throws -> Bool {
        let catcher = try catcher(), frame = try pressFrame(label)
        let point = CGPoint(x: frame.minX + 20, y: frame.midY)
        guard catcher.canPress(point) else { return false }
        catcher.onPress(point)
        return true
    }

    enum PressCase: CaseIterable { case samePaper, otherPaper, fromUnset, list }

    @Test("쓰다가 다른 요리를 꾹 누르면: 조합 중인 글자까지 저장하고 키보드를 내리며 바로 그 요리의 메뉴가 떠요. 도구 · 탭 바는 메뉴가 닫힌 뒤에", arguments: PressCase.allCases)
    func longPressWhileWriting(at place: PressCase) async throws {
        defer { close() }
        memory.screen = place == .list ? .list : .planner
        for (name, day) in [("카레", 1), ("김밥", 1), ("탕수육", 3)] { _ = try store.add(name: name, weekday: day) }
        if place == .fromUnset { _ = try store.add(name: "라면", weekday: nil); memory.isUnsetExpanded = true }
        let shell = try await open()
        let target = place == .otherPaper ? "탕수육" : "김밥"
        let dish = try #require(store.entries(inWeekOf: .now).first { $0.name == target })
        let day: Int? = switch place { case .samePaper, .otherPaper: 1; case .fromUnset, .list: nil }
        if place == .list { try await press("새 요리 적기") } else { try await tap(day) }
        try #require(field).setMarkedText("우동", selectedRange: NSRange(location: 2, length: 0))
        let before = try pressFrame(target)
        #expect(try longPress(target))
        // 기다리지 않고 바로, 누른 그 자리에서.
        let menu = try #require(menus.menu)
        #expect(menus.isActive && menu.sourceID == dish.id && menu.title == "\(target) 메뉴")
        #expect(abs(menu.origin.y + MealLiftedRow.padding.height - (before.minY + (place == .list ? before.height - 28 : 16) / 2)) < 9)
        #expect(rows().contains("우동 \(day ?? 0)") && rows().filter { $0.hasPrefix("우동") }.count == 1)
        // 손가락을 떼는 것은 누르기가 아니에요.
        memory.tapPaper?(day)
        try await Task.sleep(for: .milliseconds(1500))
        #expect(field == nil && !MealLineField.isAnyFieldFocused && menus.isActive)
        #expect(shell.hidesTabBar == (place != .list))
        menus.dismiss()
        #expect(menus.returnOrigin == menu.sourceOrigin())
        try await settle()
        #expect(menus.menu == nil && !shell.hidesTabBar && isShown(place == .list ? "포스트잇 뷰로 바꾸기" : "리스트 뷰로 바꾸기"))
        // 메뉴가 하는 일 · 실행취소는 누른 요리에.
        #expect(try longPress(target))
        try await settle()
        menus.perform(try #require(menus.menu?.items.first { $0.title == "금요일" }))
        try await settle()
        #expect(dish.weekday == 5)
        try await press("실행취소")
        #expect(dish.weekday == (place == .otherPaper ? 3 : 1))
    }

    @Test("쓰다가 꾹 누르기: 빈 새 줄은 없어지고 줄이 옮겨 간 새 자리로 돌아가요, 쓰는 그 줄은 메뉴가 안 떠요")
    func longPressWhileRowsMove() async throws {
        defer { close() }
        // 두 줄 이름을 고치는 동안은 한 줄이라, 닫으면 아래 줄이 44 내려가요.
        _ = try store.add(name: Self.twoLines, weekday: 1)
        let dish = try store.add(name: "김밥", weekday: 1)
        try await open()
        try await press(Self.twoLines)
        let editing = try #require(field)
        let own = editing.convert(editing.bounds, to: window)
        #expect(try !catcher().canPress(CGPoint(x: own.minX + 20, y: own.midY)))
        #expect(try longPress("김밥"))
        let start = try #require(menus.menu).origin
        try await settle()
        menus.perform(LiftedMenuItem(id: "", icon: .memo, title: "", action: nil))
        #expect(abs(try #require(menus.returnOrigin).y - start.y - 44) < 1 && menus.returnOrigin?.x == start.x)
        try await settle()
        // 빈 새 줄.
        try await tap(1)
        #expect(try longPress("김밥"))
        #expect(rows() == ["\(Self.twoLines) 1", "김밥 1"])
        menus.perform(try #require(menus.menu?.items.last))
        try await settle()
        #expect(rows() == ["\(Self.twoLines) 1"] && store.entry(id: dish.id) == nil)
        try await press("실행취소")
        #expect(rows() == ["\(Self.twoLines) 1", "김밥 1"])
    }

    @Test("쓰는 중에 화면 아래쪽 줄 꾹 누르기: 리스트 뷰는 요일 띠, 포스트잇 뷰는 키보드 바로 위까지 되고 그 뒤에 가린 줄은 안 돼요 — 고쳐 쓰는 중 · 빈 새 줄",
          arguments: [MealPlanScreen.list, .planner], [true, false])
    func longPressDownToTheEdge(screen: MealPlanScreen, startsNew: Bool) async throws {
        defer { close() }
        memory.screen = screen
        memory.listOffset = 0
        let keyboard = KeyboardLog()
        for index in 0..<20 { _ = try store.add(name: "요리\(index)", weekday: screen == .list ? nil : 1) }
        try await open()
        if !startsNew { try await press("요리1") } else if screen == .list { try await press("새 요리 적기") } else { try await tap(1) }
        try await settle()
        // 가리는 것의 위 끝: 요일 띠(`월` 버튼) 또는 키보드. 빈 새 줄은 맨 아래라 그 줄 바로 위 요리까지예요.
        let edge: CGFloat
        if startsNew {
            let field = try #require(field)
            edge = field.convert(field.bounds, to: window).minY
        } else if screen == .list {
            let bar = try #require(elements(window).first { ($0.accessibilityLabel ?? "").hasPrefix("월요일") && $0.accessibilityTraits.contains(.button) })
            edge = window.convert(bar.accessibilityFrame, from: window.screen.coordinateSpace).minY
        } else {
            edge = try #require(keyboard.top)
        }
        let catcher = try catcher()
        // 줄 간격 44마다 이름이 있어서, 가려진 곳까지 한 줄 높이를 훑으면 꼭 이름을 지나요.
        func hits(_ range: StrideTo<CGFloat>) -> [CGFloat] { range.filter { catcher.canPress(CGPoint(x: 80, y: $0)) } }
        let visible = hits(stride(from: edge - 43, to: edge - 1, by: 2)), hidden = startsNew ? [] : hits(stride(from: edge + 8, to: edge + 52, by: 2))
        #expect(visible.count > 15, "\(visible)")
        #expect(hidden.isEmpty, "\(hidden)")
        let y = try #require(visible.last)
        let count = rows().count
        catcher.onPress(CGPoint(x: 80, y: y))
        #expect(menus.isActive)
        try await wait { field == nil }
        #expect(field == nil && rows().count == count) // 빈 새 줄은 안 남아요
        menus.dismiss()
        try await settle()
    }

    @Test("쓰다가 연 메뉴가 닫힌 뒤에도 귀퉁이 종이 버튼의 VoiceOver 자리는 종이만큼이에요 (화면 전체가 아니에요)", arguments: [MealPlanScreen.list, .planner])
    func switchPaperFrameAfterMenu(screen: MealPlanScreen) async throws {
        defer { close() }
        memory.screen = screen
        for name in ["카레", "김밥"] { _ = try store.add(name: name, weekday: 1) }
        try await open()
        let label = MealSwitchPaper.accessibilityLabel(from: screen)
        let before = try pressFrame(label)
        #expect(before.width <= MealSwitchPaper.hitSize.width && before.height <= MealSwitchPaper.hitSize.height)
        if screen == .list { try await press("새 요리 적기") } else { try await tap(1) }
        try type("우동")
        #expect(try longPress("김밥"))
        try await settle()
        menus.dismiss()
        try await wait { isShown(label) }
        try await settle()
        #expect(try pressFrame(label) == before)
    }

    private static let twoLines = "매콤달콤 제육볶음이랑 바삭한 감자전 그리고 된장국"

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

    /// 키보드가 내려가려 했는지.
    private final class KeyboardLog: NSObject {
        private(set) var hides = 0
        /// 떠 있는 키보드의 위 끝 (화면 좌표).
        private(set) var top: CGFloat?
        override init() {
            super.init()
            NotificationCenter.default.addObserver(self, selector: #selector(hid), name: UIResponder.keyboardWillHideNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(shows), name: UIResponder.keyboardWillShowNotification, object: nil)
        }
        @objc private func hid() { hides += 1 }
        @objc private func shows(_ note: Notification) { top = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.minY }
    }

    @Test("다른 종이로 옮겨 갈 때 키보드가 안 내려가요: 이름 누르기 · VoiceOver '수요일에 요리 적기'", arguments: [true, false])
    func keyboardStaysWhileMoving(tapsName: Bool) async throws {
        defer { close() }
        _ = try store.add(name: "탕수육", weekday: 3)
        try await open()
        try await tap(1)
        try type("김밥")
        try await settle()
        let log = KeyboardLog()
        if tapsName { try await press("탕수육") } else { try await runAction("수요일에 요리 적기") }
        #expect(log.hides == 0)
        #expect(field?.isFirstResponder == true && field?.accessibilityLabel == "수요일, 요리 이름")
        #expect(rows().contains("김밥 1"))
    }

    @Test("닫자마자 다시 써도 입력 칸이 포커스를 잡고 그대로 있어요")
    func reopensWhileClosing() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        try await open()
        try await tap(1)
        let close = try #require(memory.tapPaper)
        close(1)
        try await Task.sleep(for: .milliseconds(150))
        let again = try #require(memory.tapPaper)
        again(1)
        try await Task.sleep(for: .milliseconds(1200))
        #expect(field?.isFirstResponder == true)
        try type("김밥")
        try await tap(1)
        #expect(rows() == ["제육덮밥 1", "김밥 1"])
    }

    /// ⌫ 한 번 (화면 키보드가 길게 누를 때도 이걸 되풀이해요).
    private func backspace(_ count: Int = 1) throws { for _ in 0..<count { try #require(field).deleteBackward() } }

    @Test("⌫: 빈 새 줄에서 전부터 있던 요리 글자 끝으로 올라가 이어 지워요 — 요일 종이 · 요일 미정", arguments: [1, nil] as [Int?])
    func backspaceIntoOldDish(weekday: Int?) async throws {
        defer { close() }
        memory.isUnsetExpanded = true
        let old = try store.add(name: "제육덮밥", weekday: weekday, dishKey: "제육덮밥")
        _ = try store.add(name: "김밥", weekday: 3)
        let day = weekday ?? 0, order = old.order
        try await open()
        try await tap(weekday)
        let first = try #require(field)
        try backspace()
        #expect(first.logicalText == "제육덮밥" && old.dishKey == "제육덮밥") // 올라가기만 하면 그대로예요
        try await settle()
        #expect(field === first && first.isFirstResponder && first.characterSelection == 4..<4)
        try backspace()
        try await settle()
        try await tap(weekday)
        // 요일 · 순서는 그대로, 이름이 바뀌면 레시피 연결은 풀려요 (리스트 뷰와 같은 `MealPlanStore.update`).
        #expect(rows() == ["제육덮 \(day)", "김밥 3"] && old.order == order && old.dishKey == nil)
    }

    @Test("⌫ 길게 누르기: 옛 요리 여러 개를 이어 지우고 첫 줄 맨 앞에서 멈춰요 — 다른 종이로 안 넘어가고, 닫으면 빈 줄이 없어요")
    func backspaceHeld() async throws {
        defer { close() }
        _ = try store.add(name: "김밥", weekday: 1)
        for name in ["카레", "우동", "라면"] { _ = try store.add(name: name, weekday: 2) }
        try await open()
        try await tap(2)
        let first = try #require(field)
        // 빈 줄 1 + 라면 2 + 빈 줄 1 + 우동 2 + 빈 줄 1 + 카레 2, 그 뒤는 아무 일도 없어요.
        for _ in 0..<15 {
            try backspace()
            try await Task.sleep(for: .milliseconds(30))
        }
        try await settle()
        #expect(field === first && first.isFirstResponder && first.logicalText.isEmpty)
        #expect(rows() == ["김밥 1", "카레 2"]) // 저장은 닫을 때
        try await tap(2)
        #expect(field == nil && rows() == ["김밥 1"])
        #expect(store.entries(inWeekOf: .now).count == 1)
    }

    @Test("⌫: 글자가 있는 줄 맨 앞이면 윗줄에 붙고, 30자를 넘으면 그대로예요")
    func backspaceMerges() async throws {
        defer { close() }
        let long = String(repeating: "가", count: 28)
        _ = try store.add(name: "된장", weekday: 1)
        _ = try store.add(name: long, weekday: 2)
        try await open()
        func typeAtStart(_ text: String) throws {
            try type(text)
            let field = try #require(field)
            field.restoreSelection(utf16Offset: MealLineSentinel.utf16Offset(character: 0, in: field.text ?? ""))
        }
        try await tap(1)
        try typeAtStart("국수")
        try backspace()
        try await settle()
        #expect(field?.logicalText == "된장국수" && field?.characterSelection == 2..<2)
        try await tap(1)
        #expect(rows() == ["된장국수 1", "\(long) 2"])
        try await tap(2)
        try typeAtStart("국수집")
        try backspace()
        try await settle()
        #expect(field?.logicalText == "국수집")
        try await tap(2)
        #expect(rows() == ["된장국수 1", "\(long) 2", "국수집 2"])
    }

    @Test("⌫: 윗줄이 그은 요리면 빈 줄만 지우고 키보드를 내려요. 글자가 있으면 아무 일도 없어요")
    func backspaceUnderDone() async throws {
        defer { close() }
        let done = try store.add(name: "제육덮밥", weekday: 1)
        try store.setDone(done, true)
        try await open()
        try await tap(1)
        try type("국")
        let field = try #require(field)
        field.restoreSelection(utf16Offset: MealLineSentinel.utf16Offset(character: 0, in: field.text ?? ""))
        try backspace()
        #expect(field.logicalText == "국")
        field.restoreSelection(utf16Offset: MealLineSentinel.utf16Offset(character: 1, in: field.text ?? ""))
        try backspace(2)
        try await settle()
        #expect(self.field == nil && rows() == ["제육덮밥 1"] && done.isDone)
    }

    @Test("⌫: 한글 조합 중엔 자모만 지우고, 리스트 뷰의 빈 줄은 건너뛰어요")
    func backspaceComposing() async throws {
        defer { close() }
        _ = try store.add(name: "제육덮밥", weekday: 1)
        _ = try store.add(name: "", weekday: 1) // 리스트 뷰에만 보이는 태그 달린 빈 줄
        try await open()
        try await tap(1)
        try #require(field).setMarkedText("ㄱ", selectedRange: NSRange(location: 1, length: 0))
        try backspace()
        try await settle()
        #expect(field?.logicalText == "" && field?.isFirstResponder == true)
        try backspace()
        try await settle()
        #expect(field?.logicalText == "제육덮밥")
    }

    @Test("⌫로 두 줄 이름에 올라가면 고치는 동안 한 줄, 닫으면 다시 두 줄이에요 · 카운터도 맞아요")
    func backspaceIntoLongName() async throws {
        defer { close() }
        let long = "매콤달콤 제육볶음이랑 바삭한 감자전 그리고 된장국"
        #expect(MealNameLines.lines(long, dynamicTypeSize: .large).count == 2)
        _ = try store.add(name: long, weekday: 1)
        try await open()
        let counter = "1개 중 0개 완료"
        #expect(isShown(counter))
        try await tap(1)
        try backspace()
        try await settle()
        #expect(field?.logicalText == long && field?.bounds.height == 28)
        #expect(isShown(counter)) // 고쳐 쓰는 요리도 하나로 세요
        try await tap(1)
        #expect(rows() == ["\(long) 1"] && isShown(long))
    }

    @Test("⌫로 고친 뒤에도 실행취소가 맞아요: 옮기기는 새 이름 그대로 원래 요일로, 지운 요리는 그대로 돌아와요")
    func undoAfterBackspace() async throws {
        defer { close() }
        let moved = try store.add(name: "카레", weekday: 1)
        let gone = try store.add(name: "우동", weekday: 1)
        #expect(MealPlanView.assign(2, to: moved, in: store))
        let removed = try store.delete(gone)
        try await open()
        try await tap(2)
        try backspace(2)
        try await settle()
        try await tap(2)
        #expect(rows() == ["카 2"])
        MealUndo.undoAll([.moved(moved.id, from: 1, to: 2), .deleted(removed)], in: store)
        #expect(rows() == ["카 1", "우동 1"])
        // 그 사이 ⌫로 없어진 요리의 실행취소는 아무 일도 안 해요.
        _ = try store.delete(moved)
        MealUndo.undoAll([.moved(moved.id, from: 2, to: 1), .completed(moved.id)], in: store)
        #expect(rows() == ["우동 1"])
    }

    @Test("요리 위로 올라가 return: 리스트 뷰처럼 바로 아래에 새 줄이 생기고, 이어 적으면 그 순서예요")
    func returnUnderOldDish() async throws {
        defer { close() }
        for name in ["카레", "우동"] { _ = try store.add(name: name, weekday: 1) }
        try await open()
        try await tap(1)
        try backspace(4) // 빈 줄 → 우동 → 글자 둘 → 빈 줄 → 카레
        try await settle()
        #expect(field?.logicalText == "카레")
        try type("빵")
        try pressReturn()
        try type("라면")
        try pressReturn()
        try type("김밥")
        try await settle()
        try await tap(1)
        #expect(rows() == ["카레빵 1", "라면 1", "김밥 1"])
    }

    @Test("요리 이름을 누르면 그 자리에서 고쳐요: 커서는 글자 끝, 요일 · 순서 그대로 — 요일 종이 · 요일 미정", arguments: [1, nil] as [Int?])
    func tapsNameToEdit(weekday: Int?) async throws {
        defer { close() }
        memory.isUnsetExpanded = true
        let dish = try store.add(name: "카레", weekday: weekday, dishKey: "카레")
        _ = try store.add(name: "우동", weekday: weekday)
        let day = weekday ?? 0, order = dish.order
        let shell = try await open()
        let row = try #require(elements(window).first { $0.accessibilityLabel == "카레" })
        #expect(row.accessibilityHint == "두 번 탭하면 고쳐 써요")
        #expect((row.accessibilityCustomActions ?? []).contains { $0.name == "요일 바꾸기" })
        try await press("카레")
        let field = try #require(field)
        #expect(field.isFirstResponder && field.logicalText == "카레" && field.characterSelection == 2..<2)
        #expect(shell.hidesTabBar && menus.menu == nil && !isShown("키보드 내리기")) // `Day Picker` 없음
        #expect(try field.convert(CGPoint.zero, to: window).y < frame("우동").minY)
        // 고치지 않고 닫으면 레시피 연결도 그대로예요.
        try await tap(weekday)
        #expect(self.field == nil && rows() == ["카레 \(day)", "우동 \(day)"] && dish.dishKey == "카레")
        try await press("카레")
        try type("빵")
        try await tap(weekday)
        #expect(rows() == ["카레빵 \(day)", "우동 \(day)"] && dish.order == order && dish.dishKey == nil)
    }

    @Test("요일 미정: 이름 · 그은 이름 · 누르는 자리 · 쓰는 줄이 모두 y 59 줄에 있어요")
    func unsetRowPosition() async throws {
        defer { close() }
        memory.isUnsetExpanded = true
        let dish = try store.add(name: "카레", weekday: nil)
        try await open()
        // 줄(28) 가운데 = 종이 위 끝 + 59 + 14.
        func center(_ label: String) throws -> CGFloat { try frame(label).midY - frame("요일 미정, 1개").minY }
        #expect(abs(try center("카레") - 73) < 0.6)
        try await press("카레")
        let field = try #require(field)
        #expect(abs(try field.convert(field.bounds, to: window).midY - frame("요일 미정, 1개").minY - 73) < 0.6)
        try await tap(nil)
        try store.setDone(dish, true)
        try await settle()
        #expect(abs(try center("카레, 다 만들었어요") - 73) < 0.6)
    }

    @Test("이름을 눌러 다 지우고 닫으면 요리가 없어지고, 가운데에서 return을 누르면 나뉘어요")
    func tappedNameClearedOrSplit() async throws {
        defer { close() }
        for name in ["카레", "김밥라면", "우동"] { _ = try store.add(name: name, weekday: 1) }
        try await open()
        try await press("김밥라면")
        let field = try #require(field)
        field.restoreSelection(utf16Offset: MealLineSentinel.utf16Offset(character: 2, in: field.text ?? ""))
        try await settle() // 커서를 옮긴 바로 그 순간의 return은 키보드가 옮긴 것으로 봐요 (`MealReturnCaretTracker`)
        try pressReturn()
        try await settle()
        #expect(rows() == ["카레 1", "김밥 1", "라면 1", "우동 1"])
        try await tap(1)
        try await press("카레")
        try backspace(2)
        try await tap(1)
        #expect(self.field == nil && rows() == ["김밥 1", "라면 1", "우동 1"])
    }

    @Test("쓰던 중 다른 요리 이름을 누르면 저장하고 옮겨 가요: 같은 종이 · 다른 종이, 한글 조합 중에도 · 도구가 안 번쩍여요", arguments: [1, 3, nil] as [Int?])
    func tapMovesToOtherDish(weekday: Int?) async throws {
        defer { close() }
        memory.isUnsetExpanded = true
        _ = try store.add(name: "카레", weekday: 1)
        _ = try store.add(name: "우동", weekday: weekday)
        let day = weekday ?? 0
        let shell = try await open()
        try await tap(1)
        try #require(field).setMarkedText("잡채", selectedRange: NSRange(location: 2, length: 0))
        try await settle()
        let target = try #require(elements(window).first { $0.accessibilityLabel == "우동" })
        #expect(target.accessibilityActivate())
        for _ in 0..<25 {
            try await Task.sleep(for: .milliseconds(20))
            #expect(shell.hidesTabBar && !isShown("리스트 뷰로 바꾸기"))
        }
        try await settle()
        let field = try #require(field)
        #expect(field.isFirstResponder && field.logicalText == "우동" && field.characterSelection == 2..<2)
        #expect(field.accessibilityLabel == "\(MealPaperText.place(weekday)), 요리 이름")
        #expect(rows().sorted() == ["우동 \(day)", "잡채 1", "카레 1"].sorted())
        try type("면")
        try await tap(weekday)
        #expect(self.field == nil && !shell.hidesTabBar && rows().sorted() == ["우동면 \(day)", "잡채 1", "카레 1"].sorted())
    }

    @Test("빈 새 줄에서 다른 종이의 이름을 누르면 빈 줄은 안 남아요")
    func tapFromBlankLine() async throws {
        defer { close() }
        _ = try store.add(name: "우동", weekday: 3)
        try await open()
        try await tap(1)
        try await press("우동")
        #expect(field?.logicalText == "우동" && field?.isFirstResponder == true)
        #expect(store.entries(inWeekOf: .now).count == 1)
    }

    @Test("다 만든 요리를 누르면 리스트 뷰와 같은 토스트만, 쓰는 중이면 저장하고 닫은 뒤에 떠요")
    func tapDoneDish() async throws {
        defer { close() }
        let done = try store.add(name: "카레", weekday: 1)
        try store.setDone(done, true)
        try await open()
        func showsLocked() -> Bool { elements(window).contains { ($0.accessibilityLabel ?? "").contains(MealPlanView.doneLockedMessage) } }
        try await press("카레, 다 만들었어요")
        #expect(field == nil && showsLocked())
        try await tap(2)
        try type("우동")
        try await press("카레, 다 만들었어요")
        #expect(field == nil && showsLocked() && rows() == ["카레 1", "우동 2"])
    }

    @Test("꾹 누르기 안내: 짧게 누를 땐 안 뜨고, 이름을 처음 고치고 닫았을 때 한 번만 떠요")
    func pressHintOnce() async throws {
        defer { close() }
        UserDefaults.standard.removeObject(forKey: MealPressHintRecord.key) // 앞 버전에서 올라온 때와 같아요
        _ = try store.add(name: "카레", weekday: 1)
        try await open()
        func showsHint() -> Bool { elements(window).contains { ($0.accessibilityLabel ?? "").contains(MealPlanView.pressHint) } }
        try await press("카레")
        #expect(!showsHint())
        try await tap(1) // 안 고치고 닫음
        #expect(!showsHint() && !MealPressHintRecord().isShown)
        try await tap(1) // 새로 적은 것도 고친 게 아니에요
        try type("우동")
        try await tap(1)
        #expect(!showsHint())
        try await press("카레")
        try type("빵")
        try await settle()
        #expect(!showsHint())
        try await tap(1)
        #expect(showsHint() && MealPressHintRecord().isShown)
        try await Task.sleep(for: .seconds(4))
        #expect(!showsHint())
        try await press("카레빵")
        try type("집")
        try await tap(1)
        #expect(!showsHint() && rows() == ["카레빵집 1", "우동 1"])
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

    enum Leaving: CaseIterable { case tab, week }

    @Test("리스트 뷰 · 포스트잇 뷰: 쓰다가 탭 · 주가 바뀌면 조합 중인 글자까지 한 번만 저장해요 — 새 요리 · 뒤로 갔다 와 이어 쓴 요리 · 빈 줄",
          arguments: [MealPlanScreen.list, .planner], Leaving.allCases)
    func leavingSaves(screen: MealPlanScreen, leaving: Leaving) async throws {
        defer { close() }
        memory.screen = screen
        let shell = try await open()
        let thisWeek = shell.now
        func leave() async throws {
            switch leaving {
            case .tab: shell.shows = false
            case .week: shell.now = thisWeek.addingTimeInterval(7 * 86_400)
            }
            try await settle()
            #expect(field == nil)
            #expect(!MealLineField.isAnyFieldFocused)
            shell.shows = true
            shell.now = thisWeek
            try await settle()
        }
        func write() async throws {
            if screen == .planner { try await tap(4) } else { try await press(rows().isEmpty ? MealPlanView.Layout.placeholder : "새 요리 적기") }
        }
        let day = screen == .planner ? 4 : 0
        try await write()
        try #require(field).setMarkedText("우동", selectedRange: NSRange(location: 2, length: 0))
        try await leave()
        #expect(rows() == ["우동 \(day)"])
        // 앱이 뒤로 갔다 온 뒤 이어 쓰다가 떠나도 한 줄이에요.
        try await write()
        try type("잡")
        try goBackground()
        try type("채")
        try await leave()
        #expect(rows() == ["우동 \(day)", "잡채 \(day)"])
        // 안 적고 떠나면 줄이 안 생겨요.
        try await write()
        try await leave()
        #expect(rows() == ["우동 \(day)", "잡채 \(day)"])
        #expect(store.entries(inWeekOf: thisWeek.addingTimeInterval(7 * 86_400)).isEmpty)
    }

    @Test("일요일 자정을 넘겨 적어도 보던 주에 남고 화면에 보여요: return · 닫기 · 앱이 뒤로 감 — 리스트 뷰 · 포스트잇 뷰", arguments: [MealPlanScreen.list, .planner])
    func writesPastMidnight(screen: MealPlanScreen) async throws {
        defer { close() }
        memory.screen = screen
        // 화면은 지난주 장인데 지금 시각은 이번 주 = 자정을 넘긴 채 켜 둔 앱.
        let page = Date.now.addingTimeInterval(-7 * 86_400)
        _ = try store.add(name: "김밥", weekday: 7, at: page)
        try await open(now: page)
        if screen == .planner { try await tap(7) } else { try await press("새 요리 적기") }
        try type("우동")
        try pressReturn()
        try type("잡채")
        try goBackground()
        #expect(rows().isEmpty)
        try type("밥")
        try #require(field).resignFirstResponder()
        try await settle()
        #expect(store.entries(inWeekOf: page).map(\.name) == ["김밥", "우동", "잡채밥"] && rows().isEmpty)
        #expect(isShown("우동") && isShown("잡채밥"))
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

    // MARK: 형광펜 띠

    /// 이름 왼쪽 여백의 띠 진하기(0–1)와 이름 자리의 거의 검은 점 수. 어두운 종이에서만 써요.
    private func bandAndInk(_ row: CGRect) -> (band: Double, ink: Int) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        // 누르는 자리(= 접근성 자리)는 이름보다 사방 8 커요.
        let area = CGRect(x: row.minX + 8 - 24, y: row.minY + 8, width: 100, height: 28).integral
        let image = UIGraphicsImageRenderer(size: area.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds.offsetBy(dx: -area.minX, dy: -area.minY), afterScreenUpdates: false)
        }
        let width = Int(area.width), height = Int(area.height)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
        func pixel(_ x: Int, _ y: Int) -> [Int] { (0..<3).map { Int(data[(y * width + x) * 4 + $0]) } }
        // 글자 · 그은 선이 안 닿는 위쪽 줄(y 3)에서 띠 안과 종이 바탕의 빨강을 견줘요. 토요일 파란 종이에선 0 → 약 145로 올라요.
        func red(_ xs: ClosedRange<Int>) -> Double { Double(xs.map { pixel($0, 3)[0] }.reduce(0, +)) / Double(xs.count) }
        let paper = pixel(16, 3)
        guard paper[2] > 200, paper[0] < 90 else { return (0, 0) } // 실행취소로 스크롤돼 다른 종이가 왔어요.
        let band = (red(28...60) - red(13...19)) / 145
        var ink = 0
        for y in 0..<height { for x in 24..<width where pixel(x, y).max()! < 70 { ink += 1 } }
        return (band, ink)
    }

    enum BandEnd: CaseIterable { case fades, undone }

    @Test("토요일로 옮긴 두 줄 · 그은 요리: 바쁜 기기에서 띠가 꺼져도, 꺼지는 중에 실행취소해도 검은 이름만 남지 않아요", arguments: BandEnd.allCases)
    func blackInkEndsWithBand(end: BandEnd) async throws {
        defer { close() }
        let name = "매콤달콤 제육볶음이랑 바삭한 감자전 그리고 된장국"
        try store.setDone(store.add(name: name, weekday: 5), true)
        try await open()
        try await runAction("요일 바꾸기")
        try await press("토요일")
        let label = "\(name), 다 만들었어요"
        var seen: [(band: Double, ink: Int)] = []
        func sample() throws { seen.append(bandAndInk(try frame(label))) }
        for _ in 0..<200 where (seen.last?.band ?? 0) < 0.9 {
            try sample()
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(try #require(seen.last).band >= 0.9 && #require(seen.last).ink > 20)
        seen = seen.suffix(1)
        switch end {
        case .fades:
            // 화면이 0.35초씩 멈추는 기기.
            for _ in 0..<8 {
                Self.block(0.35)
                try await Task.sleep(for: .milliseconds(10))
                try sample()
            }
        case .undone:
            for _ in 0..<200 where try #require(seen.last).band > 0.85 {
                try await Task.sleep(for: .milliseconds(8))
                try sample()
            }
            let undo = try #require(elements(window).last { $0.accessibilityLabel == "실행취소" })
            let row = try frame(label)
            _ = undo.accessibilityActivate()
            for _ in 0..<12 {
                try await Task.sleep(for: .milliseconds(16))
                seen.append(bandAndInk(row))
            }
        }
        #expect(!seen.contains { $0.ink > 20 && $0.band < 0.05 }, "\(seen)")
        #expect(try #require(seen.last).band < 0.05)
    }

    private static func block(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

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

    @Test("긴 종이에서 ⌫로 계속 올라가도 쓰는 줄이 늘 보여요")
    func backspaceScrolls() async throws {
        defer { close() }
        for index in 0..<14 { _ = try store.add(name: "밥\(index % 10)", weekday: 1) }
        try await open()
        try await tap(1)
        #expect(try rowIsAboveKeyboard())
        for _ in 0..<10 {
            try backspace(3)
            try await Task.sleep(for: .milliseconds(60))
        }
        try await settle()
        let field = try #require(field), top = try frame("요리 카드 고르기").maxY
        #expect(try rowIsAboveKeyboard() && field.convert(CGPoint.zero, to: window).y >= top)
    }

    @Test("요리가 가득(99개) · 줄이 가득(198줄)이어도 있는 요리는 ⌫로 고쳐요")
    func backspaceWhenFull() async throws {
        defer { close() }
        for index in 0..<98 { _ = try store.add(name: "요리\(index)", weekday: 1) }
        for _ in 0..<99 { _ = try store.add(name: "") }
        try await open()
        try await tap(2)
        try type("카레") // 요리 99 · 줄 198
        try pressReturn()
        try await settle()
        #expect(field?.logicalText == "카레" && store.entries(inWeekOf: .now).count == 198)
        try backspace()
        try await tap(2)
        #expect(rows().last == "카 2" && store.entries(inWeekOf: .now).count == 198)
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
        // 스크롤은 줄이 그려진 다음에 끝나요 — 바쁜 기기에선 0.7초를 넘겨요 (늘 제자리로 와요, 2026-12-29에 화면을 멈춰 가며 재 봤어요).
        try await wait { field.map { abs($0.convert(CGPoint.zero, to: window).y - y) < 1 } == true }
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
        func height(_ saved: [Int], isEmptyPaper: Bool = false) -> CGFloat { MealPlannerView.writingHeight(saved: saved, isEmptyPaper: isEmptyPaper) }
        #expect(height([], isEmptyPaper: true) == 96)
        #expect(height([]) == 182) // 하나뿐인 요리를 고쳐 쓸 땐 종이가 그대로
        #expect(height([1, 1]) == 182)
        #expect(height([1, 1, 1]) == 226)
        #expect(height([1, 1, 1, 1, 1]) == 314)
    }

    @Test("쓰는 줄 자리: 새 줄은 맨 아래, 고쳐 쓰는 줄은 그 자리, 줄이 사라졌으면 맨 아래")
    func lines() throws {
        let entries = try ["가", "나"].map { try store.add(name: $0, weekday: 1) }
        func ids(_ editing: UUID?) -> [String] { MealPaperLine.lines(entries, isWriting: true, editing: editing).map(\.id) }
        let (a, b, editor) = (entries[0].id.uuidString, entries[1].id.uuidString, MealPaperLine.editor.id)
        #expect(ids(nil) == [a, b, editor] && ids(entries[0].id) == [editor, b] && ids(UUID()) == [a, b, editor])
        #expect(MealPaperLine.lines(entries, isWriting: true, editing: nil, after: entries[0].id).map(\.id) == [a, editor, b])
        #expect(MealPaperLine.above(entries, editing: entries[1].id).map(\.name) == ["가"])
        #expect(MealPaperLine.above(entries, editing: nil, after: entries[0].id).map(\.name) == ["가"])
        #expect(MealPaperLine.above(entries, editing: entries[0].id, after: entries[1].id).isEmpty)
        #expect(MealPaperLine.lines(entries, isWriting: false, editing: nil).map(\.id) == [a, b])
    }
}
