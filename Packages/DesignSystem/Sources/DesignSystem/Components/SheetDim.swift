import SwiftUI
import UIKit

public extension View {
    /// 시트 **내용**에 붙여요. 시트 뒤 어둡게를 iOS 기본(약 20%) 대신 Figma `bg/dim-sheet`(`DSColor.Background.dimSheet`, 검정 50%)로 칠해요.
    ///
    /// iOS가 시트 뒤에 깔아 두는 어둡게 막(`UIDimmingView`)은 그대로 두고 **진하기만** 바꿔요. iOS는 이 막의 바탕색
    /// 투명도로 열림 정도를 나타내요 (다 열림 20% → 끌어 내리면 프레임마다 19%, 18% … → 닫힘 0%). 그 값이 바뀔 때마다
    /// 같은 비율로 키워 다시 칠해서 (20% → 50%, 10% → 25%), 올라오고 내려갈 때의 페이드 · 손으로 끌어 내릴 때 따라
    /// 옅어지기 · 탭 처리는 iOS 기본 그대로예요.
    /// 시트 위에 또 시트를 띄워도 (예: 칸 옮기기) 그 시트 내용에 붙이면 그 시트 뒤 막만 바꿔요.
    /// 막을 찾지 못하면 (iOS가 구조를 바꾸면) 아무것도 하지 않고 iOS 기본 어둡게가 남아요.
    func dsSheetDim(_ color: Color = DSColor.Background.dimSheet) -> some View {
        background(SheetDimTint(color: UIColor(color)).frame(width: 0, height: 0).accessibilityHidden(true))
    }
}

/// 시트 내용 속에 숨은 0×0 뷰. 자기를 띄운 표시(presentation)의 iOS 어둡게 막을 찾아, 막 색이 바뀔 때마다 다시 칠해요.
struct SheetDimTint: UIViewRepresentable {
    let color: UIColor

    func makeUIView(context: Context) -> TintView { TintView() }

    func updateUIView(_ view: TintView, context: Context) {
        view.color = color
        view.attach()
    }

    final class TintView: UIView {
        var color: UIColor = .clear

        /// 막마다: iOS가 칠한 가장 진한 투명도(= 다 열림, 지금 iOS는 0.2), 우리가 마지막에 칠한 값, 색 바뀜 구독.
        private struct Tracked {
            weak var layer: CALayer?
            var restAlpha: CGFloat = 0
            var written: CGFloat = -1
            var observation: NSKeyValueObservation?
        }
        private var tracked: [ObjectIdentifier: Tracked] = [:]
        private var writing = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else {
                tracked.values.forEach { $0.observation?.invalidate() }
                tracked = [:]
                return
            }
            attach()
            // 시트가 막 올라오기 시작할 땐 막이 아직 없을 수 있어요 — 다음 차례에 한 번 더.
            DispatchQueue.main.async { [weak self] in self?.attach() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            attach()
        }

        /// 아직 구독하지 않은 막을 찾아 구독하고 바로 한 번 칠해요.
        func attach() {
            guard window != nil, let presented = presentedController else { return }
            for dim in Self.dimmingViews(for: presented) {
                let id = ObjectIdentifier(dim.layer)
                guard tracked[id] == nil else { continue }
                var entry = Tracked(layer: dim.layer)
                // CALayer 속성은 KVO로 바로(같은 트랜잭션 안에서) 알려 줘요 — 한 프레임도 iOS 값이 보이지 않아요.
                entry.observation = dim.layer.observe(\.backgroundColor, options: [.new]) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.retint(id) }
                }
                tracked[id] = entry
                retint(id)
            }
        }

        /// iOS가 칠한 투명도 a를 `a ÷ 다 열림 투명도 × 우리 색 투명도`로 바꿔 칠해요.
        /// iOS가 애니메이션 블록 안에서 칠했으면 이 칠도 같은 블록 안이라 같이 애니메이션돼요.
        private func retint(_ id: ObjectIdentifier) {
            guard !writing, var entry = tracked[id], let layer = entry.layer else { return }
            let alpha = layer.backgroundColor?.alpha ?? 0
            guard alpha != entry.written else { return } // 우리가 칠한 값이에요
            entry.restAlpha = max(entry.restAlpha, alpha)
            guard entry.restAlpha > 0 else { tracked[id] = entry; return }
            var targetAlpha: CGFloat = 0
            color.getRed(nil, green: nil, blue: nil, alpha: &targetAlpha)
            let scaled = color.withAlphaComponent(targetAlpha * min(alpha / entry.restAlpha, 1)).cgColor
            entry.written = scaled.alpha
            tracked[id] = entry
            writing = true
            layer.backgroundColor = scaled
            writing = false
        }

        /// 응답 사슬을 따라 올라가 이 뷰를 품은, 표시된(presented) 뷰 컨트롤러를 찾아요.
        private var presentedController: UIViewController? {
            var responder: UIResponder? = next
            while let current = responder {
                if let controller = current as? UIViewController {
                    var top = controller
                    while let parent = top.parent { top = parent }
                    return top.presentingViewController == nil ? nil : top
                }
                responder = current.next
            }
            return nil
        }

        /// iOS 어둡게 막(`UIDimmingView`)을 찾아요. iOS 26~27의 큰 시트는 실제로 칠하는 막을 **띄운 쪽 화면 바로 옆**(같은
        /// 부모)에 두고, 표시 바탕(container)에도 투명한 막을 하나 더 둬요. 둘 다 구독해요 — 투명한 막은 0 그대로라
        /// 두 겹으로 진해지지 않아요.
        static func dimmingViews(for presented: UIViewController) -> [UIView] {
            var candidates: [UIView] = []
            if let presentingView = presented.presentingViewController?.view, let parent = presentingView.superview {
                candidates += parent.subviews.filter { $0 !== presentingView }
            }
            if let container = presented.presentationController?.containerView {
                candidates += container.subviews.filter { $0 !== presented.view }
            }
            return candidates.filter { String(describing: type(of: $0)).contains("DimmingView") }
        }
    }
}

#Preview("시트 뒤 어둡게 50%") {
    @Previewable @State var shown = true
    Button("시트 열기") { shown = true }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DSColor.Background.default)
        .sheet(isPresented: $shown) {
            Text("시트")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .dsSheetDim()
                .presentationDetents([.large])
        }
}
