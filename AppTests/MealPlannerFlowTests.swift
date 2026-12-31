import SwiftData
import SwiftUI
import DesignSystem
import Testing
import UIKit
@testable import Fridge

/// 식단표 화면을 실제 창에 올리고 VoiceOver 동작으로 눌러 봐요 (빈 요일 `+` · 담기 · 직접 쓰기 · 화면과 스크롤 기억).
@MainActor
@Suite("Meal planner flow", .serialized)
struct MealPlannerFlowTests {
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
        // 이 묶음만 따로 돌려도 접근성 요소가 생기게.
        ToastSpokenTextTests.enableAccessibilityTree()
        introSeen = UserDefaults.standard.bool(forKey: DishPickerIntroRecord.key)
        UserDefaults.standard.set(true, forKey: DishPickerIntroRecord.key)
    }

    private func close() {
        window.rootViewController = nil
        window.isHidden = true
        UserDefaults.standard.set(introSeen, forKey: DishPickerIntroRecord.key)
    }

    /// 화요일만 빈 시안 요리들.
    private func seed() throws {
        for (index, row) in DebugLaunchOptions.samplePlannerRows.filter({ $0.weekday != 2 }).enumerated() {
            _ = try store.add(name: row.name, weekday: row.weekday, at: .now.addingTimeInterval(Double(index) * 0.01))
        }
    }

    private func open() async throws {
        window.rootViewController = UIHostingController(rootView: MealPlanView(now: .now, memory: memory)
            .hostedToastLayer(tabBarTop: nil, tabBarHidden: false) // 앱 틀(`RootView`)과 같은 층
            .mealPeelLayer()
            .liftedMenuLayer(menus)
            .modelContainer(container))
        window.makeKeyAndVisible()
        try await settle()
    }

    private func settle() async throws { try await Task.sleep(for: .milliseconds(900)) }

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

    private func press(_ label: String) async throws {
        let target = try #require(elements(window).first { $0.accessibilityLabel == label }, "\(label) 없음")
        #expect(target.accessibilityActivate())
        try await settle()
    }

    private func isShown(_ label: String) -> Bool { elements(window).contains { $0.accessibilityLabel == label } }

    private func runAction(_ name: String, on label: String, wait: Int = 900) async throws {
        let actions = elements(window).filter { $0.accessibilityLabel == label }.flatMap { $0.accessibilityCustomActions ?? [] }
        let action = try #require(actions.first { $0.name == name }, "\(label): \(actions.map(\.name))")
        _ = action.actionHandler?(action)
        try await Task.sleep(for: .milliseconds(wait))
    }

    private func dishes(on weekday: Int?) -> [String] {
        store.entries(inWeekOf: .now).filter { $0.weekday == weekday }.map(\.name)
    }

    private func pickOneCard() async throws {
        let card = try #require(elements(window).compactMap(\.accessibilityLabel).first { $0.hasSuffix(" 카드") })
        try await press(card)
    }

    /// 화면에 있는 그 이름의 요소 (시트 줄 · 버튼처럼 버튼인 것 먼저).
    private func button(_ label: String) throws -> NSObject {
        let found = elements(window).filter { $0.accessibilityLabel == label }
        return try #require(found.last { $0.accessibilityTraits.contains(.button) } ?? found.first, "\(label) 없음")
    }

    private func activate(_ label: String) async throws {
        #expect(try button(label).accessibilityActivate())
        try await settle()
    }

    @Test("빈 화요일 +: 시트에서 고른 미정 요리만 화요일로, 다 만든 요리는 그은 채로 · 실행취소 한 번에 그대로")
    func movesToTuesday() async throws {
        defer { close() }
        try seed()
        let done = try #require(store.entries(inWeekOf: .now).last { $0.weekday == nil })
        try store.setDone(done, true)
        memory.screen = .planner
        let names = dishes(on: nil), before = rows()
        try await open()
        try await activate("화요일로 요리 옮기기")
        #expect(isShown("화요일로 옮기기"))
        // 목록에 스크롤 막대가 없어요 (체크박스를 덮었어요).
        func scrolls(_ view: UIView) -> [UIScrollView] { (view as? UIScrollView).map { [$0] } ?? view.subviews.flatMap(scrolls) }
        let sheet = try #require(window.rootViewController?.presentedViewController?.view)
        #expect(!scrolls(sheet).isEmpty && scrolls(sheet).allSatisfy { !$0.showsVerticalScrollIndicator })
        // 아무것도 안 고른 채로 시작하고, 버튼은 개수 없이 꺼져 있어요.
        #expect(try button("옮기기").accessibilityTraits.contains(.notEnabled))
        let struck = names[2] + ", 다 만들었어요"
        #expect(try [names[0], names[1], struck].allSatisfy { try button($0).accessibilityValue == "선택 안 됨" })
        try await activate(names[0])
        #expect(try button(names[0]).accessibilityValue == "선택됨")
        #expect(try !button("1개 옮기기").accessibilityTraits.contains(.notEnabled))
        try await activate(struck)
        try await activate(names[1])
        #expect(isShown("3개 옮기기"))
        try await activate(names[1]) // 다시 누르면 풀려요
        #expect(rows() == before)
        try await activate("2개 옮기기")
        #expect(dishes(on: 2) == [names[0], names[2]] && dishes(on: nil) == [names[1]] && done.isDone)
        #expect(!isShown("화요일로 옮기기") && isShown("요리 2개를 화요일로 이동했어요."))
        #expect(!isShown("화요일로 요리 옮기기")) // 이제 빈 요일이 아니에요
        #expect(memory.screen == .planner)
        try await activate("실행취소")
        #expect(rows() == before && isShown("화요일로 요리 옮기기"))
    }

    @Test("옮기기 시트를 닫으면 아무것도 안 바뀌고, 다시 열면 고른 것도 처음부터")
    func closesMoveSheet() async throws {
        defer { close() }
        try seed()
        memory.screen = .planner
        try await open()
        let before = rows(), name = dishes(on: nil)[0]
        try await activate("화요일로 요리 옮기기")
        try await activate(name)
        let close = try #require(elements(window).last { $0.accessibilityLabel == "닫기" && $0.accessibilityTraits.contains(.button) })
        #expect(close.accessibilityActivate())
        try await settle()
        #expect(!isShown("화요일로 옮기기") && rows() == before)
        try await activate("화요일로 요리 옮기기")
        #expect(try button(name).accessibilityValue == "선택 안 됨" && isShown("옮기기"))
    }

    @Test("요일 미정 요리가 없으면 빈 요일에 +가 없고, 마지막 하나를 옮기면 다른 빈 요일의 +도 사라져요")
    func addShowsOnlyWithUnset() async throws {
        defer { close() }
        _ = try store.add(name: "카레", weekday: 1)
        let dish = try store.add(name: "김밥")
        memory.screen = .planner
        try await open()
        #expect(isShown("화요일로 요리 옮기기") && isShown("수요일로 요리 옮기기"))
        try await activate("화요일로 요리 옮기기")
        try await activate("김밥")
        try await activate("1개 옮기기")
        #expect(dish.weekday == 2 && isShown("요리를 화요일로 이동했어요."))
        #expect(!elements(window).contains { ($0.accessibilityLabel ?? "").hasSuffix("로 요리 옮기기") })
    }

    @Test("플래너에서 위쪽 +: 담은 요리는 요일 미정으로, 플래너에 그대로")
    func topPlusStaysOnPlanner() async throws {
        defer { close() }
        try seed()
        memory.screen = .planner
        try await open()
        try await press("요리 카드 고르기")
        try await pickOneCard()
        try await press("담기 완료")
        #expect(dishes(on: nil).count == 4)
        #expect(dishes(on: 2).isEmpty)
        #expect(memory.screen == .planner)
        #expect(isShown("요일 미정, 4개"))
    }

    @Test("리스트에서 위쪽 + → 직접 써서 추가할래요: 리스트에 그대로, 안 쓰고 나가면 빈 줄이 안 남아요")
    func typeInsteadFromList() async throws {
        defer { close() }
        try seed()
        let count = store.entries(inWeekOf: .now).count
        try await open()
        try await press("요리 카드 고르기")
        try await press("직접 써서 추가할래요")
        #expect(memory.screen == .list)
        #expect(isShown("키보드 내리기"))
        try await press("키보드 내리기")
        #expect(store.entries(inWeekOf: .now).count == count)
        #expect(dishes(on: 2).isEmpty)
    }

    @Test("플래너 VoiceOver: 완료 · 안 만든 상태로 되돌리기 · 삭제가 리스트와 같은 일을 해요")
    func voiceOverActions() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", weekday: 5, at: .now)
        memory.screen = .planner
        try await open()
        try await runAction("완료", on: "카레")
        #expect(dish.isDone)
        #expect(isShown("요리를 완료했어요."))
        let seed = dish.strokeSeed, doneAt = dish.doneAt
        // 되돌리기도 다른 길과 같은 토스트 · 실행취소 (결정 2026-12-28).
        try await runAction("안 만든 상태로 되돌리기", on: "카레, 다 만들었어요")
        #expect(!dish.isDone && isShown("안 만든 상태로 되돌렸어요."))
        try await press("실행취소")
        #expect(dish.isDone && dish.strokeSeed == seed && dish.doneAt == doneAt)
        try await runAction("안 만든 상태로 되돌리기", on: "카레, 다 만들었어요")
        try await runAction("삭제", on: "카레")
        #expect(store.entries(inWeekOf: .now).isEmpty)
        #expect(memory.screen == .planner)
    }

    @Test("리스트 VoiceOver 되돌리기: 토스트와 실행취소")
    func listVoiceOverRestore() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", at: .now)
        try store.setDone(dish, true)
        memory.screen = .list
        try await open()
        try await runAction("안 만든 상태로 되돌리기", on: "카레, 다 만들었어요")
        #expect(!dish.isDone && isShown("안 만든 상태로 되돌렸어요."))
        try await press("실행취소")
        #expect(dish.isDone && isShown("카레, 다 만들었어요"))
    }

    @Test("화면을 바꾸거나 다시 열어도 보던 화면 · 스크롤 자리 그대로")
    func remembersViewAndScroll() async throws {
        defer { close() }
        try seed()
        try await open()
        func scroll() throws -> UIScrollView {
            func all(_ view: UIView) -> [UIScrollView] { (view as? UIScrollView).map { [$0] } ?? view.subviews.flatMap(all) }
            return try #require(all(window).first { $0.contentSize.height > 1000 })
        }
        try scroll().setContentOffset(CGPoint(x: 0, y: 250), animated: false)
        try await settle()
        try await press("포스트잇 뷰로 바꾸기")
        try await settle() // 출렁임 0.44초 + 전환 0.3초
        #expect(memory.screen == .planner)
        #expect(abs(try scroll().contentOffset.y) < 1)
        try scroll().setContentOffset(CGPoint(x: 0, y: 420), animated: false)
        try await settle()
        try await open() // 다른 탭에 다녀온 것과 같아요 (뷰가 새로 만들어져요)
        #expect(isShown("리스트 뷰로 바꾸기"))
        #expect(abs(try scroll().contentOffset.y - 420) < 1)
        try await press("리스트 뷰로 바꾸기")
        try await settle() // 출렁임 0.44초 + 전환 0.3초
        #expect(abs(try scroll().contentOffset.y - 250) < 1)
    }

    // MARK: 귀퉁이 종이

    /// 귀퉁이 종이만 누르고 기다리지 않아요.
    private func tapSwitchPaper(_ label: String) throws {
        #expect(try #require(elements(window).first { $0.accessibilityLabel == label }, "\(label) 없음").accessibilityActivate())
    }

    @Test("귀퉁이 종이: 출렁이는 동안엔 그대로, 또 눌러도 한 번만 바뀌어요")
    func switchWaitsForBounce() async throws {
        defer { close() }
        try seed()
        try await open()
        try tapSwitchPaper("포스트잇 뷰로 바꾸기")
        try tapSwitchPaper("포스트잇 뷰로 바꾸기")
        #expect(memory.screen == .list)
        try await settle()
        try await settle()
        #expect(memory.screen == .planner && isShown("리스트 뷰로 바꾸기") && !isShown("포스트잇 뷰로 바꾸기"))
    }

    @Test("출렁이는 동안 탭을 옮기면 돌아왔을 때 바뀐 화면이에요")
    func switchWaitLeavesTab() async throws {
        defer { close() }
        try seed()
        try await open()
        try tapSwitchPaper("포스트잇 뷰로 바꾸기")
        try await Task.sleep(for: .milliseconds(50))
        window.rootViewController = UIViewController()
        try await settle()
        #expect(memory.screen == .planner)
        try await open()
        #expect(isShown("리스트 뷰로 바꾸기"))
    }

    @Test("출렁이는 동안 카드 고르기를 열면 뒤에서 화면이 안 바뀌어요")
    func switchWaitDropsForPicker() async throws {
        defer { close() }
        try seed()
        try await open()
        try tapSwitchPaper("포스트잇 뷰로 바꾸기")
        try await Task.sleep(for: .milliseconds(50))
        try await press("요리 카드 고르기")
        try await settle()
        #expect(memory.screen == .list)
    }

    // MARK: 떼어 내기

    private func handles() -> [MealPeelHandle.HandleView] {
        func all(_ view: UIView) -> [MealPeelHandle.HandleView] {
            (view as? MealPeelHandle.HandleView).map { [$0] } ?? view.subviews.flatMap(all)
        }
        return all(window).sorted { $0.convert(CGPoint.zero, to: window).y < $1.convert(CGPoint.zero, to: window).y }
    }

    private func rows() -> [String] {
        store.entries(inWeekOf: .now).map { "\($0.name) \($0.weekday ?? 0) \($0.order) \($0.isDone) \($0.strokeSeed ?? -1)" }
    }

    @Test("모서리를 왼쪽으로 떼면 그날 요리만 지우고, 오른쪽 아래면 미정으로 · 끊기면 그대로")
    func peels() async throws {
        defer { close() }
        try seed()
        memory.screen = .planner
        let monday = dishes(on: 1), unset = dishes(on: nil).count, total = rows().count
        #expect(!monday.isEmpty)
        // 다 만든 요리도 그은 선까지 그대로 돌아와야 해요.
        for weekday in [1, 3] { try store.setDone(#require(store.entries(inWeekOf: .now).first { $0.weekday == weekday }), true) }
        try await open()
        // 빈 화요일엔 손잡이가 없어요. 손잡이는 44보다 작지 않아요.
        #expect(handles().count == 6)
        let handle = try #require(handles().first)
        #expect(handle.bounds.width >= 44 && handle.bounds.height >= 44)

        let before = rows()
        handle.onEvent(.began)
        handle.onEvent(.moved(CGSize(width: -250, height: 100)))
        try await settle()
        handle.onEvent(.cancelled)
        try await settle()
        #expect(rows() == before)

        handle.onEvent(.began)
        handle.onEvent(.moved(CGSize(width: -60, height: 120)))
        handle.onEvent(.ended)
        try await settle()
        #expect(dishes(on: 1).isEmpty)
        #expect(dishes(on: nil).count == unset + monday.count)
        #expect(rows().count == total)

        try await press("실행취소")
        #expect(rows() == before)

        let wednesday = dishes(on: 3).count
        let next = try #require(handles().dropFirst().first)
        next.onEvent(.began)
        next.onEvent(.moved(CGSize(width: -250, height: 200)))
        next.onEvent(.ended)
        try await settle()
        #expect(dishes(on: 3).isEmpty)
        #expect(rows().count == total - wednesday)
        #expect(handles().count == 5)
        try await press("실행취소")
        #expect(rows() == before)
    }

    @Test("가운데로 떼면 그날 요리를 모두 완료하고, 모두 완료한 날은 되돌려요 · 실행취소는 바꾼 것만")
    func peelsDone() async throws {
        defer { close() }
        for name in ["카레", "김밥", "나물"] { _ = try store.add(name: name, weekday: 5) }
        _ = try store.add(name: "라면", weekday: 6)
        try store.setDone(#require(store.entries(inWeekOf: .now).first), true)
        memory.screen = .planner
        try await open()
        let before = rows()
        func done() -> [Bool] { store.entries(inWeekOf: .now).map(\.isDone) }
        func pull() async throws {
            let handle = try #require(handles().first)
            handle.onEvent(.began)
            handle.onEvent(.moved(CGSize(width: -159, height: 130)))
            handle.onEvent(.ended)
            try await settle()
        }
        try await pull()
        #expect(done() == [true, true, true, false])
        #expect(handles().count == 2)
        #expect(isShown("카레, 다 만들었어요") && isShown("나물, 다 만들었어요") && isShown("라면"))
        try await press("실행취소")
        #expect(rows() == before)

        try await pull()
        let all = rows()
        try await pull()
        #expect(done() == [false, false, false, false])
        try await press("실행취소")
        #expect(rows() == all)
    }

    @Test("VoiceOver: 요일 머리의 동작으로 떼지 않고 같은 일을 해요")
    func peelActions() async throws {
        defer { close() }
        _ = try store.add(name: "카레", weekday: 5)
        _ = try store.add(name: "김밥", weekday: 6)
        memory.screen = .planner
        try await open()
        let labels = elements(window).compactMap(\.accessibilityLabel)
        let friday = try #require(labels.first { $0.hasPrefix("금요일 ") }), saturday = try #require(labels.first { $0.hasPrefix("토요일 ") })
        try await runAction("금요일 요리 모두 요일 미정으로", on: friday)
        #expect(dishes(on: nil) == ["카레"])
        try await runAction("토요일 요리 모두 완료", on: saturday)
        #expect(store.entries(inWeekOf: .now).map(\.isDone) == [false, true])
        try await runAction("토요일 요리 모두 안 만든 상태로 되돌리기", on: saturday)
        #expect(store.entries(inWeekOf: .now).map(\.isDone) == [false, false])
        try await runAction("토요일 요리 모두 삭제", on: saturday)
        #expect(store.entries(inWeekOf: .now).map(\.name) == ["카레"])
        let monday = try #require(labels.first { $0.hasPrefix("월요일 ") })
        #expect(elements(window).filter { $0.accessibilityLabel == monday }.allSatisfy { ($0.accessibilityCustomActions ?? []).allSatisfy { $0.name == "월요일에 요리 적기" } })
    }

    // MARK: 지우개

    /// 지우개로 그 요리 이름 위를 좌우로 `sweeps`번 문질러요 (손은 안 떼요).
    private func rub(_ label: String, sweeps: Int = 5) async throws {
        let frame = try #require(elements(window).first { $0.accessibilityLabel == label }, "\(label) 없음").accessibilityFrame
        let start = window.convert(CGPoint(x: frame.minX, y: frame.midY), from: window.screen.coordinateSpace)
        let drag = try #require(memory.dragEraser)
        for sweep in 0..<sweeps {
            for step in 0...5 { drag(CGPoint(x: start.x + 12 + CGFloat(sweep.isMultiple(of: 2) ? step : 5 - step) * 7, y: start.y)) }
            try await Task.sleep(for: .milliseconds(16))
        }
    }

    private func lift() async throws {
        let drag = try #require(memory.dragEraser)
        drag(nil)
        try await settle()
    }

    @Test("지우개: 그은 요리는 선만 지우고(오래 문질러도 안 지워져요), 손을 떼고 다시 문지르면 삭제 — 저마다 실행취소", arguments: [MealPlanScreen.planner, .list])
    func eraserRestoresDone(screen: MealPlanScreen) async throws {
        defer { close() }
        for (index, name) in ["김밥나라", "카레라이스", "잡채볶음"].enumerated() {
            _ = try store.add(name: name, weekday: 5, at: .now.addingTimeInterval(Double(index)))
        }
        let dish = try #require(store.entries(inWeekOf: .now).first { $0.name == "카레라이스" })
        try store.setDone(dish, true, at: .now.addingTimeInterval(-500))
        memory.screen = screen
        try await open()
        let before = rows(), doneAt = dish.doneAt
        let plain = screen == .planner ? "카레라이스" : "카레라이스, 금요일", done = plain + ", 다 만들었어요"
        try await rub(done, sweeps: 60)
        try await Task.sleep(for: .milliseconds(300))
        #expect(rows() == before) // 손을 떼기 전엔 데이터는 그대로
        try await lift()
        #expect(rows() == before.map { $0.hasPrefix("카레라이스") ? "카레라이스 5 \(dish.order) false -1" : $0 })
        #expect(isShown(plain) && !isShown(done))
        #expect(isShown("안 만든 상태로 되돌렸어요."))
        try await press("실행취소")
        #expect(rows() == before && dish.doneAt == doneAt && isShown(done))

        try await rub(done)
        try await lift()
        #expect(!dish.isDone)
        let restored = rows()
        try await rub(plain) // 새 끌기
        try await lift()
        #expect(!isShown(plain) && rows().count == 2)
        #expect(isShown("요리를 삭제했어요."))
        try await press("실행취소")
        #expect(rows() == restored && isShown(plain))
    }

    @Test("지우개: 한 번에 섞어 문지르면 요리마다 상태대로, 실행취소 하나로 모두", arguments: [MealPlanScreen.planner, .list])
    func eraserMixed(screen: MealPlanScreen) async throws {
        defer { close() }
        for (index, name) in ["김밥나라", "카레라이스", "잡채볶음"].enumerated() {
            _ = try store.add(name: name, weekday: 5, at: .now.addingTimeInterval(Double(index)))
        }
        try store.setDone(#require(store.entries(inWeekOf: .now).first { $0.name == "카레라이스" }), true)
        memory.screen = screen
        try await open()
        let before = rows(), day = screen == .planner ? "" : ", 금요일"
        for label in ["김밥나라" + day, "카레라이스" + day + ", 다 만들었어요", "잡채볶음" + day] { try await rub(label) }
        try await lift()
        #expect(rows().count == 1 && rows().first?.hasPrefix("카레라이스 5") == true && isShown("카레라이스" + day))
        #expect(isShown("요리 2개를 삭제하고 1개를 되돌렸어요."))
        try await press("실행취소")
        #expect(rows() == before)
    }

    // MARK: 꾹 누르기 메뉴

    private func catcher() throws -> LongPressCatcher.CatcherView {
        func all(_ view: UIView) -> [LongPressCatcher.CatcherView] {
            (view as? LongPressCatcher.CatcherView).map { [$0] } ?? view.subviews.flatMap(all)
        }
        let found = try #require(all(window).first)
        #expect(found.press.view is UIScrollView)
        return found
    }

    /// 그 이름 줄의 가운데 (`.global`).
    private func center(of label: String) throws -> CGPoint {
        let frame = try #require(elements(window).first { $0.accessibilityLabel == label }).accessibilityFrame
        return window.convert(CGPoint(x: frame.midX, y: frame.midY), from: window.screen.coordinateSpace)
    }

    /// 꾹 누른 것처럼: 그 자리에서 받을 수 있을 때만 눌러요.
    private func longPress(_ label: String) async throws -> Bool {
        let catcher = try catcher(), point = try center(of: label)
        guard catcher.canPress(point) else { return false }
        catcher.onPress(point)
        try await settle()
        return true
    }

    @Test("지우거나 옮기고 바로 실행취소해도 그 요리를 다시 꾹 누를 수 있어요", arguments: [60, 150], [MealPlanScreen.planner, .list])
    func quickUndoKeepsRowFrames(gap: Int, screen: MealPlanScreen) async throws {
        defer { close() }
        for name in ["카레", "김밥"] { _ = try store.add(name: name, weekday: 5) }
        memory.screen = screen
        try await open()
        let before = rows()
        let curry = screen == .planner ? "카레" : "카레, 금요일"
        let friday = elements(window).compactMap(\.accessibilityLabel).first { $0.hasPrefix("금요일 ") }
        let steps = screen == .planner
            ? [("금요일 요리 모두 삭제", try #require(friday)), ("금요일 요리 모두 요일 미정으로", try #require(friday)), ("삭제", curry)]
            : [("삭제", curry)]
        for (action, label) in steps {
            try await runAction(action, on: label, wait: gap)
            try await press("실행취소")
            #expect(rows() == before)
            #expect(try catcher().canPress(center(of: curry)), "\(action) \(gap)ms")
        }
    }

    @Test("플래너: 요리를 꾹 누르면 메뉴 — 요일 옮기기 · 지금 요일을 누르면 닫히기만 · 미정으로 · 삭제와 실행취소")
    func plannerMenu() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", weekday: 1, at: .now)
        memory.screen = .planner
        try await open()
        #expect(try await longPress("카레"))
        let menu = try #require(menus.menu)
        #expect(menus.isActive && menus.liftedID == dish.id)
        #expect(menu.items.map(\.title) == MealDayText.weekdays + ["완료", "요일 미정으로", "삭제"])
        #expect(menu.items.filter(\.startsSection).map(\.title) == ["완료"])
        #expect(menu.items.filter { $0.state == .selected }.map(\.title) == ["월요일"])
        let updatedAt = dish.updatedAt
        try await press("월요일") // 체크된 지금 요일
        #expect(dish.weekday == 1 && dish.updatedAt == updatedAt && !menus.isActive && menus.menu == nil)
        #expect(!isShown("실행취소"))

        #expect(try await longPress("카레"))
        try await press("수요일")
        #expect(dish.weekday == 3 && !menus.isActive && menus.menu == nil && menus.liftedID == nil)
        #expect(isShown("요리를 수요일로 이동했어요."))
        try await press("실행취소")
        #expect(dish.weekday == 1 && !isShown("실행취소"))

        #expect(try await longPress("카레"))
        try await press("요일 미정으로")
        #expect(dish.weekday == nil && isShown("요리를 미정으로 이동했어요."))
        try await press("실행취소")
        #expect(dish.weekday == 1)

        try MealPlanView.assign(5, to: #require(store.entry(id: dish.id)), in: store)
        try await settle()
        let before = rows()
        #expect(try await longPress("카레"))
        try await press("삭제")
        #expect(rows().isEmpty)
        try await press("실행취소")
        #expect(rows() == before)
    }

    @Test("리스트: 꾹 누르면 같은 메뉴 · 요일이 없으면 미정으로가 없어요 · 바깥을 누르거나 앱을 떠나면 그대로 닫혀요")
    func listMenu() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", at: .now)
        try await open()
        #expect(try await longPress("카레"))
        let menu = try #require(menus.menu)
        #expect(menu.items.map(\.title) == MealDayText.weekdays + ["완료", "삭제"])
        #expect(menu.items.filter(\.startsSection).map(\.title) == ["완료"])
        #expect(!menu.items.contains { $0.state == .selected })
        #expect(menu.origin.x == 24)
        // 떠 있는 동안엔 또 열리지 않아요.
        #expect(try !catcher().canPress(CGPoint(x: menu.origin.x + 20, y: menu.origin.y + 20)))
        menus.dismiss()
        try await settle()
        #expect(menus.menu == nil && menus.liftedID == nil && dish.weekday == nil)
        #expect(try await longPress("카레"))
        window.rootViewController = nil // 다른 탭으로 간 것과 같아요
        try await settle()
        #expect(menus.menu == nil)
    }

    @Test("다 만든 요리: 어디서든 같은 메뉴로 옮기고 지워요 — 선 · 완료 개수는 그대로, 실행취소면 요일 · 순서 · 선까지",
          arguments: [(MealPlanScreen.list, 1), (.planner, 1), (.planner, nil)] as [(MealPlanScreen, Int?)])
    func doneMenu(screen: MealPlanScreen, weekday: Int?) async throws {
        defer { close() }
        let dish = try store.add(name: "카레", weekday: weekday, at: .now)
        _ = try store.add(name: "김밥", weekday: weekday, at: .now.addingTimeInterval(1))
        try store.setDone(dish, true)
        let seed = try #require(dish.strokeSeed), id = dish.id
        memory.screen = screen
        memory.isUnsetExpanded = true
        func label(_ day: String?) -> String { screen == .list && day != nil ? "카레, \(day!), 다 만들었어요" : "카레, 다 만들었어요" }
        try await open()
        #expect(try await longPress(label(weekday.map { MealDayText.weekdays[$0 - 1] })))
        #expect(menus.liftedID == id)
        try await press("수요일")
        #expect(dish.weekday == 3 && dish.isDone && dish.strokeSeed == seed && dish.order == 0)

        let before = rows()
        #expect(try await longPress(label("수요일")))
        try await press("삭제")
        #expect(rows().count == 1)
        try await press("실행취소")
        #expect(rows() == before)

        try await runAction("요일 바꾸기", on: label("수요일"))
        try await press("요일 미정으로")
        let moved = try #require(store.entry(id: id))
        #expect(moved.weekday == nil && moved.isDone && moved.strokeSeed == seed)
    }

    @Test("메뉴의 완료 · 되돌리기: 연필 · 지우개와 같은 선 · 토스트 · 실행취소", arguments: [MealPlanScreen.planner, .list], [5, nil] as [Int?])
    func toggleMenu(screen: MealPlanScreen, weekday: Int?) async throws {
        defer { close() }
        let dish = try store.add(name: "카레", weekday: weekday, at: .now)
        memory.screen = screen
        memory.isUnsetExpanded = true
        let plain = screen == .list && weekday != nil ? "카레, 금요일" : "카레", done = plain + ", 다 만들었어요"
        try await open()
        let before = rows()
        #expect(try await longPress(plain))
        #expect(menus.menu?.items[7].icon == .pencil)
        try await press("완료")
        #expect(dish.isDone && dish.strokeSeed != nil && dish.weekday == weekday && isShown(done) && isShown("요리를 완료했어요."))
        try await press("실행취소")
        #expect(rows() == before)

        try store.setDone(dish, true, at: .now.addingTimeInterval(-500))
        try await settle()
        let struck = rows(), doneAt = dish.doneAt
        #expect(try await longPress(done))
        let item = try #require(menus.menu?.items[7])
        #expect(item.title == "되돌리기" && item.icon == .change && item.startsSection)
        try await press("되돌리기")
        #expect(rows() == before && isShown(plain) && isShown("안 만든 상태로 되돌렸어요."))
        try await press("실행취소")
        #expect(rows() == struck && dish.doneAt == doneAt && isShown(done))
        #expect(try await longPress(done)) // 되돌린 뒤에도 다시 눌려요
    }

    @Test("빈 줄 · 빈 곳에는 메뉴가 안 떠요. 쓰는 중에도 다른 요리는 떠요 (쓰는 그 줄은 안 떠요)")
    func menuBlocked() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", at: .now)
        _ = try store.add(name: "김밥", at: .now.addingTimeInterval(1))
        try store.setDone(dish, true)
        try await open()
        // 리스트에서 짧게 누르기(고쳐 쓰기)는 여전히 막혀요.
        try await press("카레, 다 만들었어요")
        #expect(menus.menu == nil)
        #expect(elements(window).contains { ($0.accessibilityLabel ?? "").contains(MealPlanView.doneLockedMessage) })
        #expect(try !catcher().canPress(CGPoint(x: 200, y: 600)))
        let point = try center(of: "김밥")
        #expect(try catcher().canPress(point))
        try await press("새 요리 적기")
        #expect(try catcher().canPress(center(of: "김밥")))
        try await press("키보드 내리기")
    }

    /// 화면에서 형광펜 띠 색(연두)이 칠해진 점 수.
    private func highlightedPixels() throws -> Int {
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
            .image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
        let cg = try #require(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let context = try #require(CGContext(data: &bytes, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        // 연두 띠: 초록이 빨강 · 파랑보다 뚜렷하게 커요.
        return stride(from: 0, to: bytes.count, by: 4).filter {
            let red = Int(bytes[$0]), green = Int(bytes[$0 + 1]), blue = Int(bytes[$0 + 2])
            return green > 180 && green - blue > 70 && green - red > 15
        }.count
    }

    @Test("포스트잇 뷰에서 메뉴로 옮기면 형광펜 띠가 켜졌다 꺼져요. 실행취소하면 바로 꺼지고 다시 안 켜져요")
    func highlightsMovedDish() async throws {
        defer { close() }
        _ = try store.add(name: "카레", weekday: 1)
        memory.screen = .planner
        try await open()
        let before = try highlightedPixels()
        try await runAction("요일 바꾸기", on: "카레")
        let item = try #require(menus.menu?.items.first { $0.title == "수요일" })
        item.action?()
        menus.dismiss(animated: false)
        try await Task.sleep(for: .milliseconds(800))
        #expect(dishes(on: 3) == ["카레"])
        #expect(try highlightedPixels() > before + 300)
        try await Task.sleep(for: .milliseconds(1800))
        #expect(try highlightedPixels() < before + 50)

        try await runAction("요일 바꾸기", on: "카레")
        let next = try #require(menus.menu?.items.first { $0.title == "목요일" })
        next.action?()
        menus.dismiss(animated: false)
        try await Task.sleep(for: .milliseconds(500))
        try button("실행취소").accessibilityActivate()
        try await Task.sleep(for: .milliseconds(500))
        #expect(dishes(on: 3) == ["카레"])
        #expect(try highlightedPixels() < before + 50)
    }

    @Test("옮겨 간 자리가 화면 밖이면 거기까지 스크롤하고, 보이면 그대로예요")
    func scrollsToMovedDish() async throws {
        defer { close() }
        for weekday in 1...7 { for index in 0..<3 { _ = try store.add(name: "밥\(weekday)\(index)", weekday: weekday) } }
        memory.screen = .planner
        try await open()
        func move(_ name: String, to day: String) async throws {
            try await runAction("요일 바꾸기", on: name)
            let item = try #require(menus.menu?.items.first { $0.title == day })
            item.action?()
            menus.dismiss(animated: false)
            try await Task.sleep(for: .milliseconds(900))
        }
        try await move("밥10", to: "화요일")
        #expect(abs(memory.plannerOffset) < 1)
        try await move("밥11", to: "일요일")
        #expect(memory.plannerOffset > 300)
        let row = try #require(elements(window).first { $0.accessibilityLabel == "밥11" }).accessibilityFrame
        #expect(row.minY > 100 && row.maxY < window.bounds.height - MealPlannerView.Layout.bottom + 1)
    }

    // MARK: 지난주 요리 가져오기 (Figma 1990:59264)

    /// 지난주 월~금에 하나씩. 다이얼로그는 이미 물은 것으로 (`asked`).
    private func seedLastWeek(asked: Bool = true) throws -> [String] {
        MealImportCardRecord().removeAll()
        MealImportAskRecord().removeAll()
        if asked { _ = MealImportAskRecord().consume() }
        let lastWeek = MealWeek.previousStart(of: .now).addingTimeInterval(3600)
        let names = (0..<5).map { "지난 요리\($0)" }
        for (index, name) in names.enumerated() {
            _ = try store.add(name: name, weekday: index + 1, at: lastWeek.addingTimeInterval(Double(index)))
        }
        return names
    }

    private func closeImport() {
        close()
        MealImportCardRecord().removeAll()
        MealImportAskRecord().removeAll()
    }

    private var isWeekFinished: Bool { MealImportCardRecord().isFinished(weekKey: MealWeek.key(for: .now)) }
    private var lastWeekRows: [Int?] { store.entries(inWeekOf: MealWeek.previousStart(of: .now)).map(\.weekday) }
    /// `+`가 보이는 빈 요일들 (같은 요소가 두 번 잡혀도 한 번으로).
    private var addDays: Set<String> { Set(elements(window).compactMap(\.accessibilityLabel).filter { $0.hasSuffix("로 요리 옮기기") }) }
    private static let ask = MealImportText.ask

    @Test("리스트 뷰: 모두 꺼진 채 시작, 고른 요리만 지난주 순서대로 · 요일 없이, 실행취소하면 카드까지 돌아와요")
    func importsPicked() async throws {
        defer { closeImport() }
        let names = try seedLastWeek()
        try await open()
        try await activate("요리보기")
        #expect(isShown("지난주에 못 만든 요리"))
        #expect(try button("가져오기").accessibilityTraits.contains(.notEnabled))
        #expect(try names.allSatisfy { try button($0).accessibilityValue == "선택 안 됨" })
        try await activate(names[3])
        try await activate(names[1])
        #expect(try button(names[1]).accessibilityValue == "선택됨")
        try await activate("2개 가져오기")
        #expect(dishes(on: nil) == [names[1], names[3]] && rows().count == 2)
        #expect(lastWeekRows == [1, 2, 3, 4, 5])
        #expect(isWeekFinished && !isShown("요리보기") && !isShown("지난주에 못 만든 요리"))
        #expect(isShown("요리 2개를 가져왔어요") && !isShown(Self.ask))
        // 그사이 고친 요리도 같이 빠져요.
        let first = try #require(store.entries(inWeekOf: .now).first)
        try store.update(first, name: "고친 이름", weekday: 2)
        try await activate("실행취소")
        #expect(rows().isEmpty && !isWeekFinished && isShown("요리보기"))
        // 다시 열면 모두 그대로 있고, 고른 것도 처음부터.
        try await activate("요리보기")
        #expect(try names.allSatisfy { try button($0).accessibilityValue == "선택 안 됨" })
    }

    @Test("포스트잇 뷰: 카드가 보이고, 가져오면 요일 미정 종이가 바로 펼쳐지고 빈 요일마다 +가 나와요")
    func importsOnPlanner() async throws {
        defer { closeImport() }
        let names = try seedLastWeek()
        memory.screen = .planner
        window.frame.size.height = 480 // 스크롤이 생기는 작은 화면
        try await open()
        #expect(isShown("요리보기") && addDays.isEmpty)
        let scroll = try #require(plannerScroll())
        scroll.setContentOffset(CGPoint(x: 0, y: 60), animated: false)
        try await settle()
        #expect(memory.plannerOffset > 30)
        try await activate("요리보기")
        try await activate("모두 가져오기")
        #expect(dishes(on: nil) == names)
        #expect(memory.screen == .planner && memory.isUnsetExpanded && memory.plannerOffset < 1)
        for name in names { #expect(isShown(name)) }
        #expect(isShown("요리 5개를 가져왔어요"))
        // 화면 밖 종이까지 다 보이는 높이로 세요.
        window.frame.size.height = 1200
        try await settle()
        #expect(addDays == Set((1...7).map(MealMoveText.addLabel)))
        try await activate("실행취소")
        #expect(rows().isEmpty && isShown("요리보기") && addDays.isEmpty)
    }

    private func plannerScroll() -> UIScrollView? {
        func scrolls(_ view: UIView) -> [UIScrollView] { ((view as? UIScrollView).map { [$0] } ?? []) + view.subviews.flatMap(scrolls) }
        return scrolls(window).filter { $0.contentSize.height > $0.bounds.height }.max { $0.contentSize.height < $1.contentSize.height }
    }

    @Test("리스트 뷰에서 가져온 뒤 포스트잇 뷰로 가면 요일 미정 종이가 펼쳐진 채 맨 위부터 (2026-12-30)")
    func importsUnset() async throws {
        defer { closeImport() }
        let names = try seedLastWeek()
        try await open()
        memory.plannerOffset = 200 // 포스트잇 뷰를 아래로 내려 뒀던 채
        try await activate("요리보기")
        try await activate("모두 가져오기")
        #expect(dishes(on: nil) == names)
        // 이름만 읽혀요 — 요일 태그가 없어요.
        for name in names { #expect(isShown(name)) }

        window.rootViewController = nil
        memory.screen = .planner
        try await open()
        #expect(memory.isUnsetExpanded && memory.plannerOffset < 1)
        for name in names { #expect(isShown(name)) }
    }

    @Test("시트를 닫으면 카드로 돌아가고, 아무것도 기록하지 않고 묻지도 않아요")
    func closesImportSheet() async throws {
        defer { closeImport() }
        let names = try seedLastWeek(asked: false)
        try await open()
        try await activate("요리보기")
        try await activate(names[0])
        let close = try #require(elements(window).last { $0.accessibilityLabel == "닫기" && $0.accessibilityTraits.contains(.button) })
        #expect(close.accessibilityActivate())
        try await settle()
        #expect(!isShown("지난주에 못 만든 요리") && isShown("요리보기") && !isShown(Self.ask))
        #expect(rows().isEmpty && !isWeekFinished && MealImportAskRecord().consume())
    }

    @Test("처음 가져오면 시트 → 다이얼로그 → 토스트. 좋아!면 카드는 계속 나오고 다시 안 물어요")
    func asksAfterFirstImport() async throws {
        defer { closeImport() }
        _ = try seedLastWeek(asked: false)
        try await open()
        try await activate("요리보기")
        try await activate("모두 가져오기")
        try await settle()
        #expect(isShown(Self.ask) && !isShown("요리 5개를 가져왔어요"))
        #expect(rows().count == 5)
        try await activate("좋아!")
        #expect(!isShown(Self.ask) && isShown("요리 5개를 가져왔어요") && !MealImportAskRecord().isCardOff)
        try await activate("실행취소")
        #expect(isShown("요리보기"))
        try await activate("요리보기")
        try await activate("모두 가져오기")
        try await settle()
        #expect(!isShown(Self.ask) && isShown("요리 5개를 가져왔어요"))
    }

    @Test("카드 ×: 그 주는 끝 + 처음이면 다이얼로그. 이제 안물어봐도 돼면 카드가 더는 안 나와요")
    func turnsCardOff() async throws {
        defer { closeImport() }
        _ = try seedLastWeek(asked: false)
        try await open()
        try await activate("닫기")
        #expect(isWeekFinished && isShown(Self.ask) && !isShown("요리보기"))
        try await activate("이제 안물어봐도 돼")
        #expect(!isShown(Self.ask) && MealImportAskRecord().isCardOff)
        // 다음 주처럼 그 주 기록이 없어도 안 나와요.
        MealImportCardRecord().removeAll()
        window.rootViewController = nil
        try await open()
        #expect(!isShown("요리보기"))
    }

    @Test("이제 안물어봐도 돼 뒤의 실행취소: 요리만 빠지고 카드는 안 나와요")
    func undoAfterTurningCardOff() async throws {
        defer { closeImport() }
        _ = try seedLastWeek(asked: false)
        try await open()
        try await activate("요리보기")
        try await activate("모두 가져오기")
        try await settle()
        try await activate("이제 안물어봐도 돼")
        #expect(rows().count == 5)
        try await activate("실행취소")
        #expect(rows().isEmpty && !isShown("요리보기"))
    }

    @Test("그사이 적은 요리가 있으면 실행취소 뒤에도 남고, 카드는 안 나와요")
    func undoKeepsOwnDish() async throws {
        defer { closeImport() }
        _ = try seedLastWeek()
        try await open()
        try await activate("요리보기")
        try await activate("모두 가져오기")
        _ = try store.add(name: "내 요리")
        try await activate("실행취소")
        #expect(store.entries(inWeekOf: .now).map(\.name) == ["내 요리"] && isWeekFinished && !isShown("요리보기"))
    }

    @Test("강조할 요리: 옮긴 요리 모두, 그 종이에서만. 접힌 요일 미정으로 가면 없어요")
    func paperArrivalRules() {
        let a = UUID(), b = UUID()
        let changes: [MealUndo] = [.moved(a, from: nil, to: 3), .moved(b, from: nil, to: 3)]
        let arrival = MealArrival.onPaper(changes, to: 3, isUnsetExpanded: false)
        #expect(arrival?.ids == [a, b] && arrival?.scrolls == true)
        #expect(arrival?.marks(a, on: .init(weekday: 3)) == true && arrival?.marks(b, on: .init(weekday: 3)) == true)
        #expect(arrival?.marks(a, on: .init(weekday: nil)) == false) // 사라지는 옛 줄
        #expect(arrival?.marks(a, on: nil) == false) // 리스트 뷰
        #expect(arrival?.marks(UUID(), on: .init(weekday: 3)) == false)
        #expect(MealArrival.onPaper(changes, to: nil, isUnsetExpanded: false) == nil)
        #expect(MealArrival.onPaper(changes, to: nil, isUnsetExpanded: true)?.marks(a, on: .init(weekday: nil)) == true)
        #expect(MealArrival.onPaper([], to: 3, isUnsetExpanded: true) == nil)
        // 리스트 뷰의 담기 강조는 그대로예요.
        #expect(MealArrival(ids: [a], scrolls: true).marks(a, on: nil))
    }

    @Test("어두운 종이(목 · 일): 띠가 켜진 요리만 이름 · 그은 선이 검은색, 띠가 꺼지거나 다시 옮기면 흰색")
    func litInk() throws {
        let a = UUID(), b = UUID(), other = UUID()
        func ink(_ id: UUID, on paper: Int?, movedTo: Int = 4, isLit: Bool) throws -> Color {
            let arrival = try #require(MealArrival.onPaper([.moved(a, from: 1, to: movedTo), .moved(b, from: 1, to: movedTo)], to: movedTo, isUnsetExpanded: false))
            return MealPaperArrival(arrival: arrival, isLit: isLit) { _ in }
                .ink(id, on: paper, paperInk: paper.map { MealDayStyle.weekday($0).ink } ?? DSColor.Text.primary)
        }
        let white = DSColor.Text.inverse, black = MealDayStyle.weekday(1).ink
        #expect(MealDayStyle.weekday(4).ink == white && MealDayStyle.weekday(7).ink == white)
        // 여러 요리를 함께 옮겨도 모두.
        #expect(try ink(a, on: 4, isLit: true) == black && ink(b, on: 4, isLit: true) == black)
        #expect(try ink(a, on: 7, movedTo: 7, isLit: true) == black)
        // 같은 종이의 다른 요리 · 띠가 꺼진 뒤.
        #expect(try ink(other, on: 4, isLit: true) == white)
        #expect(try ink(a, on: 4, isLit: false) == white)
        // 켜진 채로 일요일로 또 옮김: 사라지는 목요일 줄은 흰색.
        #expect(try ink(a, on: 4, movedTo: 7, isLit: true) == white)
        // 다른 종이는 켜지나 꺼지나 같아요.
        #expect(try ink(a, on: 3, movedTo: 3, isLit: true) == ink(a, on: 3, movedTo: 3, isLit: false))
    }

    @Test("VoiceOver: 요일 바꾸기로 메뉴를 열고, 떠 있는 동안 뒤 화면은 숨고, 지금 요일은 고른 상태")
    func menuVoiceOver() async throws {
        defer { close() }
        for (screen, label) in [(MealPlanScreen.planner, "카레"), (.list, "카레, 화요일")] {
            for entry in store.entries(inWeekOf: .now) { _ = try store.delete(entry) }
            _ = try store.add(name: "카레", weekday: 2, at: .now)
            memory.screen = screen
            try await open()
            try await runAction("요일 바꾸기", on: label)
            #expect(menus.isActive)
            #expect(!isShown(label))
            let tuesday = try #require(elements(window).first { $0.accessibilityLabel == "화요일" })
            #expect(tuesday.accessibilityTraits.contains(.selected))
            let container = try #require(elements(window).first { $0.accessibilityLabel == "카레 메뉴" })
            #expect(container.accessibilityPerformEscape())
            try await settle()
            #expect(menus.menu == nil)
            #expect(isShown(label))
        }
    }
}
