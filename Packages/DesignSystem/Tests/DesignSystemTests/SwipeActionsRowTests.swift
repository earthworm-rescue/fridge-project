import CoreGraphics
import Testing
@testable import DesignSystem

/// 줄 밀기 틀 계산 (`SwipeActionsMath`) — 식단표 줄 밀기 (Figma `1647:40597` · `1648:41484`, 사용자 결정 2026-12-12).
@Suite("Swipe actions row")
struct SwipeActionsRowTests {
    @Test("쉬는 자리: 왼쪽 열림 +폭, 오른쪽 열림 −폭, 닫힘 0")
    func rest() {
        #expect(SwipeActionsMath.restOffset(.leading, leadingWidth: 67, trailingWidth: 38) == 67)
        #expect(SwipeActionsMath.restOffset(.trailing, leadingWidth: 67, trailingWidth: 38) == -38)
        #expect(SwipeActionsMath.restOffset(nil, leadingWidth: 67, trailingWidth: 38) == 0)
    }

    @Test("끄는 자리: 폭까지는 그대로, 넘으면 덜 따라오고, 막힌 쪽은 0")
    func drag() {
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: 40, leadingWidth: 67, trailingWidth: 38) == 40)
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: 107, leadingWidth: 67, trailingWidth: 38)
                == 67 + 40 * SwipeActionsMath.overshootResistance)
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: -78, leadingWidth: 67, trailingWidth: 38)
                == -38 - 40 * SwipeActionsMath.overshootResistance)
        // 다 만든 줄: 오른쪽 밀기(왼쪽 버튼) 막힘.
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: 50, leadingWidth: nil, trailingWidth: 38) == 0)
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: -50, leadingWidth: 67, trailingWidth: nil) == 0)
        // 열린 자리에서 다시 끌기.
        #expect(SwipeActionsMath.dragOffset(base: -38, translation: 20, leadingWidth: 67, trailingWidth: 38) == -18)
    }

    @Test("손을 떼면: 예상 자리가 절반을 넘은 쪽으로 열고, 아니면 닫혀요 · 막힌 쪽은 안 열려요")
    func settle() {
        #expect(SwipeActionsMath.settle(predictedOffset: 40, leadingWidth: 67, trailingWidth: 38) == .leading)
        #expect(SwipeActionsMath.settle(predictedOffset: 30, leadingWidth: 67, trailingWidth: 38) == nil)
        #expect(SwipeActionsMath.settle(predictedOffset: -20, leadingWidth: 67, trailingWidth: 38) == .trailing)
        #expect(SwipeActionsMath.settle(predictedOffset: -10, leadingWidth: 67, trailingWidth: 38) == nil)
        #expect(SwipeActionsMath.settle(predictedOffset: 200, leadingWidth: nil, trailingWidth: 38) == nil)
    }
}
