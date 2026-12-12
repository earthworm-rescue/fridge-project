import CoreGraphics
import Foundation
import Observation

/// 지우개 자국 (사용자 결정 2026-12-12): 지우개가 글자에 닿는 순간부터 문지른 자리가 지워져 보여요.
/// 줄마다 지우개가 지나간 길을 **줄 id**로 모아요 (좌표는 그 줄 이름 글자 왼쪽 위 = 0 기준).
/// 보이는 것만 바꿔요 — 줄 데이터는 그대로고, 지우기 판정(`MealStrokeJudge.EraserTracker`)도 그대로예요.
/// 화면과 떨어진 순수 계산이라 테스트로 확인해요.
struct MealEraseMarks {
    /// 지우개가 지우는 폭 (임시 — 사용자가 기기에서 맞춰요).
    static let eraseWidth: CGFloat = 22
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
    /// 이번 끌기에서 판정이 끝나 지우는 줄. 있으면 손을 뗄 때까지 자국을 더 모으지 않아요.
    private(set) var judged: UUID?

    init() {}

    /// 지우개가 닿는 점 `point`(화면 좌표)가 닿는 줄들 — 이름 글자 자리를 지우개 폭 절반만큼 넓혀서 봐요.
    /// 빈 줄은 글자가 없어서 빼요.
    static func touches(_ point: CGPoint, _ row: MealStrokeJudge.RowFrame) -> Bool {
        guard MealStrokeJudge.RubTracker.isRubbable(row) else { return false }
        return row.name.insetBy(dx: -eraseWidth / 2, dy: -eraseWidth / 2).contains(point)
    }

    /// 지우개가 `point`(화면 좌표)로 움직였어요. 자국이 바뀐 줄 id를 돌려줘요 (그 줄만 다시 그려요).
    @discardableResult
    mutating func add(_ point: CGPoint, rows: [MealStrokeJudge.RowFrame]) -> Set<UUID> {
        guard judged == nil else { return [] }
        var changed: Set<UUID> = []
        for row in rows {
            let touching = Self.touches(point, row)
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
            let local = CGPoint(x: point.x - row.name.minX, y: point.y - row.name.minY)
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

    /// 판정이 끝나 `id` 줄을 지워요: 그 줄 자국은 흐려질 때까지 두고, 다른 줄 자국은 되돌려요.
    /// 되돌리기 시작한 줄 id를 돌려줘요.
    @discardableResult
    mutating func judge(_ id: UUID) -> Set<UUID> {
        judged = id
        return restoreAll(except: id)
    }

    /// 손을 뗐어요: 판정이 안 된 자국은 모두 되돌려요 (strength 0으로). 되돌리기 시작한 줄 id와 그 끌기 번호를 돌려줘요.
    /// 되돌리기가 끝나면 `finishRestore(drag:)`로 지워요. 다음 끌기는 새 번호예요.
    mutating func end() -> (restoring: Set<UUID>, drag: Int) {
        let ended = drag
        let restoring = restoreAll(except: judged)
        drag += 1
        judged = nil
        return (restoring, ended)
    }

    /// 되돌리기가 끝났어요: 그 끌기에서 되돌린 자국을 치워요 (그 사이 새로 문지른 자국은 그대로). 치운 줄 id.
    @discardableResult
    mutating func finishRestore(drag ended: Int) -> Set<UUID> {
        let done = marks.filter { $0.value.drag == ended && $0.value.strength == 0 }.map(\.key)
        for id in done { marks[id] = nil }
        return Set(done)
    }

    /// 줄이 지워졌어요 (지우개 · VoiceOver "삭제"): 그 줄 자국을 치워요 — 아랫줄이 올라와도 자국이 남지 않게.
    /// 판정 잠금(`judged`)은 그대로 둬요 — 같은 끌기에선 손을 뗄 때(`end()`)까지 다른 줄에 자국을 더 모으지 않아요.
    mutating func remove(_ id: UUID) {
        marks[id] = nil
    }

    /// 실행취소: 줄 데이터만 되돌아오니 자국은 모두 치워요. 치운 줄 id.
    @discardableResult
    mutating func removeAll() -> Set<UUID> {
        let ids = Set(marks.keys)
        marks = [:]
        return ids
    }

    private mutating func restoreAll(except kept: UUID?) -> Set<UUID> {
        var ids: Set<UUID> = []
        for (id, mark) in marks where id != kept && mark.strength > 0 {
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

    /// 판정 없이 손을 뗐을 때 / 판정이 끝났을 때의 되돌리기 뒤 치우기.
    func end() -> Int {
        var ended = 0
        update { model in
            let result = model.end()
            ended = result.drag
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

    /// 실행취소: 자국 · 흐림을 모두 치워요 (되돌아온 줄이 깨끗하게 보이게).
    func removeAll() {
        model.removeAll()
        for slot in slots.values {
            slot.mark = nil
            slot.fading = false
        }
    }
}
