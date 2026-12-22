import Darwin
import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

/// 어두운 곳 누르면 닫기 · 창 안은 안 닫힘 · VoiceOver 닫기(escape) (결정 2026-12-22,
/// 사용자 "다이얼로그에서 딤 영역 누르면 실행 없이 다이얼로그 닫는 인터랙션 추가해줘").
/// 손가락 누르기는 단위 테스트로 흉내 낼 수 없어서, VoiceOver가 쓰는 접근성 동작(누르기 · escape)으로 확인해요.
@MainActor
@Suite("Dialog dismiss")
struct DialogDismissTests {
    final class Counts {
        var dismiss = 0, primary = 0, secondary = 0
    }

    /// SwiftUI는 보조 기술이 켜져 있을 때만 접근성 트리를 만들어요 — 테스트에서만 자동화 스위치를 켜요.
    static func enableAccessibilityTree() {
        guard let handle = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let symbol = dlsym(handle, "_AXSSetAutomationEnabled") else { return }
        typealias SetEnabled = @convention(c) (Int32) -> Void
        unsafeBitCast(symbol, to: SetEnabled.self)(1)
    }

    /// 창을 띄우고 접근성 요소를 라벨로 찾아요.
    @MainActor final class Hosted {
        let window: UIWindow
        let host: UIViewController
        init<V: View>(_ view: V) {
            DialogDismissTests.enableAccessibilityTree()
            host = UIHostingController(rootView: view)
            window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            window.rootViewController = host
            window.makeKeyAndVisible()
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        }

        func element(labeled label: String) -> NSObject? {
            var found: NSObject?
            func walk(_ object: Any, depth: Int) {
                guard found == nil, depth < 16, let element = object as? NSObject else { return }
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
            walk(host.view as Any, depth: 0)
            return found
        }

        /// VoiceOver 두 손가락 문지르기: 초점 요소부터 위 컨테이너로 올라가며 처음 받는 곳이 처리해요.
        func escape(from element: NSObject) -> Bool {
            var current: NSObject? = element
            var depth = 0
            while let object = current, depth < 32 {
                if object.accessibilityPerformEscape() { return true }
                if let el = object as? UIAccessibilityElement {
                    current = el.accessibilityContainer as? NSObject
                } else if let view = object as? UIView {
                    current = view.superview
                } else {
                    current = object.value(forKey: "accessibilityContainer") as? NSObject
                }
                depth += 1
            }
            return false
        }

        func close() { window.isHidden = true }
    }

    static func overlay(_ counts: Counts) -> some View {
        DialogOverlay(onDismiss: { counts.dismiss += 1 }) {
            Dialog(message: "재료를 다 쓰셨군요!", primaryTitle: "추가하고 삭제", primaryIcon: .arrowCurl,
                   secondaryTitle: "재료만 삭제", onPrimary: { counts.primary += 1 },
                   onSecondary: { counts.secondary += 1 })
        }
    }

    /// 창(`Dialog`)은 `isModal`이라 VoiceOver가 어두운 곳 요소를 안 보여 줘요. 어두운 곳 누르기 연결은
    /// 모달이 아닌 내용으로 띄워 확인해요 (손가락 누르기는 시뮬레이터 화면에서 확인).
    static func plainOverlay(_ counts: Counts) -> some View {
        DialogOverlay(onDismiss: { counts.dismiss += 1 }) {
            Text("창").frame(width: 100, height: 100)
        }
    }

    @Test("어두운 곳 누르기 → 닫기 한 번")
    func dimTapDismisses() throws {
        let counts = Counts()
        let hosted = Hosted(Self.plainOverlay(counts))
        let dim = try #require(hosted.element(labeled: "닫기"))
        #expect(dim.accessibilityActivate())
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        #expect(counts.dismiss == 1)
    }

    @Test("창 안 버튼 누르기 → 그 버튼 동작만, 닫기 안 불림")
    func cardTapDoesNotDismiss() throws {
        let counts = Counts()
        let hosted = Hosted(Self.overlay(counts))
        let primary = try #require(hosted.element(labeled: "추가하고 삭제"))
        let secondary = try #require(hosted.element(labeled: "재료만 삭제"))
        _ = primary.accessibilityActivate()
        _ = secondary.accessibilityActivate()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        #expect(counts.primary == 1 && counts.secondary == 1)
        #expect(counts.dismiss == 0)
    }

    @Test("VoiceOver 닫기(escape): 초점이 창 안 버튼 · 문구에 있어도 닫혀요, 버튼 동작 없음")
    func escapeFromInsideDismisses() throws {
        for label in ["추가하고 삭제", "재료만 삭제", "재료를 다 쓰셨군요!"] {
            let counts = Counts()
            let hosted = Hosted(Self.overlay(counts))
            let element = try #require(hosted.element(labeled: label), "\(label)")
            #expect(hosted.escape(from: element), "\(label)")
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            #expect(counts.dismiss == 1, "\(label)")
            #expect(counts.primary == 0 && counts.secondary == 0, "\(label)")
        }
    }

    @Test("VoiceOver 닫기(escape): 어두운 곳에서도 닫혀요")
    func escapeFromDimDismisses() throws {
        let counts = Counts()
        let hosted = Hosted(Self.plainOverlay(counts))
        let dim = try #require(hosted.element(labeled: "닫기"))
        #expect(hosted.escape(from: dim))
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        #expect(counts.dismiss == 1)
    }
}
