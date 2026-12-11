import SwiftUI

/// `Selectable Card` — 재료 추가 화면 카드 (60×90, 이름 두 줄이면 110).
/// 그림 영역 60×60 안 52pt 그림 자리에 맞춘 그림(세로 · 가로 가운데), 아래 이름 16pt.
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
            // Figma `Selectable Card` 1091:5303 — 세로 여백 4, 그림 영역과 이름 사이 2.
            VStack(spacing: DSSpacing.s0_5) {
                // `Illustration Area` 60×60, 안쪽 여백 4 → 그림 자리 52×52. 그림은 자리 안 가로 · 세로 가운데
                // (Figma `Selectable Card`, 2026-12-11 사용자 결정 — `IngredientIllustration.cardArtFrame`).
                IngredientIllustration(name: name, assetName: assetName, cell: cell, fitSide: IngredientIllustration.cardSide)
                    .frame(width: IngredientIllustration.cardSide, height: IngredientIllustration.cardSide, alignment: .center)
                    .padding(DSSpacing.s1)
                VStack(spacing: 0) {
                    ForEach(Self.lines(for: name), id: \.self) { line in
                        Text(line)
                            .dsFont(DSFont.body)
                            .foregroundStyle(DSColor.Text.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .truncationMode(.tail)
                    }
                }
                // 이름은 카드 폭(60) 안에서만 — 옆 카드 이름과 붙지 않게 (QA N1)
                .frame(width: 60)
            }
            // Added: 그림 · 글자 40% (스펙 · Figma 설명). 테두리 · 체크는 흐리지 않아요.
            .opacity(state == .added ? 0.4 : 1)
            .padding(.vertical, DSSpacing.s1)
            .frame(width: 60, alignment: .top)
            .frame(minHeight: 90, alignment: .top)
            // 바탕은 늘 흰색(투명), 테두리는 이름까지 카드 전체를 감싸요.
            .overlay {
                RoundedRectangle(cornerRadius: DSRadius.s2)
                    .strokeBorder(border, lineWidth: DSBorderWidth.s1)
            }
            .overlay(alignment: .topTrailing) {
                if let badge = tint(for: state) {
                    CheckBadge(fill: badge)
                        .padding(.top, DSSpacing.s1)
                        .padding(.trailing, DSSpacing.s1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        // Added도 눌려요 — 고르지는 않고, 화면이 "이미 추가한 재료예요." 토스트를 띄워요 (Figma 1116:25054).
        .accessibilityLabel(name)
        .accessibilityValue(state == .added ? "이미 있어요" : "") // 스펙 kitchen-space.md 5장
        .accessibilityAddTraits(state == .selected ? .isSelected : [])
    }

    /// 낱말 중간에서 줄을 바꾸지 않아요: 띄어쓰기가 있으면 첫 낱말 / 나머지 두 줄,
    /// 없으면 한 줄. 줄이 넓으면 글자를 줄여 맞춰요.
    static func lines(for name: String) -> [String] {
        let words = name.split(separator: " ").map(String.init)
        guard words.count > 1 else { return [name] }
        return [words[0], words.dropFirst().joined(separator: " ")]
    }

    private var border: Color { tint(for: state) ?? .clear }

    /// 테두리 · 체크 배지 색. Default는 없음.
    private func tint(for state: State) -> Color? {
        switch state {
        case .default: nil
        case .selected: DSColor.Border.selected
        case .added: DSColor.Border.added
        }
    }
}

/// `Selectable Card`의 `Check` — 12pt 원 + 흰 체크 (Figma 벡터 좌표 그대로, 선 0.75).
private struct CheckBadge: View {
    let fill: Color

    var body: some View {
        ZStack {
            Circle().fill(fill)
            CheckMark()
                .stroke(DSColor.Icon.inverse,
                        style: StrokeStyle(lineWidth: 0.75, lineCap: .round, lineJoin: .round))
        }
        .frame(width: DSSize.s3, height: DSSize.s3)
        .accessibilityHidden(true)
    }

    /// 12×12 기준 `M4.2 6.015 L5.486 7.5 L7.8 4.5`.
    private struct CheckMark: Shape {
        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 12, sy = rect.height / 12
            var path = Path()
            path.move(to: CGPoint(x: 4.2 * sx, y: 6.01525 * sy))
            path.addLine(to: CGPoint(x: 5.48571 * sx, y: 7.5 * sy))
            path.addLine(to: CGPoint(x: 7.8 * sx, y: 4.5 * sy))
            return path
        }
    }
}

#Preview("Ingredient Select Card") {
    // Figma `Selectable Card` 1091:5303 — Default / Selected(분홍 테두리 + 체크) / Added(하늘색 테두리 + 체크, 40%)
    HStack(alignment: .top, spacing: DSSpacing.s1) {
        IngredientSelectCard(name: "생수", assetName: nil, cell: .init(width: 1.5, height: 3), state: .default) {}
        IngredientSelectCard(name: "콜라", assetName: nil, cell: .init(width: 1, height: 2), state: .selected) {}
        IngredientSelectCard(name: "제로 사이다", assetName: nil, cell: .init(width: 1, height: 2), state: .added) {}
        IngredientSelectCard(name: "탄산수", assetName: nil, cell: .init(width: 1, height: 1), state: .default) {}
        IngredientSelectCard(name: "모짜렐라 치즈", assetName: nil, cell: .init(width: 1, height: 1), state: .selected) {}
    }
    .padding()
}
