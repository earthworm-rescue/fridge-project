import CoreGraphics
import Testing
@testable import DesignSystem

@Suite("Tab bar")
struct TabBarTests {
    @Test("선택 알약 위치 = 순서 × 72pt (Figma 항목 80 − 겹침 8), 폭 84")
    func selectionOffset() {
        #expect(TabBar<Int>.selectionOffset(index: 0) == 0)
        #expect(TabBar<Int>.selectionOffset(index: 1) == 72)
        #expect(TabBar<Int>.selectionOffset(index: 2) == 144)
        #expect(TabBar<Int>.itemWidth + TabBar<Int>.selectionOutset * 2 == 84)
    }
}
