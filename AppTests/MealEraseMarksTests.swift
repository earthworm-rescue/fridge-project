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

    @Test("지우는 폭은 16 (임시 2026-12-12, 상수 하나)")
    func width() {
        #expect(MealEraseMarks.eraseWidth == 16)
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

    @Test("가로는 지우개 폭 절반(8)까지, 세로는 그 줄 띠(글자 위아래 6)까지만 닿아요, 빈 줄은 안 닿아요")
    func touchArea() {
        #expect(MealEraseMarks.touches(CGPoint(x: 139, y: 150), a))
        #expect(!MealEraseMarks.touches(CGPoint(x: 141, y: 150), a))
        #expect(MealEraseMarks.touches(CGPoint(x: 60, y: 132), a))
        #expect(!MealEraseMarks.touches(CGPoint(x: 60, y: 131), a))
        #expect(MealEraseMarks.touches(CGPoint(x: 60, y: 171), a))
        // 두 줄 띠 사이 4pt는 어느 줄도 아니에요.
        #expect(!MealEraseMarks.touches(CGPoint(x: 60, y: 174), a))
        #expect(!MealEraseMarks.touches(CGPoint(x: 60, y: 174), b))
        #expect(!MealEraseMarks.touches(CGPoint(x: 32, y: 240), blank))
    }

    @Test("자국은 그 줄 띠 밖으로 번지지 않아요: 한 점은 한 줄에만, 모인 점은 모두 그 줄 띠 안 (사용자 결정 2026-12-12)")
    func marksClippedToRowBand() {
        var marks = MealEraseMarks()
        // 윗줄 a 글자 아래 끝 근처를 좌우로 문질러요 (옛 22pt 규칙에선 아랫줄 b에도 자국이 생겼어요).
        for (i, x) in stride(from: CGFloat(30), through: 140, by: 5).enumerated() {
            marks.add(CGPoint(x: x, y: i.isMultiple(of: 2) ? 168 : 171.5), rows: [a, b])
        }
        #expect(marks.marks[b.id] == nil)
        // 띠 사이로 내려가도 b에는 아무것도 안 생겨요.
        marks.add(CGPoint(x: 60, y: 174), rows: [a, b])
        #expect(marks.marks[b.id] == nil)
        let band = MealStrokeJudge.band(of: a)
        let local = CGRect(x: -MealEraseMarks.eraseWidth / 2, y: band.minY - a.name.minY,
                           width: a.name.width + MealEraseMarks.eraseWidth, height: band.height)
        let points = marks.marks[a.id]?.strokes.flatMap { $0 } ?? []
        #expect(!points.isEmpty)
        #expect(points.allSatisfy { local.contains($0) })
        // 그리는 폭 절반 + 띠 바깥 = 8 + 6 = 14 < 줄 사이 16: 지운 모양도 아랫줄 글자에 닿지 않아요.
        #expect(MealEraseMarks.eraseWidth / 2 + MealStrokeJudge.bandOutset < 16)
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

    @Test("연속 지우기: 판정된 줄은 자국을 그대로 두고 더 모으지 않고, 다른 줄은 계속 모아요")
    func judgeKeepsCollectingOtherRows() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        #expect(marks.judge(a.id).isEmpty)
        #expect(marks.marks[a.id]?.strength == 1)
        #expect(marks.add(CGPoint(x: 80, y: 150), rows: [a, b]).isEmpty)
        #expect(marks.add(CGPoint(x: 50, y: 194), rows: [a, b]) == [b.id])
        marks.judge(b.id)
        #expect(marks.judged == [a.id, b.id])
        // 지우개가 a · b를 벗어나도 판정된 줄 자국은 되돌리지 않아요.
        #expect(marks.leave(CGPoint(x: 50, y: 300), rows: [a, b]).isEmpty)
        let end = marks.end()
        #expect(end.restoring.isEmpty)
        #expect(end.judged == [a.id, b.id])
        #expect(marks.judged.isEmpty)
        // 화면이 줄을 지우면 자국도 치워요.
        marks.remove(a.id); marks.remove(b.id)
        marks.finishRestore(drag: end.drag)
        #expect(marks.marks.isEmpty)
    }

    @Test("판정 안 된 줄은 지우개가 그 줄 띠를 벗어나면 자국을 되돌리고, 다시 들어오면 새로 모아요")
    func leavingRestoresUnjudged() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        // 아직 a 안: 되돌리지 않아요.
        #expect(marks.leave(CGPoint(x: 60, y: 152), rows: [a, b]).isEmpty)
        // b로 내려갔어요 (위아래로 지나가기만): a 자국을 되돌려요.
        #expect(marks.leave(CGPoint(x: 60, y: 194), rows: [a, b]) == [a.id])
        #expect(marks.marks[a.id]?.strength == 0)
        marks.add(CGPoint(x: 60, y: 194), rows: [a, b])
        // 줄 사이 / 화면 밖으로 가면 b도 되돌려요.
        #expect(marks.leave(CGPoint(x: 60, y: 300), rows: [a, b]) == [b.id])
        // a로 돌아와 문지르면 새 자국.
        marks.add(CGPoint(x: 70, y: 150), rows: [a, b])
        #expect(marks.marks[a.id]?.strength == 1)
        #expect(marks.marks[a.id]?.strokes == [[CGPoint(x: 38, y: 12)]])
        // 손을 떼면 되돌린 자국은 치워요.
        let end = marks.end()
        #expect(end.judged.isEmpty)
        marks.finishRestore(drag: end.drag)
        #expect(marks.marks.isEmpty)
    }

    @Test("실행취소는 지금 끌기에서 판정된 줄 자국은 남겨요 (손을 떼면 지울 줄)")
    func undoKeepsCurrentJudged() {
        var marks = MealEraseMarks()
        marks.add(CGPoint(x: 50, y: 150), rows: [a, b])
        marks.add(CGPoint(x: 50, y: 194), rows: [a, b])
        marks.judge(a.id)
        #expect(marks.removeAll() == [b.id])
        #expect(marks.marks[a.id] != nil)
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
