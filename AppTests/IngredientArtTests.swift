import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// 재료 그림 에셋 (docs/assets-ingredients.md, 결정 2026-12-09 "재료 그림은 PNG + 카드용 그림").
@Suite("Ingredient art")
struct IngredientArtTests {
    let catalog: IngredientCatalog

    init() throws {
        catalog = try IngredientCatalog.load(from: .main)
    }

    /// 그림 있는 재료는 선반용 · 카드용 PNG가 있고, 점 크기가 칸 크기 · 카드 크기(긴 변 52pt)와 맞아요.
    /// (Debug 빌드는 실행 기기 배율 그림만 넣어서, 지금 기기 배율 하나만 봐요. 2x · 3x 파일은 내보내기 스크립트가 만들어요.)
    @Test("그림 있는 재료는 선반용 · 카드용 PNG가 있고 크기가 맞아요")
    func shelfAndCardImages() throws {
        let side = IngredientIllustration.cardSide
        for item in catalog.ingredients where item.asset != nil {
            let shelf = try #require(UIImage(named: item.key, in: .main, with: nil), "\(item.key)")
            #expect(shelf.size == CGSize(width: item.cellWidth * 24, height: item.cellHeight * 24), "\(item.key)")
            #expect(shelf.isSymbolImage == false && shelf.scale > 1, "\(item.key)")

            let card = try #require(UIImage(named: IngredientIllustration.cardAssetName(item.key), in: .main, with: nil), "\(item.key)")
            let fit = side / max(item.cellWidth, item.cellHeight) / 24
            let px = (w: (item.cellWidth * 24 * fit * card.scale).rounded(), h: (item.cellHeight * 24 * fit * card.scale).rounded())
            #expect(card.size.width * card.scale == px.w && card.size.height * card.scale == px.h, "\(item.key) \(card.size)")
        }
    }

    @Test("그림 없는 재료 5개는 에셋이 없어요 (회색 자리 그림)")
    func missingArtKeepsPlaceholder() {
        let missing = catalog.ingredients.filter { $0.asset == nil }
        #expect(Set(missing.map(\.key)) == ["sparkling_water", "kimchi", "tofu", "konjac", "rice_cake"])
        for item in missing {
            #expect(UIImage(named: item.key, in: .main, with: nil) == nil, "\(item.key)")
            #expect(UIImage(named: IngredientIllustration.cardAssetName(item.key), in: .main, with: nil) == nil, "\(item.key)")
        }
    }
}
