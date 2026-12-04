import SwiftUI
import UIKit

/// 재료 그림. 앱 번들에 `assetName` 이미지가 있으면 그 그림을, 없으면 자리 그림을 그려요.
/// (임시) 그림 파일을 아직 내보내지 않아서 자리 그림 = 회색(`Background.muted`) 둥근 사각형 + 이름 첫 글자.
/// 그림은 긴 변에 맞추고 가로 가운데 · 바닥에 붙여요.
public struct IngredientIllustration: View {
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

    public var body: some View {
        Group {
            if let assetName, UIImage(named: assetName, in: .main, with: nil) != nil {
                Image(assetName, bundle: .main)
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
        IngredientIllustration(name: "생수", cell: .init(width: 1.5, height: 3), fitSide: 52)
    }
    .padding()
}
