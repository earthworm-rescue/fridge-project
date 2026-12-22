import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Fridge

/// `다 썼어요` 창을 닫기(어두운 곳 · VoiceOver 닫기)만 하면 버튼 동작이 하나도 안 돌아요 (결정 2026-12-22,
/// 사용자 "다이얼로그에서 딤 영역 누르면 실행 없이 다이얼로그 닫는 인터랙션 추가해줘").
/// 창은 `isModal`이라 VoiceOver 트리에 어두운 곳 요소가 없어요 — 창 안 문구에서 VoiceOver 닫기(escape)를 보내요.
/// 어두운 곳 손가락 누르기는 같은 `onDismiss`를 불러요 (DS `DialogDismissTests`, 시뮬레이터 화면에서 확인).
@MainActor
@Suite("Used up dialog dismiss", .serialized)
struct UsedUpDialogDismissTests {
    static let message = "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?"

    private func findElement(labeled label: String, in window: UIView) -> NSObject? {
        var found: NSObject?
        func walk(_ object: Any, depth: Int) {
            guard found == nil, depth < 40, let element = object as? NSObject else { return }
            if element.accessibilityLabel == label, !(element is UIView) { found = element; return }
            if let children = element.accessibilityElements {
                for child in children { walk(child, depth: depth + 1) }
            } else {
                let count = element.accessibilityElementCount()
                if count != NSNotFound, count > 0 {
                    for index in 0..<count { if let child = element.accessibilityElement(at: index) { walk(child, depth: depth + 1) } }
                }
                if let view = element as? UIView { for sub in view.subviews { walk(sub, depth: depth + 1) } }
            }
        }
        walk(window, depth: 0)
        return found
    }

    private func escape(from element: NSObject) -> Bool {
        var current: NSObject? = element
        var depth = 0
        while let object = current, depth < 40 {
            if object.accessibilityPerformEscape() { return true }
            if let view = object as? UIView {
                current = view.superview
            } else {
                current = object.value(forKey: "accessibilityContainer") as? NSObject
            }
            depth += 1
        }
        return false
    }

    private func waitUntil(_ timeout: TimeInterval = 3, _ condition: () -> Bool) {
        let end = Date().addingTimeInterval(timeout)
        while !condition(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    }

    @Test("VoiceOver 닫기 → 창만 닫힘: 재료 그대로, 장보기 줄 없음, 삭제 없음")
    func dismissRunsNoAction() throws {
        ToastSpokenTextTests.enableAccessibilityTree()
        let container = Persistence.memoryContainer()
        let context = container.mainContext
        try KitchenSeeder.seed(into: context)
        let inventory = KitchenInventory(context: context)
        let milk = try #require(try inventory.add(ingredientKey: "milk", to: .fridge, compartmentKey: "dairyEgg"))
        try context.save()
        let before = inventory.items(in: .fridge).count

        let view = SpaceSheetView(initialSpace: .fridge, initialSelectionKey: "milk", showUsedUpDialog: true)
            .modelContainer(container)
        let host = UIHostingController(rootView: view)
        // 덮개(`fullScreenCover`)를 띄우려면 창이 장면(scene)에 붙어 있어야 해요.
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        var dialogText: NSObject?
        waitUntil(5) {
            dialogText = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows).lazy.compactMap { findElement(labeled: Self.message, in: $0) }.first
                ?? host.presentedViewController.flatMap { findElement(labeled: Self.message, in: $0.view) }
                ?? findElement(labeled: Self.message, in: window)
            return dialogText != nil
        }
        let element = try #require(dialogText, "다 썼어요 창이 안 떴어요 — 덮개 \(String(describing: host.presentedViewController))")
        #expect(escape(from: element), "창 안에서 VoiceOver 닫기를 받는 곳이 있어야 해요")
        // 테스트 창에서는 덮개 페이드가 끝나지 않아 덮개가 내려가는 것은 여기서 못 봐요 (버튼으로 닫아도 같음) —
        // 닫히는 모습은 시뮬레이터 화면에서 확인해요. 여기서는 버튼 동작이 하나도 안 돌았는지만 봐요.
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))

        #expect(inventory.items(in: .fridge).contains { $0.id == milk.id })
        #expect(inventory.items(in: .fridge).count == before)
        #expect(inventory.shoppingItems().isEmpty)
    }
}
