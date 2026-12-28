import SwiftUI

/// 식단표에서 보던 화면(리스트 · 플래너)과 화면마다의 스크롤 자리.
/// 화면을 바꾸거나 다른 탭에 다녀오면 식단표 뷰가 새로 만들어져서, 뷰 밖에 둬요.
///
/// 앱이 떠 있는 동안만 기억해요 — 앱을 껐다 켜면 리스트 맨 위부터. 새 주가 되면 스크롤 자리는 처음으로.
/// 스크롤마다 바뀌어서 관찰하지 않는 상자예요.
@MainActor
final class MealPlanMemory {
    static let shared: MealPlanMemory = {
        let memory = MealPlanMemory()
        #if DEBUG
        // 확인용: 앱을 켰을 때의 처음 모습.
        memory.screen = DebugLaunchOptions.mealScreen ?? .list
        memory.isUnsetExpanded = DebugLaunchOptions.mealUnsetExpanded
        #endif
        return memory
    }()

    var screen: MealPlanScreen = .list
    var listOffset: CGFloat = 0
    var plannerOffset: CGFloat = 0
    /// `요일 미정` 종이를 펼쳐 뒀는지 (처음엔 접힘). 스크롤 자리가 맞으려면 같이 기억해야 해요.
    var isUnsetExpanded = false
    private(set) var weekKey: String?
    #if DEBUG
    /// 테스트용: 지우개를 이 화면 자리로 끌어요 (`nil` = 손을 뗌).
    var dragEraser: ((CGPoint?) -> Void)?
    /// 테스트용: 종이의 빈 곳을 눌러요 (nil = 요일 미정).
    var tapPaper: ((Int?) -> Void)?
    /// 테스트용: 앱이 뒤로 갈 때처럼 쓰던 줄을 그 자리에서 저장해요.
    var saveDraft: (() -> Void)?
    #endif

    /// 이 주의 장을 열어요. 기억한 주와 다르면 스크롤 · 펼침은 처음으로.
    func open(weekKey: String) {
        guard self.weekKey != weekKey else { return }
        defer { self.weekKey = weekKey }
        guard self.weekKey != nil else { return }
        listOffset = 0
        plannerOffset = 0
        isUnsetExpanded = false
    }
}

/// 스크롤 내용에 붙여요: 처음 그려질 때 `start`로 옮기고, 그다음부터 스크롤 자리를 `onChange`로 알려요.
struct MealScrollMemory: ViewModifier {
    let scroller: ScrollViewProxy
    let start: CGFloat
    let onChange: (CGFloat) -> Void

    @State private var state = Restore()

    private final class Restore {
        /// 다 옮기기 전엔 알리지 않아요 (처음 자리 0이 기억을 덮지 않게).
        var isDone = false
        var target: CGFloat?
    }

    private struct Metrics: Equatable {
        var offset: CGFloat
        var viewport: CGFloat
        var content: CGFloat
    }

    private static let contentID = "meal-scroll-content"

    func body(content: Content) -> some View {
        content
            .id(Self.contentID)
            .onGeometryChange(for: Metrics.self) { proxy in
                let bounds = proxy.bounds(of: .scrollView) ?? .zero
                return Metrics(offset: bounds.minY, viewport: bounds.height, content: proxy.size.height)
            } action: { changed($0) }
    }

    private func changed(_ metrics: Metrics) {
        if state.isDone {
            onChange(max(metrics.offset, 0))
            return
        }
        guard metrics.viewport > 0, metrics.content > 0 else { return }
        let target = state.target ?? start
        state.target = target
        guard let y = Self.anchorY(offset: target, viewport: metrics.viewport, content: metrics.content) else {
            state.isDone = true
            return
        }
        scroller.scrollTo(Self.contentID, anchor: UnitPoint(x: 0, y: y))
        DispatchQueue.main.async {
            guard !state.isDone else { return }
            scroller.scrollTo(Self.contentID, anchor: UnitPoint(x: 0, y: y))
            state.isDone = true
        }
    }

    /// `scrollTo` 기준점 y (순수 계산): 내용의 y 비율 지점과 화면의 같은 비율 지점을 맞추니 비율 = 스크롤 / (내용 − 화면).
    /// 내용이 짧아졌으면 맨 끝까지만. 옮길 게 없으면 `nil`.
    static func anchorY(offset: CGFloat, viewport: CGFloat, content: CGFloat) -> CGFloat? {
        let room = content - viewport
        guard offset > 0.5, room > 0.5 else { return nil }
        return min(offset / room, 1)
    }
}

/// 플래너 이름 자리 — 종이마다 따로 둬요. 요일을 옮긴 요리는 옛 종이에서 사라지는 동안 새 종이에도 있어서,
/// 한 상자에 두면 옛 줄이 사라지며 새 줄 자리까지 지워요.
@MainActor
final class MealPlannerFrames {
    /// 0 = 요일 미정, 1(월)–7(일).
    private let papers = (0...7).map { _ in RowFrameBox() }
    /// 플래너가 보이는 자리 (`.global`).
    var viewport: CGRect = .zero
    /// 지금(방금) 손가락이 꾹 누른 것인지 — 메뉴를 못 여는 때에도 짧게 누르기와 갈라요 (`LongPressCatcher.onLongTouch`).
    var isLongTouch = false

    func box(for weekday: Int?) -> RowFrameBox { papers[weekday ?? 0] }
}
