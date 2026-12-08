import Testing
@testable import Fridge
import DesignSystem

@Suite("재료 추가 · 고른 재료")
struct IngredientPicksTests {
    @Test("고른 순서를 지켜요")
    func keepsPickOrder() {
        var picks = IngredientPicks()
        picks.toggle("sliced_cheese")
        picks.toggle("egg")
        picks.toggle("strawberry_milk")
        #expect(picks.keys == ["sliced_cheese", "egg", "strawberry_milk"])
    }

    @Test("다시 누르면 빠지고, 또 고르면 맨 뒤로 가요")
    func repickGoesToEnd() {
        var picks = IngredientPicks(["sliced_cheese", "egg", "milk"])
        picks.toggle("sliced_cheese")
        #expect(picks.keys == ["egg", "milk"])
        picks.toggle("sliced_cheese")
        #expect(picks.keys == ["egg", "milk", "sliced_cheese"])
    }

    @Test("같은 키는 한 번만 들어가요")
    func noDuplicates() {
        let picks = IngredientPicks(["egg", "egg", "milk"])
        #expect(picks.keys == ["egg", "milk"])
        #expect(picks.count == 2)
    }

    @Test("개수와 버튼 글자: 0개 \"추가하기\", 1개 이상 \"N개 추가하기\"")
    func countAndTitle() {
        var picks = IngredientPicks()
        #expect(picks.count == 0)
        #expect(picks.isEmpty)
        #expect(picks.addButtonTitle == "추가하기")
        picks.toggle("egg")
        #expect(picks.addButtonTitle == "1개 추가하기")
        picks.toggle("milk")
        #expect(picks.count == 2)
        #expect(picks.addButtonTitle == "2개 추가하기")
        for key in (0..<15).map({ "k\($0)" }) { picks.toggle(key) }
        #expect(picks.addButtonTitle == "17개 추가하기")
    }

    @Test("초기화하면 모두 풀려요")
    func clearRemovesAll() {
        var picks = IngredientPicks(["egg", "milk"])
        picks.clear()
        #expect(picks.isEmpty)
        #expect(picks.addButtonTitle == "추가하기")
    }

    @Test("칩 ✕로 빼면 그 재료만 빠지고 나머지 순서는 그대로예요")
    func unpickFromChip() {
        var picks = IngredientPicks(["sliced_cheese", "egg", "strawberry_milk", "king_oyster_mushroom"])
        picks.unpick("egg")
        #expect(picks.keys == ["sliced_cheese", "strawberry_milk", "king_oyster_mushroom"])
        #expect(picks.addButtonTitle == "3개 추가하기")
        picks.unpick("not_picked") // 없는 키는 아무 일 없음
        #expect(picks.count == 3)
        for key in picks.keys { picks.unpick(key) }
        #expect(picks.isEmpty) // 칩 줄이 숨겨지는 조건
    }

    @Test("주황 점: 고른 재료가 있는 공간만, 다 빼면 꺼져요")
    func dotSpaces() throws {
        let catalog = IngredientCatalog.bundled
        let fridgeKey = try #require(catalog.ingredients.first { $0.space == "fridge" }).key
        let freezerKey = try #require(catalog.ingredients.first { $0.space == "freezer" }).key
        var picks = IngredientPicks()
        #expect(picks.spaceKeys(in: catalog).isEmpty)
        picks.toggle(fridgeKey)
        picks.toggle(freezerKey)
        #expect(picks.spaceKeys(in: catalog) == ["fridge", "freezer"])
        picks.unpick(fridgeKey)
        #expect(picks.spaceKeys(in: catalog) == ["freezer"])
        picks.clear()
        #expect(picks.spaceKeys(in: catalog).isEmpty)
    }

    @Test("칩 ✕ 누르는 영역: 칩 줄 ScrollView 높이가 44pt 이상이라 잘리지 않아요 (QA 2026-12-07)")
    @MainActor
    func chipRemoveHitAreaFits() {
        let inset = AddIngredientView.chipRowHitInset
        #expect(inset >= 0)
        #expect(Chip.rowHeight + 2 * inset >= DSSize.s11) // 스크롤 영역 높이 ≥ 44
        #expect(Chip.rowHeight == DSSize.s7) // 보이는 줄 높이는 28 그대로
    }
}
