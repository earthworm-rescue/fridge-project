import Darwin
import SwiftUI
import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// VoiceOver에는 줄 바꿈용 단어 이음표(U+2060) 없이 평범한 문장이 가요 (QA 2026-12-13).
@MainActor
@Suite("Toast spoken text")
struct ToastSpokenTextTests {
    /// 창에 올린 화면의 접근성 요소 라벨을 모두 모아요 (VoiceOver가 보는 트리).
    /// SwiftUI는 보조 기술이 켜져 있을 때만 접근성 트리를 만들어요. 테스트에서는 XCUITest가 쓰는 자동화 스위치를 켜요
    /// (시스템 라이브러리 `_AXSSetAutomationEnabled` — 테스트에서만, 앱 코드는 안 써요).
    static func enableAccessibilityTree() {
        guard let handle = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let symbol = dlsym(handle, "_AXSSetAutomationEnabled") else { return }
        typealias SetEnabled = @convention(c) (Int32) -> Void
        unsafeBitCast(symbol, to: SetEnabled.self)(1)
    }

    static func accessibilityLabels<V: View>(of view: V) -> [String] {
        enableAccessibilityTree()
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        var labels: [String] = []
        func walk(_ object: Any, depth: Int) {
            guard depth < 12, let element = object as? NSObject else { return }
            if let label = element.accessibilityLabel, !label.isEmpty { labels.append(label) }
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
        window.isHidden = true
        return labels
    }

    @Test("담았어요 토스트: 화면 글자엔 이음표가 있어도 VoiceOver 라벨은 '요리 3개를 담았어요.' 그대로")
    func arrivalToastLabel() {
        let message = MealPlanView.movedMessage(count: 3)
        #expect(message.contains("\u{2060}"))
        let labels = Self.accessibilityLabels(of: Toast(message: message, icon: .icon(.checkCircle),
                                                         actionTitle: "실행취소", action: {}))
        #expect(labels.contains("요리 3개를 담았어요."), "\(labels)")
        #expect(!labels.contains { $0.contains("\u{2060}") }, "\(labels)")
    }

    @Test("합친 토스트 · 꽉 참 · 재료 추가 문구도 이음표 없이 읽어요 (라벨 · 알림 같은 글자)")
    func otherMessages() {
        let combined = MealPlanView.movedMessage(count: 9, extra: MealPlanView.movePartlyFullMessage(skipped: 3))
        #expect(Toast.spokenText(combined) == "요리 9개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요.")
        #expect(Toast.spokenText(MealPlanView.pageFullMessage) == "한 주에 99개까지 적을 수 있어요.")
        #expect(Toast.spokenText(MealPlanView.completedMessage(count: 2)) == "요리 2개를 완료했어요.")
        let labels = Self.accessibilityLabels(of: Toast(message: combined, actionTitle: "실행취소", action: {}))
        #expect(labels.contains("요리 9개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요."), "\(labels)")
        // 앱의 토스트 알림은 모두 `Toast.announce` → 같은 `spokenText`를 거쳐요.
        // 화면 글자는 두 줄(문장 끝 줄 바꿈), 읽는 글자는 한 줄로 이어서.
        #expect(CountText.visible(combined) == "요리 9개를 담았어요.\n99개가 다 차서 3개는 못 옮겼어요.")
        #expect(!Toast.spokenText(combined).contains("\n"))
    }

    @Test("직접 써서 추가할래요: 새 줄이 열리면 그 줄로, 99개가 차서 안 열리면 체크처럼 첫 새 줄까지 스크롤")
    func typeInsteadScroll() {
        #expect(MealPlanView.typeInsteadScrollsToArrival(.newRow) == false)
        #expect(MealPlanView.typeInsteadScrollsToArrival(.toast(MealPlanView.pageFullMessage)) == true)
        #expect(MealPlanView.typeInsteadScrollsToArrival(.toast(MealPlanView.movePartlyFullMessage(skipped: 2))) == true)
        // 실제 길: 요리 97개 + 2개 옮기기 → 99개 꽉 참 → 새 줄 없음 → 스크롤.
        let outcome = MealPlanView.typeInsteadOutcome(fullAfterMove: true, skipped: 0)
        #expect(MealPlanView.typeInsteadScrollsToArrival(outcome))
    }
}
