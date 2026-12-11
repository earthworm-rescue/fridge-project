import SwiftUI

/// `Dish Card` (Figma `1573:22673`) — 요리 고르기 카드. 200×234 · 모서리 16.
///
/// | Color | Figma | 바탕 | 무늬 (y 20) |
/// |---|---|---|---|
/// | `.pink` | `1573:22485` | `bg/accent` | `NotebookPaper(.ruled)` 200×140 |
/// | `.yellow` | `1573:22496` | `primitive/yellow/200` | 손그림 낙서 `Pattern` `1573:22509` 200×142 ("you got this!" · 웃는 얼굴) |
/// | `.sky` | `1573:22586` | `primitive/cyan/100` | `NotebookPaper(.grid)` 200×142 |
///
/// - 이름: `Name` (`mr_round` 24 · 줄 높이 42 · `primitive/blue/900` · 가운데), y 176 · 폭 168, 한 줄 (넘치면 줄여요).
/// - 그림: `Illustration` Slot — 121×142, 가운데 · y 19. 비우면(`EmptyView`) 그 자리는 빈 채로 남아요
///   (사용자 결정 2026-12-11: 요리 그림이 오기 전엔 이름 · 색만).
/// - Yellow 낙서는 Figma `Pattern`(`1573:22509`)을 통째로 벡터 PDF로 받은 `dish_card_pattern_yellow`(원래 색)예요 — 글자 · 얼굴 자리가 그림 안에 그대로 있어요.
/// - Figma의 탐색용 Color(Frame 78 · 79 · 80 · 88)와 `State=Added`는 아직 안 써요.
/// 누르기 · 끌기는 화면이 맡아요 (이 뷰는 모양만).
public struct DishCard<Illustration: View>: View {
    public typealias Color = DishCardColor

    /// Figma 200×234.
    public static var size: CGSize { CGSize(width: 200, height: 234) }
    /// 그림 자리 121×142 (y 19).
    public static var illustrationSize: CGSize { CGSize(width: 121, height: 142) }
    static var illustrationTop: CGFloat { 19 }
    static var patternTop: CGFloat { DSSpacing.s5 }
    /// Yellow 낙서 판 200×142 (Figma `Pattern` `1573:22509`).
    static var yellowPatternHeight: CGFloat { 142 }
    static var nameTop: CGFloat { 176 }
    static var nameWidth: CGFloat { 168 }
    static var nameLineHeight: CGFloat { 42 }

    let name: String
    let color: Color
    let illustration: Illustration

    public init(_ name: String, color: Color, @ViewBuilder illustration: () -> Illustration) {
        self.name = name
        self.color = color
        self.illustration = illustration()
    }

    /// 바탕 색 (Figma 변수).
    public static func background(_ color: Color) -> SwiftUI.Color {
        switch color {
        case .pink: DSColor.Background.accent
        case .yellow: DSColor.Primitive.yellow200
        case .sky: DSColor.Primitive.cyan100
        }
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Self.background(color)
            pattern
                .padding(.top, Self.patternTop)
            illustration
                .frame(width: Self.illustrationSize.width, height: Self.illustrationSize.height)
                .clipped()
                .padding(.top, Self.illustrationTop)
            Text(name)
                .dsFont(DSFont.title)
                .tracking(0.24)
                .foregroundStyle(DSColor.Primitive.blue900)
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
        switch color {
        case .pink:
            NotebookPaper(.ruled)
                .frame(width: Self.size.width, height: NotebookPaper.naturalSize(.ruled).height)
        case .sky:
            NotebookPaper(.grid)
                .frame(width: Self.size.width, height: NotebookPaper.naturalSize(.grid).height)
                .clipped()
        case .yellow:
            Image("dish_card_pattern_yellow", bundle: .module)
                .resizable()
                .renderingMode(.original)
                .frame(width: Self.size.width, height: Self.yellowPatternHeight)
                .accessibilityHidden(true)
        }
    }
}

/// `Dish Card`의 `Color` 변형 (그림 Slot 종류와 상관없이 같은 타입).
public enum DishCardColor: CaseIterable, Sendable { case pink, yellow, sky }

public extension DishCard where Illustration == EmptyView {
    /// 그림 없이 이름 · 색만.
    init(_ name: String, color: Color) {
        self.init(name, color: color) { EmptyView() }
    }
}

#Preview("Dish Card") {
    HStack(spacing: DSSpacing.s4) {
        DishCard("채소볶음", color: .pink)
        DishCard("김치찌개", color: .yellow)
        DishCard("계란말이", color: .sky)
    }
    .padding()
}
