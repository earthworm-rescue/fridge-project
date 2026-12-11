import SwiftUI
import UIKit

/// 가운데 요리 카드의 손가락 받기 (식단표 3단계). 손가락마다 따로 재서, **손을 뗄 때마다 한 번** `onEnd`를 불러요.
/// SwiftUI 제스처는 한 번에 손가락 하나만 따라가서, 두 손가락으로 번갈아 아주 빠르게 누르면(앞 손가락을 떼기 전에 다음이 닿으면)
/// 한 번이 빠졌어요 (기기 확인 2026-12-11: 4번 → 3번). 여기서는 닿은 손가락 모두를 세요.
/// - `onChange`: 처음 닿은 손가락(끄는 손가락)의 옮긴 거리 — 카드가 따라 움직여요.
/// - `onEnd`: 손가락 하나를 뗐을 때 그 손가락의 옮긴 거리 (판정은 `DishPickerGesture.outcome`).
/// 거리는 창 좌표로 재서, 카드가 움직이거나 기울어도 손가락 움직임 그대로예요.
struct DishCardTouchSurface: UIViewRepresentable {
    var onChange: (CGSize) -> Void
    var onEnd: (CGSize) -> Void

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.onChange = onChange
        view.onEnd = onEnd
    }

    final class TouchView: UIView {
        var onChange: (CGSize) -> Void = { _ in }
        var onEnd: (CGSize) -> Void = { _ in }
        private var starts: [ObjectIdentifier: CGPoint] = [:]
        private var primary: ObjectIdentifier?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                starts[id] = touch.location(in: nil)
                if primary == nil { primary = id }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches where ObjectIdentifier(touch) == primary {
                onChange(translation(of: touch))
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                guard starts[id] != nil else { continue }
                let moved = translation(of: touch)
                starts[id] = nil
                if id == primary { primary = nil }
                onEnd(moved)
            }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                starts[id] = nil
                if id == primary {
                    primary = nil
                    onChange(.zero)
                }
            }
        }

        private func translation(of touch: UITouch) -> CGSize {
            guard let start = starts[ObjectIdentifier(touch)] else { return .zero }
            let now = touch.location(in: nil)
            return CGSize(width: now.x - start.x, height: now.y - start.y)
        }
    }
}
