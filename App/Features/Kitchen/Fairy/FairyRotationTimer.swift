import Foundation
import Observation

/// 요정 멘트 돌려 쓰기의 5초 시계 (기능 명세 10-2, 2026-12-08 사용자 결정, 2026-12-12 8초 → 5초 "5s 로 고쳐줘"). 부엌 안내(`KitchenGuide`)와
/// 선택한 메뉴 보기(`FairyLineCycle`)가 같이 써요. 글자가 다 나온 뒤부터 세고, 다시 세면 앞 시계는 취소해요.
@MainActor
final class FairyRotationTimer {
    /// 돌려 쓰기 간격 (초) — 부엌 탭과 같아요.
    static let interval: Double = 5

    private let sleep: @Sendable (Double) async throws -> Void
    private var task: Task<Void, Never>?

    /// 시계가 돌고 있는지 (테스트 · 확인용).
    var isRunning: Bool { task != nil }

    init(sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.sleep = sleep
    }

    /// `seconds` 뒤 `canFire()`가 참이면 `fire()`. 앞 시계는 취소해요.
    func start(after seconds: Double = interval,
               canFire: @escaping @MainActor () -> Bool,
               fire: @escaping @MainActor () -> Void) {
        cancel()
        task = Task { [weak self, sleep] in
            do { try await sleep(seconds) } catch { return }
            guard let self, !Task.isCancelled, canFire() else { return }
            self.task = nil
            fire()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

/// 정해 둔 멘트 몇 줄을 차례로 돌려 말하는 요정 (부엌 탭 돌려 쓰기와 같은 규칙):
/// 폴짝 없이 한 글자씩(입 오물오물), 글자가 다 나온 뒤 5초마다 다음 줄, 카드를 누르면 남은 글자가 다 나오고 5초를 다시 세요.
/// 동작 줄이기면 글자는 한 번에 · 입만 잠깐 오물오물 (`FairySpeech.say(animated: false)`).
/// 화면에는 `FairyGuideCard(speech:onTap:)`로 그려요. 선택한 메뉴 보기(사용자 결정 2026-12-12 "세 문구 돌리기")가 써요.
@MainActor
@Observable
final class FairyLineCycle {
    let speech: FairySpeech
    let lines: [String]
    /// 지금 말하는 줄 번호.
    private(set) var position = 0
    @ObservationIgnored private let timer: FairyRotationTimer
    @ObservationIgnored private var animated = true
    @ObservationIgnored private var isActive = false

    var isTimerRunning: Bool { timer.isRunning }

    init(lines: [String], speech: FairySpeech = FairySpeech(),
         sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        precondition(!lines.isEmpty)
        self.lines = lines
        self.speech = speech
        self.timer = FairyRotationTimer(sleep: sleep)
        speech.onFinished = { [weak self] in self?.restartTimer() }
    }

    /// 화면에 들어왔어요 — 첫 줄부터 말해요.
    func start(animated: Bool) {
        isActive = true
        self.animated = animated
        position = 0
        speech.say(lines[0], animated: animated, hop: false)
    }

    /// 화면을 떠났어요 — 5초를 멈춰요.
    func stop() {
        isActive = false
        timer.cancel()
    }

    /// 카드를 눌렀어요 (남은 글자는 `FairySpeech.skip`이 보여 줘요). 5초를 처음부터 다시 세요.
    func cardTapped() {
        restartTimer()
    }

    private func restartTimer() {
        timer.cancel()
        guard isActive, !speech.isTyping else { return }
        timer.start(canFire: { [weak self] in self?.isActive ?? false }) { [weak self] in self?.advance() }
    }

    private func advance() {
        position = (position + 1) % lines.count
        speech.say(lines[position], animated: animated, hop: false)
    }
}
