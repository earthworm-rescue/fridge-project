import SwiftUI
import Testing
@testable import Fridge

/// 앱 틀의 층이 쓰는 `overlayPreferenceValue` 클로저를 메인 밖에서 불러 봐요.
/// SwiftUI는 움직이는 동안 이 클로저를 그리기 전용 스레드(`com.apple.SwiftUI.AsyncRenderer`)에서 부르기도 해요.
/// 클로저가 메인 전용(`@MainActor`)이면 Swift 6 실행 중 검사가 앱을 멈춰요 — 그때는 이 테스트가 실패가 아니라 앱 종료로 끝나요.
@MainActor
@Suite("Async render safety")
struct AsyncRenderSafetyTests {
    @Test("토스트 층 클로저는 메인 밖에서 불려도 괜찮아요")
    func hostedToastLayer() async throws {
        try await callOffMain(Color.clear.hostedToastLayer(tabBarTop: 700, tabBarHidden: false))
    }

    @Test("떼어 내기 층 · 꾹 누르기 메뉴 층도 괜찮아요")
    func plannerLayers() async throws {
        try await callOffMain(Color.clear.mealPeelLayer())
        // 메뉴 층은 preference를 안 써요 — 바뀌면 이 확인이 알려 줘요.
        #expect(Self.closures(in: Color.clear.liftedMenuLayer(LiftedMenuPresenter())).isEmpty)
    }

    private func callOffMain(_ view: some View) async throws {
        let closures = Self.closures(in: view)
        try #require(!closures.isEmpty)
        let box = Unchecked(value: closures)
        let wasMain = await Task.detached {
            box.value.forEach { $0.callWithDefault() }
            return pthread_main_np() != 0
        }.value
        #expect(!wasMain)
    }

    private static func closures(in value: Any) -> [any PreferenceContentClosure] {
        if let found = value as? any PreferenceContentClosure { return [found] }
        return Mirror(reflecting: value).children.flatMap { closures(in: $0.value) }
    }
}

private struct Unchecked<Value>: @unchecked Sendable { let value: Value }

/// `overlayPreferenceValue`가 만드는 SwiftUI 공개 타입에서 클로저를 꺼내 불러요 (값 타입이 `private`이어도 돼요).
private protocol PreferenceContentClosure {
    nonisolated func callWithDefault()
}

extension _OverlayPreferenceModifier: PreferenceContentClosure {
    nonisolated fileprivate func callWithDefault() { _ = transform(Key.defaultValue) }
}

extension _BackgroundPreferenceModifier: PreferenceContentClosure {
    nonisolated fileprivate func callWithDefault() { _ = transform(Key.defaultValue) }
}
