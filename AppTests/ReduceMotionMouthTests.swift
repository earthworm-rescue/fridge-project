import Testing
import Foundation
@testable import Fridge

/// 동작 줄이기: 글자는 한 번에, 몸 · 날개 · 폴짝은 멈춤, 멘트가 바뀌면 입만 잠깐 오물오물
/// (2026-12-08 사용자 결정 B, 기능 명세 10-1 · 10-2).
@MainActor
@Suite("Reduce Motion mouth wiggle")
struct ReduceMotionMouthTests {
    private let beat = FairyTyping.characterInterval

    private func waitFor(_ sleeper: ManualSleeper, _ expected: [Double]) async {
        for _ in 0..<5000 where await sleeper.pending.sorted() != expected.sorted() { await Task.yield() }
    }

    private func settle(_ until: @MainActor () -> Bool) async {
        for _ in 0..<5000 where !until() { await Task.yield() }
    }

    /// 입 시계를 한 박자씩 깨우며 입 모양을 모아요 (다물 때까지).
    private func collectMouths(_ speech: FairySpeech, _ sleeper: ManualSleeper) async -> [FairyMouth] {
        var mouths: [FairyMouth] = []
        for _ in 0..<20 {
            await waitFor(sleeper, [beat])
            guard await sleeper.pending == [beat] else { break }
            let before = mouths.count
            await sleeper.fire(beat)
            await settle { speech.mouth != (mouths.last ?? .closed) || !speech.isMouthWiggling }
            mouths.append(speech.mouth)
            if !speech.isMouthWiggling, speech.mouth == .closed { break }
            #expect(mouths.count == before + 1)
        }
        return mouths
    }

    @Test("입 오물오물 순서: 벌림 ↔ 동그라미 다섯 번 뒤 다묾")
    func wiggleScript() {
        #expect(FairyTyping.mouthWiggle() == [.open, .round, .open, .round, .open, .closed])
        #expect(FairyTyping.mouthWiggle(beats: 0).isEmpty)
    }

    @Test("한 번에 나오고, 폴짝 없이, 글자가 다 나온 것으로 치지만 입만 짧게 움직이고 다물어요")
    func sayAtOnceWigglesMouth() async {
        let sleeper = ManualSleeper()
        let speech = FairySpeech(sleep: { try await sleeper.sleep($0) })
        var finished = 0
        speech.onFinished = { finished += 1 }
        speech.say("쉿, 불 껐어요", animated: false)
        #expect(speech.revealed == "쉿, 불 껐어요".count)
        #expect(speech.hopCount == 0)
        #expect(!speech.isHopping)
        #expect(!speech.isTyping, "입만 움직여도 글자는 다 나온 상태")
        #expect(finished == 1, "8초 · 3초 시계가 바로 시작하게")
        #expect(speech.isMouthWiggling)
        #expect(speech.mouth == .closed)

        let mouths = await collectMouths(speech, sleeper)
        #expect(mouths == FairyTyping.mouthWiggle())
        #expect(!speech.isMouthWiggling)
        #expect(speech.mouth == .closed)
        #expect(speech.hopCount == 0)
        #expect(await sleeper.pending.isEmpty)
    }

    @Test("오물오물 중 새 멘트가 오면 앞 입은 멈추고 새로 처음부터")
    func newLineRestartsWiggle() async {
        let sleeper = ManualSleeper()
        let speech = FairySpeech(sleep: { try await sleeper.sleep($0) })
        speech.say("하나", animated: false)
        await waitFor(sleeper, [beat])
        await sleeper.fire(beat)
        await settle { speech.mouth == .open }
        #expect(speech.mouth == .open)

        speech.say("둘", animated: false)
        #expect(speech.mouth == .closed, "새 멘트는 다문 입에서 시작")
        let mouths = await collectMouths(speech, sleeper)
        #expect(mouths == FairyTyping.mouthWiggle(), "앞 입 시계는 버리고 새로 한 벌")
    }

    @Test("빈 멘트는 입을 움직이지 않아요")
    func emptyLineDoesNotWiggle() {
        let speech = FairySpeech(sleep: { _ in await Task.yield() })
        speech.say("", animated: false)
        #expect(!speech.isMouthWiggling)
        #expect(speech.mouth == .closed)
    }

    private func makeGuide(_ name: String, guideSleeper: ManualSleeper, mouthSleeper: ManualSleeper,
                           firstVisitDone: Bool = true) throws -> KitchenGuide {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        store.isFirstVisitComplete = firstVisitDone
        return KitchenGuide(speech: FairySpeech(sleep: { try await mouthSleeper.sleep($0) }), store: store,
                            sleep: { try await guideSleeper.sleep($0) })
    }

    @Test("8초 바뀜: 글자는 한 번에, 폴짝 없이, 입만 오물오물")
    func eightSecondChangeWiggles() async throws {
        let clock = ManualSleeper()
        let mouth = ManualSleeper()
        let guide = try makeGuide("ReduceMotionMouthTests.rotation", guideSleeper: clock, mouthSleeper: mouth)
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.isMouthWiggling, "앱을 열 때 멘트도 입만 움직여요")
        #expect(await collectMouths(guide.speech, mouth) == FairyTyping.mouthWiggle())

        await waitFor(clock, [8])
        await clock.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.revealed == FairyLines.rotation[1].count)
        #expect(guide.speech.hopCount == 0)
        #expect(guide.speech.isMouthWiggling)
        #expect(await collectMouths(guide.speech, mouth) == FairyTyping.mouthWiggle())
        await waitFor(clock, [8])
        #expect(await clock.pending == [8], "간격은 그대로 8초")
    }

    @Test("조명 대답과 원래 멘트로 돌아갈 때도 입만 오물오물")
    func lampReplyAndReturnWiggle() async throws {
        let clock = ManualSleeper()
        let mouth = ManualSleeper()
        let guide = try makeGuide("ReduceMotionMouthTests.lamp", guideSleeper: clock, mouthSleeper: mouth)
        guide.enter(.appLaunch, animated: false)
        _ = await collectMouths(guide.speech, mouth)
        let before = guide.speech.message

        guide.toggleLight(animated: false)
        #expect(guide.speech.message == FairyLines.lightsOff)
        #expect(guide.speech.isMouthWiggling)
        #expect(await collectMouths(guide.speech, mouth) == FairyTyping.mouthWiggle())

        await waitFor(clock, [KitchenGuide.lightReplyHold])
        await clock.fire(KitchenGuide.lightReplyHold)
        await settle { guide.speech.message == before }
        #expect(guide.speech.revealed == before.count)
        #expect(guide.speech.isMouthWiggling, "돌아갈 때도 입만")
        #expect(await collectMouths(guide.speech, mouth) == FairyTyping.mouthWiggle())
        #expect(guide.speech.hopCount == 0)
    }

    @Test("첫 방문 멘트도 입만 오물오물")
    func firstVisitLineWiggles() async throws {
        let clock = ManualSleeper()
        let mouth = ManualSleeper()
        let guide = try makeGuide("ReduceMotionMouthTests.first", guideSleeper: clock, mouthSleeper: mouth,
                                  firstVisitDone: false)
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(guide.speech.hopCount == 0)
        #expect(await collectMouths(guide.speech, mouth) == FairyTyping.mouthWiggle())
    }
}
