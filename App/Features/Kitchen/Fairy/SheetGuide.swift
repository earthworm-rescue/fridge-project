import Foundation
import Observation

/// 공간 시트 안 요정 카드 · + 툴팁 (`kitchen-space.md` 4-13 · 4-14, 첫 방문 E안 5~8번).
/// 시트를 열 때마다 `KitchenGuide.spaceSheetOpened(hasItems:)`가 `begin`으로 다시 맞춰요.
///
/// - 첫 방문(5 · 6번): 카드 "아직 재료가 없어요.\n우리 같이 재료를 채워볼까요?" + + 버튼 툴팁 "여기서 재료를 추가해요!".
///   툴팁은 시간으로 사라지지 않고 사용자가 무언가 하면 (그 동작은 그대로 하면서) 사라져요.
/// - 재료를 넣고 목록으로 돌아오면 (8번) "잘하셨어요!\n이제 다른 재료도 채워 볼까요?" (폴짝).
/// - 첫 방문이 아니면 빈 공간에서만 카드 "아직 재료가 없어요.\n+ 버튼으로 채워 보세요!", 툴팁 없음.
@MainActor
@Observable
final class SheetGuide {
    enum Mode: Equatable, Sendable {
        /// 5 · 6번 — 첫 방문 카드 + 툴팁.
        case firstVisit
        /// 8번 — 재료를 넣었어요. 시트를 닫을 때까지 칭찬 카드.
        case firstVisitDone
        /// 첫 방문이 아니에요 — 빈 공간에서만 + 안내 카드.
        case normal
    }

    let speech: FairySpeech
    private(set) var mode: Mode = .normal
    /// + 버튼 아래 툴팁 (6번).
    private(set) var tooltipVisible = false
    /// 첫 방문 중 재료가 생겼어요 → 첫 방문 끝 (`KitchenGuide`가 진행을 "끝"으로 저장해요).
    @ObservationIgnored var onItemsAdded: (() -> Void)?

    @ObservationIgnored private var animated = true
    /// 재료를 넣었지만 아직 재료 추가 화면이라, 목록으로 돌아오면 8번을 말해야 해요.
    @ObservationIgnored private var doneLinePending = false

    init(speech: FairySpeech = FairySpeech()) {
        self.speech = speech
    }

    /// 시트가 열렸어요. 멘트가 바뀌면 입이 움직여요 (첫 방문 5번은 누른 것이 없어 폴짝 없이).
    func begin(_ mode: Mode, animated: Bool) {
        self.mode = mode
        self.animated = animated
        doneLinePending = false
        tooltipVisible = mode == .firstVisit
        switch mode {
        case .firstVisit:
            speech.say(FairyLines.sheetFirstVisit, animated: animated, hop: false)
        case .firstVisitDone:
            speech.say(FairyLines.sheetFirstVisitDone, animated: animated, hop: animated)
        case .normal:
            speech.say(FairyLines.sheetEmpty, animated: animated, hop: false)
        }
    }

    /// 이 공간에서 카드를 보여 줄지. 첫 방문(5 · 8번)은 재료가 있어도, 평소엔 빈 공간에서만.
    func showsCard(spaceEmpty: Bool) -> Bool {
        mode != .normal || spaceEmpty
    }

    /// 사용자가 무언가 했어요 (+ · 탭 바 · 스크롤 · 아무 곳 누름). 툴팁만 사라지고 그 동작은 그대로 해요.
    func userActed() {
        tooltipVisible = false
    }

    /// 재료가 0개에서 생겼어요. `byUser`: 사용자가 재료 추가 화면에서 `N개 추가하기`를 눌렀는지
    /// (아니면 늦게 온 iCloud 동기화 — 카드 · 툴팁을 치우고 8번 없이 끝).
    func itemsAppeared(byUser: Bool) {
        guard mode == .firstVisit else { return }
        tooltipVisible = false
        onItemsAdded?()
        if byUser {
            mode = .firstVisitDone
            doneLinePending = true
        } else {
            mode = .normal
            speech.say(FairyLines.sheetEmpty, animated: false, hop: false)
        }
    }

    /// 재료 추가 화면에서 목록으로 돌아왔어요 → 남은 8번 멘트를 말해요 (사용자가 한 일에 대한 대답이라 폴짝).
    func listShown() {
        guard doneLinePending else { return }
        doneLinePending = false
        speech.say(FairyLines.sheetFirstVisitDone, animated: animated, hop: animated)
    }
}
