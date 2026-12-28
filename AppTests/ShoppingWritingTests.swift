import DesignSystem
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Fridge

/// 장보기에서 쓰다가 떠나기 · 자정 넘기기 · 바로 실행취소 (PM 요청 2026-12-28): 실제 창에 올리고 진짜 입력 칸에 글자를 넣어 봐요.
@MainActor
@Suite("Shopping writing", .serialized)
struct ShoppingWritingTests {
    let container = Persistence.memoryContainer()
    let window: UIWindow
    let frames = RowFrameBox()
    let tooltipsSeen: Bool

    private var store: ShoppingStore { ShoppingStore(context: container.mainContext) }

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        ToastSpokenTextTests.enableAccessibilityTree()
        tooltipsSeen = UserDefaults.standard.bool(forKey: ShoppingTooltipRecord.key)
        UserDefaults.standard.set(true, forKey: ShoppingTooltipRecord.key)
    }

    private func close() {
        window.rootViewController = nil
        window.isHidden = true
        UserDefaults.standard.set(tooltipsSeen, forKey: ShoppingTooltipRecord.key)
    }

    @Observable final class Shell {
        var shows = true
        var now = Date.now
        var phase = ScenePhase.active
    }

    private struct Host: View {
        let shell: Shell
        let frames: RowFrameBox
        var body: some View {
            ZStack {
                if shell.shows {
                    ShoppingView(now: shell.now, rowFrames: frames)
                        .id(MealWeek.key(for: shell.now)) // `ShoppingTab`과 같아요
                }
            }
            .environment(\.scenePhase, shell.phase)
        }
    }

    private func open(now: Date = .now) async throws -> Shell {
        let shell = Shell()
        shell.now = now
        window.rootViewController = UIHostingController(rootView: Host(shell: shell, frames: frames)
            .hostedToastLayer(tabBarTop: nil, tabBarHidden: false)
            .modelContainer(container))
        window.makeKeyAndVisible()
        try await settle()
        return shell
    }

    private func settle() async throws { try await Task.sleep(for: .milliseconds(700)) }

    private func elements(_ root: NSObject, depth: Int = 0) -> [NSObject] {
        guard depth < 60 else { return [] }
        var found = [root]
        for case let child as NSObject in root.accessibilityElements ?? [] { found += elements(child, depth: depth + 1) }
        for child in (root as? UIView)?.subviews ?? [] { found += elements(child, depth: depth + 1) }
        return found
    }

    private func element(_ label: String) -> NSObject? { elements(window).first { $0.accessibilityLabel == label } }

    private var field: MealLineField.Field? {
        func all(_ view: UIView) -> [MealLineField.Field] { (view as? MealLineField.Field).map { [$0] } ?? view.subviews.flatMap(all) }
        return all(window).first
    }

    /// 새 줄을 써요 (빈 장이면 안내 글, 아니면 마지막 줄 아래).
    private func write() async throws {
        let target = try #require(element("새 재료 적기") ?? element(ShoppingView.Layout.placeholder))
        #expect(target.accessibilityActivate())
        try await settle()
        #expect(field != nil)
    }

    private func type(_ text: String) throws { try #require(field).insertText(text) }

    private func names(_ date: Date = .now) -> [String] { store.items(inWeekOf: date).map(\.name) }

    /// 앱이 뒤로 갔다 와요.
    private func visitBackground(_ shell: Shell) async throws {
        shell.phase = .background
        try await settle()
        shell.phase = .active
        try await settle()
    }

    enum Leaving: CaseIterable { case tab, week }

    @Test("쓰다가 탭 · 주가 바뀌면 조합 중인 글자까지 한 번만 저장하고 빈 줄은 안 남아요", arguments: Leaving.allCases)
    func leavingSaves(leaving: Leaving) async throws {
        defer { close() }
        let shell = try await open()
        let thisWeek = shell.now, nextWeek = thisWeek.addingTimeInterval(7 * 86_400)
        func leave() async throws {
            switch leaving {
            case .tab: shell.shows = false
            case .week: shell.now = nextWeek
            }
            try await settle()
            #expect(field == nil && !MealLineField.isAnyFieldFocused)
            shell.shows = true
            shell.now = thisWeek
            try await settle()
        }
        try await write()
        try #require(field).setMarkedText("두부", selectedRange: NSRange(location: 2, length: 0))
        try await leave()
        #expect(names() == ["두부"])
        // 앱이 뒤로 갔다 온 뒤 이어 쓰다가 떠나도 한 줄이에요.
        try await write()
        try type("쪽")
        try await visitBackground(shell)
        try type("파")
        try await leave()
        #expect(names() == ["두부", "쪽파"])
        // 저장된 글자를 다 지우고 떠나면 줄이 안 남아요. 화면이 다시 열리기 전에 봐요 (열 때도 정리해서).
        try await write()
        try type("귤")
        try await visitBackground(shell)
        try #require(field).deleteBackward()
        shell.shows = false
        try await settle()
        #expect(names() == ["두부", "쪽파"])
        #expect(names(nextWeek).isEmpty)
    }

    @Test("일요일 자정을 넘겨 적어도 보던 주에 남아요: return · 닫기 · 앱이 뒤로 감")
    func writesPastMidnight() async throws {
        defer { close() }
        // 화면은 지난주 장인데 지금 시각은 이번 주 = 자정을 넘긴 채 켜 둔 앱.
        let page = Date.now.addingTimeInterval(-7 * 86_400)
        _ = try store.add(name: "당근", at: page)
        let shell = try await open(now: page)
        try await write()
        try type("두부")
        let first = try #require(field)
        _ = first.delegate?.textFieldShouldReturn?(first)
        try await settle()
        try type("쪽")
        try await visitBackground(shell)
        #expect(names().isEmpty)
        try type("파")
        try #require(field).resignFirstResponder()
        try await settle()
        #expect(names(page) == ["당근", "두부", "쪽파"] && names().isEmpty)
    }

    @Test("지우고 실행취소를 누르면(바로 · 조금 뒤 · 천천히) 돌아온 줄의 자리를 연필 · 수정테이프가 다시 알아요", arguments: [0, 150, 1000])
    func undoneRowKeepsFrame(delay: Int) async throws {
        defer { close() }
        for name in ["당근", "두부", "쪽파"] { _ = try store.add(name: name) }
        _ = try await open()
        let before = frames.frames
        #expect(before.count == 3)
        let delete = try #require(elements(window).flatMap { $0.accessibilityCustomActions ?? [] }.first { $0.name == "삭제" })
        _ = delete.actionHandler?(delete)
        #expect(names().count == 2)
        try await Task.sleep(for: .milliseconds(delay))
        // 토스트가 뜨자마자 눌러요.
        for _ in 0..<100 where element("실행취소") == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(try #require(element("실행취소")).accessibilityActivate())
        try await Task.sleep(for: .milliseconds(1500))
        #expect(names() == ["당근", "두부", "쪽파"])
        for (id, frame) in before {
            let now = try #require(frames.frames[id], "돌아온 줄의 자리가 없어요")
            #expect(abs(now.minY - frame.minY) < 1 && abs(now.width - frame.width) < 1)
        }
    }
}
