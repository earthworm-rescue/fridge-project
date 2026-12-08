import Foundation
import Observation

/// 사과요정 입 모양 (Figma `Fairy Mouth/Closed · Open · Round` `1369:19012` · `19014` · `19016`, 8×8pt).
enum FairyMouth: String, CaseIterable, Sendable {
    case closed, open, round

    /// 에셋 이름 (`App/Assets.xcassets/Fairy/fairy_mouth_*`).
    var asset: String { "fairy_mouth_\(rawValue)" }
}

/// 한 글자씩 나오는 멘트의 박자 (기능 명세 10-1). 시간 계산만 하고, 실제 기다림은 `FairySpeech`가 해요.
enum FairyTyping {
    /// 글자 하나에 걸리는 시간 (임시 0.06초 — 명세 0.05~0.07초의 가운데, `decisions.md` 미정 "멘트 글자 속도").
    static let characterInterval: Double = 0.06
    /// 폴짝(`Motion_fairy_hop`, 0.56초)에서 착지하는 순간 (Figma 키프레임 0.44초). 글자는 착지하면서 나오기 시작해요.
    static let hopLanding: Double = 0.44

    /// 한 단계: 앞에서 `delay`초 기다린 뒤 글자 `revealed`개가 보이고 입은 `mouth`.
    struct Step: Equatable {
        let delay: Double
        let revealed: Int
        let mouth: FairyMouth
    }

    /// `text`를 말하는 순서. 글자마다 한 단계 + 끝에 입을 다무는 단계 하나.
    /// 입은 글자마다 벌림 ↔ 동그라미를 번갈아 하고 (Figma 메모 "Open ↔ Round"), 띄어쓰기에서는 다물어요.
    /// 마지막 글자 다음 박자에 입을 다물어요.
    static func script(for text: String, startDelay: Double = 0, interval: Double = characterInterval) -> [Step] {
        let characters = Array(text)
        guard !characters.isEmpty else { return [] }
        var steps: [Step] = []
        var spoken = 0
        for (index, character) in characters.enumerated() {
            let mouth: FairyMouth
            if character.isWhitespace {
                mouth = .closed
            } else {
                spoken += 1
                mouth = spoken.isMultiple(of: 2) ? .round : .open
            }
            steps.append(Step(delay: index == 0 ? startDelay : interval, revealed: index + 1, mouth: mouth))
        }
        steps.append(Step(delay: interval, revealed: characters.count, mouth: .closed))
        return steps
    }

    /// 동작 줄이기에서 멘트가 바뀔 때 입만 오물오물하는 횟수 (임시 — 글자 다섯 개 말하는 정도, 약 0.36초).
    static let reduceMotionMouthBeats = 5

    /// 동작 줄이기의 입 오물오물 (2026-12-08 사용자 결정 B, 명세 10-1). 글자는 이미 다 보이고, 입만
    /// 평소처럼 벌림 ↔ 동그라미를 `reduceMotionMouthBeats`번 한 뒤 다음 박자에 다물어요.
    static func mouthWiggle(beats: Int = reduceMotionMouthBeats) -> [FairyMouth] {
        guard beats > 0 else { return [] }
        return (1...beats).map { $0.isMultiple(of: 2) ? FairyMouth.round : .open } + [.closed]
    }
}

/// 사과요정이 지금 하는 말. 글자 수 · 입 모양 · 폴짝 신호를 화면에 알려요.
@MainActor
@Observable
final class FairySpeech {
    /// 다 쓴 문장 (VoiceOver는 이것만 한 번 읽어요).
    private(set) var message: String
    /// 지금 보이는 글자 수.
    private(set) var revealed: Int
    private(set) var mouth: FairyMouth = .closed
    /// 바뀔 때마다 요정이 한 번 폴짝 뛰어요.
    private(set) var hopCount = 0
    /// 글자가 다 나왔을 때 (카드를 눌러 건너뛴 때도) 불러요. 첫 방문 재촉 3초 시계가 여기서 시작해요.
    @ObservationIgnored var onFinished: (() -> Void)?

    @ObservationIgnored private var task: Task<Void, Never>?
    /// 동작 줄이기에서 입만 움직이는 시계. 글자는 다 나온 상태라 `isTyping`에 들지 않아요.
    @ObservationIgnored private var mouthTask: Task<Void, Never>?
    /// 동작 줄이기 입 오물오물 중.
    var isMouthWiggling: Bool { mouthTask != nil }
    @ObservationIgnored private let sleep: @Sendable (Double) async throws -> Void

    var isTyping: Bool { task != nil }
    /// 지금 멘트가 폴짝으로 시작하는지 (`say(_:animated:hop:)`의 `hop`).
    @ObservationIgnored private var hopsThisLine = false
    /// 폴짝 중 (글자가 아직 하나도 안 나왔고 이 멘트가 폴짝으로 시작해요). 가림 글자를 보이는 동안엔 아니에요.
    var isHopping: Bool { isTyping && revealed == 0 && hopsThisLine && coverText == nil }

    /// 앱 전환기 사진용으로 잠깐 덮어 보이는 글자 (`cover`). 있으면 카드는 말하던 것 대신 이 글자를 다 쓴 채 · 입 다물고
    /// 보여요. 말하던 멘트 · 한 글자씩 시계는 그대로 둬요 — 덮개를 걷으면 (`cover(nil)`) 하던 대로 이어져요.
    private(set) var coverText: String?
    /// 카드에 보일 멘트 · 글자 수 · 입.
    var shownText: String { coverText ?? message }
    var shownRevealed: Int { coverText?.count ?? revealed }
    var shownMouth: FairyMouth { coverText == nil ? mouth : .closed }

    /// 카드에 `text`를 덮어 보여요 (`nil`이면 걷어요).
    func cover(_ text: String?) {
        coverText = text
    }

    init(message: String = "",
         sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.message = message
        self.revealed = message.count
        self.sleep = sleep
    }

    /// 새 멘트를 말해요. `animated`이면 폴짝 → 착지하면서 한 글자씩, 아니면 (동작 줄이기) 글자는 한 번에 ·
    /// 폴짝 없이 입만 잠깐 오물오물한 뒤 다묾 (2026-12-08 사용자 결정 B).
    /// `hop: false`면 폴짝 없이 바로 한 글자씩 나와요 (조명 대답 뒤 원래 멘트로 돌아갈 때, 명세 10-4).
    func say(_ text: String, animated: Bool, hop: Bool = true) {
        task?.cancel()
        task = nil
        stopMouthWiggle()
        message = text
        hopsThisLine = animated && hop
        guard animated, !text.isEmpty else {
            revealed = text.count
            mouth = .closed
            if !text.isEmpty { startMouthWiggle() }
            onFinished?()
            return
        }
        revealed = 0
        mouth = .closed
        if hop { hopCount += 1 }
        let steps = FairyTyping.script(for: text, startDelay: hop ? FairyTyping.hopLanding : 0)
        task = Task { [weak self, sleep] in
            for step in steps {
                do { try await sleep(step.delay) } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.revealed = step.revealed
                self.mouth = step.mouth
            }
            guard let self, !Task.isCancelled else { return }
            self.task = nil
            self.onFinished?()
        }
    }

    private func startMouthWiggle() {
        let mouths = FairyTyping.mouthWiggle()
        mouthTask = Task { [weak self, sleep] in
            for mouth in mouths {
                do { try await sleep(FairyTyping.characterInterval) } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.mouth = mouth
            }
            guard let self, !Task.isCancelled else { return }
            self.mouthTask = nil
        }
    }

    private func stopMouthWiggle() {
        mouthTask?.cancel()
        mouthTask = nil
        mouth = .closed
    }

    /// 멘트는 그대로 두고 요정만 한 번 폴짝해요 (첫 방문 2번에서 냉장고 아닌 곳을 누름, 기능 명세 10-3).
    /// 동작 줄이기면 부르지 않아요 (멈춘 그림이라 폴짝이 없어요).
    func hop() {
        hopCount += 1
    }

    /// 멘트를 움직임 없이 다 쓴 채로 바로 보여요 (폴짝 · 한 글자씩 · 입 오물오물 없음). 앱이 백그라운드로 갈 때
    /// 1~4번을 1번으로 되돌리면서, 돌아왔을 때 1번 멘트를 다시 치지 않으려고 써요 (`KitchenGuide.prepareForSnapshot`).
    func show(_ text: String) {
        task?.cancel()
        task = nil
        stopMouthWiggle()
        message = text
        hopsThisLine = false
        revealed = text.count
        onFinished?()
    }

    /// 카드를 누르면 남은 글자가 한 번에 나와요.
    func skip() {
        guard let task else { return }
        task.cancel()
        self.task = nil
        revealed = message.count
        mouth = .closed
        onFinished?()
    }
}
