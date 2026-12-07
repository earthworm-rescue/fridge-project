import Testing
import UIKit
@testable import Fridge

@Suite("Ingredient seed")
struct IngredientCatalogTests {
    let catalog: IngredientCatalog

    init() throws {
        catalog = try IngredientCatalog.load(from: .main)
    }

    @Test("공간 4개, 칸 19개, 재료 232개 (재료 분류표 스펙)")
    func countsMatchSpec() {
        #expect(catalog.spaces.map(\.key) == ["fridge", "freezer", "pantry", "seasoning"])
        #expect(catalog.spaces.flatMap(\.compartments).count == 19)
        #expect(catalog.ingredients.count == 232)
    }

    @Test("모든 재료의 칸이 그 공간에 있어요")
    func compartmentsExist() {
        let valid = Set(catalog.spaces.flatMap { s in s.compartments.map { "\(s.key).\($0.key)" } })
        for item in catalog.ingredients {
            #expect(valid.contains("\(item.space).\(item.compartment)"), "\(item.key)")
        }
    }

    @Test("셀 크기는 0.5칸 단위, 1~3칸")
    func cellsFollowGrid() {
        for item in catalog.ingredients {
            #expect(item.cell.count == 2)
            for side in item.cell {
                #expect((1...3).contains(side) && (side * 2).rounded() == side * 2, "\(item.key) \(item.cell)")
            }
        }
    }
}

@Suite("Space icons")
struct SpaceIconTests {
    @Test("공간마다 탭 아이콘 그림이 앱에 있고 24×24 컬러 그림이에요", arguments: SpaceKey.allCases)
    func iconAssetExists(space: SpaceKey) throws {
        #expect(space.iconAsset == "icon_space_\(space.rawValue)")
        let image = try #require(UIImage(named: space.iconAsset, in: .main, with: nil))
        #expect(image.size == CGSize(width: 24, height: 24))
        #expect(image.renderingMode != .alwaysTemplate)
    }
}
