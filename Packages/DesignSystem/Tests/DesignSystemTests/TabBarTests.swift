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

    @Test("켜짐 아이콘은 알약이 아이콘을 다 덮을 때만 (± 1/3칸), 지나가는 사이 항목은 안 켜짐")
    func iconFollowsPill() {
        #expect(TabBar<Int>.isIconOn(index: 2, pillPosition: 2, lit: true))
        #expect(TabBar<Int>.isIconOn(index: 2, pillPosition: 2 - 1.0 / 3.0, lit: true))
        #expect(!TabBar<Int>.isIconOn(index: 2, pillPosition: 1.5, lit: true))
        #expect(!TabBar<Int>.isIconOn(index: 0, pillPosition: 0.5, lit: true))
        #expect(!TabBar<Int>.isIconOn(index: 1, pillPosition: 1, lit: false))
        // 알약 84pt가 아이콘 36pt를 다 덮는 끝 = 24pt 어긋남 = 1/3칸
        #expect(abs(TabBar<Int>.selectionOffset(position: 1.0 / 3.0) - 24) < 0.0001)
    }

    @Test("밤 탭 바: 선택 알약 gray/700, 낮은 흰색")
    func nightSelectionColor() {
        #expect(TabBarStyle.night.selectionColor == DSColor.Primitive.gray700)
        #expect(TabBarStyle.standard.selectionColor == DSColor.Background.default)
    }
}

@Suite("Space tab bar underline")
struct SpaceTabBarIndicatorTests {
    let widths: [CGFloat] = [110, 110, 110, 110]

    @Test("탭 위에 있으면 그 탭 아래 그대로", arguments: 0..<4)
    func onTab(index: Int) {
        let frame = SpaceTabBar<Int>.indicatorFrame(position: CGFloat(index), tabWidths: widths)
        #expect(frame.x == CGFloat(index) * 110)
        #expect(frame.width == 110)
    }

    @Test("두 탭 사이는 끈 만큼 섞어요")
    func between() {
        let frame = SpaceTabBar<Int>.indicatorFrame(position: 1.25, tabWidths: widths)
        #expect(abs(frame.x - 137.5) < 0.0001)
        #expect(frame.width == 110)
    }

    @Test("폭이 다른 탭 사이에서는 폭도 섞어요")
    func widthInterpolates() {
        let frame = SpaceTabBar<Int>.indicatorFrame(position: 0.5, tabWidths: [100, 200])
        #expect(frame.x == 50)
        #expect(frame.width == 150)
    }

    @Test("양 끝을 넘으면(고무줄) 끝 탭에 멈춰요")
    func clampsAtEnds() {
        #expect(SpaceTabBar<Int>.indicatorFrame(position: -0.4, tabWidths: widths).x == 0)
        #expect(SpaceTabBar<Int>.indicatorFrame(position: 3.4, tabWidths: widths).x == 330)
        #expect(SpaceTabBar<Int>.indicatorFrame(position: 3.4, tabWidths: widths).width == 110)
    }

    @Test("탭이 없으면 0")
    func empty() {
        let frame = SpaceTabBar<Int>.indicatorFrame(position: 1, tabWidths: [])
        #expect(frame.x == 0 && frame.width == 0)
    }
}
