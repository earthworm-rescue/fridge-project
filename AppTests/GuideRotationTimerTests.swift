import Testing
import Foundation
@testable import Fridge

/// 돌려 쓰기 8초 · 폴짝 규칙 (기능 명세 10-1 · 10-2, 2026-12-08 사용자 결정).
@MainActor
@Suite("Guide rotation every 8s")
struct GuideRotationTimerTests {
    private func makeGuide(_ name: String, sleeper: ManualSleeper,
                           firstVisitDone: Bool = true) throws -> (KitchenGuide, FairyGuideStore) {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        store.isFirstVisitComplete = firstVisitDone
        let guide = KitchenGuide(speech: FairySpeech(sleep: { _ in await Task.yield() }), store: store,
                                 sleep: { try await sleeper.sleep($0) })
        return (guide, store)
    }

    private func waitFor(_ sleeper: ManualSleeper, _ expected: [Double]) async {
        for _ in 0..<5000 where await sleeper.pending.sorted() != expected.sorted() { await Task.yield() }
    }

    private func settle(_ until: @MainActor () -> Bool) async {
        for _ in 0..<5000 where !until() { await Task.yield() }
    }

    @Test("글자가 다 나오고 8초 뒤 다음 멘트로, 폴짝 없이. 그다음도 8초마다")
    func advancesEveryEightSeconds() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("GuideRotationTimerTests.advance", sleeper: sleeper)
        #expect(KitchenGuide.rotationInterval == 8)
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[0])
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])

        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.message == FairyLines.rotation[1])
        #expect(guide.speech.hopCount == 0)
        #expect(store.rotation.position == 2, "순서가 넘어가고 저장돼요")
        await waitFor(sleeper, [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[2] }
        #expect(guide.speech.message == FairyLines.rotation[2])
    }

    /// 글자 시계를 한 박자씩 깨우며 입이 벌어진 적이 있는지 봐요 (글자가 다 나올 때까지).
    private func typeThrough(_ speech: FairySpeech, _ typing: ManualSleeper) async -> Bool {
        var sawOpenMouth = false
        for _ in 0..<200 where speech.isTyping {
            for _ in 0..<5000 where await typing.pending.isEmpty && speech.isTyping { await Task.yield() }
            guard let next = await typing.pending.first else { break }
            let before = speech.revealed
            await typing.fire(next)
            await settle { speech.revealed != before || !speech.isTyping || speech.mouth == .closed }
            if speech.mouth != .closed { sawOpenMouth = true }
        }
        return sawOpenMouth
    }

    @Test("8초로 바뀔 때도 한 글자씩 나오고 입이 움직여요 (폴짝은 없음)")
    func eightSecondChangeTypesWithMouth() async throws {
        let sleeper = ManualSleeper()
        let typing = ManualSleeper()
        let defaults = try #require(UserDefaults(suiteName: "GuideRotationTimerTests.mouth"))
        defaults.removePersistentDomain(forName: "GuideRotationTimerTests.mouth")
        let store = FairyGuideStore(defaults: defaults)
        store.isFirstVisitComplete = true
        let guide = KitchenGuide(speech: FairySpeech(sleep: { try await typing.sleep($0) }), store: store,
                                 sleep: { try await sleeper.sleep($0) })
        guide.enter(.appLaunch, animated: true)
        #expect(guide.speech.hopCount == 0, "앱을 열 때는 폴짝하지 않아요")
        #expect(!guide.speech.isHopping)
        #expect(await typeThrough(guide.speech, typing), "말할 때 입이 움직여요")
        #expect(!guide.speech.isTyping)
        await waitFor(sleeper, [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.isTyping, "한 글자씩 나와요")
        #expect(guide.speech.revealed < FairyLines.rotation[1].count)
        #expect(await typeThrough(guide.speech, typing))
        #expect(guide.speech.hopCount == 0, "8초로 바뀔 때 폴짝하지 않아요")
    }

    @Test("동작 줄이기: 글자는 한 번에 바뀌고 간격은 같아요")
    func reduceMotionSwapsAtOnce() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.reduce", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        await waitFor(sleeper, [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.revealed == FairyLines.rotation[1].count)
        #expect(!guide.speech.isTyping)
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
    }

    @Test("시트가 열려 있으면 세지 않고, 닫고 돌아오면 멘트는 그대로 8초를 처음부터 세요")
    func sheetPausesAndRestarts() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.sheet", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        await waitFor(sleeper, [8])
        guide.spaceSheetOpened(hasItems: false)
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
        #expect(!guide.isRotationTimerRunning)
        guide.enter(.sheetClosed, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[0], "시트를 닫아도 멘트는 그대로")
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.message == FairyLines.rotation[1])
    }

    @Test("다른 탭에 가 있으면 세지 않고, 돌아오면 새 멘트 + 8초")
    func otherTabPauses() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.tab", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        await waitFor(sleeper, [8])
        guide.leave()
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
        guide.enter(.returnFromOtherTab, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[1])
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
    }

    @Test("카드를 누르면 8초를 처음부터 다시 세요 (시계는 하나만)")
    func cardTapRestarts() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.card", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        // 글자가 나오는 중에 누르면 남은 글자가 한 번에 나오고 그때부터 8초.
        #expect(guide.speech.isTyping)
        #expect(await sleeper.pending.isEmpty)
        guide.speech.skip()
        guide.cardTapped()
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        // 다 나온 뒤 다시 누르면 앞 시계를 버리고 새로 세요.
        guide.cardTapped()
        for _ in 0..<50 { await Task.yield() }
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.message == FairyLines.rotation[1])
    }

    @Test("조명 대답이 나와 있는 동안은 세지 않고, 대답 뒤 원래 멘트로 돌아오면 8초를 처음부터 세요")
    func lightReplyPausesThenRestarts() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.light", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        await waitFor(sleeper, [8])
        guide.toggleLight(animated: true)
        #expect(guide.speech.hopCount == 1, "조명을 누르면 폴짝해요")
        await settle { !guide.speech.isTyping }
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3], "대답 중엔 8초 시계가 없어요")
        await sleeper.fire(3)
        await settle { guide.speech.message == FairyLines.rotation[0] && !guide.speech.isTyping }
        #expect(guide.speech.hopCount == 1, "대답 뒤 돌아갈 때는 폴짝하지 않아요")
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        await sleeper.fire(8)
        await settle { guide.speech.message == FairyLines.rotation[1] }
        #expect(guide.speech.message == FairyLines.rotation[1], "돌려 쓰기 순서는 대답으로 넘어가지 않았어요")
    }

    @Test("첫 방문 중에는 세지 않고, 첫 방문 멘트는 폴짝 없이 나와요")
    func firstVisitDoesNotRotate() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("GuideRotationTimerTests.first", sleeper: sleeper, firstVisitDone: false)
        guide.enter(.appLaunch, animated: true)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(guide.speech.hopCount == 0)
        await settle { !guide.speech.isTyping }
        // 첫 방문 E안의 3초 재촉 시계만 있어요.
        await waitFor(sleeper, [FirstVisitFlow.nudgeDelay])
        #expect(!(await sleeper.pending.contains(8)))
        #expect(!guide.isRotationTimerRunning)
    }
}
