import Testing
import CoreGraphics
import Foundation
@testable import Fridge

@Suite("식단표 지우개 자국 (사용자 결정 2026-12-12)")
struct MealEraseMarksTests {
    typealias Row = MealStrokeJudge.RowFrame

    // 줄 이름 글자: x 32부터 폭 100, 높이 28, 줄 간격 44.
    let a = Row(id: UUID(), name: CGRect(x: 32, y: 138, width: 100, height: 28))
    let b = Row(id: UUID(), name: CGRect(x: 32, y: 182, width: 100, height: 28))
    let blank = Row(id: UUID(), name: CGRect(x: 32, y: 226, width: 0, height: 28), isBlank: true)

    @Test("지우는 폭은 22 (상수 하나)")
    func width() {
        #expect(MealEraseMarks.eraseWidth == 22)
    }

    @Test("자국은 줄 id로, 줄 안 좌표로 모아요")
    func collectsPerRowLocal() {
        var marks = MealEraseMarks()
        let changed = marks.add(CGPoint(x: 52, y: 150), rows: [a, b])
        #expect(changed == [a.id])
        #expect(marks.marks[a.id]?.strokes == [[CGPoint(x: 20, y: 12)]])
        #expect(marks.marks[b.id] == nil)
        marks.add(CGPoint(x: 62, y: 194), rows: [a, b])
        #expect(marks.marks[b.id]?.strokes == [[CGPoint(x: 30, y: 12)]])
        // a를 벗어났다 다시 들어오면 새 길.
        marks.add(CGPoint(x: 72, y: 150), rows: [a, b])
        #expect(marks.marks[a.id]?.strokes.count == 2)
    }

    @Test("지우개 폭 절반(11) 안이면 글자 밖에서도 닿아요, 빈 줄은 안 닿아요")
    func touchArea() {
        #expect(MealEraseMarks.touches(CGPoint(x: 142, y: 150), a))
        #expect(!MealEraseMarks.touches(CGPoint(x: 144, y: 150), a))
        #expect(MealEraseMarks.touches(CGPoint(x: 60, y: 128), a))
        #expect(!MealEraseMarks.touches(CGPoint(x: 32, y: 240), blank))
    }

    @Test("점 줄이기: 2pt 안 움직인 점은 더하지 않아요")
    func thinning() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a])
        let small = marks.add(CGPoint(x: 51, y: 150.5), rows: [a])
        #expect(small.isEmpty)
        marks.add(CGPoint(x: 53, y: 150), rows: [a])
        #expect(marks.marks[a.id]?.strokes == [[CGPoint(x: 18, y: 12), CGPoint(x: 21, y: 12)]])
    }

    @Test("판정이 끝나면 그 줄 자국은 두고 다른 줄은 되돌리고, 더 모으지 않아요")
    func clearOnJudge() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        marks.add(CGPoint(x: 50, y: 190), rows: [a, b])
        let restoring = marks.judge(a.id)
        #expect(restoring == [b.id])
        #expect(marks.marks[a.id]?.strength == 1)
        #expect(marks.marks[b.id]?.strength == 0)
        #expect(marks.add(CGPoint(x: 80, y: 150), rows: [a, b]).isEmpty)
        // 줄이 지워지면 그 줄 자국도 치워요 (아랫줄이 올라와도 남지 않게).
        marks.remove(a.id)
        #expect(marks.marks[a.id] == nil)
        let end = marks.end()
        #expect(end.restoring.isEmpty)
        marks.finishRestore(drag: end.drag)
        #expect(marks.marks.isEmpty)
    }

    @Test("판정된 줄이 지워진 뒤에도 같은 끌기에선 다른 줄에 자국을 안 모으고, 손을 떼면 다시 모아요 (QA 2026-12-12)")
    func judgedLockSurvivesRemoval() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        marks.judge(a.id)
        marks.remove(a.id)
        // 지운 줄 자리로 b가 올라왔다고 해도, 끌기가 이어지는 동안은 자국 없음.
        let movedB = Row(id: b.id, name: a.name)
        #expect(marks.add(CGPoint(x: 60, y: 150), rows: [movedB]).isEmpty)
        #expect(marks.add(CGPoint(x: 70, y: 150), rows: [movedB]).isEmpty)
        #expect(marks.marks[b.id] == nil)
        _ = marks.end()
        #expect(marks.judged == nil)
        #expect(marks.add(CGPoint(x: 60, y: 150), rows: [movedB]) == [b.id])
    }

    @Test("판정 없이 손을 떼면 되돌린 뒤 치우고, 그 사이 새 끌기 자국은 남겨요")
    func clearOnCancel() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        marks.add(CGPoint(x: 60, y: 194), rows: [a, b])
        let end = marks.end()
        #expect(end.restoring == [a.id, b.id])
        #expect(marks.marks.values.allSatisfy { $0.strength == 0 })
        // 되돌리는 0.2초 안에 다음 끌기가 b를 다시 문질러요.
        marks.add(CGPoint(x: 70, y: 194), rows: [a, b])
        #expect(marks.marks[b.id]?.strokes == [[CGPoint(x: 38, y: 12)]])
        #expect(marks.marks[b.id]?.strength == 1)
        let cleared = marks.finishRestore(drag: end.drag)
        #expect(cleared == [a.id])
        #expect(marks.marks[b.id] != nil)
    }

    @Test("실행취소하면 자국을 모두 치워요")
    func clearOnUndo() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        marks.add(CGPoint(x: 50, y: 190), rows: [a, b])
        #expect(marks.removeAll() == [a.id, b.id])
        #expect(marks.marks.isEmpty)
    }

    @Test("상자는 바뀐 줄의 칸만 바꿔요")
    func boardUpdatesOnlyChangedSlots() {
        let board = MealEraseBoard()
        let slotA = board.slot(a.id), slotB = board.slot(b.id)
        board.update { $0.add(CGPoint(x: 50, y: 150), rows: [a, b]) }
        #expect(slotA.mark != nil)
        #expect(slotB.mark == nil)
        slotA.fading = true
        // 줄이 지워져도 사라지는 동안은 모습을 그대로 둬요 (글자가 다시 보이지 않게).
        board.remove(a.id)
        #expect(board.model.marks[a.id] == nil)
        #expect(slotA.mark != nil)
        #expect(slotA.fading)
        // 실행취소로 돌아오면 깨끗하게.
        board.removeAll()
        #expect(slotA.mark == nil)
        #expect(!slotA.fading)
    }
}
