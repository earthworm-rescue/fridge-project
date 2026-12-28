import SwiftUI

/// 화면 아래에 떠 있는 작은 시트 띄우기 (Figma `Floating Sheet`, 칸 고르기 `1929:51287`: 화면 아래 20 · 좌우 12, 모서리 32 — 판 모양은 내용이 그려요).
/// iOS 기본 시트는 화면 아래 · 옆에 붙어 Figma처럼 떠 있지 않아서, `dsDialog`처럼 투명한 전체 화면 덮개 위에 직접 그려요.
/// - 뒤 어둡게: `bg/dim-sheet`(검정 50%) — 기본 시트에 쓰는 `dsSheetDim`과 같은 토큰, 화면 전체(상태 막대 · 탭 바 포함).
/// - 나타남: 어둡게는 페이드, 판은 아래에서 올라와요. 사라짐은 반대 (임시 값 `FloatingSheetMotion`, 손 움직임 줄이기면 페이드만).
/// - 닫기: 어두운 곳 누르기 · 판을 아래로 끌기 · VoiceOver 닫기 동작 → `onDismiss` (보통 `item`을 nil로).
/// - `onDismissed`: 시트가 다 내려가 덮개까지 사라진 뒤. 이어서 다른 창(`dsDialog`)을 띄울 때 써요 — 덮개 둘은 겹쳐 띄울 수 없어요.
public extension View {
    func dsFloatingSheet<Item: Equatable, Content: View>(
        item: Binding<Item?>, onDismiss: @escaping () -> Void, onDismissed: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(FloatingSheetPresenter(item: item, onDismiss: onDismiss, onDismissed: onDismissed, sheet: content))
    }
}

public extension View {
    /// 떠 있는 시트의 판: 흰 바탕 · 모서리 32 `Radius/8` · `Shadow/Float`. VoiceOver는 판 안에만 머물고, 닫기 동작은 `onCancel`이에요.
    func dsFloatingSheetPanel(onCancel: @escaping () -> Void) -> some View {
        background(DSColor.Background.default)
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.s8))
            .background(
                RoundedRectangle(cornerRadius: DSRadius.s8)
                    .fill(DSColor.Background.default)
                    .dsShadow(DSShadow.float) // 판에만
            )
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, onCancel)
    }
}

/// 떠 있는 시트 움직임 값 (임시 — `docs/decisions.md` 미정, Figma에 없음).
public enum FloatingSheetMotion {
    /// 화면 좌우 여백 12 (`Spacing/3`, 402 화면에서 판 378 — 결정 2026-12-28).
    public static var sideInset: CGFloat { DSSpacing.s3 }
    /// 화면 아래 여백 20 (`Spacing/5`).
    public static var bottomInset: CGFloat { DSSpacing.s5 }
    /// 어둡게 페이드 · 판 올라오기 시간.
    public static let duration: Double = 0.3
    /// 아래로 끌어 닫는 거리 — 이만큼 넘게 끌거나,
    public static let dismissDistance: CGFloat = 120
    /// 놓을 때 빠르기로 예상한 끝이 판 높이 절반을 넘으면 닫혀요.
    public static func shouldDismiss(translation: CGFloat, predictedEnd: CGFloat, sheetHeight: CGFloat) -> Bool {
        translation > dismissDistance || predictedEnd > sheetHeight / 2
    }
}

struct FloatingSheetPresenter<Item: Equatable, SheetContent: View>: ViewModifier {
    @Binding var item: Item?
    let onDismiss: () -> Void
    var onDismissed: (() -> Void)?
    let sheet: (Item) -> SheetContent

    /// 덮개에 보이는 것. `fullScreenCover(item:)`로 띄워요 — `isPresented` + 따로 둔 상태로 띄우면 첫 표시 때
    /// 덮개 안 내용이 바뀌기 전 상태(빈 것)로 그려져, 보이지 않는 덮개가 화면을 막았어요 (QA 2026-12-15 B1).
    /// `id`는 띄울 때 한 번 정해요 — 떠 있는 동안 `item`이 바뀌면 같은 덮개 안 내용만 바꿔요.
    @State private var presentation: Presentation?
    @State private var visible = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $presentation, onDismiss: onDismissed) { shown in
                FloatingSheetOverlay(visible: visible, onDismiss: onDismiss) { sheet(shown.item) }
                .environment(\.dynamicTypeSize, dynamicTypeSize)
                .presentationBackground(.clear)
                .onAppear { withAnimation(.easeOut(duration: FloatingSheetMotion.duration)) { visible = true } }
            }
            .onChange(of: item, initial: true) { _, new in
                if let new {
                    if presentation != nil {
                        presentation?.item = new
                        withAnimation(.easeOut(duration: FloatingSheetMotion.duration)) { visible = true }
                    } else {
                        withoutAnimation { presentation = Presentation(item: new) }
                    }
                } else if presentation != nil {
                    withAnimation(.easeIn(duration: FloatingSheetMotion.duration)) {
                        visible = false
                    } completion: {
                        guard item == nil else { return }
                        withoutAnimation { presentation = nil }
                    }
                }
            }
    }

    struct Presentation: Identifiable {
        let id = UUID()
        var item: Item
    }

    private func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }
}

/// 어둡게 + 아래에 뜬 판.
struct FloatingSheetOverlay<SheetContent: View>: View {
    let visible: Bool
    let onDismiss: () -> Void
    let content: SheetContent
    @State private var drag: CGFloat = 0
    @State private var sheetHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(visible: Bool, onDismiss: @escaping () -> Void, @ViewBuilder content: () -> SheetContent) {
        self.visible = visible
        self.onDismiss = onDismiss
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            overlay.environment(\.sheetScreenHeight, proxy.size.height)
        }
        .ignoresSafeArea()
    }

    private var overlay: some View {
        ZStack(alignment: .bottom) {
            DSColor.Background.dimSheet
                .opacity(visible ? 1 : 0)
                .onTapGesture(perform: onDismiss)
                .accessibilityLabel("닫기")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.escape, onDismiss)
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
                .padding(.horizontal, FloatingSheetMotion.sideInset)
                .padding(.bottom, FloatingSheetMotion.bottomInset)
                .offset(y: hiddenOffset + drag)
                .opacity(reduceMotion && !visible ? 0 : 1)
                .gesture(
                    DragGesture(minimumDistance: DSSpacing.s2)
                        .onChanged { drag = max(0, $0.translation.height) }
                        .onEnded { value in
                            if FloatingSheetMotion.shouldDismiss(translation: value.translation.height,
                                                                 predictedEnd: value.predictedEndTranslation.height,
                                                                 sheetHeight: sheetHeight) {
                                onDismiss()
                            }
                            withAnimation(.easeOut(duration: FloatingSheetMotion.duration)) { drag = 0 }
                        }
                )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea()
    }

    /// 숨었을 땐 판 전체 + 아래 여백만큼 아래로 (손 움직임 줄이기면 제자리에서 페이드).
    private var hiddenOffset: CGFloat {
        guard !visible, !reduceMotion else { return 0 }
        return sheetHeight + FloatingSheetMotion.bottomInset
    }
}
