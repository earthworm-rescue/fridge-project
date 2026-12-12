import SwiftUI

/// 줄을 옆으로 밀면 숨은 버튼이 나오는 틀 — `List`의 `swipeActions`를 `List`가 아닌 화면(식단표 공책 등)에서 쓰려고 만들었어요.
/// Figma에 밀기 디자인이 없어 기존 DS 버튼(`Button/Text` `TextButtonStyle`)을 넣어 쓰는 틀만 줘요 (사용자 결정 2026-12-12).
///
/// - 오른쪽으로 밀면 왼쪽(`leading`) 버튼, 왼쪽으로 밀면 오른쪽(`trailing`) 버튼이 나와요. 버튼 자리는 Slot (`@ViewBuilder`).
/// - 밀기는 가로로 시작할 때만 받아요(`onHorizontalSwipe`) — 세로로 끌면 바깥 스크롤이 움직여요.
/// - 손을 떼면 예상 거리가 버튼 폭 절반을 넘었으면 열리고, 아니면 닫혀요. 버튼 폭보다 더 밀면 고무줄처럼 덜 따라와요.
/// - 열림 상태(`openEdge`)는 바깥이 가져요 — 한 번에 한 줄만 열리게 하려면 바깥이 줄 하나만 기억해요.
///   열린 줄의 내용을 누르면 닫혀요(`onOpenChange(nil)`). 다른 곳 누르기 · 스크롤로 닫기는 바깥이 해요.
/// - `isEnabled`가 꺼져 있으면 밀어도 움직이지 않아요 (예: 연필 · 지우개를 들고 있을 때).
/// - 버튼은 VoiceOver에서 숨겨요 — 줄의 사용자 지정 동작(`accessibilityAction(named:)`)으로 대신해요.
/// - 끝까지 길게 밀어 바로 실행하기는 없어요 (버튼을 눌러야 해요).
public struct SwipeActionsRow<Content: View, Leading: View, Trailing: View>: View {
    /// 열린 쪽. `nil`이면 닫힘.
    let openEdge: SwipeActionsEdge?
    let onOpenChange: (SwipeActionsEdge?) -> Void
    var onSwipeBegan: () -> Void
    let isEnabled: Bool
    /// 버튼 자리 폭. `nil`이면 그쪽으로는 안 밀려요.
    let leadingWidth: CGFloat?
    let trailingWidth: CGFloat?
    let content: Content
    let leading: Leading
    let trailing: Trailing

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 지금 끄는 중인 자리 (손을 떼면 nil).
    @State private var dragOffset: CGFloat?
    /// 이번 끌기: 시작할 때 자리, 또는 세로로 시작해서 무시하는 끌기 (iOS 17).
    @State private var tracking: Tracking?

    private enum Tracking: Equatable {
        case horizontal(base: CGFloat)
        case ignored
    }

    /// - Parameters:
    ///   - openEdge: 열린 쪽 (바깥 상태).
    ///   - onOpenChange: 손을 떼거나 내용을 눌러 열림이 바뀔 때.
    ///   - onSwipeBegan: 이 줄을 밀기 시작했을 때 (다른 줄 닫기 등).
    ///   - leadingWidth: 왼쪽 버튼 자리 폭 (`nil` = 오른쪽으로 밀기 막음).
    ///   - trailingWidth: 오른쪽 버튼 자리 폭 (`nil` = 왼쪽으로 밀기 막음).
    public init(openEdge: SwipeActionsEdge?,
                onOpenChange: @escaping (SwipeActionsEdge?) -> Void,
                onSwipeBegan: @escaping () -> Void = {},
                isEnabled: Bool = true,
                leadingWidth: CGFloat? = SwipeActionsRow.defaultActionWidth,
                trailingWidth: CGFloat? = SwipeActionsRow.defaultActionWidth,
                @ViewBuilder content: () -> Content,
                @ViewBuilder leading: () -> Leading,
                @ViewBuilder trailing: () -> Trailing) {
        self.openEdge = openEdge
        self.onOpenChange = onOpenChange
        self.onSwipeBegan = onSwipeBegan
        self.isEnabled = isEnabled
        self.leadingWidth = leadingWidth
        self.trailingWidth = trailingWidth
        self.content = content()
        self.leading = leading()
        self.trailing = trailing()
    }

    /// (임시) 버튼 자리 기본 폭 64 — `Button/Text` Small(높이 28, 두 글자 약 44) + 내용과 사이 · 바깥 여유.
    public static var defaultActionWidth: CGFloat { DSSize.s16 }

    private var restOffset: CGFloat {
        SwipeActionsMath.restOffset(openEdge, leadingWidth: leadingWidth, trailingWidth: trailingWidth)
    }

    private var shown: CGFloat { dragOffset ?? restOffset }

    public var body: some View {
        content
            .overlay {
                // 열려 있으면 내용 누르기는 닫기만 해요 (iOS 기본처럼 — 그 아래 줄 누르기가 같이 일어나지 않게).
                if openEdge != nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { onOpenChange(nil) }
                        .accessibilityHidden(true)
                }
            }
            .offset(x: shown)
            .overlay(alignment: .leading) {
                if let leadingWidth {
                    actionSlot(leading, width: leadingWidth, x: shown - leadingWidth,
                               progress: shown / leadingWidth, edge: .leading)
                }
            }
            .overlay(alignment: .trailing) {
                if let trailingWidth {
                    actionSlot(trailing, width: trailingWidth, x: shown + trailingWidth,
                               progress: -shown / trailingWidth, edge: .trailing)
                }
            }
            .onHorizontalSwipe(handle)
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: openEdge)
            // 바깥에서 막으면(연필을 잡는 등) 끌던 자리를 버려요.
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { dragOffset = nil; tracking = nil }
            }
    }

    private func actionSlot<Slot: View>(_ slot: Slot, width: CGFloat, x: CGFloat, progress: CGFloat,
                                        edge: SwipeActionsEdge) -> some View {
        slot
            .frame(width: width)
            .offset(x: x)
            .opacity(min(max(Double(progress), 0), 1))
            .allowsHitTesting(openEdge == edge && dragOffset == nil)
            .accessibilityHidden(true)
    }

    private func handle(_ swipe: HorizontalSwipe) {
        switch swipe.phase {
        case .changed:
            guard isEnabled else { return }
            if tracking == nil {
                // iOS 17: 세로로 시작한 끌기는 스크롤 몫이라 무시해요 (iOS 18은 팬이 처음부터 안 받아요).
                guard HorizontalSwipe.beginsHorizontally(swipe.translation) else {
                    tracking = .ignored
                    return
                }
                tracking = .horizontal(base: restOffset)
                onSwipeBegan()
            }
            guard case .horizontal(let base) = tracking else { return }
            dragOffset = SwipeActionsMath.dragOffset(base: base, translation: swipe.translation.width,
                                                     leadingWidth: leadingWidth, trailingWidth: trailingWidth)
        case .ended:
            defer { tracking = nil }
            guard isEnabled, case .horizontal(let base) = tracking else { dragOffset = nil; return }
            let edge = SwipeActionsMath.settle(predictedOffset: base + swipe.predicted.width,
                                               leadingWidth: leadingWidth, trailingWidth: trailingWidth)
            onOpenChange(edge)
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { dragOffset = nil }
        case .cancelled:
            tracking = nil
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { dragOffset = nil }
        }
    }
}

public extension SwipeActionsRow {
    /// 왼쪽 버튼 없이 (오른쪽으로 밀기 막음).
    init(openEdge: SwipeActionsEdge?,
         onOpenChange: @escaping (SwipeActionsEdge?) -> Void,
         onSwipeBegan: @escaping () -> Void = {},
         isEnabled: Bool = true,
         trailingWidth: CGFloat = SwipeActionsRow.defaultActionWidth,
         @ViewBuilder content: () -> Content,
         @ViewBuilder trailing: () -> Trailing) where Leading == EmptyView {
        self.init(openEdge: openEdge, onOpenChange: onOpenChange, onSwipeBegan: onSwipeBegan, isEnabled: isEnabled,
                  leadingWidth: nil, trailingWidth: trailingWidth,
                  content: content, leading: { EmptyView() }, trailing: trailing)
    }
}

/// 밀어서 연 쪽.
public enum SwipeActionsEdge: Equatable, Sendable {
    /// 오른쪽으로 밀어 왼쪽 버튼이 보임.
    case leading
    /// 왼쪽으로 밀어 오른쪽 버튼이 보임.
    case trailing
}

/// 밀기 계산 (화면과 떨어진 순수 계산 — 테스트로 확인).
public enum SwipeActionsMath {
    /// (임시) 버튼 폭을 넘어 더 밀 때 따라오는 비율.
    public static let overshootResistance: CGFloat = 0.25

    /// 열린 쪽의 쉬는 자리: 왼쪽 열림 = +왼쪽 폭, 오른쪽 열림 = −오른쪽 폭, 닫힘 = 0.
    public static func restOffset(_ edge: SwipeActionsEdge?, leadingWidth: CGFloat?, trailingWidth: CGFloat?) -> CGFloat {
        switch edge {
        case .leading: leadingWidth ?? 0
        case .trailing: -(trailingWidth ?? 0)
        case nil: 0
        }
    }

    /// 끄는 동안 내용 자리. 막힌 쪽으로는 0에서 멈추고, 버튼 폭을 넘으면 덜 따라와요.
    public static func dragOffset(base: CGFloat, translation: CGFloat,
                                  leadingWidth: CGFloat?, trailingWidth: CGFloat?) -> CGFloat {
        let raw = base + translation
        if raw > 0 {
            guard let leadingWidth else { return 0 }
            return raw <= leadingWidth ? raw : leadingWidth + (raw - leadingWidth) * overshootResistance
        }
        guard let trailingWidth else { return 0 }
        return -raw <= trailingWidth ? raw : -trailingWidth + (raw + trailingWidth) * overshootResistance
    }

    /// 손을 뗀 뒤 열 쪽 — 예상 자리가 버튼 폭 절반을 넘으면 그쪽, 아니면 닫힘.
    public static func settle(predictedOffset: CGFloat, leadingWidth: CGFloat?, trailingWidth: CGFloat?) -> SwipeActionsEdge? {
        if let leadingWidth, predictedOffset > leadingWidth / 2 { return .leading }
        if let trailingWidth, predictedOffset < -trailingWidth / 2 { return .trailing }
        return nil
    }
}

#Preview("Swipe Actions Row") {
    @Previewable @State var open: (index: Int, edge: SwipeActionsEdge)?
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        ForEach(0..<3, id: \.self) { index in
            SwipeActionsRow(openEdge: open?.index == index ? open?.edge : nil,
                            onOpenChange: { edge in open = edge.map { (index, $0) } },
                            onSwipeBegan: { if open?.index != index { open = nil } },
                            leadingWidth: index == 2 ? nil : SwipeActionsRow<MealRow<EmptyView>, Button<Text>, Button<Text>>.defaultActionWidth) {
                MealRow(["김치찌개", "된장국", "다 만든 카레"][index], strikeSeed: index == 2 ? 1 : nil)
            } leading: {
                Button("완료") { open = nil }.buttonStyle(TextButtonStyle(.filled, size: .small))
            } trailing: {
                Button("삭제") { open = nil }.buttonStyle(TextButtonStyle(.tinted, size: .small))
            }
        }
    }
    .padding(.horizontal, DSSpacing.s8)
    .onAppear { open = (0, .trailing) }
}
