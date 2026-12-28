import SwiftUI
import DesignSystem

// 꾹 누르면 누른 것이 떠오르고 옆에 메뉴가 뜨는 화면 (Figma `식단표 꾹 누르기 메뉴 시안` 1886:51878의 `Lifted Row` · `Context Menu` · `Blur Dim`).
// 어느 화면이든 쓸 수 있어요: 떠오른 모습 · 자리 · 항목은 부르는 화면이 주고, 여기는 배치 · 흐림 · 움직임 · VoiceOver만 맡아요.
// 컴포넌트가 확정되기 전이라 디자인 시스템 패키지가 아니라 앱에 둬요.

/// 메뉴 한 줄 (Figma `Menu Item`).
struct LiftedMenuItem: Identifiable {
    enum State { case `default`, selected, destructive }

    let id: String
    let icon: DSIcon
    let title: String
    var state: State = .default
    /// 이 줄 위에 가는 줄을 그어요.
    var startsSection = false
    /// nil이면 누르면 메뉴만 닫혀요 (이미 고른 것처럼 할 일이 없을 때).
    let action: (() -> Void)?
}

/// 메뉴 하나.
struct LiftedMenu {
    enum Outcome { case performed, dismissed }

    let token = UUID()
    /// 누른 것의 ID — 떠 있는 동안 그 화면이 원래 자리를 비워요 (`LiftedMenuPresenter.liftedID`).
    let sourceID: UUID
    /// 떠오른 모습의 왼쪽 위 (`.global`).
    let origin: CGPoint
    /// VoiceOver가 읽는 메뉴 이름.
    let title: String
    let items: [LiftedMenuItem]
    let preview: AnyView
    /// 다 사라진 뒤 (VoiceOver 초점을 되돌리는 때).
    var onClose: (LiftedMenu.Outcome) -> Void = { _ in }
    /// 지금 그 줄의 자리 (`.global`). 떠 있는 사이 줄이 움직였으면(쓰던 줄 · 키보드가 없어짐) 닫을 때 새 자리로 돌아가요. nil이면 `origin`.
    var sourceOrigin: () -> CGPoint? = { nil }
}

/// 지금 뜬 메뉴. 앱 틀이 하나 들고 `liftedMenuLayer`로 안쪽 화면에 나눠 줘요.
@MainActor @Observable
final class LiftedMenuPresenter {
    private(set) var menu: LiftedMenu?
    /// 메뉴 · 흐림이 보이는지 / 누른 것이 떠올라 있는지 (따로 움직여요).
    private(set) var isShown = false
    private(set) var isLifted = false
    /// 떠오른 것의 ID. 항목을 고르면 바로 nil — 새 자리의 줄이 나타나요.
    private(set) var liftedID: UUID?
    /// 닫을 때 돌아갈 자리 (`LiftedMenu.sourceOrigin`).
    private(set) var returnOrigin: CGPoint?
    private var isClosing = false

    /// (임시) 시안에 움직임이 없어요 — 떠오르기는 시스템 메뉴와 비슷한 스프링, 사라지기는 줄 지우기와 같은 0.2초.
    static let openAnimation = Animation.spring(response: 0.35, dampingFraction: 0.8)
    static let closeAnimation = Animation.easeOut(duration: 0.2)

    /// 메뉴가 떠 있고 누를 수 있는지.
    var isActive: Bool { menu != nil && !isClosing }

    @discardableResult
    func present(_ new: LiftedMenu) -> Bool {
        guard !isActive, !new.items.isEmpty else { return false }
        isClosing = false
        isShown = false
        isLifted = false
        menu = new
        returnOrigin = nil
        liftedID = new.sourceID
        return true
    }

    /// 메뉴 뷰가 화면에 들어온 다음 — 그래야 처음 모습에서부터 움직여요.
    func open(reduceMotion: Bool) {
        guard isActive else { return }
        // 손 움직임 줄이기: 떠오르기 · 커지기 없이 서서히 나타나기만.
        if reduceMotion { isLifted = true }
        withAnimation(reduceMotion ? Self.closeAnimation : Self.openAnimation) {
            isShown = true
            isLifted = true
        }
    }

    func perform(_ item: LiftedMenuItem, reduceMotion: Bool = false) {
        guard isActive else { return }
        guard let action = item.action else { return dismiss(reduceMotion: reduceMotion) }
        isClosing = true
        // 고른 뒤엔 떠오른 것이 제자리로 돌아가지 않고 그 자리에서 사라져요 (줄은 새 자리에 나타나요).
        liftedID = nil
        action()
        close(.performed) { self.isShown = false }
    }

    func dismiss(animated: Bool = true, reduceMotion: Bool = false) {
        guard isActive else { return }
        isClosing = true
        guard animated else { return finish(.dismissed, token: menu?.token) }
        // 떠 있는 동안(lift 1)엔 돌아갈 자리가 바뀌어도 안 움직여요.
        returnOrigin = menu?.sourceOrigin()
        close(.dismissed) {
            self.isShown = false
            if !reduceMotion { self.isLifted = false }
        }
    }

    private func close(_ outcome: LiftedMenu.Outcome, _ changes: @escaping () -> Void) {
        let token = menu?.token
        withAnimation(Self.closeAnimation, completionCriteria: .logicallyComplete, changes) {
            self.finish(outcome, token: token)
        }
    }

    private func finish(_ outcome: LiftedMenu.Outcome, token: UUID?) {
        // 사라지는 사이 새 메뉴가 떴으면 그대로 둬요.
        guard isClosing, let menu, menu.token == token else { return }
        self.menu = nil
        isShown = false
        isLifted = false
        liftedID = nil
        isClosing = false
        menu.onClose(outcome)
    }
}

// MARK: 배치 (순수 계산)

struct LiftedMenuPlacement: Equatable {
    /// 떠오른 것 · 메뉴의 자리 (화면 왼쪽 위 기준).
    var preview: CGRect
    var menu: CGRect

    /// 떠오른 것 ~ 메뉴 8 (시안), 화면 · 안전 영역 가장자리에서 8.
    static let gap: CGFloat = DSSpacing.s2
    static let margin: CGFloat = DSSpacing.s2
    /// 자리가 모자라 안에서 스크롤할 때도 적어도 네 줄 반은 보여요.
    static let minMenuHeight: CGFloat = DSSize.s11 * 4.5

    /// 누른 것은 제자리에 두고 아래에 자리가 있으면 아래, 없으면 위 (시안: 리스트 아래 · 플래너 위).
    /// 둘 다 모자라면 덜 옮겨도 되는 쪽으로 누른 것과 메뉴를 같이 밀어 메뉴를 다 보여 주고,
    /// 화면보다 길면 메뉴가 줄어들어 안에서 스크롤해요.
    static func make(origin: CGPoint, preview: CGSize, menu: CGSize, screen: CGSize, insets: EdgeInsets) -> Self {
        let top = insets.top + margin
        let bottom = screen.height - max(insets.bottom, margin)
        let usable = bottom - top
        let height = min(menu.height, max(usable - gap - preview.height, minMenuHeight))

        let below = clamp(origin.y, top, bottom - height - gap - preview.height)
        let above = clamp(origin.y, top + height + gap, bottom - preview.height)
        let isBelow = abs(below - origin.y) <= abs(above - origin.y)
        let y = isBelow ? below : above
        let x = clamp(origin.x, insets.leading + margin, screen.width - insets.trailing - margin - preview.width)
        let menuX = clamp(x, insets.leading + margin, screen.width - insets.trailing - margin - menu.width)
        return Self(preview: CGRect(origin: CGPoint(x: x, y: y), size: preview),
                    menu: CGRect(x: menuX, y: isBelow ? y + preview.height + gap : y - gap - height,
                                 width: menu.width, height: height))
    }

    private static func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        max(min(value, high), low)
    }
}

/// 아이 둘(떠오른 것 · 메뉴)을 재서 놓아요. `lift` 0이면 떠오른 것이 원래 자리에 있어요.
private struct LiftedMenuLayout: Layout {
    let origin: CGPoint
    /// 떠오르기 시작한 자리 · 돌아갈 자리.
    let source: CGPoint
    let insets: EdgeInsets
    var lift: CGFloat

    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let width = bounds.width - insets.leading - insets.trailing - LiftedMenuPlacement.margin * 2
        let preview = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let menuWidth = min(subviews[1].sizeThatFits(.unspecified).width, width)
        let menu = CGSize(width: menuWidth,
                          height: subviews[1].sizeThatFits(ProposedViewSize(width: menuWidth, height: nil)).height)
        let place = LiftedMenuPlacement.make(origin: origin, preview: preview, menu: menu, screen: bounds.size, insets: insets)
        let from = CGPoint(x: source.x + (place.preview.minX - source.x) * lift,
                           y: source.y + (place.preview.minY - source.y) * lift)
        subviews[0].place(at: CGPoint(x: bounds.minX + from.x, y: bounds.minY + from.y),
                          proposal: ProposedViewSize(place.preview.size))
        subviews[1].place(at: CGPoint(x: bounds.minX + place.menu.minX, y: bounds.minY + place.menu.minY),
                          proposal: ProposedViewSize(place.menu.size))
    }
}

// MARK: 앱 틀의 층

extension View {
    /// 안쪽 화면이 띄운 메뉴를 이 뷰 맨 위에 그리고, 떠 있는 동안 이 뷰를 흐려요. 앱 틀에서 한 번만 써요.
    func liftedMenuLayer(_ presenter: LiftedMenuPresenter) -> some View {
        modifier(LiftedMenuLayer(presenter: presenter))
    }
}

private struct LiftedMenuLayer: ViewModifier {
    let presenter: LiftedMenuPresenter
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.scenePhase) private var scenePhase

    /// 시안 `Blur Dim`: Background blur 16 = 반경 8.
    static let blur: CGFloat = 8

    func body(content: Content) -> some View {
        content
            .blur(radius: presenter.isShown && !reduceTransparency ? Self.blur : 0)
            .environment(presenter)
            .overlay {
                if let menu = presenter.menu {
                    LiftedMenuOverlay(menu: menu, presenter: presenter).id(menu.token)
                }
            }
            .sensoryFeedback(trigger: presenter.menu?.token) { _, new in new == nil ? nil : .impact(weight: .medium) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { presenter.dismiss(animated: false) }
            }
    }
}

private struct LiftedMenuOverlay: View {
    let menu: LiftedMenu
    let presenter: LiftedMenuPresenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AccessibilityFocusState private var focusedItem: String?

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let safe = proxy.frame(in: .global)
            let screen = CGRect(x: safe.minX - insets.leading, y: safe.minY - insets.top,
                                width: safe.width + insets.leading + insets.trailing,
                                height: safe.height + insets.top + insets.bottom)
            ZStack(alignment: .topLeading) {
                backdrop
                let source = presenter.returnOrigin ?? menu.origin
                LiftedMenuLayout(origin: CGPoint(x: menu.origin.x - screen.minX, y: menu.origin.y - screen.minY),
                                 source: CGPoint(x: source.x - screen.minX, y: source.y - screen.minY),
                                 insets: insets, lift: presenter.isLifted ? 1 : 0) {
                    preview
                    card
                }
            }
            .frame(width: screen.width, height: screen.height)
            .offset(x: -insets.leading, y: -insets.top)
        }
        // 쓰다가 열면 키보드가 내려가는 중이에요 — 자리는 처음부터 키보드가 없는 화면으로 잡아서 메뉴가 따라 움직이지 않아요.
        .ignoresSafeArea(.keyboard)
        .allowsHitTesting(presenter.isActive)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(menu.title)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { presenter.dismiss(reduceMotion: reduceMotion) }
        .onAppear {
            presenter.open(reduceMotion: reduceMotion)
        }
        .task {
            // 메뉴가 접근성 트리에 들어온 다음에야 초점이 옮겨 가요.
            try? await Task.sleep(for: .milliseconds(100))
            focusedItem = (menu.items.first { $0.state == .selected } ?? menu.items.first)?.id
        }
    }

    /// 바깥: 누르면 닫혀요. 투명도 줄이기면 흐림 대신 더 어둡게.
    private var backdrop: some View {
        (reduceTransparency ? DSColor.Background.dim : DSColor.Primitive.black6)
            .opacity(presenter.isShown ? 1 : 0)
            .contentShape(Rectangle())
            .onTapGesture { presenter.dismiss(reduceMotion: reduceMotion) }
            .accessibilityHidden(true)
    }

    private var preview: some View {
        menu.preview
        .scaleEffect(presenter.isLifted || reduceMotion ? 1 : 0.96)
        .opacity(presenter.isShown || presenter.liftedID != nil ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var card: some View {
        let isShown = presenter.isShown
        let scale = isShown || reduceMotion ? 1 : 0.4
        let sourceY = menu.origin.y
        return LiftedMenuCard(items: menu.items, focus: $focusedItem) { presenter.perform($0, reduceMotion: reduceMotion) }
            // 떠오른 것 쪽 모서리에서 커져요.
            .visualEffect { content, proxy in
                content.scaleEffect(scale, anchor: proxy.frame(in: .global).minY < sourceY ? .bottomLeading : .topLeading)
            }
            .opacity(isShown ? 1 : 0)
    }
}

// MARK: 메뉴 카드

/// 항목을 세로로 쌓은 흰 카드 (Figma `Context Menu`: 240 · 모서리 24 · 위아래 4 · `Shadow/Float`). 높이가 모자라면 안에서 스크롤해요.
struct LiftedMenuCard: View {
    let items: [LiftedMenuItem]
    var focus: AccessibilityFocusState<String?>.Binding
    let onSelect: (LiftedMenuItem) -> Void

    static let width: CGFloat = DSSpacing.s6 * 10

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(items) { item in
                    if item.startsSection { divider }
                    Button { onSelect(item) } label: { LiftedMenuRow(item: item) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.title)
                        .accessibilityAddTraits(item.state == .selected ? .isSelected : [])
                        .accessibilityFocused(focus, equals: item.id)
                }
            }
            .padding(.vertical, DSSpacing.s1)
            .frame(minWidth: Self.width)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(DSColor.Background.default)
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.s6, style: .circular))
        .dsShadow(DSShadow.float)
    }

    /// 칸 16 가운데의 가는 줄, 양옆 20.
    private var divider: some View {
        Rectangle()
            .fill(DSColor.Border.default)
            .frame(height: DSBorderWidth.s1)
            .padding(.horizontal, DSSpacing.s5)
            .frame(height: DSSpacing.s4)
            .accessibilityHidden(true)
    }
}

/// 메뉴 한 줄 44: 그림 20 · 8 · 글 · (고른 것) 체크 20. 고른 것은 검은 바탕 · 흰 글씨.
private struct LiftedMenuRow: View {
    let item: LiftedMenuItem

    private var isSelected: Bool { item.state == .selected }

    private var ink: Color {
        switch item.state {
        case .default: DSColor.Text.primary
        case .selected: DSColor.Text.inverse
        case .destructive: DSColor.Text.danger
        }
    }

    var body: some View {
        HStack(spacing: DSSpacing.s2) {
            item.icon.view(side: DSSize.s5)
            Text(item.title)
                .dsFont(DSFont.body)
                .foregroundStyle(ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isSelected {
                DSIcon.check.view(side: DSSize.s5).foregroundStyle(DSColor.Icon.inverse)
            }
        }
        .padding(.horizontal, DSSpacing.s3)
        .padding(.vertical, DSSpacing.s2)
        .background {
            if isSelected { RoundedRectangle(cornerRadius: DSRadius.s3, style: .circular).fill(DSColor.Background.inverseStrong) }
        }
        .padding(.horizontal, DSSpacing.s2)
        .frame(minHeight: DSSize.s11)
        .contentShape(Rectangle())
    }
}

// MARK: 꾹 누르기

/// 스크롤 안에 두면 그 스크롤 전체의 꾹 누르기를 받아요. SwiftUI 꾹 누르기는 스크롤 · 줄 밀기와 자주 다퉈서 UIKit 것을 써요:
/// 손가락이 먼저 움직이면(스크롤 · 밀기) 꾹 누르기가 아니고, 글자 칸 · 끌기 손잡이에서 시작한 것은 받지 않아요.
struct LongPressCatcher: UIViewRepresentable {
    /// 지금 받을 수 있는지 (누른 자리는 `.global`). `false`면 다른 동작이 그대로 이어져요.
    let canPress: (CGPoint) -> Bool
    let onPress: (CGPoint) -> Void
    /// 손이 닿으면 `false`, 꾹 누른 만큼 지나면 `true` — `canPress`가 `false`여서 메뉴를 안 열 때도 와요.
    var onLongTouch: (Bool) -> Void = { _ in }

    func makeUIView(context: Context) -> CatcherView { CatcherView() }

    func updateUIView(_ view: CatcherView, context: Context) {
        view.canPress = canPress
        view.onPress = onPress
        view.onLongTouch = onLongTouch
    }

    final class CatcherView: UIView, UIGestureRecognizerDelegate {
        var canPress: (CGPoint) -> Bool = { _ in false }
        var onPress: (CGPoint) -> Void = { _ in }
        var onLongTouch: (Bool) -> Void = { _ in }
        private weak var scroll: UIScrollView?
        private(set) lazy var press = UILongPressGestureRecognizer(target: self, action: #selector(pressed))

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            press.delegate = self
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            press.view?.removeGestureRecognizer(press)
            guard window != nil else { return }
            var parent = superview
            while let view = parent, !(view is UIScrollView) { parent = view.superview }
            scroll = parent as? UIScrollView
            scroll?.addGestureRecognizer(press)
        }

        @objc private func pressed() {
            guard press.state == .began else { return }
            // 이어서 손가락이 움직여도 뒤 화면이 스크롤되지 않게 이번 끌기를 끊어요.
            if let pan = scroll?.panGestureRecognizer {
                pan.isEnabled = false
                pan.isEnabled = true
            }
            onPress(press.location(in: nil))
        }

        override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard recognizer === press else { return super.gestureRecognizerShouldBegin(recognizer) }
            if let scroll, scroll.isDragging || scroll.isDecelerating { return false }
            onLongTouch(true)
            return canPress(press.location(in: nil))
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            onLongTouch(false)
            return Self.accepts(touch.view)
        }

        /// 글자 칸(시스템 글자 메뉴) · 떼어 내기 손잡이처럼 스스로 제스처를 가진 UIKit 뷰에서 시작한 건 받지 않아요.
        static func accepts(_ touched: UIView?) -> Bool {
            var view = touched
            while let current = view, !(current is UIScrollView && !(current is UITextView)) {
                if current is UITextInput || current is LongPressExcluded { return false }
                view = current.superview
            }
            return true
        }

        /// SwiftUI 버튼 · 누르기는 손이 닿자마자 인식 중이 되기도 해서, 같이 인식하게 둬요 (뒤따르는 누르기는 화면이 걸러요).
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// 꾹 누르기를 받지 않을 UIKit 뷰.
protocol LongPressExcluded: UIView {}

#Preview("Lifted Menu") {
    @Previewable @State var presenter = LiftedMenuPresenter()
    Button("메뉴 열기") {
        presenter.present(LiftedMenu(sourceID: UUID(), origin: CGPoint(x: 48, y: 300), title: "메뉴", items: [
            LiftedMenuItem(id: "a", icon: .memo, title: "기본") {},
            LiftedMenuItem(id: "b", icon: .pencil, title: "고른 것", state: .selected) {},
            LiftedMenuItem(id: "c", icon: .trash, title: "삭제", state: .destructive, startsSection: true) {},
        ], preview: AnyView(Text("떠오른 것").padding().background(.white))))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .liftedMenuLayer(presenter)
}
