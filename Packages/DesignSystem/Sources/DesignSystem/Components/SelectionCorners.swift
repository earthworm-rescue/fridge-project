import SwiftUI

/// 선택 꺾쇠 네 개 (┌ ┐ └ ┘). 선 `Primitive.rose400`, 굵기 `DSBorderWidth.s1`, 꺾쇠 모서리 `DSRadius.s1`.
/// 꺾쇠 한 변과 놓는 자리는 쓰는 곳마다 달라요 (2026-12-07 디자인 결정):
/// - 선반 선택 `Selected Item` `1413:19347`: 한 변 8 (`Size/2`), 셀 둘레 4pt **바깥** — 기본값.
/// - 칸 상세 그림 칸 `Ingredient Item` `1059:1887` (69×69): 한 변 12 (`Size/3`), 칸 **안쪽**.
///   → `SelectionCorners(armLength: DSSize.s3, placement: .inside)`
public struct SelectionCorners: View {
    public enum Placement: Sendable {
        /// 셀 둘레 4pt(`Spacing/1`) 바깥 — 선반 선택.
        case outside
        /// 칸 테두리 안쪽 — 칸 상세 그림 칸.
        case inside
    }

    let armLength: CGFloat
    let placement: Placement

    public init(armLength: CGFloat = DSSize.s2, placement: Placement = .outside) {
        self.armLength = armLength
        self.placement = placement
    }

    public var body: some View {
        CornersShape(arm: armLength, radius: DSRadius.s1)
            .stroke(DSColor.Primitive.rose400,
                    style: StrokeStyle(lineWidth: DSBorderWidth.s1, lineCap: .round, lineJoin: .round))
            .padding(Self.padding(for: placement))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// 바깥: −4 (셀보다 4pt 크게). 안쪽: 선 굵기 반만큼 들여 선이 칸 밖으로 안 나가게.
    static func padding(for placement: Placement) -> CGFloat {
        switch placement {
        case .outside: -DSSpacing.s1
        case .inside: DSBorderWidth.s1 / 2
        }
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

#Preview("Selection Corners — 선반 (8, 바깥)") {
    IngredientIllustration(name: "무염버터", cell: .init(width: 2, height: 1))
        .overlay(SelectionCorners())
        .padding(40)
}

#Preview("Selection Corners — 칸 상세 그림 칸 (12, 안쪽)") {
    // Ingredient Item 그림 칸 69×69 — Figma 날값이라 미리보기에서만 써요.
    RoundedRectangle(cornerRadius: DSRadius.s2)
        .fill(DSColor.Background.subtle)
        .frame(width: 69, height: 69)
        .overlay(SelectionCorners(armLength: DSSize.s3, placement: .inside))
        .padding(40)
}
