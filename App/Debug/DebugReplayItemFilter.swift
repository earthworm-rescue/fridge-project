#if DEBUG
import SwiftUI
import Observation

/// (Debug 전용, 임시 — 2026-12-08 사용자 결정 "빈 시트처럼 보이기") 첫 방문 다시 보기 동안 숨기는 재료.
/// 다시 보기를 누른 순간 있던 재료의 id를 메모리에만 적어 두고 시트 · 칸 상세 · "재료가 있나" 확인에서 빼요.
/// 그 뒤 넣은 재료(7번)는 새 id라 보여요. 재료를 지우지 않아요.
/// 첫 방문이 끝나면 (8번 뒤 시트를 닫을 때, 시트가 닫혀 있으면 바로) 걷어요. 앱을 다시 켜도 메모리라 사라져요.
@MainActor
@Observable
final class DebugReplayItemFilter {
    /// 숨기는 재료 id. `nil`이면 다시 보기 중이 아니에요.
    private(set) var hiddenIDs: Set<UUID>?

    var isActive: Bool { hiddenIDs != nil }

    func begin(hiding ids: some Sequence<UUID>) {
        hiddenIDs = Set(ids)
    }

    func end() {
        hiddenIDs = nil
    }

    /// 다시 보기 중이면 숨긴 재료를 뺀 목록.
    func visible(_ items: [OwnedItem]) -> [OwnedItem] {
        guard let hiddenIDs else { return items }
        return items.filter { !hiddenIDs.contains($0.id) }
    }
}

struct DebugReplayItemFilterKey: EnvironmentKey {
    static let defaultValue: DebugReplayItemFilter? = nil
}

extension EnvironmentValues {
    /// 다시 보기 중 숨길 재료 (`RootView`가 넣어요).
    var debugReplayItemFilter: DebugReplayItemFilter? {
        get { self[DebugReplayItemFilterKey.self] }
        set { self[DebugReplayItemFilterKey.self] = newValue }
    }
}
#endif
