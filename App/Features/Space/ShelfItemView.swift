import SwiftUI
import DesignSystem

/// 선반 위 재료 그림 하나. 그림만 기울이고, 선택 표시와 터치 영역은 셀 기준으로 똑바로 둬요.
/// 셀이 44pt보다 작으면 터치 영역을 셀 둘레로 넓혀요.
struct ShelfItemView: View {
    let item: OwnedItem
    let isSelected: Bool
    let onTap: () -> Void

    private var cell: ShelfCellSize {
        ShelfCellSize(width: item.ingredient?.cellWidth ?? 1, height: item.ingredient?.cellHeight ?? 1)
    }

    /// 그림 에셋 · 그림 크기(칸 단위): 앱 재료는 칸 크기 그대로. 앱에 없는 재료는 Etc 그림 24×12를 1×1 칸 아래에
    /// (선반 바닥 정렬 규칙 — `ShelfLayout` "한 줄 안에서는 아랫변을 맞춰요", 결정 2026-12-22).
    static func art(ingredientKey: String?, ingredient: IngredientCatalog.Ingredient?) -> (asset: String?, cell: ShelfCellSize) {
        guard let ingredient else {
            return (IngredientCatalog.Unknown.assetName,
                    ShelfCellSize(width: IngredientCatalog.Unknown.shelfArtWidth, height: IngredientCatalog.Unknown.shelfArtHeight))
        }
        return (ingredientKey, ShelfCellSize(width: ingredient.cellWidth, height: ingredient.cellHeight))
    }

    private var art: some View {
        let art = Self.art(ingredientKey: item.ingredientKey, ingredient: item.ingredient)
        return IngredientIllustration(name: item.displayName, assetName: art.asset, cell: art.cell)
    }

    var body: some View {
        let points = cell.points
        let grow = max(0, (DSSize.s11 - min(points.width, points.height)) / 2)
        let tilt = ShelfTilt.degrees(for: item.ingredientKey ?? item.displayName)
        art
            .frame(width: points.width, height: points.height, alignment: .bottom)
            // 기울여도 셀 안에 들어가게 줄이고 가운데를 축으로 돌려요 (QA B7).
            .scaleEffect(ShelfTilt.fitScale(width: points.width, height: points.height, degrees: tilt))
            .rotationEffect(.degrees(tilt))
            .frame(width: points.width, height: points.height)
            .overlay { if isSelected { SelectionCorners() } }
            .contentShape(Rectangle().inset(by: -grow))
            .onTapGesture(perform: onTap)
            .accessibilityElement()
            .accessibilityLabel(item.accessibilityText)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { onTap() }
    }
}
