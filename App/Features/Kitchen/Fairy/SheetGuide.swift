import Foundation
import Observation

/// 공간 시트 안 요정 카드 · + 툴팁 (`kitchen-space.md` 4-13 · 4-14, 첫 방문 E안 5~8번).
/// 시트를 열 때마다 `KitchenGuide.spaceSheetOpened(hasItems:)`가 `begin`으로 다시 맞춰요.
///
/// - 첫 방문 5번: 카드 "아직 재료가 없어요.\n우리 같이 재료를 채워볼까요?"만. 글자가 다 나오고 1.5초 뒤 (또는 그 전에
///   카드를 누르면 바로) 카드가 사라지고 (페이드 아웃 0.25) 6번 + 버튼 툴팁 "여기서 재료를 추가해요!"가 떠요 (페이드 인 0.2).
///   6번엔 카드가 없어요 (2026-12-08 사용자 결정, `kitchen-main.md` 10-3). 툴팁은 시간으로 사라지지 않고
///   사용자가 무언가 하면 (그 동작은 그대로 하면서) 사라져요.
/// - 재료를 넣고 목록으로 돌아오면 (8번) "잘하셨어요!\n이제 다른 재료도 채워 볼까요?" (폴짝). 글자가 다 나오고 3초 뒤
///   (또는 카드를 누르면 바로) 카드가 사라지고 (페이드 아웃 0.25) 다시 안 나와요 (2026-12-08 사용자).
/// - 첫 방문이 아니면 (빈 공간이어도) 카드 · 툴팁 없음 — 빈 칸 뱃지만 (2026-12-11 사용자, `kitchen-space.md` 4-13).
@MainActor
@Observable
final class SheetGuide {
    enum Mode: Equatable, Sendable {
        /// 5번(카드) → 6번(툴팁) — 첫 방문.
        case firstVisit
        /// 8번 — 재료를 넣었어요. 시트를 닫을 때까지 칭찬 카드.
        case firstVisitDone
        /// 첫 방문이 아니에요 — 카드 · 툴팁 없음.
        case normal
    }

    /// 첫 방문 시트 안 단계.
    enum FirstVisitStep: Equatable, Sendable {
        /// 5번 — 요정 카드만.
        case card
        /// 6번 — 툴팁만 (사용자가 무언가 해 툴팁이 사라져도 카드는 다시 안 나와요).
        case tooltip
    }

    /// 5번 카드 글자가 다 나온 뒤 6번 툴팁까지 (초, 2026-12-08 사용자 "2s 이내로" — 예전 3초).
    static let tooltipDelay: Double = 1.5
    /// 8번 카드 글자가 다 나온 뒤 카드가 사라지기까지 (초, 2026-12-08 사용자). 사라질 때 페이드 아웃은 `cardFadeOut`.
    static let doneCardHold: Double = 3
    /// 5 → 6번: 카드 페이드 아웃, 그다음 툴팁 페이드 인 (초).
    static let cardFadeOut: Double = 0.25
    static let tooltipFadeIn: Double = 0.2

    let speech: FairySpeech
    private(set) var mode: Mode = .normal
    /// 첫 방문(`mode == .firstVisit`) 중 5번인지 6번인지.
    private(set) var firstVisitStep: FirstVisitStep = .card
    /// + 버튼 아래 툴팁 (6번).
    private(set) var tooltipVisible = false
    /// 8번 카드가 아직 보이는지. 3초가 지나거나 누르면 거짓이 되고, 시트를 닫을 때까지 다시 안 나와요.
    private(set) var doneCardVisible = true
    /// 첫 방문 중 재료가 생겼어요 → 첫 방문 끝 (`KitchenGuide`가 진행을 "끝"으로 저장해요).
    @ObservationIgnored var onItemsAdded: (() -> Void)?

    @ObservationIgnored private var animated = true
    /// 재료를 넣었지만 아직 재료 추가 화면이라, 목록으로 돌아오면 8번을 말해야 해요.
    @ObservationIgnored private var doneLinePending = false
    @ObservationIgnored private let sleep: @Sendable (Double) async throws -> Void
    /// 5번 → 6번 1.5초 시계.
    @ObservationIgnored private var tooltipTask: Task<Void, Never>?
    /// 시트 목록이 보이는지 (재료 추가 · 칸 상세로 가 있으면 아니에요). 안 보이면 3초를 세지 않아요.
    @ObservationIgnored private var listVisible = true
    /// 5번 → 6번 1.5초 시계가 돌고 있는지 (테스트 · 확인용).
    var isTooltipTimerRunning: Bool { tooltipTask != nil }
    /// 8번 카드를 거두는 3초 시계.
    @ObservationIgnored private var doneCardTask: Task<Void, Never>?
    var isDoneCardTimerRunning: Bool { doneCardTask != nil }

    init(speech: FairySpeech = FairySpeech(),
         sleep: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.speech = speech
        self.sleep = sleep
        speech.onFinished = { [weak self] in self?.typingFinished() }
    }

    /// 시트가 열렸어요. 멘트가 바뀌면 입이 움직여요 (첫 방문 5번은 누른 것이 없어 폴짝 없이).
    func begin(_ mode: Mode, animated: Bool) {
        cancelTooltipTimer()
        cancelDoneCardTimer()
        doneCardVisible = true
        self.mode = mode
        self.animated = animated
        doneLinePending = false
        listVisible = true
        firstVisitStep = .card
        tooltipVisible = false
        switch mode {
        case .firstVisit:
            speech.say(FairyLines.sheetFirstVisit, animated: animated, hop: false)
        case .firstVisitDone:
            speech.say(FairyLines.sheetFirstVisitDone, animated: animated, hop: animated)
        case .normal:
            speech.say("", animated: false, hop: false) // 말할 것 없음 (카드가 안 나와요)
        }
        #if DEBUG
        // QA 화면 캡처용 `-firstVisitStep tooltip`: 5번을 건너뛰고 6번(툴팁만)으로 바로.
        if mode == .firstVisit, DebugLaunchOptions.firstVisitStep == "tooltip" { showTooltip() }
        #endif
    }

    /// 시트가 닫혔어요 — 1.5초 · 8번 3초 시계를 멈추고 8번 카드는 거둬요 (다시 열면 `begin`부터).
    func end() {
        cancelTooltipTimer()
        cancelDoneCardTimer()
        doneCardVisible = false
    }

    /// 다른 공간 토스트를 붙잡아 둘지 (PM 임시 결정 2026-12-09): 8번 카드가 떠 있는 동안은 토스트가 카드를 가리지 않게
    /// 기다렸다가 카드가 사라지면 띄워요. 8번 3초 시계는 그대로예요. 5 · 6번(`firstVisit`)도 붙잡아요 — 재료를 넣는 순간
    /// 8번으로 바뀌는데, 시트가 토스트와 "재료가 생김"을 어느 순서로 받을지 몰라서요. 평소엔 붙잡지 않아요.
    var holdsToasts: Bool {
        switch mode {
        case .firstVisit: true
        case .firstVisitDone: doneCardVisible
        case .normal: false
        }
    }

    /// 요정 카드를 보여 줄지. 첫 방문 5번 · 8번은 재료가 있어도 보이고, 6번은 카드 없음,
    /// 첫 방문이 아니면 빈 공간이어도 없음 (2026-12-11 사용자, `kitchen-space.md` 4-13).
    var showsCard: Bool {
        switch mode {
        case .firstVisit: firstVisitStep == .card
        case .firstVisitDone: doneCardVisible
        case .normal: false
        }
    }

    /// 요정 카드를 눌렀어요 (남은 글자는 카드가 이미 한 번에 보여 줬어요). 5번이면 1.5초를 기다리지 않고 바로 6번, 8번이면 카드를 바로 거둬요.
    func cardTapped() {
        if mode == .firstVisitDone {
            hideDoneCard()
            return
        }
        guard mode == .firstVisit, firstVisitStep == .card else { return }
        showTooltip()
    }

    /// 8번 카드를 거둬요 (3초가 지났거나 눌렀어요). 다시 안 나와요.
    private func hideDoneCard() {
        cancelDoneCardTimer()
        doneCardVisible = false
    }

    private func startDoneCardTimer() {
        cancelDoneCardTimer()
        guard doneCardVisible else { return }
        doneCardTask = Task { [weak self, sleep] in
            do { try await sleep(Self.doneCardHold) } catch { return }
            guard let self, !Task.isCancelled else { return }
            self.doneCardTask = nil
            self.hideDoneCard()
        }
    }

    private func cancelDoneCardTimer() {
        doneCardTask?.cancel()
        doneCardTask = nil
    }

    /// 카드 글자가 다 나왔어요 → 5번이면 1.5초 뒤 6번, 8번이면 3초 뒤 카드를 거둬요.
    private func typingFinished() {
        if mode == .firstVisitDone, listVisible, !doneLinePending,
           speech.message == FairyLines.sheetFirstVisitDone {
            startDoneCardTimer()
            return
        }
        guard mode == .firstVisit, firstVisitStep == .card, listVisible,
              speech.message == FairyLines.sheetFirstVisit else { return }
        startTooltipTimer()
    }

    private func startTooltipTimer() {
        cancelTooltipTimer()
        tooltipTask = Task { [weak self, sleep] in
            do { try await sleep(Self.tooltipDelay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            self.tooltipTask = nil
            self.showTooltip()
        }
    }

    private func cancelTooltipTimer() {
        tooltipTask?.cancel()
        tooltipTask = nil
    }

    /// 5번 → 6번: 카드가 사라지고 툴팁이 떠요 (페이드는 화면이 맡아요).
    private func showTooltip() {
        guard mode == .firstVisit, firstVisitStep == .card else { return }
        cancelTooltipTimer()
        firstVisitStep = .tooltip
        tooltipVisible = true
    }

    /// 사용자가 무언가 했어요 (+ · 탭 바 · 스크롤 · 아무 곳 누름). 툴팁만 사라지고 그 동작은 그대로 해요.
    func userActed() {
        tooltipVisible = false
    }

    /// 재료가 0개에서 생겼어요. `byUser`: 사용자가 재료 추가 화면에서 `N개 추가하기`를 눌렀는지
    /// (아니면 늦게 온 iCloud 동기화 — 카드 · 툴팁을 치우고 8번 없이 끝).
    func itemsAppeared(byUser: Bool) {
        guard mode == .firstVisit else { return }
        cancelTooltipTimer()
        tooltipVisible = false
        onItemsAdded?()
        if byUser {
            mode = .firstVisitDone
            doneLinePending = true
        } else {
            mode = .normal
            speech.say("", animated: false, hop: false)
        }
    }

    /// 시트 목록에서 다른 화면(재료 추가 · 칸 상세)으로 갔어요. 5번이면 1.5초 시계를 멈춰요 (카드가 안 보이니까).
    func listHidden() {
        listVisible = false
        cancelTooltipTimer()
        cancelDoneCardTimer()
    }

    /// 재료 추가 화면에서 목록으로 돌아왔어요 → 남은 8번 멘트를 말해요 (사용자가 한 일에 대한 대답이라 폴짝).
    /// 5번 중이었으면 카드가 다시 보이니 1.5초를 처음부터 세요.
    func listShown() {
        listVisible = true
        if mode == .firstVisit, firstVisitStep == .card, !speech.isTyping {
            startTooltipTimer()
        }
        // 8번이 보이는 중에 다른 화면에 다녀왔으면 3초를 처음부터 다시 세요.
        if mode == .firstVisitDone, !doneLinePending, doneCardVisible, !speech.isTyping {
            startDoneCardTimer()
        }
        guard doneLinePending else { return }
        doneLinePending = false
        speech.say(FairyLines.sheetFirstVisitDone, animated: animated, hop: animated)
    }
}
