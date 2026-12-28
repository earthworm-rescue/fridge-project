import SwiftUI

/// 목록이 든 바텀시트의 높이 규칙 (사용자 결정 2026-12-28 "목록 바텀시트의 최대 높이: 화면의 70%").
/// - 내용이 70% 안이면 내용만큼만 커지고 스크롤되지 않아요.
/// - 넘치면 목록만 스크롤되고, 처음 열었을 때 마지막에 보이는 줄이 반쯤 잘리도록 70% 안에서 조금 줄여요 (아래에 더 있다는 표시).
///   목록 가운데의 나누는 글자 줄(`.sheetListRowNeverCut()`)에 걸리면, 거기서 자르지 않고 바로 위 줄이 반쯤 보이게 더 줄여요.
///
/// 쓰는 법: 시트 내용의 목록을 `SheetList`로, 시트 전체에 `.sheetListHeightLimit()`을 붙여요 (`dsFloatingSheet` 안에서).
public enum SheetListHeight {
    /// 화면 높이(안전 영역 포함)에서 시트가 차지할 수 있는 가장 큰 비율.
    public static let maxScreenFraction: CGFloat = 0.7

    /// 시트의 가장 큰 높이.
    public static func maxHeight(screen: CGFloat) -> CGFloat { screen * maxScreenFraction }

    /// 목록 높이. `rows`: 줄마다 실제 높이(위 → 아래), `available`: 손잡이 · 제목 · 버튼을 뺀 목록 자리,
    /// `neverCut`: 반쯤 자르지 않는 줄 번호.
    public static func list(rows: [CGFloat], neverCut: Set<Int> = [], available: CGFloat) -> CGFloat {
        let limit = max(available, 0)
        guard rows.reduce(0, +) > limit + tolerance else { return min(rows.reduce(0, +), limit) }
        var top: CGFloat = 0
        var best: CGFloat?
        for (index, row) in rows.enumerated() {
            let half = top + row / 2
            guard half <= limit + tolerance else { break }
            if !neverCut.contains(index) { best = half }
            top += row
        }
        // 첫 줄 반도 안 들어가는 아주 좁은 자리면 있는 만큼만.
        return min(best ?? limit, limit)
    }

    /// 배치를 다시 계산해도 같은 줄에서 멈추게 봐 주는 차이 (픽셀 올림보다 크게).
    static let tolerance: CGFloat = 0.5
}

public extension View {
    /// 시트 전체 높이를 화면의 70%까지로 (안의 `SheetList`가 그 안에서 마지막 줄이 반쯤 보이게 맞춰요).
    func sheetListHeightLimit() -> some View { modifier(SheetListHeightLimit()) }

    /// `SheetList`의 줄 하나에 붙여요: 목록이 넘쳐도 이 줄에서 반쯤 자르지 않아요 (나누는 글자 줄 — 잘리면 목록이 끝난 것처럼 보여요).
    func sheetListRowNeverCut() -> some View { layoutValue(key: SheetListNeverCutKey.self, value: true) }
}

private struct SheetListNeverCutKey: LayoutValueKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    /// 떠 있는 시트가 놓인 화면 높이 (안전 영역 포함). `dsFloatingSheet`가 넣어요. 밖에서는 제한 없음.
    var sheetScreenHeight: CGFloat {
        get { self[SheetScreenHeightKey.self] }
        set { self[SheetScreenHeightKey.self] = newValue }
    }
}

private struct SheetScreenHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat = .infinity
}

private struct SheetListHeightLimit: ViewModifier {
    @Environment(\.sheetScreenHeight) private var screen

    func body(content: Content) -> some View {
        SheetHeightLayout(maxHeight: SheetListHeight.maxHeight(screen: screen)) { content }
    }
}

/// 시트 안의 스크롤 목록. 자식 하나하나가 줄이에요 (`ForEach` 가능, 사이 0). 스크롤 막대는 숨겨요.
/// 높이는 줄의 실제 높이로만 정해서, 스크롤하거나 줄을 골라도 바뀌지 않아요. 줄이 늘거나 줄면 새 줄들로 다시 정해요.
public struct SheetList<Rows: View>: View {
    @State private var heights = SheetRowHeights()
    let rows: Rows

    public init(@ViewBuilder rows: () -> Rows) { self.rows = rows() }

    public var body: some View {
        SheetListLayout(heights: heights) {
            ScrollView {
                SheetRowStack(heights: heights) { rows }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }
}

/// 줄을 잰 높이. 스크롤 뷰는 내용의 전체 높이만 알려 줘서, 안쪽 줄 묶음이 잰 값을 바깥 배치가 같은 계산에서 읽어요
/// (상태로 돌려주면 한 박자 늦어 시트가 튀어요). 배치는 다른 스레드에서도 불릴 수 있어 잠가요.
final class SheetRowHeights: @unchecked Sendable {
    private let lock = NSLock()
    private var byWidth: [CGFloat: Rows] = [:]

    struct Rows {
        var heights: [CGFloat]
        var neverCut: Set<Int> = []
    }

    subscript(width: CGFloat) -> Rows? {
        get { lock.withLock { byWidth[width.rounded()] } }
        set { lock.withLock { byWidth[width.rounded()] = newValue } }
    }
}

/// 줄을 위에서 아래로 쌓고 저마다의 높이를 적어 둬요.
private struct SheetRowStack: Layout {
    let heights: SheetRowHeights

    private func measure(_ width: CGFloat?, _ subviews: Subviews) -> [CGSize] {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        if let width {
            heights[width] = .init(heights: sizes.map(\.height),
                                   neverCut: Set(subviews.indices.filter { subviews[$0][SheetListNeverCutKey.self] }))
        }
        return sizes
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measure(proposal.width, subviews)
        return CGSize(width: proposal.width ?? sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (subview, size) in zip(subviews, measure(bounds.width, subviews)) {
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: size.height))
            y += size.height
        }
    }
}

/// 스크롤 뷰 높이 = `SheetListHeight.list`.
private struct SheetListLayout: Layout {
    let heights: SheetRowHeights

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let scroll = subviews.first else { return .zero }
        let ideal = scroll.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let width = proposal.width ?? ideal.width
        guard let available = proposal.height else { return CGSize(width: width, height: ideal.height) }
        let rows = heights[width] ?? .init(heights: [ideal.height])
        return CGSize(width: width, height: SheetListHeight.list(rows: rows.heights, neverCut: rows.neverCut, available: available))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// 내용에 `maxHeight`까지만 주고, 내용이 고른 높이를 그대로 써요.
private struct SheetHeightLayout: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = min(proposal.height ?? .infinity, maxHeight)
        return subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: height.isFinite ? height : nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
