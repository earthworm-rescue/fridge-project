import SwiftUI

/// 공간 시트의 탭(밑줄)과 옆으로 넘기는 페이지를 맞춰요 (2026-12-07 스와이프 요청).
///
/// - `space`: 탭 바가 보여 주는 공간. 밑줄 · 정보 바 · 재료 추가가 이 값을 따라요.
/// - `page`: 페이지 `ScrollView`의 `scrollPosition` 값. 손가락을 따라 끌리는 동안 바뀔 수 있어요.
///
/// 손으로 넘길 때는 페이지가 멈춘 뒤(`settle(final: true)`)에만 `space`가 바뀌어 밑줄이 옮겨 가요.
/// 탭을 누르면 `space`가 바로 바뀌고, 페이지는 그 공간으로 넘어가요. 넘어가는 동안 지나가는
/// 공간(예: 냉장 → 양념 사이의 냉동 · 실온)은 탭에 나타나지 않아요.
struct SpacePageSync: Equatable {
    private(set) var space: SpaceKey
    var page: SpaceKey?
    /// 탭을 눌러 넘어가는 중인 목표 페이지.
    private(set) var tabTarget: SpaceKey?

    init(space: SpaceKey) {
        self.space = space
        self.page = space
    }

    /// 탭을 눌렀을 때. 밑줄은 바로 옮기고, 페이지는 부르는 쪽이 `page`를 (애니메이션으로) 바꿔요.
    mutating func selectTab(_ space: SpaceKey) {
        self.space = space
        tabTarget = page == space ? nil : space
    }

    /// 페이지 위치가 바뀌었거나 멈췄을 때 탭을 맞춰요. `space`가 바뀌면 `true`.
    ///
    /// - Parameter final: 스크롤이 멈췄으면(`idle`) `true`. iOS 17은 멈춤을 알 수 없어
    ///   `page`가 바뀔 때마다 `false`로 불러요.
    @discardableResult
    mutating func settle(final: Bool) -> Bool {
        guard let page else { return false }
        if let target = tabTarget {
            // 탭으로 넘어가는 중에 지나가는 페이지는 무시해요. 멈췄는데 목표와 다르면
            // (넘어가는 중에 손으로 잡아 다른 곳에 놓은 경우) 놓인 페이지를 따라요.
            guard page == target || final else { return false }
            tabTarget = nil
        }
        guard page != space else { return false }
        space = page
        return true
    }
}

/// 손으로 넘긴 페이지가 멈추면 탭(밑줄)을 옮겨요. iOS 18부터는 멈춤(`idle`)을 알 수 있고,
/// iOS 17은 `scrollPosition`이 바뀔 때마다 옮겨요.
struct SpacePageSettleOnIdle: ViewModifier {
    @Binding var paging: SpacePageSync

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in
                if phase == .idle { paging.settle(final: true) }
            }
        } else {
            content.onChange(of: paging.page) { paging.settle(final: false) }
        }
    }
}
