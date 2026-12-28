import Darwin
import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

@Suite("정리 시트 부품 — 꺼져 보이는 버튼 · 줄어드는 제목", .serialized)
@MainActor
struct TidySheetPartsTests {
    private func elements(_ root: NSObject, depth: Int = 0) -> [NSObject] {
        guard depth < 40 else { return [] }
        var found = [root]
        for case let child as NSObject in root.accessibilityElements ?? [] { found += elements(child, depth: depth + 1) }
        if let view = root as? UIView { for child in view.subviews { found += elements(child, depth: depth + 1) } }
        return found
    }

    private func hosted<V: View>(_ view: V, width: CGFloat = 322, check: ([NSObject]) throws -> Void) async throws {
        // SwiftUI는 보조 기술이 켜져 있을 때만 접근성 트리를 만들어서, XCUITest가 쓰는 자동화 스위치를 켜요 (테스트에서만).
        if let handle = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW), let symbol = dlsym(handle, "_AXSSetAutomationEnabled") {
            unsafeBitCast(symbol, to: (@convention(c) (Int32) -> Void).self)(1)
        }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UIHostingController(rootView: view.frame(width: width))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(200))
        try check(elements(window))
    }

    @Test("까닭이 있는 Secondary: 꺼진 버튼 + 까닭으로 읽히고, 두 번 탭하면 동작이 불려요 · 하나로만 읽혀요")
    func blockedSecondary() async throws {
        var taps = 0
        try await hosted(ButtonGroup(primary: .init("정리") {}, secondary: .init("모두") { taps += 1 },
                                     secondaryBlockedReason: "칸을 먼저")) { found in
            let all = found.filter { $0.accessibilityLabel == "모두" && $0.isAccessibilityElement }
            #expect(Set(all.map(ObjectIdentifier.init)).count == 1) // 뷰 트리와 접근성 트리로 두 번 만날 수 있어요
            let button = try #require(all.first)
            #expect(button.accessibilityTraits.contains([.button, .notEnabled]) && button.accessibilityValue == "칸을 먼저")
            #expect(button.accessibilityActivate())
            #expect(taps == 1)
        }
    }

    @Test("까닭이 없으면 예전 그대로 켜진 버튼, 까닭이 있어도 크기는 같아요")
    func sameSize() async throws {
        try await hosted(ButtonGroup(primary: .init("정리") {}, secondary: .init("모두") {})) { found in
            let button = try #require(found.last { $0.accessibilityLabel == "모두" })
            #expect(!button.accessibilityTraits.contains(.notEnabled))
        }
        func size(_ reason: String?) -> CGSize {
            UIHostingController(rootView: ButtonGroup(primary: .init("정리") {}, secondary: .init("모두") {}, secondaryBlockedReason: reason))
                .sizeThatFits(in: CGSize(width: 322, height: 500))
        }
        #expect(size(nil) == size("까닭"))
    }

    @Test("Button Group 왼쪽: 한 줄에 들어가면 115, 안 들어갈 때만 글자 + 좌우 여백 32만큼 넓어지고 오른쪽이 그만큼 좁아져요",
          arguments: [("초기화", DynamicTypeSize.large), ("모두 정리하기", .large), ("초기화", .xLarge), ("모두 정리하기", .xLarge)])
    func secondaryWidth(title: String, type: DynamicTypeSize) async throws {
        func fitted<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view.dynamicTypeSize(type)).sizeThatFits(in: CGSize(width: 2000, height: 500))
        }
        let ideal = fitted(Button(title) {}.buttonStyle(TextButtonStyle(.plain, fillsWidth: false)))
        let expected = max(115, ideal.width)
        if type == .large || title == "초기화" { #expect(expected == 115) } else { #expect(expected > 115) }
        for reason in [nil, "까닭"] {
            var frame = CGRect.zero
            let group = ButtonGroup(primary: .init("정리") {}, secondary: .init(title) {}, secondaryBlockedReason: reason,
                                    onSecondaryFrame: { frame = $0 })
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 311, height: 200))
            window.rootViewController = UIHostingController(rootView: group.dynamicTypeSize(type))
            window.isHidden = false
            defer { window.isHidden = true }
            try await Task.sleep(for: .milliseconds(200))
            #expect(abs(frame.width - expected) < 0.5, "\(frame.width) ≠ \(expected)")
            #expect(abs(frame.height - ideal.height) < 0.5) // 한 줄
            let whole = UIHostingController(rootView: group.dynamicTypeSize(type)).sizeThatFits(in: CGSize(width: 311, height: 500))
            #expect(whole.width == 311) // 전체 폭은 그대로 — 넓어진 만큼 Primary가 좁아져요
        }
    }

    @Test("Outline: 둘레 테와 그만큼(좌우 1씩) 넓은 폭만 다르고 높이 · 글자 · 눌림 · 비활성은 Plain과 같아요 (Figma `1929:49041` · `49047` · `49053`)", arguments: TextButtonStyle.Size.allCases)
    func outline(size: TextButtonStyle.Size) {
        for kind in TextButtonStyle.Kind.allCases {
            #expect(TextButtonStyle.border(kind) == (kind == .outline ? DSColor.Border.default : nil))
        }
        for isEnabled in [true, false] {
            #expect(TextButtonStyle.foreground(.outline, isEnabled: isEnabled) == TextButtonStyle.foreground(.plain, isEnabled: isEnabled))
            #expect(TextButtonStyle.rim(.outline, isEnabled: isEnabled) == nil)
            for pressed in [true, false] {
                #expect(TextButtonStyle.background(.outline, pressed: pressed, isEnabled: isEnabled)
                    == TextButtonStyle.background(.plain, pressed: pressed, isEnabled: isEnabled))
            }
        }
        func fitted(_ kind: TextButtonStyle.Kind) -> CGSize {
            UIHostingController(rootView: Button("칸 고르기") {}.buttonStyle(TextButtonStyle(kind, size: size, fillsWidth: false)))
                .sizeThatFits(in: CGSize(width: 300, height: 100))
        }
        #expect(abs(fitted(.outline).width - fitted(.plain).width - 2) < 0.01)
        #expect(fitted(.outline).height == fitted(.plain).height)
    }

    @Test("제목이 길어도 한 줄 높이 그대로, 뒤 글자는 다 보여요")
    func titleSuffix() async throws {
        let suffix = " 칸 고르기 · 1/2"
        func height(_ title: String) -> CGFloat {
            UIHostingController(rootView: SheetHeader(title, titleSuffix: suffix, onBack: {}) { IconButton(.close, label: "닫기") {} })
                .sizeThatFits(in: CGSize(width: 335, height: 500)).height
        }
        #expect(height("파") == height(String(repeating: "나물", count: 15)))
        // 뒤 글자만 남겨도 되는 좁은 폭에서도 줄지 않아요 — 이상적인 폭 = 그린 폭.
        let long = String(repeating: "나물", count: 15)
        try await hosted(SheetHeader(long, titleSuffix: suffix, onBack: {}) { IconButton(.close, label: "닫기") {} }, width: 335) { found in
            #expect(found.contains { $0.accessibilityLabel == long + suffix })
        }
    }
}
