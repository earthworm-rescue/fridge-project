import CoreGraphics
import Foundation

/// 연필 · 지우개 판정 (명세 10-10 · 11 · 12, 2단계). 화면과 떨어진 순수 계산이라 테스트로 확인해요.
/// 좌표는 모두 같은 공간(화면은 `.global`)이에요.
enum MealStrokeJudge {
    /// 판정에 쓰는 줄 하나: 요리 이름 글자가 차지하는 자리.
    struct RowFrame: Equatable {
        let id: UUID
        let name: CGRect
    }

    /// 줄 판정 띠: 이름 글자(28) 위아래로 6씩 더 → 40. 공책 줄 간격(44)보다 좁아서 두 줄 사이 4pt는 어느 줄도 아니에요 (임시).
    static let bandOutset: CGFloat = 6

    /// 이 줄의 판정 띠 (세로만 넓혀요).
    static func band(of row: RowFrame) -> CGRect {
        row.name.insetBy(dx: 0, dy: -bandOutset)
    }

    // MARK: 연필

    /// 이름 글자 폭의 이만큼 이상을 가로로 지나가면 그은 걸로 봐요 (사용자 결정 10-10: 절반 이상).
    static let pencilCoverage: CGFloat = 0.5

    /// 손을 뗀 연필 선(연필 끝이 지나간 점들)이 그은 줄들. 지나간 줄은 모두 (사용자 결정 10-10). 입력 순서대로.
    static func struckRows(stroke: [CGPoint], rows: [RowFrame]) -> [UUID] {
        rows.filter { coverage(of: stroke, over: $0) >= pencilCoverage }.map(\.id)
    }

    /// 선이 그 줄 띠 안에서 이름 글자 가로 범위를 덮은 비율 (0–1). 겹쳐 지나간 곳은 한 번만 세요.
    static func coverage(of stroke: [CGPoint], over row: RowFrame) -> CGFloat {
        let band = band(of: row)
        let width = row.name.width
        guard width > 0 else { return 0 }
        var spans: [ClosedRange<CGFloat>] = []
        let segments: [(CGPoint, CGPoint)] = stroke.count == 1
            ? [(stroke[0], stroke[0])]
            : zip(stroke, stroke.dropFirst()).map { ($0, $1) }
        for (a, b) in segments {
            guard let clipped = clip(a, b, toRowsOf: band) else { continue }
            let lower = max(min(clipped.0.x, clipped.1.x), row.name.minX)
            let upper = min(max(clipped.0.x, clipped.1.x), row.name.maxX)
            if lower <= upper { spans.append(lower...upper) }
        }
        return covered(spans) / width
    }

    /// 선분에서 띠의 위아래(minY…maxY) 안에 드는 부분.
    static func clip(_ a: CGPoint, _ b: CGPoint, toRowsOf band: CGRect) -> (CGPoint, CGPoint)? {
        let dy = b.y - a.y
        if abs(dy) < .ulpOfOne {
            return (band.minY...band.maxY).contains(a.y) ? (a, b) : nil
        }
        var t0 = (band.minY - a.y) / dy
        var t1 = (band.maxY - a.y) / dy
        if t0 > t1 { swap(&t0, &t1) }
        let start = max(0, t0), end = min(1, t1)
        guard start <= end else { return nil }
        func point(_ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + dy * t) }
        return (point(start), point(end))
    }

    /// 겹치는 구간을 합친 길이.
    static func covered(_ spans: [ClosedRange<CGFloat>]) -> CGFloat {
        let sorted = spans.sorted { $0.lowerBound < $1.lowerBound }
        var total: CGFloat = 0
        var current: ClosedRange<CGFloat>?
        for span in sorted {
            if let open = current, span.lowerBound <= open.upperBound {
                current = open.lowerBound...max(open.upperBound, span.upperBound)
            } else {
                if let open = current { total += open.upperBound - open.lowerBound }
                current = span
            }
        }
        if let open = current { total += open.upperBound - open.lowerBound }
        return total
    }

    // MARK: 지우개

    /// 지우개 문지르기 판정 (사용자 결정 11 · 12: 놓기만으로는 안 되고 좌우로 문질러야 해요).
    /// 지우개가 한 줄의 띠 안에서 가로 방향을 `reversalsNeeded`번 바꾸면(예: → ← →) 그 줄을 문지른 거예요.
    /// 한 방향으로 `minSweep` 이상 움직여야 한 번으로 셉니다 (손 떨림은 안 세요). 띠를 벗어나면 그 줄 셈은 처음부터.
    /// 한 번 끌기 동안 같은 줄은 한 번만 알려요 (선을 지운 줄을 계속 문질러도 바로 지워지지 않게).
    struct RubTracker {
        static let minSweep: CGFloat = 8
        static let reversalsNeeded = 2
        /// 문지르는 자리: 이름 글자 왼쪽 24 · 오른쪽 48까지 넓혀요 — 짧은 이름도 글자 너머로 쓱쓱 문지를 수 있게 (임시).
        static let leadingOutset: CGFloat = 24
        static let trailingOutset: CGFloat = 48

        static func zone(of row: RowFrame) -> CGRect {
            let band = MealStrokeJudge.band(of: row)
            return CGRect(x: band.minX - leadingOutset, y: band.minY,
                          width: band.width + leadingOutset + trailingOutset, height: band.height)
        }

        private struct State {
            var lastX: CGFloat
            var direction: CGFloat = 0
            var sweep: CGFloat = 0
            var reversals = 0
        }

        private var states: [UUID: State] = [:]
        private(set) var rubbed: [UUID] = []

        init() {}

        /// 지우개가 닿는 점이 `point`로 옮겨졌어요. 이번에 새로 문지름이 끝난 줄을 돌려줘요.
        mutating func move(to point: CGPoint, rows: [RowFrame]) -> [UUID] {
            var finished: [UUID] = []
            for row in rows where !rubbed.contains(row.id) {
                guard Self.zone(of: row).contains(point) else {
                    states[row.id] = nil
                    continue
                }
                guard var state = states[row.id] else {
                    states[row.id] = State(lastX: point.x)
                    continue
                }
                let dx = point.x - state.lastX
                state.lastX = point.x
                if dx != 0 {
                    let direction: CGFloat = dx > 0 ? 1 : -1
                    if direction == state.direction || state.direction == 0 {
                        state.direction = direction
                        state.sweep += abs(dx)
                    } else if state.sweep >= Self.minSweep {
                        state.reversals += 1
                        state.direction = direction
                        state.sweep = abs(dx)
                    } else {
                        // 짧은 떨림: 방향만 바꾸고 다시 재요.
                        state.direction = direction
                        state.sweep = abs(dx)
                    }
                }
                // 마지막 쓸기도 `minSweep` 이상이어야 끝나요 (→ ← → 의 세 번째 쓸기).
                if state.reversals >= Self.reversalsNeeded, state.sweep >= Self.minSweep {
                    rubbed.append(row.id)
                    finished.append(row.id)
                    states[row.id] = nil
                } else {
                    states[row.id] = state
                }
            }
            return finished
        }
    }
}
