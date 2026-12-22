import CoreGraphics
import Foundation
import DesignSystem

/// 연필 · 지우개 판정 (명세 10-10 · 11 · 12, 2단계). 화면과 떨어진 순수 계산이라 테스트로 확인해요.
/// 좌표는 모두 같은 공간(화면은 `.global`)이에요.
enum MealStrokeJudge {
    /// 판정에 쓰는 줄 하나: 요리 이름 글자가 차지하는 자리.
    /// 이름이 여러 줄로 바뀌면 글자 줄마다 하나씩 (같은 `id`, `line` 0, 1, …) — 줄마다 따로 판정해요 (사용자 결정 2026-12-22 "추천대로").
    struct RowFrame: Equatable {
        let id: UUID
        /// 이 글자 줄의 자리 (그 줄 글자 폭 × 줄 높이).
        let name: CGRect
        /// 이름 없는 빈 줄 (연필이 닿아도 "빈 곳"으로 봐요).
        var isBlank: Bool = false
        /// 몇 번째 글자 줄 (0부터).
        var line: Int = 0
        /// 이름 묶음(모든 줄) 왼쪽 위 — 지우개 자국 좌표의 기준. `nil`이면 이 줄 왼쪽 위.
        var origin: CGPoint? = nil

        /// 지우개 자국 좌표 기준 (이름 묶음 왼쪽 위).
        var nameOrigin: CGPoint { origin ?? name.origin }
    }

    /// 줄 판정 띠: 이름 글자(28) 위아래로 6씩 더 → 40. 공책 줄 간격(44)보다 좁아서 두 줄 사이 4pt는 어느 줄도 아니에요 (임시).
    static let bandOutset: CGFloat = 6

    /// 이 줄의 판정 띠 (세로만 넓혀요).
    static func band(of row: RowFrame) -> CGRect {
        row.name.insetBy(dx: 0, dy: -bandOutset)
    }

    // MARK: 연필 — 왼쪽 → 오른쪽으로 그은 줄만 (사용자 결정 2026-12-11, 실기기 c43b0b6)
    //
    // 줄 하나를 "그었다"고 보는 규칙 (연필 · 지우개 한 번 긋기 공통):
    // 1. 그 줄 판정 띠(글자 위아래 6) 안에서 연필 끝이 **오른쪽으로** 움직인 구간("오른쪽 구간")만 세요.
    //    왼쪽으로 3pt 넘게 되돌아가면 구간이 끊겨요 — 오른쪽 → 왼쪽 움직임은 아무것도 세지 않아요.
    // 2. 구간은 거의 가로여야 해요: 구간 안 세로 폭 ≤ tan 30° × 오른쪽으로 간 길이. 들어올 때의 비스듬한 앞부분은 잘라 내요.
    // 3. 그 줄에서 오른쪽 구간 하나가 20pt 이상(글자에 4pt 이상 걸침)이어야 긋기가 "시작"돼요 — 연필 선도 이때 나타나요.
    // 4. 다 그은 줄 = 3을 넘은 줄 중 오른쪽 구간들이 덮은 글자 폭이 절반 이상인 줄 (10-10).
    // 쉼 자리에서 줄로 끌어가는 길(대개 오른쪽 아래 → 왼쪽 위)은 왼쪽 움직임이라 선도 판정도 없어요.

    /// 이름 글자 폭의 이만큼 이상을 덮으면 그은 걸로 봐요 (사용자 결정 10-10: 절반 이상).
    static let pencilCoverage: CGFloat = 0.5
    /// 오른쪽 구간의 기울기 한도.
    static let maxStrokeAngle: Double = 30
    /// 긋기가 시작되는 오른쪽 구간 길이 (선이 나타나는 때).
    static let startRightward: CGFloat = 20
    /// 덮은 폭 · "짧게 그음"으로 세는 가장 짧은 오른쪽 구간 (손 떨림 거르기).
    static let minRightward: CGFloat = 4
    /// 이만큼까지 왼쪽으로 되돌아가는 건 손 떨림으로 보고 오른쪽 구간을 이어 가요.
    static let backtrackTolerance: CGFloat = 3

    /// 손을 뗀 선(이번 끌기에서 연필 끝이 지나간 길 전부)이 그은 줄들. 입력 순서대로.
    static func struckRows(stroke: [CGPoint], rows: [RowFrame]) -> [UUID] {
        var ids: [UUID] = []
        for row in rows where !ids.contains(row.id) && isStruck(stroke, row) { ids.append(row.id) }
        return ids
    }

    /// 규칙 3 · 4를 모두 넘은 줄.
    static func isStruck(_ stroke: [CGPoint], _ row: RowFrame) -> Bool {
        guard row.name.width > 0 else { return false }
        return hasStart(stroke, on: row) && coverage(of: stroke, over: row) >= pencilCoverage
    }

    /// 연필을 뗀 결과 (사용자 결정 2026-12-11 "경우마다 다르게").
    enum PencilResult: Equatable {
        /// 다 그은 줄들 — 다 만든 걸로.
        case struck([UUID])
        /// 요리 글자 위는 아니지만 어딘가(빈 줄 · 줄 오른쪽 · 줄 사이 · 줄 아래 빈 화면)를 오른쪽으로 거의 가로로 20pt 넘게 그었어요
        /// → "다 만든 음식에만 밑줄을 쫙쫙!"
        case missedEmpty
        /// 긋지 않았어요 — 연필을 들었다 놓기만 · 끌어가기만 · 오른쪽 → 왼쪽만 (어디서도 → 긋기 규칙 1 · 2 · 3을 못 넘음). 토스트 없음
        /// (사용자 결정 2026-12-12 "연필을 들었다 놓기만 하면 … 그 토스트 뜨는데 그건 안떴으면").
        case noStroke
        /// 요리 글자 위를 오른쪽으로 긋긴 했지만 어느 줄도 다 긋지 못했어요 → "조금 더 길게 쓱 그어 주세요!"
        case tooShort
    }

    static func judgePencil(stroke: [CGPoint], rows: [RowFrame]) -> PencilResult {
        let named = rows.filter { !$0.isBlank }
        let struck = struckRows(stroke: stroke, rows: named)
        if !struck.isEmpty { return .struck(struck) }
        if named.contains(where: { coverage(of: stroke, over: $0) > 0 }) { return .tooShort }
        return madeStroke(stroke) ? .missedEmpty : .noStroke
    }

    /// 화면 어디서든 줄 하나를 긋기 시작할 만한 → 움직임(규칙 1 · 2 · 3: 오른쪽으로 거의 가로 `startRightward` 이상)이 있었는지.
    /// 요리 글자 위였다면 연필 선이 나타났을 움직임이에요. 없으면 연필을 들었다 놓거나 끌어가기만 한 거예요.
    static func madeStroke(_ stroke: [CGPoint]) -> Bool {
        guard let first = stroke.first else { return false }
        let ys = stroke.map(\.y)
        let minY = ys.min() ?? first.y, maxY = ys.max() ?? first.y
        // 길 전체를 덮는 띠 하나 — 띠에서 끊기는 일 없이 길 전체에서 → 구간을 찾아요.
        let everywhere = CGRect(x: first.x, y: minY - 1, width: 0, height: maxY - minY + 2)
        return !rightwardSpans(stroke, in: everywhere, minLength: startRightward).isEmpty
    }

    /// 오른쪽 구간들이 그 줄 이름 글자 가로 범위를 덮은 비율 (0–1). 겹쳐 지나간 곳은 한 번만 세요.
    static func coverage(of stroke: [CGPoint], over row: RowFrame) -> CGFloat {
        let width = row.name.width
        guard width > 0 else { return 0 }
        let spans = rightwardSpans(stroke, in: band(of: row), minLength: minRightward).compactMap { onText($0, row) }
        return covered(spans) / width
    }

    /// 그 줄에서 긋기가 시작됐는지 (규칙 3).
    static func hasStart(_ stroke: [CGPoint], on row: RowFrame) -> Bool {
        rightwardSpans(stroke, in: band(of: row), minLength: startRightward).contains { span in
            onText(span, row).map { $0.upperBound - $0.lowerBound >= minRightward } ?? false
        }
    }

    /// 가로 범위를 이름 글자 범위로 잘라요. 안 겹치면 nil.
    static func onText(_ span: ClosedRange<CGFloat>, _ row: RowFrame) -> ClosedRange<CGFloat>? {
        let lower = max(span.lowerBound, row.name.minX), upper = min(span.upperBound, row.name.maxX)
        return lower <= upper ? lower...upper : nil
    }

    /// 연필 선이 나타나는 자리: 지금까지 연필 끝이 지나간 길 `path`(새 점마다 불러요)의 마지막 점이 요리 줄 띠 안에 있고,
    /// 그 점에서 끝나는 오른쪽 구간이 규칙 3을 넘으면 — 그 구간이 시작된 점부터 지금까지의 점들(그릴 점)을 돌려줘요.
    /// 그래서 선은 오른쪽으로 긋기 시작한 자리부터 보여요. 아직이면 nil.
    static func pencilStart(path: [CGPoint], rows: [RowFrame]) -> [CGPoint]? {
        guard let last = path.last else { return nil }
        for row in rows where !row.isBlank && row.name.width > 0 {
            let band = band(of: row)
            guard (band.minY...band.maxY).contains(last.y),
                  let pass = bandPoints(of: path, through: band).last,
                  let run = rightwardRuns(pass).last,
                  let s = validStart(run, end: run.endIndex - 1, minLength: startRightward),
                  let text = onText(run[s].point.x...run[run.endIndex - 1].point.x, row),
                  text.upperBound - text.lowerBound >= minRightward else { continue }
            let next = min(run[s].next, path.count)
            return [run[s].point] + path[next...]
        }
        return nil
    }

    /// 띠 안 점 하나. `next`: 이 점 다음에 오는 `path` 점 번호 (그릴 점을 만들 때 써요).
    struct TipPoint {
        let point: CGPoint
        let next: Int
    }

    /// 선이 띠 위아래 범위 안에 연달아 머문 구간들을 점 목록으로 (띠 경계에서 자른 점 포함).
    static func bandPoints(of path: [CGPoint], through band: CGRect) -> [[TipPoint]] {
        indexedPasses(of: path, through: band).map { pass in
            var points = [TipPoint(point: pass[0].segment.0, next: pass[0].index + 1)]
            for item in pass { points.append(TipPoint(point: item.segment.1, next: item.index + 2)) }
            return points
        }
    }

    /// 한 구간을 오른쪽 움직임 묶음으로 나눠요: 지금까지 가장 오른쪽보다 `backtrackTolerance` 넘게 왼쪽으로 가면 끊겨요.
    static func rightwardRuns(_ points: [TipPoint]) -> [ArraySlice<TipPoint>] {
        guard !points.isEmpty else { return [] }
        var runs: [ArraySlice<TipPoint>] = []
        var start = 0
        var maxX = points[0].point.x
        for i in points.indices.dropFirst() {
            let x = points[i].point.x
            if x < maxX - backtrackTolerance {
                runs.append(points[start..<i])
                start = i
                maxX = x
            } else {
                maxX = max(maxX, x)
            }
        }
        runs.append(points[start...])
        return runs
    }

    /// `end`에서 끝나는 오른쪽 구간 중 가장 앞에서 시작하는 것: 오른쪽으로 `minLength` 이상 + 거의 가로(규칙 2).
    /// 비스듬히 들어온 앞부분은 빼고 찾아요. 없으면 nil.
    static func validStart(_ run: ArraySlice<TipPoint>, end: Int, minLength: CGFloat) -> Int? {
        let slope = CGFloat(tan(maxStrokeAngle * .pi / 180))
        let endPoint = run[end].point
        var lo = endPoint.y, hi = endPoint.y
        var best: Int?
        var s = end
        while s > run.startIndex {
            s -= 1
            let p = run[s].point
            lo = min(lo, p.y); hi = max(hi, p.y)
            let dx = endPoint.x - p.x
            if dx >= minLength, hi - lo <= slope * dx { best = s }
        }
        return best
    }

    /// 띠 안 오른쪽 구간들의 가로 범위 (규칙 1 · 2, 길이 `minLength` 이상).
    static func rightwardSpans(_ stroke: [CGPoint], in band: CGRect, minLength: CGFloat) -> [ClosedRange<CGFloat>] {
        var spans: [ClosedRange<CGFloat>] = []
        for pass in bandPoints(of: stroke, through: band) {
            for run in rightwardRuns(pass) {
                var reach: CGFloat?
                var from: CGFloat?
                for e in run.indices {
                    guard let s = validStart(run, end: e, minLength: minLength) else { continue }
                    from = min(from ?? run[s].point.x, run[s].point.x)
                    reach = max(reach ?? run[e].point.x, run[e].point.x)
                }
                if let from, let reach, from <= reach { spans.append(from...reach) }
            }
        }
        return spans
    }

    /// 선이 띠 위아래 범위 안에 연달아 머문 구간들 (띠 안으로 잘라 낸 선분 묶음, 선분 번호와 함께). 띠를 벗어났다 다시 들어오면 새 구간.
    static func indexedPasses(of stroke: [CGPoint], through band: CGRect) -> [[(index: Int, segment: (CGPoint, CGPoint))]] {
        let segments: [(CGPoint, CGPoint)] = stroke.count == 1
            ? [(stroke[0], stroke[0])]
            : zip(stroke, stroke.dropFirst()).map { ($0, $1) }
        var result: [[(index: Int, segment: (CGPoint, CGPoint))]] = []
        var current: [(index: Int, segment: (CGPoint, CGPoint))] = []
        for (i, (a, b)) in segments.enumerated() {
            if let clipped = clip(a, b, toRowsOf: band) {
                current.append((i, clipped))
                // 이 선분이 띠를 빠져나갔으면 구간이 끝나요.
                if clipped.1 != b { result.append(current); current = [] }
            } else if !current.isEmpty {
                result.append(current); current = []
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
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
        /// 문지르는 자리 (사용자 결정 2026-12-11 "글자가 있는 영역만"): 이름 글자 가로 범위 그대로 · 세로는 판정 띠(글자 위아래 6).
        /// 글자 왼쪽 · 오른쪽 빈 공간에서 문지른 움직임은 세지 않아요 — 지우개가 띠 안에 있으면 가로 자리를 글자 범위로 눌러 담아서,
        /// 글자 너머까지 넘어가며 문질러도 글자 위를 지난 만큼만 세요. 띠를 위아래로 벗어나면 그 줄 셈은 처음부터.
        static func zone(of row: RowFrame) -> CGRect {
            MealStrokeJudge.band(of: row)
        }

        /// 문지르기로 세는 줄: 글자가 있는 줄만. 빈 줄(이름 없음)은 지우개로 안 지워져요 — ⌫로 지워요 (사용자 결정 2026-12-11).
        static func isRubbable(_ row: RowFrame) -> Bool {
            !row.isBlank && row.name.width > 0
        }

        private struct State {
            var lastX: CGFloat
            /// 셈을 시작할 때 줄 자리 (위 끝). 줄이 움직이면(위 줄이 지워져 올라옴) 셈을 처음부터 해요.
            var rowMinY: CGFloat
            var direction: CGFloat = 0
            var sweep: CGFloat = 0
            var reversals = 0
        }

        /// 셈은 글자 줄마다 따로 (여러 줄 이름).
        private struct Key: Hashable {
            let id: UUID
            let line: Int
        }

        private var states: [Key: State] = [:]
        private(set) var rubbed: [UUID] = []

        init() {}

        /// 지우개가 닿는 점이 `point`로 옮겨졌어요. 이번에 새로 문지름이 끝난 줄을 돌려줘요.
        /// 같은 줄을 한 끌기에 한 번만 알리는 규칙은 `EraserTracker`가 맡아요.
        mutating func move(to point: CGPoint, rows: [RowFrame]) -> [UUID] {
            var finished: [UUID] = []
            for row in rows where Self.isRubbable(row) && !rubbed.contains(row.id) {
                let key = Key(id: row.id, line: row.line)
                let zone = Self.zone(of: row)
                guard (zone.minY...zone.maxY).contains(point.y) else {
                    states[key] = nil
                    continue
                }
                // 글자 밖 가로 움직임은 0으로 (글자 범위로 눌러 담기).
                let x = min(max(point.x, zone.minX), zone.maxX)
                guard var state = states[key], abs(state.rowMinY - row.name.minY) < 1 else {
                    states[key] = State(lastX: x, rowMinY: row.name.minY)
                    continue
                }
                let dx = x - state.lastX
                state.lastX = x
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
                    states[key] = nil
                } else {
                    states[key] = state
                }
            }
            return finished
        }
    }

    /// 지우개 한 번 긋기 (사용자 결정 2026-12-11 "왼쪽에서 오른쪽으로 지우고/쓰는 동작"): 연필과 같은 규칙(오른쪽 구간 20pt로 시작,
    /// 글자 폭 절반 이상)을 넘은 줄을 지워요. 문지르기(`RubTracker`)와 함께 써요. 글자 없는 빈 줄은 안 지워요.
    struct PassTracker {
        private var path: [CGPoint] = []
        private(set) var erased: [UUID] = []

        init() {}

        /// 지우개가 닿는 점이 `point`로 옮겨졌어요. 이번에 새로 다 그은(지울) 줄을 돌려줘요.
        mutating func move(to point: CGPoint, rows: [RowFrame]) -> [UUID] {
            path.append(point)
            var finished: [UUID] = []
            for row in rows where RubTracker.isRubbable(row) && !erased.contains(row.id) {
                let band = MealStrokeJudge.band(of: row)
                // 지우개가 지금 있는 줄만 봐요 (지나간 줄은 그때 이미 봤어요).
                guard (band.minY...band.maxY).contains(point.y), MealStrokeJudge.isStruck(path, row) else { continue }
                erased.append(row.id)
                finished.append(row.id)
            }
            return finished
        }
    }

    /// 지우개 한 번 끌기 — 연속 지우기 (사용자 결정 2026-12-12, '한 번 끌기에 한 줄만'(2026-12-11)을 바꿈):
    /// 지우개를 떼지 않고 여러 줄을 지울 수 있어요. 줄마다 따로 판정해요 — 그 줄 글자 위를 좌우로 문지르거나(`RubTracker`)
    /// 왼쪽 → 오른쪽으로 한 번 그어(`PassTracker`) 넘은 줄만 지워요. 위아래로 스쳐 지나가기만 하면 어느 줄도 안 지워요
    /// (문지르기 셈은 띠를 벗어나면 처음부터, 한 번 긋기는 띠 안에서 거의 가로여야 해요).
    /// 같은 줄은 한 끌기에 한 번만 알려요. 지운 줄은 손을 뗄 때까지 자리를 지켜서(화면이 흐리게만 해요) 아랫줄이 지우개 밑으로 올라오지 않아요.
    struct EraserTracker {
        private var rub = RubTracker()
        private var pass = PassTracker()
        /// 이번 끌기에 지운 줄들 (판정 순서).
        private(set) var erased: [UUID] = []

        init() {}

        /// 지우개가 닿는 점이 `point`로 옮겨졌어요. 이번에 새로 지울 줄들을 돌려줘요 (줄마다 한 끌기에 한 번).
        mutating func move(to point: CGPoint, rows: [RowFrame]) -> [UUID] {
            let rubbed = rub.move(to: point, rows: rows)
            let passed = pass.move(to: point, rows: rows)
            var new: [UUID] = []
            for id in rubbed + passed where !erased.contains(id) && !new.contains(id) {
                new.append(id)
            }
            erased += new
            return new
        }
    }

    // MARK: 줄 누르기 (사용자 결정 2026-12-11 "빈 곳 넓히기")

    /// 적은 줄을 눌렀을 때 할 일.
    enum RowTap: Equatable {
        /// 그 줄을 고쳐 써요.
        case edit
        /// 키보드를 내려요(쓰던 줄 저장).
        case dismiss
    }

    /// 글자 · 태그 끝에서 이만큼까지는 글자 · 태그를 누른 걸로 봐요 (손가락 끝 여유, 임시).
    static let rowTapSlack: CGFloat = 8

    /// 줄 안 가로 자리 `x`(줄 왼쪽 끝 = 0)를 눌렀어요. `contentEnd`: 누른 글자 줄의 글자 · 태그 오른쪽 끝 (`contentEnd(atY:…)`).
    /// - 이름 없는 빈 줄(태그만 있는 줄 포함)은 어디를 눌러도 그 줄에 써요.
    /// - 글자 · 태그(+ 여유 8)를 누르면 그 줄을 고쳐 써요.
    /// - 그 오른쪽 남은 공간: 키보드가 올라와 있으면 내려요(12-11 결정 그대로, 사용자 "지금처럼 내리기").
    ///   키보드가 내려가 있으면 그 줄을 글자 끝에서 고쳐 써요 (사용자 결정 2026-12-13 "여백 눌렀을 때도 키보드 올라오게").
    ///   그은 줄이면 화면이 "다 만든 요리는 고칠 수 없어요" 토스트를 띄워요 (`.edit`과 같은 길).
    static func rowTap(x: CGFloat, contentEnd: CGFloat, isBlank: Bool, keyboardUp: Bool) -> RowTap {
        if isBlank { return .edit }
        if x <= contentEnd + rowTapSlack { return .edit }
        return keyboardUp ? .dismiss : .edit
    }

    /// 누른 높이 `y`(줄 위 끝 = 0)의 글자 줄에서 글자 · 태그 오른쪽 끝 (사용자 결정 2026-12-22 "추천대로": 여러 줄 이름은 글자 줄마다).
    /// `lines`: 글자 줄 자리, `tag`: 태그 자리 (둘 다 줄 왼쪽 위 = 0 기준). 누른 높이에서 가장 가까운 글자 줄(태그만 내려간 줄 포함)을 골라요.
    static func contentEnd(atY y: CGFloat, lines: [CGRect], tag: CGRect?) -> CGFloat {
        var slots = lines
        if let tag, !lines.contains(where: { $0.minY <= tag.midY && tag.midY <= $0.maxY }) {
            slots.append(CGRect(x: tag.minX, y: tag.midY - 0.5, width: 0, height: 1)) // 태그만 있는 줄
        }
        guard let slot = slots.min(by: { distance(y, $0) < distance(y, $1) }) else { return tag?.maxX ?? 0 }
        var end = slot.maxX
        if let tag, slot.minY <= tag.midY, tag.midY <= slot.maxY { end = max(end, tag.maxX) }
        return end
    }

    private static func distance(_ y: CGFloat, _ rect: CGRect) -> CGFloat {
        y < rect.minY ? rect.minY - y : (y > rect.maxY ? y - rect.maxY : 0)
    }
}
