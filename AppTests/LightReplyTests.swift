import Testing
import Foundation
@testable import Fridge

/// 기다림을 테스트가 직접 끝내는 시계. 기다리는 시간들을 모아 두고 `fire`로 깨워요.
private actor ManualSleeper {
    private var waiters: [(seconds: Double, continuation: CheckedContinuation<Void, Never>)] = []

    func sleep(_ seconds: Double) async throws {
        await withCheckedContinuation { waiters.append((seconds, $0)) }
        try Task.checkCancellation()
    }

    var pending: [Double] { waiters.map(\.seconds) }

    func fire(_ seconds: Double) {
        let ready = waiters.filter { $0.seconds == seconds }
        waiters.removeAll { $0.seconds == seconds }
        ready.forEach { $0.continuation.resume() }
    }
}

@MainActor
@Suite("Lamp reply returns to the previous line")
struct LightReplyTests {
    private func makeGuide(_ name: String, sleeper: ManualSleeper) throws -> (KitchenGuide, FairyGuideStore) {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        store.isFirstVisitComplete = true
        let guide = KitchenGuide(speech: FairySpeech(sleep: { _ in await Task.yield() }), store: store,
                                 sleep: { try await sleeper.sleep($0) })
        return (guide, store)
    }

    private func waitForTimer(_ sleeper: ManualSleeper, count: Int = 1) async {
        for _ in 0..<2000 where await sleeper.pending.count < count { await Task.yield() }
    }

    private func settle(_ until: @MainActor () -> Bool) async {
        for _ in 0..<2000 where !until() { await Task.yield() }
    }

    @Test("대답 글자가 다 나오면 3초를 세고, 끝나면 누르기 전 멘트로 폴짝 없이 한 글자씩 돌아가요. 순서는 그대로예요")
    func replyReturnsAfterHold() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("LightReplyTests.return", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        let before = guide.speech.message
        let rotation = store.rotation

        guide.toggleLight(animated: true)
        #expect(guide.speech.message == FairyLines.lightsOff)
        #expect(guide.speech.hopCount == 1)
        // 글자가 다 나오기 전에는 3초를 세지 않아요.
        #expect(await sleeper.pending.isEmpty)
        await settle { !guide.speech.isTyping }
        await waitForTimer(sleeper)
        #expect(guide.speech.revealed == FairyLines.lightsOff.count)
        #expect(await sleeper.pending == [KitchenGuide.lightReplyHold])
        #expect(KitchenGuide.lightReplyHold == 3)

        await sleeper.fire(3)
        await settle { guide.speech.message == before }
        #expect(guide.speech.message == before)
        #expect(guide.speech.hopCount == 1, "돌아갈 때는 폴짝하지 않아요")
        #expect(!guide.speech.isHopping)
        await settle { !guide.speech.isTyping }
        #expect(guide.speech.revealed == before.count)
        #expect(guide.lineBeforeLightReply == nil)
        #expect(guide.isNight, "멘트만 돌아가고 밤은 그대로예요")
        #expect(store.rotation == rotation, "돌려 쓰기 순서는 넘어가지 않아요")
        // 원래 멘트가 다 나온 뒤에는 더 세지 않아요.
        #expect(await sleeper.pending.isEmpty)
    }

    @Test("3초 안에 다시 누르면 새 대답으로 바뀌고 3초를 다시 세요. 돌아갈 멘트는 처음 것이에요")
    func tapAgainRestarts() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("LightReplyTests.again", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        let before = guide.speech.message

        guide.toggleLight(animated: false)
        await waitForTimer(sleeper)
        #expect(await sleeper.pending == [3])
        guide.toggleLight(animated: false)
        await waitForTimer(sleeper, count: 2)
        #expect(guide.speech.message == FairyLines.lightsOn)
        #expect(guide.lineBeforeLightReply == before)
        // 앞 시계는 취소됐고 새 시계 하나만 남아요 (취소된 것은 깨워도 아무 일 없어요).
        await sleeper.fire(3)
        await settle { guide.speech.message == before }
        #expect(guide.speech.message == before)
        #expect(!guide.isNight)
    }

    @Test("동작 줄이기: 글자는 한 번에 바뀌고, 3초 뒤 돌아가는 것은 같아요")
    func reduceMotion() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("LightReplyTests.reduce", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        let before = guide.speech.message

        guide.toggleLight(animated: false)
        #expect(guide.speech.message == FairyLines.lightsOff)
        #expect(guide.speech.revealed == FairyLines.lightsOff.count)
        #expect(!guide.speech.isTyping)
        await waitForTimer(sleeper)
        #expect(await sleeper.pending == [3])
        await sleeper.fire(3)
        await settle { guide.speech.message == before }
        #expect(guide.speech.revealed == before.count, "돌아갈 때도 한 번에")
        #expect(!guide.speech.isTyping)
        #expect(guide.speech.hopCount == 0)
    }

    @Test("대답 중에 새로 들어오면 새 멘트가 그대로 있고 대답 시계는 버려요")
    func newVisitCancelsReturn() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("LightReplyTests.visit", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.toggleLight(animated: false)
        await waitForTimer(sleeper)
        guide.enter(.returnFromOtherTab, animated: false)
        let fresh = guide.speech.message
        #expect(guide.lineBeforeLightReply == nil)
        await sleeper.fire(3)
        for _ in 0..<50 { await Task.yield() }
        #expect(guide.speech.message == fresh)
    }

    @Test("폴짝 없이 말하기: 폴짝 수가 늘지 않고 첫 글자부터 바로 나와요")
    func sayWithoutHop() async {
        let speech = FairySpeech(sleep: { _ in await Task.yield() })
        speech.say("다시 한 줄", animated: true, hop: false)
        #expect(speech.hopCount == 0)
        #expect(!speech.isHopping)
        #expect(speech.isTyping)
        while speech.isTyping { await Task.yield() }
        #expect(speech.revealed == "다시 한 줄".count)
    }
}
