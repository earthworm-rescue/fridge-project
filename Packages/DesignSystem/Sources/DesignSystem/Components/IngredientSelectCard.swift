import SwiftUI

/// `Selectable Card` — 재료 추가 화면 카드 (60×90, 이름 두 줄이면 110).
/// 그림 영역 60×60 안에 52pt 정사각에 맞춘 그림, 아래 이름 16pt.
public struct IngredientSelectCard: View {
    /// Figma variant
    public enum State: Sendable { case `default`, selected, added }

    let name: String
    let assetName: String?
    let cell: ShelfCellSize
    let state: State
    let action: () -> Void

    public init(name: String, assetName: String?, cell: ShelfCellSize, state: State, action: @escaping () -> Void) {
        self.name = name
        self.assetName = assetName
        self.cell = cell
        self.state = state
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: DSSpacing.s1) {
                IngredientIllustration(name: name, assetName: assetName, cell: cell, fitSide: 52)
                    .frame(width: 60, height: 60)
                    .background(RoundedRectangle(cornerRadius: DSRadius.s3).fill(background))
                    .overlay(RoundedRectangle(cornerRadius: DSRadius.s3).strokeBorder(border, lineWidth: DSBorderWidth.s2))
                VStack(spacing: 0) {
                    ForEach(Self.lines(for: name), id: \.self) { line in
                        Text(line)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(DSColor.Text.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .truncationMode(.tail)
                    }
                }
                // 이름은 카드 폭(60) 안에서만 — 옆 카드 이름과 붙지 않게 (QA N1)
                .frame(width: 60)
            }
            .opacity(state == .added ? 0.4 : 1)
            .frame(width: 60, alignment: .top)
            .frame(minHeight: 90, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        .disabled(state == .added)
        .accessibilityLabel(name)
        .accessibilityValue(state == .added ? "이미 있어요" : "")
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }

    /// 낱말 중간에서 줄을 바꾸지 않아요: 띄어쓰기가 있으면 첫 낱말 / 나머지 두 줄,
    /// 없으면 한 줄. 줄이 넓으면 글자를 줄여 맞춰요.
    static func lines(for name: String) -> [String] {
        let words = name.split(separator: " ").map(String.init)
        guard words.count > 1 else { return [name] }
        return [words[0], words.dropFirst().joined(separator: " ")]
    }

    private var background: Color {
        switch state {
        case .default: .clear
        case .selected: DSColor.Background.accentSubtle
        case .added: DSColor.Primitive.cyan100
        }
    }

    private var border: Color {
        switch state {
        case .default: .clear
        case .selected: DSColor.Border.selected
        case .added: DSColor.Border.added
        }
    }
}

#Preview("Ingredient Select Card") {
    HStack(alignment: .top, spacing: DSSpacing.s1) {
        IngredientSelectCard(name: "생수", assetName: nil, cell: .init(width: 1.5, height: 3), state: .default) {}
        IngredientSelectCard(name: "콜라", assetName: nil, cell: .init(width: 1, height: 2), state: .selected) {}
        IngredientSelectCard(name: "제로 사이다", assetName: nil, cell: .init(width: 1, height: 2), state: .added) {}
        IngredientSelectCard(name: "탄산수", assetName: nil, cell: .init(width: 1, height: 1), state: .default) {}
    }
    .padding()
}
