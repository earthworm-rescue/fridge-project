import CoreGraphics
import Foundation
import DesignSystem

/// 연필 · 지우개 판정 (명세 10-10 · 11 · 12, 2단계). 화면과 떨어진 순수 계산이라 테스트로 확인해요.
/// 좌표는 모두 같은 공간(화면은 `.global`)이에요.
enum MealStrokeJudge {
    /// 판정에 쓰는 줄 하나: 요리 이름 글자가 차지하는 자리.
    struct RowFrame: Equatable {
        let id: UUID
        let name: CGRect
        /// 이름 없는 빈 줄 (연필이 닿아도 "빈 곳"으로 봐요).
        var isBlank: Bool = false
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

    /// 연필을 뗀 결과 (사용자 결정 2026-12-11 "경우마다 다르게").
    enum PencilResult: Equatable {
        /// 절반 이상 지나간 줄들 — 다 만든 걸로.
        case struck([UUID])
        /// 요리 글자에 닿지 않았어요 (빈 줄 · 줄 오른쪽 · 줄 아래 빈 화면) → "다 만든 음식에만 밑줄을 쫙쫙!"
        case missedEmpty
        /// 요리 글자에 닿았지만 어느 줄도 절반이 안 돼요 → "조금 더 길게 쓱 그어 주세요!"
        case tooShort
    }

    static func judgePencil(stroke: [CGPoint], rows: [RowFrame]) -> PencilResult {
        let named = rows.filter { !$0.isBlank }
        let struck = struckRows(stroke: stroke, rows: named)
        if !struck.isEmpty { return .struck(struck) }
        return named.contains { coverage(of: stroke, over: $0) > 0 } ? .tooShort : .missedEmpty
    }

    /// 선분 a→b가 `rect` 안에 처음 들어오는 비율 t (0–1, Liang–Barsky). 안 들어오면 nil.
    static func firstEntry(_ a: CGPoint, _ b: CGPoint, into rect: CGRect) -> CGFloat? {
        var t0: CGFloat = 0, t1: CGFloat = 1
        let d = CGPoint(x: b.x - a.x, y: b.y - a.y)
        let checks: [(CGFloat, CGFloat)] = [(-d.x, a.x - rect.minX), (d.x, rect.maxX - a.x),
                                            (-d.y, a.y - rect.minY), (d.y, rect.maxY - a.y)]
        for (p, q) in checks {
            if abs(p) < .ulpOfOne {
                if q < 0 { return nil }
            } else {
                let r = q / p
                if p < 0 { t0 = max(t0, r) } else { t1 = min(t1, r) }
                if t0 > t1 { return nil }
            }
        }
        return t0
    }

    /// 선이 그 줄 띠 안에서 이름 글자 가로 범위를 덮은 비율 (0–1). 겹쳐 지나간 곳은 한 번만 세요.
    /// 띠 안을 **거의 가로로** 지나간 구간(`isHorizontal`)만 세요 (사용자 결정 B1 "가로로 그은 줄만"):
    /// 다른 줄로 가는 길에 비스듬히 · 가파르게 띠를 가로지른 구간은 0이에요.
    static func coverage(of stroke: [CGPoint], over row: RowFrame) -> CGFloat {
        let band = band(of: row)
        let width = row.name.width
        guard width > 0 else { return 0 }
        var spans: [ClosedRange<CGFloat>] = []
        for pass in passes(of: stroke, through: band) where isHorizontal(pass) {
            for (a, b) in pass {
                let lower = max(min(a.x, b.x), row.name.minX)
                let upper = min(max(a.x, b.x), row.name.maxX)
                if lower <= upper { spans.append(lower...upper) }
            }
        }
        return covered(spans) / width
    }

    // MARK: 연필 — 가로로 그은 구간만 (사용자 결정 B1, 2026-12-11)

    /// 띠 안 움직임이 이 기울기(30°) 이하일 때만 그은 걸로 봐요.
    static let maxStrokeAngle: Double = 30
    /// 선을 그리기 시작하려면 글자 위 띠 안에서 가로로 이만큼은 움직여야 해요 (비스듬히 들어오는 첫 몇 점 거르기, 임시).
    static let startHorizontalTravel: CGFloat = 12

    /// 선이 띠 위아래 범위 안에 연달아 머문 구간들 (띠 안으로 잘라 낸 선분 묶음). 띠를 벗어났다 다시 들어오면 새 구간.
    static func passes(of stroke: [CGPoint], through band: CGRect) -> [[(CGPoint, CGPoint)]] {
        indexedPasses(of: stroke, through: band).map { $0.map(\.segment) }
    }

    /// `passes`와 같고, 선분마다 `stroke`에서 몇 번째 선분(i → i+1)인지 함께.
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

    /// 한 구간이 거의 가로인지: 구간 안 세로 폭(가장 위 ~ 가장 아래) ≤ tan 30° × 가로로 움직인 길이 합.
    /// 가로로 왔다 갔다 해도 가로 길이는 모두 세고, 손 떨림 정도의 세로 흔들림은 괜찮아요.
    static func isHorizontal(_ pass: [(CGPoint, CGPoint)]) -> Bool {
        let travel = horizontalTravel(pass)
        guard travel > 0 else { return false }
        return verticalExtent(pass) <= CGFloat(tan(maxStrokeAngle * .pi / 180)) * travel
    }

    static func horizontalTravel(_ pass: [(CGPoint, CGPoint)]) -> CGFloat {
        pass.reduce(0) { $0 + abs($1.1.x - $1.0.x) }
    }

    static func verticalExtent(_ pass: [(CGPoint, CGPoint)]) -> CGFloat {
        let ys = pass.flatMap { [$0.0.y, $0.1.y] }
        guard let lo = ys.min(), let hi = ys.max() else { return 0 }
        return hi - lo
    }

    /// 연필 선이 시작되는 자리 (사용자 결정 B1): 지금까지 연필 끝이 지나간 길 `path`에서, 요리 줄 띠 안 글자 위를 거의 가로로
    /// `startHorizontalTravel` 이상 움직인 구간이 생기면, 그 구간이 글자 띠에 들어온 점부터 지금까지의 점들(그릴 점)을 돌려줘요.
    /// 쉼 자리에서 노린 줄까지 가파르게 · 비스듬히 지나간 줄 띠에서는 시작하지 않아요. 아직 없으면 nil.
    static func pencilStart(path: [CGPoint], rows: [RowFrame]) -> [CGPoint]? {
        var best: (order: Int, points: [CGPoint])?
        for row in rows where !row.isBlank && row.name.width > 0 {
            let band = band(of: row)
            for pass in indexedPasses(of: path, through: band) {
                let onText = pass.compactMap { item in clipX(item.segment, to: band).map { (item.index, $0) } }
                guard let first = onText.first,
                      horizontalTravel(onText.map(\.1)) >= startHorizontalTravel,
                      isHorizontal(pass.map(\.segment)) else { continue }
                let points = [first.1.0] + path[(first.0 + 1)...]
                if best == nil || first.0 < best!.order { best = (first.0, points) }
                break
            }
        }
        return best?.points
    }

    /// 선분을 띠(글자 가로 범위 × 띠 높이)로 자른 부분.
    static func clipX(_ segment: (CGPoint, CGPoint), to band: CGRect) -> (CGPoint, CGPoint)? {
        let (a, b) = segment
        guard let t0 = firstEntry(a, b, into: band) else { return nil }
        let t1 = 1 - (firstEntry(b, a, into: band) ?? 0)
        func point(_ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        return (point(t0), point(t1))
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

        private var states: [UUID: State] = [:]
        private var lastPoint: CGPoint?
        private var holdY: CGFloat?
        private(set) var rubbed: [UUID] = []

        init() {}

        /// 줄을 지운 뒤 지우개가 위아래로 이만큼 움직이기 전엔 아무 줄도 세지 않아요 (공책 줄 간격 44의 절반, 임시).
        static let holdDistance: CGFloat = 22

        /// 줄이 지워져 목록이 바뀌었어요. 셈을 모두 처음부터 하고, 지우개가 그 높이를 벗어날 때까지 쉬어요 —
        /// 지운 줄 아래 줄이 지우개 밑으로 올라와도 계속 문지르는 손길로 같이 지워지지 않게
        /// (기기 확인: 한 줄을 문질렀는데 아래 줄까지 두 줄이 지워졌어요).
        mutating func rowsChanged() {
            states.removeAll()
            holdY = lastPoint?.y
        }

        /// 지우개가 닿는 점이 `point`로 옮겨졌어요. 이번에 새로 문지름이 끝난 줄을 돌려줘요.
        mutating func move(to point: CGPoint, rows: [RowFrame]) -> [UUID] {
            lastPoint = point
            if let hold = holdY {
                guard abs(point.y - hold) >= Self.holdDistance else { return [] }
                holdY = nil
            }
            var finished: [UUID] = []
            for row in rows where Self.isRubbable(row) && !rubbed.contains(row.id) {
                let zone = Self.zone(of: row)
                guard (zone.minY...zone.maxY).contains(point.y) else {
                    states[row.id] = nil
                    continue
                }
                // 글자 밖 가로 움직임은 0으로 (글자 범위로 눌러 담기).
                let x = min(max(point.x, zone.minX), zone.maxX)
                guard var state = states[row.id], abs(state.rowMinY - row.name.minY) < 1 else {
                    states[row.id] = State(lastX: x, rowMinY: row.name.minY)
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
                    states[row.id] = nil
                } else {
                    states[row.id] = state
                }
            }
            return finished
        }
    }

    // MARK: 줄 누르기 (사용자 결정 2026-12-11 "빈 곳 넓히기")

    /// 적은 줄을 눌렀을 때 할 일.
    enum RowTap: Equatable {
        /// 그 줄을 고쳐 써요.
        case edit
        /// 키보드를 내려요(쓰던 줄 저장).
        case dismiss
        /// 아무 일 없음.
        case none
    }

    /// 글자 · 태그 끝에서 이만큼까지는 글자 · 태그를 누른 걸로 봐요 (손가락 끝 여유, 임시).
    static let rowTapSlack: CGFloat = 8

    /// 줄 안 가로 자리 `x`(줄 왼쪽 끝 = 0)를 눌렀어요.
    /// - 이름 없는 빈 줄(태그만 있는 줄 포함)은 어디를 눌러도 그 줄에 써요.
    /// - 글자 · 태그(+ 여유 8)를 누르면 그 줄을 고쳐 써요.
    /// - 그 오른쪽 남은 공간: 키보드가 올라와 있으면 내리고, 내려가 있으면 아무 일 없음 (연필 긋기와 덜 겹치게).
    static func rowTap(x: CGFloat, nameWidth: CGFloat, tagWidth: CGFloat?, isBlank: Bool, keyboardUp: Bool) -> RowTap {
        if isBlank { return .edit }
        let contentEnd = nameWidth + (tagWidth.map { MealRowLayout.tagGap + $0 } ?? 0)
        if x <= contentEnd + rowTapSlack { return .edit }
        return keyboardUp ? .dismiss : .none
    }
}

/// `MealRow` 안 이름과 태그 사이 (Figma 8).
enum MealRowLayout {
    static let tagGap: CGFloat = DSSpacing.s2
}
