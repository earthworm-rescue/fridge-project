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

/// 3 → 4 → 5 "카메라가 다가가기" (2026-12-08 사용자 결정 — 화면 두 장이 반투명으로 겹치는 순간이 없어요). 모두 ease-in-out.
@Suite("First visit door scene timeline")
struct FirstVisitDoorTimelineTests {
    @Test("다가가기 0.6 (카드 등 0.3) · 문 0.6 · 머무르기 0.3 → 시트 1.5초, 시트가 덮은 뒤 2.2초에 거둬요 (누른 뒤 2.3 · 3.0초)")
    func durations() {
        #expect(FirstVisitDoorTimeline.pushIn == 0.6)
        #expect(FirstVisitDoorTimeline.chromeFade == 0.3)
        #expect(FirstVisitDoorTimeline.open == 0.6)
        #expect(FirstVisitDoorTimeline.hold == 0.3)
        #expect(abs(FirstVisitDoorTimeline.sheetAt - 1.5) < 1e-9)
        #expect(FirstVisitDoorTimeline.sheetCover == 0.7)
        #expect(abs(FirstVisitDoorTimeline.total - 2.2) < 1e-9)
        #expect(abs(FirstVisitFlow.sheetAfterTap - 2.3) < 1e-9, "시트가 약 0.5초에 올라와 눈에 보이는 흐름은 약 2.8초")
        #expect(abs(FirstVisitFlow.doneAfterTap - 3.0) < 1e-9, "시트 뒤에서 거두기까지")
    }

    @Test("장면이 없으면 (nil) 평소 부엌 — 클로즈업은 그리지 않아요 (앱을 켤 때 클로즈업이 비치던 문제 지킴)")
    func restHasNoCloseup() {
        let rest = FirstVisitDoorTimeline.frame(at: nil)
        #expect(rest == .rest)
        #expect(!rest.showsCloseup)
        #expect(rest.pushIn == 0)
        #expect(rest.chromeOpacity == 1)
    }

    @Test("다가가기 동안엔 클로즈업이 뷰에 없고, 0.6초 그 순간부터 한 번에 (투명도 없이) 나와요")
    func closeupOnlyAfterPushIn() {
        for t in [-1.0, 0, 0.1, 0.3, 0.5, 0.599] {
            #expect(!FirstVisitDoorTimeline.frame(at: t).showsCloseup, "t = \(t)")
        }
        for t in [0.6, 0.9, 1.5, 1.9, 2.5] {
            #expect(FirstVisitDoorTimeline.frame(at: t).showsCloseup, "t = \(t)")
        }
        let swap = FirstVisitDoorTimeline.frame(at: 0.6)
        #expect(swap.pushIn == 1, "바꿔 끼우는 순간 부엌은 다 다가간 모습")
        #expect(swap.doorProgress == 0, "문은 아직 닫힘")
        #expect(swap.closedDoorOpacity == 1)
        #expect(swap.chromeOpacity == 0)
    }

    @Test("다가가기는 ease-in-out 0.6초, 카드 · 탭 바 · 요정 버튼은 앞 0.3초에 사라져요")
    func pushInAndChrome() {
        #expect(FirstVisitDoorTimeline.frame(at: 0).pushIn == 0)
        #expect(FirstVisitDoorTimeline.frame(at: 0.04).pushIn < 0.05, "천천히 시작")
        #expect(abs(FirstVisitDoorTimeline.frame(at: 0.3).pushIn - 0.5) < 0.01, "가운데 시간에 절반")
        #expect(FirstVisitDoorTimeline.frame(at: 0).chromeOpacity == 1)
        #expect(abs(FirstVisitDoorTimeline.frame(at: 0.15).chromeOpacity - 0.5) < 0.01)
        #expect(FirstVisitDoorTimeline.frame(at: 0.3).chromeOpacity == 0)
        #expect(FirstVisitDoorTimeline.frame(at: 1.0).chromeOpacity == 0)
    }

    @Test("문은 0.6초부터 ease-in-out으로 1.2초에 다 열리고 Figma 4번 모습으로 머물러요 (클로즈업은 흐려지지 않음)")
    func opens() {
        let early = FirstVisitDoorTimeline.frame(at: 0.6 + 0.06)
        #expect(early.doorProgress < 0.1, "천천히 시작")
        let mid = FirstVisitDoorTimeline.frame(at: 0.6 + 0.3)
        #expect(abs(mid.doorProgress - 0.5) < 0.01, "가운데 시간에 절반")
        #expect(mid.closedDoorOpacity == 1)
        let end = FirstVisitDoorTimeline.frame(at: 1.2)
        #expect(end.doorProgress == 1)
        #expect(end.closedDoorOpacity == 0)
        #expect(FirstVisitDoorTimeline.frame(at: 1.5) == end)
        #expect(FirstVisitDoorTimeline.frame(at: 1.9) == end, "시트가 덮는 동안에도 그대로")
    }

    @Test("밤 다가가기: 밤 그림이 다가가기와 같이 낮으로 밝아져 0.6초에 낮, 상태 바는 0.3초에 낮 글자색")
    func nightPushInBrightensToDay() {
        #expect(FirstVisitDoorTimeline.frame(at: 0).nightBlend(isNight: true) == 1, "시작은 밤 그대로")
        #expect(FirstVisitDoorTimeline.frame(at: 0).darkStatusBar(isNight: true))
        let mid = FirstVisitDoorTimeline.frame(at: 0.3)
        #expect(abs((mid.nightBlend(isNight: true) ?? -1) - 0.5) < 0.01, "가운데 시간에 절반 (다가가기와 같은 곡선)")
        #expect(!mid.darkStatusBar(isNight: true), "0.3초에 낮 글자색")
        #expect(FirstVisitDoorTimeline.frame(at: 0.29).darkStatusBar(isNight: true))
        #expect(FirstVisitDoorTimeline.frame(at: 0.6).nightBlend(isNight: true) == 0, "바꿔 끼우는 순간 낮 — 낮 클로즈업과 같아요")
        #expect(FirstVisitDoorTimeline.frame(at: 1.5).nightBlend(isNight: true) == 0)
        #expect(!FirstVisitDoorTimeline.frame(at: 1.5).darkStatusBar(isNight: true))
        #expect(FirstVisitDoorTimeline.frame(at: 0.3).nightBlend(isNight: false) == nil, "낮엔 상관없음")
        #expect(!FirstVisitDoorTimeline.frame(at: 0).darkStatusBar(isNight: false))
    }

    @Test("밤: 장면을 거두면 (시트 뒤) 부엌 · 상태 바가 밤으로 돌아와요")
    func nightRestoredAfterReset() {
        let rest = FirstVisitDoorTimeline.frame(at: nil)
        #expect(rest.nightBlend(isNight: true) == nil, "nil = 부엌이 isNight(밤)대로")
        #expect(rest.darkStatusBar(isNight: true))
        #expect(FirstVisitDoorTimeline.frame(at: 0.3, reduceMotion: true).nightBlend(isNight: true) == nil, "동작 줄이기는 장면 없음")
    }

    @Test("밤 다가가기: 불빛 그림을 뒤에서 같은 크기 비트맵으로 미리 그려 두고, 다 쓰면 돌려줘요")
    @MainActor func nightLightBitmaps() async {
        let bitmaps = KitchenPieceBitmaps()
        bitmaps.prepare(scale: 3)
        for _ in 0..<500 where bitmaps.images.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
        for piece in [KitchenNightLight.litFurniture, KitchenNightLight.floorLight] {
            let image = bitmaps.image(piece.asset)
            #expect(image != nil, "\(piece.asset)")
            // 비트맵은 픽셀 단위로 올림 (1픽셀 = 1/3pt 안쪽).
            #expect(abs((image?.size.width ?? 0) - piece.frame.width) < 1.0 / 3, "SwiftUI가 그리는 크기 그대로")
            #expect(abs((image?.size.height ?? 0) - piece.frame.height) < 1.0 / 3)
            #expect(image?.scale == 3)
        }
        bitmaps.release()
        #expect(bitmaps.images.isEmpty)
    }

    @Test("동작 줄이기: 다가가기 · 클로즈업 없이 늘 평소 부엌 (3번 뒤 시트가 바로)")
    func reduceMotion() {
        for t in [0.0, 0.1, 0.3, 0.6, 0.9, 1.5, 1.8] {
            #expect(FirstVisitDoorTimeline.frame(at: t, reduceMotion: true) == .rest)
        }
    }
}

/// 다가가기 기하 — 끝에서 부엌 오른쪽 문이 클로즈업 닫힌 문에 정확히 와요.
@MainActor
@Suite("First visit push-in geometry")
struct FirstVisitPushInTests {
    @Test("402 폭 Figma 자리: ×2.0355, 진행 1에서 부엌 문 네 귀퉁이가 클로즈업 닫힌 문과 겹쳐요")
    func mapsDoorOntoCloseup() {
        let kitchenDoor = KitchenDoorWobble.doorFrame.offsetBy(dx: 0, dy: 0)
        let closeup = FirstVisitPushIn.closeupDoor(screenWidth: 402)
        #expect(closeup == FirstVisitDoorScene.closedDoorFrame)
        let push = FirstVisitPushIn(kitchenDoor: kitchenDoor, closeupDoor: closeup)
        #expect(abs(push.scale - 2.0355) < 0.001)
        for corner in [CGPoint(x: kitchenDoor.minX, y: kitchenDoor.minY), CGPoint(x: kitchenDoor.maxX, y: kitchenDoor.maxY)] {
            let p = push.apply(corner, progress: 1)
            let target = CGPoint(x: corner.x == kitchenDoor.minX ? closeup.minX : closeup.maxX,
                                 y: corner.y == kitchenDoor.minY ? closeup.minY : closeup.maxY)
            #expect(abs(p.x - target.x) < 0.01 && abs(p.y - target.y) < 0.01)
        }
        #expect(push.scale(at: 0) == 1)
        #expect(push.apply(CGPoint(x: 10, y: 20), progress: 0) == CGPoint(x: 10, y: 20), "0이면 그대로")
        #expect(push.apply(push.anchor, progress: 0.5) == push.anchor, "고정점은 움직이지 않아요")
    }

    @Test("다른 화면 (폭 · 그림 위 끝 · 민 거리가 달라도) 실제 문 자리로 기준점을 잡아요")
    func otherScreens() {
        for (width, top, scrollX) in [(402.0, 0.0, 0.0), (393.0, -20.0, 0.0), (440.0, 40.0, 0.0), (402.0, 0.0, 300.0)] {
            let push = KitchenMainView.pushIn(screenWidth: width, illustrationTop: top, scrollX: scrollX)
            let door = KitchenDoorWobble.doorFrame.offsetBy(dx: -scrollX, dy: top)
            let target = FirstVisitPushIn.closeupDoor(screenWidth: width)
            let a = push.apply(CGPoint(x: door.minX, y: door.minY), progress: 1)
            let b = push.apply(CGPoint(x: door.maxX, y: door.maxY), progress: 1)
            #expect(abs(a.x - target.minX) < 0.01 && abs(a.y - target.minY) < 0.01)
            #expect(abs(b.x - target.maxX) < 0.01 && abs(b.y - target.maxY) < 0.01)
        }
    }
}
