import SwiftUI

/// `Category Card` — 칸 카드. 위에 칸 뱃지, 아래 선반(Slot).
/// 배경 `Background.card`, 모서리 20, 안쪽 여백 8, 세로 간격 8. 선반은 카드 밖으로 넘치지 않게 잘라요.
public struct CompartmentCard<Shelf: View>: View {
    let title: String
    let count: Int
    let onBadgeTap: (() -> Void)?
    let shelf: Shelf

    public init(title: String, count: Int, onBadgeTap: (() -> Void)? = nil, @ViewBuilder shelf: () -> Shelf) {
        self.title = title
        self.count = count
        self.onBadgeTap = onBadgeTap
        self.shelf = shelf()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            CompartmentBadge(title: title, count: count, action: onBadgeTap)
                .frame(height: DSSize.s8)
            shelf
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(DSSpacing.s2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: DSRadius.s5).fill(DSColor.Background.card))
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.s5))
    }
}

#Preview("Compartment Card") {
    CompartmentCard(title: "유제품·계란", count: 3) {
        ShelfLayout {
            IngredientIllustration(name: "우유", cell: .init(width: 1, height: 2)).shelfCell(1, 2)
            IngredientIllustration(name: "무염버터", cell: .init(width: 2, height: 1)).shelfCell(2, 1)
            IngredientIllustration(name: "계란", cell: .init(width: 2, height: 1)).shelfCell(2, 1)
        }
    }
    .frame(width: 239, height: 157)
    .padding()
}
