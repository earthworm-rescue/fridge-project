import SwiftUI
import QuartzCore

/// 내 주방 노이즈 두 장(A 아래, B 위)의 투명도가 바뀌는 시간표 — Figma `주방/메인` `599:20030`의 `795:79178` · `1968:51250`.
/// 3.2초를 되풀이하고 투명도만 바뀌어요. 1.0초 · 2.0초에 갑자기 바뀌는 것도 Figma 그대로예요 (폰에서 보고 다듬을지 정해요).
enum KitchenNoiseTimeline {
    struct Key: Equatable {
        let time: TimeInterval
        let opacity: Double
    }

    /// 두 장의 투명도.
    struct Levels: Equatable {
        var a: Double
        var b: Double

        static let none = Levels(a: 0, b: 0)
        /// 동작 줄이기: 이 모습으로 멈춰 있어요.
        static let reducedMotion = Levels(a: 1, b: 0)
    }

    static let duration: TimeInterval = 3.2

    static let a: [Key] = [
        Key(time: 0, opacity: 0), Key(time: 0.998, opacity: 0), Key(time: 1.001, opacity: 1),
        Key(time: 1.157, opacity: 1), Key(time: 1.902, opacity: 0.018), Key(time: 1.994, opacity: 0),
        Key(time: 2.0, opacity: 1), Key(time: 3.2, opacity: 1),
    ]
    static let b: [Key] = [
        Key(time: 0, opacity: 0), Key(time: 0.063, opacity: 1), Key(time: 0.360, opacity: 0.018),
        Key(time: 0.397, opacity: 0), Key(time: 3.2, opacity: 0),
    ]

    /// 모든 구간의 빠르기: cubic-bezier(0.5, 0, 0.5, 1).
    private static let easeStart = CGPoint(x: 0.5, y: 0)
    private static let easeEnd = CGPoint(x: 0.5, y: 1)

    /// 되풀이 안의 시각 (0 이상 3.2 미만).
    static func phase(_ time: TimeInterval) -> TimeInterval {
        let rest = time.truncatingRemainder(dividingBy: duration)
        return rest < 0 ? rest + duration : rest
    }

    static func levels(at time: TimeInterval) -> Levels {
        Levels(a: opacity(a, at: time), b: opacity(b, at: time))
    }

    private static func opacity(_ keys: [Key], at time: TimeInterval) -> Double {
        let phase = phase(time)
        guard let next = keys.firstIndex(where: { $0.time > phase }), next > 0 else { return keys.last?.opacity ?? 0 }
        let from = keys[next - 1], to = keys[next]
        let progress = UnitCurve.bezier(startControlPoint: UnitPoint(x: easeStart.x, y: easeStart.y),
                                        endControlPoint: UnitPoint(x: easeEnd.x, y: easeEnd.y))
            .value(at: (phase - from.time) / (to.time - from.time))
        return from.opacity + (to.opacity - from.opacity) * progress
    }

    /// 같은 시간표의 Core Animation. 되풀이는 시스템(렌더 서버)이 돌려서 앱은 프레임마다 아무 일도 안 해요.
    static func animation(_ keys: [Key]) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = keys.map(\.opacity)
        animation.keyTimes = keys.map { NSNumber(value: $0.time / duration) }
        let ease = CAMediaTimingFunction(controlPoints: Float(easeStart.x), Float(easeStart.y), Float(easeEnd.x), Float(easeEnd.y))
        animation.timingFunctions = Array(repeating: ease, count: keys.count - 1)
        animation.duration = duration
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
    /// Debug `-kitchenNoiseFreeze <초>`.
    var frozenAt: TimeInterval?

    enum Playback: Equatable {
        case hidden
        case looping
        /// 하던 순간에 멈춰 있어요. 다시 보이면 이어서 움직여요.
        case paused
        case still(KitchenNoiseTimeline.Levels)
    }

    var playback: Playback {
        if isNight || chromeOpacity <= 0 { return .hidden }
        if let frozenAt { return .still(KitchenNoiseTimeline.levels(at: frozenAt)) }
        if reduceMotion { return .still(.reducedMotion) }
        return isCovered || isInBackground ? .paused : .looping
    }

    /// 되풀이하는 투명도에 곱하는 값.
    var opacity: Double { playback == .hidden ? 0 : chromeOpacity }

    /// 낮 ↔ 밤이 바뀔 때만 스스로 옅어져요. 첫 방문 다가가기에서는 `chromeOpacity`를 프레임마다 그대로 따라가고,
    /// 처음 나올 때 · 동작 줄이기에서는 바로 바뀌어요.
    static func fades(from old: KitchenNoiseState?, to new: KitchenNoiseState) -> Bool {
        guard let old, old.isNight != new.isNight else { return false }
        return !new.reduceMotion && !new.isInBackground
    }
}
