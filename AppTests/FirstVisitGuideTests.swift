import SwiftData
import Testing
import Foundation
import DesignSystem
@testable import Fridge

/// 첫 방문 E안 전체 흐름 — 부엌 메인 1~4번 시계 · 시트 5~8번 (기능 명세 10-3, `kitchen-space.md` 4-13 · 4-14).
@MainActor
@Suite("First visit guide (E안)")
struct FirstVisitGuideTests {
    private func makeGuide(_ name: String, sleeper: ManualSleeper, progress: FirstVisitProgress = .start,
                           voiceOver: Bool = false) throws -> (KitchenGuide, FairyGuideStore) {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        store.firstVisitProgress = progress
        let fast: @Sendable (Double) async throws -> Void = { _ in await Task.yield() }
        let guide = KitchenGuide(speech: FairySpeech(sleep: fast), sheet: SheetGuide(speech: FairySpeech(sleep: fast), sleep: { try await sleeper.sleep($0) }),
                                 store: store, sleep: { try await sleeper.sleep($0) },
                                 isVoiceOverRunning: { voiceOver })
        return (guide, store)
    }

    private func waitFor(_ sleeper: ManualSleeper, _ expected: [Double]) async {
        for _ in 0..<5000 where await sleeper.pending.sorted() != expected.sorted() { await Task.yield() }
    }

    private func settle(_ until: @MainActor () -> Bool) async {
        for _ in 0..<5000 where !until() { await Task.yield() }
    }

    @Test("1번: 폴짝 없이 말하고, 글자가 끝나고 3초 뒤 2번 재촉도 폴짝 없이")
    func promptThenNudge() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.nudge", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(guide.speech.hopCount == 0)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
        #expect(guide.locksKitchen)
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3])
        await sleeper.fire(3)
        await settle { guide.speech.message == FairyLines.firstVisitNudge }
        #expect(guide.speech.message == FairyLines.firstVisitNudge)
        #expect(guide.speech.hopCount == 0)
        await settle { !guide.speech.isTyping }
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty, "재촉은 한 번뿐, 5초 돌려 쓰기도 없어요")
    }

    @Test("1번에서 다른 곳을 누르면 바로 2번(폴짝), 2번에서 또 누르면 폴짝만. 열리지 않아요")
    func otherTapHops() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.hop", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        #expect(guide.tap(.space(.pantry), instant: false))
        #expect(guide.speech.message == FairyLines.firstVisitNudge)
        #expect(guide.speech.hopCount == 1)
        #expect(guide.tap(nil, instant: false))
        #expect(guide.speech.message == FairyLines.firstVisitNudge)
        #expect(guide.speech.hopCount == 2)
        #expect(guide.tap(.shopping, instant: false), "장바구니도 1~4번엔 막혀요")
        #expect(guide.tap(.light, instant: false), "조명도 막혀요")
        #expect(!guide.isNight)
        #expect(opened.isEmpty)
    }

    @Test("동작 줄이기면 다른 곳을 눌러도 폴짝하지 않아요")
    func reduceMotionNoHop() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.rmHop", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        _ = guide.tap(.space(.freezer), instant: true)
        _ = guide.tap(.space(.freezer), instant: true)
        #expect(guide.speech.message == FairyLines.firstVisitNudge)
        #expect(guide.speech.hopCount == 0)
    }

    @Test("냉장고를 누르면 3번(반짝임 · 폴짝 · \"열게요\") 0.8초 → 4번 장면(다가가기), 장면 1.5초에 냉장 시트, 시트가 올라오고 0.7초 뒤 장면을 거둬요. 그동안 탭 바는 막혀요")
    func fridgeOpensAfterDoorScene() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.open", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        await waitFor(sleeper, [3])
        #expect(guide.tap(.space(.fridge), instant: false))
        #expect(guide.speech.message == FairyLines.firstVisitOpening)
        #expect(guide.speech.hopCount == 1)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: false, showsSparkle: true))
        #expect(guide.isOpeningFridge)
        #expect(guide.doorSceneStart == nil, "3번 동안은 4번 장면이 아직이에요")
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        #expect(await sleeper.pending == [0.8], "재촉 시계는 취소되고 3번 0.8초만 돌아요")
        // 글자가 0.8초 전에 다 나와도 (테스트의 글자 시계는 바로 끝나요) 0.8초를 채워요.
        await settle { !guide.speech.isTyping }
        #expect(!guide.speech.isTyping)
        #expect(guide.doorSceneStart == nil, "글자가 먼저 끝나도 3번은 0.8초 그대로")
        #expect(guide.isOpeningFridge, "탭 바는 3번에도 막혀요")
        await sleeper.fire(FirstVisitFlow.openingHold)
        await settle { guide.doorSceneStart != nil }
        #expect(guide.doorSceneStart != nil, "0.8초에 4번 장면")
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: false, showsSparkle: true))
        #expect(guide.isOpeningFridge, "탭 바는 4번에도 막혀요")
        await waitFor(sleeper, [FirstVisitDoorTimeline.sheetAt])
        #expect(await sleeper.pending == [FirstVisitDoorTimeline.sheetAt])
        #expect(opened.isEmpty)
        await sleeper.fire(FirstVisitDoorTimeline.sheetAt)
        await settle { !opened.isEmpty }
        #expect(opened == [.fridge])
        guide.spaceSheetOpened(hasItems: false)
        await waitFor(sleeper, [])
        #expect(guide.doorSceneStart != nil, "시트가 늦게 올라와도 그 전엔 거두지 않아요")
        guide.spaceSheetAppeared()
        await waitFor(sleeper, [FirstVisitDoorTimeline.sheetCover])
        #expect(guide.doorSceneStart != nil, "시트가 올라와 덮는 동안 클로즈업은 그대로 (페이드 없음)")
        await sleeper.fire(FirstVisitDoorTimeline.sheetCover)
        await settle { guide.doorSceneStart == nil }
        #expect(guide.doorSceneStart == nil)
        #expect(abs(FirstVisitFlow.sheetAfterTap - 2.3) < 0.0001)
        #expect(abs(FirstVisitFlow.doneAfterTap - 3.0) < 0.0001, "시트 뒤에서 거두기까지 3.0초 (눈에 보이는 흐름은 약 2.8초)")
    }

    @Test("3번 0.8초에 글자가 덜 나왔으면 남은 글자를 한 번에 보이고 4번 장면으로")
    func openingTextFinishesAtHold() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.openingText", sleeper: sleeper)
        // 글자 시계가 0.8초 안에 끝나지 않는 요정 (보통 빠르기 대신 멈춰 있는 시계).
        let slow: @Sendable (Double) async throws -> Void = { _ in try await Task.sleep(for: .seconds(1000)) }
        let slowGuide = KitchenGuide(speech: FairySpeech(sleep: slow), sheet: guide.sheet, store: store,
                                     sleep: { try await sleeper.sleep($0) })
        slowGuide.enter(.appLaunch, animated: true)
        _ = slowGuide.tap(.space(.fridge), instant: false)
        #expect(slowGuide.speech.isTyping)
        #expect(slowGuide.speech.revealed < FairyLines.firstVisitOpening.count)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        await sleeper.fire(FirstVisitFlow.openingHold)
        await settle { slowGuide.doorSceneStart != nil }
        #expect(!slowGuide.speech.isTyping)
        #expect(slowGuide.speech.revealed == FairyLines.firstVisitOpening.count, "남은 글자가 한 번에")
        #expect(slowGuide.doorSceneStart != nil)
    }

    @Test("3번 중 한 번 더 누르면 바로 열어요 (4번 장면 없이, 한 번만)")
    func tapAgainInStepThreeOpensNow() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.skip", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        #expect(guide.tap(nil, instant: false), "3번 중 누르기는 그림 밖 누르기로도 와요")
        #expect(opened == [.fridge])
        #expect(guide.doorSceneStart == nil)
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty, "0.8초 시계도 멈춰요")
        #expect(opened == [.fridge])
    }

    @Test("3번 중 탭 바 자리를 누르면 탭은 그대로, 두 번째 누르기로 쳐서 바로 냉장 시트 (한 번만)")
    func tabBarTapInStepThreeOpensSheet() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.tabBar3", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        #expect(!guide.tabBarTapped(), "1번엔 탭 바가 평소처럼 (탭을 바꿔요)")
        #expect(opened.isEmpty)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        #expect(guide.doorSceneStart == nil, "아직 3번")
        #expect(guide.tabBarTapped(), "3번엔 탭 바 누르기를 가져가요 → 탭은 그대로")
        #expect(opened == [.fridge])
        #expect(guide.doorSceneStart == nil, "4번 장면 없이")
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty, "0.8초 시계도 멈춰요")
        guide.spaceSheetOpened(hasItems: false)
        #expect(!guide.tabBarTapped(), "시트가 열린 뒤엔 평소처럼")
        #expect(opened == [.fridge])
    }

    @Test("4번 장면 중 한 번 더 누르면 바로 열고, 시트가 올라와 덮은 뒤(0.7초) 장면을 거둬요 (한 번만)")
    func tapAgainInDoorSceneOpensNow() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.skip4", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        await sleeper.fire(FirstVisitFlow.openingHold)
        await settle { guide.doorSceneStart != nil }
        #expect(guide.tap(nil, instant: false), "장면 위 누르기는 그림 밖 누르기로 와요")
        #expect(opened == [.fridge])
        #expect(guide.doorSceneStart != nil, "바로 거두면 시트가 올라오는 동안 부엌이 튀어 보여요")
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty, "1.5초 시트 시계는 취소")
        guide.spaceSheetAppeared()
        await waitFor(sleeper, [FirstVisitDoorTimeline.sheetCover])
        await sleeper.fire(FirstVisitDoorTimeline.sheetCover)
        await settle { guide.doorSceneStart == nil }
        #expect(guide.doorSceneStart == nil)
        #expect(opened == [.fridge])
    }

    @Test("동작 줄이기: 3번 글자는 한 번에 (폴짝 없음), 0.8초는 그대로, 그 뒤 4번 장면 없이 바로 시트")
    func reduceMotionOpensSheetAfterStepThree() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.rmOpen", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: false)
        _ = guide.tap(.space(.fridge), instant: false)
        #expect(guide.speech.hopCount == 0)
        #expect(!guide.speech.isTyping)
        #expect(guide.speech.revealed == FairyLines.firstVisitOpening.count, "글자는 한 번에")
        #expect(guide.doorSceneStart == nil)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        #expect(await sleeper.pending == [0.8])
        #expect(opened.isEmpty)
        await sleeper.fire(FirstVisitFlow.openingHold)
        await settle { !opened.isEmpty }
        #expect(opened == [.fridge], "0.8초에 바로 시트")
        #expect(guide.doorSceneStart == nil, "다가가기 · 클로즈업 없음")
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
    }

    @Test("냉장고를 누르기 전엔 (앱 켜기 · 돌아오기 · 재촉 · 다시 보기) 4번 장면이 한 번도 시작하지 않아요")
    func noDoorSceneBeforeFridgeTap() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.noCloseupBeforeTap", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        #expect(guide.doorSceneStart == nil)
        #expect(FirstVisitDoorTimeline.frame(at: nil).showsCloseup == false)
        await waitFor(sleeper, [3])
        await sleeper.fire(3)
        await settle { guide.speech.message == FairyLines.firstVisitNudge }
        #expect(guide.doorSceneStart == nil, "2번 재촉")
        _ = guide.tap(nil, instant: false)
        #expect(guide.doorSceneStart == nil, "냉장고 아닌 곳 누름")
        guide.leave()
        guide.enter(.returnFromBackground, animated: true)
        #expect(guide.doorSceneStart == nil, "돌아오기")
        #if DEBUG
        guide.debugReplayFirstVisit(hiding: [UUID](), animated: true)
        #expect(guide.doorSceneStart == nil, "다시 보기")
        #endif
        guide.enter(.appLaunch, animated: false)
        #expect(guide.doorSceneStart == nil, "동작 줄이기로 켜기")
        #expect(guide.isOpeningFridge == false)
    }

    @Test("홈으로 나가면 (3번 · 다가가기 · 문 열림 중) 비활성 동안은 하던 장면 그대로, 백그라운드에 진짜로 1번 — 1번 멘트 다 쓴 채, 반짝임 · 4번 장면 없음",
          arguments: ["step3", "pushIn", "door"])
    func inactiveReturnsToStepOne(moment: String) async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.inactive.\(moment)", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        if moment != "step3" {
            await sleeper.fire(FirstVisitFlow.openingHold)
            await settle { guide.doorSceneStart != nil }
            // 장면 안 시각(다가가기 0.3 · 문 0.9)은 뷰가 시계로 정해요 — 모델은 장면 중이에요.
            #expect(guide.doorSceneStart != nil)
        }
        #expect(guide.overlay?.showsSparkle == true)
        let sceneStart = guide.doorSceneStart
        // 비활성 (홈으로 나가는 중 — 제어 센터와 구별할 수 없어요): 보이는 것은 그대로.
        guide.becameInactive()
        #expect(guide.isInactive)
        #expect(guide.overlay?.showsSparkle == true, "3번 반짝임 그대로")
        #expect(guide.speech.message == FairyLines.firstVisitOpening, "3번 멘트 그대로")
        #expect(guide.doorSceneStart == sceneStart, "4번 장면 그대로")
        // 백그라운드 (진짜로 떠남, 앱 전환기 사진 전): 진짜로 1번.
        guide.prepareForSnapshot()
        #expect(guide.doorSceneStart == nil, "4번 장면 없음 → 부엌 원래 크기 · 카드 · 탭 바 그대로")
        #expect(FirstVisitDoorTimeline.frame(at: nil) == .rest)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: false, showsSparkle: false),
                "반짝임 없음 · 화살표는 돌아올 때 빈 화살표부터 새로 그리려고 잠깐 숨겨요")
        #expect(!guide.isOpeningFridge)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(!guide.speech.isTyping, "글자가 치는 중이 아니에요 (사진과 돌아온 화면이 같게)")
        #expect(guide.speech.revealed == FairyLines.firstVisit.count)
        #expect(!guide.speech.isHopping)
        // 홈으로 나갔다 돌아와도 1번 멘트를 다시 치지 않고 그대로 (사진과 같게).
        guide.leave()
        guide.enter(.returnFromBackground, animated: true)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false), "돌아오면 화살표 새로")
        guide.becameActive()
        #expect(!guide.isInactive)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(!guide.speech.isTyping)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3], "재촉 3초는 새로 (시트 시계는 없음)")
        #expect(opened.isEmpty, "시트는 안 열려요")
        // 그다음 새로 들어오기는 평소처럼 한 글자씩.
        guide.leave()
        guide.enter(.returnFromBackground, animated: true)
        #expect(guide.speech.isTyping)
    }

    @Test("제어 센터 · 알림 센터처럼 비활성만 갔다 오면 (3번 · 다가가기 중) 1번으로 돌아가지 않고 하던 대로 이어져요",
          arguments: ["step3", "pushIn"])
    func inactiveOnlyKeepsProgress(moment: String) async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.inactiveOnly.\(moment)", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        if moment == "pushIn" {
            await sleeper.fire(FirstVisitFlow.openingHold)
            await settle { guide.doorSceneStart != nil }
        }
        let sceneStart = guide.doorSceneStart
        let line = guide.speech.message
        #expect(line == FairyLines.firstVisitOpening)

        let overlay = guide.overlay
        guide.becameInactive()
        // 제어 센터를 내린 동안에도 하던 장면이 그대로 보여요 (1번 모습으로 덮지 않아요, 2026-12-09 사용자 결정).
        #expect(guide.overlay == overlay, "반짝임 · 화살표 그대로")
        #expect(guide.overlay?.showsSparkle == true)
        #expect(guide.speech.message == line, "3번 멘트 그대로")
        #expect(guide.doorSceneStart == sceneStart, "4번 장면 시계 · 모습 그대로")
        #expect(guide.isOpeningFridge)
        #expect(guide.isFirstVisit)

        if moment == "pushIn" {
            // 비활성 동안 장면이 끝나도 시트는 돌아올 때까지 미뤄요 (클로즈업이 그대로 보이고, 그 사이 백그라운드로 가면 1번부터라).
            await waitFor(sleeper, [FirstVisitDoorTimeline.sheetAt])
            await sleeper.fire(FirstVisitDoorTimeline.sheetAt)
            await settle { false }
            #expect(opened.isEmpty)
        }

        guide.becameActive()
        #expect(!guide.isInactive)
        #expect(guide.overlay?.showsSparkle == true, "3번 반짝임 그대로")
        #expect(guide.speech.message == line)
        #expect(guide.doorSceneStart == sceneStart)
        // 남은 시계대로 이어져요.
        if moment == "step3" {
            await sleeper.fire(FirstVisitFlow.openingHold)
            await settle { guide.doorSceneStart != nil }
            #expect(guide.doorSceneStart != nil, "0.8초 뒤 4번 장면")
        } else {
            #expect(opened == [.fridge], "돌아오자마자 미뤄 둔 시트")
        }
    }

    @Test("홈으로 나가는 중 (비활성) 4번 장면이 끝나도 시트를 열지 않고, 백그라운드로 가면 돌아왔을 때 1번")
    func sheetHeldWhileLeaving() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.sheetHeld", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        await waitFor(sleeper, [FirstVisitFlow.openingHold])
        await sleeper.fire(FirstVisitFlow.openingHold)
        await settle { guide.doorSceneStart != nil }
        guide.becameInactive()
        await waitFor(sleeper, [FirstVisitDoorTimeline.sheetAt])
        await sleeper.fire(FirstVisitDoorTimeline.sheetAt)
        await settle { false }
        guide.prepareForSnapshot()
        guide.leave()
        guide.enter(.returnFromBackground, animated: true)
        guide.becameActive()
        #expect(opened.isEmpty, "1번부터 — 시트는 안 열려요")
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
    }

    @Test("첫 방문이 아니면 비활성 · 백그라운드로 가도 그대로예요")
    func inactiveOutsideFirstVisitDoesNothing() async throws {
        let sleeper = ManualSleeper()
        let (doneGuide, _) = try makeGuide("FirstVisitGuideTests.inactiveDone", sleeper: sleeper, progress: .done)
        doneGuide.enter(.appLaunch, animated: true)
        let line = doneGuide.speech.message
        doneGuide.becameInactive()
        #expect(doneGuide.speech.message == line)
        doneGuide.prepareForSnapshot()
        #expect(doneGuide.speech.message == line)
        #expect(doneGuide.overlay == nil)
    }

    @Test("VoiceOver면 4번 장면 · 기다림 없이 바로 열어요")
    func instantOpen() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.instant", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: false)
        _ = guide.tap(.space(.fridge), instant: true)
        #expect(opened == [.fridge])
        #expect(guide.doorSceneStart == nil)
    }

    @Test("VoiceOver면 재촉 시계가 없어요")
    func voiceOverNoNudge() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.vo", sleeper: sleeper, voiceOver: true)
        guide.enter(.appLaunch, animated: false)
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
    }

    @Test("1~4번 중 다른 탭에 갔다 오면 1번부터 (화살표 · 멘트 · 재촉 모두 새로)")
    func interruptedRestartsAtOne() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.restart", sleeper: sleeper)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        guide.leave()
        #expect(guide.doorSceneStart == nil)
        await waitFor(sleeper, [])
        guide.enter(.returnFromOtherTab, animated: true)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
        #expect(store.firstVisitProgress == .start)
        await waitFor(sleeper, [3])
        #expect(await sleeper.pending == [3])
        #expect(opened.isEmpty, "끊긴 열기는 취소돼요")
    }

    @Test("시트가 열리면 5번: 카드만, 진행은 \"5번부터\", 부엌은 풀려요. 글자가 끝나고 1.5초 뒤 6번: 툴팁만")
    func sheetCardThenTooltip() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.sheet", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        _ = guide.tap(.space(.fridge), instant: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(store.firstVisitProgress == .fromSheet)
        #expect(!guide.locksKitchen)
        #expect(!guide.isOpeningFridge)
        #expect(guide.overlay == nil)
        #expect(guide.sheet.mode == .firstVisit)
        #expect(guide.sheet.firstVisitStep == .card)
        #expect(!guide.sheet.tooltipVisible, "5번엔 툴팁이 없어요")
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisit)
        #expect(guide.sheet.speech.hopCount == 0)
        #expect(guide.sheet.showsCard)
        // 글자가 다 나온 뒤 3초 시계 (3번 중에 시트가 열려 0.8초 시계는 멈췄어요).
        await waitFor(sleeper, [SheetGuide.tooltipDelay])
        #expect(await sleeper.pending.sorted() == [SheetGuide.tooltipDelay])
        #expect(!guide.sheet.tooltipVisible)
        await sleeper.fire(SheetGuide.tooltipDelay)
        await settle { guide.sheet.tooltipVisible }
        #expect(guide.sheet.tooltipVisible)
        #expect(guide.sheet.firstVisitStep == .tooltip)
        #expect(!guide.sheet.showsCard, "6번엔 카드가 없어요")
        #expect(await sleeper.pending.isEmpty, "툴팁은 시간으로 사라지지 않아요")
        guide.sheet.userActed()
        #expect(!guide.sheet.tooltipVisible)
        #expect(guide.sheet.mode == .firstVisit)
        #expect(!guide.sheet.showsCard, "툴팁이 사라져도 카드는 다시 안 나와요")
    }

    @Test("5번 카드를 1.5초 전에 누르면 바로 6번 툴팁 (글자가 나오는 중이어도, 시계는 멈춰요)")
    func cardTapSkipsToTooltip() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.cardTap", sleeper: sleeper, progress: .fromSheet)
        guide.enter(.sheetClosed, animated: true)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.speech.isTyping)
        guide.sheet.speech.skip()
        guide.sheet.cardTapped()
        #expect(guide.sheet.tooltipVisible)
        #expect(guide.sheet.firstVisitStep == .tooltip)
        #expect(!guide.sheet.showsCard)
        #expect(!guide.sheet.isTooltipTimerRunning)
        for _ in 0..<200 { await Task.yield() }
        #expect(await !sleeper.pending.contains(SheetGuide.tooltipDelay))
        guide.sheet.cardTapped()
        #expect(guide.sheet.tooltipVisible, "6번에서 다시 불러도 그대로")

        // 3초 시계가 돌 때 눌러도 같아요.
        guide.spaceSheetOpened(hasItems: false)
        await waitFor(sleeper, [SheetGuide.tooltipDelay])
        #expect(guide.sheet.isTooltipTimerRunning)
        guide.sheet.cardTapped()
        #expect(guide.sheet.tooltipVisible)
        #expect(!guide.sheet.isTooltipTimerRunning)
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
    }

    @Test("5번 중 +를 누르면 재료 추가로 가고 1.5초는 멈춰요. 넣으면 8번, 안 넣고 돌아오면 카드 그대로 1.5초 다시")
    func plusDuringCard() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.plus", sleeper: sleeper, progress: .fromSheet)
        guide.enter(.sheetClosed, animated: true)
        guide.spaceSheetOpened(hasItems: false)
        await waitFor(sleeper, [SheetGuide.tooltipDelay])
        // + → 재료 추가 화면 (시트 목록이 가려짐)
        guide.sheet.userActed()
        guide.sheet.listHidden()
        #expect(!guide.sheet.isTooltipTimerRunning)
        #expect(!guide.sheet.tooltipVisible)
        await waitFor(sleeper, [])
        // 안 넣고 돌아옴 → 카드 그대로, 3초 다시
        guide.sheet.listShown()
        #expect(guide.sheet.firstVisitStep == .card)
        #expect(guide.sheet.showsCard)
        await waitFor(sleeper, [SheetGuide.tooltipDelay])
        #expect(await sleeper.pending == [SheetGuide.tooltipDelay])
        // 다시 + → 넣음 → 돌아오면 8번
        guide.sheet.listHidden()
        guide.sheet.itemsAppeared(byUser: true)
        guide.sheet.listShown()
        #expect(store.firstVisitProgress == .done)
        #expect(guide.sheet.mode == .firstVisitDone)
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisitDone)
        #expect(!guide.sheet.tooltipVisible)
        #expect(!guide.sheet.isTooltipTimerRunning)
    }

    @Test("동작 줄이기도 5번 → 1.5초 → 6번 (글자는 한 번에 나와 바로 1.5초 시작)")
    func reduceMotionSheetTimer() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.sheetRM", sleeper: sleeper, progress: .fromSheet)
        guide.enter(.sheetClosed, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.isTooltipTimerRunning)
        await waitFor(sleeper, [SheetGuide.tooltipDelay])
        await sleeper.fire(SheetGuide.tooltipDelay)
        await settle { guide.sheet.tooltipVisible }
        #expect(guide.sheet.tooltipVisible)
        #expect(!guide.sheet.showsCard)
    }

    @Test("시트를 닫으면 1.5초 시계가 멈추고, 다시 열면 5번부터")
    func sheetCloseStopsTimer() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.sheetClose", sleeper: sleeper, progress: .fromSheet)
        guide.enter(.sheetClosed, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.cardTapped()
        #expect(guide.sheet.tooltipVisible)
        guide.enter(.sheetClosed, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.firstVisitStep == .card)
        #expect(!guide.sheet.tooltipVisible)
        #expect(guide.sheet.isTooltipTimerRunning)
        guide.enter(.sheetClosed, animated: false)
        #expect(!guide.sheet.isTooltipTimerRunning)
    }

    @Test("재료를 넣으면 첫 방문 끝(저장), 목록으로 돌아오면 8번(폴짝), 닫으면 바로 돌려 쓰기 다음 멘트")
    func itemsAddedFinishes() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.done", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.listHidden()
        guide.sheet.itemsAppeared(byUser: true)
        #expect(store.firstVisitProgress == .done)
        #expect(!guide.isFirstVisit)
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisit, "재료 추가 화면에서 돌아오기 전엔 그대로")
        let hops = guide.sheet.speech.hopCount
        guide.sheet.listShown()
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisitDone)
        #expect(guide.sheet.speech.hopCount == hops + 1)
        #expect(guide.sheet.showsCard)
        guide.sheet.listShown()
        #expect(guide.sheet.speech.hopCount == hops + 1, "8번은 한 번만")
        guide.enter(.sheetClosed, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[0])
        await waitFor(sleeper, [5])
        #expect(await sleeper.pending == [5])
    }

    @Test("5 → 6번은 글자 끝 + 1.5초 (예전 3초)")
    func tooltipDelayIsOnePointFive() {
        #expect(SheetGuide.tooltipDelay == 1.5)
        #expect(SheetGuide.cardFadeOut == 0.25)
    }

    @Test("8번 카드: 글자가 다 나오고 3초 뒤 사라지고 (페이드 아웃 0.25는 화면), 다시 안 나와요")
    func doneCardHidesAfterThreeSeconds() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.doneHide", sleeper: sleeper)
        guide.enter(.appLaunch, animated: true)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.listHidden()
        guide.sheet.itemsAppeared(byUser: true)
        #expect(!guide.sheet.isDoneCardTimerRunning, "재료 추가 화면에 있는 동안은 세지 않아요")
        guide.sheet.listShown()
        #expect(guide.sheet.showsCard)
        await settle { guide.sheet.isDoneCardTimerRunning }
        #expect(!guide.sheet.speech.isTyping)
        for _ in 0..<5000 where await !sleeper.pending.contains(SheetGuide.doneCardHold) { await Task.yield() }
        #expect(await sleeper.pending.contains(SheetGuide.doneCardHold), "글자가 다 나온 뒤 3초")
        #expect(SheetGuide.doneCardHold == 3)
        await sleeper.fire(SheetGuide.doneCardHold)
        await settle { !guide.sheet.doneCardVisible }
        #expect(!guide.sheet.showsCard)
        #expect(!guide.sheet.showsCard, "빈 공간이어도 다시 안 나와요")
        guide.sheet.listShown()
        #expect(!guide.sheet.showsCard, "목록에 다시 와도 안 나와요")
        #expect(!guide.sheet.isDoneCardTimerRunning)
    }

    @Test("8번 카드가 떠 있는 동안 다른 공간 토스트는 기다렸다가 카드가 사라지면 떠요. 3초 시계는 그대로 (PM 임시 2026-12-09)")
    func elsewhereToastWaitsForDoneCard() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.doneHoldsToast", sleeper: sleeper)
        let center = AddedElsewhereToastCenter()
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.holdsToasts, "5 · 6번도 붙잡아요 (재료가 생긴 걸 시트가 늦게 받을 수 있어요)")
        guide.sheet.listHidden()
        // 재료 추가 화면이 문구를 맡기고 닫혀요 — 시트가 재료가 생긴 걸 받기 전이어도 붙잡아요.
        center.show("아이스크림은 냉동에 넣었어요")
        #expect(center.take(holding: guide.sheet.holdsToasts) == nil)
        guide.sheet.itemsAppeared(byUser: true)
        guide.sheet.listShown()
        #expect(guide.sheet.showsCard)
        #expect(guide.sheet.holdsToasts)
        #expect(center.take(holding: guide.sheet.holdsToasts) == nil, "카드가 떠 있는 동안은 안 떠요")
        #expect(center.pending?.message == "아이스크림은 냉동에 넣었어요", "버리지 않고 기다려요")
        #expect(guide.sheet.isDoneCardTimerRunning, "카드 3초 시계는 그대로 돌아요")
        await waitFor(sleeper, [SheetGuide.doneCardHold])
        #expect(await sleeper.pending == [SheetGuide.doneCardHold])

        await sleeper.fire(SheetGuide.doneCardHold)
        await settle { !guide.sheet.doneCardVisible }
        #expect(!guide.sheet.holdsToasts)
        #expect(center.take(holding: guide.sheet.holdsToasts) == "아이스크림은 냉동에 넣었어요", "카드가 사라지면 바로")
        #expect(center.pending == nil)
    }

    @Test("평소엔 다른 공간 토스트를 붙잡지 않아요. 8번 카드를 누르면 바로 떠요")
    func elsewhereToastNotHeldNormally() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.normalNoHold", sleeper: sleeper, progress: .done)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: true)
        #expect(guide.sheet.mode == .normal)
        #expect(!guide.sheet.holdsToasts)
        let center = AddedElsewhereToastCenter()
        center.show("2개는 냉장에 넣었어요")
        #expect(center.take(holding: guide.sheet.holdsToasts) == "2개는 냉장에 넣었어요")

        let (first, _) = try makeGuide("FirstVisitGuideTests.doneTapReleases", sleeper: sleeper)
        first.enter(.appLaunch, animated: false)
        first.spaceSheetOpened(hasItems: false)
        first.sheet.listHidden()
        first.sheet.itemsAppeared(byUser: true)
        first.sheet.listShown()
        center.show("우유는 냉장에 넣었어요")
        #expect(center.take(holding: first.sheet.holdsToasts) == nil)
        first.sheet.cardTapped()
        #expect(center.take(holding: first.sheet.holdsToasts) == "우유는 냉장에 넣었어요")
    }

    @Test("8번 중 재료 추가 · 칸 상세로 가면 3초가 멈추고, 돌아오면 카드 그대로 3초를 처음부터 다시 세요")
    func doneCardTimerRestartsAfterLeavingList() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.doneRestart", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.listHidden()
        guide.sheet.itemsAppeared(byUser: true)
        guide.sheet.listShown()
        #expect(guide.sheet.isDoneCardTimerRunning, "동작 줄이기라 글자가 바로 다 나와 3초 시작")
        await waitFor(sleeper, [SheetGuide.doneCardHold])

        // 재료 추가 · 칸 상세로 감 → 3초 멈춤, 카드는 그대로 (사라지지 않음).
        guide.sheet.listHidden()
        #expect(!guide.sheet.isDoneCardTimerRunning)
        await waitFor(sleeper, [])
        #expect(await sleeper.pending.isEmpty)
        #expect(guide.sheet.doneCardVisible)

        // 돌아옴 → 3초를 처음부터 다시, 8번 멘트는 다시 말하지 않아요.
        let hops = guide.sheet.speech.hopCount
        guide.sheet.listShown()
        #expect(guide.sheet.isDoneCardTimerRunning)
        #expect(guide.sheet.speech.hopCount == hops)
        await waitFor(sleeper, [SheetGuide.doneCardHold])
        #expect(await sleeper.pending == [SheetGuide.doneCardHold])
        await sleeper.fire(SheetGuide.doneCardHold)
        await settle { !guide.sheet.doneCardVisible }
        #expect(!guide.sheet.showsCard)
    }

    @Test("8번 카드를 누르면 바로 사라지고 3초 시계도 멈춰요. 시트를 닫아도 바로")
    func doneCardTapHides() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.doneTap", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.listHidden()
        guide.sheet.itemsAppeared(byUser: true)
        guide.sheet.listShown()
        #expect(guide.sheet.isDoneCardTimerRunning, "동작 줄이기라 글자가 바로 다 나와 3초 시작")
        guide.sheet.cardTapped()
        #expect(!guide.sheet.doneCardVisible)
        #expect(!guide.sheet.isDoneCardTimerRunning)

        // 시트를 닫으면 (3초 전이어도) 바로 사라져요.
        let (other, _) = try makeGuide("FirstVisitGuideTests.doneClose", sleeper: ManualSleeper())
        other.enter(.appLaunch, animated: false)
        other.spaceSheetOpened(hasItems: false)
        other.sheet.listHidden()
        other.sheet.itemsAppeared(byUser: true)
        other.sheet.listShown()
        #expect(other.sheet.showsCard)
        other.enter(.sheetClosed, animated: false)
        #expect(!other.sheet.showsCard)
        #expect(!other.sheet.isDoneCardTimerRunning)
    }

    @Test("5 · 6번 중 iCloud로 재료가 오면 카드 · 툴팁을 치우고 끝 (8번 없음)")
    func syncDuringSheetFinishesQuietly() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.sync", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        guide.sheet.itemsAppeared(byUser: false)
        #expect(store.firstVisitProgress == .done)
        #expect(!guide.sheet.tooltipVisible)
        #expect(guide.sheet.mode == .normal)
        #expect(!guide.sheet.showsCard)
        guide.sheet.listShown()
        #expect(guide.sheet.speech.message != FairyLines.sheetFirstVisitDone)
    }

    @Test("시트를 열 때 재료가 이미 있으면 (늦은 동기화) 5~8번을 건너뛰고 끝")
    func lateSyncSkipsSheetGuide() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.late", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: true)
        #expect(store.firstVisitProgress == .done)
        #expect(guide.sheet.mode == .normal)
        #expect(!guide.sheet.tooltipVisible)
    }

    @Test("켤 때 재료가 있으면 첫 방문 없이 돌려 쓰기")
    func itemsAtLaunch() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.launch", sleeper: sleeper)
        guide.itemsExistAtLaunch()
        guide.enter(.appLaunch, animated: false)
        #expect(store.firstVisitProgress == .done)
        #expect(guide.speech.message == FairyLines.rotation[0])
        #expect(guide.overlay == nil)
    }

    @Test("5~8번 중 끊기면 5번부터: 부엌 메인은 평소, 어느 공간 시트든 열면 5번 카드부터",
          arguments: SpaceKey.allCases)
    func fromSheetRestart(space: SpaceKey) async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.fromSheet.\(space)", sleeper: sleeper,
                                       progress: .fromSheet)
        var opened: [SpaceKey] = []
        guide.onOpenSpace = { opened.append($0) }
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[0])
        #expect(!guide.locksKitchen)
        #expect(guide.overlay == nil)
        #expect(!guide.tap(.space(space), instant: false), "평소처럼 바깥이 열어요")
        await waitFor(sleeper, [5])
        #expect(await sleeper.pending == [5], "돌려 쓰기 5초")
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.mode == .firstVisit)
        #expect(guide.sheet.firstVisitStep == .card, "처음 흐름과 같이 5번 카드부터")
        #expect(!guide.sheet.tooltipVisible)
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisit)
        #expect(guide.sheet.isTooltipTimerRunning, "동작 줄이기라 글자가 바로 다 나와 3초 시작")
    }

    @Test("첫 방문이 끝난 뒤엔 빈 공간을 열어도 요정 카드 · 툴팁이 없어요 (4-13, 2026-12-11)")
    func normalEmptySheet() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.normal", sleeper: sleeper, progress: .done)
        guide.enter(.appLaunch, animated: true)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.mode == .normal)
        #expect(!guide.sheet.showsCard, "빈 공간이어도 카드 없음 — 빈 칸 뱃지만")
        #expect(!guide.sheet.tooltipVisible)
        #expect(guide.sheet.speech.message.isEmpty, "말할 멘트도 없어요")
        #expect(!guide.sheet.isTooltipTimerRunning)
        for _ in 0..<200 { await Task.yield() }
        #expect(!(await sleeper.pending).contains(SheetGuide.tooltipDelay), "툴팁 시계가 없어요")
        #expect(!guide.sheet.tooltipVisible)
        guide.sheet.itemsAppeared(byUser: true)
        #expect(guide.sheet.mode == .normal, "평소엔 재료가 생겨도 칭찬 카드가 없어요")
        #expect(!guide.sheet.showsCard)
    }

    @Test("첫 방문 5번은 빈 공간에서 카드 → 툴팁 그대로 (4-13)")
    func firstVisitEmptySheetKeepsCardAndTooltip() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.firstVisitEmptyKeeps", sleeper: sleeper)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.sheet.mode == .firstVisit)
        #expect(guide.sheet.showsCard)
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisit)
        guide.sheet.cardTapped()
        #expect(guide.sheet.tooltipVisible)
        #expect(!guide.sheet.showsCard)
    }

    #if DEBUG
    @Test("(Debug) 첫 방문 다시 보기: 저장된 진행을 처음으로, 부엌 1번부터, 재료는 지우지 않고 숨겨요")
    func debugReplay() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.replay", sleeper: sleeper, progress: .done)
        let context = ModelContext(Persistence.memoryContainer())
        try KitchenSeeder.seed(into: context)
        _ = try KitchenInventory(context: context).add(ingredientKey: "beef", to: .fridge)
        let before = try context.fetch(FetchDescriptor<OwnedItem>())
        guide.enter(.appLaunch, animated: false)
        #expect(!guide.isFirstVisit)
        #expect(guide.overlay == nil)

        guide.debugReplayFirstVisit(hiding: before.map(\.id), animated: false)
        #expect(store.firstVisitProgress == .start)
        #expect(guide.isFirstVisit)
        #expect(guide.locksKitchen)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(try context.fetchCount(FetchDescriptor<OwnedItem>()) == 1, "재료는 그대로")
        #expect(guide.debugReplayFilter.visible(before).isEmpty, "다시 보기 중엔 그 전 재료가 안 보여요")
    }

    @Test("(Debug) 다시 보기 중 시트는 비어 보여 5~8번이 나오고, 7번에 넣은 재료는 저장 · 보임, 끝나고 시트를 닫으면 모두 보여요")
    func debugReplayRunsSheetSteps() async throws {
        let sleeper = ManualSleeper()
        let (guide, store) = try makeGuide("FirstVisitGuideTests.replaySheet", sleeper: sleeper, progress: .done)
        let context = ModelContext(Persistence.memoryContainer())
        try KitchenSeeder.seed(into: context)
        let inventory = KitchenInventory(context: context)
        _ = try inventory.add(ingredientKey: "beef", to: .fridge)
        _ = try inventory.add(ingredientKey: "milk", to: .fridge)
        func all() throws -> [OwnedItem] { try context.fetch(FetchDescriptor<OwnedItem>()) }
        guide.enter(.appLaunch, animated: false)
        guide.debugReplayFirstVisit(hiding: try all().map(\.id), animated: false)

        // 3번 → 시트. "재료가 있나"도 숨긴 재료를 빼고 봐요 → 5번.
        _ = guide.tap(.space(.fridge), instant: true)
        let hasItems = !guide.debugReplayFilter.visible(try all()).isEmpty
        #expect(!hasItems)
        guide.spaceSheetOpened(hasItems: hasItems)
        #expect(guide.sheet.mode == .firstVisit, "5번이 나와요")
        #expect(store.firstVisitProgress == .fromSheet)

        // 7번: 재료 추가 화면에서 넣음 → 저장되고 보여요.
        guide.sheet.listHidden()
        let added = try #require(try inventory.add(ingredientKey: "egg", to: .fridge))
        #expect(guide.debugReplayFilter.visible(try all()).map(\.id) == [added.id])
        guide.sheet.itemsAppeared(byUser: true)
        #expect(store.firstVisitProgress == .done)
        #expect(guide.debugReplayFilter.isActive, "8번이 보이는 동안 (시트가 열려 있는 동안) 그대로")
        guide.sheet.listShown()
        #expect(guide.sheet.speech.message == FairyLines.sheetFirstVisitDone, "8번")

        // 시트를 닫으면 걷혀서 원래 재료 + 새 재료가 모두 보여요.
        guide.enter(.sheetClosed, animated: false)
        #expect(!guide.debugReplayFilter.isActive)
        #expect(guide.debugReplayFilter.visible(try all()).count == 3)
    }

    @Test("(Debug) 밤에 다시 보기를 누르면 밤 그대로 1번부터 (카드는 밤 카드, 화살표 · 반짝임은 낮과 같은 brown/600)")
    func debugReplayKeepsNight() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.replayNight", sleeper: sleeper, progress: .done)
        guide.enter(.appLaunch, animated: false)
        guide.toggleLight(animated: false)
        #expect(guide.isNight)
        guide.debugReplayFirstVisit(hiding: [UUID](), animated: false)
        #expect(guide.isNight, "밤 그대로")
        #expect(guide.isFirstVisit)
        #expect(guide.overlay == FirstVisitOverlayState(showsArrow: true, showsSparkle: false))
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(FirstVisitOverlay.strokeColor == DSColor.Primitive.brown600, "밤에도 낮과 같은 색")
        // 3번 → 4번도 밤 그대로 (4번 문 클로즈업은 낮 그림 — 장면이 낮 바탕으로 그려요).
        _ = guide.tap(.space(.fridge), instant: false)
        #expect(guide.isNight)
        // 다른 탭에 다녀와도 밤 그대로 (2026-12-29). 낮에 누르면 낮 그대로.
        guide.leave()
        guide.enter(.returnFromOtherTab, animated: false)
        #expect(guide.isNight)
        guide.toggleLight(animated: false)
        #expect(!guide.isNight)
        guide.debugReplayFirstVisit(hiding: [UUID](), animated: false)
        #expect(!guide.isNight)
    }

    @Test("(Debug) 시트가 닫혀 있을 때 첫 방문이 끝나면 (예: 켤 때 재료 확인) 바로 걷어요")
    func debugReplayEndsWhenDoneOutsideSheet() async throws {
        let sleeper = ManualSleeper()
        let (guide, _) = try makeGuide("FirstVisitGuideTests.replayEnd", sleeper: sleeper, progress: .done)
        guide.enter(.appLaunch, animated: false)
        guide.debugReplayFirstVisit(hiding: [UUID()], animated: false)
        #expect(guide.debugReplayFilter.isActive)
        guide.itemsExistAtLaunch()
        #expect(!guide.debugReplayFilter.isActive)
    }
    #endif
}
