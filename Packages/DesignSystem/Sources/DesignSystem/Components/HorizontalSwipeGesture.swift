import SwiftUI
import UIKit

/// 가로로만 시작하는 밀기 — 세로 스크롤(`ScrollView`) 안의 카드 · 줄을 옆으로 밀 때 써요
/// (선택한 메뉴 보기 카드 빼기, 식단표 줄 밀기 `SwipeActionsRow`).
/// SwiftUI `DragGesture`는 스크롤 안에 붙이면 세로 스크롤까지 막아서, iOS 18부터는 UIKit 팬을 붙여
/// 처음 움직임이 가로일 때만 시작해요 (세로면 스크롤이 받아요). iOS 17은 SwiftUI 끌기로 받고, 세로로 시작한 끌기는
/// 받는 쪽이 `beginsHorizontally`로 걸러요.
public struct HorizontalSwipe: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case changed, ended, cancelled }
    public var phase: Phase
    public var translation: CGSize
    /// 손을 뗀 빠르기로 예상한 끝 거리.
    public var predicted: CGSize
    /// 손가락 빠르기 (pt/s). 손을 뗄 때 날아가기가 이 빠르기를 이어받아요.
    public var velocity: CGSize = .zero

    public init(phase: Phase, translation: CGSize, predicted: CGSize, velocity: CGSize = .zero) {
        self.phase = phase
        self.translation = translation
        self.predicted = predicted
        self.velocity = velocity
    }

    /// (임시) 예상 거리 = 지금 거리 + 빠르기 × 이 시간 (SwiftUI `predictedEndTranslation`과 비슷한 느낌).
    public static let predictionTime: Double = 0.2
    /// iOS 17 SwiftUI 끌기가 시작되는 거리 (요리 추천 `DishPickerGesture.tapSlop`과 같은 10).
    public static let minimumDistance: CGFloat = 10

    public static func predicted(translation: CGSize, velocity: CGSize) -> CGSize {
        CGSize(width: translation.width + velocity.width * predictionTime,
               height: translation.height + velocity.height * predictionTime)
    }

    /// 처음 움직임이 가로인지 (세로보다 커야 해요).
    public static func beginsHorizontally(_ movement: CGSize) -> Bool {
        abs(movement.width) > abs(movement.height)
    }
}

extension View {
    /// 가로로 시작한 밀기만 받아요. 세로 끌기는 스크롤에 넘겨요 (iOS 17은 `.changed`에 세로 끌기도 와요 — 받는 쪽이 걸러요).
    @ViewBuilder
    public func onHorizontalSwipe(_ action: @escaping (HorizontalSwipe) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            gesture(HorizontalPanRecognizer(action: action))
        } else {
            simultaneousGesture(
                DragGesture(minimumDistance: HorizontalSwipe.minimumDistance)
                    .onChanged { value in
                        action(HorizontalSwipe(phase: .changed, translation: value.translation,
                                               predicted: value.predictedEndTranslation, velocity: value.velocity))
                    }
                    .onEnded { value in
                        action(HorizontalSwipe(phase: .ended, translation: value.translation,
                                               predicted: value.predictedEndTranslation, velocity: value.velocity))
                    }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct HorizontalPanRecognizer: UIGestureRecognizerRepresentable {
    let action: (HorizontalSwipe) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        return pan
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let t = recognizer.translation(in: recognizer.view)
        let v = recognizer.velocity(in: recognizer.view)
        let translation = CGSize(width: t.x, height: t.y)
        let velocity = CGSize(width: v.x, height: v.y)
        let predicted = HorizontalSwipe.predicted(translation: translation, velocity: velocity)
        switch recognizer.state {
        case .began, .changed:
            action(HorizontalSwipe(phase: .changed, translation: translation, predicted: predicted, velocity: velocity))
        case .ended:
            action(HorizontalSwipe(phase: .ended, translation: translation, predicted: predicted, velocity: velocity))
        case .cancelled, .failed:
            action(HorizontalSwipe(phase: .cancelled, translation: translation, predicted: translation))
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let t = pan.translation(in: pan.view)
            let v = pan.velocity(in: pan.view)
            // 움직인 거리가 아직 작으면 빠르기로 봐요.
            let movement = abs(t.x) + abs(t.y) > 2 ? CGSize(width: t.x, height: t.y) : CGSize(width: v.x, height: v.y)
            return HorizontalSwipe.beginsHorizontally(movement)
        }
    }
}

#Preview("Horizontal Swipe") {
    @Previewable @State var dx: CGFloat = 0
    ScrollView {
        VStack(spacing: DSSpacing.s4) {
            ForEach(0..<12, id: \.self) { index in
                Text(index == 0 ? "가로로 밀어 보세요 (세로는 스크롤)" : "줄 \(index)")
                    .dsFont(DSFont.bodyLarge)
                    .frame(maxWidth: .infinity, minHeight: DSSize.s11)
                    .background(DSColor.Background.subtle)
                    .offset(x: index == 0 ? dx : 0)
                    .onHorizontalSwipe { swipe in
                        guard index == 0 else { return }
                        withAnimation(.snappy) { dx = swipe.phase == .changed ? swipe.translation.width : 0 }
                    }
            }
        }
        .padding()
    }
}
