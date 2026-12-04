import SwiftUI

/// `Selected Item` — 셀 둘레 4pt 바깥에 8×8 꺾쇠 네 개 (┌ ┐ └ ┘).
/// 선 `Primitive.rose400`, 굵기 `DSBorderWidth.s1`, 꺾쇠 모서리 `DSRadius.s1`.
public struct SelectionCorners: View {
    public init() {}

    public var body: some View {
        CornersShape(arm: DSSize.s2, radius: DSRadius.s1)
            .stroke(DSColor.Primitive.rose400,
                    style: StrokeStyle(lineWidth: DSBorderWidth.s1, lineCap: .round, lineJoin: .round))
            .padding(-DSSpacing.s1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    struct CornersShape: Shape {
        let arm: CGFloat
        let radius: CGFloat

        func path(in rect: CGRect) -> Path {
            var path = Path()
            let r = min(radius, arm)
            // 왼쪽 위
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + arm))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
            path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + arm, y: rect.minY))
            // 오른쪽 위
            path.move(to: CGPoint(x: rect.maxX - arm, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + arm))
            // 오른쪽 아래
            path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - arm))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX - arm, y: rect.maxY))
            // 왼쪽 아래
            path.move(to: CGPoint(x: rect.minX + arm, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - arm))
            return path
        }
    }
}

#Preview("Selection Corners") {
    IngredientIllustration(name: "무염버터", cell: .init(width: 2, height: 1))
        .overlay(SelectionCorners())
        .padding(40)
}
