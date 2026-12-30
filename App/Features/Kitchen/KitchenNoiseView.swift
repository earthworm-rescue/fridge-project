import SwiftUI
import UIKit
import DesignSystem

/// 내 주방 위에 얹는 노이즈 (결정 2026-12-30). 부엌 그림 · 안내 카드 위, 위쪽 버튼 · 탭 바 아래예요.
///
/// - 미리 만든 그림 두 장(`tools/gen_kitchen_noise.py`)의 투명도만 바꿔요 (`KitchenNoiseTimeline`).
/// - 그림은 불투명해요 (흰색 = 그대로, 어두운 만큼 아래를 어둡게). `.plusDarker`로 겹치면 Figma의 Linear burn과 같아요.
/// - 화면에 붙어 있어요. 부엌을 옆으로 밀어도, 탭 전환(`TabSlide`)으로 화면이 밀려 들어와도 안 움직여요.
struct KitchenNoiseOverlay: View {
    let state: KitchenNoiseState
    @State private var player = KitchenNoisePlayer()
    @Environment(\.displayScale) private var displayScale

    private struct Screen: Hashable {
        let size: CGSize
        let scale: CGFloat
    }

    var body: some View {
        GeometryReader { geo in
            let screen = Screen(size: geo.size, scale: displayScale)
            // 두 장이 따로따로 아래 화면과 섞여야 해서 묶지 않아요 (compositingGroup · 바깥 opacity 금지).
            ZStack(alignment: .topLeading) {
                KitchenNoiseLayer(view: player.a).blendMode(.plusDarker)
                KitchenNoiseLayer(view: player.b).blendMode(.plusDarker)
            }
            // 화면이 옆으로 밀려 있는 만큼 되돌려 늘 화면 왼쪽 끝에 붙어요.
            .visualEffect { content, proxy in content.offset(x: -proxy.frame(in: .global).minX) }
            .task(id: screen) {
                guard screen.size.width > 0, screen.size.height > 0 else { return }
                let images = await KitchenNoiseImages.load(size: screen.size, scale: screen.scale)
                guard !Task.isCancelled, let images else { return }
                player.show(images)
            }
        }
        .onChange(of: state, initial: true) { _, new in player.apply(new) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct KitchenNoiseLayer: UIViewRepresentable {
    let view: KitchenNoiseUIView
    func makeUIView(context: Context) -> KitchenNoiseUIView { view }
    func updateUIView(_ uiView: KitchenNoiseUIView, context: Context) {}
}

/// 노이즈 두 장을 같은 시계로 움직여요.
@MainActor
final class KitchenNoisePlayer {
    let a = KitchenNoiseUIView(keys: KitchenNoiseTimeline.a)
    let b = KitchenNoiseUIView(keys: KitchenNoiseTimeline.b)

    private var state: KitchenNoiseState?
    private var hasImages = false
    /// 멈춘 순간 (되풀이 안의 시각). 움직이는 동안엔 `loopStart`로 셈해요.
    private var pausedPhase: TimeInterval = 0
    private var loopStart: CFTimeInterval?
    private let now: () -> CFTimeInterval

    init(now: @escaping () -> CFTimeInterval = CACurrentMediaTime) {
        self.now = now
        for view in [a, b] {
            view.onEnterWindow = { [weak self] in self?.installLoop() }
        }
    }

    var phase: TimeInterval {
        loopStart.map { KitchenNoiseTimeline.phase(now() - $0) } ?? pausedPhase
    }

    /// 그림이 준비됐어요 — 이때부터 움직여요.
    func show(_ images: KitchenNoiseImages) {
        a.setImage(images.a)
        b.setImage(images.b)
        guard !hasImages else { return }
        hasImages = true
        if let state { play(state.playback) }
    }

    func apply(_ new: KitchenNoiseState) {
        guard new != state else { return }
        let fades = hasImages && KitchenNoiseState.fades(from: state, to: new)
        state = new
        let isShown = new.playback != .hidden
        // 옅어지는 동안엔 하던 대로 움직이고, 다 사라진 뒤 멈춰요.
        let stopWhenGone: () -> Void = { [weak self] in
            guard let self, self.state?.playback == .hidden else { return }
            self.play(.hidden)
        }
        a.setFade(new.opacity, animated: fades, completion: isShown ? nil : stopWhenGone)
        b.setFade(new.opacity, animated: fades, completion: nil)
        if isShown, hasImages { play(new.playback) }
    }

    private func play(_ playback: KitchenNoiseState.Playback) {
        switch playback {
        case .looping:
            guard loopStart == nil else { return }
            loopStart = now() - pausedPhase
            installLoop()
        case .paused:
            let phase = phase
            hold(at: phase, levels: KitchenNoiseTimeline.levels(at: phase))
        case .still(let levels):
            hold(at: 0, levels: levels)
        case .hidden:
            hold(at: 0, levels: .none)
        }
    }

    private func hold(at phase: TimeInterval, levels: KitchenNoiseTimeline.Levels) {
        pausedPhase = phase
        loopStart = nil
        a.hold(levels.a)
        b.hold(levels.b)
    }

    private func installLoop() {
        guard let loopStart else { return }
        a.loop(from: loopStart)
        b.loop(from: loopStart)
    }
}

/// 노이즈 한 장. 되풀이는 그림 층의 투명도, 옅어지기(낮 ↔ 밤 · 첫 방문 다가가기)는 그 바깥 `fadeView`가 맡아 서로 안 섞여요.
final class KitchenNoiseUIView: UIView {
    static let loopKey = "kitchenNoiseLoop"

    let texture = CALayer()
    let fadeView = UIView()
    var onEnterWindow: (() -> Void)?
    private let keys: [KitchenNoiseTimeline.Key]

    init(keys: [KitchenNoiseTimeline.Key]) {
        self.keys = keys
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        // 노이즈 한 칸이 화면 픽셀에 딱 맞아야 또렷해요 — 부드럽게 늘리지 않아요.
        texture.magnificationFilter = .nearest
        texture.minificationFilter = .nearest
        texture.isOpaque = true
        texture.opacity = 0
        fadeView.alpha = 0
        fadeView.layer.addSublayer(texture)
        addSubview(fadeView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onEnterWindow?() }
    }

    func setImage(_ image: UIImage) {
        withoutImplicitAnimation {
            texture.contents = image.cgImage
            texture.contentsScale = image.scale
            texture.frame = CGRect(origin: .zero, size: image.size)
        }
    }

    func loop(from start: CFTimeInterval) {
        let animation = KitchenNoiseTimeline.animation(keys)
        animation.beginTime = texture.convertTime(start, from: nil)
        texture.add(animation, forKey: Self.loopKey)
    }

    func hold(_ opacity: Double) {
        withoutImplicitAnimation {
            texture.removeAnimation(forKey: Self.loopKey)
            texture.opacity = Float(opacity)
        }
    }

    func setFade(_ opacity: Double, animated: Bool, completion: (() -> Void)?) {
        let alpha = CGFloat(opacity)
        guard animated else {
            if fadeView.alpha != alpha {
                fadeView.layer.removeAllAnimations()
                fadeView.alpha = alpha
            }
            completion?()
            return
        }
        UIView.animate(withDuration: KitchenMotionUIView.nightFade, delay: 0,
                       options: [.curveEaseInOut, .beginFromCurrentState]) {
            self.fadeView.alpha = alpha
        } completion: { _ in completion?() }
    }

    private func withoutImplicitAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}

/// 화면 크기에 맞춰 미리 풀어 둔 노이즈 두 장.
struct KitchenNoiseImages: Sendable {
    let a: UIImage
    let b: UIImage

    static let assetNames = (a: "kitchen_noise_a", b: "kitchen_noise_b")

    /// 탭을 오갈 때 다시 풀지 않게 둬요. 메모리가 모자라면 시스템이 비워요.
    @MainActor private static let cache = NSCache<NSString, Box>()

    private final class Box {
        let images: KitchenNoiseImages
        init(_ images: KitchenNoiseImages) { self.images = images }
    }

    /// 뒤 스레드에서 풀어요 (첫 프레임을 막지 않게).
    @MainActor
    static func load(size: CGSize, scale: CGFloat) async -> KitchenNoiseImages? {
        let key = "\(size.width)x\(size.height)@\(scale)" as NSString
        if let cached = cache.object(forKey: key) { return cached.images }
        let images = await Task.detached(priority: .userInitiated) { () -> KitchenNoiseImages? in
            guard let a = render(assetNames.a, size: size, scale: scale),
                  let b = render(assetNames.b, size: size, scale: scale) else { return nil }
            return KitchenNoiseImages(a: a, b: b)
        }.value
        if let images { cache.setObject(Box(images), forKey: key) }
        return images
    }

    /// 화면만큼만 픽셀 1:1로 풀어요. 그림(460×1000)의 가운데를 화면 가운데에 맞춰요 — 402×874에서 Figma와 같은 자리예요.
    /// 화면이 그림보다 크면 (지금 지원하는 아이폰엔 없어요) 이어 붙여 빈 곳을 채워요.
    nonisolated static func render(_ asset: String, size: CGSize, scale: CGFloat) -> UIImage? {
        guard let source = UIImage(named: asset), let picture = source.cgImage else { return nil }
        let width = Int((size.width * scale).rounded(.up)), height = Int((size.height * scale).rounded(.up))
        let tileWidth = Int((source.size.width * scale).rounded()), tileHeight = Int((source.size.height * scale).rounded())
        guard width > 0, height > 0, tileWidth > 0, tileHeight > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        // 배율이 같으면 픽셀 그대로예요.
        context.interpolationQuality = picture.width == tileWidth ? .none : .high
        for y in tileStarts(length: height, tile: tileHeight) {
            for x in tileStarts(length: width, tile: tileWidth) {
                context.draw(picture, in: CGRect(x: x, y: height - y - tileHeight, width: tileWidth, height: tileHeight))
            }
        }
        return context.makeImage().map { UIImage(cgImage: $0, scale: scale, orientation: .up) }
    }

    /// 가운데 한 장을 기준으로 화면을 다 덮는 그림들의 시작 자리 (픽셀).
    nonisolated static func tileStarts(length: Int, tile: Int) -> [Int] {
        var first = Int((Double(length - tile) / 2).rounded(.down))
        while first > 0 { first -= tile }
        return Array(stride(from: first, to: length, by: tile))
    }
}

#Preview("Kitchen Noise") {
    DSColor.Primitive.orange100
        .overlay { KitchenNoiseOverlay(state: KitchenNoiseState()) }
        .ignoresSafeArea()
}
