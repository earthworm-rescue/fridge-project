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

    @Test("열린 줄에서 되밀면 닫힌 자리(0)에서 멈춰요 — 반대쪽으로 안 넘어가요")
    func clampAtClosed() {
        // 삭제 열림(−38)에서 오른쪽으로 100 되밀기 → 0 (완료 쪽으로 안 나감).
        #expect(SwipeActionsMath.dragOffset(base: -38, translation: 100, leadingWidth: 66, trailingWidth: 38,
                                            clampsAtClosed: true) == 0)
        // 완료 열림(+66)에서 왼쪽으로 120 → 0.
        #expect(SwipeActionsMath.dragOffset(base: 66, translation: -120, leadingWidth: 66, trailingWidth: 38,
                                            clampsAtClosed: true) == 0)
        // 0 안쪽은 그대로 따라와요.
        #expect(SwipeActionsMath.dragOffset(base: -38, translation: 10, leadingWidth: 66, trailingWidth: 38,
                                            clampsAtClosed: true) == -28)
        // 닫힌 줄에서 시작하면 양쪽 다 돼요.
        #expect(SwipeActionsMath.dragOffset(base: 0, translation: -20, leadingWidth: 66, trailingWidth: 38,
                                            clampsAtClosed: false) == -20)
    }

    /// 식단표 값: 완료 버튼 58 · 내용 66 밀림, 삭제 버튼 61 · 내용 38 밀림.
    private let complete = SwipeActionsMath.Side(button: 58, reveal: 66)
    private let delete = SwipeActionsMath.Side(button: 61, reveal: 38)

    private func settle(from edge: SwipeActionsEdge? = nil, _ offset: CGFloat, v: CGFloat = 0) -> SwipeActionsEdge? {
        SwipeActionsMath.settle(from: edge, offset: offset, velocity: v, leading: complete, trailing: delete)
    }

    @Test("닫힌 줄: 조금 밀고 떼면 닫힌 채, 버튼 폭 절반이면 열려요")
    func openByDistance() {
        #expect(settle(12) == nil)
        #expect(settle(-12) == nil)
        #expect(settle(-12, v: -58) == nil) // 시뮬레이터: 손가락 22pt를 천천히 — 예전엔 예상 자리 −23.6으로 열렸어요
        #expect(settle(-20) == nil) // 예전 값(내용 밀림 38의 절반 19)이면 열렸어요.
        #expect(settle(28) == nil)
        #expect(settle(29) == .leading)     // 58 × 0.5
        #expect(settle(-30) == nil)
        #expect(settle(-30.5) == .trailing) // 61 × 0.5
        #expect(settle(-20, v: -200) == nil) // 빠르기가 400 아래면 거리로만
    }

    @Test("닫힌 줄: 빠르게 튕기면 짧아도 열리지만, 살짝 스친 건 안 열려요")
    func openByFling() {
        #expect(settle(-10, v: -400) == .trailing)
        #expect(settle(-14, v: -437) == .trailing) // 시뮬레이터: 손가락 32pt를 0.08초에 튕김
        #expect(settle(16, v: 500) == .leading)
        #expect(settle(-8, v: -900) == nil)       // 거리 10 미만
        #expect(settle(-16, v: -399) == nil)
        // 멀리 밀었어도 반대로 빠르게 되돌리며 떼면 닫혀요.
        #expect(settle(-36, v: 450) == nil)
    }

    @Test("열린 줄: 조금 되밀거나 되튕기면 닫히고, 반대쪽은 안 열려요")
    func close() {
        // 삭제 열림(−38): 되민 거리 ≥ 61 × 0.15 = 9.15
        #expect(settle(from: .trailing, -38) == .trailing)
        #expect(settle(from: .trailing, -30) == .trailing)
        #expect(settle(from: .trailing, -28) == nil)
        #expect(settle(from: .trailing, -26, v: 51) == nil) // 시뮬레이터: 손가락 22pt를 천천히 되밀기
        #expect(settle(from: .trailing, -34, v: 300) == nil) // 되튕기기
        #expect(settle(from: .trailing, -37, v: 900) == .trailing) // 4 미만은 떨림
        #expect(settle(from: .trailing, -60, v: -500) == .trailing) // 더 밀면 그대로
        // 0까지 되밀어도(빠르게 오른쪽으로) 완료 쪽은 안 열려요.
        #expect(settle(from: .trailing, 0, v: 1200) == nil)
        // 완료 열림(+66): 되민 거리 ≥ 58 × 0.15 = 8.7
        #expect(settle(from: .leading, 58) == .leading)
        #expect(settle(from: .leading, 56) == nil)
        #expect(settle(from: .leading, 0, v: -1200) == nil)
    }

    @Test("막힌 쪽은 열리지 않아요")
    func blockedSide() {
        #expect(SwipeActionsMath.settle(from: nil, offset: 200, velocity: 800, leading: nil, trailing: delete) == nil)
        #expect(SwipeActionsMath.settle(from: nil, offset: -200, velocity: -800, leading: complete, trailing: nil) == nil)
    }
}
