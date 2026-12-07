import Foundation
import Observation

/// 부엌 안내 — 요정이 언제 무슨 말을 할지 정해요 (기능 명세 10-2).
/// 1단계(첫 방문): 공간 시트를 처음 열 때까지 "움직이는 곳을 눌러보세요!" 고정.
/// 2단계(돌려 쓰기): 그다음 새로 들어올 때마다 `FairyRotation` 순서로 한 줄씩.
@MainActor
@Observable
final class KitchenGuide {
    let speech: FairySpeech
    @ObservationIgnored private let store: FairyGuideStore

    /// 아직 공간 시트를 한 번도 열지 않았는지.
    private(set) var isFirstVisit: Bool

    init(speech: FairySpeech = FairySpeech(), store: FairyGuideStore = FairyGuideStore()) {
        self.speech = speech
        self.store = store
        self.isFirstVisit = !store.isFirstVisitComplete
    }

    /// 앱을 켤 때 쓰는 안내. Debug 빌드에서는 실행 인자로 첫 방문을 처음부터 다시 볼 수 있어요.
    static func makeForLaunch() -> KitchenGuide {
        let store = FairyGuideStore()
        #if DEBUG
        DebugLaunchOptions.applyKitchenGuide(to: store)
        #endif
        return KitchenGuide(store: store)
    }

    /// 부엌 화면에 들어왔어요. 새로 들어온 것이면 멘트를 정해 말해요.
    func enter(_ entry: KitchenEntry, animated: Bool) {
        guard entry.isNewVisit else { return }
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

    /// 공간 시트가 열렸어요. 처음이면 첫 방문을 마쳐요 (멘트는 그대로 두고, 다음에 새로 들어올 때부터 돌려 써요).
    func spaceSheetOpened() {
        guard isFirstVisit else { return }
        isFirstVisit = false
        store.isFirstVisitComplete = true
    }
}
