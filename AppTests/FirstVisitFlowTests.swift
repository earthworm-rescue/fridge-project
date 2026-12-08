import Testing
import Foundation
import CoreGraphics
@testable import Fridge

/// 첫 방문 E안 1~4번 상태 기계 (기능 명세 10-3).
@Suite("First visit flow (E안)")
struct FirstVisitFlowTests {
    @Test("1번: 화살표가 있고 부엌이 잠겨요")
    func startsWithArrow() {
        let flow = FirstVisitFlow()
        #expect(flow.phase == .prompt)
        #expect(flow.showsArrow)
        #expect(!flow.showsSparkle)
        #expect(flow.locksKitchen)
    }

    @Test("글자가 끝나면 3초 재촉 시계를 한 번만, 시계가 끝나면 2번(폴짝 없이)")
    func nudgeAfterTypingAndTimer() {
        var flow = FirstVisitFlow()
        #expect(FirstVisitFlow.nudgeDelay == 3)
        #expect(flow.typingFinished() == .startNudgeTimer)
        #expect(flow.typingFinished() == .none)
        #expect(flow.nudgeTimerFired() == .sayNudge(hop: false))
        #expect(flow.phase == .nudged)
        #expect(flow.showsArrow, "2번에도 화살표는 그대로")
        #expect(flow.nudgeTimerFired() == .none, "재촉은 한 번뿐")
    }

    @Test("VoiceOver면 재촉하지 않아요")
    func noNudgeWithVoiceOver() {
        var flow = FirstVisitFlow()
        #expect(flow.typingFinished(voiceOver: true) == .none)
    }

    @Test("1번에서 냉장고 아닌 곳을 누르면 바로 2번(폴짝), 2번에서 또 누르면 폴짝만",
          arguments: [KitchenDestination.space(.freezer), .space(.pantry), .space(.seasoning), .shopping, .light, nil])
    func otherTapNudges(destination: KitchenDestination?) {
        var flow = FirstVisitFlow()
        #expect(flow.tap(destination, instant: false) == .sayNudge(hop: true))
        #expect(flow.phase == .nudged)
        #expect(flow.tap(destination, instant: false) == .hopOnly)
        #expect(flow.phase == .nudged)
        #expect(flow.typingFinished() == .none, "이미 2번이라 재촉 시계는 없어요")
    }

    @Test("냉장고를 누르면 3번: 반짝임, 화살표 없음, 0.6~0.7초 뒤 열어요")
    func fridgeOpensAfterDelay() {
        var flow = FirstVisitFlow()
        #expect(flow.tap(.space(.fridge), instant: false) == .openAfterDelay)
        #expect(flow.phase == .opening)
        #expect(flow.showsSparkle)
        #expect(!flow.showsArrow)
        #expect(flow.locksKitchen)
        #expect((0.6...0.7).contains(FirstVisitFlow.openDelay))
        #expect(flow.nudgeTimerFired() == .none, "늦게 온 재촉 시계는 무시해요")
    }

    @Test("2번에서도 냉장고를 누르면 열어요")
    func fridgeFromNudge() {
        var flow = FirstVisitFlow()
        _ = flow.nudgeTimerFired()
        #expect(flow.tap(.space(.fridge), instant: false) == .openAfterDelay)
    }

    @Test("기다리는 동안 어디를 누르든 바로 열어요",
          arguments: [KitchenDestination.space(.fridge), .space(.freezer), .shopping, nil])
    func tapAgainSkips(destination: KitchenDestination?) {
        var flow = FirstVisitFlow()
        _ = flow.tap(.space(.fridge), instant: false)
        #expect(flow.tap(destination, instant: false) == .skipToSheet)
    }

    @Test("동작 줄이기 · VoiceOver면 바로 열어요")
    func instantOpens() {
        var flow = FirstVisitFlow()
        #expect(flow.tap(.space(.fridge), instant: true) == .openNow)
    }

    @Test("시트가 열리면 넘겨주고, 그 뒤 누르기는 평소처럼")
    func handedOffPassesThrough() {
        var flow = FirstVisitFlow()
        _ = flow.tap(.space(.fridge), instant: false)
        flow.sheetOpened()
        #expect(flow.phase == .handedOff)
        #expect(!flow.locksKitchen)
        #expect(!flow.showsArrow)
        #expect(!flow.showsSparkle)
        #expect(flow.tap(.space(.pantry), instant: false) == .passThrough)
    }
}

/// 화살표 한 바퀴 3.2초 (디자인 전달 메모).
@Suite("First visit arrow loop")
struct FirstVisitArrowLoopTests {
    @Test("0초엔 비어 있고, 0.7초에 몸통 · 0.85초에 화살촉까지 다 그려요")
    func draws() {
        let start = FirstVisitArrowLoop.frame(at: 0)
        #expect(start.bodyTo == 0)
        #expect(start.headTo == 0)
        let body = FirstVisitArrowLoop.frame(at: 0.7)
        #expect(body.bodyTo == 1)
        #expect(body.headTo < 1)
        let full = FirstVisitArrowLoop.frame(at: 1.5)
        #expect(full == FirstVisitArrowLoop.still)
    }

    @Test("2.4초부터 앞에서 지우고 화살촉은 흐려져, 2.9초 뒤엔 빈 채로, 3.2초에 다시")
    func erasesAndLoops() {
        let erasing = FirstVisitArrowLoop.frame(at: 2.65)
        #expect(erasing.bodyFrom > 0 && erasing.bodyFrom < 1)
        #expect(erasing.headOpacity == 0)
        let empty = FirstVisitArrowLoop.frame(at: 3.0)
        #expect(empty.bodyFrom == 1)
        #expect(FirstVisitArrowLoop.duration == 3.2)
        #expect(FirstVisitArrowLoop.frame(at: 3.2 + 1.5) == FirstVisitArrowLoop.frame(at: 1.5))
    }
}

/// 저장되는 첫 방문 진행 (처음 / 5번부터 / 끝).
@Suite("First visit progress store")
struct FirstVisitProgressStoreTests {
    private func makeDefaults(_ name: String) throws -> UserDefaults {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("처음 켜면 처음부터")
    @MainActor func startsAtStart() throws {
        let store = FairyGuideStore(defaults: try makeDefaults("FirstVisitProgressStoreTests.fresh"))
        #expect(store.firstVisitProgress == .start)
    }

    @Test("D안 때 저장한 \"첫 방문 끝\"은 끝으로 읽어요")
    @MainActor func migratesLegacyFlag() throws {
        let defaults = try makeDefaults("FirstVisitProgressStoreTests.legacy")
        defaults.set(true, forKey: "kitchen.firstVisitComplete")
        let store = FairyGuideStore(defaults: defaults)
        #expect(store.firstVisitProgress == .done)
        store.firstVisitProgress = .fromSheet
        #expect(FairyGuideStore(defaults: defaults).firstVisitProgress == .fromSheet)
        #expect(defaults.object(forKey: "kitchen.firstVisitComplete") == nil)
    }

    @Test("지우면 처음부터")
    @MainActor func resetClears() throws {
        let store = FairyGuideStore(defaults: try makeDefaults("FirstVisitProgressStoreTests.reset"))
        store.firstVisitProgress = .done
        store.reset()
        #expect(store.firstVisitProgress == .start)
    }
}
