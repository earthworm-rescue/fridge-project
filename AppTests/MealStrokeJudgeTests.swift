import Testing
import CoreGraphics
import Foundation
@testable import Fridge

@Suite("식단표 연필 · 지우개 판정 (명세 10-10 · 11 · 12)")
struct MealStrokeJudgeTests {
    typealias Row = MealStrokeJudge.RowFrame

    // 줄 이름 글자: x 32부터 폭 100, 높이 28, 줄 간격 44 (Figma 공책).
    let a = Row(id: UUID(), name: CGRect(x: 32, y: 138, width: 100, height: 28))
    let b = Row(id: UUID(), name: CGRect(x: 32, y: 182, width: 100, height: 28))
    let c = Row(id: UUID(), name: CGRect(x: 32, y: 226, width: 60, height: 28))

    private func line(_ x0: CGFloat, _ x1: CGFloat, y: CGFloat, steps: Int = 10) -> [CGPoint] {
        (0...steps).map { CGPoint(x: x0 + (x1 - x0) * CGFloat($0) / CGFloat(steps), y: y) }
    }

    // MARK: 연필 — 절반 규칙

    @Test("글자 폭 절반 이상 가로로 지나가면 그어요")
    func halfOrMore() {
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 82, y: 152), rows: [a]) == [a.id]) // 정확히 50%
        #expect(MealStrokeJudge.struckRows(stroke: line(20, 200, y: 150), rows: [a]) == [a.id]) // 글자 밖까지
    }

    @Test("절반이 안 되면 안 그어요")
    func lessThanHalf() {
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 80, y: 152), rows: [a]).isEmpty) // 48%
        #expect(MealStrokeJudge.coverage(of: line(32, 80, y: 152), over: a) < 0.5)
    }

    @Test("글자 밖 가로 부분은 세지 않아요")
    func outsideTextNotCounted() {
        // 글자 오른쪽 끝 132 너머로 길게 그어도 글자 위는 100–132 = 32%.
        #expect(MealStrokeJudge.coverage(of: line(100, 300, y: 152), over: a) == 0.32)
    }

    @Test("같은 자리를 왔다 갔다 해도 한 번만 세요")
    func overlapCountedOnce() {
        let zigzag = line(32, 62, y: 150) + line(62, 32, y: 154) + line(32, 62, y: 150)
        #expect(MealStrokeJudge.coverage(of: zigzag, over: a) == 0.3)
        #expect(MealStrokeJudge.struckRows(stroke: zigzag, rows: [a]).isEmpty)
    }

    @Test("줄 판정 띠는 글자 위아래 6pt까지 — 그 밖은 줄 위가 아니에요")
    func band() {
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 132, y: 133), rows: [a]) == [a.id]) // 위로 5
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 132, y: 171), rows: [a]) == [a.id]) // 아래로 5
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 132, y: 175), rows: [a, b]).isEmpty) // 두 줄 사이
    }

    @Test("세로로 그으면 여러 줄을 지나도 아무 줄도 안 그어요")
    func vertical() {
        let stroke = [CGPoint(x: 60, y: 120), CGPoint(x: 62, y: 280)]
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: [a, b, c]).isEmpty)
    }

    @Test("한 번에 여러 줄을 그으면 지나간 줄 모두 (사용자 결정 10-10)")
    func multiRow() {
        // a를 가로로 → 아래로 내려와 b를 가로로 (지그재그 한 획).
        let stroke = line(32, 132, y: 152) + line(132, 32, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: [a, b, c]) == [a.id, b.id])
    }

    @Test("완만한 대각선: 띠 안에서 덮은 가로 길이로 판정")
    func diagonal() {
        // y 132 → 172 (띠 높이 40)을 지나며 x 32 → 132: 띠 안 가로 100 = 100%.
        #expect(MealStrokeJudge.struckRows(stroke: [CGPoint(x: 32, y: 132), CGPoint(x: 132, y: 172)], rows: [a]) == [a.id])
        // 가파른 대각선: 같은 띠를 x 20만큼만 → 20%.
        #expect(MealStrokeJudge.struckRows(stroke: [CGPoint(x: 40, y: 100), CGPoint(x: 80, y: 260)], rows: [a]).isEmpty)
    }

    @Test("빈 선 · 점 하나 · 줄 밖 낙서는 아무 줄도 안 그어요")
    func emptyAndOutside() {
        #expect(MealStrokeJudge.struckRows(stroke: [], rows: [a]).isEmpty)
        #expect(MealStrokeJudge.struckRows(stroke: [CGPoint(x: 60, y: 150)], rows: [a]).isEmpty)
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 300, y: 500), rows: [a, b, c]).isEmpty)
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 300, y: 500), rows: []).isEmpty)
    }

    @Test("겹치는 구간 합치기")
    func covered() {
        #expect(MealStrokeJudge.covered([0...10, 5...20, 30...40]) == 30)
        #expect(MealStrokeJudge.covered([]) == 0)
    }

    // MARK: 지우개 — 문지르기

    private func rub(_ tracker: inout MealStrokeJudge.RubTracker, xs: [CGFloat], y: CGFloat, rows: [Row]) -> [UUID] {
        xs.flatMap { tracker.move(to: CGPoint(x: $0, y: y), rows: rows) }
    }

    @Test("좌우로 문지르면(→ ← →) 그 줄 한 번")
    func rubDetected() {
        var tracker = MealStrokeJudge.RubTracker()
        let result = rub(&tracker, xs: [40, 60, 80, 60, 40, 60, 80, 60, 40], y: 152, rows: [a, b])
        #expect(result == [a.id])
        #expect(tracker.rubbed == [a.id])
    }

    @Test("글자 너머까지 넘어가며 문질러도 글자 위를 지난 만큼으로 지워요")
    func rubOvershootingText() {
        var tracker = MealStrokeJudge.RubTracker()
        // c: 이름 x 32–92. 70 ↔ 130으로 문질러요 — 글자 위 70–92(22pt)만 세요.
        #expect(rub(&tracker, xs: [70, 100, 130, 100, 70, 100, 130], y: 240, rows: [c]) == [c.id])
    }

    @Test("문지르다 글자 · 자리 끝을 넘어가 되돌아와도 셈이 끊기지 않아요 (QA 재현: 미역국 60 ↔ 120)")
    func rubTurningPastEdgeKeepsCount() {
        // 미역국: 이름 x 32–71.3. 옛 자리(오른쪽 +48 = 119.3)는 120에서 되돌 때마다 셈이 처음부터라 안 지워졌어요.
        let short = Row(id: UUID(), name: CGRect(x: 32, y: 270, width: 39.33, height: 28))
        var tracker = MealStrokeJudge.RubTracker()
        var xs: [CGFloat] = []
        for _ in 0..<3 { xs += [60, 68, 77, 86, 94, 103, 111, 120, 111, 103, 94, 86, 77, 68] }
        #expect(rub(&tracker, xs: xs, y: 284, rows: [short]) == [short.id])
    }

    @Test("글자 오른쪽 · 왼쪽 빈 공간에서만 문지르면 안 지워요 (사용자 결정: 글자가 있는 영역만)")
    func rubOutsideTextIgnored() {
        var right = MealStrokeJudge.RubTracker()
        // c 글자 끝 92 바로 너머 96 ↔ 140.
        #expect(rub(&right, xs: [96, 140, 96, 140, 96, 140, 96, 140], y: 240, rows: [c]).isEmpty)
        var left = MealStrokeJudge.RubTracker()
        // 글자 시작 32 왼쪽 0 ↔ 30.
        #expect(rub(&left, xs: [0, 30, 0, 30, 0, 30, 0, 30], y: 240, rows: [c]).isEmpty)
    }

    @Test("빈 줄(글자 없음)은 지우개로 안 지워져요 (⌫로 지워요)")
    func blankRowNotRubbed() {
        let blank = Row(id: UUID(), name: CGRect(x: 32, y: 182, width: 0, height: 28), isBlank: true)
        let blankWide = Row(id: UUID(), name: CGRect(x: 32, y: 226, width: 60, height: 28), isBlank: true)
        var tracker = MealStrokeJudge.RubTracker()
        #expect(rub(&tracker, xs: [20, 75, 20, 75, 20, 75, 20, 75], y: 196, rows: [blank, blankWide]).isEmpty)
        #expect(rub(&tracker, xs: [40, 80, 40, 80, 40, 80, 40, 80], y: 240, rows: [blank, blankWide]).isEmpty)
    }

    @Test("놓기만 · 한 방향으로 지나가기는 문지르기가 아니에요")
    func noRubWithoutBackAndForth() {
        var still = MealStrokeJudge.RubTracker()
        #expect(rub(&still, xs: [60, 60, 60, 60], y: 152, rows: [a]).isEmpty)
        var pass = MealStrokeJudge.RubTracker()
        #expect(rub(&pass, xs: [0, 40, 80, 120, 160], y: 152, rows: [a]).isEmpty)
    }

    @Test("손 떨림(8pt보다 짧은 왕복)은 세지 않아요")
    func jitterIgnored() {
        var tracker = MealStrokeJudge.RubTracker()
        #expect(rub(&tracker, xs: [60, 63, 60, 63, 60, 63, 60, 63], y: 152, rows: [a]).isEmpty)
    }

    @Test("한 번 끌기에서 같은 줄은 한 번만 (선을 지운 줄이 바로 지워지지 않게)")
    func oncePerDrag() {
        var tracker = MealStrokeJudge.RubTracker()
        let xs: [CGFloat] = [40, 60, 80, 60, 40, 60, 80]
        #expect(rub(&tracker, xs: xs, y: 152, rows: [a]) == [a.id])
        #expect(rub(&tracker, xs: xs + xs, y: 152, rows: [a]).isEmpty)
    }

    @Test("줄 띠를 벗어나면 그 줄 셈은 처음부터")
    func leavingResets() {
        var tracker = MealStrokeJudge.RubTracker()
        _ = rub(&tracker, xs: [40, 60, 80, 60, 40], y: 152, rows: [a]) // → ← 까지
        _ = tracker.move(to: CGPoint(x: 40, y: 400), rows: [a])     // 벗어남
        #expect(rub(&tracker, xs: [40, 60, 80], y: 152, rows: [a]).isEmpty)
    }

    @Test("한 끌기로 두 줄을 차례로 문지르면 둘 다")
    func rubTwoRows() {
        var tracker = MealStrokeJudge.RubTracker()
        let xs: [CGFloat] = [40, 60, 80, 60, 40, 60, 80]
        let first = rub(&tracker, xs: xs, y: 152, rows: [a, b])
        let second = rub(&tracker, xs: xs, y: 196, rows: [a, b])
        #expect(first == [a.id])
        #expect(second == [b.id])
    }

    @Test("문질러 지운 줄 아래 줄이 지우개 밑으로 올라와도 남은 문지르기로 같이 지워지지 않아요 (기기 확인)")
    func noCascadeAfterDelete() {
        var tracker = MealStrokeJudge.RubTracker()
        // a를 → ← → 로 지워요.
        #expect(rub(&tracker, xs: [40, 60, 80, 60, 40, 60, 80], y: 152, rows: [a, b]) == [a.id])
        tracker.rowsChanged()
        // b가 a 자리로 올라왔어요 (같은 id, 위 끝 138).
        let bUp = Row(id: b.id, name: a.name)
        // 같은 높이에서 계속 문질러도(꺾기 여러 번) 안 지워요.
        #expect(rub(&tracker, xs: [100, 120, 60, 120, 60, 120, 60], y: 152, rows: [bUp]).isEmpty)
        // 지우개가 줄 높이를 벗어났다(22pt 이상) 돌아와 다시 문지르면 그때 지워요.
        _ = tracker.move(to: CGPoint(x: 60, y: 200), rows: [bUp])
        #expect(rub(&tracker, xs: [60, 90, 120, 90, 60, 90], y: 152, rows: [bUp]) == [b.id])
    }

    @Test("줄이 움직이면(셈 도중 위 줄이 사라짐) 그 줄 셈은 처음부터")
    func rowMovedRestarts() {
        var tracker = MealStrokeJudge.RubTracker()
        // b 자리에서 → ← 까지 셌는데, b가 44 위로 올라왔어요.
        _ = rub(&tracker, xs: [40, 60, 80, 60, 40], y: 196, rows: [b])
        let bUp = Row(id: b.id, name: b.name.offsetBy(dx: 0, dy: -44))
        #expect(rub(&tracker, xs: [60, 80], y: 152, rows: [bUp]).isEmpty)
    }

    // MARK: 줄 누르기 (사용자 결정 2026-12-11 "빈 곳 넓히기")

    @Test("글자 · 태그(+8)를 누르면 고쳐 쓰기, 오른쪽 빈 공간은 키보드가 있으면 내리기 · 없으면 아무 일 없음")
    func rowTapRegions() {
        // 이름 100, 태그 70 → 글자 · 태그 끝 = 100 + 8 + 70 = 178, 여유 8 → 186.
        func tap(_ x: CGFloat, tag: CGFloat? = 70, blank: Bool = false, keyboard: Bool) -> MealStrokeJudge.RowTap {
            MealStrokeJudge.rowTap(x: x, nameWidth: blank ? 0 : 100, tagWidth: tag, isBlank: blank, keyboardUp: keyboard)
        }
        #expect(tap(10, keyboard: true) == .edit)       // 글자
        #expect(tap(150, keyboard: true) == .edit)      // 태그
        #expect(tap(186, keyboard: true) == .edit)      // 여유 끝
        #expect(tap(187, keyboard: true) == .dismiss)   // 오른쪽 빈 공간 + 키보드
        #expect(tap(300, keyboard: false) == .none)     // 오른쪽 빈 공간, 키보드 없음
        #expect(tap(150, keyboard: false) == .edit)
        // 태그 없는 줄: 글자 끝 100 + 8.
        #expect(tap(108, tag: nil, keyboard: true) == .edit)
        #expect(tap(120, tag: nil, keyboard: true) == .dismiss)
        // 빈 줄(태그만 있는 줄 포함)은 어디를 눌러도 그 줄에 써요.
        #expect(tap(300, tag: nil, blank: true, keyboard: true) == .edit)
        #expect(tap(300, tag: 70, blank: true, keyboard: false) == .edit)
    }
}

// MARK: 연필 — 못 그었을 때 토스트 두 가지 (사용자 결정 2026-12-11)

extension MealStrokeJudgeTests {
    @Test("절반 이상이면 그은 줄들을 돌려줘요")
    func pencilStruck() {
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 132, y: 152), rows: [a, b]) == .struck([a.id]))
    }

    @Test("요리 글자 위를 절반 안 되게 그으면 '조금 더 길게'")
    func pencilTooShort() {
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 60, y: 152), rows: [a, b]) == .tooShort)
        // 글자 끝을 조금 걸치고 오른쪽 빈 곳으로 길게 — 글자 위는 32%라 짧아요.
        #expect(MealStrokeJudge.judgePencil(stroke: line(100, 300, y: 152), rows: [a]) == .tooShort)
    }

    @Test("줄 아래 빈 화면 · 두 줄 사이 · 줄 오른쪽 빈 곳에 그리면 '빈 곳'")
    func pencilMissedEmpty() {
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 200, y: 400), rows: [a, b, c]) == .missedEmpty)
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 132, y: 175), rows: [a, b]) == .missedEmpty)
        #expect(MealStrokeJudge.judgePencil(stroke: line(140, 300, y: 152), rows: [a]) == .missedEmpty)
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 200, y: 400), rows: []) == .missedEmpty) // 빈 장
    }

    @Test("빈 줄 위에 그으면 '빈 곳' — 빈 줄은 다 만든 걸로 안 바뀌어요")
    func pencilOnBlankRow() {
        let blank = Row(id: UUID(), name: CGRect(x: 32, y: 182, width: 100, height: 28), isBlank: true)
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 132, y: 196), rows: [a, blank]) == .missedEmpty)
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 50, y: 196), rows: [a, blank]) == .missedEmpty)
    }
}

// MARK: 연필 — 선은 요리 줄 글자 위를 가로로 긋기 시작한 점부터 (사용자 결정 2026-12-11 · B1)

extension MealStrokeJudgeTests {
    /// 점 `from`에서 `to`까지 곧게 (한 걸음 2pt 정도로 나눠요 — 손가락 움직임처럼).
    private func path(_ from: CGPoint, _ to: CGPoint) -> [CGPoint] {
        let steps = max(1, Int(hypot(to.x - from.x, to.y - from.y) / 2))
        return (0...steps).map { i in
            let t = CGFloat(i) / CGFloat(steps)
            return CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
        }
    }

    @Test("쉼 자리에서 줄 오른쪽 빈 곳을 지나 올라가는 길은 선이 아니에요")
    func pencilTravelNotDrawn() {
        // 연필 끝이 화면 오른쪽(x 330)에서 위로 — 글자 띠(x 32–132)에 안 닿아요.
        #expect(MealStrokeJudge.pencilStart(path: path(CGPoint(x: 330, y: 700), CGPoint(x: 330, y: 150)), rows: [a, b, c]) == nil)
        // 빈 줄 띠는 시작 자리가 아니에요.
        let blank = Row(id: UUID(), name: CGRect(x: 32, y: 270, width: 100, height: 28), isBlank: true)
        #expect(MealStrokeJudge.pencilStart(path: line(32, 132, y: 284), rows: [blank]) == nil)
    }

    @Test("글자 위를 가로로 그으면 글자 띠에 들어온 점부터 선이 시작돼요")
    func pencilStartPoint() {
        // 오른쪽에서 왼쪽으로 a 줄(띠 y 132–172, x 32–132)에 가로로 들어와요 → 글자 오른쪽 끝 132에서 시작.
        let start = MealStrokeJudge.pencilStart(path: line(200, 100, y: 152, steps: 50), rows: [a])
        #expect(near(start?.first, CGPoint(x: 132, y: 152)))
        #expect(start?.last == CGPoint(x: 100, y: 152))
        // 가로로 12pt가 안 되면 아직 시작하지 않아요.
        #expect(MealStrokeJudge.pencilStart(path: line(60, 66, y: 150), rows: [a]) == nil)
    }

    @Test("B1: 다른 줄로 가며 비스듬히 가로지른 줄은 선이 시작되지 않고, 노린 줄에서 가로로 그으면 거기서 시작")
    func pencilDiagonalPassNoStart() {
        // (20, 280) → (120, 150): 약 52° — c · b 띠를 비스듬히 지나요. 아직 아무 줄도 가로로 안 그었어요.
        let travel = path(CGPoint(x: 20, y: 280), CGPoint(x: 120, y: 150))
        #expect(MealStrokeJudge.pencilStart(path: travel, rows: [a, b, c]) == nil)
        // 이어서 a 줄 위를 가로로 ← : 선은 a 줄에서 시작해요 (b · c에서 시작하지 않음).
        let full = travel + line(120, 40, y: 150, steps: 40)
        let start = MealStrokeJudge.pencilStart(path: full, rows: [a, b, c])
        #expect(start != nil)
        #expect((start?.first?.y ?? 0) >= 132 && (start?.first?.y ?? 0) <= 172)
    }

    private func near(_ p: CGPoint?, _ q: CGPoint) -> Bool {
        guard let p else { return false }
        return abs(p.x - q.x) < 0.001 && abs(p.y - q.y) < 0.001
    }
}

// MARK: 연필 — 가로로 그은 줄만 (사용자 결정 B1 "가로로 그은 줄만", 2026-12-11)

extension MealStrokeJudgeTests {
    @Test("B1: 비스듬히(30° 넘게) 줄을 가로지르면 안 그어요")
    func diagonalPassIgnored() {
        // 45°: a 띠(y 132–172)를 x 32 → 72로 지나가요 — 글자 40%지만 가로가 아니라 0.
        let diagonal = [CGPoint(x: 32, y: 132), CGPoint(x: 72, y: 172)]
        #expect(MealStrokeJudge.coverage(of: diagonal, over: a) == 0)
        // 40°: 띠 40을 x 48로 → 글자 48%... 길게 늘여 100 넘게 덮어도 (40 / tan 40° ≈ 47.7) 기울기 때문에 0.
        let steep = [CGPoint(x: 0, y: 100), CGPoint(x: 160, y: 234)] // 약 40°
        #expect(MealStrokeJudge.coverage(of: steep, over: a) == 0)
        #expect(MealStrokeJudge.struckRows(stroke: steep, rows: [a, b, c]).isEmpty)
    }

    @Test("B1: 거의 가로(30° 이하)면 그어요")
    func horizontalPassCounted() {
        #expect(MealStrokeJudge.struckRows(stroke: line(32, 132, y: 152), rows: [a]) == [a.id])
        // 약 20° (띠 40을 x 110으로): 그어요.
        #expect(MealStrokeJudge.struckRows(stroke: [CGPoint(x: 27, y: 132), CGPoint(x: 137, y: 172)], rows: [a]) == [a.id])
        // 손 떨림(위아래 ±4)이 있어도 가로면 그어요.
        let wobble = (0...50).map { CGPoint(x: 32 + CGFloat($0) * 2, y: 152 + ($0 % 2 == 0 ? 4 : -4)) }
        #expect(MealStrokeJudge.struckRows(stroke: wobble, rows: [a]) == [a.id])
    }

    @Test("B1: 지그재그로 2–3줄을 가로로 그으면 모두 그어요")
    func zigzagRows() {
        let two = line(32, 132, y: 152) + line(132, 32, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: two, rows: [a, b, c]) == [a.id, b.id])
        let three = line(32, 132, y: 152) + line(132, 32, y: 196) + line(32, 92, y: 240)
        #expect(MealStrokeJudge.struckRows(stroke: three, rows: [a, b, c]) == [a.id, b.id, c.id])
        // 줄 사이를 비스듬히 내려가도(→ ↘ ←) 가로 부분이 있는 줄은 그어요.
        let slanted = line(32, 132, y: 152) + [CGPoint(x: 110, y: 196)] + line(110, 32, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: slanted, rows: [a, b, c]) == [a.id, b.id])
    }

    @Test("B1: 쉼 자리에서 노린 줄까지 가파르게 내려오며 지난 줄은 안 그어요")
    func steepTravelToTarget() {
        // 위(y 100)에서 c 줄(y 240)까지 가파르게 → c 줄을 가로로.
        let stroke = [CGPoint(x: 40, y: 100), CGPoint(x: 70, y: 240)] + line(70, 32, y: 240) + line(32, 92, y: 240)
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: [a, b, c]) == [c.id])
        #expect(MealStrokeJudge.coverage(of: stroke, over: a) == 0)
        #expect(MealStrokeJudge.coverage(of: stroke, over: b) == 0)
        // 아래(쉼 자리)에서 위 a 줄까지 비스듬히 올라와 a를 가로로: a만.
        let up = [CGPoint(x: 300, y: 700), CGPoint(x: 120, y: 152)] + line(120, 32, y: 152)
        #expect(MealStrokeJudge.struckRows(stroke: up, rows: [a, b, c]) == [a.id])
    }
}
