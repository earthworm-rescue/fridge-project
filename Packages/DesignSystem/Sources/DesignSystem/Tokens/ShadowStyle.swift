import SwiftUI

/// Figma 효과 스타일 그림자 하나. 값은 생성 파일 `DSShadow`에 있어요.
/// `radius`는 SwiftUI 기준 (Figma blur ÷ 2).
public struct DSShadowStyle: Sendable {
    public let color: Color
    public let radius: CGFloat
    public let x: CGFloat
    public let y: CGFloat

    public init(color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) {
        self.color = color
        self.radius = radius
        self.x = x
        self.y = y
    }
}

extension View {
    /// Figma 효과 스타일 그림자를 입혀요 (예: `.dsShadow(DSShadow.float)`).
    public func dsShadow(_ style: DSShadowStyle) -> some View {
        shadow(color: style.color, radius: style.radius, x: style.x, y: style.y)
    }
}
