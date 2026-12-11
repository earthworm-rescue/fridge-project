import Foundation

/// 식단표 ⌫(백스페이스) 규칙 — 메모장처럼 (사용자 결정 2026-12-11, `docs/decisions.md`).
/// 화면과 떼어 둔 순수 함수라 단위 테스트로 확인해요 (`MealLineEditingTests`).
///
/// 입력 칸이 **비었거나 커서가 맨 앞**(고른 글자 없음, 한글 조합 중 아님)일 때 ⌫를 누르면 불러요.
/// ① 글자도 태그도 없는 줄 → 그 줄을 지우고 윗줄 글자 끝으로.
/// ② 글자는 없고 태그만 있는 줄 → 태그 먼저 빼요 (한 번 더 누르면 ①).
/// ③ 글자가 있는 줄 맨 앞 → 윗줄 끝에 이어 붙여 한 줄로.
/// 임시 규칙: 합칠 때 태그는 윗줄 것, 윗줄에 없으면 아랫줄 것 · 30자를 넘으면 합치지 않음 ·
/// 그은(완료) 윗줄과는 합치지 않음 · 맨 첫 줄 맨 앞 ⌫는 아무 일 없음.
enum MealLineEditing {
    /// 한 줄 (지금 쓰는 줄은 입력 칸의 글자 · 고른 요일).
    struct Line: Equatable {
        var name: String
        var weekday: Int?
        var isDone: Bool = false
    }

    enum BackspaceAction: Equatable {
        /// 아무 일 없음 (글자 지우기도 없음).
        case none
        /// ② 태그(요일)만 빼요.
        case removeTag
        /// ① 이 줄을 지우고 윗줄을 글자 끝에서 고쳐 써요.
        case deleteLine
        /// ③ 윗줄을 `name` · `weekday`로 바꾸고 이 줄을 지워요. 커서는 윗줄 원래 글자 끝(`cursor` 글자째).
        case mergeIntoPrevious(name: String, weekday: Int?, cursor: Int)
    }

    /// 맨 앞 ⌫. `previous`는 바로 윗줄 (맨 첫 줄이면 nil). `maxLength` = `MealPlanStore.maxNameLength` (30).
    static func backspaceAtStart(current: Line, previous: Line?,
                                 maxLength: Int = 30) -> BackspaceAction {
        if current.name.isEmpty {
            if current.weekday != nil { return .removeTag }
            return previous == nil ? .none : .deleteLine
        }
        guard let previous, !previous.isDone else { return .none }
        let merged = previous.name + current.name
        guard merged.count <= maxLength else { return .none }
        return .mergeIntoPrevious(name: merged, weekday: previous.weekday ?? current.weekday,
                                  cursor: previous.name.count)
    }
}
