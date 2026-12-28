import SwiftUI

/// 식단표 아래쪽 도구(연필 · 지우개 · 귀퉁이 종이 · 탭 바)를 다시 보일 때 (사용자 2026-12-28 "키보드 내렸을 때 튀는 것 같음").
/// 다 쓴 순간이 아니라 **키보드가 다 내려간 다음**에 넷이 함께 스르르 나와요. 쓰는 중인지는 화면의 `editing`이 알아요.
///
/// 영영 숨지 않게: 키보드가 안 떠 있으면(하드웨어 키보드) 바로 보이고, 내려갔다는 알림이 안 오면 `timeout` 뒤에 보여요.
struct MealToolsGate: Equatable {
    /// 화면 키보드가 떠 있는지 (올라오기 시작 ~ 다 내려감).
    private(set) var isKeyboardUp = false
    /// 다 썼는데 키보드가 아직 내려가는 중이면 그 차례. 차례가 바뀌면 기다림도 새로 시작해요.
    private(set) var wait: Wait?

    struct Wait: Equatable {
        let id: Int
        /// 포스트잇에 쓰다 닫았는지 (리스트 뷰는 탭 바를 숨기지 않아요 — 키보드 뒤에 가려져요).
        let onPaper: Bool
    }
    private var count = 0
    /// 쓰다가 꾹 눌러 연 메뉴가 떠 있는 동안: 키보드가 다 내려가도 도구 · 탭 바가 메뉴 뒤에서 튀어나오지 않고, 메뉴가 닫힐 때 나와요.
    private var menu: Menu?
    private struct Menu: Equatable { let onPaper: Bool }

    /// 키보드가 내려갔다는 알림을 기다리는 가장 긴 시간.
    static let timeout: Duration = .seconds(1)
    static let fade = Animation.easeOut(duration: 0.2)

    func showsTools(isWriting: Bool) -> Bool { !isWriting && wait == nil && menu == nil }

    /// 탭 바를 숨길지. `isWritingOnPaper`: 지금 포스트잇에 쓰는 중.
    func hidesTabBar(isWritingOnPaper: Bool) -> Bool { isWritingOnPaper || wait?.onPaper == true || menu?.onPaper == true }

    mutating func keyboardShows() { isKeyboardUp = true }

    mutating func keyboardHid() {
        isKeyboardUp = false
        wait = nil
    }

    mutating func startedWriting() { wait = nil }

    mutating func stoppedWriting(onPaper: Bool) {
        guard isKeyboardUp else { return }
        count += 1
        wait = Wait(id: count, onPaper: onPaper)
    }

    /// 다 쓰고(`stoppedWriting`) 바로 메뉴를 열었어요. 화면 키보드가 없으면 도구가 벌써 나와 있어서 그대로 둬요.
    mutating func menuOpened() { menu = wait.map { Menu(onPaper: $0.onPaper) } }
    mutating func menuClosed() { menu = nil }

    mutating func timedOut() { keyboardHid() }
}
