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
    @Test("4.25초 한 바퀴: 몸통 0~0.80초 · 화살촉 0.60~0.90 · 0.75~1.00초에 그려요")
    func draws() {
        #expect(FirstVisitArrowLoop.duration == 4.25)
        #expect(FirstVisitArrowLoop.frame(at: 0).trims == [0, 0, 0])
        let mid = FirstVisitArrowLoop.frame(at: 0.4)
        #expect(abs(mid.trims[0] - 0.5) < 0.001, "곡선 가운데는 절반")
        #expect(mid.trims[1] == 0 && mid.trims[2] == 0)
        let early = FirstVisitArrowLoop.frame(at: 0.7)
        #expect(early.trims[0] > 0.9 && early.trims[0] < 1)
        #expect(early.trims[1] > 0 && early.trims[1] < 1)
        #expect(early.trims[2] == 0, "두 번째 화살촉은 0.75초부터")
        #expect(FirstVisitArrowLoop.frame(at: 1.0) == FirstVisitArrowLoop.still)
        #expect(FirstVisitArrowLoop.frame(at: 2.7) == FirstVisitArrowLoop.still)
    }

    @Test("거두기: 몸통 2.72~3.47 · 화살촉 2.84~3.14 · 3.00~3.25초, 3.47~4.25초는 빈 채, 4.25초에 다시")
    func erasesAndLoops() {
        let erasing = FirstVisitArrowLoop.frame(at: 2.99)
        #expect(erasing.trims[0] > 0 && erasing.trims[0] < 1)
        #expect(abs(erasing.trims[1] - 0.5) < 0.001)
        #expect(erasing.trims[2] == 1)
        let headsGone = FirstVisitArrowLoop.frame(at: 3.3)
        #expect(headsGone.trims[1] == 0 && headsGone.trims[2] == 0)
        #expect(headsGone.trims[0] > 0)
        #expect(FirstVisitArrowLoop.frame(at: 3.5).trims == [0, 0, 0])
        #expect(FirstVisitArrowLoop.frame(at: 4.2).trims == [0, 0, 0])
        let again = FirstVisitArrowLoop.frame(at: 4.25 + 0.4).trims
        let first = FirstVisitArrowLoop.frame(at: 0.4).trims
        #expect(zip(again, first).allSatisfy { abs($0 - $1) < 0.0001 })
        #expect(FirstVisitArrowLoop.strokes.count == FirstVisitArrowShape.paths.count)
    }

    @Test("길이가 거의 0인 줄은 숨겨요 (둥근 끝 점이 남지 않게): 그리기 시작 · 거두기 끝 무렵")
    func hidesZeroLengthStrokes() {
        #expect(!FirstVisitArrowLoop.isStrokeVisible(trim: 0))
        #expect(!FirstVisitArrowLoop.isStrokeVisible(trim: 0.001))
        #expect(FirstVisitArrowLoop.isStrokeVisible(trim: 0.01))
        // 몸통 그리기 시작 직후 · 화살촉 그리기 시작 직후 · 거두기 끝 직전은 길이가 아주 짧아요.
        let starting = FirstVisitArrowLoop.frame(at: 0.005).trims[0]
        #expect(starting <= FirstVisitArrowLoop.hiddenTrim, "\(starting)")
        let headStart = FirstVisitArrowLoop.frame(at: 0.601).trims[1]
        #expect(headStart <= FirstVisitArrowLoop.hiddenTrim, "\(headStart)")
        let erasingEnd = FirstVisitArrowLoop.frame(at: 3.469).trims[0]
        #expect(erasingEnd <= FirstVisitArrowLoop.hiddenTrim, "\(erasingEnd)")
        #expect(FirstVisitArrowLoop.still.trims.allSatisfy(FirstVisitArrowLoop.isStrokeVisible(trim:)))
    }

    @Test("곡선 cubic-bezier(0.5, 0, 0.5, 1): 0 · 1 · 가운데 0.5, 대칭")
    func easeCurve() {
        #expect(FirstVisitArrowLoop.ease(0) == 0)
        #expect(FirstVisitArrowLoop.ease(1) == 1)
        #expect(abs(FirstVisitArrowLoop.ease(0.5) - 0.5) < 0.0001)
        #expect(abs(FirstVisitArrowLoop.ease(0.2) + FirstVisitArrowLoop.ease(0.8) - 1) < 0.0001)
        #expect(FirstVisitArrowLoop.ease(0.2) < 0.2)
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

/// 4 → 5 시간표 1.9초, 모두 ease-in-out (2026-12-08 사용자 "더 천천히 · 부드럽게").
@Suite("First visit door scene timeline")
struct FirstVisitDoorTimelineTests {
    @Test("페이드 인 0.4 · 문 0.6 · 머무르기 0.4 · 페이드 아웃 0.5 = 1.9, 시트는 1.4초에")
    func durations() {
        #expect(FirstVisitDoorTimeline.fadeIn == 0.4)
        #expect(FirstVisitDoorTimeline.open == 0.6)
        #expect(FirstVisitDoorTimeline.hold == 0.4)
        #expect(FirstVisitDoorTimeline.fadeOut == 0.5)
        #expect(abs(FirstVisitDoorTimeline.total - 1.9) < 1e-9)
        #expect(abs(FirstVisitDoorTimeline.sheetAt - 1.4) < 1e-9)
    }

    @Test("0초엔 문 닫힌 채 투명, 페이드 인은 ease-in-out (가운데 절반), 0.4초에 다 보이고 문은 아직 닫힘")
    func start() {
        let zero = FirstVisitDoorTimeline.frame(at: 0)
        #expect(zero.sceneOpacity == 0)
        #expect(zero.doorProgress == 0)
        #expect(zero.closedDoorOpacity == 1)
        #expect(FirstVisitDoorTimeline.frame(at: 0.04).sceneOpacity < 0.1, "천천히 시작")
        #expect(abs(FirstVisitDoorTimeline.frame(at: 0.2).sceneOpacity - 0.5) < 0.01)
        let shown = FirstVisitDoorTimeline.frame(at: 0.4)
        #expect(shown.sceneOpacity == 1)
        #expect(shown.doorProgress == 0)
    }

    @Test("문은 ease-in-out으로 1.0초에 다 열리고 Figma 4번 모습(돌아가는 문 없음)으로 머물러요")
    func opens() {
        let early = FirstVisitDoorTimeline.frame(at: 0.4 + 0.06)
        #expect(early.doorProgress < 0.1, "천천히 시작")
        let mid = FirstVisitDoorTimeline.frame(at: 0.4 + 0.3)
        #expect(abs(mid.doorProgress - 0.5) < 0.01, "가운데 시간에 절반")
        #expect(mid.closedDoorOpacity == 1)
        let end = FirstVisitDoorTimeline.frame(at: 1.0)
        #expect(end.doorProgress == 1)
        #expect(end.closedDoorOpacity == 0)
        #expect(FirstVisitDoorTimeline.frame(at: 1.2) == end)
    }

    @Test("1.4초부터 ease-in-out으로 흐려져 1.9초에 사라져요")
    func fadesOut() {
        #expect(FirstVisitDoorTimeline.frame(at: 1.4).sceneOpacity == 1)
        #expect(FirstVisitDoorTimeline.frame(at: 1.45).sceneOpacity > 0.9, "천천히 시작")
        let half = FirstVisitDoorTimeline.frame(at: 1.65).sceneOpacity
        #expect(abs(half - 0.5) < 0.01)
        #expect(FirstVisitDoorTimeline.frame(at: 1.9).sceneOpacity == 0)
    }

    @Test("동작 줄이기: 문은 움직이지 않고 Figma 4번 모습으로 페이드만")
    func reduceMotion() {
        for t in [0.0, 0.1, 0.3, 0.5, 0.9, 1.1, 1.5, 1.8] {
            let frame = FirstVisitDoorTimeline.frame(at: t, reduceMotion: true)
            #expect(frame.doorProgress == 1)
            #expect(frame.closedDoorOpacity == 0)
            #expect(frame.sceneOpacity == FirstVisitDoorTimeline.frame(at: t).sceneOpacity)
        }
    }
}
