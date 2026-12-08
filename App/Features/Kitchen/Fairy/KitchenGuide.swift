import Foundation
import Observation

/// 부엌 안내 — 요정이 언제 무슨 말을 할지, 첫 방문 안내를 어디까지 보여 줄지 정해요 (기능 명세 10-2 · 10-3).
/// 1단계(첫 방문): 공간 시트를 처음 열 때까지 "움직이는 곳을 눌러보세요!" 고정 + 이름표 · 3초 뒤 화살표.
/// 2단계(돌려 쓰기): 그다음 새로 들어올 때마다, 그리고 부엌 메인에 가만히 있으면 8초마다 `FairyRotation` 순서로 한 줄씩.
/// 요정은 사용자가 무언가 했을 때만 폴짝해요 (조명 누름 등). 앱 열기 · 돌아오기 · 8초 · 조명 대답 뒤 돌아가기는 말만 해요.
@MainActor
@Observable
final class KitchenGuide {
    let speech: FairySpeech
    @ObservationIgnored private let store: FairyGuideStore
    @ObservationIgnored private let sleep: @Sendable (Double) async throws -> Void

    /// 첫 방문 안내 순서. 첫 방문을 이미 마쳤으면 `nil`.
    private(set) var firstVisit: FirstVisitFlow?
    /// 공간을 눌러 시트를 기다리는 동안 반짝임 · 말풍선을 놓을 자리.
    private(set) var openingTap: KitchenTap?

    /// 조명을 꺼 부엌이 밤인지 (기능 명세 10-4). 그때만이에요 — 새로 들어오면 낮.
    private(set) var isNight = false

    /// 시트를 열어야 할 때 불러요 (`RootView`가 공간 시트를 열어요).
    @ObservationIgnored var onOpenSpace: ((SpaceKey) -> Void)?

    @ObservationIgnored private var arrowTask: Task<Void, Never>?
    @ObservationIgnored private var openTask: Task<Void, Never>?

    /// 조명 대답("쉿, 불 껐어요" / "다시 밝아졌어요!")을 두는 시간 (초). 글자가 다 나온 뒤부터 세요 (명세 10-4, 2026-12-08 사용자 결정).
    static let lightReplyHold: Double = 3
    /// 조명 대답 전에 보이던 멘트. 대답이 보이는 동안만 값이 있어요 — 시간이 지나면 이 멘트로 돌아가요.
    private(set) var lineBeforeLightReply: String?
    @ObservationIgnored private var lightReplyAnimated = true
    @ObservationIgnored private var lightReplyTask: Task<Void, Never>?

    /// 돌려 쓰기 멘트 간격 (초). 글자가 다 나온 뒤부터 세요 (기능 명세 10-2, 2026-12-08 사용자 결정).
    static let rotationInterval: Double = 8
    /// 공간 시트가 열려 있는지. 열려 있으면 8초를 세지 않아요.
    private(set) var isSheetOpen = false
    /// 다른 탭 · 백그라운드에 가 있는지. 가 있으면 8초를 세지 않아요.
    private(set) var isAway = false
    /// 8초 시계가 돌고 있는지 (테스트 · 확인용).
    var isRotationTimerRunning: Bool { rotationTask != nil }
    @ObservationIgnored private var rotationAnimated = true
    @ObservationIgnored private var rotationTask: Task<Void, Never>?

    var isFirstVisit: Bool { firstVisit.map { !$0.isFinished } ?? false }

    init(speech: FairySpeech = FairySpeech(), store: FairyGuideStore = FairyGuideStore(),
         sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.speech = speech
        self.store = store
        self.sleep = sleep
        self.firstVisit = store.isFirstVisitComplete ? nil : FirstVisitFlow()
        speech.onFinished = { [weak self] in self?.typingFinished() }
    }

    /// 앱을 켤 때 쓰는 안내. Debug 빌드에서는 실행 인자로 첫 방문을 처음부터 다시 볼 수 있어요.
    static func makeForLaunch() -> KitchenGuide {
        let store = FairyGuideStore()
        #if DEBUG
        DebugLaunchOptions.applyKitchenGuide(to: store)
        #endif
        return KitchenGuide(store: store)
    }

    /// 그림 위에 그릴 첫 방문 안내.
    var overlay: FirstVisitOverlayState? {
        guard let firstVisit, !firstVisit.isFinished else { return nil }
        var opening: FirstVisitOverlayState.Opening?
        if let space = firstVisit.openingSpace, let tap = openingTap {
            opening = FirstVisitOverlayState.Opening(space: space, tap: tap)
        }
        return FirstVisitOverlayState(showsLabels: firstVisit.showsLabels, showsArrow: firstVisit.showsArrow,
                                      opening: opening)
    }

    /// 부엌 화면에 들어왔어요. 새로 들어온 것이면 멘트를 정해 말해요.
    /// 공간 시트를 닫고 돌아오면 멘트는 그대로 두고 8초를 처음부터 다시 세요.
    func enter(_ entry: KitchenEntry, animated: Bool) {
        rotationAnimated = animated
        guard entry.isNewVisit else {
            isSheetOpen = false
            restartRotationTimer()
            return
        }
        isAway = false
        isSheetOpen = false
        isNight = false
        cancelLightReply()
        cancelRotationTimer()
        if isFirstVisit {
            // 첫 방문 중에는 멘트가 바뀌지 않아요. 이미 그 말을 하고 있으면 다시 말하지 않아요.
            guard speech.message != FairyLines.firstVisit else { return }
            // 누른 것이 없어서 폴짝하지 않아요 (2026-12-08 사용자 결정).
            speech.say(FairyLines.firstVisit, animated: animated, hop: false)
        } else {
            sayNextRotationLine(animated: animated)
        }
    }

    /// 다른 탭으로 갔거나 앱이 백그라운드로 갔어요. 8초를 멈춰요 (돌아오면 새로 들어온 것이라 새 멘트).
    func leave() {
        isAway = true
        cancelRotationTimer()
    }

    /// 안내 카드를 눌렀어요 (남은 글자는 `FairySpeech.skip`이 보여 줘요). 8초를 처음부터 다시 세요.
    func cardTapped() {
        restartRotationTimer()
    }

    /// 돌려 쓰기 다음 멘트. 순서는 기기에 저장해요. 폴짝 없이 한 글자씩 (입은 오물오물).
    private func sayNextRotationLine(animated: Bool) {
        var rotation = store.rotation
        let line = rotation.next()
        store.rotation = rotation
        speech.say(FairyLines.rotation[line], animated: animated, hop: false)
    }

    /// 지금 8초를 셀 수 있는지: 부엌 메인에 있고(시트 · 다른 탭 아님), 첫 방문 · 조명 대답 중이 아니에요.
    private var canRotate: Bool {
        !isFirstVisit && !isSheetOpen && !isAway && lineBeforeLightReply == nil
    }

    /// 8초를 처음부터 다시 세요. 글자가 아직 나오는 중이면 다 나온 뒤(`typingFinished`)에 세기 시작해요.
    private func restartRotationTimer() {
        cancelRotationTimer()
        guard canRotate, !speech.isTyping else { return }
        let animated = rotationAnimated
        rotationTask = Task { [weak self, sleep] in
            do { try await sleep(Self.rotationInterval) } catch { return }
            guard let self, !Task.isCancelled, self.canRotate else { return }
            self.rotationTask = nil
            self.sayNextRotationLine(animated: animated)
        }
    }

    private func cancelRotationTimer() {
        rotationTask?.cancel()
        rotationTask = nil
    }

    /// 그림(또는 VoiceOver 버튼)을 눌렀어요. 첫 방문 안내가 처리했으면 `true` — 바깥은 아무것도 안 해요.
    /// `instant`: 동작 줄이기 · VoiceOver면 반짝임 · 말풍선 없이 바로 열어요.
    func tap(_ destination: KitchenDestination, at tap: KitchenTap?, instant: Bool) -> Bool {
        guard var flow = firstVisit, !flow.isFinished else { return false }
        let effect = flow.tap(destination, instant: instant)
        firstVisit = flow
        switch effect {
        case .passThrough, .none, .startArrowTimer:
            return effect != .passThrough
        case .openNow(let space):
            arrowTask?.cancel()
            openTask?.cancel()
            onOpenSpace?(space)
            return true
        case .openAfterDelay(let space):
            arrowTask?.cancel()
            // 누른 자리를 못 잡았으면 그 공간 이름표 가운데에 반짝여요.
            openingTap = tap ?? FirstVisitLabel(space: space).centerTap
            openTask = Task { [weak self, sleep] in
                do { try await sleep(FirstVisitFlow.openDelay) } catch { return }
                guard let self, !Task.isCancelled, self.firstVisit?.openingSpace == space else { return }
                self.onOpenSpace?(space)
            }
            return true
        }
    }

    /// 조명을 눌렀어요 → 낮 ↔ 밤. 요정이 그 자리에서 대답해요 (사용자가 한 일에 대한 대답이라 돌려 쓰기 순서와 따로).
    /// 대답은 잠깐만: 글자가 다 나온 뒤 `lightReplyHold`초 지나면 누르기 전 멘트로 폴짝 없이 한 글자씩 돌아가요.
    /// 그 안에 다시 누르면 새 대답으로 바뀌고 시간을 다시 세요. 돌려 쓰기 순서는 넘어가지 않아요.
    /// 첫 방문 중에는 멘트를 바꾸지 않아요 (명세 "첫 방문 중에는 멘트 고정", 임시).
    func toggleLight(animated: Bool) {
        isNight.toggle()
        guard !isFirstVisit else { return }
        lightReplyTask?.cancel()
        lightReplyTask = nil
        // 조명 대답이 나와 있는 동안은 8초를 세지 않아요.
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
            self.speech.say(previous, animated: self.lightReplyAnimated, hop: false)
        }
    }

    #if DEBUG
    /// QA 화면 캡처용: 그 공간을 누른 것처럼 반짝임 · 말풍선을 띄우고 시트는 열지 않아요 (`-showFirstVisitBubble`).
    func debugHoldOpening(_ space: SpaceKey) {
        _ = tap(.space(space), at: FirstVisitLabel(space: space).centerTap, instant: false)
        openTask?.cancel()
    }
    #endif

    /// 공간 시트가 열렸어요. 처음이면 첫 방문을 마쳐요 (멘트는 그대로 두고, 다음에 새로 들어올 때부터 돌려 써요).
    func spaceSheetOpened() {
        isSheetOpen = true
        cancelRotationTimer()
        arrowTask?.cancel()
        openTask?.cancel()
        openingTap = nil
        guard var flow = firstVisit, !flow.isFinished else { return }
        flow.sheetOpened()
        firstVisit = flow
        store.isFirstVisitComplete = true
    }

    /// 멘트 글자가 다 나왔어요 → 조명 대답이면 잠시 뒤 원래 멘트로, 돌려 쓰기면 8초 뒤 다음 멘트로,
    /// 첫 방문이면 3초 뒤 화살표.
    private func typingFinished() {
        if lineBeforeLightReply != nil,
           speech.message == FairyLines.lightsOff || speech.message == FairyLines.lightsOn {
            startLightReplyTimer()
        } else {
            restartRotationTimer()
        }
        guard var flow = firstVisit else { return }
        let effect = flow.typingFinished()
        firstVisit = flow
        guard effect == .startArrowTimer else { return }
        arrowTask = Task { [weak self, sleep] in
            do { try await sleep(FirstVisitFlow.arrowDelay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            self.firstVisit?.arrowTimerFired()
        }
    }
}
