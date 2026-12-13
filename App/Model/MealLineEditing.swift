import Foundation

/// 식단표 ⌫(백스페이스) 규칙 — 메모장처럼 (사용자 결정 2026-12-11, `docs/decisions.md`).
/// 화면과 떼어 둔 순수 함수라 단위 테스트로 확인해요 (`MealLineEditingTests`).
///
/// 입력 칸이 **비었거나 커서가 맨 앞**(고른 글자 없음, 한글 조합 중 아님)일 때 ⌫를 누르면 불러요.
/// ① 글자도 태그도 없는 줄 → 그 줄을 지우고 윗줄 글자 끝으로.
/// ② 글자는 없고 태그만 있는 줄 → 태그 먼저 빼요 (한 번 더 누르면 ①).
/// ③ 글자가 있는 줄 맨 앞 → 윗줄 끝에 이어 붙여 한 줄로.
/// 임시 규칙: 합칠 때 태그는 윗줄 것, 윗줄에 없으면 아랫줄 것 · 30자를 넘으면 합치지 않음 ·
/// 그은(완료) 윗줄과는 합치지 않고, 그은 윗줄로 옮겨 가지도 않음(빈 줄이면 그 줄만 지우고 키보드 내림) · 맨 첫 줄 맨 앞 ⌫는 아무 일 없음.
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
        /// ① 인데 윗줄이 그은(다 만든) 줄 — 그은 줄은 고쳐 쓸 수 없어서(2026-12-11 사용자 결정) 이 줄만 지우고 키보드를 내려요 (임시).
        case deleteLineAndClose
        /// ③ 윗줄을 `name` · `weekday`로 바꾸고 이 줄을 지워요. 커서는 윗줄 원래 글자 끝(`cursor` 글자째).
        case mergeIntoPrevious(name: String, weekday: Int?, cursor: Int)
    }

    /// 맨 앞 ⌫. `previous`는 바로 윗줄 (맨 첫 줄이면 nil). `maxLength` = `MealPlanStore.maxNameLength` (30).
    static func backspaceAtStart(current: Line, previous: Line?,
                                 maxLength: Int = 30) -> BackspaceAction {
        if current.name.isEmpty {
            if current.weekday != nil { return .removeTag }
            guard let previous else { return .none }
            return previous.isDone ? .deleteLineAndClose : .deleteLine
        }
        guard let previous, !previous.isDone else { return .none }
        let merged = previous.name + current.name
        guard merged.count <= maxLength else { return .none }
        return .mergeIntoPrevious(name: merged, weekday: previous.weekday ?? current.weekday,
                                  cursor: previous.name.count)
    }

    // MARK: return (사용자 결정 2026-12-11 "두 줄로 나누기")

    enum ReturnAction: Equatable {
        /// 커서가 글자 끝: 지금 줄을 저장하고 아래에 빈 줄 (전과 같아요 — 꽉 차면 화면이 지금 줄에 남겨요).
        case newLineBelow
        /// 글자 가운데 · 맨 앞: 윗줄 = `upper`(요일 태그는 윗줄에 남음), 바로 아래 새 줄 = `lower`, 커서는 아랫줄 맨 앞.
        case split(upper: String, lower: String)
        /// 나누면 요리 99개(또는 빈 줄까지 198줄)를 넘어요: 나누지 않고 지금 줄을 저장만 해요 (임시).
        case keep
    }

    /// return을 눌렀어요. `selection`은 글자(Character) 단위 커서 · 고른 범위 (한글 조합은 먼저 끝낸 뒤).
    /// 고른 글자가 있으면 메모장처럼 그 글자는 빠져요. 나눈 자리 앞뒤 빈칸은 정리해요(윗줄 끝 · 아랫줄 앞).
    /// `dishCount`는 지금 줄을 포함한 이번 주 요리(이름 있는 줄) 수, `lineCount`는 빈 줄까지 센 줄 수
    /// (둘 다 아직 저장 안 한 새 줄도 셈). 나누면 아랫줄이 요리 하나 · 줄 하나를 더해요.
    static func returnPressed(current: Line, selection: Range<Int>, dishCount: Int, lineCount: Int = 0,
                              maxDishes: Int = MealPlanStore.maxDishesPerWeek,
                              maxLines: Int = MealPlanStore.maxLinesPerWeek) -> ReturnAction {
        let name = current.name
        let start = min(max(selection.lowerBound, 0), name.count)
        let end = min(max(selection.upperBound, start), name.count)
        let lowerRaw = String(name.dropFirst(end))
        guard !lowerRaw.trimmingCharacters(in: .whitespaces).isEmpty else { return .newLineBelow }
        guard dishCount + 1 <= maxDishes, lineCount + 1 <= maxLines else { return .keep }
        let upper = String(name.prefix(start))
        return .split(upper: String(upper.reversed().drop(while: \.isWhitespace).reversed()),
                      lower: String(lowerRaw.drop(while: \.isWhitespace)))
    }

    /// 입력 칸 글자 바뀜을 받아들일지 — 31번째 글자부터 막아요 (명세 10-20, QA 버그 2).
    enum LengthDecision: Equatable {
        /// 결과가 상한 이하이거나 글자 수가 줄거나 같아요 (지우기 · 조합 바꾸기).
        case allow
        /// 한글 자모 하나라 앞 글자와 합쳐질 수도 있어요 (예: `ㄱ` + `ㅏ` → `가`). 받되, 합쳐지지 않아 상한을 넘으면
        /// 입력 칸이 치기 전 글자로 되돌려요. (화면 한글 키보드는 자모를 먼저 넣고 그다음 글자로 바꿔요.)
        case allowIfComposes
        /// 늘어서 넘어요 — 막아요.
        case reject
    }

    /// 이미 쓴 글자는 절대 자르거나 바꾸지 않아요 — 받거나, 막거나, 치기 전으로 되돌릴 뿐이에요.
    static func lengthDecision(current: String, replacement: String, result: String,
                               maxLength: Int = 30) -> LengthDecision {
        if result.count <= maxLength || result.count <= current.count { return .allow }
        if result.count == maxLength + 1, isHangulJamo(replacement) { return .allowIfComposes }
        return .reject
    }

    /// 한글 호환 자모 한 글자(ㄱ–ㅣ)인지.
    static func isHangulJamo(_ text: String) -> Bool {
        guard text.unicodeScalars.count == 1, let scalar = text.unicodeScalars.first else { return false }
        return (0x3131...0x318E).contains(scalar.value)
    }
}

/// return을 누른 순간 화면 키보드가 몰래 옮긴 커서를 걸러 내고, 사용자가 둔 커서 자리를 돌려줘요.
///
/// 화면 한글 키보드는 return 키를 처리하면서 `textFieldShouldReturn`을 부르기 **바로 전, 같은 처리 안에서** 커서를
/// 지금 단어의 끝으로 옮겨요(`moveSelectionToEndOfWord`, 기기 확인 2026-12-11: "특별|한" → "특별한|", 띄어쓰기가
/// 없으면 단어 끝 = 글자 끝). 사용자가 누르기 · 트랙패드 · 화살표로 커서를 옮기는 건 늘 return과 다른 처리예요.
/// 그래서 시간 창 대신 "메인 큐 한 바퀴"를 기준으로 봐요: 글자는 그대로이고 커서만 바뀌면 바뀌기 전 자리를 적어 두고
/// (`selectionChanged`가 `true`면 다음 바퀴에 `endTurn`), 같은 바퀴 안에 return이 오면 그 자리에서 나눠요.
struct MealReturnCaretTracker {
    /// 마지막으로 본 커서 · 고른 범위(글자 단위)와 그때 글자.
    private(set) var caret: Range<Int>?
    private var text: String?
    /// 이번 바퀴에 글자 그대로 커서만 바뀌기 전 자리.
    private(set) var caretBeforeTurn: Range<Int>?

    /// 커서가 바뀔 때마다 불러요. `true`면 다음 메인 큐 바퀴에 `endTurn()`을 불러 주세요.
    mutating func selectionChanged(text: String, selection: Range<Int>) -> Bool {
        var startedTurn = false
        if text != self.text {
            caretBeforeTurn = nil
        } else if caretBeforeTurn == nil, let caret, caret != selection {
            caretBeforeTurn = caret
            startedTurn = true
        }
        caret = selection
        self.text = text
        return startedTurn
    }

    /// 바퀴가 끝났어요 — 이 뒤 return은 지금 커서에서 나눠요.
    mutating func endTurn() { caretBeforeTurn = nil }

    /// return 때 나눌 자리: 같은 바퀴에 커서만 옮겨졌으면 옮기기 전 자리, 아니면 지금 자리.
    mutating func selectionForReturn(current: Range<Int>) -> Range<Int> {
        defer { caretBeforeTurn = nil }
        return caretBeforeTurn ?? current
    }
}

/// 입력 칸 맨 앞에 숨겨 두는 보이지 않는 글자 (⌫ 길게 누르기 — 사용자 결정 2026-12-13 "윗줄도 계속 지워지게").
///
/// 왜: 화면 키보드는 ⌫를 누르고 있는 동안 커서 **앞에 글자가 있을 때만** 반복해요. 칸이 비거나 커서가 맨 앞에 오면
/// 반복을 멈춰서(시뮬레이터 확인: "미역국"을 누르고 있으면 국 · 역 · 미까지 지우고 끝, 빈 줄 ⌫ 규칙은 불리지도 않음)
/// 줄을 지우거나 윗줄과 합친 뒤 윗줄 글자를 이어서 지울 수 없었어요 (`hasText`를 늘 `true`로 해도 같았어요).
/// 그래서 칸 글자 맨 앞에 폭 0인 글자(U+200B) 하나를 늘 두고, 커서는 그 뒤로만 가게 해요. 키보드는 지울 글자가
/// 있다고 보고 반복을 이어 가고, 그 글자 바로 뒤의 ⌫는 칸이 받아 빈 줄 · 맨 앞 ⌫ 규칙(`MealLineEditing.backspaceAtStart`)으로
/// 돌려요. 그 글자는 화면 · 저장 · 글자 수 어디에도 들어가지 않아요(`logical`).
enum MealLineSentinel {
    static let mark = "\u{200B}"
    /// `mark`의 UTF-16 길이 (커서 자리 계산용).
    static let markUTF16 = mark.utf16.count

    /// 칸에 넣을 글자 (맨 앞에 `mark`).
    static func shown(_ logical: String) -> String { mark + logical }

    /// 칸 글자에서 `mark`를 모두 뺀 진짜 글자.
    static func logical(_ shown: String) -> String { shown.replacingOccurrences(of: mark, with: "") }

    /// 칸 글자가 `mark` 하나로 시작하는 모양이 아니면 다시 맞춰야 해요 (모두 지우기 · 붙여넣기 · 실행취소 뒤).
    static func needsRepair(_ shown: String) -> Bool {
        !shown.hasPrefix(mark) || shown.components(separatedBy: mark).count != 2
    }

    /// 커서가 갈 수 있는 가장 앞 자리 (UTF-16). `mark`가 없으면 0.
    static func floorUTF16(_ shown: String) -> Int { shown.hasPrefix(mark) ? markUTF16 : 0 }

    /// 칸의 UTF-16 자리 → 진짜 글자에서 몇 번째 글자 뒤인지.
    static func characterOffset(utf16 offset: Int, in shown: String) -> Int {
        let clamped = min(max(offset, 0), shown.utf16.count)
        let index = String.Index(utf16Offset: clamped, in: shown)
        return logical(String(shown[..<index])).count
    }

    /// 진짜 글자에서 `characters`번째 글자 뒤 → 칸의 UTF-16 자리 (`mark` 뒤).
    static func utf16Offset(character characters: Int, in shown: String) -> Int {
        let text = logical(shown)
        let prefix = String(text.prefix(min(max(characters, 0), text.count)))
        return floorUTF16(shown) + prefix.utf16.count
    }
}
