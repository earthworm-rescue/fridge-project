import SwiftUI
import DesignSystem

/// `정리` 시트의 글자.
enum TidySheetText {
    static let title = "재료 정리하기"
    static let all = "모두 정리하기"
    static let missing = "칸을 골라야 하는 재료"
    static let pick = "칸 고르기"
    static let pickFirst = "칸을 먼저 골라 주세요"

    static func primary(count: Int) -> String { count == 0 ? title : "\(count)개 정리하기" }
    /// 칸 고르기 제목에서 재료 이름 뒤 — 이름이 길어도 늘 다 보여요.
    static func stepSuffix(_ page: String) -> String { " 칸 고르기 · \(page)" }
}

/// 산 재료를 골라 내 주방에 넣는 시트 (Figma `장보기/정리시트_칸고르기남음` `1918:47317`, 칸 고르기 `1904:47441`).
/// 띄우기 · 뒤 어둡게 · 닫기는 `dsFloatingSheet`가 맡아요. 명세 `docs/features/shopping.md` 4-6.
struct ShoppingTidySheet: View {
    /// 지금 장보기의 산 재료들.
    let rows: [TidySheetState.Row]
    /// 떠 있는 동안만 `rows`를 따라가요 — 내려가는 동안 목록이 바뀌지 않게.
    let isOpen: Bool
    let groups: [CompartmentPickerSheet.Group]
    /// 고른 칸을 저장하고 분류 글자를 돌려줘요 (못 저장했으면 nil).
    let onAssign: (UUID, CompartmentPickerState.Choice) -> String?
    let onTidy: ([UUID]) -> Void
    let onCancel: () -> Void

    @State private var state: TidySheetState
    @State private var tooltip = TidyTooltip()
    @State private var wasTouched = false
    @State private var listFrame: CGRect = .zero
    @State private var firstMissingFrame: CGRect = .zero
    @State private var buttonsFrame: CGRect = .zero
    @AccessibilityFocusState private var focus: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 목록 ↔ 칸 고르기에서 시트 높이 · 내용이 바뀌는 시간.
    static let stepAnimation: Animation = .easeInOut(duration: FloatingSheetMotion.duration)
    /// 나누는 줄의 선과 글자 사이 — Figma `1918:47486` 값 그대로 (변수 없는 10이에요).
    static let dividerSpacing: CGFloat = 10

    init(rows: [TidySheetState.Row], isOpen: Bool, groups: [CompartmentPickerSheet.Group],
         initial: TidySheetState.Initial = .init(),
         onAssign: @escaping (UUID, CompartmentPickerState.Choice) -> String?,
         onTidy: @escaping ([UUID]) -> Void, onCancel: @escaping () -> Void) {
        self.rows = rows
        self.isOpen = isOpen
        self.groups = groups
        self.onAssign = onAssign
        self.onTidy = onTidy
        self.onCancel = onCancel
        _state = State(initialValue: TidySheetState(rows: rows, initial: initial))
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let step = state.step, let row = state.stepRow {
                stepContent(step, row)
                    .id(row.id)
                    .transition(.opacity)
            } else {
                listContent
                    .transition(.opacity)
            }
        }
        .sheetListHeightLimit() // 화면의 70%까지 (결정 2026-12-28)
        .dsFloatingSheetPanel(onCancel: onCancel)
        .accessibilityLabel(TidySheetText.title)
        .background(TouchDownObserver(onTouch: touched))
        .onChange(of: rows) { _, new in
            guard isOpen else { return }
            withAnimation(reduceMotion ? nil : Self.stepAnimation) { state.sync(new) }
            if new.isEmpty { onCancel() }
            if state.missing.isEmpty { tooltip.hide() }
        }
        .onChange(of: state.step?.current) { _, current in
            if current != nil { AccessibilityNotification.ScreenChanged().post() }
        }
        .task {
            // 시트가 다 올라온 다음에야 초점이 옮겨 가요.
            try? await Task.sleep(for: .seconds(FloatingSheetMotion.duration))
            guard state.step == nil else { return }
            focus = (state.ready.first ?? state.missing.first)?.id
            if !wasTouched, !state.missing.isEmpty { tooltip.show() }
        }
        .onDisappear { tooltip.hide() }
    }

    // MARK: 목록

    private var listContent: some View {
        ScrollViewReader { scroller in
            VStack(spacing: 0) {
                SheetHeader(TidySheetText.title) { closeButton }
                VStack(spacing: DSSpacing.s5) {
                    SheetList {
                        ForEach(state.ready) { readyRow($0) }
                        if let first = state.missing.first {
                            missingDivider
                            ForEach(state.missing) { row in
                                missingRow(row)
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                                        if row.id == first.id { firstMissingFrame = $0 }
                                    }
                            }
                        }
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { listFrame = $0 }
                    ButtonGroup(primary: .init(TidySheetText.primary(count: state.selectedIDs.count), icon: .arrowCurl) {
                                    onTidy(state.selectedIDs)
                                },
                                secondary: .init(TidySheetText.all) { tidyAll(scroller) },
                                isPrimaryEnabled: !state.selectedIDs.isEmpty,
                                secondaryBlockedReason: state.canTidyAll ? nil : TidySheetText.pickFirst)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { buttonsFrame = $0 }
                        .overlay(alignment: .topLeading) { tooltipView }
                }
                .padding(.top, DSSpacing.s3)
                .padding(.horizontal, DSSpacing.s5)
                .padding(.bottom, DSSpacing.s6)
            }
            .task {
                // 칸 고르기에서 돌아오면 고르던 줄이 보이게.
                guard let id = state.returnTo else { return }
                scroller.scrollTo(id)
                focus = id
            }
        }
    }

    private func readyRow(_ row: TidySheetState.Row) -> some View {
        let isOn = state.selected.contains(row.id)
        return Button {
            state.toggle(row.id)
        } label: {
            ListOptionRow(row.name, branch: nil, maxLines: 2) {
                HStack(spacing: DSSpacing.s5) {
                    if let category = row.category {
                        Text(category)
                            .dsFont(DSFont.bodyLarge)
                            .foregroundStyle(DSColor.Text.secondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    SelectionCheckbox(isOn: isOn)
                }
                .padding(.leading, Self.actionLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([row.name, row.category].compactMap(\.self).joined(separator: ", "))
        .accessibilityValue(isOn ? "선택됨" : "선택 안 됨")
        .accessibilityFocused($focus, equals: row.id)
        .id(row.id)
    }

    /// 이 시트의 줄은 이름과 오른쪽 사이가 20이라 (Figma `1918:47426`), 줄의 기본 8에 더해요.
    private static var actionLeading: CGFloat { DSSpacing.s5 - DSSpacing.s2 }

    private func missingRow(_ row: TidySheetState.Row) -> some View {
        ListOptionRow(row.name, branch: nil, maxLines: 2) {
            Button(TidySheetText.pick) { pick(row.id) }
                .buttonStyle(TextButtonStyle(.plain, size: .small))
                .overlay {
                    RoundedRectangle(cornerRadius: TextButtonStyle.Size.small.cornerRadius)
                        .strokeBorder(DSColor.Border.default, lineWidth: DSBorderWidth.s1)
                }
                // 보이는 버튼은 28, 누르는 자리는 44.
                .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s7) / 2))
                .padding(.leading, Self.actionLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name), \(TidySheetText.pick)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { pick(row.id) }
        .accessibilityFocused($focus, equals: row.id)
        .id(row.id)
    }

    private var missingDivider: some View {
        HStack(spacing: Self.dividerSpacing) {
            dividerLine
            Text(TidySheetText.missing)
                .dsFont(DSFont.label)
                .foregroundStyle(DSColor.Text.secondary)
                .lineLimit(1)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            dividerLine
        }
        .padding(.vertical, DSSpacing.s3)
    }

    private var dividerLine: some View {
        Rectangle().fill(DSColor.Border.default).frame(height: DSBorderWidth.s1).accessibilityHidden(true)
    }

    private var closeButton: some View {
        IconButton(.close, label: "닫기", action: onCancel)
            .padding(.trailing, -SheetHeader<EmptyView>.touchOutset)
    }

    // MARK: 칸 고르기

    private func stepContent(_ step: TidySheetState.Step, _ row: TidySheetState.Row) -> some View {
        VStack(spacing: 0) {
            SheetHeader(row.name, titleSuffix: TidySheetText.stepSuffix(step.pageText), onBack: {
                withAnimation(reduceMotion ? nil : Self.stepAnimation) { state.back() }
            }) { closeButton }
            CompartmentPickerContent(confirmTitle: ShoppingView.pickerConfirmTitle, groups: groups) { choice in
                assign(row.id, choice)
            }
        }
    }

    private func pick(_ id: UUID) {
        tooltip.hide()
        withAnimation(reduceMotion ? nil : Self.stepAnimation) { state.startStep(at: id) }
    }

    /// 두 번 눌러도 다음 재료에 같은 칸이 들어가지 않게, 지금 고르는 재료일 때만.
    private func assign(_ id: UUID, _ choice: CompartmentPickerState.Choice) {
        guard state.step?.current == id, let category = onAssign(id, choice) else { return }
        withAnimation(reduceMotion ? nil : Self.stepAnimation) { state.assigned(id, category: category) }
    }

    // MARK: 모두 정리하기 · 툴팁

    private func tidyAll(_ scroller: ScrollViewProxy) {
        guard !state.canTidyAll else { return onTidy(state.ready.map(\.id)) }
        guard let first = state.missing.first else { return }
        tooltip.show()
        if !Self.isShown(firstMissingFrame, in: listFrame) {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { scroller.scrollTo(first.id, anchor: .top) }
        }
        focus = first.id
    }

    /// 줄이 목록 안에 다 보이는지 (반쯤 잘린 줄은 안 보이는 것으로 봐요).
    static func isShown(_ row: CGRect, in list: CGRect) -> Bool {
        row.minY >= list.minY - 0.5 && row.maxY <= list.maxY + 0.5
    }

    /// 화면 어디든 손을 대면 툴팁이 사라져요 (그 동작은 그대로). 꺼진 `모두 정리하기`는 누르면 다시 뜨니 깜빡이지 않게 빼요.
    private func touched(_ point: CGPoint) {
        wasTouched = true
        let allButton = CGRect(x: buttonsFrame.minX, y: buttonsFrame.minY,
                               width: ButtonGroup.secondaryWidth, height: buttonsFrame.height)
        if state.step == nil, !state.canTidyAll, allButton.contains(point) { return }
        tooltip.hide()
    }

    /// `모두 정리하기` 4 위에 떠요 (Figma `1918:47808`: 툴팁 아래 끝 782, 버튼 위 끝 786). 까닭은 버튼이 직접 읽어 줘요.
    private var tooltipView: some View {
        ZStack {
            if tooltip.isShown {
                Tooltip(TidySheetText.pickFirst, icon: DSIcon.kitchenGloves.image, arrowEdge: .bottom, arrowPosition: .leading)
                    .fixedSize()
                    .onTapGesture {} // 툴팁을 누르면 닫히기만 — 밑에 가려진 줄이 눌리지 않게.
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: tooltip.isShown)
        .frame(height: 0, alignment: .bottom)
        .offset(y: -DSSpacing.s1)
    }
}

/// "칸을 먼저 골라 주세요" `Tooltip`이 떠 있는지. 이 툴팁만 3초 뒤 저절로 사라져요 (결정 2026-12-28 — 안내 `Tooltip` 공통 규칙의 예외).
@MainActor @Observable
final class TidyTooltip {
    static let duration: Duration = .seconds(3)

    private(set) var isShown = false
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void

    init(sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.sleep = sleep
    }

    /// 띄워요. 이미 떠 있으면 3초를 처음부터 다시 세요.
    func show() {
        timer?.cancel()
        isShown = true
        timer = Task { [weak self, sleep] in
            guard (try? await sleep(Self.duration)) != nil, !Task.isCancelled else { return }
            self?.isShown = false
        }
    }

    func hide() {
        timer?.cancel()
        timer = nil
        isShown = false
    }
}

/// 이 창에 손이 닿는 순간만 알려 줘요. 누르기 · 스크롤 · 끌기는 건드리지 않아요.
private struct TouchDownObserver: UIViewRepresentable {
    let onTouch: (CGPoint) -> Void

    func makeUIView(context: Context) -> ObserverView { ObserverView() }
    func updateUIView(_ view: ObserverView, context: Context) { view.recognizer.onTouch = onTouch }

    static func dismantleUIView(_ view: ObserverView, coordinator: ()) {
        view.recognizer.view?.removeGestureRecognizer(view.recognizer)
    }

    final class ObserverView: UIView {
        let recognizer = Recognizer()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: (CGPoint) -> Void = { _ in }

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first { onTouch(touch.location(in: nil)) }
            state = .failed
        }
    }
}
