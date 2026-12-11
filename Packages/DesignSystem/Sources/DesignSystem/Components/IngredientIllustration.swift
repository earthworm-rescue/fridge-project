import SwiftUI
import UIKit

/// 재료 그림. 앱 번들에 `assetName` 이미지가 있으면 그 그림을, 없으면 자리 그림을 그려요.
/// (임시) 그림 파일을 아직 내보내지 않아서 자리 그림 = 회색(`Background.muted`) 둥근 사각형 + 이름 첫 글자.
/// 그림은 긴 변에 맞추고 가로 가운데 · 바닥에 붙여요.
///
/// 그림 에셋은 PNG 2x · 3x예요 (docs/assets-ingredients.md, 결정 2026-12-09 "재료 그림은 PNG + 카드용 그림").
/// - 선반: `<key>` — 칸 크기 그대로 그린 PNG.
/// - 카드: `Card/<key>` — 긴 변 `cardSide`(52pt)로 그린 PNG. `fitSide == cardSide`일 때 이걸 써서
///   작은 그림을 키우거나 큰 그림을 줄이지 않아요 (흐려지지 않게).
public struct IngredientIllustration: View {
    /// 카드(Selectable Card · Ingredient Item) 그림 정사각 한 변. `tools/export_ingredients.py`의 `CARD`와 같아야 해요.
    public static let cardSide: CGFloat = 52

    /// 카드 크기로 미리 그린 그림의 에셋 이름.
    public static func cardAssetName(_ assetName: String) -> String { "Card/" + assetName }

    let name: String
    let assetName: String?
    let cell: ShelfCellSize
    let fitSide: CGFloat?

    /// - Parameters:
    ///   - cell: 칸 크기 (24pt 단위).
    ///   - fitSide: 주면 그림을 이 정사각 안에 맞춰요 (카드는 52pt). 없으면 칸 크기 그대로.
    public init(name: String, assetName: String? = nil, cell: ShelfCellSize, fitSide: CGFloat? = nil) {
        self.name = name
        self.assetName = assetName
        self.cell = cell
        self.fitSide = fitSide
    }

    private var size: CGSize {
        let points = cell.points
        guard let fitSide else { return points }
        let scale = fitSide / max(points.width, points.height)
        return CGSize(width: points.width * scale, height: points.height * scale)
    }

    /// 번들에 있는 그림 이름. 카드 크기면 카드용 그림을 먼저 찾아요.
    private var resolvedAsset: String? {
        guard let assetName else { return nil }
        if fitSide == Self.cardSide {
            let card = Self.cardAssetName(assetName)
            if UIImage(named: card, in: .main, with: nil) != nil { return card }
        }
        return UIImage(named: assetName, in: .main, with: nil) != nil ? assetName : nil
    }

    public var body: some View {
        Group {
            if let asset = resolvedAsset {
                Image(asset, bundle: .main)
                    .resizable()
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: DSRadius.s1)
                    .fill(DSColor.Background.muted)
                    .overlay {
                        Text(String(name.prefix(1)))
                            .font(.system(size: min(size.width, size.height) * 0.45, weight: .medium))
                            .foregroundStyle(DSColor.Text.secondary)
                    }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

#Preview("Ingredient Illustration") {
    HStack(alignment: .bottom, spacing: DSSpacing.s2) {
        IngredientIllustration(name: "우유", cell: .init(width: 1, height: 2))
        IngredientIllustration(name: "무염버터", cell: .init(width: 2, height: 1))
        IngredientIllustration(name: "대파", cell: .init(width: 3, height: 1.5))
        IngredientIllustration(name: "두부", cell: .init(width: 1, height: 1))
        IngredientIllustration(name: "생수", cell: .init(width: 1.5, height: 3), fitSide: IngredientIllustration.cardSide)
    }
    .padding()
}
