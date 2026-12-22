import Testing
import CoreGraphics
import SwiftUI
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

    @Test("한 번에 여러 줄을 그으면 왼쪽 → 오른쪽으로 지나간 줄 모두 (사용자 결정 10-10 · 2026-12-11)")
    func multiRow() {
        // a를 → , 아래로 내려와 b를 ← : b는 오른쪽 → 왼쪽이라 안 세요.
        let stroke = line(32, 132, y: 152) + line(132, 32, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: [a, b, c]) == [a.id])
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

    @Test("연속 지우기: 한 끌기에 두 줄을 차례로 문지르면 두 줄 다 지워요 (사용자 결정 2026-12-12)")
    func rubTwoRowsErasesBoth() {
        var tracker = MealStrokeJudge.EraserTracker()
        let xs: [CGFloat] = [40, 60, 80, 60, 40, 60, 80]
        let first = xs.flatMap { tracker.move(to: CGPoint(x: $0, y: 152), rows: [a, b]) }
        let second = xs.flatMap { tracker.move(to: CGPoint(x: $0, y: 196), rows: [a, b]) }
        #expect(first == [a.id])
        #expect(second == [b.id])
        #expect(tracker.erased == [a.id, b.id])
    }

    @Test("줄마다 따로 판정: 한 줄을 문지른 뒤 위아래로 지나가기만 한 줄은 안 지워요")
    func verticalPassAfterRubErasesOnlyRubbed() {
        var tracker = MealStrokeJudge.EraserTracker()
        var hits: [UUID] = []
        for x: CGFloat in [40, 60, 80, 60, 40, 60, 80] {
            hits += tracker.move(to: CGPoint(x: x, y: 152), rows: [a, b, c])
        }
        #expect(hits == [a.id])
        // 지운 줄은 손을 뗄 때까지 자리를 지켜요 — 그대로 아래로 b · c를 지나 내려가요 (손 떨림 ±3 섞어서).
        for (i, y) in stride(from: CGFloat(152), through: 300, by: 4).enumerated() {
            hits += tracker.move(to: CGPoint(x: 80 + (i.isMultiple(of: 2) ? 3 : -3), y: y), rows: [a, b, c])
        }
        // 다시 위로 올라와요.
        for y in stride(from: CGFloat(300), through: 120, by: -6) {
            hits += tracker.move(to: CGPoint(x: 70, y: y), rows: [a, b, c])
        }
        #expect(hits == [a.id])
    }

    @Test("위아래로 스쳐 지나가기만 하면 (비스듬히 · 여러 번이어도) 어느 줄도 안 지워요")
    func verticalPassErasesNothing() {
        var tracker = MealStrokeJudge.EraserTracker()
        var hits: [UUID] = []
        // 위 → 아래, 아래 → 위, 비스듬히 (60° 넘게 기울어 가로 긋기가 아님).
        hits += straight(CGPoint(x: 60, y: 110), CGPoint(x: 60, y: 300)).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        hits += straight(CGPoint(x: 60, y: 300), CGPoint(x: 100, y: 110)).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        hits += straight(CGPoint(x: 100, y: 110), CGPoint(x: 50, y: 300)).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        #expect(hits.isEmpty)
        #expect(tracker.erased.isEmpty)
    }

    @Test("손을 떼고 새로 끌면 다시 지워요")
    func newDragErasesAgain() {
        var first = MealStrokeJudge.EraserTracker()
        let xs: [CGFloat] = [40, 60, 80, 60, 40, 60, 80]
        #expect(xs.flatMap { first.move(to: CGPoint(x: $0, y: 152), rows: [a, b]) } == [a.id])
        var second = MealStrokeJudge.EraserTracker()
        let bUp = Row(id: b.id, name: a.name)
        #expect(xs.flatMap { second.move(to: CGPoint(x: $0, y: 152), rows: [bUp]) } == [b.id])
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

    @Test("글자 · 태그(+8)를 누르면 고쳐 쓰기, 오른쪽 빈 공간은 키보드가 있으면 내리기 · 없으면 고쳐 쓰기")
    func rowTapRegions() {
        // 이름 100, 태그 70 → 글자 · 태그 끝 = 100 + 8 + 70 = 178, 여유 8 → 186.
        func tap(_ x: CGFloat, tag: CGFloat? = 70, blank: Bool = false, keyboard: Bool) -> MealStrokeJudge.RowTap {
            let name = CGRect(x: 0, y: 0, width: blank ? 0 : 100, height: 28)
            let tagRect = tag.map { CGRect(x: name.maxX + 8, y: 2, width: $0, height: 24) }
            let end = MealStrokeJudge.contentEnd(atY: 14, lines: [name], tag: tagRect)
            return MealStrokeJudge.rowTap(x: x, contentEnd: end, isBlank: blank, keyboardUp: keyboard)
        }
        #expect(tap(10, keyboard: true) == .edit)       // 글자
        #expect(tap(150, keyboard: true) == .edit)      // 태그
        #expect(tap(186, keyboard: true) == .edit)      // 여유 끝
        #expect(tap(187, keyboard: true) == .dismiss)   // 오른쪽 빈 공간 + 키보드
        #expect(tap(300, keyboard: false) == .edit)     // 오른쪽 빈 공간, 키보드 없음 → 글자 끝에서 쓰기 (2026-12-13)
        #expect(tap(187, keyboard: false) == .edit)
        #expect(tap(120, tag: nil, keyboard: false) == .edit)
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
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 54, y: 196), rows: [a, blank]) == .missedEmpty)
        // 20pt가 안 되는 → 는 긋기가 아니에요 (선이 나타나는 기준과 같아요) — 토스트 없음.
        #expect(MealStrokeJudge.judgePencil(stroke: line(32, 50, y: 196), rows: [a, blank]) == .noStroke)
    }

    @Test("연필을 들었다 놓기만 하면 토스트 없음 (사용자 결정 2026-12-12)")
    func pencilPickUpAndRelease() {
        // 누르고 바로 놓음 (움직임 없음 · 점 하나 · 점 없음).
        #expect(MealStrokeJudge.judgePencil(stroke: [], rows: [a, b, c]) == .noStroke)
        #expect(MealStrokeJudge.judgePencil(stroke: [CGPoint(x: 330, y: 700)], rows: [a, b, c]) == .noStroke)
        #expect(MealStrokeJudge.judgePencil(stroke: [CGPoint(x: 330, y: 700), CGPoint(x: 331, y: 699)], rows: [a, b, c]) == .noStroke)
        // 쉼 자리에서 들어 왼쪽 위로 옮겼다가 놓음 (빈 장 · 줄이 있는 장 모두).
        let lift = path(CGPoint(x: 330, y: 700), CGPoint(x: 200, y: 450))
        #expect(MealStrokeJudge.judgePencil(stroke: lift, rows: []) == .noStroke)
        #expect(MealStrokeJudge.judgePencil(stroke: lift, rows: [a, b, c]) == .noStroke)
        // 들어서 이리저리 옮기다(위 · 아래 · 가파르게 오른쪽 아래로 되돌림) 놓음.
        let wander = lift + path(CGPoint(x: 200, y: 450), CGPoint(x: 190, y: 300)) + path(CGPoint(x: 190, y: 300), CGPoint(x: 230, y: 600))
        #expect(MealStrokeJudge.judgePencil(stroke: wander, rows: [a, b, c]) == .noStroke)
        // 기기 녹화처럼 왼쪽 위로 끌어가며 다른 줄을 완만하게(← 약 15°) 지나도 긋기가 아니에요.
        let travel = path(CGPoint(x: 330, y: 400), CGPoint(x: 140, y: 205))
            + path(CGPoint(x: 140, y: 205), CGPoint(x: 80, y: 190))
            + path(CGPoint(x: 80, y: 190), CGPoint(x: 20, y: 150))
        #expect(MealStrokeJudge.judgePencil(stroke: travel, rows: [a, b, c]) == .noStroke)
        // 들었다가 빈 곳에 → 로 그으면 그때는 '빈 곳' 안내.
        #expect(MealStrokeJudge.judgePencil(stroke: lift + path(CGPoint(x: 200, y: 450), CGPoint(x: 260, y: 452)), rows: [a, b, c]) == .missedEmpty)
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

    /// 앱처럼 새 점마다 불러서 선이 처음 시작되는 때 (몇 번째 점까지 왔을 때 · 그릴 점).
    private func firstStart(_ path: [CGPoint], rows: [Row]) -> (at: Int, points: [CGPoint])? {
        for n in path.indices {
            if let points = MealStrokeJudge.pencilStart(path: Array(path[...n]), rows: rows) { return (n, points) }
        }
        return nil
    }

    @Test("왼쪽 → 오른쪽으로 20pt 그으면 선이 나타나고, 긋기를 시작한 점부터 그려요")
    func pencilStartPoint() {
        // 글자 왼쪽(x 0)에서 오른쪽으로 — 글자에 4pt 걸치고 20pt를 넘는 x 36에서 시작, 선은 x 0부터.
        let stroke = line(0, 100, y: 152, steps: 50)
        let start = firstStart(stroke, rows: [a])
        #expect(start?.points.first == CGPoint(x: 0, y: 152))
        #expect(stroke[start?.at ?? 0].x == 36)
        // 글자 위에서 시작: 20pt 가야 나타나요 (18pt는 아직).
        #expect(firstStart(line(60, 78, y: 150, steps: 9), rows: [a]) == nil)
        #expect(firstStart(line(60, 80, y: 150, steps: 10), rows: [a])?.points.first == CGPoint(x: 60, y: 150))
    }

    @Test("오른쪽 → 왼쪽으로는 아무리 길게 가로로 그어도 선이 안 나타나요")
    func pencilLeftwardNeverStarts() {
        #expect(firstStart(line(200, 0, y: 152, steps: 100), rows: [a, b, c]) == nil)
        // 판정도 없어요 — 왼쪽으로만 움직였으면 긋지 않은 것(들었다 놓기)과 같아요: 토스트 없음 (2026-12-12).
        #expect(MealStrokeJudge.judgePencil(stroke: line(200, 0, y: 152, steps: 100), rows: [a, b, c]) == .noStroke)
        // 손 떨림(왼쪽으로 가며 오른쪽으로 2pt씩 되돌기)도 오른쪽 긋기가 아니에요.
        var jitter: [CGPoint] = []
        for i in 0..<40 { jitter += [CGPoint(x: 140 - CGFloat(i) * 4, y: 150), CGPoint(x: 142 - CGFloat(i) * 4, y: 151)] }
        #expect(firstStart(jitter, rows: [a]) == nil)
    }

    @Test("기기 녹화 재현: 쉼 자리에서 왼쪽 위로 끌어가며 다른 줄을 완만하게(약 15°) 지나도 선이 없고, 노린 줄에서 → 하면 그때부터")
    func pencilRecordingTravel() {
        // 녹화 1.3–1.9초: 연필 끝이 b 줄 띠를 오른쪽 → 왼쪽으로 약 15° 지나 a 줄 왼쪽 끝까지. 2.2–2.8초: a 줄을 → .
        let travel = path(CGPoint(x: 330, y: 400), CGPoint(x: 140, y: 205))
            + path(CGPoint(x: 140, y: 205), CGPoint(x: 80, y: 190))
            + path(CGPoint(x: 80, y: 190), CGPoint(x: 20, y: 150))
        #expect(firstStart(travel, rows: [a, b, c]) == nil)
        let full = travel + path(CGPoint(x: 20, y: 150), CGPoint(x: 130, y: 154))
        let start = firstStart(full, rows: [a, b, c])
        #expect(start != nil)
        #expect((start?.at ?? 0) > travel.count)
        #expect(abs((start?.points.first?.x ?? 0) - 20) <= 4)
        #expect(MealStrokeJudge.judgePencil(stroke: full, rows: [a, b, c]) == .struck([a.id]))
    }

    @Test("목록으로 들어오거나 줄 오른쪽 빈 곳을 지나는 길은 선이 아니에요")
    func pencilEnteringListNotDrawn() {
        // 아래에서 위로 비스듬히 오른쪽으로 올라오며 줄을 가로질러요 (약 55°).
        #expect(firstStart(path(CGPoint(x: 20, y: 400), CGPoint(x: 200, y: 140)), rows: [a, b, c]) == nil)
        // 줄 오른쪽 빈 곳에서 → (글자 x 32–132 밖).
        #expect(firstStart(line(150, 300, y: 152, steps: 50), rows: [a]) == nil)
    }

    @Test("B1: 다른 줄로 가며 비스듬히 가로지른 줄은 선이 시작되지 않고, 노린 줄에서 → 하면 거기서 시작")
    func pencilDiagonalPassNoStart() {
        // (20, 280) → (120, 150): 약 52° — c · b 띠를 비스듬히 지나요.
        let travel = path(CGPoint(x: 20, y: 280), CGPoint(x: 120, y: 150))
        #expect(firstStart(travel, rows: [a, b, c]) == nil)
        // a 줄 위를 ← 로 돌아가도 아직 없음, 이어서 → 하면 a 줄에서 시작해요.
        let back = travel + line(120, 40, y: 150, steps: 40)
        #expect(firstStart(back, rows: [a, b, c]) == nil)
        let start = firstStart(back + line(40, 120, y: 150, steps: 40), rows: [a, b, c])
        #expect(start?.points.first == CGPoint(x: 40, y: 150))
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

    @Test("지그재그: 줄마다 왼쪽 → 오른쪽으로 그으면 모두, ← 로 돌아가는 길은 세지 않아요")
    func zigzagRows() {
        let two = line(32, 132, y: 152) + path(CGPoint(x: 132, y: 152), CGPoint(x: 32, y: 196)) + line(32, 132, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: two, rows: [a, b, c]) == [a.id, b.id])
        let three = two + path(CGPoint(x: 132, y: 196), CGPoint(x: 32, y: 240)) + line(32, 92, y: 240)
        #expect(MealStrokeJudge.struckRows(stroke: three, rows: [a, b, c]) == [a.id, b.id, c.id])
        // Z 모양(a → , b ← ): b는 ← 만이라 안 그어요.
        let z = line(32, 132, y: 152) + path(CGPoint(x: 132, y: 152), CGPoint(x: 132, y: 196)) + line(132, 32, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: z, rows: [a, b, c]) == [a.id])
    }

    @Test("한 줄 위에서 ← → 로 오가면 → 로 덮은 만큼만 세요")
    func backAndForthOnRow() {
        let stroke = line(132, 32, y: 152) + line(32, 72, y: 152)
        #expect(MealStrokeJudge.coverage(of: stroke, over: a) == 0.4)
        #expect(MealStrokeJudge.judgePencil(stroke: stroke, rows: [a]) == .tooShort)
    }

    @Test("B1: 쉼 자리에서 노린 줄까지 가파르게 내려오며 지난 줄은 안 그어요")
    func steepTravelToTarget() {
        // 위(y 100)에서 c 줄(y 240)까지 가파르게 → c 줄을 가로로.
        let stroke = [CGPoint(x: 40, y: 100), CGPoint(x: 70, y: 240)] + line(70, 32, y: 240) + line(32, 92, y: 240)
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: [a, b, c]) == [c.id])
        #expect(MealStrokeJudge.coverage(of: stroke, over: a) == 0)
        #expect(MealStrokeJudge.coverage(of: stroke, over: b) == 0)
        // 아래(쉼 자리)에서 위 a 줄까지 비스듬히 올라와 a를 가로로: a만.
        let up = [CGPoint(x: 300, y: 700), CGPoint(x: 120, y: 152)] + line(120, 32, y: 152) + line(32, 132, y: 152)
        #expect(MealStrokeJudge.struckRows(stroke: up, rows: [a, b, c]) == [a.id])
    }
}

// MARK: 지우개 — 왼쪽 → 오른쪽 한 번 긋기 (사용자 결정 2026-12-11)

extension MealStrokeJudgeTests {
    private func pass(_ tracker: inout MealStrokeJudge.PassTracker, _ points: [CGPoint], rows: [Row]) -> [UUID] {
        points.flatMap { tracker.move(to: $0, rows: rows) }
    }

    private func straight(_ from: CGPoint, _ to: CGPoint) -> [CGPoint] {
        let steps = max(1, Int(hypot(to.x - from.x, to.y - from.y) / 2))
        return (0...steps).map { i in
            let t = CGFloat(i) / CGFloat(steps)
            return CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
        }
    }

    @Test("지우개를 → 로 한 번, 글자 폭 절반 이상 지나가면 지워요")
    func eraserPassErases() {
        var tracker = MealStrokeJudge.PassTracker()
        #expect(pass(&tracker, line(20, 90, y: 152, steps: 35), rows: [a, b]) == [a.id])
        #expect(tracker.erased == [a.id])
    }

    @Test("지우개 ← 한 번 · 절반 안 되는 → · 빈 줄 · 끌어가는 길은 안 지워요")
    func eraserPassIgnored() {
        var left = MealStrokeJudge.PassTracker()
        #expect(pass(&left, line(140, 20, y: 152, steps: 60), rows: [a]).isEmpty)
        var short = MealStrokeJudge.PassTracker()
        #expect(pass(&short, line(32, 70, y: 152, steps: 19), rows: [a]).isEmpty)
        let blank = Row(id: UUID(), name: CGRect(x: 32, y: 270, width: 100, height: 28), isBlank: true)
        var empty = MealStrokeJudge.PassTracker()
        #expect(pass(&empty, line(20, 140, y: 284, steps: 60), rows: [blank]).isEmpty)
        var travel = MealStrokeJudge.PassTracker()
        #expect(pass(&travel, straight(CGPoint(x: 330, y: 400), CGPoint(x: 20, y: 150)), rows: [a, b, c]).isEmpty)
    }

    @Test("연속 지우기: → 로 한 줄 지운 뒤 같은 줄을 더 문질러도 다시 안 알리고, 아랫줄을 → 로 그으면 그 줄도 지워요")
    func eraserPassThenNextRow() {
        var tracker = MealStrokeJudge.EraserTracker()
        var hits = line(20, 90, y: 152, steps: 35).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        #expect(hits == [a.id])
        // 같은 줄에서 계속 → 와 좌우 문지르기 (지운 줄은 손을 뗄 때까지 그 자리에 있어요).
        hits += line(90, 200, y: 152, steps: 55).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        hits += [60, 100, 60, 100, 60, 100].flatMap { tracker.move(to: CGPoint(x: $0, y: 152), rows: [a, b, c]) }
        #expect(hits == [a.id])
        // 아래 줄로 내려가 → 로 그어요.
        hits += ([CGPoint(x: 20, y: 196)] + line(20, 100, y: 196, steps: 40)).flatMap { tracker.move(to: $0, rows: [a, b, c]) }
        #expect(hits == [a.id, b.id])
    }

    @Test("지우개 아래위로 문지르기(쓱싹)는 그대로 지워요")
    func eraserUpDownRubStillWorks() {
        // 손으로 아래위로 문지르면 지우개 닿는 점이 비스듬히 오가요 (x 50 ↔ 70, 띠 안 y 136 ↔ 168).
        var tracker = MealStrokeJudge.RubTracker()
        var points: [CGPoint] = []
        for _ in 0..<3 { points += [CGPoint(x: 50, y: 136), CGPoint(x: 60, y: 152), CGPoint(x: 70, y: 168), CGPoint(x: 60, y: 152)] }
        let rubbed = points.flatMap { tracker.move(to: $0, rows: [a, b]) }
        #expect(rubbed == [a.id])
        // 같은 움직임은 한 번 긋기로는 안 세요 (가로가 아니에요).
        var passTracker = MealStrokeJudge.PassTracker()
        #expect(pass(&passTracker, points, rows: [a, b]).isEmpty)
    }
}

// MARK: 연필 · 지우개 제자리로 돌아가기 (QA 2026-12-11: 돌아가는 중에도 잡을 수 있게 프레임마다 그려요)

extension MealStrokeJudgeTests {
    @Test("돌아가는 곡선: 처음엔 그대로, 0.4초쯤 거의 제자리, 끝에선 0")
    func returnCurve() {
        typealias Layer = MealStationeryLayer<EmptyView>
        #expect(abs(Layer.returnRemaining(at: 0) - 1) < 0.0001)
        #expect(abs(Layer.returnRemaining(at: 0.4)) < 0.05)
        #expect(abs(Layer.returnRemaining(at: Layer.returnDuration)) < 0.005)
    }
}

// MARK: 여러 줄 이름 — 글자 줄마다 따로 판정 (사용자 결정 2026-12-22 "추천대로")

extension MealStrokeJudgeTests {
    /// 두 줄 이름: 첫 줄 x 32 폭 270 (y 138), 둘째 줄 폭 48 (다음 공책 줄 y 182). 같은 요리 id.
    var wrapped: [Row] {
        let id = UUID()
        let origin = CGPoint(x: 32, y: 138)
        return [Row(id: id, name: CGRect(x: 32, y: 138, width: 270, height: 28), line: 0, origin: origin),
                Row(id: id, name: CGRect(x: 32, y: 182, width: 48, height: 28), line: 1, origin: origin)]
    }

    @Test("짧은 마지막 줄만 그 줄 글자 폭 절반 넘게 그어도 그어져요")
    func lastLineAloneStrikes() {
        let rows = wrapped
        // 둘째 줄 32–80 중 32–60 (58%) — 두 줄을 감싼 네모(폭 270) 기준이면 10%라 못 그었어요.
        #expect(MealStrokeJudge.struckRows(stroke: line(20, 60, y: 196), rows: rows) == [rows[0].id])
        #expect(MealStrokeJudge.judgePencil(stroke: line(20, 60, y: 196), rows: rows) == .struck([rows[0].id]))
        // 둘째 줄 오른쪽 빈 곳(글자 없음)을 그으면 그 줄 글자는 안 덮어요.
        #expect(MealStrokeJudge.judgePencil(stroke: line(120, 300, y: 196), rows: rows) == .missedEmpty)
    }

    @Test("두 줄을 다 그어도 요리 하나로 한 번만")
    func bothLinesOnce() {
        let rows = wrapped
        let stroke = line(20, 310, y: 152) + line(20, 90, y: 196)
        #expect(MealStrokeJudge.struckRows(stroke: stroke, rows: rows) == [rows[0].id])
    }

    @Test("지우개 문지르기도 줄마다 — 둘째 줄만 문질러도 지워져요")
    func rubSecondLine() {
        let rows = wrapped
        var tracker = MealStrokeJudge.EraserTracker()
        var erased: [UUID] = []
        for x in [36, 60, 76, 60, 36, 60, 76] as [CGFloat] {
            erased += tracker.move(to: CGPoint(x: x, y: 196), rows: rows)
        }
        #expect(erased == [rows[0].id])
    }

    @Test("줄 누르기: 둘째 줄 짧은 글자 · 태그 오른쪽 빈 곳은 글자가 아니에요")
    func rowTapWrapped() {
        // 줄 기준 좌표: 첫 줄 (0,0,270,28), 둘째 줄 (0,44,48,28), 태그 48+8 = 56 · 폭 58, y 46.
        let lines = [CGRect(x: 0, y: 0, width: 270, height: 28), CGRect(x: 0, y: 44, width: 48, height: 28)]
        let tag = CGRect(x: 56, y: 46, width: 58, height: 24)
        #expect(MealStrokeJudge.contentEnd(atY: 14, lines: lines, tag: tag) == 270)
        #expect(MealStrokeJudge.contentEnd(atY: 58, lines: lines, tag: tag) == 114)
        #expect(MealStrokeJudge.contentEnd(atY: 36, lines: lines, tag: tag) == 270) // 줄 사이 — 가까운 첫 줄
        let end = MealStrokeJudge.contentEnd(atY: 58, lines: lines, tag: tag)
        #expect(MealStrokeJudge.rowTap(x: 200, contentEnd: end, isBlank: false, keyboardUp: true) == .dismiss)
        #expect(MealStrokeJudge.rowTap(x: 100, contentEnd: end, isBlank: false, keyboardUp: true) == .edit)
        // 태그가 다음 줄로 내려간 경우: 태그만 있는 줄.
        let dropped = CGRect(x: 0, y: 90, width: 58, height: 24)
        #expect(MealStrokeJudge.contentEnd(atY: 100, lines: lines, tag: dropped) == 58)
        #expect(MealStrokeJudge.contentEnd(atY: 58, lines: lines, tag: dropped) == 48)
    }
}
