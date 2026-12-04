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

    var body: some View {
        let points = cell.points
        let grow = max(0, (DSSize.s11 - min(points.width, points.height)) / 2)
        IngredientIllustration(name: item.displayName, assetName: item.ingredientKey, cell: cell)
            .rotationEffect(.degrees(ShelfTilt.degrees(for: item.ingredientKey ?? item.displayName)), anchor: .bottom)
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
