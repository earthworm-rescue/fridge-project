import SwiftUI
import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// 앱에 없는 재료 Etc 그림 크기 · 정리 카드 두 칸 위쪽 맞춤 (사용자 결정 2026-12-22).
@MainActor
@Suite("Unknown ingredient illustration")
struct UnknownIngredientIllustrationTests {
    @Test("선반: 앱에 없는 재료는 Etc 24×12 (배치 칸은 1×1 그대로), 앱 재료는 칸 크기 그대로")
    func shelfArt() throws {
        let unknown = ShelfItemView.art(ingredientKey: nil, ingredient: nil)
        #expect(unknown.asset == "etc")
        #expect(unknown.cell.points == CGSize(width: 24, height: 12))
        let milk = try #require(IngredientCatalog.bundled.ingredient(forKey: "milk"))
        let known = ShelfItemView.art(ingredientKey: "milk", ingredient: milk)
        #expect(known.asset == "milk" && known.cell == ShelfCellSize(width: milk.cellWidth, height: milk.cellHeight))
    }

    @Test("칸 상세: Etc는 다른 재료처럼 긴 변 52 → 52×26")
    func detailArt() {
        let cell = ShelfCellSize(width: IngredientCatalog.Unknown.cellWidth, height: IngredientCatalog.Unknown.cellHeight)
        let scale = IngredientItem<EmptyView>.illustrationSide / max(cell.points.width, cell.points.height)
        #expect(cell.points.width * scale == 52 && cell.points.height * scale == 26)
    }

    private func cardHeight(from: String, to: String) -> CGFloat {
        let card = TidyMoveCard(name: "우유", from: from, to: to, dots: []) { Color.clear.frame(width: 16, height: 32) }
            .frame(width: 272)
        return UIHostingController(rootView: card).sizeThatFits(in: CGSize(width: 272, height: 1000)).height
    }

    @Test("정리 카드: 두 칸 위쪽 맞춤, 높이는 그대로 (한 줄 124 · 한쪽 두 줄 +28)")
    func cardColumnsTopAligned() {
        #expect(TidyMoveCard<EmptyView>.columnAlignment == .top)
        #expect(TidyMoveCard<EmptyView>.arrowSide == 24)
        #expect(abs(cardHeight(from: "냉장>음료", to: "냉장>기타") - 124) < 0.5)
        #expect(abs(cardHeight(from: "냉장>유제품, 계란", to: "냉장>기타") - 152) < 0.5)
    }
}
