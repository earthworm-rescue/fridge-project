import Foundation

/// 정리 얼럿 캐러셀 상태 (결정 2026-12-19): 재료마다 한 장. 고르면 다음 장, 밀어서 앞 장으로 돌아가 다시 고를 수 있어요.
/// 마지막 장까지 고르면 `isFinished` — 그때 한 번에 `ShoppingStore.tidy(answers:)`. 그 전엔 아무것도 저장하지 않아요
/// (앱이 중간에 꺼져도 반쯤 정리된 상태가 없어요).
/// 어두운 곳을 누르거나 VoiceOver로 닫으면(결정 2026-12-22, 12-19 "바깥 눌러 닫기 없음"을 바꿈) 그때까지 답한 장과
/// 묻지 않는 줄만 정리하고, 답 안 한 줄은 장보기에 남겨요 (`ShoppingStore.tidy(answers:skipUnanswered:)`).
struct TidyDialogState: Equatable, Identifiable {
    let id = UUID()
    let questions: [ShoppingStore.TidyQuestion]
    private(set) var index = 0
    private(set) var answers: [UUID: ShoppingStore.TidyChoice] = [:]
    private(set) var isFinished = false
    /// 쪽 점 큰 점 묶음의 처음 장 (`TidyPageDots`). 넘긴 방향에 따라 밀려요.
    private(set) var dotWindowStart = 0

    init?(questions: [ShoppingStore.TidyQuestion]) {
        guard !questions.isEmpty else { return nil }
        self.questions = questions
    }

    var current: ShoppingStore.TidyQuestion { questions[index] }

    /// 지금 장의 회색 카드 값 (시안 1775:34266): 재료 이름 · 원래 칸 → 바꾼 칸. 표시 이름은 화면이 `공간>칸`으로 붙여요.
    struct Card: Equatable {
        let id: UUID
        let name: String
        let from: ShoppingStore.TidyQuestion.Place
        let to: ShoppingStore.TidyQuestion.Place
        var ingredientKey: String? = nil
    }

    var card: Card {
        Card(id: current.id, name: current.name, from: current.from, to: current.to, ingredientKey: current.ingredientKey)
    }

    /// 제목 — 모든 장 같은 문구 + 끝에 쪽 번호 "(5/20)" (결정 2026-12-20). 재료가 하나면 번호 없음.
    static let baseTitle = "이 재료는 어디에 옮길까요?"

    static func title(index: Int, count: Int) -> String {
        count > 1 ? "\(baseTitle) (\(index + 1)/\(count))" : baseTitle
    }

    var title: String { Self.title(index: index, count: questions.count) }

    /// 쪽 번호 `1/3` — 재료가 하나뿐이면 nil.
    var pageText: String? {
        questions.count > 1 ? "\(index + 1)/\(questions.count)" : nil
    }

    /// 카드 아래 쪽 점 — 재료가 하나면 빈 배열(점 없음).
    var dots: [TidyPageDots.Dot] {
        TidyPageDots.dots(count: questions.count, current: index, windowStart: dotWindowStart)
    }

    private mutating func moveDotWindow() {
        dotWindowStart = TidyPageDots.windowStart(previous: dotWindowStart, current: index, count: questions.count)
    }

    /// 이 장에서 고른 것 (앞 장으로 돌아왔을 때 전에 고른 것).
    var currentAnswer: ShoppingStore.TidyChoice? { answers[current.id] }

    /// 고르기: 답을 적고 다음 장, 마지막 장이면 끝.
    mutating func choose(_ choice: ShoppingStore.TidyChoice) {
        guard !isFinished else { return }
        answers[current.id] = choice
        if index + 1 < questions.count {
            index += 1
            moveDotWindow()
        } else {
            isFinished = true
        }
    }

    /// 밀어서 앞 장으로 (첫 장이면 그대로). 답은 남겨 두고, 그 장에서 다시 고르면 바꿔요.
    mutating func goBack() {
        guard !isFinished, index > 0 else { return }
        index -= 1
        moveDotWindow()
    }

    static func == (lhs: TidyDialogState, rhs: TidyDialogState) -> Bool {
        lhs.id == rhs.id && lhs.index == rhs.index && lhs.answers == rhs.answers && lhs.isFinished == rhs.isFinished
            && lhs.dotWindowStart == rhs.dotWindowStart
    }
}
