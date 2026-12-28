import SwiftUI
import UIKit
import Lottie

/// 부엌 그림 속 움직임 하나. 누르기 · VoiceOver는 받지 않아요 (누르는 영역은 `KitchenIllustration`의 버튼).
/// `pressedRegion`이 있으면 그 부분의 그려진 곳만 살짝 어둡게 해요 (조각 그림의 눌림 표시와 같은 역할).
struct KitchenMotionView: UIViewRepresentable {
    let motion: KitchenMotion
    var isPlaying: Bool
    /// 어둡게 할 사각형 (이 움직임 안 좌표). `nil`이면 안 어두워요.
    var pressedRegion: CGRect?
    /// 바뀌면 처음부터 다시 재생해요 (SwiftUI 문 흔들림과 같은 순간에 시작하려고).
    var epoch: Date = .distantPast
    /// 밤 장면이면 밤 Lottie를 보여요 (같은 재생 위치라 튀지 않아요).
    var isNight = false
    /// 값이 있으면 밤 Lottie 불투명도를 바로 이 값(0 낮 ~ 1 밤)으로 (첫 방문 밤 다가가기에서 점점 밝아질 때).
    /// `nil`로 돌아오면 `isNight` 모습으로 움직임 없이 맞춰요.
    var nightLevel: CGFloat?
    /// 낮 ↔ 밤을 천천히 바꿀지 (동작 줄이기면 바로).
    var animatesNight = true
    /// 값이 있으면 Lottie가 스스로 재생하지 않고 이 진행값(0–1)을 그려요.
    /// 전등처럼 SwiftUI 그림(흔들리는 불빛)과 같은 시계로 움직여야 할 때 써요.
    var drivenProgress: CGFloat?

    func makeUIView(context: Context) -> KitchenMotionUIView {
        KitchenMotionUIView(motion: motion)
    }

    func updateUIView(_ view: KitchenMotionUIView, context: Context) {
        if let drivenProgress {
            view.setDrivenProgress(drivenProgress)
        } else {
            view.setPlaying(isPlaying, epoch: epoch)
        }
        view.setPressedRegion(pressedRegion)
        if let nightLevel {
            view.setNightLevel(nightLevel)
        } else {
            view.setNight(isNight, animated: animatesNight)
        }
    }
}

final class KitchenMotionUIView: UIView {
    /// 눌림 때 덮는 검은색의 진하기 (그림 조각의 brightness −0.12와 비슷하게).
    static let pressedDimOpacity: CGFloat = 0.12

    private let animationView: LottieAnimationView
    /// 밤 Lottie. 낮 Lottie와 늘 같이 재생하고, 보이기만 바꿔요.
    private let nightView: LottieAnimationView?
    /// 처음 정해지기 전엔 nil — 막 만든 그림은 움직임 없이 바로 그 모습이에요 (밤 부엌이 낮에서 바뀌어 보이지 않게).
    private var isNight: Bool?
    /// 밤 정도를 바깥이 정하는 중인지 (`setNightLevel`).
    private var isNightDriven = false
    /// 낮 ↔ 밤이 바뀌는 시간 (임시 — Figma에 값이 없어요).
    static let nightFade: TimeInterval = 0.4
    /// 눌림 표시용: 검은 판을 같은 움직임 모양(사본)으로 오려서, 다시 누른 사각형으로 잘라요.
    private let dimClipView = UIView()
    private let dimView = UIView()
    private let dimMaskView: LottieAnimationView?
    private let dimClipLayer = CAShapeLayer()
    private var isPlaying: Bool?
    private var epoch: Date?
    private var pressedRegion: CGRect?

    init(motion: KitchenMotion) {
        let animation = LottieAnimation.named(motion.resourceName, bundle: .main)
        animationView = LottieAnimationView(animation: animation)
        nightView = motion.nightResourceName
            .flatMap { LottieAnimation.named($0, bundle: .main) }
            .map { LottieAnimationView(animation: $0) }
        dimMaskView = motion.pressRegions.isEmpty ? nil : LottieAnimationView(animation: animation)
        super.init(frame: CGRect(origin: .zero, size: motion.frame.size))

        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        backgroundColor = .clear

        for view in [animationView, nightView, dimMaskView].compactMap({ $0 }) {
            view.contentMode = .scaleToFill
            view.loopMode = .loop
            view.backgroundBehavior = .pauseAndRestore
            if motion == .fridge {
                // 오른쪽 위 문은 SwiftUI가 흔들며 그려요 (`KitchenDoorWobble`). 두 번 그리지 않게 Lottie 안 문은 숨겨요.
                // 냉동 서랍도 SwiftUI가 그려요 (`KitchenDrawerSlide`).
                for keypath in [KitchenDoorWobble.lottieDoorKeypath, KitchenDrawerSlide.lottieDrawerKeypath] {
                    view.setValueProvider(FloatValueProvider(0), keypath: AnimationKeypath(keypath: keypath))
                }
            }
        }
        animationView.frame = bounds
        animationView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(animationView)
        if let nightView {
            nightView.frame = bounds
            nightView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            nightView.alpha = 0
            addSubview(nightView)
        }

        if let dimMaskView {
            dimClipView.frame = bounds
            dimClipView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            dimClipView.isHidden = true
            dimClipView.layer.mask = dimClipLayer
            dimView.frame = bounds
            dimView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            dimView.backgroundColor = UIColor.black.withAlphaComponent(Self.pressedDimOpacity)
            dimMaskView.frame = bounds
            dimView.mask = dimMaskView
            dimClipView.addSubview(dimView)
            addSubview(dimClipView)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        dimMaskView?.frame = dimView.bounds
    }

    func setPlaying(_ playing: Bool, epoch: Date) {
        guard playing != isPlaying || epoch != self.epoch else { return }
        isPlaying = playing
        self.epoch = epoch
        // 사본도 같은 순간에 시작해야 어둡게 하는 모양이 그림과 맞아요.
        for view in [animationView, nightView, dimMaskView].compactMap({ $0 }) {
            if playing {
                view.currentProgress = 0
                view.play()
            } else {
                view.stop()
                view.currentProgress = KitchenMotion.reducedMotionProgress
            }
        }
    }

    /// 스스로 재생하지 않고 바깥 시계가 준 진행값을 그려요 (`KitchenMotionView.drivenProgress`).
    func setDrivenProgress(_ progress: CGFloat) {
        for view in [animationView, nightView, dimMaskView].compactMap({ $0 }) {
            if view.isAnimationPlaying { view.stop() }
            view.currentProgress = progress
        }
    }

    /// 낮 ↔ 밤을 천천히 바꿀지 (순수 규칙): 보이던 그림이 바뀔 때만.
    static func fadesNight(from old: Bool?, animated: Bool) -> Bool { old != nil && animated }

    func setNight(_ night: Bool, animated: Bool) {
        if isNightDriven, let nightView {
            // 바깥이 정하던 밤 정도가 끝났어요 → 움직임 없이 원래 모습으로 (시트 뒤에서 되돌려요).
            isNightDriven = false
            isNight = night
            nightView.alpha = night ? 1 : 0
            return
        }
        guard night != isNight, let nightView else { return }
        let animated = Self.fadesNight(from: isNight, animated: animated)
        isNight = night
        let change = { nightView.alpha = night ? 1 : 0 }
        if animated {
            UIView.animate(withDuration: Self.nightFade, delay: 0, options: [.curveEaseInOut], animations: change)
        } else {
            change()
        }
    }

    /// 밤 Lottie 불투명도를 바로 정해요 (`KitchenMotionView.nightLevel`).
    func setNightLevel(_ level: CGFloat) {
        guard let nightView else { return }
        isNightDriven = true
        nightView.layer.removeAllAnimations()
        nightView.alpha = level
    }

    func setPressedRegion(_ region: CGRect?) {
        guard region != pressedRegion, dimMaskView != nil else { return }
        pressedRegion = region
        if let region {
            dimClipLayer.path = UIBezierPath(rect: region).cgPath
            dimClipView.isHidden = false
        } else {
            dimClipView.isHidden = true
        }
    }
}
