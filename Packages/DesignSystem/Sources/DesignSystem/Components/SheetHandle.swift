import SwiftUI

/// 시트 손잡이 (`Sheet Header` › `Grabber`). 영역 34pt(위아래 16 `Spacing/4`), 손잡이 45×2.
/// 손잡이 색은 Figma `primitive/gray/300` (#cecece, 2026-12-07 변수 연결) = `Primitive.gray300`.
public struct SheetHandle: View {
    /// 손잡이 폭 45 — Figma도 변수 없는 고정 폭이라 토큰이 없어요 (4단위 정리는 디자인 담당 몫).
    static let handleWidth: CGFloat = 45

    public init() {}

    public var body: some View {
        Capsule()
            .fill(DSColor.Primitive.gray300)
            .frame(width: Self.handleWidth, height: DSSize.s0_5)
            .padding(.vertical, DSSpacing.s4)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

#Preview("Sheet Handle") {
    SheetHandle().background(DSColor.Background.default)
}
