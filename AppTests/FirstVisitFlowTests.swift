import Testing
import Foundation
import CoreGraphics
import SwiftUI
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

    @Test("냉장고를 누르면 3번: 반짝임, 화살표 없음, 4번 장면 뒤 열어요")
    func fridgeOpensAfterDelay() {
        var flow = FirstVisitFlow()
        #expect(flow.tap(.space(.fridge), instant: false) == .openAfterDelay)
        #expect(flow.phase == .opening)
        #expect(flow.showsSparkle)
        #expect(!flow.showsArrow)
        #expect(flow.locksKitchen)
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

    @Test("VoiceOver면 바로 열어요")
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

    @Test("고리 두 개 화살표 3줄이 Figma 보이는 화살표 틀 (150, 132) 60.22×88.47 → 그림 (141, 132)에 들어가요")
    @MainActor
    func visibleArrowFrame() {
        let paths = FirstVisitArrowShape.paths
        #expect(paths.count == 3)
        let bounds = paths.dropFirst().reduce(paths[0].boundingRect) { $0.union($1.boundingRect) }
        let origin = FirstVisitOverlay.arrowOrigin
        #expect(abs(bounds.minX + origin.x - 141) < 0.5)
        #expect(abs(bounds.minY + origin.y - 132) < 0.5)
        #expect(abs(bounds.width - 60.22) < 0.5)
        #expect(abs(bounds.height - 88.47) < 0.5)
        // 화살촉 두 줄은 몸통 끝(화살 끝)에서 시작해요.
        let tip = paths[0].currentPoint ?? .zero
        for head in paths.dropFirst() {
            let start = head.trimmedPath(from: 0, to: 0.001).boundingRect.origin
            #expect(hypot(start.x - tip.x, start.y - tip.y) < 6)
        }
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

/// 3 → 4 → 5 시간표 1.15초 (2026-12-08 사용자 결정).
@Suite("First visit door scene timeline")
struct FirstVisitDoorTimelineTests {
    @Test("페이드 인 0.2 · 문 0.45 · 머무르기 0.25 · 페이드 아웃 0.25 = 1.15, 시트는 0.9초에")
    func durations() {
        #expect(FirstVisitDoorTimeline.fadeIn == 0.2)
        #expect(FirstVisitDoorTimeline.open == 0.45)
        #expect(FirstVisitDoorTimeline.hold == 0.25)
        #expect(FirstVisitDoorTimeline.fadeOut == 0.25)
        #expect(abs(FirstVisitDoorTimeline.total - 1.15) < 1e-9)
        #expect(abs(FirstVisitDoorTimeline.sheetAt - 0.9) < 1e-9)
    }

    @Test("0초엔 문 닫힌 채 투명, 0.2초에 다 보이고 문은 아직 닫힘")
    func start() {
        let zero = FirstVisitDoorTimeline.frame(at: 0)
        #expect(zero.sceneOpacity == 0)
        #expect(zero.doorProgress == 0)
        #expect(zero.closedDoorOpacity == 1)
        let shown = FirstVisitDoorTimeline.frame(at: 0.2)
        #expect(shown.sceneOpacity == 1)
        #expect(shown.doorProgress == 0)
    }

    @Test("문은 ease-out으로 0.65초에 다 열리고 Figma 4번 모습(돌아가는 문 없음)으로 머물러요")
    func opens() {
        let mid = FirstVisitDoorTimeline.frame(at: 0.2 + 0.225)
        #expect(mid.doorProgress > 0.5, "ease-out이라 절반 시간에 절반보다 많이 열려요")
        #expect(mid.closedDoorOpacity == 1)
        let end = FirstVisitDoorTimeline.frame(at: 0.65)
        #expect(end.doorProgress == 1)
        #expect(end.closedDoorOpacity == 0)
        #expect(FirstVisitDoorTimeline.frame(at: 0.8) == end)
    }

    @Test("0.9초부터 흐려져 1.15초에 사라져요")
    func fadesOut() {
        #expect(FirstVisitDoorTimeline.frame(at: 0.9).sceneOpacity == 1)
        let half = FirstVisitDoorTimeline.frame(at: 1.025).sceneOpacity
        #expect(half > 0.4 && half < 0.6)
        #expect(FirstVisitDoorTimeline.frame(at: 1.15).sceneOpacity == 0)
    }

    @Test("동작 줄이기: 문은 움직이지 않고 Figma 4번 모습으로 페이드만")
    func reduceMotion() {
        for t in [0.0, 0.1, 0.3, 0.5, 0.9, 1.1] {
            let frame = FirstVisitDoorTimeline.frame(at: t, reduceMotion: true)
            #expect(frame.doorProgress == 1)
            #expect(frame.closedDoorOpacity == 0)
            #expect(frame.sceneOpacity == FirstVisitDoorTimeline.frame(at: t).sceneOpacity)
        }
    }
}
