import SwiftUI

/// `Dish Card` (Figma `1573:22673`, 2026-12-12 사용자가 바꾼 세트) — 요리 고르기 카드. 200×234 · 모서리 16.
///
/// | Style | Figma | 바탕 | 무늬 (y 20) |
/// |---|---|---|---|
/// | `.pinkLineNote` | `1573:22485` | `bg/accent` | `NotebookPaper(.ruled)` 200×140 |
/// | `.stickyNote` | `1573:22496` | `primitive/yellow/200` | 손그림 낙서 `Pattern` `1573:22509` 200×142 ("you got this!" · 웃는 얼굴) |
/// | `.grid` | `1573:22586` | `primitive/cyan/100` | `NotebookPaper(.grid)` 200×142 |
/// | `.highlightGrid` | `1583:26341` | `primitive/amber/100` | 분홍 형광 줄 + 모눈 `Image area` `1583:26312` 200×142 |
/// | `.musicNote` | `1583:26344` | `primitive/green/100` | 오선 3줄 `Image area` `1583:25911` 200×142 |
/// | `.manuscript` | `1583:26343` | `primitive/gray/100` | 원고지 칸 `1583:25948` 200×142 |
/// | `.dotted` | `1583:26342` | `primitive/blue/600` | 흰 점 `Image area` `1583:26028` 200×142 |
///
/// - 이름: `Name` (`mr_round` 24 · 줄 높이 42 · 가운데), y 176 · 폭 168, 한 줄 (넘치면 줄여요).
///   글자 색은 `primitive/blue/900`, Dotted만 `primitive/white` (사용자 결정 2026-12-12 — 파란 바탕에서 읽히게).
/// - 그림: `Menu` Slot — 142×142, 가운데(x 29) · y 20. 비우면(`EmptyView`) 그 자리는 빈 채로 남아요
///   (사용자 결정 2026-12-11: 요리 그림이 오기 전엔 이름 · 무늬만).
/// - 무늬 그림 4개(Sticky note · Highlight grid · Music note · Manuscript · Dotted)는 Figma 노드를 통째로 벡터 PDF로 받았어요(원래 색).
/// 누르기 · 끌기는 화면이 맡아요 (이 뷰는 모양만).
public struct DishCard<Illustration: View>: View {
    public typealias Style = DishCardStyle

    /// Figma 200×234.
    public static var size: CGSize { CGSize(width: 200, height: 234) }
    /// 그림 자리 142×142 (x 29 · y 20).
    public static var illustrationSize: CGSize { CGSize(width: 142, height: 142) }
    static var illustrationTop: CGFloat { DSSpacing.s5 }
    static var patternTop: CGFloat { DSSpacing.s5 }
    /// 그림 무늬 판 200×142 (Figma `Pattern` · `Image area`).
    static var patternHeight: CGFloat { 142 }
    static var nameTop: CGFloat { 176 }
    static var nameWidth: CGFloat { 168 }
    static var nameLineHeight: CGFloat { 42 }

    let name: String
    let style: Style
    let illustration: Illustration

    public init(_ name: String, style: Style, @ViewBuilder illustration: () -> Illustration) {
        self.name = name
        self.style = style
        self.illustration = illustration()
    }

    /// 바탕 색 (Figma 변수).
    public static func background(_ style: Style) -> Color {
        switch style {
        case .pinkLineNote: DSColor.Background.accent
        case .stickyNote: DSColor.Primitive.yellow200
        case .grid: DSColor.Primitive.cyan100
        case .highlightGrid: DSColor.Primitive.amber100
        case .musicNote: DSColor.Primitive.green100
        case .manuscript: DSColor.Primitive.gray100
        case .dotted: DSColor.Primitive.blue600
        }
    }

    /// 이름 글자 색 — Dotted만 흰색.
    public static func nameColor(_ style: Style) -> Color {
        style == .dotted ? DSColor.Primitive.white : DSColor.Primitive.blue900
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Self.background(style)
            pattern
                .padding(.top, Self.patternTop)
            illustration
                .frame(width: Self.illustrationSize.width, height: Self.illustrationSize.height)
                .clipped()
                .padding(.top, Self.illustrationTop)
            Text(name)
                .dsFont(DSFont.title)
                .tracking(0.24)
                .foregroundStyle(Self.nameColor(style))
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: Self.nameWidth, height: Self.nameLineHeight)
                .padding(.top, Self.nameTop)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.s4, style: .continuous))
    }

    @ViewBuilder
    private var pattern: some View {
        switch style {
        case .pinkLineNote:
            NotebookPaper(.ruled)
                .frame(width: Self.size.width, height: NotebookPaper.naturalSize(.ruled).height)
        case .grid:
            NotebookPaper(.grid)
                .frame(width: Self.size.width, height: NotebookPaper.naturalSize(.grid).height)
                .clipped()
        case .stickyNote, .highlightGrid, .musicNote, .manuscript, .dotted:
            if let asset = style.patternAsset {
                Image(asset, bundle: .module)
                    .resizable()
                    .renderingMode(.original)
                    .frame(width: Self.size.width, height: Self.patternHeight)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// `Dish Card`의 `Style` 변형 (그림 Slot 종류와 상관없이 같은 타입). 순서 = Figma 세트 순서.
public enum DishCardStyle: CaseIterable, Sendable {
    case pinkLineNote, stickyNote, grid, highlightGrid, musicNote, manuscript, dotted

    /// 무늬를 그림(벡터 PDF)으로 그리는 스타일의 에셋 이름. Pink line note · Grid는 `NotebookPaper`라 nil.
    var patternAsset: String? {
        switch self {
        case .pinkLineNote, .grid: nil
        case .stickyNote: "dish_card_pattern_yellow"
        case .highlightGrid: "dish_card_pattern_highlight_grid"
        case .musicNote: "dish_card_pattern_music_note"
        case .manuscript: "dish_card_pattern_manuscript"
        case .dotted: "dish_card_pattern_dotted"
        }
    }

    /// 보이는 자리 순서대로 돌려 쓰는 스타일 (사용자 결정 2026-12-12 "보일 때마다 순서대로"):
    /// 0번 자리 Pink line note → 1 Sticky note → … → 6 Dotted → 7번 자리는 다시 Pink line note.
    public static func cycling(_ position: Int) -> DishCardStyle {
        let count = allCases.count
        return allCases[((position % count) + count) % count]
    }
}

public extension DishCard where Illustration == EmptyView {
    /// 그림 없이 이름 · 무늬만.
    init(_ name: String, style: Style) {
        self.init(name, style: style) { EmptyView() }
    }
}

#Preview("Dish Card") {
    ScrollView(.horizontal) {
        HStack(spacing: DSSpacing.s4) {
            ForEach(Array(DishCardStyle.allCases.enumerated()), id: \.offset) { _, style in
                DishCard("채소볶음", style: style)
            }
        }
        .padding()
    }
}
