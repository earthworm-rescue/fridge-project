import Foundation
import Testing
@testable import Fridge

/// QA B1 (2026-12-11): 휴지통 뒤 내려가는 정보 바의 `다 썼어요!` · 휴지통은 지난 재료라 아무 일도 하지 않아요.
@Suite("Info bar stale-item guard")
struct InfoBarGuardTests {
    @Test("선택된 재료의 정보 바 버튼은 동작해요")
    func activeWhenSelected() {
        let id = UUID()
        #expect(SpaceSheetView.isInfoBarActive(for: id, selectedID: id))
    }

    @Test("삭제 · 닫기로 선택이 풀린 뒤(내려가는 중)에는 동작하지 않아요")
    func inactiveAfterDeselect() {
        #expect(!SpaceSheetView.isInfoBarActive(for: UUID(), selectedID: nil))
    }

    @Test("다른 재료로 바뀐 뒤 옛 정보 바는 동작하지 않아요")
    func inactiveForOtherItem() {
        #expect(!SpaceSheetView.isInfoBarActive(for: UUID(), selectedID: UUID()))
    }
}
