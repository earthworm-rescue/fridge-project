import SwiftUI

/// `Notebook Paper` (Figma `1573:22429`) — 공책 · 종이 줄무늬 배경. 값은 Figma 그대로예요 (사용자 결정).
///
/// | Style | Figma | 크기 | 무늬 |
/// |---|---|---|---|
/// | `.notebook` | `1573:22320` | 402×758 (앱: 받은 크기 전체) | 가로 줄 44 간격 · 첫 줄 y 9 (첫 줄만 2pt 이어진 줄, 나머지 1pt 점선 2 · 3) · 왼쪽 여백 선 x 24 (1pt, 첫 줄부터 아래 끝 1pt 전까지) · `cyan/200` |
/// | `.ruled` | `1573:22330` | 200×140 | 가로 줄 20 간격 (y 0부터) · `red/500` 0.5pt |
/// | `.grid` | `1573:22369` | 200×142 | 모눈 10 · `cyan/300` 0.5pt (가로 줄 y 1부터 15개, 세로 줄 x 10~190) |
/// | `.binder` | `1573:22428` | 248×264 | 바탕 `bg/subtle` · 모서리 12 · 가로 줄 y 24부터 18 간격 13개 `cyan/300` 1pt · 왼쪽 링 구멍 6개 (y 18부터 42 간격) |
///
/// `.notebook`의 점선은 식단표 리스트 뷰 화면(`1888:43435` · `1990:59264`) 값이에요 — Figma 컴포넌트는 아직 이어진 줄이에요 (2026-12-31).
///
/// 배경은 투명이에요(Binder 빼고). 위에 놓는 화면이 흰 바탕을 깔아요.
/// `.notebook`은 받은 높이만큼 줄을 계속 그려요 (목록과 같이 스크롤할 때 길게 써요). 나머지는 `.frame` 없이 쓰면 Figma 크기예요.
public struct NotebookPaper: View {
    public enum Style: CaseIterable, Sendable { case notebook, ruled, grid, binder }

    /// 공책 줄 간격 44 · 첫 줄 9 · 여백 선 x 24 (Figma `Style=Notebook`).
    public enum Notebook {
        public static let lineSpacing: CGFloat = DSSize.s11
        public static let firstLineY: CGFloat = 9
        public static let marginX: CGFloat = DSSpacing.s6

        /// 가로 점선 (Figma 점 2 · 사이 3). Figma처럼 양 끝이 반 점이 되게 폭에 맞춰 조금 늘리거나 줄여요 (402pt → 2.01 · 3.015).
        static func dash(width: CGFloat) -> [CGFloat] {
            let on: CGFloat = 2, off: CGFloat = 3, pair = on + off
            let scale = width / max((width / pair).rounded(), 1) / pair
            return [on * scale, off * scale]
        }
    }

    let style: Style
    /// `.notebook` 점선을 맞출 공책 폭 (nil = 받은 폭).
    let pageWidth: CGFloat?

    /// `pageWidth`: 공책의 왼쪽 일부만 겹쳐 그릴 때 전체 폭을 줘요 — 점선이 뒤 공책과 딱 맞게.
    public init(_ style: Style = .notebook, pageWidth: CGFloat? = nil) {
        self.style = style
        self.pageWidth = pageWidth
    }

    /// Figma 컴포넌트 크기. `.notebook`은 화면 폭 402 기준 시안 크기예요.
    public static func naturalSize(_ style: Style) -> CGSize {
        switch style {
        case .notebook: CGSize(width: 402, height: 758)
        case .ruled: CGSize(width: 200, height: 140)
        case .grid: CGSize(width: 200, height: 142)
        case .binder: CGSize(width: 248, height: 264)
        }
    }

    public var body: some View {
        switch style {
        case .notebook:
            Canvas { context, size in Self.drawNotebook(in: &context, size: size, pageWidth: pageWidth) }
                .accessibilityHidden(true)
        case .ruled:
            canvas(.ruled) { context, size in
                var y: CGFloat = 0
                while y <= size.height + 0.01 {
                    context.stroke(Self.hLine(y, width: size.width), with: .color(DSColor.Primitive.red500),
                                   style: Self.stroke(0.5))
                    y += DSSpacing.s5
                }
            }
        case .grid:
            canvas(.grid) { context, size in
                let color = GraphicsContext.Shading.color(DSColor.Primitive.cyan300)
                for i in 0...14 {
                    context.stroke(Self.hLine(1 + CGFloat(i) * 10, width: size.width), with: color, style: Self.stroke(0.5))
                }
                for i in 1...19 {
                    var path = Path()
                    path.move(to: CGPoint(x: CGFloat(i) * 10, y: 1))
                    path.addLine(to: CGPoint(x: CGFloat(i) * 10, y: 141))
                    context.stroke(path, with: color, style: Self.stroke(0.5))
                }
            }
        case .binder:
            canvas(.binder) { context, size in
                for i in 0..<13 {
                    context.stroke(Self.hLine(DSSpacing.s6 + CGFloat(i) * 18, width: size.width),
                                   with: .color(DSColor.Primitive.cyan300), style: Self.stroke(1))
                }
                for i in 0..<6 {
                    let origin = CGPoint(x: 0, y: 18 + CGFloat(i) * 42)
                    context.fill(Self.hole(at: origin), with: .color(DSColor.Primitive.gray300))
                    context.fill(Self.hole(at: CGPoint(x: origin.x, y: origin.y + 1)), with: .color(DSColor.Primitive.white))
                }
            }
            .background(RoundedRectangle(cornerRadius: DSRadius.s3).fill(DSColor.Background.subtle))
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.s3))
        }
    }

    private func canvas(_ style: Style, draw: @escaping (inout GraphicsContext, CGSize) -> Void) -> some View {
        let size = Self.naturalSize(style)
        return Canvas { context, size in draw(&context, size) }
            .frame(width: size.width, height: size.height)
            .clipped()
            .accessibilityHidden(true)
    }

    static func drawNotebook(in context: inout GraphicsContext, size: CGSize, pageWidth: CGFloat? = nil) {
        let color = GraphicsContext.Shading.color(DSColor.Primitive.cyan200)
        let dash = Notebook.dash(width: pageWidth ?? size.width)
        let dotted = StrokeStyle(lineWidth: DSBorderWidth.s1, dash: dash, dashPhase: dash[0] / 2)
        var y = Notebook.firstLineY
        var first = true
        while y <= size.height + 0.01 {
            context.stroke(hLine(y, width: size.width), with: color, style: first ? stroke(DSBorderWidth.s2) : dotted)
            first = false
            y += Notebook.lineSpacing
        }
        var margin = Path()
        margin.move(to: CGPoint(x: Notebook.marginX, y: Notebook.firstLineY))
        margin.addLine(to: CGPoint(x: Notebook.marginX, y: max(Notebook.firstLineY, size.height - 1)))
        context.stroke(margin, with: color, style: stroke(DSBorderWidth.s1))
    }

    /// 공책 줄의 y (0부터). 화면에서 줄에 글자를 맞출 때 써요.
    public static func notebookLineY(_ index: Int) -> CGFloat {
        Notebook.firstLineY + CGFloat(index) * Notebook.lineSpacing
    }

    private static func hLine(_ y: CGFloat, width: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: width, y: y))
        return path
    }

    private static func stroke(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round) }

    /// 링 구멍 (Figma `Hole` 22×17 — 왼쪽 7pt 막대 + 지름 17 원).
    private static func hole(at origin: CGPoint) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: origin.x + 5, y: origin.y, width: 17, height: 17))
        path.addRect(CGRect(x: origin.x, y: origin.y + 5, width: 6, height: 7))
        return path
    }
}

#Preview("Notebook Paper / Styles") {
    ScrollView {
        VStack(alignment: .leading, spacing: DSSpacing.s6) {
            HStack(alignment: .top, spacing: DSSpacing.s6) {
                NotebookPaper(.ruled)
                NotebookPaper(.grid)
            }
            NotebookPaper(.binder)
            NotebookPaper(.notebook)
                .frame(width: 402, height: 400)
                .background(DSColor.Background.default)
        }
        .padding(DSSpacing.s5)
    }
    .background(DSColor.Background.subtle)
}
