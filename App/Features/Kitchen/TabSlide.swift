import SwiftUI
import DesignSystem

/// 탭을 바꿀 때 새 화면이 옆에서 아주 살짝, 빠르게 밀려 들어와요 (2026-12-28 사용자 "오늘의집, 카카오톡 탭 간 전환 처럼").
/// 화면 내용만 움직이고 탭 바와 토스트는 그대로예요. 동작 줄이기에서는 없어요. 값은 폰에서 맞춰요.
enum TabSlideTuning {
    /// 새 화면이 시작하는 거리.
    static let distance: CGFloat = DSSpacing.s6
    static let duration: TimeInterval = 0.2

    /// 새 화면이 시작하는 x — 오른쪽 탭으로 가면 오른쪽, 왼쪽 탭으로 가면 왼쪽에서 (2026-12-28 사용자 "반대로 하기"). 0이면 안 움직여요.
    static func start(from old: Int, to new: Int, reduceMotion: Bool) -> CGFloat {
        guard old != new, !reduceMotion else { return 0 }
        return new < old ? -distance : distance
    }
}

private struct TabSlide: ViewModifier {
    /// 탭 바에서의 순서.
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 이번에 밀려 들어올 거리와 몇 번째인지 — 함께 바뀌어야 새 거리로 시작해요.
    @State private var slide = Slide()

    private struct Slide: Equatable {
        var start: CGFloat = 0
        var count = 0
    }

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: slide) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                MoveKeyframe(slide.start)
                CubicKeyframe(0, duration: TabSlideTuning.duration)
            }
            .onChange(of: index) { old, new in
                slide = Slide(start: TabSlideTuning.start(from: old, to: new, reduceMotion: reduceMotion),
                              count: slide.count + 1)
            }
    }
}

extension View {
    /// 탭 화면에 붙여요. `index`는 탭 바에서의 순서.
    func tabSlide(index: Int) -> some View {
        modifier(TabSlide(index: index))
    }
}
