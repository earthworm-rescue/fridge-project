import CoreGraphics
import Testing
@testable import Fridge

@Suite("Space sheet swipe ↔ tab sync")
struct SpacePageSyncTests {
    @Test("페이지 순서는 냉장 → 냉동 → 실온 → 양념")
    func pageOrder() {
        #expect(SpaceKey.allCases == [.fridge, .freezer, .pantry, .seasoning])
    }

    @Test("처음에는 탭과 페이지가 같은 공간", arguments: SpaceKey.allCases)
    func startsInSync(space: SpaceKey) {
        let sync = SpacePageSync(space: space)
        #expect(sync.space == space)
        #expect(sync.page == space)
        #expect(sync.tabTarget == nil)
    }

    @Test("손으로 넘기는 중(멈추기 전)에는 밑줄이 그대로, 멈추면 옮겨 가요")
    func swipeMovesTabOnSettle() {
        var sync = SpacePageSync(space: .fridge)
        sync.page = .freezer
        // iOS 18: 멈출 때만 부르므로 이 시점에는 아직 냉장
        #expect(sync.space == .fridge)
        let changed = sync.settle(final: true)
        #expect(changed)
        #expect(sync.space == .freezer)
    }

    @Test("반쯤 끌다 놓아 제자리로 돌아오면 탭이 바뀌지 않아요")
    func swipeCancelled() {
        var sync = SpacePageSync(space: .pantry)
        sync.page = .seasoning
        sync.page = .pantry
        let changed = sync.settle(final: true)
        #expect(!changed)
        #expect(sync.space == .pantry)
    }

    @Test("탭을 누르면 밑줄이 바로 옮겨 가고, 넘어가는 중 지나가는 페이지는 무시해요")
    func tabTapIgnoresIntermediatePages() {
        var sync = SpacePageSync(space: .fridge)
        sync.selectTab(.seasoning)
        #expect(sync.space == .seasoning)
        #expect(sync.tabTarget == .seasoning)
        sync.page = .seasoning // 부르는 쪽이 애니메이션으로 바꿔요
        // iOS 17: 지나가는 페이지마다 불려도 탭이 흔들리지 않아요
        for passing in [SpaceKey.freezer, .pantry] {
            sync.page = passing
            let changed = sync.settle(final: false)
            #expect(!changed)
            #expect(sync.space == .seasoning)
        }
        sync.page = .seasoning
        let arrived = sync.settle(final: false)
        #expect(!arrived)
        #expect(sync.tabTarget == nil)
        #expect(sync.space == .seasoning)
    }

    @Test("탭으로 넘어가는 중 손으로 잡아 다른 페이지에 놓으면 놓인 페이지를 따라요")
    func interruptedTabScroll() {
        var sync = SpacePageSync(space: .fridge)
        sync.selectTab(.seasoning)
        sync.page = .freezer
        let changed = sync.settle(final: true)
        #expect(changed)
        #expect(sync.space == .freezer)
        #expect(sync.tabTarget == nil)
    }

    @Test("지금 탭을 다시 누르면 목표가 남지 않아요")
    func reselectingCurrentTab() {
        var sync = SpacePageSync(space: .freezer)
        sync.selectTab(.freezer)
        #expect(sync.tabTarget == nil)
        let changed = sync.settle(final: true)
        #expect(!changed)
    }

    @Test("페이지 위치를 모를 때(nil)는 탭을 그대로 둬요")
    func nilPageKeepsTab() {
        var sync = SpacePageSync(space: .pantry)
        sync.page = nil
        let changed = sync.settle(final: true)
        #expect(!changed)
        #expect(sync.space == .pantry)
    }
}

@Suite("Space sheet underline follows the page")
struct SpacePageProgressTests {
    @Test("처음 밑줄 자리 = 처음 공간 순서", arguments: SpaceKey.allCases)
    func startsOnInitialSpace(space: SpaceKey) {
        let progress = SpacePageProgress(space: space)
        #expect(progress.position == CGFloat(SpaceKey.allCases.firstIndex(of: space)!))
    }

    @Test("가로 스크롤 위치 ÷ 페이지 폭 = 밑줄 자리 (끄는 중에는 소수)")
    func followsOffset() {
        #expect(SpacePageProgress.position(contentOffset: 0, pageWidth: 440) == 0)
        #expect(SpacePageProgress.position(contentOffset: 220, pageWidth: 440) == 0.5)
        #expect(SpacePageProgress.position(contentOffset: 1320, pageWidth: 440) == 3)
        // 양 끝 고무줄: 범위 밖 값 그대로 (자르기는 탭 바가 해요)
        #expect(SpacePageProgress.position(contentOffset: -44, pageWidth: 440) == -0.1)
    }

    @Test("페이지 폭을 모르면 그대로 둬요")
    func zeroWidthKeepsPosition() {
        let progress = SpacePageProgress(space: .pantry)
        progress.update(contentOffset: 500, pageWidth: 0)
        #expect(progress.position == 2)
        progress.update(contentOffset: 330, pageWidth: 440)
        #expect(progress.position == 0.75)
    }
}
