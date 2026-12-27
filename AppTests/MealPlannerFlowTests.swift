import SwiftData
import SwiftUI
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
            _ = try store.add(name: row.name, weekday: row.weekday, at: .now.addingTimeInterval(Double(index) - 100))
        }
    }

    private func open() async throws {
        window.rootViewController = UIHostingController(rootView: MealPlanView(now: .now, memory: memory)
            .hostedToastLayer(tabBarTop: nil, tabBarHidden: false) // 앱 틀(`RootView`)과 같은 층
            .mealPeelLayer()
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

    private func runAction(_ name: String, on label: String) async throws {
        let actions = elements(window).filter { $0.accessibilityLabel == label }.flatMap { $0.accessibilityCustomActions ?? [] }
        let action = try #require(actions.first { $0.name == name }, "\(label): \(actions.map(\.name))")
        _ = action.actionHandler?(action)
        try await settle()
    }

    private func dishes(on weekday: Int?) -> [String] {
        store.entries(inWeekOf: .now).filter { $0.weekday == weekday }.map(\.name)
    }

    private func pickOneCard() async throws {
        let card = try #require(elements(window).compactMap(\.accessibilityLabel).first { $0.hasSuffix(" 카드") })
        try await press(card)
    }

    @Test("빈 화요일 +: 담은 요리는 화요일로 가고 플래너에 그대로")
    func addsToTuesday() async throws {
        defer { close() }
        try seed()
        memory.screen = .planner
        try await open()
        try await press("화요일 요리 고르기")
        try await pickOneCard()
        try await press("담기 완료")
        #expect(dishes(on: 2).count == 1)
        #expect(dishes(on: nil).count == 3)
        #expect(memory.screen == .planner)
        #expect(!isShown("화요일 요리 고르기")) // 이제 빈 요일이 아니에요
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

    @Test("빈 화요일 + → 직접 써서 추가할래요: 리스트로 가고, 안 쓰고 나가면 빈 줄이 안 남아요")
    func typeInsteadFromTuesday() async throws {
        defer { close() }
        try seed()
        let count = store.entries(inWeekOf: .now).count
        memory.screen = .planner
        try await open()
        try await press("화요일 요리 고르기")
        try await press("직접 써서 추가할래요")
        #expect(memory.screen == .list)
        #expect(isShown("키보드 내리기"))
        try await press("키보드 내리기")
        #expect(store.entries(inWeekOf: .now).count == count)
        #expect(dishes(on: 2).isEmpty)
    }

    @Test("플래너 VoiceOver: 완료 · 안 만든 걸로 · 삭제가 리스트와 같은 일을 해요")
    func voiceOverActions() async throws {
        defer { close() }
        let dish = try store.add(name: "카레", weekday: 5, at: .now)
        memory.screen = .planner
        try await open()
        try await runAction("완료", on: "카레")
        #expect(dish.isDone)
        try await runAction("안 만든 걸로", on: "카레, 다 만들었어요")
        #expect(!dish.isDone)
        try await runAction("삭제", on: "카레")
        #expect(store.entries(inWeekOf: .now).isEmpty)
        #expect(memory.screen == .planner)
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
        try await press("플래너로 바꾸기")
        #expect(memory.screen == .planner)
        #expect(abs(try scroll().contentOffset.y) < 1)
        try scroll().setContentOffset(CGPoint(x: 0, y: 420), animated: false)
        try await settle()
        try await open() // 다른 탭에 다녀온 것과 같아요 (뷰가 새로 만들어져요)
        #expect(isShown("리스트로 바꾸기"))
        #expect(abs(try scroll().contentOffset.y - 420) < 1)
        try await press("리스트로 바꾸기")
        #expect(abs(try scroll().contentOffset.y - 250) < 1)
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

    @Test("VoiceOver: 요일 머리의 동작으로 떼지 않고 같은 일을 해요")
    func peelActions() async throws {
        defer { close() }
        _ = try store.add(name: "카레", weekday: 5)
        _ = try store.add(name: "김밥", weekday: 6)
        memory.screen = .planner
        try await open()
        let labels = elements(window).compactMap(\.accessibilityLabel)
        let friday = try #require(labels.first { $0.hasPrefix("금요일 ") }), saturday = try #require(labels.first { $0.hasPrefix("토요일 ") })
        try await runAction("금요일 모든 요리를 미정으로", on: friday)
        #expect(dishes(on: nil) == ["카레"])
        try await runAction("토요일 요리 모두 삭제", on: saturday)
        #expect(store.entries(inWeekOf: .now).map(\.name) == ["카레"])
        let monday = try #require(labels.first { $0.hasPrefix("월요일 ") })
        #expect(elements(window).filter { $0.accessibilityLabel == monday }.allSatisfy { ($0.accessibilityCustomActions ?? []).isEmpty })
    }
}
