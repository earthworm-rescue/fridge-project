import SwiftUI
import UIKit
import Lottie
import DesignSystem

/// 안내 카드의 사과요정 (80×76). 몸 · 날개 · 떠 있기 · 깜빡임은 Lottie `Motion_fairy`(3.2초 반복),
/// 멘트가 바뀌면 `Motion_fairy_hop`(0.56초)을 한 번 뛰고 다시 `Motion_fairy` 0프레임부터 반복해요.
/// 입은 코드가 글자마다 바꿔 끼우는 그림이에요 (`FairyMouth`). 동작 줄이기면 멈춘 그림 `fairy_still`.
struct FairyView: View {
    var mouth: FairyMouth
    var hopCount: Int
    /// 뷰가 새로 생길 때 폴짝 중이어야 하는지 (멘트를 막 시작해 아직 착지 전).
    var isHopping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let size = CGSize(width: 80, height: 76)

    var body: some View {
        Group {
            if reduceMotion || !FairyMotion.isBundled() {
                // 멈춘 그림은 입을 다문 웃는 얼굴이에요 (Figma `Fairy Still` `1369:18934`).
                // 동작 줄이기에서도 멘트가 바뀌면 입만 잠깐 오물오물해요 (2026-12-08 사용자 결정 B):
                // 그림에 그려진 웃는 입을 얼굴색으로 덮고 그 자리에 입 그림을 얹어요. 몸 · 날개는 그대로.
                ZStack(alignment: .topLeading) {
                    Image("fairy_still")
                        .resizable()
                    if mouth != .closed {
                        let origin = FairyMotion.stillMouthOrigin
                        Capsule()
                            .fill(DSColor.Primitive.rose100)
                            .frame(width: 4.8, height: 2.6)
                            .offset(x: origin.x + 1.6, y: origin.y + 2.7)
                        Image(mouth.asset)
                            .resizable()
                            .frame(width: FairyMotion.mouthFrame.width, height: FairyMotion.mouthFrame.height)
                            .offset(x: origin.x, y: origin.y)
                    }
                }
            } else {
                FairyLottieView(mouth: mouth, hopCount: hopCount, startWithHop: isHopping)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }
}

/// 요정 Lottie 파일 (`App/Resources/Motion/`).
enum FairyMotion {
    static let loop = "Motion_fairy"
    static let hop = "Motion_fairy_hop"
    /// 입을 붙이는 Lottie 레이어. Figma 내보내기는 레이어 1개(`Fairy`) 안에 모두 셰이프 묶음으로 넣어서
    /// `Fairy.Mouth Anchor`는 레이어가 아니라 잡히지 않아요 → `Fairy` 레이어에 붙여요.
    static let mouthLayer = "Fairy"
    /// `Fairy` 레이어 좌표의 입 자리 (`Mouth Anchor` 8×8). 쉬는 자세에서 80×76 화면 기준 가운데 (38.24, 38.72).
    static let mouthFrame = CGRect(x: 28.92, y: 20.72, width: 8, height: 8)
    /// 멈춘 그림(80×76)에서 입 자리 8×8의 왼쪽 위 — 쉬는 자세 입 가운데 (38.24, 38.72)에서 4씩 뺀 값.
    /// 그림의 웃는 입도 이 자리에 그려져 있어요. 얼굴색은 `primitive/rose/100` (#FFF0F9, 그림 PDF와 같음).
    static let stillMouthOrigin = CGPoint(x: 34.24, y: 34.72)

    static func isBundled(in bundle: Bundle = .main) -> Bool {
        [loop, hop].allSatisfy { bundle.url(forResource: $0, withExtension: "json") != nil }
    }
}

private struct FairyLottieView: UIViewRepresentable {
    let mouth: FairyMouth
    let hopCount: Int
    let startWithHop: Bool

    func makeUIView(context: Context) -> FairyUIView {
        FairyUIView(hopCount: hopCount, startWithHop: startWithHop)
    }

    func updateUIView(_ view: FairyUIView, context: Context) {
        view.setMouth(mouth)
        view.hopIfNeeded(hopCount)
    }
}

/// 반복 · 폴짝 Lottie를 겹쳐 두고 하나만 보여요. 둘 다 같은 자리에 입 그림을 붙여 떠 있기 · 폴짝을 따라가게 해요.
/// (애니메이션을 바꿔 끼우면 레이어가 새로 만들어져 붙인 입이 떨어져서, 뷰를 둘 둬요.)
final class FairyUIView: UIView {
    private let loopView: LottieAnimationView
    private let hopView: LottieAnimationView
    private let mouthViews: [UIImageView]
    private var lastHopCount: Int
    private var mouth: FairyMouth?

    init(hopCount: Int, startWithHop: Bool) {
        // 레이어에 뷰를 붙이는 기능(`addSubview(_:forLayerAt:)`)은 Main Thread 엔진에서 확실히 동작해요.
        let configuration = LottieConfiguration(renderingEngine: .mainThread)
        loopView = LottieAnimationView(name: FairyMotion.loop, bundle: .main, configuration: configuration)
        hopView = LottieAnimationView(name: FairyMotion.hop, bundle: .main, configuration: configuration)
        mouthViews = [UIImageView(), UIImageView()]
        lastHopCount = hopCount
        super.init(frame: CGRect(origin: .zero, size: FairyView.size))

        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        backgroundColor = .clear

        for (view, mouthView) in zip([loopView, hopView], mouthViews) {
            view.frame = bounds
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.contentMode = .scaleToFill
            view.backgroundBehavior = .pauseAndRestore
            addSubview(view)
            let holder = AnimationSubview(frame: FairyMotion.mouthFrame)
            mouthView.frame = holder.bounds
            mouthView.contentMode = .scaleToFill
            holder.addSubview(mouthView)
            view.addSubview(holder, forLayerAt: AnimationKeypath(keypath: FairyMotion.mouthLayer))
        }
        hopView.loopMode = .playOnce
        hopView.isHidden = true
        loopView.loopMode = .loop
        loopView.play()
        setMouth(.closed)
        // 멘트를 막 시작한 순간에 뷰가 생기면 (앱을 켜자마자) 바로 뛰어요.
        if startWithHop { playHop() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setMouth(_ mouth: FairyMouth) {
        guard mouth != self.mouth else { return }
        self.mouth = mouth
        let image = UIImage(named: mouth.asset)
        for view in mouthViews { view.image = image }
    }

    func hopIfNeeded(_ hopCount: Int) {
        guard hopCount != lastHopCount else { return }
        lastHopCount = hopCount
        playHop()
    }

    private func playHop() {
        loopView.stop()
        loopView.isHidden = true
        hopView.isHidden = false
        hopView.play(fromProgress: 0, toProgress: 1, loopMode: .playOnce) { [weak self] finished in
            // 다른 폴짝이 끼어들어 멈춘 경우(finished == false)는 그 폴짝이 이어서 처리해요.
            guard let self, finished else { return }
            self.hopView.isHidden = true
            self.loopView.isHidden = false
            // 폴짝 끝 자세 = 반복 0프레임 자세라 튀지 않아요.
            self.loopView.currentProgress = 0
            self.loopView.play()
        }
    }
}

#Preview("Fairy") {
    @Previewable @State var hop = 0
    VStack(spacing: 16) {
        FairyView(mouth: .open, hopCount: hop)
        Button("Hop") { hop += 1 }
    }
}
