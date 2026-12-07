import Foundation
import Observation

/// 부엌 안내 — 요정이 언제 무슨 말을 할지, 첫 방문 안내를 어디까지 보여 줄지 정해요 (기능 명세 10-2 · 10-3).
/// 1단계(첫 방문): 공간 시트를 처음 열 때까지 "움직이는 곳을 눌러보세요!" 고정 + 이름표 · 3초 뒤 화살표.
/// 2단계(돌려 쓰기): 그다음 새로 들어올 때마다 `FairyRotation` 순서로 한 줄씩.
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
    func enter(_ entry: KitchenEntry, animated: Bool) {
        guard entry.isNewVisit else { return }
        isNight = false
        if isFirstVisit {
            // 첫 방문 중에는 멘트가 바뀌지 않아요. 이미 그 말을 하고 있으면 다시 폴짝하지 않아요.
            guard speech.message != FairyLines.firstVisit else { return }
            speech.say(FairyLines.firstVisit, animated: animated)
        } else {
            var rotation = store.rotation
            let line = rotation.next()
            store.rotation = rotation
            speech.say(FairyLines.rotation[line], animated: animated)
        }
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
    /// 첫 방문 중에는 멘트를 바꾸지 않아요 (명세 "첫 방문 중에는 멘트 고정", 임시).
    func toggleLight(animated: Bool) {
        isNight.toggle()
        guard !isFirstVisit else { return }
        speech.say(isNight ? FairyLines.lightsOff : FairyLines.lightsOn, animated: animated)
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
        arrowTask?.cancel()
        openTask?.cancel()
        openingTap = nil
        guard var flow = firstVisit, !flow.isFinished else { return }
        flow.sheetOpened()
        firstVisit = flow
        store.isFirstVisitComplete = true
    }

    /// 멘트 글자가 다 나왔어요 → 첫 방문이면 3초 뒤 화살표.
    private func typingFinished() {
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
