import Foundation

/// 정리 얼럿 캐러셀 상태 (결정 2026-12-19): 재료마다 한 장. 고르면 다음 장, 밀어서 앞 장으로 돌아가 다시 고를 수 있어요.
/// 마지막 장까지 고르면 `isFinished` — 그때 한 번에 `ShoppingStore.tidy(answers:)`. 그 전엔 아무것도 저장하지 않아요
/// (앱이 중간에 꺼져도 반쯤 정리된 상태가 없어요). 바깥 눌러 닫기 없음.
struct TidyDialogState: Equatable, Identifiable {
    let id = UUID()
    let questions: [ShoppingStore.TidyQuestion]
    private(set) var index = 0
    private(set) var answers: [UUID: ShoppingStore.TidyChoice] = [:]
    private(set) var isFinished = false

    init?(questions: [ShoppingStore.TidyQuestion]) {
        guard !questions.isEmpty else { return nil }
        self.questions = questions
    }

    var current: ShoppingStore.TidyQuestion { questions[index] }

    /// 지금 장의 회색 카드 값 (시안 1775:34266): 재료 이름 · 쪽 배지 · 원래 칸 → 바꾼 칸. 표시 이름은 화면이 `공간>칸`으로 붙여요.
    struct Card: Equatable {
        let id: UUID
        let name: String
        /// 쪽 배지 `1/3` — 재료가 하나뿐이면 nil(숨김).
        let page: String?
        let from: ShoppingStore.TidyQuestion.Place
        let to: ShoppingStore.TidyQuestion.Place
    }

    var card: Card {
        Card(id: current.id, name: current.name, page: pageText, from: current.from, to: current.to)
    }

    /// 쪽 표시 `1/3` — 재료가 하나뿐이면 nil(숨김).
    var pageText: String? {
        questions.count > 1 ? "\(index + 1)/\(questions.count)" : nil
    }

    /// 이 장에서 고른 것 (앞 장으로 돌아왔을 때 전에 고른 것).
    var currentAnswer: ShoppingStore.TidyChoice? { answers[current.id] }

    /// 고르기: 답을 적고 다음 장, 마지막 장이면 끝.
    mutating func choose(_ choice: ShoppingStore.TidyChoice) {
        guard !isFinished else { return }
        answers[current.id] = choice
        if index + 1 < questions.count {
            index += 1
        } else {
            isFinished = true
        }
    }

    /// 밀어서 앞 장으로 (첫 장이면 그대로). 답은 남겨 두고, 그 장에서 다시 고르면 바꿔요.
    mutating func goBack() {
        guard !isFinished, index > 0 else { return }
        index -= 1
    }

    static func == (lhs: TidyDialogState, rhs: TidyDialogState) -> Bool {
        lhs.id == rhs.id && lhs.index == rhs.index && lhs.answers == rhs.answers && lhs.isFinished == rhs.isFinished
    }
}
