import Foundation

/// 장보기 `정리` 시트의 상태 (순수 값 — 명세 `docs/features/shopping.md` 4-6, 결정 2026-12-28).
/// 칸은 고를 때마다 바로 저장하고(화면이), 여기서는 무엇을 골랐고 어디까지 왔는지만 들고 있어요.
struct TidySheetState: Equatable {
    /// 산 재료 한 줄.
    struct Row: Equatable, Identifiable {
        let id: UUID
        var name: String
        /// 분류 글자 (냉장 · 냉동 · 실온 · 양념).
        var category: String?
        /// 칸이 없어 골라야 하는 재료.
        var needsCompartment: Bool
    }

    /// 칸 고르기 — 누른 재료가 1번, 그다음은 아래로, 끝나면 맨 위에 남은 재료로. 전체 수는 시작할 때 그대로예요.
    struct Step: Equatable {
        let queue: [UUID]
        fileprivate(set) var index = 0

        var current: UUID { queue[index] }
        var pageText: String { "\(index + 1)/\(queue.count)" }
    }

    /// 처음 모습 (QA 실행 인자 — 보통은 비어 있어요).
    struct Initial: Equatable {
        /// 위에서부터 고른 채로 열 재료 수.
        var selectedCount = 0
        /// 칸 고르기로 바로 열 재료 (칸 없는 재료 중 몇 번째, 0부터).
        var stepIndex: Int?
    }

    private(set) var rows: [Row]
    private(set) var selected: Set<UUID> = []
    private(set) var step: Step?
    /// 칸 고르기에서 목록으로 돌아왔을 때 보여 줄 줄.
    private(set) var returnTo: UUID?

    init(rows: [Row], initial: Initial = .init()) {
        self.rows = rows
        selected = Set(ready.prefix(initial.selectedCount).map(\.id))
        if let index = initial.stepIndex, missing.indices.contains(index) { startStep(at: missing[index].id) }
    }

    var ready: [Row] { rows.filter { !$0.needsCompartment } }
    var missing: [Row] { rows.filter(\.needsCompartment) }
    /// `n개 정리하기`가 넣을 줄 (보이는 순서).
    var selectedIDs: [UUID] { ready.map(\.id).filter(selected.contains) }
    /// `모두 정리하기`를 쓸 수 있는지 — 칸 없는 재료가 없을 때.
    var canTidyAll: Bool { missing.isEmpty && !rows.isEmpty }
    /// 지금 칸을 고르는 재료.
    var stepRow: Row? { step.flatMap { step in rows.first { $0.id == step.current } } }

    mutating func toggle(_ id: UUID) {
        guard step == nil, ready.contains(where: { $0.id == id }) else { return }
        selected.formSymmetricDifference([id])
    }

    mutating func startStep(at id: UUID) {
        let ids = missing.map(\.id)
        guard step == nil, let start = ids.firstIndex(of: id) else { return }
        step = Step(queue: Array(ids[start...] + ids[..<start]))
    }

    /// 뒤로 — 그때까지 고른 칸은 그대로예요.
    mutating func back() {
        returnTo = step?.current
        step = nil
    }

    /// 칸을 정했어요: 위쪽 목록으로 올라가 체크되고, 다음 재료로 (마지막이면 목록으로).
    mutating func assigned(_ id: UUID, category: String) {
        guard step?.current == id, let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].category = category
        rows[index].needsCompartment = false
        selected.insert(id)
        advance()
    }

    /// 시트가 떠 있는 동안 장보기가 바뀌었어요 (다른 기기에서 체크를 풀거나 · 지우거나 · 이름이나 칸을 바꿈).
    mutating func sync(_ new: [Row]) {
        guard rows != new else { return }
        rows = new
        selected.formIntersection(ready.map(\.id))
        if step != nil, stepRow?.needsCompartment != true { advance() }
    }

    /// 아직 칸이 없는 다음 재료로. 없으면 목록으로.
    private mutating func advance() {
        guard var next = step else { return }
        let left = Set(missing.map(\.id))
        if let index = next.queue.indices.first(where: { $0 > next.index && left.contains(next.queue[$0]) }) {
            next.index = index
            step = next
        } else {
            back()
        }
    }
}
