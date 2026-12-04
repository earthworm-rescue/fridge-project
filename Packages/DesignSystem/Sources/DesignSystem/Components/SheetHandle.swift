import SwiftUI

/// 시트 손잡이 (`Sheet Header` 위쪽). 영역 34pt, 손잡이 45×2.
/// Figma 손잡이 색 `#d9d9d9`는 토큰이 없어 가장 가까운 `gray300`을 써요.
public struct SheetHandle: View {
    public init() {}

    public var body: some View {
        Capsule()
            .fill(DSColor.Primitive.gray300)
            .frame(width: 45, height: DSSize.s0_5)
            .padding(.vertical, DSSpacing.s4)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

#Preview("Sheet Handle") {
    SheetHandle().background(DSColor.Background.default)
}
