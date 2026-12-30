import QuartzCore
import Foundation

/// 내 주방 노이즈 두 장(A = Figma `795:79178`, B = `1968:51250`)을 번갈아 보이는 규칙 (결정 2026-12-30).
/// A만 → B만 → A만 …을 같은 길이로 되풀이해요. 늘 딱 한 장만 보이고, 서서히 바뀌지 않고 바로 바뀌어요.
enum KitchenNoiseTimeline {
    enum Picture: CaseIterable {
        case a, b
    }

    /// 한 장이 보이는 시간 (사용자가 0.1 · 0.4 · 1.6초 비교 영상을 보고 고름: "0.4초", 2026-12-30).
    static let defaultHold: TimeInterval = 0.4

    /// 지금 쓰는 시간. Debug `-kitchenNoiseHold <초>`로 바꿔 볼 수 있어요.
    static var hold: TimeInterval {
        #if DEBUG
        DebugLaunchOptions.kitchenNoiseHold ?? defaultHold
        #else
        defaultHold
        #endif
    }

    /// 한 바퀴 (A 한 번 + B 한 번).
    static func cycle(hold: TimeInterval) -> TimeInterval { hold * Double(Picture.allCases.count) }

    /// 되풀이 안의 시각 (0 이상 한 바퀴 미만).
    static func phase(_ time: TimeInterval, hold: TimeInterval) -> TimeInterval {
        let cycle = cycle(hold: hold), rest = time.truncatingRemainder(dividingBy: cycle)
        return rest < 0 ? rest + cycle : rest
    }

    /// 그 시각에 보이는 한 장. 바뀌는 순간부터 새 그림이에요.
    static func picture(at time: TimeInterval, hold: TimeInterval) -> Picture {
        // 1.2 / 0.4가 2.999…로 나오는 것 같은 소수 오차를 넘겨요.
        let step = Int((time / hold + 1e-6).rounded(.down)), count = Picture.allCases.count
        return Picture.allCases[((step % count) + count) % count]
    }

    /// 한 층의 그림(`contents`)을 갈아 끼우는 Core Animation. 층이 하나뿐이라 둘 다 보이거나 둘 다 없는 순간이 있을 수 없어요.
    /// `.discrete`라 사이를 섞지 않아요. 되풀이는 시스템(렌더 서버)이 돌려서 앱은 프레임마다 아무 일도 안 해요.
    static func animation(contents: [CGImage], hold: TimeInterval) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "contents")
        animation.calculationMode = .discrete
        animation.values = contents
        // `.discrete`는 시각이 그림보다 하나 많아요 (마지막 1은 끝).
        animation.keyTimes = (0...contents.count).map { NSNumber(value: Double($0) / Double(contents.count)) }
        animation.duration = hold * Double(contents.count)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        return animation
    }
}

/// 노이즈가 지금 어떤 모습이어야 하는지 (순수 규칙). `RootView`가 만들어 넘겨요.
struct KitchenNoiseState: Equatable {
    var isNight = false
    var reduceMotion = false
    /// 안내 카드 · 탭 바의 불투명도 (`FirstVisitDoorTimeline.Frame.chromeOpacity`). 첫 방문 다가가기에서 노이즈도 똑같이 옅어져요.
    var chromeOpacity: Double = 1
    /// 시트가 부엌을 덮었어요.
    var isCovered = false
    var isInBackground = false
    /// 한 장이 보이는 시간.
    var hold: TimeInterval = KitchenNoiseTimeline.defaultHold
    /// Debug `-kitchenNoiseFreeze <초>`.
    var frozenAt: TimeInterval?

    enum Playback: Equatable {
        case hidden
        case looping
        /// 하던 순간에 멈춰 있어요. 다시 보이면 이어서 움직여요.
        case paused
        case still(KitchenNoiseTimeline.Picture)
    }

    var playback: Playback {
        if isNight || chromeOpacity <= 0 { return .hidden }
        if let frozenAt { return .still(KitchenNoiseTimeline.picture(at: frozenAt, hold: hold)) }
        if reduceMotion { return .still(.a) }
        return isCovered || isInBackground ? .paused : .looping
    }

    /// 노이즈 층의 불투명도. 보이는 동안엔 1이고, 첫 방문 다가가기에서만 카드와 같이 줄어요.
    var opacity: Double { playback == .hidden ? 0 : chromeOpacity }

    /// 낮 ↔ 밤이 바뀔 때만 스스로 옅어져요. 첫 방문 다가가기에서는 `chromeOpacity`를 프레임마다 그대로 따라가고,
    /// 처음 나올 때 · 동작 줄이기에서는 바로 바뀌어요.
    static func fades(from old: KitchenNoiseState?, to new: KitchenNoiseState) -> Bool {
        guard let old, old.isNight != new.isNight else { return false }
        return !new.reduceMotion && !new.isInBackground
    }
}
