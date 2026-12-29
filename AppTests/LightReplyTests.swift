import Testing
import Foundation
@testable import Fridge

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

    /// 살아 있는 시계가 `expected`가 될 때까지 기다려요 (취소 · 새 시계가 비동기로 반영돼요).
    private func waitFor(_ sleeper: ManualSleeper, _ expected: [Double]) async {
        for _ in 0..<5000 where await sleeper.pending.sorted() != expected.sorted() { await Task.yield() }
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
        // 글자가 다 나오기 전에는 3초를 세지 않고, 5초 돌려 쓰기 시계도 멈춰요.
        #expect(!(await sleeper.pending.contains(3)))
        await settle { !guide.speech.isTyping }
        await waitFor(sleeper, [3])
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
        // 원래 멘트가 다 나온 뒤에는 3초는 더 세지 않고, 돌려 쓰기 5초를 처음부터 세요.
        await waitFor(sleeper, [KitchenGuide.rotationInterval])
        #expect(await sleeper.pending == [5])
    }

    @Test("3초 안에 다시 누르면 새 대답으로 바뀌고 3초를 다시 세요. 돌아갈 멘트는 처음 것이에요")
    func tapAgainRestarts() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("LightReplyTests.again", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        let before = guide.speech.message

        guide.toggleLight(animated: false)
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3])
        guide.toggleLight(animated: false)
        // 앞 3초 시계는 취소되고 새 시계 하나만 남아요.
        for _ in 0..<20 { await Task.yield() }
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3])
        #expect(guide.speech.message == FairyLines.lightsOn)
        #expect(guide.lineBeforeLightReply == before)
        await sleeper.fire(3)
        await settle { guide.speech.message == before }
        #expect(guide.speech.message == before)
        #expect(!guide.isNight)
    }

    @Test("전등 안내는 밤이면 '켤 수 있어요', 낮이면 '끌 수 있어요'. 다른 멘트와 순서는 그대로예요 (2026-12-29)")
    func lampLineFollowsNight() throws {
        for isNight in [false, true] {
            let (guide, store) = try makeGuide("LightReplyTests.lamp.\(isNight)", sleeper: ManualSleeper())
            if isNight { guide.toggleLight(animated: false) }
            var said: [String] = []
            for _ in FairyLines.rotation {
                guide.enter(.returnFromOtherTab, animated: false)
                said.append(guide.speech.message)
            }
            var expected = FairyLines.rotation
            #expect(expected[3] == "전등을 누르면 불을 끌 수 있어요")
            if isNight { expected[3] = "전등을 누르면 불을 켤 수 있어요" }
            #expect(said == expected)
            #expect(store.isNight == isNight)
        }
    }

    @Test("전등 안내 중에 조명을 누르면 바로 대답하고, 돌아올 때는 바뀐 낮 · 밤에 맞는 전등 안내예요")
    func lampLineReturnsForNewLight() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("LightReplyTests.lampReturn", sleeper: sleeper)
        store.rotation = FairyRotation(order: Array(0..<7), position: 3, last: 2)
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.message == FairyLines.lampByDay)

        for (reply, line) in [(FairyLines.lightsOff, FairyLines.lampAtNight), (FairyLines.lightsOn, FairyLines.lampByDay)] {
            guide.toggleLight(animated: false)
            #expect(guide.speech.message == reply)
            await waitFor(sleeper, [3])
            await sleeper.fire(3)
            await settle { guide.speech.message == line }
            #expect(guide.speech.message == line)
            await waitFor(sleeper, [KitchenGuide.rotationInterval])
        }

        // 껐다가 3초 안에 다시 켜면 낮 문구로 돌아와요.
        guide.toggleLight(animated: false)
        guide.toggleLight(animated: false)
        for _ in 0..<20 { await Task.yield() }
        await waitFor(sleeper, [3])
        await sleeper.fire(3)
        await settle { guide.speech.message == FairyLines.lampByDay }
        #expect(guide.speech.message == FairyLines.lampByDay)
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
        await waitFor(sleeper, [3])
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
        await waitFor(sleeper, [3])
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
