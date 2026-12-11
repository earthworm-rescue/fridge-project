import SwiftUI

/// `Ingredient Item` (Figma `1059:1887`) — 칸 상세의 재료 하나.
/// 위아래 여백 8, 세로 간격 4: [그림 영역(정사각, 폭 꽉) + 이름 `Round/Body`] → `Status Tag`(Show status).
/// 그림은 Slot이에요 (52pt 정사각에 맞춰 넣어요, `IngredientIllustration(fitSide:)`).
/// State `Selected`는 그림 영역 네 모서리에 분홍 꺾쇠 12pt (`rose400`, 굵기 1, 모서리 4).
/// 전체가 하나의 버튼이고, VoiceOver는 "이름, 양 단계" (양이 없으면 이름만).
/// 높이를 더 받으면(격자에서 같은 줄의 이름이 두 줄일 때) 태그는 아래 끝에 붙어 그 줄 태그가 한 줄로 맞아요.
public struct IngredientItem<Illustration: View>: View {
    let name: String
    let status: QuantityLevel?
    let isSelected: Bool
    let action: () -> Void
    let illustration: Illustration

    /// 그림을 맞추는 정사각 한 변 (Figma Slot 52pt — 재료 추가 카드와 같은 값).
    public static var illustrationSide: CGFloat { IngredientIllustration.cardSide }

    /// - Parameter status: 양 단계. nil이면 태그가 없어요 (양념, Figma `Show status` 끔).
    public init(name: String, status: QuantityLevel?, isSelected: Bool = false,
                action: @escaping () -> Void, @ViewBuilder illustration: () -> Illustration) {
        self.name = name
        self.status = status
        self.isSelected = isSelected
        self.action = action
        self.illustration = illustration()
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    // 그림 영역: 폭 꽉 채운 정사각(Figma 69×69), 가운데에 52pt Slot
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .overlay {
                            // 52pt Slot 안 가로 · 세로 가운데 (Selectable Card와 같게)
                            illustration
                                .frame(width: Self.illustrationSide, height: Self.illustrationSide, alignment: .center)
                        }
                        .overlay {
                            if isSelected {
                                SelectionCorners.CornersShape(arm: DSSize.s3, radius: DSRadius.s1)
                                    .stroke(DSColor.Primitive.rose400,
                                            style: StrokeStyle(lineWidth: DSBorderWidth.s1, lineCap: .round, lineJoin: .round))
                            }
                        }
                    Text(name)
                        .dsFont(DSFont.body)
                        .foregroundStyle(DSColor.Text.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity)
                }
                if let status {
                    Spacer(minLength: DSSpacing.s1) // Figma 간격 4, 높이가 남으면 태그를 아래로
                    StatusTag(level: status)
                }
            }
            .padding(.vertical, DSSpacing.s2)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.map { "\(name), \($0.label)" } ?? name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview("Ingredient Item") {
    HStack(alignment: .top, spacing: DSSpacing.s1) {
        IngredientItem(name: "가염버터", status: .plenty, action: {}) {
            IngredientIllustration(name: "가염버터", cell: .init(width: 2, height: 1), fitSide: 52)
        }
        IngredientItem(name: "가염버터", status: .plenty, isSelected: true, action: {}) {
            IngredientIllustration(name: "가염버터", cell: .init(width: 2, height: 1), fitSide: 52)
        }
        IngredientItem(name: "치즈", status: .normal, action: {}) {
            IngredientIllustration(name: "치즈", cell: .init(width: 1.5, height: 1.5), fitSide: 52)
        }
        IngredientItem(name: "우유", status: .low, action: {}) {
            IngredientIllustration(name: "우유", cell: .init(width: 1, height: 2), fitSide: 52)
        }
        IngredientItem(name: "홀그레인 머스터드", status: nil, action: {}) {
            IngredientIllustration(name: "홀그레인 머스터드", cell: .init(width: 1.5, height: 1.5), fitSide: 52)
        }
    }
    .frame(width: 362)
    .padding()
}
