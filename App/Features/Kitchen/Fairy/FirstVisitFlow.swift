import Foundation

/// 첫 방문 안내 D안 (기능 명세 10-3) — 시계 · 화면 없이 순서만 정하는 상태 기계.
///
/// ```
/// labels ──글자 끝──▶ (3초 시계) ──▶ arrow
///   │                                  │
///   └────────── 공간 누름 ──────────────┴─▶ opening(공간) ──0.65초 또는 다시 누름──▶ 시트 열기
///                                                    시트 열림 ──▶ finished (저장)
/// ```
/// 동작 줄이기 · VoiceOver면 누르자마자 열어요 (`instant`).
struct FirstVisitFlow: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        /// 이름표 4개가 보여요. 화살표는 아직.
        case labels
        /// 글자가 끝나고 3초 동안 안 눌러서 냉장 화살표가 그려졌어요.
        case arrow
        /// 공간을 눌러 반짝임 + 말풍선을 보여 주고 시트를 열기를 기다려요.
        case opening(SpaceKey)
        /// 공간 시트를 열었어요. 첫 방문 끝.
        case finished
    }

    /// 바깥(모델)이 해야 할 일.
    enum Effect: Equatable, Sendable {
        case none
        /// 3초 뒤 `arrowTimerFired()`를 불러요.
        case startArrowTimer
        /// 잠깐(0.65초) 뒤 그 공간 시트를 열어요.
        case openAfterDelay(SpaceKey)
        /// 바로 그 공간 시트를 열어요.
        case openNow(SpaceKey)
        /// 첫 방문 안내와 상관없는 누르기 — 평소처럼 처리해요 (장바구니 → 장보기 탭 등).
        case passThrough
    }

    /// 글자가 끝나고 화살표가 나올 때까지 (명세 "글자 끝 + 3초").
    static let arrowDelay: Double = 3
    /// 누른 뒤 시트가 열릴 때까지 (명세 0.6~0.7초 → 임시 0.65초).
    static let openDelay: Double = 0.65

    private(set) var phase: Phase = .labels
    private var arrowTimerStarted = false

    var showsLabels: Bool { phase == .labels || phase == .arrow }
    var showsArrow: Bool { phase == .arrow }
    var openingSpace: SpaceKey? { if case .opening(let space) = phase { space } else { nil } }
    var isFinished: Bool { phase == .finished }

    /// 요정 멘트 글자가 다 나왔어요 (카드를 눌러 건너뛴 때도).
    mutating func typingFinished() -> Effect {
        guard phase == .labels, !arrowTimerStarted else { return .none }
        arrowTimerStarted = true
        return .startArrowTimer
    }

    mutating func arrowTimerFired() {
        if phase == .labels { phase = .arrow }
    }

    /// 그림을 눌렀어요. `instant`이면 (동작 줄이기 · VoiceOver) 반짝임 없이 바로 열어요.
    mutating func tap(_ destination: KitchenDestination, instant: Bool) -> Effect {
        switch phase {
        case .labels, .arrow:
            guard case .space(let space) = destination else { return .passThrough }
            phase = .opening(space)
            return instant ? .openNow(space) : .openAfterDelay(space)
        case .opening(let space):
            // 기다리는 동안 다시 누르면 (어디를 누르든) 고른 공간을 바로 열어요.
            return .openNow(space)
        case .finished:
            return .passThrough
        }
    }

    /// 공간 시트가 실제로 열렸어요.
    mutating func sheetOpened() {
        phase = .finished
    }
}
