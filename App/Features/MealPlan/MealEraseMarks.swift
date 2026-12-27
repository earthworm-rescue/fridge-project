import CoreGraphics
import Foundation
import Observation

/// 지우개 자국 (사용자 결정 2026-12-12): 지우개가 글자에 닿는 순간부터 문지른 자리가 지워져 보여요.
/// 줄마다 지우개가 지나간 길을 **줄 id**로 모아요 (좌표는 그 줄 이름 글자 왼쪽 위 = 0 기준).
/// 보이는 것만 바꿔요 — 줄 데이터는 그대로고, 지우기 판정(`MealStrokeJudge.EraserTracker`)도 그대로예요.
/// 자국은 지우개가 **그 줄 판정 띠 안**에 있을 때만 그 줄에 모여요 — 윗줄 · 아랫줄로 번지지 않아요 (사용자 결정 2026-12-12 "범위 더 줄여").
/// 연속 지우기 (사용자 결정 2026-12-12): 한 번 끌기에 여러 줄을 지울 수 있어요. 판정된 줄마다 자국을 두고, 판정 안 된 줄은
/// 지우개가 그 줄 띠를 벗어나면 자국을 되돌려요 (위아래로 스쳐 지나가기만 한 줄은 자국이 남지 않게).
/// 화면과 떨어진 순수 계산이라 테스트로 확인해요.
struct MealEraseMarks {
    /// 지우개가 지우는 폭 (임시 2026-12-12 — 22 → 16, 사용자가 기기에서 맞춰요). 자국이 모이는 자리는 판정 띠(글자 위아래 6)로
    /// 잘라서, 폭과 상관없이 자국이 줄 밖(윗줄 · 아랫줄)으로 번지지 않아요.
    static let eraseWidth: CGFloat = 16
    /// 점 줄이기: 앞 점에서 이만큼 안 움직였으면 점을 더하지 않아요 (끄는 동안 다시 그리는 양 줄이기).
    static let minStep: CGFloat = 2
    /// 판정이 끝난 줄의 남은 글자가 흐려지는 시간.
    static let fadeDuration: Double = 0.15
    /// 판정 없이 손을 뗐을 때 지운 자국이 되돌아오는 시간.
    static let restoreDuration: Double = 0.2

    /// 한 줄의 자국.
    struct Mark: Equatable {
        /// 지나간 길들 (줄 안 좌표). 줄 근처를 벗어났다 다시 들어오면 새 길이에요.
        var strokes: [[CGPoint]] = []
        /// 1 = 다 지움, 0 = 되돌아옴 (되돌리는 0.2초 동안 1 → 0).
        var strength: Double = 1
        /// 이 자국을 만든 끌기 번호.
        var drag: Int
        /// 마지막 점이 줄 근처였는지 (아니면 다음 점은 새 길).
        var touching = false
    }

    private(set) var marks: [UUID: Mark] = [:]
    /// 지금 끌기 번호 (손을 뗄 때마다 하나씩).
    private(set) var drag = 0
    /// 이번 끌기에서 판정이 끝나 지우는 줄들 (판정된 순서). 그 줄에는 손을 뗄 때까지 자국을 더 모으지 않고 지운 모습 그대로 둬요.
    /// 다른 줄은 계속 자국을 모아요 (연속 지우기).
    private(set) var judged: [UUID] = []

    init() {}

    /// 지우개가 닿는 점 `point`(화면 좌표)가 이 줄에 자국을 남기는지 — 가로는 이름 글자 자리를 지우개 폭 절반만큼 넓히고,
    /// 세로는 그 줄 판정 띠(글자 위아래 `MealStrokeJudge.bandOutset`)만 봐요. 띠끼리는 4pt 떨어져 있어서 한 점은 많아야 한 줄에만 닿아요.
    /// 빈 줄은 글자가 없어서 빼요.
    static func touches(_ point: CGPoint, _ row: MealStrokeJudge.RowFrame) -> Bool {
        touchArea(of: row).contains(point)
    }

    /// 자국이 모이는 자리 (화면 좌표). 빈 줄은 빈 네모.
    static func touchArea(of row: MealStrokeJudge.RowFrame) -> CGRect {
        guard MealStrokeJudge.RubTracker.isRubbable(row) else { return .null }
        return row.name.insetBy(dx: -eraseWidth / 2, dy: -MealStrokeJudge.bandOutset)
    }

    /// 지우개가 `point`(화면 좌표)로 움직였어요. 자국이 바뀐 줄 id를 돌려줘요 (그 줄만 다시 그려요).
    @discardableResult
    mutating func add(_ point: CGPoint, rows: [MealStrokeJudge.RowFrame]) -> Set<UUID> {
        var changed: Set<UUID> = []
        // 여러 줄 이름은 글자 줄마다 `RowFrame`이 있어요 — 요리 하나로 묶어 어느 줄이든 닿으면 닿은 걸로 봐요.
        var seen: Set<UUID> = []
        for row in rows where !judged.contains(row.id) && seen.insert(row.id).inserted {
            let touching = rows.contains { $0.id == row.id && Self.touches(point, $0) }
            var mark = marks[row.id]
            // 되돌아가는 중인 지난 끌기 자국은 새로 시작해요.
            if let old = mark, old.drag != drag || old.strength < 1 {
                guard touching else { continue }
                mark = nil
            }
            guard touching else {
                if mark?.touching == true { marks[row.id]?.touching = false }
                continue
            }
            var current = mark ?? Mark(drag: drag)
            let local = CGPoint(x: point.x - row.nameOrigin.x, y: point.y - row.nameOrigin.y)
            if current.touching, let last = current.strokes.last?.last {
                guard hypot(local.x - last.x, local.y - last.y) >= Self.minStep else { continue }
                current.strokes[current.strokes.count - 1].append(local)
            } else {
                current.strokes.append([local])
                current.touching = true
            }
            marks[row.id] = current
            changed.insert(row.id)
        }
        return changed
    }

    /// 지우개가 `point`로 옮겨졌어요: 판정 안 된 줄 중 이번 끌기 자국이 있는데 지우개가 그 줄 띠를 벗어난 줄은 자국을 되돌려요
    /// (strength 0, 되돌리는 애니메이션은 화면이). 그 줄 문지르기 셈도 띠를 벗어나면 처음부터라서 자국도 같이 없애요.
    /// 위아래로 스쳐 지나가기만 한 줄은 그래서 지우개가 지나가면 바로 제 모습으로 돌아와요. 되돌리기 시작한 줄 id.
    @discardableResult
    mutating func leave(_ point: CGPoint, rows: [MealStrokeJudge.RowFrame]) -> Set<UUID> {
        var ids: Set<UUID> = []
        for (id, mark) in marks where !judged.contains(id) && mark.drag == drag && mark.strength > 0 {
            if rows.contains(where: { $0.id == id && Self.touches(point, $0) }) { continue }
            marks[id]?.strength = 0
            marks[id]?.touching = false
            ids.insert(id)
        }
        return ids
    }

    /// 판정이 끝나 `id` 줄을 지워요: 그 줄 자국은 흐려질 때까지 두고 더 모으지 않아요. 다른 줄은 그대로예요 (연속 지우기).
    @discardableResult
    mutating func judge(_ id: UUID) -> Set<UUID> {
        if !judged.contains(id) { judged.append(id) }
        return []
    }

    /// 손을 뗐어요: 판정이 안 된 자국은 모두 되돌려요 (strength 0으로). 되돌리기 시작한 줄 id, 그 끌기 번호,
    /// 이번 끌기에 판정된 줄들(판정 순서 — 화면이 이 줄들을 한 번에 지우고 토스트 하나를 띄워요)을 돌려줘요.
    /// 되돌리기가 끝나면 `finishRestore(drag:)`로 지워요. 다음 끌기는 새 번호예요.
    mutating func end() -> (restoring: Set<UUID>, drag: Int, judged: [UUID]) {
        let ended = drag
        let erased = judged
        let restoring = restoreAll(except: Set(erased))
        drag += 1
        judged = []
        return (restoring, ended, erased)
    }

    /// 되돌리기가 끝났어요: 그 끌기에서 되돌린 자국을 치워요 (그 사이 새로 문지른 자국은 그대로). 치운 줄 id.
    @discardableResult
    mutating func finishRestore(drag ended: Int) -> Set<UUID> {
        let done = marks.filter { $0.value.drag == ended && $0.value.strength == 0 }.map(\.key)
        for id in done { marks[id] = nil }
        return Set(done)
    }

    /// 줄이 지워졌어요 (지우개 · VoiceOver "삭제"): 그 줄 자국을 치워요 — 아랫줄이 올라와도 자국이 남지 않게.
    mutating func remove(_ id: UUID) {
        marks[id] = nil
    }

    /// 실행취소: 줄 데이터만 되돌아오니 자국은 모두 치워요 — 지금 끌기에서 판정된 줄(아직 안 지운 줄)의 자국은 빼고. 치운 줄 id.
    @discardableResult
    mutating func removeAll() -> Set<UUID> {
        let ids = Set(marks.keys).subtracting(judged)
        for id in ids { marks[id] = nil }
        return ids
    }

    private mutating func restoreAll(except kept: Set<UUID>) -> Set<UUID> {
        var ids: Set<UUID> = []
        for (id, mark) in marks where !kept.contains(id) && mark.strength > 0 {
            marks[id]?.strength = 0
            marks[id]?.touching = false
            ids.insert(id)
        }
        return ids
    }
}

/// 줄 하나가 보는 자국 칸 — 그 줄만 다시 그려지게 줄마다 따로 관찰해요.
@Observable
final class MealEraseSlot {
    var mark: MealEraseMarks.Mark?
    /// 판정이 끝나 남은 글자를 흐리는 중.
    var fading = false
}

/// 화면이 쥐는 자국 상자: 순수 계산(`MealEraseMarks`)의 결과를 바뀐 줄의 칸에만 옮겨요.
/// 상자 자체는 관찰하지 않아요 (바뀔 때 공책 전체를 다시 그리지 않게).
final class MealEraseBoard {
    private(set) var model = MealEraseMarks()
    private var slots: [UUID: MealEraseSlot] = [:]

    func slot(_ id: UUID) -> MealEraseSlot {
        if let slot = slots[id] { return slot }
        let slot = MealEraseSlot()
        slot.mark = model.marks[id]
        slots[id] = slot
        return slot
    }

    func update(_ change: (inout MealEraseMarks) -> Set<UUID>) {
        let ids = change(&model)
        for id in ids { slots[id]?.mark = model.marks[id] }
    }

    /// 손을 뗐어요: 판정 안 된 자국을 되돌려요. 끌기 번호(되돌리기 뒤 치우기용)와 이번 끌기에 판정된 줄들(판정 순서).
    func end() -> (drag: Int, judged: [UUID]) {
        var ended = (drag: 0, judged: [UUID]())
        update { model in
            let result = model.end()
            ended = (result.drag, result.judged)
            return result.restoring
        }
        return ended
    }

    /// 줄이 지워졌어요: 자국을 셈에서 빼요 (아랫줄이 올라와도 자국이 남지 않게).
    /// 칸의 모습(지운 자국 · 흐림)은 그대로 둬요 — 줄이 사라지는 0.2초 동안 글자가 다시 보이지 않게.
    /// 같은 id가 실행취소로 돌아오면 `removeAll()`이 칸을 깨끗하게 해요.
    func remove(_ id: UUID) {
        model.remove(id)
    }

    /// 긋기 선만 지운 줄: 줄은 남으니 자국 · 흐림을 바로 치워요.
    func clear(_ id: UUID) {
        model.remove(id)
        slots[id]?.mark = nil
        slots[id]?.fading = false
    }

    /// 실행취소: 자국 · 흐림을 모두 치워요 (되돌아온 줄이 깨끗하게 보이게). 지금 끌기에서 판정된 줄(손을 떼면 지울 줄)은 그대로.
    func removeAll() {
        model.removeAll()
        let kept = Set(model.judged)
        for (id, slot) in slots where !kept.contains(id) {
            slot.mark = nil
            slot.fading = false
        }
    }
}
