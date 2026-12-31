import SwiftUI

/// 줄을 옆으로 밀면 숨은 버튼이 나오는 틀 — `List`의 `swipeActions`를 `List`가 아닌 화면(식단표 공책 등)에서 쓰려고 만들었어요
/// (디자인 시스템 공용 부품, 사용자 결정 2026-12-12). 버튼은 Slot이라 DS 버튼(`Button/Text` `TextButtonStyle`)을 넣어 써요.
/// Figma 식단표 줄 밀기(`1647:40597` 삭제 · `1648:41484` 완료) 모양:
///
/// - 오른쪽으로 밀면 왼쪽(`leading`) 버튼이 줄 왼쪽 끝에 나오고, 내용은 버튼 폭 + `gap`(8)만큼 오른쪽으로 밀려요.
///   밀려 나간 내용의 오른쪽 끝은 줄 오른쪽 끝에서 `trailingOverflow`만큼 나간 자리에서 잘려요 (화면 끝까지 밀려 나가게).
/// - 왼쪽으로 밀면 오른쪽(`trailing`) 버튼이 줄 오른쪽 끝에 나오고, 내용은 `trailingShift`만큼(기본 버튼 폭 + 8) 왼쪽으로 밀려요.
///   내용 오른쪽은 버튼 앞 `gap`에서 잘리고, 왼쪽은 줄 왼쪽 끝에서 `leadingOverflow`만큼 나간 자리에서 잘려요 (공책 여백선 가림).
/// - 버튼은 밀리는 만큼 바깥에서 미끄러져 들어와요. `fadesActions`(기본 켬)면 들어오며 흐려졌다 진해지고, 끄면 처음부터 진해요 —
///   바깥이 줄 위에 가림막(예: 공책 왼쪽 여백 `Leftside`)을 얹어 버튼이 그 아래에서 나오게 할 때 꺼요.
/// - 버튼 폭은 그려진 크기로 재요 (내용에 맞춰 줄어드는 버튼). 버튼은 줄 높이 가운데에 와요.
/// - 밀기는 가로로 시작할 때만 받아요(`onHorizontalSwipe`) — 세로로 끌면 바깥 스크롤이 움직여요.
/// - 닫힌 줄: 손을 뗄 때 버튼 폭 절반 넘게 밀었거나, 빠르게 튕겼으면(빠르기 + 조금 이상 민 거리) 열려요. 조금 밀고 떼면 닫힌 채로 돌아가요.
///   버튼 폭을 넘어 더 밀면 고무줄처럼 덜 따라와요.
/// - 열린 줄: 조금만 되밀거나(버튼 폭 15%, 손가락으로는 약 20pt) 되튕기면 닫혀요. 되밀 때 닫힌 자리(0)에서 멈춰요 — 한 번의 끌기로 반대쪽 버튼까지 열리지 않아요.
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
    let allowsLeading: Bool
    let allowsTrailing: Bool
    let gap: CGFloat
    let trailingShift: CGFloat?
    let leadingOverflow: CGFloat
    let trailingOverflow: CGFloat
    let fadesActions: Bool
    let content: Content
    let leading: Leading
    let trailing: Trailing

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 지금 끄는 중인 자리 (손을 떼면 nil).
    @State private var dragOffset: CGFloat?
    /// 이번 끌기: 시작할 때 자리, 또는 세로로 시작해서 무시하는 끌기 (iOS 17).
    @State private var tracking: Tracking?
    @State private var leadingWidth: CGFloat = 0
    @State private var trailingWidth: CGFloat = 0
    @State private var rowWidth: CGFloat = 0

    private enum Tracking: Equatable {
        case horizontal(base: CGFloat)
        case ignored
    }

    /// - Parameters:
    ///   - openEdge: 열린 쪽 (바깥 상태).
    ///   - onOpenChange: 손을 떼거나 내용을 눌러 열림이 바뀔 때.
    ///   - onSwipeBegan: 이 줄을 밀기 시작했을 때 (다른 줄 닫기 등).
    ///   - allowsLeading: `false`면 오른쪽으로 안 밀려요 (왼쪽 버튼 없음).
    ///   - allowsTrailing: `false`면 왼쪽으로 안 밀려요.
    ///   - gap: 버튼 ~ 내용 간격 (Figma `Spacing/2` 8).
    ///   - trailingShift: 오른쪽 버튼이 열렸을 때 내용이 왼쪽으로 밀리는 거리. `nil`이면 버튼 폭 + `gap`.
    ///   - leadingOverflow: 내용이 왼쪽으로 밀릴 때 줄 왼쪽 끝 밖으로 보이는 폭 (그 너머는 잘려요).
    ///   - trailingOverflow: 내용이 오른쪽으로 밀릴 때 줄 오른쪽 끝 밖으로 보이는 폭 (그 너머는 잘려요).
    ///   - fadesActions: 버튼이 들어오며 흐려졌다 진해지는지. 끄면 늘 진해요 (가림막 아래에서 미끄러져 나올 때).
    public init(openEdge: SwipeActionsEdge?,
                onOpenChange: @escaping (SwipeActionsEdge?) -> Void,
                onSwipeBegan: @escaping () -> Void = {},
                isEnabled: Bool = true,
                allowsLeading: Bool = true,
                allowsTrailing: Bool = true,
                gap: CGFloat = DSSpacing.s2,
                trailingShift: CGFloat? = nil,
                leadingOverflow: CGFloat = 0,
                trailingOverflow: CGFloat = 0,
                fadesActions: Bool = true,
                @ViewBuilder content: () -> Content,
                @ViewBuilder leading: () -> Leading,
                @ViewBuilder trailing: () -> Trailing) {
        self.openEdge = openEdge
        self.onOpenChange = onOpenChange
        self.onSwipeBegan = onSwipeBegan
        self.isEnabled = isEnabled
        self.allowsLeading = allowsLeading
        self.allowsTrailing = allowsTrailing
        self.gap = gap
        self.trailingShift = trailingShift
        self.leadingOverflow = leadingOverflow
        self.trailingOverflow = trailingOverflow
        self.fadesActions = fadesActions
        self.content = content()
        self.leading = leading()
        self.trailing = trailing()
    }

    /// 열 때 내용이 밀리는 거리 (막힌 쪽 · 아직 못 잰 버튼은 nil).
    private var leadingReveal: CGFloat? {
        allowsLeading && leadingWidth > 0 ? leadingWidth + gap : nil
    }

    private var trailingReveal: CGFloat? {
        allowsTrailing && trailingWidth > 0 ? (trailingShift ?? trailingWidth + gap) : nil
    }

    private var restOffset: CGFloat {
        SwipeActionsMath.restOffset(openEdge, leadingWidth: leadingReveal, trailingWidth: trailingReveal)
    }

    private var shown: CGFloat { dragOffset ?? restOffset }

    /// 0(닫힘) ~ 1(다 열림).
    private var leadingProgress: CGFloat {
        guard let leadingReveal, shown > 0 else { return 0 }
        return min(shown / leadingReveal, 1)
    }

    private var trailingProgress: CGFloat {
        guard let trailingReveal, shown < 0 else { return 0 }
        return min(-shown / trailingReveal, 1)
    }

    public var body: some View {
        let width = rowWidth
        // 내용이 보이는 가로 범위 (줄 좌표). 닫혀 있으면 넉넉히 — 긋기 선 기울기 등이 잘리지 않게.
        let visibleMin = shown < 0 ? -leadingOverflow : -width
        let visibleMax = shown > 0 ? width + trailingOverflow
            : shown < 0 ? width - (trailingWidth + gap) * trailingProgress
            : width * 2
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
            .mask(alignment: .leading) {
                Rectangle()
                    .frame(width: max(visibleMax - visibleMin, 0))
                    .offset(x: visibleMin)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
            .overlay(alignment: .leading) {
                if allowsLeading {
                    actionSlot(leading, edge: .leading, progress: leadingProgress,
                               x: (leadingProgress - 1) * (leadingWidth + gap)) { leadingWidth = $0 }
                }
            }
            .overlay(alignment: .trailing) {
                if allowsTrailing {
                    actionSlot(trailing, edge: .trailing, progress: trailingProgress,
                               x: (1 - trailingProgress) * (trailingWidth + gap)) { trailingWidth = $0 }
                }
            }
            // 글자 밖 빈 곳에서 시작한 밀기도 받아요 (줄 전체).
            .contentShape(Rectangle())
            .onHorizontalSwipe(handle)
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: openEdge)
            // 바깥에서 막으면(연필을 잡는 등) 끌던 자리를 버려요.
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { dragOffset = nil; tracking = nil }
            }
    }

    private func actionSlot<Slot: View>(_ slot: Slot, edge: SwipeActionsEdge, progress: CGFloat, x: CGFloat,
                                        measure: @escaping (CGFloat) -> Void) -> some View {
        slot
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measure($0) }
            .offset(x: x)
            // 숨어 있을 때(0)는 늘 안 보여요 — 가림막이 없는 오른쪽 끝 밖에 걸쳐 보이지 않게.
            .opacity(fadesActions ? Double(progress) : (progress > 0 ? 1 : 0))
            .allowsHitTesting(openEdge == edge && dragOffset == nil)
            .accessibilityHidden(true)
    }

    private func handle(_ swipe: HorizontalSwipe) {
        switch swipe.phase {
        case .changed:
            guard isEnabled else { return }
            if tracking == nil {
                // 팬이 막 시작한 순간(움직임 0)은 방향을 아직 몰라요 — 다음 움직임에서 정해요.
                guard swipe.translation != .zero else { return }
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
                                                     leadingWidth: leadingReveal, trailingWidth: trailingReveal,
                                                     clampsAtClosed: base != 0)
        case .ended:
            defer { tracking = nil }
            guard isEnabled, case .horizontal(let base) = tracking else { dragOffset = nil; return }
            let offset = SwipeActionsMath.dragOffset(base: base, translation: swipe.translation.width,
                                                     leadingWidth: leadingReveal, trailingWidth: trailingReveal,
                                                     clampsAtClosed: base != 0)
            let edge = SwipeActionsMath.settle(from: base > 0 ? .leading : base < 0 ? .trailing : nil,
                                               offset: offset, velocity: swipe.velocity.width,
                                               leading: leadingReveal.map { .init(button: leadingWidth, reveal: $0) },
                                               trailing: trailingReveal.map { .init(button: trailingWidth, reveal: $0) })
            onOpenChange(edge)
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { dragOffset = nil }
        case .cancelled:
            tracking = nil
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { dragOffset = nil }
        }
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
    /// (임시) 닫힌 줄이 손을 뗄 때 열리는 거리 = 버튼 폭 × 이 비율.
    public static let openFraction: CGFloat = 0.5
    /// (임시) 튕겨 열기: 손을 뗄 때 이 빠르기(pt/s) 이상으로 미는 쪽으로 움직이고…
    public static let openFlingVelocity: CGFloat = 400
    /// …적어도 이만큼(pt)은 밀었을 때. 살짝 스친 끌기는 빨라도 안 열려요.
    /// 거리는 팬이 받은 거리예요 — UIKit 팬은 시작 전 움직임(시뮬레이터 재기: 천천히 약 10pt, 빠르게 약 18pt)을 빼고 세요.
    public static let openFlingMinDistance: CGFloat = 10
    /// (임시) 열린 줄이 닫히는 되민 거리 = 버튼 폭 × 이 비율.
    public static let closeFraction: CGFloat = 0.15
    /// (임시) 되튕겨 닫기: 닫는 쪽으로 이 빠르기(pt/s) 이상이면 (되민 거리가 `closeFlingMinDistance` 이상일 때).
    public static let closeFlingVelocity: CGFloat = 300
    public static let closeFlingMinDistance: CGFloat = 4

    /// 한쪽 버튼: 그린 폭과, 열렸을 때 내용이 밀리는 거리.
    public struct Side: Equatable, Sendable {
        public var button: CGFloat
        public var reveal: CGFloat
        public init(button: CGFloat, reveal: CGFloat) {
            self.button = button
            self.reveal = reveal
        }
    }

    /// 열린 쪽의 쉬는 자리: 왼쪽 열림 = +왼쪽 폭, 오른쪽 열림 = −오른쪽 폭, 닫힘 = 0.
    public static func restOffset(_ edge: SwipeActionsEdge?, leadingWidth: CGFloat?, trailingWidth: CGFloat?) -> CGFloat {
        switch edge {
        case .leading: leadingWidth ?? 0
        case .trailing: -(trailingWidth ?? 0)
        case nil: 0
        }
    }

    /// 끄는 동안 내용 자리. 막힌 쪽으로는 0에서 멈추고, 버튼 폭을 넘으면 덜 따라와요.
    /// `clampsAtClosed`(열린 줄에서 시작한 끌기)면 닫힌 자리(0)를 넘어 반대쪽으로 가지 않아요.
    public static func dragOffset(base: CGFloat, translation: CGFloat,
                                  leadingWidth: CGFloat?, trailingWidth: CGFloat?,
                                  clampsAtClosed: Bool = false) -> CGFloat {
        var raw = base + translation
        if clampsAtClosed {
            raw = base > 0 ? max(raw, 0) : base < 0 ? min(raw, 0) : raw
        }
        if raw > 0 {
            guard let leadingWidth else { return 0 }
            return raw <= leadingWidth ? raw : leadingWidth + (raw - leadingWidth) * overshootResistance
        }
        guard let trailingWidth else { return 0 }
        return -raw <= trailingWidth ? raw : -trailingWidth + (raw + trailingWidth) * overshootResistance
    }

    /// 손을 뗀 뒤 열 쪽.
    /// - 닫힌 줄에서 시작(`from == nil`): 민 거리 ≥ 버튼 폭 × `openFraction`, 또는 미는 쪽 빠르기 ≥ `openFlingVelocity`이고
    ///   거리 ≥ `openFlingMinDistance`면 그쪽을 열어요. 반대로 빠르게 되돌리며 떼면 닫혀요.
    /// - 열린 줄에서 시작: 되민 거리 ≥ 버튼 폭 × `closeFraction`, 또는 닫는 쪽 빠르기 ≥ `closeFlingVelocity`
    ///   (되민 거리 ≥ `closeFlingMinDistance`)면 닫혀요. 아니면 그대로 열려 있어요. 반대쪽은 열지 않아요.
    /// - Parameters:
    ///   - offset: 손을 뗀 순간 내용 자리 (`dragOffset`).
    ///   - velocity: 손가락 가로 빠르기 (pt/s, 오른쪽 +).
    public static func settle(from openEdge: SwipeActionsEdge?, offset: CGFloat, velocity: CGFloat,
                              leading: Side?, trailing: Side?) -> SwipeActionsEdge? {
        switch openEdge {
        case nil:
            if offset > 0, let leading {
                if velocity <= -openFlingVelocity { return nil }
                let far = offset >= leading.button * openFraction
                let fling = velocity >= openFlingVelocity && offset >= openFlingMinDistance
                return far || fling ? .leading : nil
            }
            if offset < 0, let trailing {
                if velocity >= openFlingVelocity { return nil }
                let far = -offset >= trailing.button * openFraction
                let fling = velocity <= -openFlingVelocity && -offset >= openFlingMinDistance
                return far || fling ? .trailing : nil
            }
            return nil
        case .leading:
            guard let leading else { return nil }
            let back = leading.reveal - offset
            if back >= leading.button * closeFraction { return nil }
            if velocity <= -closeFlingVelocity && back >= closeFlingMinDistance { return nil }
            return .leading
        case .trailing:
            guard let trailing else { return nil }
            let back = trailing.reveal + offset
            if back >= trailing.button * closeFraction { return nil }
            if velocity >= closeFlingVelocity && back >= closeFlingMinDistance { return nil }
            return .trailing
        }
    }
}

#Preview("Swipe Actions Row") {
    @Previewable @State var open: (index: Int, edge: SwipeActionsEdge)?
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        ForEach(0..<3, id: \.self) { index in
            SwipeActionsRow(openEdge: open?.index == index ? open?.edge : nil,
                            onOpenChange: { edge in open = edge.map { (index, $0) } },
                            onSwipeBegan: { if open?.index != index { open = nil } },
                            allowsLeading: index != 2,
                            leadingOverflow: DSSpacing.s2) {
                MealRow(["제육볶음", "된장국", "다 만든 카레"][index], strikeSeed: index == 2 ? 1 : nil)
            } leading: {
                Button { open = nil } label: {
                    HStack(spacing: DSSpacing.s1) { DSIcon.pencil.view(side: DSSize.s4); Text("완료") }
                }
                .buttonStyle(TextButtonStyle(.filled, size: .small))
            } trailing: {
                Button { open = nil } label: {
                    HStack(spacing: DSSpacing.s1) { DSIcon.eraser.view(side: DSSize.s4); Text("삭제") }
                }
                .buttonStyle(TextButtonStyle(.tinted, size: .small))
            }
        }
    }
    .padding(.leading, DSSpacing.s8)
    .padding(.trailing, DSSpacing.s6)
    .onAppear { open = (0, .trailing) }
}
