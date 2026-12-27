import SwiftUI

/// `Hand-Drawn Stroke` (Figma `1573:22434`) — 연필로 그은 손그림 선. 색 `primitive/black`, 두께 3, 둥근 끝.
/// - `Style=Strike` `1573:22431`: 다 만든 요리 위 긋기 선. 82×4 그림(`stroke_strike`, Figma SVG → 벡터 PDF)을
///   줄 글자 폭에 맞춰 **가로로만** 늘려요 (Figma 설명 "줄 길이에 맞춰 가로로 늘림").
///   `seed`(저장된 `strokeSeed`)로 좌우 뒤집기 · 아주 작은 기울기(±1°)를 정해서 줄마다 조금씩 달라 보이고, 다시 켜도 같아요.
/// - `Style=Doodle` `1573:22433`: Figma는 꽃 낙서 그림 한 장(104×177)이지만, 앱에선 연필 끝이 지나간 점을
///   그대로 이은 선이에요 (같은 색 · 두께 · 둥근 끝). 그래서 그림 에셋 대신 `points`로 그려요.
public struct HandDrawnStroke: View {
    public enum Style: Equatable, Sendable {
        /// 긋기 선. 폭은 놓인 자리(프레임) 폭을 따라요, 높이 4.
        case strike(seed: Int)
        /// 연필 끝이 지나간 점들 (이 뷰의 좌표).
        case doodle(points: [CGPoint])
    }

    /// Figma 선 두께 3 (`Hand-Drawn Stroke` stroke weight).
    public static let lineWidth: CGFloat = 3
    /// Figma Strike 틀 82×4.
    public static let strikeSize = CGSize(width: 82, height: DSSize.s1)

    let style: Style
    let color: Color

    /// `color`: 선 색. 기본은 Figma 그대로 `primitive/black`, 어두운 종이(플래너 토 · 일)에선 흰색을 줘요.
    public init(_ style: Style, color: Color = DSColor.Primitive.black) {
        self.style = style
        self.color = color
    }

    public var body: some View {
        switch style {
        case .strike(let seed):
            strike(seed: seed)
        case .doodle(let points):
            Self.path(points)
                .stroke(color,
                        style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
                .accessibilityHidden(true)
        }
    }

    /// Figma SVG는 틀(82×4)보다 크게 그려져 있어요 (선 두께만큼 밖으로): 85.0278×7.95834, 틀 기준 왼쪽 −1.5 · 위 −1.92.
    private static let strikeImage = CGSize(width: 85.0278, height: 7.95834)
    private static let strikeOutset = CGPoint(x: 1.5006, y: 1.9204)

    private func strike(seed: Int) -> some View {
        GeometryReader { proxy in
            let scaleX = max(proxy.size.width, 1) / Self.strikeSize.width
            Image("stroke_strike", bundle: .module)
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(color)
                .frame(width: Self.strikeImage.width * scaleX, height: Self.strikeImage.height)
                .scaleEffect(x: Self.isMirrored(seed: seed) ? -1 : 1, y: 1, anchor: .center)
                .offset(x: -Self.strikeOutset.x * scaleX, y: -Self.strikeOutset.y)
                .rotationEffect(.degrees(Self.tilt(seed: seed)))
        }
        .frame(height: Self.strikeSize.height)
        .accessibilityHidden(true)
    }

    /// `seed` 맨 아래 비트가 1이면 좌우를 뒤집어요.
    public static func isMirrored(seed: Int) -> Bool { seed & 1 == 1 }

    /// `seed`로 정하는 기울기 −1° · −0.5° · 0° · 0.5° · 1°.
    public static func tilt(seed: Int) -> Double {
        Double((abs(seed) >> 1) % 5 - 2) * 0.5
    }

    /// 점들을 차례로 이은 선 (점이 하나면 점 하나).
    public static func path(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        if points.count == 1 {
            path.addLine(to: first)
        } else {
            for point in points.dropFirst() { path.addLine(to: point) }
        }
        return path
    }
}

#Preview("Hand-Drawn Stroke") {
    VStack(alignment: .leading, spacing: DSSpacing.s6) {
        HandDrawnStroke(.strike(seed: 0)).frame(width: 82)
        HandDrawnStroke(.strike(seed: 1)).frame(width: 140)
        HandDrawnStroke(.strike(seed: 6)).frame(width: 60)
        HandDrawnStroke(.doodle(points: [
            CGPoint(x: 10, y: 60), CGPoint(x: 30, y: 20), CGPoint(x: 50, y: 70),
            CGPoint(x: 70, y: 15), CGPoint(x: 95, y: 55),
        ]))
        .frame(width: 104, height: 80)
    }
    .padding()
}
