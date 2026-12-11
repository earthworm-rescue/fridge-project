import Testing
@testable import Fridge

@Suite("식단표 ⌫ 규칙 (메모장처럼)")
struct MealLineEditingTests {
    typealias Line = MealLineEditing.Line

    @Test("① 글자 · 태그 없는 줄 → 줄 지우고 윗줄로")
    func deleteEmptyLine() {
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: ""), previous: Line(name: "카레")) == .deleteLine)
        // 윗줄이 그은 줄이면 빈 줄만 지우고 키보드를 내려요 — 그은 줄은 고쳐 쓸 수 없어서 그 줄로 옮겨 가지 않아요 (2026-12-11).
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: ""), previous: Line(name: "카레", isDone: true)) == .deleteLineAndClose)
        // 윗줄이 빈 줄이어도 지워요.
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: ""), previous: Line(name: "")) == .deleteLine)
    }

    @Test("② 태그만 있는 줄 → 태그 먼저, 그다음 줄")
    func removeTagFirst() {
        let tagged = Line(name: "", weekday: 3)
        #expect(MealLineEditing.backspaceAtStart(current: tagged, previous: Line(name: "카레")) == .removeTag)
        #expect(MealLineEditing.backspaceAtStart(current: tagged, previous: nil) == .removeTag)
        var untagged = tagged
        untagged.weekday = nil
        #expect(MealLineEditing.backspaceAtStart(current: untagged, previous: Line(name: "카레")) == .deleteLine)
    }

    @Test("③ 글자 있는 줄 맨 앞 → 윗줄 끝에 합치기, 커서는 이은 자리")
    func merge() {
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "찌개"), previous: Line(name: "김치"))
                == .mergeIntoPrevious(name: "김치찌개", weekday: nil, cursor: 2))
    }

    @Test("합칠 때 태그: 윗줄 것, 없으면 아랫줄 것")
    func mergeTag() {
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "b", weekday: 5), previous: Line(name: "a", weekday: 1))
                == .mergeIntoPrevious(name: "ab", weekday: 1, cursor: 1))
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "b", weekday: 5), previous: Line(name: "a"))
                == .mergeIntoPrevious(name: "ab", weekday: 5, cursor: 1))
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "b"), previous: Line(name: "", weekday: 2))
                == .mergeIntoPrevious(name: "b", weekday: 2, cursor: 0))
    }

    @Test("30자를 넘으면 · 그은 윗줄이면 · 맨 첫 줄이면 아무 일 없음")
    func noMerge() {
        let twenty = String(repeating: "가", count: 20)
        let ten = String(repeating: "나", count: 10)
        let eleven = String(repeating: "나", count: 11)
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: ten), previous: Line(name: twenty))
                == .mergeIntoPrevious(name: twenty + ten, weekday: nil, cursor: 20))
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: eleven), previous: Line(name: twenty)) == .none)
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "b"), previous: Line(name: "a", isDone: true)) == .none)
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: "b"), previous: nil) == .none)
        #expect(MealLineEditing.backspaceAtStart(current: Line(name: ""), previous: nil) == .none)
    }

    @Test("30자 상한: 늘어서 넘는 입력은 막고, 합쳐질 수 있는 자모는 받고, 조합 · 지우기는 허용 (QA 버그 2)")
    func lengthCap() {
        let full = String(repeating: "가", count: 29) + "정"
        let n29 = String(repeating: "가", count: 29)
        func decide(_ current: String, _ replacement: String, _ result: String) -> MealLineEditing.LengthDecision {
            MealLineEditing.lengthDecision(current: current, replacement: replacement, result: result)
        }
        #expect(decide(full, "ㄱ", full + "ㄱ") == .allowIfComposes)
        #expect(decide(full, "ab", full + "ab") == .reject)
        #expect(decide(full, "a", full + "a") == .reject)
        #expect(decide(full, "", String(full.dropLast())) == .allow)
        #expect(decide("김치ㄱ", "기", "김치기") == .allow)
        #expect(decide(n29, "ㄱ", n29 + "ㄱ") == .allow)
        #expect(decide(n29 + "ㄱ", "ㅏ", n29 + "ㄱㅏ") == .allowIfComposes)
        #expect(decide(n29, "ㄱㄴ", n29 + "ㄱㄴ") == .reject)
        #expect(MealLineEditing.isHangulJamo("ㅏ"))
        #expect(!MealLineEditing.isHangulJamo("가"))
    }

    // MARK: return — 두 줄로 나누기 (사용자 결정 2026-12-11)

    @Test("글자 가운데 return → 커서 앞은 윗줄, 뒤는 아랫줄 (찜닭|닭가슴살 샐러드)")
    func splitMiddle() {
        let line = Line(name: "찜닭닭가슴살 샐러드")
        #expect(MealLineEditing.returnPressed(current: line, selection: 2..<2, rowCount: 5)
                == .split(upper: "찜닭", lower: "닭가슴살 샐러드"))
        // 나눈 자리 빈칸은 정리해요.
        #expect(MealLineEditing.returnPressed(current: Line(name: "찜닭 닭가슴살"), selection: 2..<2, rowCount: 5)
                == .split(upper: "찜닭", lower: "닭가슴살"))
        // 고른 글자는 빠져요.
        #expect(MealLineEditing.returnPressed(current: Line(name: "찜닭XX샐러드"), selection: 2..<4, rowCount: 5)
                == .split(upper: "찜닭", lower: "샐러드"))
    }

    @Test("맨 앞 return → 윗줄은 빈 줄, 글자는 모두 아랫줄")
    func splitAtStart() {
        #expect(MealLineEditing.returnPressed(current: Line(name: "카레"), selection: 0..<0, rowCount: 3)
                == .split(upper: "", lower: "카레"))
    }

    @Test("글자 끝 return → 전처럼 아래에 빈 줄 (뒤에 빈칸만 있어도)")
    func returnAtEnd() {
        #expect(MealLineEditing.returnPressed(current: Line(name: "카레"), selection: 2..<2, rowCount: 3) == .newLineBelow)
        #expect(MealLineEditing.returnPressed(current: Line(name: "카레 "), selection: 2..<2, rowCount: 3) == .newLineBelow)
        #expect(MealLineEditing.returnPressed(current: Line(name: ""), selection: 0..<0, rowCount: 3) == .newLineBelow)
        // 50줄이어도 끝 return은 전과 같아요 (화면이 지금 줄에 남겨요).
        #expect(MealLineEditing.returnPressed(current: Line(name: "카레"), selection: 2..<2, rowCount: 50) == .newLineBelow)
    }

    @Test("요일 태그가 있어도 나눠요 (태그는 윗줄 — 화면이 윗줄에 그대로 둬요)")
    func splitWithTag() {
        #expect(MealLineEditing.returnPressed(current: Line(name: "찜닭샐러드", weekday: 3), selection: 2..<2, rowCount: 5)
                == .split(upper: "찜닭", lower: "샐러드"))
    }

    @Test("50줄이 차 있으면 나누지 않아요 (임시)")
    func noSplitAtCap() {
        let line = Line(name: "찜닭샐러드")
        #expect(MealLineEditing.returnPressed(current: line, selection: 2..<2, rowCount: 50) == .keep)
        #expect(MealLineEditing.returnPressed(current: line, selection: 2..<2, rowCount: 49) == .split(upper: "찜닭", lower: "샐러드"))
    }
}
