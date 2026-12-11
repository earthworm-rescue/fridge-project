import Testing
@testable import Fridge

@Suite("Space sheet arrangement")
struct CompartmentArrangementTests {
    @Test("공간마다 카탈로그의 칸이 모두 한 번씩 화면에 있어요", arguments: SpaceKey.allCases)
    func everyCompartmentShownOnce(space: SpaceKey) {
        let catalogKeys = IngredientCatalog.bundled.space(space.rawValue)?.compartments.map(\.key) ?? []
        let shown = CompartmentArrangement.allKeys(for: space)
        #expect(shown.count == catalogKeys.count)
        #expect(Set(shown) == Set(catalogKeys))
    }

    @Test("줄 순서가 기능 명세 4-4 표와 같아요")
    func rowOrder() {
        #expect(CompartmentArrangement.rows(for: .fridge) == [["dairyEgg"], ["meatFish"], ["others"], ["vegetablesFruit"]])
        #expect(CompartmentArrangement.rows(for: .freezer).first == ["snacksIce", "riceBread"])
        #expect(CompartmentArrangement.rows(for: .pantry).first == ["snacksTea", "driedSeafood"])
        #expect(CompartmentArrangement.rows(for: .seasoning).flatMap { $0 }
                == ["pastesSauces", "soySauceOilVinegar", "powdersSpices", "sweetenersSyrups"])
    }

    @Test("장면 표시 개수: 좁은 칸 6, 넓은 칸 10, 음료 6 (임시)")
    func visibleLimits() {
        #expect(CompartmentArrangement.visibleLimit(space: .fridge, compartment: "dairyEgg") == 6)
        #expect(CompartmentArrangement.visibleLimit(space: .fridge, compartment: "drinks") == 6)
        #expect(CompartmentArrangement.visibleLimit(space: .fridge, compartment: "others") == 10)
        #expect(CompartmentArrangement.visibleLimit(space: .freezer, compartment: "snacksIce") == 6)
        #expect(CompartmentArrangement.visibleLimit(space: .freezer, compartment: "readyMeals") == 10)
    }

    @Test("실온 · 양념만 카드 없이 벽지 + 선반 판 (Figma 648:7817 · 648:12471), 냉장 · 냉동은 카드")
    func plankShelvesOnlyForPantryAndSeasoning() {
        #expect(SpaceKey.pantry.usesPlankShelves)
        #expect(SpaceKey.seasoning.usesPlankShelves)
        #expect(!SpaceKey.fridge.usesPlankShelves)
        #expect(!SpaceKey.freezer.usesPlankShelves)
    }
}
