import SwiftUI

extension View {
    /// 화면 맨 아래(홈 막대 자리까지)에서 재서 놓는 뷰에 붙여요 — 탭 바 · 정보 바 · 토스트 · 요정 카드.
    ///
    /// 먼저 자리를 꽉 채운 뒤 그 층에서 아래 안전 영역을 무시해요. 크기가 정해진 뷰에 바로 `ignoresSafeArea`를 붙이면
    /// iOS 26에서 안 먹어 34 높게 놓였어요 (탭 바, 2026-12-28 사용자 폰 iOS 26.7.3. 27에서는 멀쩡).
    /// 채운 빈 자리는 누르기를 받지 않아요.
    func pinnedToScreenBottom(ignoring regions: SafeAreaRegions = .container, alignment: Alignment = .bottom) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .ignoresSafeArea(regions, edges: .bottom)
    }
}
