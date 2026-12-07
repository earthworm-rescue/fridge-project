import SwiftUI
import DesignSystem

/// 부엌 그림 속 Lottie 움직임 (Figma `Illust_v2` 안 `Motion_*` 프레임, 결정 2026-12-06).
/// 파일은 `App/Resources/Motion/<이름>.json` (Figma Export › Animated › Lottie). 모두 계속 반복해요.
enum KitchenMotion: String, CaseIterable, Sendable {
    case fridge = "Motion_fridge"
    case toaster = "Motion_toaster"
    case pendant = "Motion_pendant"
    /// 양념 선반 위 후추통 (결정 2026-12-07). Figma `1342:18630`, 내보내기 노드 `1342:18721`.
    case pepper = "Motion_pepper"
    /// 장바구니 통통 튀기 (결정 2026-12-07). Figma `1348:18671`. 파일이 없거나 손 움직임 줄이기면 멈춘 그림 `kitchen_basket`.
    case basket = "Motion_basket"

    /// 번들 속 Lottie 파일 이름 (확장자 `.json` 빼고).
    var resourceName: String { rawValue }

    /// 밤 장면 Lottie (기능 명세 10-4). 장바구니 · 전등은 밤에도 색이 같아 낮 것을 그대로 써요.
    /// 낮 · 밤 파일은 크기 · 길이(60fps, 159프레임) · 묶음 이름이 같아요 (2026-12-07 확인).
    var nightResourceName: String? {
        switch self {
        case .fridge, .toaster, .pepper: rawValue + "_dark"
        case .pendant, .basket: nil
        }
    }

    /// 앱 번들에 Lottie 파일이 있는지. 없으면 그 움직임은 건너뛰어요 (그리지 않음, 멈추지 않음).
    /// 파일이 들어온 뒤에도 이 확인은 남겨 둬요 (결정 2026-12-07).
    func isBundled(in bundle: Bundle = .main) -> Bool {
        bundle.url(forResource: resourceName, withExtension: "json") != nil
    }

    /// Figma 노드 ID.
    var figmaNode: String {
        switch self {
        case .fridge: "1322:96700"
        case .toaster: "1322:90547"
        case .pendant: "1322:96772"
        case .pepper: "1342:18630"
        case .basket: "1348:18671"
        }
    }

    /// Figma 위치 · 크기 (Figma 값 그대로). 후추 · 장바구니는 이미 그림 좌표예요 (`frame` 참고).
    var figmaFrame: CGRect {
        switch self {
        case .fridge: CGRect(x: -485, y: 167, width: 272, height: 484)
        case .toaster: CGRect(x: -122, y: 269.54, width: 110, height: 126.92)
        case .pendant: CGRect(x: 226, y: 0, width: 120, height: 320)
        case .pepper: CGRect(x: 301, y: 156, width: 60, height: 102)
        case .basket: CGRect(x: 228, y: 486, width: 168, height: 164)
        }
    }

    /// 그림 좌표(1150×650, `docs/assets-kitchen.md`)의 사각형.
    var frame: CGRect {
        switch self {
        case .fridge, .toaster, .pendant:
            figmaFrame.offsetBy(dx: Self.figmaToScene.width, dy: Self.figmaToScene.height)
        case .pepper:
            // `Motion_pepper`(1342:18630)는 `Illust_v2`(밀려 있는 좌표)가 아니라 양념 선반 새 그림
            // `1322:92940`과 같은 그림 좌표에 놓여 있어서 +476을 더하지 않아요. 선반 조각 (259, 188) 기준
            // 후추통이 빠진 자리(그림 x ≈ 320–342) 위에 와요.
            figmaFrame
        case .basket:
            // `Motion_basket`(1348:18671)도 후추처럼 이미 그림 좌표예요. 옛 `Basket`(1000:17322)은 Figma x −244
            // (+476 → 그림 232)인데 `Motion_basket`은 x 228이라, +476을 더하면 그림 704로 벗어나요.
            // 그대로 두면 멈춘 그림 (232, 495.53, 157.76 × 152.06)을 사방 4–10pt 여유를 두고 감싸요.
            figmaFrame
        }
    }

    /// 밤 장면에서 그릴 자리. 전등만 달라요 — 밤 그림 `Illust_v2_dark`(`1346:28251`)의 `Pendant lamp`는
    /// 줄 위 끝이 y −20이라 갓 위 끝(= 불빛 꼭지)이 156.37인데, 낮 `Motion_pendant`(`1322:96772`, y 0)는 갓 위 끝이 176.37이에요.
    /// 그래서 밤엔 Lottie를 갓 꼭지가 흔들리는 불빛 축(`KitchenNightLight.pivot`)에 오도록 옮겨요.
    /// 안 옮기면 갓이 20pt 아래에 그려져 불빛 원뿔이 갓 위(줄 근처)에서 시작하고 갓 테두리 밖으로 넓게 보여요.
    var nightFrame: CGRect {
        switch self {
        case .pendant:
            let shadeTop = CGPoint(x: frame.minX + Self.pendantShadeTop.x, y: frame.minY + Self.pendantShadeTop.y)
            return frame.offsetBy(dx: KitchenNightLight.pivot.x - shadeTop.x, dy: KitchenNightLight.pivot.y - shadeTop.y)
        case .fridge, .toaster, .pepper, .basket:
            return frame
        }
    }

    /// `Motion_pendant.json` 안 갓(`Union`) 회전 축 = 갓 위 끝 가운데 (Lottie 좌표).
    /// `Pendant lamp` 위치 (23, 0) + 갓 위치 (37.492, 176.374), 기준점 (37.492, 0).
    static let pendantShadeTop = CGPoint(x: 23 + 37.492188, y: 176.37436)

    /// Lottie 대신 보여 줄 멈춘 그림 조각. 파일이 번들에 없거나 손 움직임 줄이기가 켜져 있으면 이걸 그려요.
    /// `nil`이면 (냉장고 · 토스터 · 전등 · 후추) 지금처럼 파일이 없을 땐 건너뛰고, 줄이기면 첫 장면에 멈춰요.
    var stillFallback: KitchenPiece? {
        switch self {
        case .basket:
            KitchenPiece(asset: "kitchen_basket", frame: CGRect(x: 232.00, y: 495.53, width: 157.76, height: 152.06),
                         pressArea: .basket)
        case .fridge, .toaster, .pendant, .pepper:
            nil
        }
    }

    /// 이 움직임 자리에 무엇을 그릴지. Lottie와 멈춘 그림 중 하나만 (둘 다 그리지 않아요).
    func presentation(isBundled: Bool, reduceMotion: Bool) -> KitchenMotionPresentation {
        if let still = stillFallback {
            return isBundled && !reduceMotion ? .lottie : .still(still)
        }
        return isBundled ? .lottie : .hidden
    }

    /// Figma `Illust_v2` 좌표 → 그림 좌표. 아래 찬장 `1000:17206`(Figma x −220.47 → 그림 x 255.53),
    /// 장바구니 · 양념 선반도 같은 차이라 x +476, y 그대로예요.
    static let figmaToScene = CGSize(width: 476, height: 0)

    /// 누르면 어두워지는 부분 (이 움직임 안 좌표). 냉장고만 있어요.
    /// 위 문 아래 끝(≈317.9)과 서랍 위 끝(≈319.3) 사이, 냉동 누르는 영역 위 끝(그림 y 485)에서 나눠요. 서랍이 내려가도 다 덮게 아래는 끝까지.
    var pressRegions: [KitchenArea: CGRect] {
        switch self {
        case .fridge:
            [.fridge: CGRect(x: 0, y: 0, width: 272, height: 318),
             .freezer: CGRect(x: 0, y: 318, width: 272, height: 484 - 318)]
        case .basket:
            // 장바구니는 통째로 한 영역이라 Lottie 전체가 어두워져요 (멈춘 그림 눌림과 같게).
            [.basket: CGRect(origin: .zero, size: figmaFrame.size)]
        case .toaster, .pendant, .pepper:
            [:]
        }
    }

    /// 손 움직임 줄이기(Reduce Motion)가 켜져 있을 때 멈춰 보여 줄 위치 (임시 — 첫 장면, 결정 2026-12-06).
    static let reducedMotionProgress: CGFloat = 0
}

/// `KitchenMotion.presentation` 결과.
enum KitchenMotionPresentation: Equatable {
    case lottie
    case still(KitchenPiece)
    case hidden
}

/// 냉장고 오른쪽 위 문 흔들림 (결정 2026-12-06). Figma `Door-right` `1322:96755`의 Y축 회전이
/// Lottie 내보내기에서 빠져서 SwiftUI로 덧붙여요. 값은 Figma 키프레임 그대로 (`Motion_fridge`와 같은 2.64초 반복).
/// 왼쪽 문은 Figma에서도 움직이지 않아요.
enum KitchenDoorWobble {
    /// 한 번 반복하는 길이 = `Motion_fridge` (159프레임 @60fps).
    static let cycle: Double = 2.64
    /// 가장 많이 열린 각도 (Figma 0.262rad).
    static let maxAngle: Double = 15
    /// Figma `cubic-bezier(0.42, 0, 0.24, 1)`.
    static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0),
                                        endControlPoint: UnitPoint(x: 0.24, y: 1))

    /// (반복 안 위치 0…1, 각도°). 사이는 `curve`로 이어요. 0.45 이후는 서랍 차례라 닫힌 채로 있어요.
    static let keyframes: [(time: Double, angle: Double)] = [
        (0, 0), (0.02705, 0), (0.10818, maxAngle), (0.13523, maxAngle), (0.22087, 0),
        (0.25693, 0), (0.33807, maxAngle), (0.36511, maxAngle), (0.45076, 0), (1, 0),
    ]

    /// 반복을 시작한 뒤 `elapsed`초가 지났을 때 문 각도(°).
    static func angle(at elapsed: Double) -> Double {
        KitchenMotionKeyframes.value(keyframes, at: elapsed, cycle: cycle, curve: curve)
    }

    /// 문 그림 (`kitchen_fridge_right_door`, PDF 그대로 크기). 옛 몸통(0, 175.45) → `Motion_fridge` 몸통(−1, 177)만큼 옮겼어요.
    static let doorAsset = "kitchen_fridge_right_door"
    /// 밤 문 그림 (`Motion_fridge_dark` 안 `1384:18895`, 크기가 낮과 같아 같은 자리).
    static let nightDoorAsset = "kitchen_night_fridge_right_door"
    static let doorFrame = CGRect(x: 127.62 - 1, y: 178.80 + 1.55, width: 128.00, height: 305.69)
    /// Lottie 안에서 숨기는 문 묶음 (`Fridge door • motion` = Figma `1322:96743`).
    static let lottieDoorKeypath = "Fridge.Fridge door • motion.Transform.Opacity"
}

/// 냉동 서랍이 앞으로 나왔다 들어가는 움직임 (결정 2026-12-06). Figma `Door-bottom` `1322:96737`은
/// 아래로 6.8pt · 크기 97% · 앞으로(translateZ) 60px인데, Lottie에는 앞으로 나오는 깊이가 빠져서
/// SwiftUI로 그려요. 깊이는 아래 끝을 축으로 위가 앞으로 기우는 X축 회전으로 나타내요 (각도는 임시 — Figma엔 회전이 없음).
enum KitchenDrawerSlide {
    static let cycle = KitchenDoorWobble.cycle
    static let curve = KitchenDoorWobble.curve
    /// 가장 많이 나왔을 때 값 (Figma 그대로, 회전만 임시).
    static let maxDrop: Double = 6.8
    static let minScale: Double = 0.97
    static let maxTilt: Double = 10
    /// 기울 때 원근 (작을수록 위 끝이 덜 넓어져요). 다 나왔을 때 위 끝이 몸통 옆 테두리 밖으로 나가지 않게 골랐어요.
    static let perspective: CGFloat = 0.3

    /// 서랍 테두리 = 냉장고 몸통(`Fridge shape`) 색. 낮 `Motion_fridge` #FFDD34 = `yellow500`,
    /// 밤 `Motion_fridge_dark` #DBBD1E = `yellow600` (결정 2026-12-07: 밤엔 내보낸 dark JSON 색 그대로).
    /// 몸통이 서랍 둘레로 보이는 두께(옆 · 아래 약 3.5pt)만큼, 서랍 그림 모양을 넓혀 그려요 (임시 — 테두리 있는 서랍 에셋이 오면 바꿈).
    static let dayOutlineColor = DSColor.Primitive.yellow500
    static let nightOutlineColor = DSColor.Primitive.yellow600
    static func outlineColor(isNight: Bool) -> Color { isNight ? nightOutlineColor : dayOutlineColor }
    static let maxOutlineWidth: CGFloat = 3.5
    static let outlineSteps = 16

    /// 나온 정도에 따른 테두리 두께. 멈춰 있으면 0(몸통 테두리가 그대로 보임), 4분의 1쯤 나오면 다 그려요.
    static func outlineWidth(at progress: Double) -> CGFloat {
        progress <= 0 ? 0 : maxOutlineWidth * CGFloat(min(1, progress * 4))
    }

    /// (반복 안 위치 0…1, 나온 정도 0…1). Figma 키프레임 그대로 — 문 흔들림(…45.1%)이 끝난 뒤 두 번.
    static let keyframes: [(time: Double, angle: Double)] = [
        (0, 0), (0.45455, 0), (0.53568, 1), (0.56273, 1), (0.64837, 0),
        (0.68443, 0), (0.76557, 1), (0.79261, 1), (0.91383, 0), (1, 0),
    ]

    /// 반복을 시작한 뒤 `elapsed`초가 지났을 때 나온 정도 (0…1).
    static func progress(at elapsed: Double) -> Double {
        KitchenMotionKeyframes.value(keyframes, at: elapsed, cycle: cycle, curve: curve)
    }

    /// 서랍 그림 (`kitchen_freezer_drawer`, PDF 그대로 크기). 문처럼 옛 몸통 → `Motion_fridge` 몸통 차이(−1, +1.55)만큼 옮겼어요.
    static let drawerAsset = "kitchen_freezer_drawer"
    /// 밤 서랍 그림 (`1384:18888`, 크기가 낮과 같아 같은 자리). 테두리는 밤 몸통 색 (`nightOutlineColor`).
    static let nightDrawerAsset = "kitchen_night_freezer_drawer"
    static let drawerFrame = CGRect(x: 1.99 - 1, y: 483.93 + 1.55, width: 252.07, height: 154.04)
    /// Lottie 안에서 숨기는 서랍 묶음 (`Freezer door • motion` = Figma `1322:96703`).
    static let lottieDrawerKeypath = "Fridge.Freezer door • motion.Transform.Opacity"
}

/// 키프레임 사이를 Figma 곡선으로 잇는 계산 (문 · 서랍이 같이 써요).
enum KitchenMotionKeyframes {
    static func value(_ keyframes: [(time: Double, angle: Double)], at elapsed: Double,
                      cycle: Double, curve: UnitCurve) -> Double {
        let t = elapsed.truncatingRemainder(dividingBy: cycle) / cycle
        let progress = t < 0 ? t + 1 : t
        for (from, to) in zip(keyframes, keyframes.dropFirst()) where progress <= to.time {
            guard to.time > from.time else { return to.angle }
            let local = (progress - from.time) / (to.time - from.time)
            return from.angle + (to.angle - from.angle) * curve.value(at: local)
        }
        return 0
    }
}
