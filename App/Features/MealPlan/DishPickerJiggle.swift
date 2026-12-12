import Foundation

/// 요리를 담을 때 아래 공책 · 연필 · 지우개 · 모눈 종이가 "말랑하게 출렁"이는 물리 스프링 (사용자 결정 2026-12-12 "하단 그림 들썩이는거 너무 딱딱해.").
///
/// 키프레임 대신 감쇠 스프링(질량-용수철)을 써요. 담을 때마다 물건을 위로 툭 치는 **충격(속도)**을 더하고, 그 뒤는 스프링이 알아서
/// 출렁이다 제자리(0)로 돌아와요.
///
/// - 연달아 담기: 새 충격은 **지금 위치 · 지금 속도**에서 이어져요. 충격을 줄 때 지금까지의 움직임을 그 시각의 (위치, 속도)로 접어 두고
///   (`DecorSpring.kick`), 새 충격은 그 속도에 **더해요**. 처음부터 다시 시작하거나 0으로 튀지 않아요.
/// - 끝: 흔들림 크기(포락선)가 `DecorSpring.restThreshold`보다 작아지면 정확히 0 · 0°를 돌려줘요.
/// - 손 움직임 줄이기: 충격을 주지 않아요 (`DishPickerJiggle.kick(at:reduceMotion:)`).
struct DecorSpring: Equatable {
    struct Impulse: Equatable {
        let time: TimeInterval
        let velocity: Double
    }

    /// 이보다 작게 흔들리면(pt 또는 °) 제자리로 봐요 — 눈에 안 보이는 크기.
    static let restThreshold: Double = 0.05

    /// 한 번 출렁이는 주기(초, 감쇠 없을 때). 클수록 느리고 무거워요.
    let response: Double
    /// 감쇠 비율 (0–1). 작을수록 여러 번 출렁여요.
    let dampingFraction: Double
    /// 연달아 쳐도 속도가 이 이상 커지지 않아요 (계속 쌓여 날아가지 않게).
    let maxSpeed: Double

    private(set) var anchorTime: TimeInterval = 0
    private(set) var anchorValue: Double = 0
    private(set) var anchorVelocity: Double = 0
    /// 아직 안 들어간(시간차로 기다리는) 충격.
    private(set) var pending: [Impulse] = []

    init(response: Double, dampingFraction: Double, maxSpeed: Double) {
        self.response = response
        self.dampingFraction = dampingFraction
        self.maxSpeed = maxSpeed
    }

    private var omega: Double { 2 * .pi / response }
    private var decay: Double { dampingFraction * omega }
    private var dampedOmega: Double { omega * (1 - dampingFraction * dampingFraction).squareRoot() }

    /// 제자리에서 속도 `v0`로 쳤을 때 가장 높이 올라가는 크기가 `peak`이 되는 속도.
    static func velocity(forPeak peak: Double, response: Double, dampingFraction: Double) -> Double {
        let spring = DecorSpring(response: response, dampingFraction: dampingFraction, maxSpeed: .infinity)
        let peakTime = atan2(spring.dampedOmega, spring.decay) / spring.dampedOmega
        return peak * spring.omega * exp(spring.decay * peakTime)
    }

    /// 지금 시각의 (위치, 속도). 시각이 지난 충격은 차례로 넣어요.
    func state(at time: TimeInterval) -> (value: Double, velocity: Double) {
        var (t, x, v) = (anchorTime, anchorValue, anchorVelocity)
        for impulse in pending where impulse.time <= time {
            (x, v) = evolve(x, v, by: impulse.time - t)
            v = clamp(v + impulse.velocity)
            t = impulse.time
        }
        return evolve(x, v, by: time - t)
    }

    /// 충격(`velocity`)을 `delay` 뒤에 줘요. 지금까지의 움직임은 지금 (위치, 속도)로 접어 이어 가요.
    mutating func kick(_ velocity: Double, at now: TimeInterval, delay: TimeInterval = 0) {
        let current = state(at: now)
        anchorTime = now
        anchorValue = current.value
        anchorVelocity = current.velocity
        pending = pending.filter { $0.time > now } + [Impulse(time: now + max(delay, 0), velocity: velocity)]
    }

    /// 정확히 제자리(0)에 멈추는 시각 — 남은 충격이 다 들어간 뒤 흔들림이 `restThreshold`보다 작아지는 때.
    var restTime: TimeInterval {
        var (t, x, v) = (anchorTime, anchorValue, anchorVelocity)
        for impulse in pending {
            (x, v) = evolve(x, v, by: impulse.time - t)
            v = clamp(v + impulse.velocity)
            t = impulse.time
        }
        let size = amplitude(x, v)
        guard size >= Self.restThreshold else { return t }
        // 1ms 여유 — 딱 경계 시각의 반올림 오차로 문턱을 아주 조금 넘는 일이 없게.
        return t + log(size / Self.restThreshold) / decay + 0.001
    }

    private func clamp(_ v: Double) -> Double { min(max(v, -maxSpeed), maxSpeed) }

    /// 흔들림 크기(포락선의 처음 값).
    private func amplitude(_ x: Double, _ v: Double) -> Double {
        let b = (v + decay * x) / dampedOmega
        return (x * x + b * b).squareRoot()
    }

    /// 감쇠 스프링 해: (x, v)에서 `dt`초 뒤. 흔들림이 문턱보다 작아지면 정확히 0.
    private func evolve(_ x: Double, _ v: Double, by dt: Double) -> (Double, Double) {
        let envelope = exp(-decay * max(dt, 0))
        guard amplitude(x, v) * envelope >= Self.restThreshold else { return (0, 0) }
        let b = (v + decay * x) / dampedOmega
        let c = cos(dampedOmega * dt), s = sin(dampedOmega * dt)
        let value = envelope * (x * c + b * s)
        let velocity = envelope * ((dampedOmega * b - decay * x) * c - (decay * b + dampedOmega * x) * s)
        return (value, velocity)
    }
}

/// 아래 그림 하나의 모양 — 위아래(pt, 위가 −) · 기울기(°).
struct DecorPose: Equatable {
    var y: CGFloat = 0
    var degrees: Double = 0
}

/// 그림 하나의 출렁임: 위아래 스프링 + 기울기 스프링.
struct DecorJiggle: Equatable {
    /// (임시) 물건 느낌 — 값은 휴대폰에서 정해요 (`docs/decisions.md` 미정).
    struct Feel: Equatable {
        /// 첫 충격(`DishPickerJiggle.lead`) 뒤 이 물건이 출렁이기 시작할 때까지 (물건끼리 시간차).
        let delay: TimeInterval
        /// 한 번 쳤을 때 위로 올라가는 높이 (pt).
        let lift: Double
        /// 한 번 쳤을 때 기울어지는 크기 (°, 부호가 방향).
        let tilt: Double
        /// 출렁이는 주기 (초). 무거울수록 길게.
        let response: Double
        /// 감쇠 (0–1). 무거울수록 크게(덜 출렁).
        let dampingFraction: Double
    }

    /// (임시) 기울기 스프링 주기 = 위아래 주기 × 이 값 — 기울기가 살짝 다른 박자로 흔들려 덜 딱딱해 보여요.
    static let tiltResponseScale: Double = 0.8
    /// (임시) 연달아 담아도 속도는 한 번 친 속도의 이 배까지만.
    static let maxStack: Double = 1.6

    let feel: Feel
    private(set) var lift: DecorSpring
    private(set) var tilt: DecorSpring

    init(_ feel: Feel) {
        self.feel = feel
        let tiltResponse = feel.response * Self.tiltResponseScale
        lift = DecorSpring(response: feel.response, dampingFraction: feel.dampingFraction,
                           maxSpeed: abs(Self.liftKick(feel)) * Self.maxStack)
        tilt = DecorSpring(response: tiltResponse, dampingFraction: feel.dampingFraction,
                           maxSpeed: abs(Self.tiltKick(feel)) * Self.maxStack)
    }

    /// 위로 치는 속도 (위가 −).
    static func liftKick(_ feel: Feel) -> Double {
        -DecorSpring.velocity(forPeak: feel.lift, response: feel.response, dampingFraction: feel.dampingFraction)
    }

    static func tiltKick(_ feel: Feel) -> Double {
        DecorSpring.velocity(forPeak: feel.tilt, response: feel.response * tiltResponseScale,
                             dampingFraction: feel.dampingFraction)
    }

    /// `lead` 뒤에 시간차(`feel.delay`)를 더한 때 쳐요.
    /// - Parameter strength: 치는 세기 (1 = 담을 때, 0.5 = '다 담음' 가끔 들썩임). 속도에 곱해요 — 높이 · 기울기도 그만큼.
    mutating func kick(at now: TimeInterval, lead: TimeInterval = 0, strength: Double = 1) {
        lift.kick(Self.liftKick(feel) * strength, at: now, delay: lead + feel.delay)
        tilt.kick(Self.tiltKick(feel) * strength, at: now, delay: lead + feel.delay)
    }

    func pose(at time: TimeInterval) -> DecorPose {
        DecorPose(y: CGFloat(lift.state(at: time).value), degrees: tilt.state(at: time).value)
    }

    var restTime: TimeInterval { max(lift.restTime, tilt.restTime) }
}

/// 카드 고르기 아래 그림 네 개의 출렁임.
struct DishPickerJiggle: Equatable {
    var notebook = DecorJiggle(DishPickerDecor.notebookFeel)
    var pencil = DecorJiggle(DishPickerDecor.pencilFeel)
    var eraser = DecorJiggle(DishPickerDecor.eraserFeel)
    var paper = DecorJiggle(DishPickerDecor.paperFeel)
    /// 위 '담은 요리' 버튼 (사용자 결정 2026-12-13 — 숫자가 늘 때 살짝 통).
    var button = DecorJiggle(DishPickerDecor.pickedButtonFeel)
    /// 친 횟수 (멈춤 시각을 다시 잡는 신호).
    private(set) var kicks = 0

    /// (임시) 담는 순간(손을 떼 카드가 떨어지기 시작)부터 첫 충격까지 — 떨어지는 카드(0.2초)의 절반쯤에서 들썩이기 시작해요.
    /// 사용자 결정 2026-12-12 "들썩이는 시작 타이밍이 좀 빨랐으면" (예전: 카드가 내려앉는 0.2초에 쳤어요).
    static let lead: TimeInterval = 0.1

    /// 한 번 쳐요 — 실제 충격은 `lead` + 물건마다 시간차 뒤. 손 움직임 줄이기면 아무것도 안 해요 (false).
    /// - Parameters:
    ///   - lead: 담을 때는 기본 `Self.lead`. '다 담음' 화면처럼 카드가 떨어지지 않는 들썩임은 0을 넘겨요.
    ///   - strength: 세기 (기본 1). '다 담음' 화면의 가끔 들썩임은 0.5 (`DishPickerAllAdded.repeatStrength`).
    @discardableResult
    ///   - button: '담은 요리' 버튼도 칠지 (담을 때만 — '다 담음' 들썩임은 false).
    mutating func kick(at now: TimeInterval, reduceMotion: Bool, lead: TimeInterval = Self.lead, strength: Double = 1,
                       button includesButton: Bool = true) -> Bool {
        guard !reduceMotion, strength > 0 else { return false }
        if includesButton { button.kick(at: now, lead: lead, strength: strength) }
        notebook.kick(at: now, lead: lead, strength: strength)
        pencil.kick(at: now, lead: lead, strength: strength)
        eraser.kick(at: now, lead: lead, strength: strength)
        paper.kick(at: now, lead: lead, strength: strength)
        kicks += 1
        return true
    }

    /// 네 그림이 모두 정확히 제자리에 멈추는 시각.
    var restTime: TimeInterval {
        [notebook, pencil, eraser, paper, button].map(\.restTime).max() ?? 0
    }
}
