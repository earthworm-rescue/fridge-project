import Foundation

/// 첫 방문 안내 E안의 부엌 메인 부분 1~4번 (기능 명세 10-3, Figma `최초 플로우`) — 시계 · 화면 없이 순서만 정하는 상태 기계.
///
/// ```
/// prompt(1) ──글자 끝 + 3초──▶ nudged(2)
///   │  └──냉장고 아닌 곳 누름──▶ nudged(2) (폴짝)      nudged에서 냉장고 아닌 곳 → 폴짝만
///   └────────── 냉장고 누름 ──────────────▶ opening(3 · 4) ──0.8 + 1.5초 또는 다시 누름──▶ 시트 열기
///                                                       시트 열림 ──▶ handedOff (5번부터는 시트가 맡아요)
/// ```
/// 1~4번 동안은 냉장고만 열려요. VoiceOver면 냉장고를 누르자마자 열어요 (`instant`).
/// 3번은 0.8초(`openingHold`), 4번 "카메라가 다가가기" 시간표(시트까지 1.5초, 장면 2.0초)는 `FirstVisitDoorTimeline`.
struct FirstVisitFlow: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        /// 1번: "냉장고 문을 열어보세요!" + 화살표.
        case prompt
        /// 2번: "냉장고를 톡 눌러보세요!" + 화살표 (재촉은 한 번뿐).
        case nudged
        /// 3 · 4번: 냉장고를 눌러 반짝임 + "냉장고 문을 열게요!", 시트가 열리기를 기다려요.
        case opening
        /// 냉장 시트가 열렸어요. 5번부터는 시트 안 안내가 맡아요.
        case handedOff
    }

    /// 바깥(모델)이 해야 할 일.
    enum Effect: Equatable, Sendable {
        case none
        /// 3초 뒤 `nudgeTimerFired()`를 불러요.
        case startNudgeTimer
        /// 2번 재촉 멘트를 말해요. `hop`: 사용자가 다른 곳을 눌러서 넘어왔으면 폴짝.
        case sayNudge(hop: Bool)
        /// 멘트는 그대로 두고 요정만 한 번 폴짝 (2번에서 냉장고 아닌 곳을 누름).
        case hopOnly
        /// "냉장고 문을 열게요!"(폴짝)를 말하고 3번 0.8초 → 4번 장면(다가가기 · 문 열림) 뒤 냉장 시트를 열어요 (`FirstVisitDoorTimeline`).
        /// 동작 줄이기면 4번 장면 없이 0.8초 뒤 바로 시트.
        case openAfterDelay
        /// "냉장고 문을 열게요!"를 말하고 바로 냉장 시트를 열어요 (VoiceOver).
        case openNow
        /// 기다리는 중에 한 번 더 눌렀어요 — 남은 움직임을 건너뛰고 바로 열어요.
        case skipToSheet
        /// 첫 방문 안내와 상관없는 누르기 — 평소처럼 처리해요.
        case passThrough
    }

    /// 1번 글자가 끝나고 2번 재촉까지 (명세 "글자 끝 + 3초").
    static let nudgeDelay: Double = 3
    /// 3번을 보여 주는 시간 — 냉장고를 누른 뒤 4번 장면이 시작하기까지 (2026-12-08 사용자 결정).
    /// 글자가 먼저 끝나도 0.8초를 채우고, 덜 나왔으면 0.8초에 남은 글자를 한 번에 보여요.
    static let openingHold: Double = 0.8
    /// 누른 뒤 시트가 열리기까지 (0.8 + 1.5 = 2.3초, 시트는 약 0.5초에 올라와 눈에 보이는 흐름은 약 2.8초) ·
    /// 시트 뒤에서 4번 장면을 거두기까지 (0.8 + 2.2 = 3.0초).
    static var sheetAfterTap: Double { openingHold + FirstVisitDoorTimeline.sheetAt }
    static var doneAfterTap: Double { openingHold + FirstVisitDoorTimeline.total }

    private(set) var phase: Phase = .prompt
    private var nudgeTimerStarted = false

    /// 1~4번 중이라 가로 스크롤 · 냉장고 아닌 곳을 막아야 하는지.
    var locksKitchen: Bool { phase != .handedOff }
    /// 냉장고 위 화살표 (1 · 2번).
    var showsArrow: Bool { phase == .prompt || phase == .nudged }
    /// 냉장고 반짝임 (3 · 4번).
    var showsSparkle: Bool { phase == .opening }
    var isOpening: Bool { phase == .opening }

    /// 요정 멘트 글자가 다 나왔어요 (카드를 눌러 건너뛴 때도). 1번이면 3초 재촉 시계를 한 번만 시작해요.
    /// VoiceOver면 재촉하지 않아요 (명세 표 — 눈으로 보는 재촉이라 소리로 끼어들지 않음).
    mutating func typingFinished(voiceOver: Bool = false) -> Effect {
        guard phase == .prompt, !nudgeTimerStarted, !voiceOver else { return .none }
        nudgeTimerStarted = true
        return .startNudgeTimer
    }

    /// 3초가 지났어요. 아직 1번이면 2번으로 (폴짝 없음).
    mutating func nudgeTimerFired() -> Effect {
        guard phase == .prompt else { return .none }
        phase = .nudged
        return .sayNudge(hop: false)
    }

    /// 그림(또는 VoiceOver 버튼)을 눌렀어요. `instant`이면 (VoiceOver) 4번 장면 없이 바로 열어요.
    mutating func tap(_ destination: KitchenDestination?, instant: Bool) -> Effect {
        switch phase {
        case .prompt, .nudged:
            guard destination == .space(.fridge) else {
                // 냉장고 아닌 곳: 열지 않아요. 1번이면 바로 2번 재촉(폴짝), 2번이면 요정만 폴짝.
                if phase == .prompt {
                    phase = .nudged
                    return .sayNudge(hop: true)
                }
                return .hopOnly
            }
            phase = .opening
            return instant ? .openNow : .openAfterDelay
        case .opening:
            // 기다리는 동안 다시 누르면 (어디를 누르든) 바로 열어요.
            return .skipToSheet
        case .handedOff:
            return .passThrough
        }
    }

    /// 냉장 시트가 실제로 열렸어요.
    mutating func sheetOpened() {
        phase = .handedOff
    }
}
