import Foundation
import SwiftUI
import UIKit
import Observation

/// 부엌 안내 — 요정이 언제 무슨 말을 할지, 첫 방문 안내를 어디까지 보여 줄지 정해요 (기능 명세 10-2 · 10-3).
/// 1단계(첫 방문 E안): 1~4번은 부엌 메인(`FirstVisitFlow`), 5~8번은 공간 시트 안(`SheetGuide`).
///   재료를 1개 이상 넣으면 끝 (`FirstVisitProgress`, 기기에 저장).
/// 2단계(돌려 쓰기): 그다음 새로 들어올 때마다, 그리고 부엌 메인에 가만히 있으면 5초마다 `FairyRotation` 순서로 한 줄씩.
///   "5번부터 다시 시작" 상태의 부엌 메인도 돌려 쓰기예요.
/// 요정은 사용자가 무언가 했을 때만 폴짝해요 (조명 · 첫 방문 중 누름 등). 앱 열기 · 돌아오기 · 5초 · 재촉 3초 · 조명 대답 뒤 돌아가기는 말만 해요.
@MainActor
@Observable
final class KitchenGuide {
    let speech: FairySpeech
    /// 공간 시트 안 요정 카드 · 툴팁 (`kitchen-space.md` 4-13). 시트를 열 때마다 다시 맞춰요.
    let sheet: SheetGuide
    @ObservationIgnored private let store: FairyGuideStore
    @ObservationIgnored private let sleep: @Sendable (Double) async throws -> Void
    @ObservationIgnored private let isVoiceOverRunning: @MainActor () -> Bool

    /// 첫 방문 진행 (처음 / 5번부터 / 끝). 바뀌면 바로 저장해요.
    private(set) var progress: FirstVisitProgress {
        didSet {
            if progress != oldValue { store.firstVisitProgress = progress }
            #if DEBUG
            // 다시 보기가 끝났어요. 시트가 열려 있으면 (8번) 닫을 때 걷어요 — `enter(.sheetClosed)`.
            if progress == .done, !isSheetOpen { debugReplayFilter.end() }
            #endif
        }
    }
    #if DEBUG
    /// (Debug 전용) 첫 방문 다시 보기 동안 그 전 재료를 숨겨 시트가 비어 보이게 해요.
    let debugReplayFilter = DebugReplayItemFilter()
    #endif
    /// 부엌 메인 1~4번 안내. 그 단계가 아니면 `nil`.
    private(set) var firstVisit: FirstVisitFlow?

    /// 조명을 꺼 부엌이 밤인지 (기능 명세 10-4). 조명을 다시 누를 때까지 그대로예요 — 다른 탭 · 홈에
    /// 다녀와도, 앱을 껐다 켜도 (2026-12-29 사용자 결정). 고른 낮 · 밤은 기기에 저장해요 (`FairyGuideStore.isNight`).
    private(set) var isNight = false

    /// 시트를 열어야 할 때 불러요 (`RootView`가 공간 시트를 열어요).
    @ObservationIgnored var onOpenSpace: ((SpaceKey) -> Void)?

    @ObservationIgnored private var nudgeTask: Task<Void, Never>?
    @ObservationIgnored private var openTask: Task<Void, Never>?
    /// 4번 장면을 거두는 시계 (시트가 다 올라와 클로즈업을 덮은 뒤 부엌을 원래대로).
    @ObservationIgnored private var doorSceneTask: Task<Void, Never>?
    /// 4번 장면(다가가기 → 클로즈업 · 문 열림, `FirstVisitDoorTimeline`)이 시작한 순간 (냉장고를 누르고 3번 0.8초 뒤).
    /// 장면을 보여 주는 동안만 값이 있어요 — 냉장고를 누르기 전엔 늘 `nil`이라 클로즈업이 뷰 트리에 없어요.
    private(set) var doorSceneStart: Date?
    /// 앱이 비활성으로 갈 때 1번 모습으로 되돌려 놓았는지 (`prepareForSnapshot`). 그러면 돌아올 때 1번 멘트를
    /// 다시 한 글자씩 치지 않고 그대로 보여요 — iOS 화면 사진(다 쓴 멘트)에서 돌아온 화면으로 넘어갈 때 글자가 비쳐 보이지 않게.
    @ObservationIgnored private var resumesShownLine = false
    /// 비활성 동안 화살표를 숨겨 둬요 — 화살표는 시계로 그렸다 지웠다 해서, 사진 속 모습과 돌아온 순간의 모습이 달라
    /// 비쳐 보여요. 돌아오면 (`enter` · `becameActive`) 처음부터(빈 화살표에서) 다시 그려요.
    private(set) var hidesArrowForSnapshot = false
    /// 앱이 비활성이에요 (제어 센터 · 알림 센터 · 앱 전환기 · 홈으로 나가는 중). 화면은 하던 그대로 보여요 —
    /// 시트 열기만 돌아올 때까지 미뤄요 (그 사이 백그라운드로 가면 1번부터라).
    private(set) var isInactive = false
    /// 비활성 동안 3 · 4번이 끝나 냉장 시트를 열 때가 됐어요 — 돌아오면 (`becameActive`) 열어요.
    @ObservationIgnored private var opensFridgeWhenActive = false
    /// 멘트를 한 글자씩 말할지 (동작 줄이기가 아니면 참). 새로 들어올 때 받아 둬요.
    @ObservationIgnored private var animated = true
    /// 시트를 닫고 돌아오면 바로 돌려 쓰기 다음 멘트를 말해야 하는지 — 부엌 카드에 첫 방문 멘트가 남아 있을 때
    /// ("냉장고 문을 열게요!" 등은 끝난 단계에 묶인 말이라, 명세 10-2).
    @ObservationIgnored private var rotationDueOnSheetClose = false

    /// 조명 대답("쉿, 불 껐어요" / "다시 밝아졌어요!")을 두는 시간 (초). 글자가 다 나온 뒤부터 세요 (명세 10-4, 2026-12-08 사용자 결정).
    static let lightReplyHold: Double = 3
    /// 조명 대답 전에 보이던 멘트. 대답이 보이는 동안만 값이 있어요 — 시간이 지나면 이 멘트로 돌아가요.
    private(set) var lineBeforeLightReply: String?
    @ObservationIgnored private var lightReplyAnimated = true
    @ObservationIgnored private var lightReplyTask: Task<Void, Never>?

    /// 돌려 쓰기 멘트 간격 (초). 글자가 다 나온 뒤부터 세요 (기능 명세 10-2, 2026-12-08 사용자 결정).
    static let rotationInterval: Double = FairyRotationTimer.interval
    /// 공간 시트가 열려 있는지. 열려 있으면 5초를 세지 않아요.
    private(set) var isSheetOpen = false
    /// 다른 탭 · 백그라운드에 가 있는지. 가 있으면 5초를 세지 않아요.
    private(set) var isAway = false
    /// 5초 시계가 돌고 있는지 (테스트 · 확인용).
    var isRotationTimerRunning: Bool { rotationTimer.isRunning }
    @ObservationIgnored private var rotationAnimated = true
    /// 5초 시계 (선택한 메뉴 보기 요정과 같이 쓰는 `FairyRotationTimer`).
    @ObservationIgnored private let rotationTimer: FairyRotationTimer

    /// 첫 방문이 아직 안 끝났는지 (1~8번 어디든).
    var isFirstVisit: Bool { progress != .done }
    /// 부엌 메인 1~4번 중 — 가로 스크롤을 막고 냉장고만 열려요.
    var locksKitchen: Bool { firstVisit?.locksKitchen ?? false }
    /// 3 · 4번 (냉장고를 누르고 시트를 기다리는 중) — 탭 바도 반응하지 않아요.
    var isOpeningFridge: Bool { firstVisit?.isOpening ?? false }

    init(speech: FairySpeech = FairySpeech(), sheet: SheetGuide? = nil, store: FairyGuideStore = FairyGuideStore(),
         sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) },
         isVoiceOverRunning: @escaping @MainActor () -> Bool = { false }) {
        self.speech = speech
        self.sheet = sheet ?? SheetGuide(sleep: sleep)
        self.store = store
        self.sleep = sleep
        self.isVoiceOverRunning = isVoiceOverRunning
        self.rotationTimer = FairyRotationTimer(sleep: sleep)
        self.progress = store.firstVisitProgress
        // 첫 화면부터 지난번에 고른 낮 · 밤이게 여기서 읽어요 (나중에 바꾸면 낮이 잠깐 보여요).
        self.isNight = store.isNight
        speech.onFinished = { [weak self] in self?.typingFinished() }
        self.sheet.onItemsAdded = { [weak self] in self?.finishFirstVisit() }
    }

    /// 앱을 켤 때 쓰는 안내. Debug 빌드에서는 실행 인자로 첫 방문을 처음부터 (또는 5번부터) 다시 볼 수 있어요.
    static func makeForLaunch() -> KitchenGuide {
        let store = FairyGuideStore()
        #if DEBUG
        DebugLaunchOptions.applyKitchenGuide(to: store)
        #endif
        let guide = KitchenGuide(store: store, isVoiceOverRunning: { UIAccessibility.isVoiceOverRunning })
        #if DEBUG
        // 첫 화면부터 밤이게 (멘트는 `RootView.applyLaunchOptions`가 해요). 저장은 안 해요.
        if DebugLaunchOptions.startsNight { guide.isNight = true }
        #endif
        return guide
    }

    /// 그림 위에 그릴 첫 방문 안내 (화살표 · 반짝임).
    var overlay: FirstVisitOverlayState? {
        guard let firstVisit, firstVisit.locksKitchen else { return nil }
        return FirstVisitOverlayState(showsArrow: firstVisit.showsArrow && !hidesArrowForSnapshot,
                                      showsSparkle: firstVisit.showsSparkle)
    }

    /// 앱을 켤 때 재료가 이미 있어요 (iCloud로 받은 새 기기 · 다시 설치) → 첫 방문을 끝난 것으로 쳐요 (명세 10-3).
    func itemsExistAtLaunch() {
        guard progress != .done else { return }
        progress = .done
        firstVisit = nil
    }

    /// 부엌 화면에 들어왔어요. 새로 들어온 것이면 멘트를 정해 말해요.
    /// 공간 시트를 닫고 돌아오면 멘트는 그대로 두고 5초를 처음부터 다시 세요 — 단, 카드에 첫 방문 멘트가 남아 있으면
    /// 바로 돌려 쓰기 다음 멘트로 (명세 10-2).
    func enter(_ entry: KitchenEntry, animated: Bool) {
        rotationAnimated = animated
        self.animated = animated
        guard entry.isNewVisit else {
            isSheetOpen = false
            sheet.end()
            #if DEBUG
            if progress == .done { debugReplayFilter.end() }
            #endif
            if rotationDueOnSheetClose {
                rotationDueOnSheetClose = false
                sayNextRotationLine(animated: animated)
            } else {
                restartRotationTimer()
            }
            return
        }
        isAway = false
        isSheetOpen = false
        rotationDueOnSheetClose = false
        cancelLightReply()
        cancelRotationTimer()
        cancelFirstVisitTimers()
        endDoorScene()
        hidesArrowForSnapshot = false
        if progress == .start {
            // 1~4번은 끊기면 1번부터 (화살표 · 멘트 · 재촉 3초 모두 새로). 누른 것이 없어서 폴짝하지 않아요.
            firstVisit = FirstVisitFlow()
            if resumesShownLine {
                speech.show(FairyLines.firstVisit)
            } else {
                speech.say(FairyLines.firstVisit, animated: animated, hop: false)
            }
        } else {
            firstVisit = nil
            sayNextRotationLine(animated: animated)
        }
    }

    #if DEBUG
    /// (Debug 전용, 임시 — 2026-12-08 사용자 요청) 첫 방문 다시 보기: 저장된 진행(`kitchen.firstVisitProgress`)을
    /// 처음으로 되돌리고 부엌 1번부터 다시 시작해요. 재료는 지우지 않고, 그 순간 있던 재료(`existingItemIDs`)를
    /// 첫 방문이 끝날 때까지 숨겨 시트가 비어 보이게 해요 → 5~8번도 다 나와요 (2026-12-08 사용자 결정 "빈 시트처럼").
    /// 밤에 누르면 밤 그대로 시작해요 (2026-12-08 사용자) — 카드는 밤 카드, 화살표 · 반짝임은 낮과 같은 brown/600,
    /// 4번 문 클로즈업만 낮 그림.
    func debugReplayFirstVisit(hiding existingItemIDs: some Sequence<UUID>, animated: Bool) {
        debugReplayFilter.begin(hiding: existingItemIDs)
        progress = .start
        enter(.appLaunch, animated: animated)
    }
    #endif

    /// 앱이 비활성으로 가요 (제어 센터 · 알림 센터 · 앱 전환기 · 홈으로 나가는 중). 보이는 것은 **바꾸지 않아요** —
    /// 제어 센터를 내렸다 올리는 동안 하던 장면이 그대로 보여야 해요 (2026-12-09 사용자 결정). 진행 · 시계도 그대로고,
    /// 3 · 4번이 끝나 시트를 열 때가 되면 돌아올 때까지 미뤄요. 진짜로 떠나면 (`.background`) `prepareForSnapshot`.
    func becameInactive() {
        isInactive = true
    }

    /// 앱이 백그라운드로 가요 (홈 · 다른 앱 — 진짜로 떠남). 1~4번이면 돌아왔을 때 1번부터라 지금 진짜로 1번으로
    /// 되돌려요 — iOS가 이 뒤에 찍는 앱 전환기 사진도 1번 모습이라, 다시 열 때 3번 멘트 · 반짝임 · 클로즈업이 1번 위에
    /// 비치지 않아요 (2026-12-08 겹침 문제). 1번 멘트는 다 쓴 채로 둬서 돌아왔을 때 다시 치지 않아요.
    /// 바깥(`RootView`)이 사진보다 먼저 그려지도록 움직임 없이 · 바로 불러요.
    func prepareForSnapshot() {
        guard firstVisit != nil, progress == .start else { return }
        opensFridgeWhenActive = false
        cancelFirstVisitTimers()
        endDoorScene()
        firstVisit = FirstVisitFlow()
        speech.show(FairyLines.firstVisit)
        resumesShownLine = true
        hidesArrowForSnapshot = true
    }

    /// 앱이 다시 활성이 됐어요 (돌아오기 처리가 끝난 뒤). 되돌려 둔 표시를 지우고, 미뤄 둔 시트를 열어요.
    func becameActive() {
        resumesShownLine = false
        hidesArrowForSnapshot = false
        isInactive = false
        if opensFridgeWhenActive {
            opensFridgeWhenActive = false
            if firstVisit?.isOpening == true { onOpenSpace?(.fridge) }
        }
    }

    /// 다른 탭으로 갔거나 앱이 백그라운드로 갔어요. 5초를 멈춰요 (돌아오면 새로 들어온 것이라 새 멘트).
    /// 1~4번이었으면 끊긴 것이라 돌아오면 1번부터예요.
    func leave() {
        isAway = true
        cancelRotationTimer()
        cancelFirstVisitTimers()
        endDoorScene()
    }

    /// 안내 카드를 눌렀어요 (남은 글자는 `FairySpeech.skip`이 보여 줘요). 5초를 처음부터 다시 세요.
    func cardTapped() {
        restartRotationTimer()
    }

    /// 돌려 쓰기 다음 멘트. 순서는 기기에 저장해요. 폴짝 없이 한 글자씩 (입은 오물오물).
    private func sayNextRotationLine(animated: Bool) {
        var rotation = store.rotation
        let line = rotation.next()
        store.rotation = rotation
        speech.say(FairyLines.matching(FairyLines.rotation[line], isNight: isNight), animated: animated, hop: false)
    }

    /// 지금 5초를 셀 수 있는지: 부엌 메인에 있고(시트 · 다른 탭 아님), 1~4번 · 조명 대답 중이 아니에요.
    private var canRotate: Bool {
        firstVisit == nil && !isSheetOpen && !isAway && lineBeforeLightReply == nil
    }

    /// 5초를 처음부터 다시 세요. 글자가 아직 나오는 중이면 다 나온 뒤(`typingFinished`)에 세기 시작해요.
    private func restartRotationTimer() {
        cancelRotationTimer()
        guard canRotate, !speech.isTyping else { return }
        let animated = rotationAnimated
        rotationTimer.start(after: Self.rotationInterval, canFire: { [weak self] in self?.canRotate ?? false }) { [weak self] in
            self?.sayNextRotationLine(animated: animated)
        }
    }

    private func cancelRotationTimer() {
        rotationTimer.cancel()
    }

    private func cancelFirstVisitTimers() {
        nudgeTask?.cancel()
        nudgeTask = nil
        openTask?.cancel()
        openTask = nil
    }

    /// 4번 클로즈업을 바로 거둬요 (건너뛰기 · 끊김).
    private func endDoorScene() {
        doorSceneTask?.cancel()
        doorSceneTask = nil
        doorSceneStart = nil
    }

    /// 그림(또는 VoiceOver 버튼)을 눌렀어요. 1~4번 안내가 처리했으면 `true` — 바깥은 아무것도 안 해요.
    /// `destination`이 `nil`이면 누르는 영역 밖(싱크대 · 오븐 등 그 밖의 그림)을 누른 거예요.
    /// `instant`: VoiceOver면 3 · 4번 없이 바로 열어요 (동작 줄이기는 3번 0.8초 뒤 4번 장면 없이 바로 시트).
    func tap(_ destination: KitchenDestination?, instant: Bool) -> Bool {
        guard var flow = firstVisit, flow.locksKitchen else { return false }
        let effect = flow.tap(destination, instant: instant)
        firstVisit = flow
        switch effect {
        case .passThrough:
            return false
        case .none, .startNudgeTimer:
            return true
        case .sayNudge(let hop):
            nudgeTask?.cancel()
            nudgeTask = nil
            // 동작 줄이기면 폴짝 없이 글자만 한 번에 (명세 10-3 표).
            speech.say(FairyLines.firstVisitNudge, animated: animated, hop: hop && animated)
        case .hopOnly:
            if animated { speech.hop() }
        case .openAfterDelay:
            nudgeTask?.cancel()
            nudgeTask = nil
            // 3번 (0.8초): 화살표 대신 반짝임 + "냉장고 문을 열게요!"(폴짝, 보통 빠르기로 한 글자씩).
            // 동작 줄이기면 글자는 한 번에, 폴짝 없이 — 0.8초는 그대로 (2026-12-08 사용자 결정), 그 뒤 4번 장면 없이 바로 시트.
            speech.say(FairyLines.firstVisitOpening, animated: animated, hop: animated)
            openTask = Task { [weak self, sleep] in
                do { try await sleep(FirstVisitFlow.openingHold) } catch { return }
                guard let self, !Task.isCancelled, self.firstVisit?.isOpening == true else { return }
                self.openTask = nil
                // 0.8초에 글자가 덜 나왔으면 남은 글자를 한 번에.
                self.speech.skip()
                if self.animated {
                    self.startDoorScene()
                } else {
                    self.openFridgeAfterScene()
                }
            }
        case .openNow:
            nudgeTask?.cancel()
            nudgeTask = nil
            speech.say(FairyLines.firstVisitOpening, animated: false, hop: false)
            onOpenSpace?(.fridge)
        case .skipToSheet:
            openTask?.cancel()
            openTask = nil
            // 4번 장면 중이면 바로 거두지 않고 (부엌이 튀어 보이지 않게) 시트가 다 올라와 덮은 뒤에 거둬요 (`spaceSheetAppeared`).
            onOpenSpace?(.fridge)
        }
        return true
    }

    /// 4번 장면: 다가가기 0.6 → 문 열림 0.6 → 머무르기 0.3, 장면 1.5초에 시트를 열어요. 장면은 시트가 올라오기 시작하고
    /// `sheetCover`(0.7)초 뒤(다 덮은 뒤)에 거둬요 — `spaceSheetAppeared` (부엌 크기 · 카드 · 탭 바가 시트 뒤에서 원래대로).
    /// 시간으로만 거두면 시트를 처음 그리느라 늦게 올라올 때 (Debug 시뮬레이터에서 1초 넘게) 평소 부엌이 먼저 비쳐요.
    private func startDoorScene() {
        doorSceneStart = Date()
        openTask = Task { [weak self, sleep] in
            do { try await sleep(FirstVisitDoorTimeline.sheetAt) } catch { return }
            guard let self, !Task.isCancelled, self.firstVisit?.isOpening == true else { return }
            self.openTask = nil
            self.openFridgeAfterScene()
        }
    }

    /// 3 · 4번 끝에 냉장 시트를 열어요. 비활성 동안이면 (제어 센터 · 알림 센터, 또는 홈으로 나가는 중) 돌아올 때까지
    /// 미뤄요 — 그동안 클로즈업(문 열림)이 그대로 보여요. 그 사이 백그라운드로 가면 1번부터라 열지 않아요 (`prepareForSnapshot`).
    private func openFridgeAfterScene() {
        if isInactive {
            opensFridgeWhenActive = true
        } else {
            onOpenSpace?(.fridge)
        }
    }

    /// 공간 시트가 올라오기 시작했어요 (시트 내용이 화면에 나타남). 4번 장면 중이었으면 시트가 다 덮은 뒤 거둬요.
    func spaceSheetAppeared() {
        guard doorSceneStart != nil else { return }
        endDoorScene(after: FirstVisitDoorTimeline.sheetCover)
    }

    /// `delay`초 뒤 4번 장면을 거둬요 (그 전 시계는 취소).
    private func endDoorScene(after delay: Double) {
        doorSceneTask?.cancel()
        doorSceneTask = Task { [weak self, sleep] in
            do { try await sleep(delay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            self.doorSceneTask = nil
            if self.isNight {
                // 밤이면 시트 위 끝 너머(상태 바 자리)로 비치는 바탕이 클로즈업(낮)에서 밤으로 돌아와요 — 평소 낮 ↔ 밤
                // 바꿈처럼 0.4초 겹쳐 바꿔요 (한 번에 바뀌면 그 띠가 툭 어두워져요). 나머지는 시트 뒤라 안 보여요.
                withAnimation(.easeInOut(duration: KitchenMotionUIView.nightFade)) { self.doorSceneStart = nil }
            } else {
                self.doorSceneStart = nil
            }
        }
    }

    /// 탭 바 자리를 눌렀어요. 3 · 4번(냉장고를 누르고 시트를 기다리는 중)이면 탭을 바꾸지 않고 두 번째 누르기로 쳐서
    /// 바로 5번(냉장 시트)을 열어요 (명세 10-3, 2026-12-08 기획 결정) — `true`면 탭은 그대로.
    /// 그 밖엔 `false` — 탭 바가 평소처럼 처리해요.
    func tabBarTapped() -> Bool {
        guard isOpeningFridge else { return false }
        return tap(nil, instant: false)
    }

    /// 조명을 눌렀어요 → 낮 ↔ 밤. 요정이 그 자리에서 대답해요 (사용자가 한 일에 대한 대답이라 돌려 쓰기 순서와 따로).
    /// 대답은 잠깐만: 글자가 다 나온 뒤 `lightReplyHold`초 지나면 누르기 전 멘트로 폴짝 없이 한 글자씩 돌아가요.
    /// 그 안에 다시 누르면 새 대답으로 바뀌고 시간을 다시 세요. 돌려 쓰기 순서는 넘어가지 않아요.
    /// (1~4번엔 조명이 눌리지 않아요 — `tap`이 먼저 막아요.)
    func toggleLight(animated: Bool) {
        isNight.toggle()
        store.isNight = isNight
        replyToLight(animated: animated)
    }

    #if DEBUG
    /// `-startNight`: 조명을 끈 것처럼 밤으로 두고 대답해요. 기기에 저장하지 않아 다음 실행은 원래 고른 낮 · 밤이에요.
    func debugStartNight(animated: Bool) {
        isNight = true
        replyToLight(animated: animated)
    }
    #endif

    private func replyToLight(animated: Bool) {
        guard firstVisit == nil else { return }
        lightReplyTask?.cancel()
        lightReplyTask = nil
        // 조명 대답이 나와 있는 동안은 5초를 세지 않아요.
        cancelRotationTimer()
        // 대답이 보이는 중에 다시 누르면 돌아갈 멘트는 처음 것 그대로예요.
        if lineBeforeLightReply == nil { lineBeforeLightReply = speech.message }
        lightReplyAnimated = animated
        // 동작 줄이기면 `say`가 바로 끝 알림(`typingFinished`)을 불러 시간을 세기 시작해요.
        speech.say(isNight ? FairyLines.lightsOff : FairyLines.lightsOn, animated: animated)
    }

    private func cancelLightReply() {
        lightReplyTask?.cancel()
        lightReplyTask = nil
        lineBeforeLightReply = nil
    }

    /// 조명 대답 글자가 다 나왔어요 → `lightReplyHold`초 뒤 원래 멘트로.
    private func startLightReplyTimer() {
        guard let previous = lineBeforeLightReply, lightReplyTask == nil else { return }
        lightReplyTask = Task { [weak self, sleep] in
            do { try await sleep(Self.lightReplyHold) } catch { return }
            guard let self, !Task.isCancelled, self.lineBeforeLightReply == previous else { return }
            self.lightReplyTask = nil
            self.lineBeforeLightReply = nil
            // 전등 안내였으면 바뀐 낮 · 밤에 맞는 문구로 돌아가요.
            self.speech.say(FairyLines.matching(previous, isNight: self.isNight), animated: self.lightReplyAnimated, hop: false)
        }
    }

    #if DEBUG
    /// QA 화면 캡처용 (`-firstVisitStep`): 1번 대신 2번(`nudge`), 3번(`opening`, 0.8초에서 멈춤) 또는 4번 장면(`door`)에서 멈춰요.
    /// 시트는 열지 않아요. 4번 장면의 시각은 `-firstVisitDoorAt <초>`(다가가기 시작 뒤, 0.3 다가가기 중간 · 0.6 바꿔 끼움 ·
    /// 0.9 문 열림 중간 · 1.5 머무르기 끝)로 골라요. 없으면 장면이 한 번 흘러가 Figma 4번 모습에서 멈춰요.
    /// `play`는 2초 뒤 냉장고를 누른 것처럼 실제 시간으로 끝까지 흘러가 시트도 열려요 (녹화로 시트가 덮는 순간을 볼 때).
    func debugHoldFirstVisit(step: String) {
        guard var flow = firstVisit else { return }
        cancelFirstVisitTimers()
        switch step {
        case "nudge":
            _ = flow.nudgeTimerFired()
            firstVisit = flow
            speech.say(FairyLines.firstVisitNudge, animated: false, hop: false)
        case "play":
            // 2초 뒤 냉장고를 누른 것처럼 3 → 4 → 5를 실제 시간으로 끝까지 (시트도 열려요) — 화면 녹화용.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                _ = self?.tap(.space(.fridge), instant: false)
            }
        case "opening", "door":
            // 3번(0.8초)에서 멈추거나, 0.8초를 건너뛰고 4번 장면에서 멈춰요.
            _ = tap(.space(.fridge), instant: false)
            openTask?.cancel()
            openTask = nil
            if step == "door" {
                speech.skip()
                doorSceneStart = Date()
            }
        default:
            break
        }
    }
    #endif

    /// 공간 시트가 열렸어요. `hasItems`: 재료가 하나라도 있는지 (늦게 온 iCloud 동기화 확인).
    /// 첫 방문 중이면 5번(요정 카드)을 띄우고 (3초 뒤 6번 툴팁, `SheetGuide`), 진행을 "5번부터"로 저장해요.
    /// 재료가 이미 있으면 5~8번을 건너뛰고 첫 방문을 끝내요 (명세 10-3 "iCloud").
    func spaceSheetOpened(hasItems: Bool) {
        isSheetOpen = true
        cancelRotationTimer()
        cancelFirstVisitTimers()
        if firstVisit != nil {
            // 부엌 카드의 "냉장고 문을 열게요!"는 시트를 닫으면 돌려 쓰기 멘트로 바꿔요.
            firstVisit = nil
            rotationDueOnSheetClose = true
        }
        if progress != .done, hasItems {
            progress = .done
        }
        switch progress {
        case .done:
            sheet.begin(.normal, animated: animated)
        case .start, .fromSheet:
            progress = .fromSheet
            sheet.begin(.firstVisit, animated: animated)
        }
    }

    /// 시트 안에서 재료가 생겨 첫 방문이 끝났어요 (`SheetGuide`가 불러요). 시트를 닫으면 바로 돌려 쓰기 다음 멘트예요.
    private func finishFirstVisit() {
        guard progress != .done else { return }
        progress = .done
        rotationDueOnSheetClose = true
    }

    /// 멘트 글자가 다 나왔어요 → 조명 대답이면 잠시 뒤 원래 멘트로, 돌려 쓰기면 5초 뒤 다음 멘트로,
    /// 첫 방문 1번이면 3초 뒤 재촉.
    private func typingFinished() {
        if lineBeforeLightReply != nil,
           speech.message == FairyLines.lightsOff || speech.message == FairyLines.lightsOn {
            startLightReplyTimer()
        } else {
            restartRotationTimer()
        }
        guard var flow = firstVisit, speech.message == FairyLines.firstVisit else { return }
        let effect = flow.typingFinished(voiceOver: isVoiceOverRunning())
        firstVisit = flow
        guard effect == .startNudgeTimer else { return }
        nudgeTask = Task { [weak self, sleep] in
            do { try await sleep(FirstVisitFlow.nudgeDelay) } catch { return }
            guard let self, !Task.isCancelled, var flow = self.firstVisit else { return }
            self.nudgeTask = nil
            let effect = flow.nudgeTimerFired()
            self.firstVisit = flow
            // 시간이 지나 바뀌는 재촉은 폴짝 없이 (2026-12-08 사용자 결정).
            if effect == .sayNudge(hop: false) {
                self.speech.say(FairyLines.firstVisitNudge, animated: self.animated, hop: false)
            }
        }
    }
}
