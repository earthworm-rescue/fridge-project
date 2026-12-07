import Testing
import Foundation
import CoreGraphics
@testable import Fridge

@Suite("First visit flow (D안)")
struct FirstVisitFlowTests {
    @Test("처음엔 이름표만, 화살표는 없어요")
    func startsWithLabels() {
        let flow = FirstVisitFlow()
        #expect(flow.showsLabels)
        #expect(!flow.showsArrow)
    }

    @Test("글자가 끝나면 3초 시계를 한 번만 시작하고, 시계가 끝나면 화살표")
    func arrowAfterTypingAndTimer() {
        var flow = FirstVisitFlow()
        #expect(flow.typingFinished() == .startArrowTimer)
        #expect(flow.typingFinished() == .none)
        #expect(!flow.showsArrow)
        flow.arrowTimerFired()
        #expect(flow.showsArrow)
        #expect(flow.showsLabels)
        #expect(FirstVisitFlow.arrowDelay == 3)
    }

    @Test("공간을 누르면 이름표 · 화살표가 사라지고 잠깐 뒤 열어요",
          arguments: SpaceKey.allCases)
    func tapSpaceOpensAfterDelay(space: SpaceKey) {
        var flow = FirstVisitFlow()
        _ = flow.typingFinished()
        flow.arrowTimerFired()
        #expect(flow.tap(.space(space), instant: false) == .openAfterDelay(space))
        #expect(!flow.showsLabels)
        #expect(!flow.showsArrow)
        #expect(flow.openingSpace == space)
        #expect((0.6...0.7).contains(FirstVisitFlow.openDelay))
    }

    @Test("기다리는 동안 다시 누르면 고른 공간을 바로 열어요")
    func tapAgainOpensNow() {
        var flow = FirstVisitFlow()
        _ = flow.tap(.space(.freezer), instant: false)
        #expect(flow.tap(.space(.fridge), instant: false) == .openNow(.freezer))
    }

    @Test("동작 줄이기 · VoiceOver면 바로 열어요")
    func instantOpens() {
        var flow = FirstVisitFlow()
        #expect(flow.tap(.space(.pantry), instant: true) == .openNow(.pantry))
    }

    @Test("장바구니는 첫 방문을 끝내지 않고 평소처럼 장보기로 가요")
    func basketPassesThrough() {
        var flow = FirstVisitFlow()
        #expect(flow.tap(.shopping, instant: false) == .passThrough)
        #expect(flow.showsLabels)
    }

    @Test("시트가 열리면 끝나고, 그 뒤 누르기는 평소처럼")
    func finishesOnSheetOpen() {
        var flow = FirstVisitFlow()
        _ = flow.tap(.space(.seasoning), instant: false)
        flow.sheetOpened()
        #expect(flow.isFinished)
        #expect(flow.tap(.space(.fridge), instant: false) == .passThrough)
    }

    @Test("화살표 시계가 누른 뒤에 끝나도 화살표는 나오지 않아요")
    func lateTimerIgnored() {
        var flow = FirstVisitFlow()
        _ = flow.typingFinished()
        _ = flow.tap(.space(.fridge), instant: false)
        flow.arrowTimerFired()
        #expect(!flow.showsArrow)
    }
}

@MainActor
@Suite("Kitchen guide first visit")
struct KitchenGuideFirstVisitTests {
    private func makeGuide(_ name: String) throws -> (KitchenGuide, FairyGuideStore) {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        // 기다림 없이 바로 지나가는 시계.
        let guide = KitchenGuide(speech: FairySpeech(sleep: { _ in await Task.yield() }), store: store,
                                 sleep: { _ in await Task.yield() })
        return (guide, store)
    }

    private func settle() async {
        for _ in 0..<500 { await Task.yield() }
    }

    @Test("글자가 끝나면 (3초 뒤) 화살표가 나와요")
    func arrowAppearsAfterTyping() async throws {
        let (guide, _) = try makeGuide("KitchenGuideFirstVisitTests.arrow")
        guide.enter(.appLaunch, animated: true)
        #expect(guide.overlay?.showsLabels == true)
        #expect(guide.overlay?.showsArrow == false)
        await settle()
        #expect(guide.overlay?.showsArrow == true)
    }

    @Test("공간을 누르면 반짝임 · 말풍선 뒤에 그 공간을 열고, 시트가 열리면 첫 방문이 끝나 저장돼요")
    func tapOpensAfterDelay() async throws {
        let (guide, store) = try makeGuide("KitchenGuideFirstVisitTests.open")
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: false)
        let tap = KitchenTap(point: CGPoint(x: 190, y: 220), screenX: 190)
        #expect(guide.tap(.space(.fridge), at: tap, instant: false))
        #expect(guide.overlay?.opening == FirstVisitOverlayState.Opening(space: .fridge, tap: tap))
        #expect(guide.overlay?.showsLabels == false)
        await settle()
        #expect(opened == [.fridge])
        guide.spaceSheetOpened()
        #expect(guide.overlay == nil)
        #expect(store.isFirstVisitComplete)
        // 끝난 뒤 누르기는 바깥이 처리해요.
        #expect(!guide.tap(.space(.freezer), at: nil, instant: false))
    }

    @Test("동작 줄이기 · VoiceOver면 바로 열어요")
    func instantOpen() throws {
        let (guide, _) = try makeGuide("KitchenGuideFirstVisitTests.instant")
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: false)
        #expect(guide.tap(.space(.seasoning), at: nil, instant: true))
        #expect(opened == [.seasoning])
    }

    @Test("장바구니는 첫 방문 안내가 처리하지 않아요")
    func basketPassesThrough() throws {
        let (guide, _) = try makeGuide("KitchenGuideFirstVisitTests.basket")
        guide.enter(.appLaunch, animated: false)
        #expect(!guide.tap(.shopping, at: nil, instant: false))
        #expect(guide.isFirstVisit)
    }
}
