import SwiftUI
import SwiftData
import DesignSystem

/// 장보기 탭 — 이번 주 영수증 한 장 (명세 `docs/features/shopping.md`, 1차). 주가 바뀌면 새 장이 되도록,
/// 앱이 다시 앞으로 올 때 오늘 날짜로 다시 그려요 (식단표와 같음).
struct ShoppingTab: View {
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ShoppingView(now: now)
            .id(MealWeek.key(for: now))
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { now = .now }
            }
    }
}

/// 영수증 화면 (Figma 빈 화면 `736:37244` · 추천 목록 `1680:34860` · 4줄 그음 `1680:32492` · 넣음 `1687:32414`
/// · 수정테이프 `1687:32725` · 줄 밀기 `1680:30813` · `1680:31759`).
/// 적기 · 추천 목록(드롭다운) · 연필 긋기(샀어요) · 수정테이프 지우기 · 줄 밀기 · `재료 보기` 시트 담기 · `정리`(내 주방에 넣기)
/// · 정렬(적은 순서 ↔ 분류별) · 실행취소 토스트 · 빈 화면 툴팁 2개(처음 한 번) · VoiceOver 동작.
/// 하지 않는 것(1차 범위 밖): 지난주 가져오기 시트 화면(데이터만 — 체크 목록 줄 디자인 뒤), 식단표 연결, 내 주방 토스트 `보러가기`.
struct ShoppingView: View {
    let now: Date

    @Environment(\.modelContext) private var context
    @Query private var items: [ShoppingItem]
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    /// 지금 쓰는 줄. `nil`이면 키보드 없음.
    @State private var editing: EditTarget?
    @State private var draft = ""
    /// 추천 목록에서 고른 재료 키 (이름이 그 재료 이름 그대로일 때만 저장에 쓰여요 — `ShoppingStore.resolvedKey`).
    @State private var pickedKey: String?
    /// 추천을 고른 뒤 같은 글자에서는 목록을 다시 띄우지 않아요 (글자를 바꾸면 다시 떠요).
    @State private var suggestionsDismissedFor: String?
    @State private var editorReset = MealEditorReset()

    @AppStorage(ShoppingSortRecord.key) private var sortRaw = ShoppingRules.SortOrder.written.rawValue
    @AppStorage(ShoppingTooltipRecord.key) private var tooltipsShown = false
    /// 빈 화면 툴팁 ① · ② (nil = 없음).
    @State private var tooltipStep: Int?

    @State private var rowFrames: RowFrameBox
    @State private var viewport: CGRect = .zero
    /// 수정테이프 한 번 끌기 — 왼쪽 → 오른쪽으로 한 번 쭉 (문지르기 없음, 결정 12-13 ⑤).
    @State private var tapeTracker = MealStrokeJudge.PassTracker()
    /// 테이프가 지나간 띠 (줄마다, `.global`).
    @State private var tapeMarks: [UUID: ShoppingTapeMark] = [:]
    /// 이번 끌기에 지울 줄 (손을 뗄 때 한 번에).
    @State private var tapeJudged: [UUID] = []
    @State private var layerOrigin: CGPoint = .zero
    @State private var toast: ShoppingToast?
    @State private var openSwipe: OpenSwipe?
    @State private var toolHeld = false
    @State private var listTop: CGFloat?
    @State private var showsSheet = false
    /// `칸 고르기` 시트를 띄운 줄 (앱에 없는 재료의 빈 분류 칸 · 결정 2026-12-14 · 12-15).
    @State private var pickerTarget: PickerTarget?
    /// `정리` 시트 (결정 2026-12-28). 떠 있으면 그 시트의 id.
    @State private var tidySheet: UUID?
    /// 시트에서 정리하기로 고른 줄. 물어볼 줄이 있으면 시트가 다 내려간 뒤 얼럿을 띄워요.
    @State private var tidyIDs: [UUID] = []
    @State private var asksAfterTidySheet = false
    /// 정리 얼럿 캐러셀 (결정 2026-12-19). 다 고르기 전엔 아무것도 저장하지 않아요.
    @State private var tidyDialog: TidyDialogState?
    @State private var arrival: MealArrival?
    @State private var arrivalLit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.scenePhase) private var scenePhase

    /// 칸 고르기 시트를 띄운 줄과 그때의 고른 칸.
    struct PickerTarget: Equatable {
        let id: UUID
        let current: CompartmentPickerState.Choice?
    }

    struct OpenSwipe: Equatable {
        let id: UUID
        let edge: SwipeActionsEdge
    }

    enum EditTarget: Equatable {
        case new
        case item(UUID)
    }

    private enum Line: Identifiable {
        case row(ShoppingItem)
        case editor

        var id: String {
            switch self {
            case .row(let item): item.id.uuidString
            case .editor: "editor"
            }
        }
    }

    /// Figma 값 (`1680:32492`).
    enum Layout {
        /// 줄 사이 16 (줄 28 + 16 = 한 칸 44, 결정 2026-12-14).
        static let rowSpacing: CGFloat = DSSpacing.s4
        /// 영수증 아래 빈 곳 (탭 바 · 연필 자리).
        static let listBottom: CGFloat = 220
        /// 화면 아래 끝에서 연필 · 수정테이프 아래 끝까지 (Figma 연필 y 682 + 100, 테이프 y 618 + 64, 화면 874).
        static let pencilBottom: CGFloat = 92
        static let tapeBottom: CGFloat = 192
        /// 화면 아래 끝에서 떠 있는 연필 · 수정테이프 그림 위 끝까지 (테이프 위 끝 192 + 64 = 256, 연필 위 끝 92 + 100 = 192).
        @MainActor static var stationeryTop: CGFloat {
            max(pencilBottom + StationeryTool.size(.pencil).height,
                tapeBottom + StationeryTool.size(.correctionTape).height)
        }

        /// 영수증 아래 빈 곳 높이 (순수 계산). 쓰지 않을 땐(연필 · 테이프가 떠 있음) 그림 위 끝 + 16까지 비워 둬서
        /// 끝까지 스크롤하면 마지막 줄 · 영수증 끝이 그림 위로 올라와요 (결정 e0cd42d "고쳐" — 그림 자리 · 크기는 시안 그대로,
        /// 스크롤 중 잠깐 겹치는 건 괜찮음). 쓰는 중엔 그림이 숨고 키보드가 아래를 덮으니 예전 값(220 또는 화면 높이의 1/4) 그대로 —
        /// 키보드 높이에 그림 자리가 겹쳐 더해지지 않아요.
        @MainActor static func bottomSpace(viewportHeight: CGFloat, editing: Bool) -> CGFloat {
            let base = max(listBottom, viewportHeight * 0.25)
            return editing ? base : max(base, stationeryTop + rowSpacing)
        }
        /// 툴팁 ②: `+` 아래 4, 화면 오른쪽 12 (Figma `1678:27979` x 201 · y 114).
        static let tooltipTop: CGFloat = DSSpacing.s2 + DSSize.s10 + DSSpacing.s1
        static let tooltipTrailing: CGFloat = DSSpacing.s3
        /// 툴팁 ①: 첫 줄 아래 (Figma `736:37244` x 73 · y 274 — 이름 칸 시작 81에서 왼쪽 8).
        static let firstTooltipLeading: CGFloat = -DSSpacing.s2
        /// 줄 밀기 `삭제`: 이름이 왼쪽으로 27 (Figma `1680:30813` 이름 x 81 → 54).
        static let swipeDeleteShift: CGFloat = 27
        static let placeholder = "이번주에 필요한 재료는?"
        static let nextPlaceholder = "재료를 계속 입력해보세요."
        static let fieldLabel = "재료 이름"
    }

    /// `rowFrames`: 줄 자리를 테스트가 볼 때만 넣어요.
    init(now: Date, rowFrames: RowFrameBox = RowFrameBox()) {
        self.now = now
        _rowFrames = State(initialValue: rowFrames)
        let key = MealWeek.key(for: now)
        _items = Query(filter: #Predicate<ShoppingItem> { $0.weekKey == key },
                       sort: [SortDescriptor(\.order), SortDescriptor(\.addedAt)])
    }

    private var store: ShoppingStore { ShoppingStore(context: context, page: now) }
    private var weekKey: String { MealWeek.key(for: now) }
    private var isFull: Bool { ShoppingStore.isFull(items) }
    private var sortOrder: ShoppingRules.SortOrder { ShoppingRules.SortOrder(rawValue: sortRaw) ?? .written }
    private var countRows: [ShoppingRules.CountRow] { ShoppingStore.countRows(items) }
    private var tidyCount: Int { ShoppingRules.tidyCount(countRows) }

    /// 보이는 순서 (정렬). 줄 데이터 `order`는 그대로예요.
    private var displayItems: [ShoppingItem] {
        let keys = items.map {
            ShoppingRules.SortKey(id: $0.id, order: $0.order, space: ShoppingStore.space(of: $0),
                                  isBlank: $0.name.isEmpty)
        }
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        return ShoppingRules.displayOrder(keys, by: sortOrder).compactMap { byID[$0] }
    }

    private var lines: [Line] {
        var result = displayItems.map { editing == .item($0.id) ? Line.editor : .row($0) }
        if editing == .new { result.append(.editor) }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            receipt
        }
        .background(DSColor.Background.default)
        .overlay(alignment: .topTrailing) { secondTooltip }
        .sheet(isPresented: $showsSheet) {
            AddIngredientView(space: .fridge, purpose: .shopping(added: store.unboughtKeys(inWeekOf: now),
                                                                  onAdd: addFromSheet))
                .presentationDragIndicator(.hidden)
                .appTextSizeLimit()
        }
        .dsFloatingSheet(item: $pickerTarget, onDismiss: { pickerTarget = nil }) { target in
            CompartmentPickerSheet(title: Self.pickerTitle, confirmTitle: Self.pickerConfirmTitle,
                                   groups: pickerGroups, current: target.current,
                                   disabled: Self.pickerDisabled(target.current),
                                   onConfirm: { choice in confirmPicker(target.id, choice) },
                                   onCancel: { pickerTarget = nil })
                .appTextSizeLimit()
        }
        .dsFloatingSheet(item: $tidySheet, onDismiss: { tidySheet = nil }, onDismissed: askAfterTidySheet) { id in
            ShoppingTidySheet(rows: tidyRows, isOpen: tidySheet != nil, groups: pickerGroups,
                              initial: tidySheetInitial,
                              onAssign: assignTidyCompartment, onTidy: tidy(ids:),
                              onCancel: { tidySheet = nil })
                .id(id)
                .appTextSizeLimit()
        }
        // 어두운 곳 누르기 · VoiceOver 닫기로 중간에 닫을 수 있어요 (결정 2026-12-22, 12-19 "바깥 눌러 닫기 없음"을 바꿈) — `dismissTidy`.
        .dsDialog(item: $tidyDialog, onDismiss: dismissTidy) { state in tidyDialogView(state) }
        .onAppear {
            store.migrateLegacy()
            Self.clearLeftoverBlankRows(store: store, now: now, editing: editing != nil)
            if items.isEmpty, !tooltipsShown {
                // 설치 뒤 처음 빈 장 — 툴팁 ① → ② 한 번만 (명세 3-5).
                tooltipsShown = true
                tooltipStep = 1
            }
            checkLastWeekImport()
            #if DEBUG
            applyDebugState()
            #endif
        }
        .task(id: toast?.id) {
            guard let current = toast else { return }
            try? await Task.sleep(for: Toast.displayDuration(hasAction: !current.undo.isEmpty, voiceOver: voiceOverEnabled))
            if toast?.id == current.id { withAnimation { toast = nil } }
        }
        .onChange(of: draft) { old, new in
            if old != new, !new.isEmpty { advanceTooltip() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { saveDraftInPlace() }
        }
        // 쓰다가 탭 · 주가 바뀌면 쓰던 글자를 저장해요 (식단표와 같아요).
        .onDisappear { if editing != nil { endEditing() } }
    }

    // MARK: 위 바

    private var topBar: some View {
        TopBar {
            DateField(MealWeek.label(for: now), accessibilityLabel: MealWeek.accessibilityLabel(for: now), tone: .strong)
        } trailing: {
            tidyButton
            IconButton(.plus, label: "재료 보기", style: .accent) { openSheet() }
                .accessibilityHint("재료 목록에서 골라 담아요")
        }
        .zIndex(1)
    }

    /// `정리` (결정 12-13 ③): 0개면 회색 `정리` Disabled + 회색 장바구니, 1개 이상이면 검정 `정리・n` + 장바구니
    /// (Figma `Button/Text` `Style=Inverse` `1696:32863`).
    private var tidyButton: some View {
        let count = tidyCount
        return Button(action: openTidySheet) {
            HStack(spacing: DSSpacing.s1) {
                Image(count > 0 ? "tab_shopping_on" : "icon_cart_mono")
                    .resizable()
                    .scaledToFit()
                    .frame(width: DSSize.s6, height: DSSize.s6)
                    .accessibilityHidden(true)
                Text(count > 0 ? "정리・\(count)" : "정리")
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .buttonStyle(TextButtonStyle(.inverse, size: .medium))
        // 보이는 알약은 Figma 40 그대로, 누르는 자리는 위아래 2씩 넓혀 44 (QA B4)
        .contentShape(Rectangle().inset(by: -Self.tidyHitOutset))
        .disabled(count == 0)
        .accessibilityLabel(count > 0 ? "산 재료 \(CountText.visible(CountText.count(count))) 내 주방에 넣기" : "정리, 넣을 재료 없음")
        .accessibilityHint(count > 0 ? "넣을 재료를 골라요" : "")
    }

    // MARK: 영수증

    private var receipt: some View {
        GeometryReader { proxy in
          ScrollViewReader { scroller in
            ScrollView {
                VStack(spacing: 0) {
                    ReceiptPaper {
                        ReceiptDivider()
                        quantityLine
                        ReceiptDivider()
                        listHeader
                        ReceiptDivider()
                        list
                            .zIndex(1) // 추천 목록이 아래 구분선 · 그림 위에 떠요
                        ReceiptDivider()
                        ShoppingAsciiArt(index: ShoppingRules.asciiArtIndex(weekStart: MealWeek.start(of: now),
                                                                            count: ShoppingAsciiArt.count))
                            .frame(maxWidth: .infinity)
                        ReceiptDivider()
                    }
                    // 영수증의 빈 곳(줄 · 버튼이 아닌 곳)을 누르면 쓰던 줄을 닫거나(저장) 새 줄을 써요.
                    .contentShape(Rectangle())
                    .onTapGesture { tapBlank() }
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: Layout.bottomSpace(viewportHeight: proxy.size.height, editing: editing != nil))
                        .contentShape(Rectangle())
                        .onTapGesture { tapBlank() }
                        .accessibilityHidden(true)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
                    if openSwipe != nil, let last = listTop, MealPlanView.scrolled(from: last, to: top) { openSwipe = nil }
                    listTop = top
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { viewport = $0 }
            .onChange(of: editing) { _, _ in revealEditor(scroller) }
            .onChange(of: editorReset.token) { _, _ in revealEditor(scroller) }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in revealEditor(scroller) }
            .task(id: arrival?.token) { await runArrival(scroller) }
          }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .overlay { tapeLayer }
        .overlay(alignment: .bottomTrailing) {
            if editing == nil { stationery }
        }
        .hostedToast(hostedToast)
    }

    private var quantityLine: some View {
        let qty = ShoppingRules.quantity(countRows)
        return QuantityLine(need: qty.need, buy: qty.buy,
                            accessibilityLabel: "재료 \(qty.need)개 중 \(qty.buy)개 샀어요")
    }

    private var listHeader: some View {
        let headerCheck = Self.headerCheckAction(items)
        return ListHeader(sortOrder.headerTitle, trailing: "CATEGORY", isChecked: Self.headerChecked(items),
                          checkAction: .init(accessibilityLabel: headerCheck?.spokenName) { headerCheckTapped() }) {
            IconButton(.sort, label: "정렬", style: .plain) { toggleSort() }
                .accessibilityValue(sortOrder.spokenName)
                .accessibilityHint("등록순과 카테고리순을 바꿔요")
                .padding(-ListHeader<EmptyView>.accessoryOutset)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: Layout.rowSpacing) {
            ForEach(lines) { line in
                switch line {
                case .row(let item): row(item)
                case .editor: editorRow
                }
            }
            if editing == nil, items.isEmpty {
                placeholderRow
            }
        }
        // 마지막 줄 아래 빈 곳(구분선까지 16)을 누르면 새 줄 — 영수증 빈 곳 탭(`tapBlank`). 따로 줄을 두지 않아요 (Figma 줄 아래 바로 구분선).
        .overlay(alignment: .bottom) {
            if editing == nil, !items.isEmpty, !isFull { newLineRow }
        }
    }

    private func categoryName(_ key: String?) -> String? {
        ShoppingRules.space(of: key).map(spaceName)
    }

    /// 줄의 분류 칸 글자: 앱 재료면 카탈로그 공간, 아니면 칸 고르기로 정한 공간 (결정 12-14 ⑤).
    private func categoryName(_ item: ShoppingItem) -> String? {
        ShoppingStore.space(of: item).map(spaceName)
    }

    private func spaceName(_ space: SpaceKey) -> String {
        spaces.first { $0.key == space.rawValue }?.displayName ?? space.defaultName
    }

    // MARK: 칸 고르기 (결정 2026-12-14 · 12-15, Figma `1756:33998` · `1756:34571` · `1756:35001`)

    static let pickerTitle = "칸 고르기"
    static let pickerConfirmTitle = "이 칸으로 정하기"
    /// 빈 분류 칸의 흐린 안내 글자 (Figma `1756:33998`).
    static let categoryPlaceholder = "분류"

    /// 공간 4개(냉장 · 냉동 · 실온 · 양념) + 칸(카탈로그 순서, 표시 이름은 저장된 이름 → 카탈로그 이름).
    private var pickerGroups: [CompartmentPickerSheet.Group] {
        ShoppingRules.spaceOrder.map { space in
            let options = (IngredientCatalog.bundled.space(space.rawValue)?.compartments ?? []).map { compartment in
                CompartmentPickerSheet.Option(id: compartment.key,
                                              title: compartmentName(compartment.key, in: space) ?? compartment.name)
            }
            return CompartmentPickerSheet.Group(id: space.rawValue, title: spaceName(space),
                                                icon: Image(space.iconAsset), options: options)
        }
    }

    private func compartmentName(_ key: String, in space: SpaceKey) -> String? {
        spaces.first { $0.key == space.rawValue }?.compartments?.first { $0.key == key }?.displayName
    }

    /// 분류 칸 누르기 → 칸 고르기 시트. 쓰는 중이면 저장하고 키보드를 내려요.
    private func openPicker(_ id: UUID) {
        advanceTooltip()
        if closeSwipe() { return }
        if editing != nil { endEditing() }
        guard let item = items.first(where: { $0.id == id }), ShoppingStore.canPickCompartment(item) else { return }
        pickerTarget = PickerTarget(id: id, current: Self.pickerCurrent(item))
    }

    /// 산 줄의 분류 칸 — 못 고쳐요 (결정 2026-12-27). 이름을 눌렀을 때와 같은 안내.
    private func lockedCategoryTapped() {
        advanceTooltip()
        if closeSwipe() { return }
        if editing != nil { endEditing() }
        show(ShoppingToast(message: Self.boughtLockedMessage, icon: .ds(.pencil)))
    }

    /// 줄의 지금 칸 (`현재칸`): 고른 칸, 앱 재료면 고른 칸이 없을 때 기본 칸(자동 배정, 결정 2026-12-15). 수기 재료를 처음 열면 nil.
    static func pickerCurrent(_ item: ShoppingItem) -> CompartmentPickerState.Choice? {
        ShoppingStore.compartment(of: item).map { .init(group: $0.space.rawValue, option: $0.compartment) }
    }

    /// 지금 칸은 고를 수 없어요 — 내 주방 `칸 옮기기`(Figma `1116:36922`)와 같게 회색 `Radio`(Disabled) · 고르지 않은 채 시작 · 버튼 꺼짐
    /// (사용자 결정 2026-12-15 "추천대로" → "내 주방 칸 옮기기와 같게").
    static func pickerDisabled(_ current: CompartmentPickerState.Choice?) -> Set<CompartmentPickerState.Choice> {
        current.map { [$0] } ?? []
    }

    private func confirmPicker(_ id: UUID, _ choice: CompartmentPickerState.Choice) {
        pickerTarget = nil
        guard let item = items.first(where: { $0.id == id }), let space = SpaceKey(rawValue: choice.group),
              let result = try? store.setCustomCompartment(item, space: space, compartment: choice.option) else { return }
        let name = compartmentName(choice.option, in: space)
            ?? IngredientCatalog.bundled.space(space.rawValue)?.compartments.first { $0.key == choice.option }?.name
            ?? choice.option
        show(ShoppingToast(message: Self.compartmentMessage(space: spaceName(space), compartment: name,
                                                            changed: result == .changed),
                           icon: .ds(.move)))
    }

    /// 칸 지정 · 변경 토스트 (결정 2026-12-19, 명세 3-7): 처음 정하면 "정했어요", 칸이 있었으면(앱 자동 칸 포함) "바꿨어요".
    /// 버튼 없이 글자 + 화살표만, 3초 (12-19 고침 "토스트는 버튼 빼고" — `Toast.displayDuration(hasAction: false)`).
    static func compartmentMessage(space: String, compartment: String, changed: Bool) -> String {
        "\(space) \(compartment) 칸으로 \(changed ? "바꿨어요" : "정했어요")."
    }

    /// VoiceOver 분류 동작 이름: 비었으면 "분류 고르기", 골랐으면 "냉장, 분류 바꾸기".
    static func pickerActionName(category: String?) -> String {
        category.map { "\($0), 분류 바꾸기" } ?? "분류 고르기"
    }

    private func rowState(_ item: ShoppingItem) -> ShoppingRowItem.State {
        guard item.isBought else { return .default }
        let seed = item.strokeSeed ?? 0
        return item.isStored ? .stored(strikeSeed: seed) : .checked(strikeSeed: seed)
    }

    private func row(_ item: ShoppingItem) -> some View {
        let id = item.id
        let frames = rowFrames
        let checkTap = Self.checkTapAction(item)
        let canPick = ShoppingStore.canPickCompartment(item)
        return ShoppingRow(category: categoryName(item),
                           categoryPlaceholder: canPick ? Self.categoryPlaceholder : nil,
                           isChecked: item.isBought,
                           onCheckTap: checkTap.map { _ in { checkTapped(id) } },
                           onCategoryTap: canPick ? { openPicker(id) } : ShoppingStore.canTidy(item) ? { lockedCategoryTapped() } : nil) {
            // 줄 밀기는 재료 칸만 (Figma `1680:30813` 삭제 · `1680:31759` 샀음): 오른쪽 → 샀음, 왼쪽 → 삭제.
            SwipeActionsRow(
                openEdge: openSwipe?.id == id ? openSwipe?.edge : nil,
                onOpenChange: { edge in openSwipe = edge.map { OpenSwipe(id: id, edge: $0) } },
                onSwipeBegan: { swipeBegan(id) },
                isEnabled: MealPlanView.swipeEnabled(toolHeld: toolHeld, editing: editing != nil),
                allowsLeading: Self.swipeBoughtAllowed(item),
                trailingShift: Layout.swipeDeleteShift,
                leadingOverflow: ReceiptColumns.checkToName,
                fadesActions: false
            ) {
                ShoppingRowItem(item.name, state: rowState(item), onNameFrame: { frames.frames[id] = $0 })
                    .background(alignment: .leading) { arrivalMark(item) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } leading: {
                swipeButton("샀음", icon: .pencil, kind: .filled) {
                    openSwipe = nil
                    markBought([id])
                }
                // 닫혀 있을 땐 접근성에서 숨겨요 — VoiceOver는 줄의 사용자 지정 동작 "샀어요" · "삭제"로 (QA B3).
                .accessibilityHidden(!Self.swipeButtonVisible(open: openSwipe, id: id, edge: .leading))
            } trailing: {
                swipeButton("삭제", icon: .eraser, kind: .tinted) {
                    openSwipe = nil
                    delete([id])
                }
                .accessibilityHidden(!Self.swipeButtonVisible(open: openSwipe, id: id, edge: .trailing))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { location in rowTapped(item, x: location.x - ReceiptColumns.checkWidth - ReceiptColumns.checkToName) }
        .onDisappear { frames.frames[id] = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.rowLabel(name: item.name, category: categoryName(item),
                                          bought: item.isBought, stored: item.isStored))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { startEditing(item) }
        .accessibilityHint(item.isBought ? "산 재료는 고칠 수 없어요" : "두 번 탭하면 고쳐 써요")
        .modifier(BoughtAction(item: item, toggle: { toggleBought(item) }))
        .accessibilityAction(named: "삭제") { delete([id]) }
        .modifier(PickerAction(name: canPick ? Self.pickerActionName(category: categoryName(item)) : nil,
                               open: { openPicker(id) }))
    }

    /// VoiceOver 줄 이름 (명세 6장): "당근, 냉장" · ", 샀어요" · ", 내 주방에 넣었어요". 빈 줄은 "빈 줄".
    static func rowLabel(name: String, category: String?, bought: Bool, stored: Bool) -> String {
        var parts = [name.isEmpty ? "빈 줄" : name]
        if let category { parts.append(category) }
        if stored { parts.append("내 주방에 넣었어요") } else if bought { parts.append("샀어요") }
        return parts.joined(separator: ", ")
    }

    /// 밀기 버튼이 지금 열려 보이는지 (닫힌 버튼은 접근성 트리에서 빼요).
    static func swipeButtonVisible(open opened: OpenSwipe?, id rowID: UUID, edge side: SwipeActionsEdge) -> Bool {
        guard let opened else { return false }
        return opened.id == rowID && opened.edge == side
    }

    /// 오른쪽으로 밀어 `샀음`이 되는 줄: 안 그은 · 이름 있는 줄 (그은 줄 · 넣은 줄 · 빈 줄은 삭제만 — 임시).
    static func swipeBoughtAllowed(_ item: ShoppingItem) -> Bool { !item.isBought && !item.name.isEmpty }

    /// 체크 칸 `[  ]` 누르기 (사용자 요청 2026-12-14): 안 산 줄 → 샀어요, 산 줄(안 넣음) → 안 산 걸로. 넣은 줄 · 빈 줄은 없음.
    enum CheckTap: Equatable { case buy, unbuy }

    static func checkTapAction(_ item: ShoppingItem) -> CheckTap? {
        guard !item.isStored, !item.name.isEmpty else { return nil }
        return item.isBought ? .unbuy : .buy
    }

    /// 목록 머리 `[  ]` (사용자 결정 2026-12-14 "헤더에 있는 체크박스 누르면 전체 선택"): 대상 = 이름 있는 · 안 넣은 줄.
    /// 하나라도 안 샀으면 안 산 줄을 모두 샀어요, 모두 샀으면 모두 안 산 걸로. 대상이 없으면 nil (머리는 탭만 흡수).
    enum HeaderCheck: Equatable {
        case buyAll([UUID])
        case unbuyAll([UUID])

        var spokenName: String {
            switch self {
            case .buyAll: "모두 샀어요"
            case .unbuyAll: "모두 안 산 걸로"
            }
        }
    }

    static func headerCheckAction(_ items: [ShoppingItem]) -> HeaderCheck? {
        let targets = items.filter { checkTapAction($0) != nil }
        guard !targets.isEmpty else { return nil }
        let unbought = targets.filter { !$0.isBought }
        return unbought.isEmpty ? .unbuyAll(targets.map(\.id)) : .buyAll(unbought.map(\.id))
    }

    /// 머리 `[●]` = 대상이 있고 모두 샀어요.
    static func headerChecked(_ items: [ShoppingItem]) -> Bool {
        if case .unbuyAll = headerCheckAction(items) { true } else { false }
    }

    private func swipeButton(_ title: String, icon: DSIcon, kind: TextButtonStyle.Kind,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.s1) {
                icon.view(side: DSSize.s4)
                Text(title)
            }
        }
        .buttonStyle(TextButtonStyle(kind, size: .small))
        .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s7) / 2))
    }

    private func swipeBegan(_ id: UUID) {
        advanceTooltip()
        if openSwipe?.id != id { openSwipe = nil }
    }

    private func closeSwipe() -> Bool {
        guard openSwipe != nil else { return false }
        openSwipe = nil
        return true
    }

    /// 빈 장 첫 줄 안내 (`Round/Body Large` 18/28, `text/placeholder` — 사용자 결정 2026-12-14: 키보드가 있든 없든 18) + 툴팁 ①.
    private var placeholderRow: some View {
        Button { startNew() } label: {
            ShoppingRow(category: nil) {
                Text(Layout.placeholder)
                    .dsFont(Self.placeholderFont)
                    .foregroundStyle(DSColor.Text.placeholder)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topLeading) { firstTooltip }
        .zIndex(2)
        .accessibilityLabel(Layout.placeholder)
        .accessibilityHint("두 번 탭하면 재료를 적어요")
    }

    /// 마지막 줄 바로 아래 — 누르면 새 줄. VoiceOver "새 재료 적기".
    /// 보이는 것 없이 구분선(16 아래)을 지나 44까지 눌려요 (QA B4: 16 → 44). 레이아웃 자리는 차지하지 않아요.
    private var newLineRow: some View {
        Button { startNew() } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.newLineHitHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: Self.newLineHitHeight)
        .accessibilityLabel("새 재료 적기")
    }

    static var newLineHitHeight: CGFloat { DSSize.s11 }

    private var editorPrompt: String {
        if editing == .new && items.isEmpty { return Layout.placeholder }
        return Layout.nextPlaceholder
    }

    /// 쓰는 줄: `[  ]` · 입력 칸 · (똑같은 이름이면) 분류. 바로 아래 추천 목록 (결정 12-13 ②, `Dropdown`).
    private var editorRow: some View {
        let key = ShoppingStore.resolvedKey(name: draft, picked: pickedKey)
        // 고쳐 쓰는 줄이 칸을 정해 둔 줄이고 같은 재료(앱에 없는 재료끼리 포함)면 그 공간을 그대로 보여요.
        // 다른 재료가 되면 정한 칸은 지워지니 그 재료의 카탈로그 공간 (`ShoppingStore.update`).
        var category = categoryName(key)
        if case .item(let id) = editing, let item = items.first(where: { $0.id == id }),
           key == item.ingredientKey, let space = item.customSpace {
            category = spaceName(space)
        }
        // 쓰는 줄 자신의 `[  ]`도 체크 칸 (QA B3): 저장한 뒤 그 줄을 샀어요. 쓰던 글자가 비면 저장(빈 줄)만.
        return ShoppingRow(category: category, onCheckTap: { editorCheckTapped() }) {
            MealLineField(text: $draft,
                          reset: editorReset,
                          placeholder: editorPrompt,
                          placeholderStyle: Self.placeholderFont,
                          maxLength: ShoppingStore.maxNameLength,
                          fieldLabel: Layout.fieldLabel,
                          onReturn: { submit(selection: $0) },
                          onBackspaceAtStart: backspaceAtStart,
                          onFocusChange: focusChanged)
                .dropdownAnchor(suggestions, visibleTop: viewport.minY, visibleBottom: viewport.maxY,
                                announcement: { "추천 \($0)개" },
                                itemLabel: { "\($0.name), \(categoryName($0.key) ?? ""), 추천" },
                                onSelect: pick) { ingredient in
                    IngredientIllustration(name: ingredient.name, assetName: ingredient.key,
                                           cell: ShelfCellSize(width: ingredient.cellWidth, height: ingredient.cellHeight),
                                           fitSide: DSSize.s4)
                        .frame(width: DSSize.s4, height: DSSize.s4)
                        .accessibilityHidden(true)
                    HStack(spacing: DSSpacing.s0_5) {
                        Text(ingredient.name)
                        Text("・")
                        Text(categoryName(ingredient.key) ?? "")
                    }
                    .dsFont(DSFont.bodyLarge)
                    .foregroundStyle(DSColor.Text.primary)
                    .lineLimit(1)
                    .fixedSize()
                }
        }
        // contentShape를 두지 않아요 — 줄 밖으로 뜬 추천 목록도 눌려야 해요. 줄의 빈 곳은 영수증 빈 곳 탭(`tapBlank`)이 받아요.
        // 추천 목록이 아랫줄 위에 그려지게 (결정 12-13 "쓰는 줄 바로 아래 떠 있는 목록").
        .zIndex(3)
    }

    /// 지금 보일 추천 (최대 5개, 앞부분 같은 것 먼저 → 들어 있는 것 — `ShoppingRules.suggestions`).
    private var suggestions: [IngredientCatalog.Ingredient] {
        guard editing != nil, suggestionsDismissedFor != draft else { return [] }
        let list = ShoppingRules.suggestions(for: draft, in: .bundled)
        // 이름이 이미 고른 재료 이름 그대로면 띄우지 않아요.
        if let pickedKey, list.count == 1, list.first?.key == pickedKey { return [] }
        return list
    }

    // MARK: 툴팁

    @ViewBuilder
    private var firstTooltip: some View {
        if tooltipStep == 1 {
            Tooltip(ShoppingTooltipRecord.first, icon: Image("fairy_icon"), arrowEdge: .top, arrowPosition: .leading)
                .fixedSize()
                .offset(x: ReceiptColumns.checkWidth + ReceiptColumns.checkToName + Layout.firstTooltipLeading,
                        y: Self.firstTooltipTop)
                .onTapGesture { advanceTooltip() }
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private var secondTooltip: some View {
        if tooltipStep == 2 {
            Tooltip(ShoppingTooltipRecord.second, icon: Image("fairy_icon"), arrowEdge: .top, arrowPosition: .trailing)
                .fixedSize()
                .padding(.top, Layout.tooltipTop)
                .padding(.trailing, Layout.tooltipTrailing)
                .onTapGesture { advanceTooltip() }
                .transition(.opacity)
        }
    }

    /// 무엇이든 하면 다음 툴팁으로 (① → ② → 끝). 그 동작은 그대로 일어나요 (2026-12-08 툴팁 결정).
    private func advanceTooltip() {
        guard let step = tooltipStep else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { tooltipStep = step == 1 ? 2 : nil }
    }

    // MARK: 연필 · 수정테이프

    private var stationery: some View {
        MealStationeryLayer(
            pencilBottom: Layout.pencilBottom,
            eraserBottom: Layout.tapeBottom,
            secondTool: .correctionTape,
            onToolStart: {
                advanceTooltip()
                openSwipe = nil
                if !tapeJudged.isEmpty || !tapeMarks.isEmpty { tapeEnded() }
            },
            pencilStart: { MealStrokeJudge.pencilStart(path: $0, rows: pencilRows) },
            onPencilEnd: pencilEnded,
            onEraserMove: tapeMoved,
            onEraserEnd: tapeEnded,
            onToolHeldChange: { held in
                toolHeld = held
                if held { openSwipe = nil }
            }
        ) { EmptyView() }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    /// 판정할 줄: 보이는 줄 중 쓰는 줄이 아닌 것. 연필은 빈 줄 · 넣은 줄을 "빈 곳"으로 봐요 (긋지 않아요).
    private var pencilRows: [MealStrokeJudge.RowFrame] {
        judgeRows { $0.name.isEmpty || $0.isStored }
    }

    /// 수정테이프는 그은 줄 · 넣은 줄도 지워요. 빈 줄만 빼요 (⌫로).
    private var tapeRows: [MealStrokeJudge.RowFrame] {
        judgeRows { $0.name.isEmpty }
    }

    private func judgeRows(blank: (ShoppingItem) -> Bool) -> [MealStrokeJudge.RowFrame] {
        items.compactMap { item in
            guard editing != .item(item.id), let frame = rowFrames.frames[item.id] else { return nil }
            guard viewport.isEmpty || viewport.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return nil }
            return MealStrokeJudge.RowFrame(id: item.id, name: frame, isBlank: blank(item))
        }
    }

    private func pencilEnded(_ stroke: [CGPoint]) -> Bool {
        switch MealStrokeJudge.judgePencil(stroke: stroke, rows: pencilRows) {
        case .struck(let ids):
            markBought(ids)
            return true
        case .missedEmpty:
            show(ShoppingToast(message: Self.pencilEmptyHint, icon: .ds(.pencil)))
        case .tooShort:
            show(ShoppingToast(message: Self.pencilShortHint, icon: .ds(.pencil)))
        case .noStroke:
            break
        }
        return false
    }

    /// 테이프 끝이 움직였어요: 줄 띠 안이면 그 줄의 테이프 자리를 늘려 두고(시작점 ~ 끝), 글자 폭 절반 이상 한 번에 지나간 줄은
    /// 흐리게 해 두었다가 손을 뗄 때 지워요 (명세 3-6). 흰 띠는 지워지는 줄(판정된 줄)에만 보여요 — 그냥 지나간 줄엔 안 그려요
    /// (2026-12-14 휴대폰 피드백 "수정할 곳만 수정테이프 지나가는 자리가 보여야함").
    private func tapeMoved(_ point: CGPoint) {
        let rows = tapeRows
        let current = rows.first(where: { !$0.isBlank && MealStrokeJudge.band(of: $0).contains(CGPoint(x: $0.name.midX, y: point.y)) })
        if let row = current {
            var mark = tapeMarks[row.id] ?? ShoppingTapeMark(y: row.name.midY, minX: point.x, maxX: point.x)
            mark.minX = min(mark.minX, point.x)
            mark.maxX = max(mark.maxX, point.x)
            mark.y = row.name.midY
            tapeMarks[row.id] = mark.clamped(nameMinX: row.name.minX,
                                             columnMaxX: ShoppingTapeMark.nameColumnMaxX(receiptMaxX: viewport.maxX))
        }
        for id in tapeTracker.move(to: point, rows: rows) where !tapeJudged.contains(id) {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { tapeJudged.append(id) }
        }
    }

    private func tapeEnded() {
        let ids = tapeJudged
        tapeTracker = MealStrokeJudge.PassTracker()
        tapeJudged = []
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { tapeMarks = [:] }
        delete(ids)
    }

    /// 흰 테이프 띠 (결정 12-13 값): 높이 20 · 모서리 2 · `primitive/white` · 테두리 1 `semantic/border/default` · 그림자 없음.
    private var tapeLayer: some View {
        ZStack(alignment: .topLeading) {
            ForEach(ShoppingTapeMark.shownIDs(marks: tapeMarks, judged: tapeJudged), id: \.self) { id in
                if let mark = tapeMarks[id] {
                    RoundedRectangle(cornerRadius: DSRadius.s0_5)
                        .fill(DSColor.Primitive.white)
                        .overlay {
                            RoundedRectangle(cornerRadius: DSRadius.s0_5)
                                .strokeBorder(DSColor.Border.default, lineWidth: DSBorderWidth.s1)
                        }
                        .frame(width: max(mark.maxX - mark.minX, DSSize.s5), height: ShoppingTapeMark.height)
                        .offset(x: min(mark.minX, ShoppingTapeMark.nameColumnMaxX(receiptMaxX: viewport.maxX) - max(mark.maxX - mark.minX, DSSize.s5))
                                    - layerOrigin.x,
                                y: mark.y - ShoppingTapeMark.height / 2 - layerOrigin.y)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { layerOrigin = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 토스트

    private var hostedToast: HostedToast? {
        guard let toast else { return nil }
        return HostedToast(id: toast.id, message: toast.message, icon: toast.icon?.itemIcon,
                           actionTitle: toast.undo.isEmpty ? nil : "실행취소",
                           action: toast.undo.isEmpty ? nil : { undo(toast) },
                           // 쓰는 중(키보드 위)엔 식단표와 같은 규칙으로 키보드 위 8 — 장보기는 키보드 위 띠가 없어요.
                           keyboardBottom: editing != nil ? HostedToast.keyboardGap() : nil,
                           tabBarShown: true)
    }

    private func show(_ new: ShoppingToast) {
        withAnimation(.snappy(duration: 0.25)) { toast = new }
        Toast.announce(new.message)
    }

    /// 툴팁 ① 위 끝: 첫 줄(28) 아래 8 띄워서 36 (Figma `736:37244` 툴팁 y 294, 디자인 재확인 R1).
    static var firstTooltipTop: CGFloat { ReceiptColumns.rowHeight + DSSpacing.s2 }

    /// `정리` 알약(40)의 누르는 자리를 44로 — 사방 2.
    static var tidyHitOutset: CGFloat { (DSSize.s11 - DSSize.s10) / 2 }

    /// 첫 줄 안내 글자 — 키보드가 있든 없든 Body Large 18/28 (결정 d3c3aa0).
    static var placeholderFont: DSTextStyle { DSFont.bodyLarge }

    static let pencilEmptyHint = "산 재료에만 쭉 그어 주세요!"
    static let pencilShortHint = MealPlanView.pencilShortHint
    static let boughtLockedMessage = "산 재료는 고칠 수 없어요"
    static var pageFullMessage: String {
        "한 주에 \(CountText.count(ShoppingStore.maxItemsPerWeek, "개까지")) 적을 수 있어요."
    }

    static func boughtMessage(count: Int) -> String {
        count == 1 ? "재료를 샀어요." : "재료 \(CountText.count(count, "개를")) 샀어요."
    }

    static func deletedMessage(count: Int) -> String {
        count == 1 ? "재료를 삭제했어요." : "재료 \(CountText.count(count, "개를")) 삭제했어요."
    }

    static func tidyMessage(count: Int) -> String {
        "재료 \(CountText.count(count, "개를")) 내 주방에 넣었어요."
    }

    /// 담기 토스트 (`1678:28345`): "n개를 추가했어요." — 99개가 차서 못 넣은 게 있으면 다음 줄에 이어서.
    static func addedMessage(count: Int, skipped: Int) -> String {
        let extra = skipped > 0
            ? "\(CountText.count(ShoppingStore.maxItemsPerWeek, "개가")) 다 차서 \(CountText.count(skipped, "개는")) 못 옮겼어요."
            : ""
        return Toast.sentences(["\(CountText.count(count, "개를")) 추가했어요.", extra])
    }

    // MARK: 동작

    private func openSheet() {
        advanceTooltip()
        openSwipe = nil
        if editing != nil { endEditing() }
        showsSheet = true
    }

    private func addFromSheet(_ keys: [String]) {
        guard !keys.isEmpty else { return }
        let result = (try? store.addIngredients(keys)) ?? ShoppingStore.AddResult(insertedIDs: [], skipped: keys.count)
        if !result.insertedIDs.isEmpty {
            arrivalLit = false
            arrival = MealArrival(ids: result.insertedIDs, scrolls: true)
            show(ShoppingToast(message: Self.addedMessage(count: result.insertedIDs.count, skipped: result.skipped),
                               icon: .cart, undo: result.insertedIDs.map { .inserted($0) }))
        } else if result.skipped > 0 {
            show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
        }
    }

    /// `정리・n` — 바로 넣지 않고 시트에서 골라요 (4-6, 결정 2026-12-27 · 28).
    private func openTidySheet() {
        advanceTooltip()
        openSwipe = nil
        if editing != nil { endEditing() }
        guard tidySheet == nil, tidyDialog == nil, !asksAfterTidySheet else { return }
        tidySheet = UUID()
    }

    /// 시트의 줄 — 산 재료(아직 안 넣은 것), 장보기 목록에 보이는 순서.
    private var tidyRows: [TidySheetState.Row] {
        displayItems.filter(ShoppingStore.canTidy).map { item in
            TidySheetState.Row(id: item.id, name: item.name, category: categoryName(item),
                               needsCompartment: ShoppingStore.compartment(of: item) == nil)
        }
    }

    private var tidySheetInitial: TidySheetState.Initial {
        #if DEBUG
        DebugLaunchOptions.tidySheetInitial
        #else
        .init()
        #endif
    }

    /// 시트에서 고른 칸을 바로 저장해요 — 시트를 닫아도, 정리를 되돌려도 남아요. 저장했으면 분류 글자.
    private func assignTidyCompartment(_ id: UUID, _ choice: CompartmentPickerState.Choice) -> String? {
        guard tidySheet != nil, let space = SpaceKey(rawValue: choice.group),
              (try? store.assignTidyCompartment(id, space: space, compartment: choice.option)) == true else { return nil }
        return spaceName(space)
    }

    /// 시트의 `n개 정리하기` · `모두 정리하기`. 두 번 눌러도 한 번만.
    private func tidy(ids: [UUID]) {
        guard tidySheet != nil, !ids.isEmpty else { return }
        tidyIDs = ids
        if store.tidyQuestions(ids: ids).isEmpty {
            finishTidy(answers: [:])
        } else {
            asksAfterTidySheet = true
        }
        tidySheet = nil
    }

    /// 시트가 다 내려간 뒤 "이 재료는 어디에 옮길까요?". 그사이 물을 게 없어졌으면 바로 정리해요.
    private func askAfterTidySheet() {
        guard asksAfterTidySheet else { return }
        asksAfterTidySheet = false
        if let dialog = TidyDialogState(questions: store.tidyQuestions(ids: tidyIDs)) {
            tidyDialog = dialog
        } else {
            finishTidy(answers: [:])
        }
    }

    private func finishTidy(answers: [UUID: ShoppingStore.TidyChoice], skipUnanswered: Bool = false) {
        guard let result = try? store.tidy(ids: tidyIDs, answers: answers, skipUnanswered: skipUnanswered), result.count > 0 else { return }
        show(ShoppingToast(message: Self.tidyMessage(count: result.count), icon: .ds(.checkCircle),
                           undo: [.tidied(result)]))
    }

    // MARK: 정리 얼럿 (결정 2026-12-19, 시안 `장보기/메인/재료입력완료_정리_칸확인` 1775:34266)
    // 화면은 기존 DS `Dialog` 임시 연결 — Dialog에 Content Slot이 들어오면 회색 카드로 맞춰요. 문구는 여기 한 곳에.

    /// 제목 — 모든 장 같은 문구, 끝에 쪽 번호 (`TidyDialogState.title`).
    static let tidyTitle = TidyDialogState.baseTitle
    static let tidyFromLabel = "원래 칸"
    static let tidyToLabel = "바꾼 칸"
    static let tidyMoveTitle = "바꾼 칸으로 옮기기"
    static let tidyKeepTitle = "원래 칸에 두기"

    /// 카드의 자리 글자 `공간>칸` (예: `냉장>음료`).
    static func tidyPlaceText(space: String, compartment: String) -> String {
        "\(space)>\(compartment)"
    }

    private func placeText(_ place: ShoppingStore.TidyQuestion.Place) -> String {
        let compartment = compartmentName(place.compartment, in: place.space)
            ?? IngredientCatalog.bundled.space(place.space.rawValue)?.compartments.first { $0.key == place.compartment }?.name
            ?? place.compartment
        return Self.tidyPlaceText(space: spaceName(place.space), compartment: compartment)
    }

    private func tidyDialogView(_ state: TidyDialogState) -> some View {
        let card = state.card
        // Figma `Dialog` `Content` Slot(1857:37403)에 회색 카드 + 쪽 점 (시안 `장보기 indicator` 1791:36614).
        return Dialog(message: state.title, primaryTitle: Self.tidyMoveTitle, primaryIcon: .arrowCurl,
                      secondaryTitle: Self.tidyKeepTitle,
                      onPrimary: { chooseTidy(.move) }, onSecondary: { chooseTidy(.keep) }) {
            TidyMoveCard(name: card.name, from: placeText(card.from), to: placeText(card.to), dots: state.dots) {
                tidyIllustration(card)
            }
        }
            .id(card.id)
            .gesture(DragGesture(minimumDistance: 20).onEnded { value in
                if value.translation.width > 60, abs(value.translation.height) < value.translation.width { tidyGoBack() }
            })
            .accessibilityAction(named: "앞 재료") { tidyGoBack() }
    }

    /// 카드 재료 그림 — 긴 변 32. 앱에 없는 재료는 Figma `Illust/Ingredient/Etc` (32×16, 시안 1791:36614).
    private func tidyIllustration(_ card: TidyDialogState.Card) -> some View {
        let (asset, cell) = Self.tidyIllustrationAsset(ingredientKey: card.ingredientKey)
        return IngredientIllustration(name: card.name, assetName: asset, cell: cell,
                                      fitSide: TidyMoveCard<EmptyView>.illustrationSide)
    }

    /// 카드 그림 에셋과 칸 크기: 앱 재료면 그 재료, 아니면 Etc 그림.
    static func tidyIllustrationAsset(ingredientKey: String?,
                                      catalog: IngredientCatalog = .bundled) -> (String, ShelfCellSize) {
        if let ingredient = ingredientKey.flatMap({ catalog.ingredient(forKey: $0) }) {
            return (ingredient.key, ShelfCellSize(width: ingredient.cellWidth, height: ingredient.cellHeight))
        }
        return (IngredientCatalog.Unknown.assetName,
                ShelfCellSize(width: IngredientCatalog.Unknown.cellWidth, height: IngredientCatalog.Unknown.cellHeight))
    }

    private func chooseTidy(_ choice: ShoppingStore.TidyChoice) {
        guard var state = tidyDialog else { return }
        state.choose(choice)
        if state.isFinished {
            tidyDialog = nil
            finishTidy(answers: state.answers)
        } else {
            tidyDialog = state
        }
    }

    /// 정리 얼럿을 중간에 닫기 — 어두운 곳 누르기 · VoiceOver 닫기 (결정 2026-12-22, 사용자 "벌써 정리 한 건 반영 하게끔"
    /// + 답 안 한 장은 "장보기에 남기기"). 답한 장 · 묻지 않는 줄은 정리하고 토스트(실행취소 포함)는 끝까지 고른 때와 같아요.
    /// 답 안 한 줄은 장보기에 남고, 다음 `정리` 때 그 줄만 1쪽부터 다시 물어요.
    private func dismissTidy() {
        guard let state = tidyDialog else { return }
        tidyDialog = nil
        finishTidy(answers: state.answers, skipUnanswered: true)
    }

    private func tidyGoBack() {
        guard var state = tidyDialog else { return }
        state.goBack()
        tidyDialog = state
    }

    private func toggleSort() {
        advanceTooltip()
        openSwipe = nil
        if editing != nil { endEditing() }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { sortRaw = sortOrder.toggled.rawValue }
        AccessibilityNotification.Announcement(sortOrder.spokenName).post()
    }

    private func startNew() {
        advanceTooltip()
        openSwipe = nil
        guard !isFull else { show(ShoppingToast(message: Self.pageFullMessage, icon: nil)); return }
        if editing != nil { commit() }
        guard !ShoppingStore.isFull(store.items(inWeekOf: now)) else { return }
        edit(.new, name: "", picked: nil)
    }

    private func rowTapped(_ item: ShoppingItem, x: CGFloat) {
        advanceTooltip()
        if closeSwipe() { return }
        if item.name.isEmpty, editing != .item(item.id), ShoppingStore.itemCount(items) >= ShoppingStore.maxItemsPerWeek {
            if editing != nil { endEditing() }
            show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
            return
        }
        let action = MealStrokeJudge.rowTap(x: max(0, x), contentEnd: rowFrames.frames[item.id]?.width ?? 0,
                                            isBlank: item.name.isEmpty, keyboardUp: editing != nil)
        switch action {
        case .edit: startEditing(item)
        case .dismiss: tapBlank()
        }
    }

    private func startEditing(_ item: ShoppingItem) {
        guard !item.isBought else {
            if editing != nil { endEditing() }
            show(ShoppingToast(message: Self.boughtLockedMessage, icon: .ds(.pencil)))
            return
        }
        if editing != nil { commit() }
        edit(.item(item.id), name: item.name, picked: item.ingredientKey)
    }

    @discardableResult
    private func edit(_ target: EditTarget, name: String, picked: String?, cursor: Int? = nil) -> MealEditorReset {
        editing = target
        draft = name
        pickedKey = picked
        suggestionsDismissedFor = name.isEmpty ? nil : name
        editorReset = editorReset.next(text: name, cursor: cursor)
        return editorReset
    }

    /// 추천 목록에서 골랐어요: 그 재료 이름 · 키로 줄을 채우고 커서는 줄 끝 (다음 줄로 넘어가지 않아요 — 결정 17).
    private func pick(_ ingredient: IngredientCatalog.Ingredient) {
        pickedKey = ingredient.key
        draft = ingredient.name
        suggestionsDismissedFor = ingredient.name
        editorReset = editorReset.next(text: ingredient.name)
    }

    private func tapBlank() {
        advanceTooltip()
        if closeSwipe() { return }
        if editing != nil { endEditing() } else { startNew() }
    }

    private func focusChanged(_ focused: Bool) {
        guard !focused else { return }
        DispatchQueue.main.async {
            if !MealLineField.isAnyFieldFocused, editing != nil { endEditing() }
        }
    }

    private var editingItem: ShoppingItem? {
        guard case .item(let id) = editing else { return nil }
        // `items`(Query)는 다음 그리기에서야 바뀌어서, 막 저장한 줄도 찾게 저장소에서 바로 봐요 (화면이 사라질 때 저장).
        return store.item(id: id)
    }

    /// 보이는 순서에서 쓰는 줄 바로 윗줄 (새 줄이면 마지막 줄).
    private var previousItem: ShoppingItem? {
        let shown = displayItems
        switch editing {
        case .new: return shown.last
        case .item(let id):
            guard let index = shown.firstIndex(where: { $0.id == id }), index > 0 else { return nil }
            return shown[index - 1]
        case nil: return nil
        }
    }

    /// return — 식단표와 같은 메모장 규칙(항상 줄바꿈 · 가운데면 두 줄로). 분류별 보기에서는 새 줄이 맨 아래 (미정 18 C).
    private func submit(selection: Range<Int>) -> MealEditorReset? {
        advanceTooltip()
        guard editing != nil else { return nil }
        let others = items.filter { editing != .item($0.id) }
        let current = ShoppingStore.normalizedName(draft).isEmpty ? 0 : 1
        let action = MealLineEditing.returnPressed(current: .init(name: draft, weekday: nil), selection: selection,
                                                   dishCount: ShoppingStore.itemCount(others) + current,
                                                   lineCount: others.count + 1)
        let byCategory = sortOrder == .category
        switch (editing, action) {
        case (.new, .newLineBelow):
            guard (try? store.add(name: draft, pickedKey: pickedKey)) != nil else { return nil }
            if ShoppingStore.isFull(store.items(inWeekOf: now)) {
                show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
                endEditing()
                return nil
            }
            return edit(.new, name: "", picked: nil)
        case (.item, .newLineBelow):
            guard let item = editingItem else { return nil }
            try? store.update(item, name: draft, pickedKey: pickedKey)
            if ShoppingStore.isFull(store.items(inWeekOf: now)) {
                show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
                return nil
            }
            guard let inserted = try? store.add(name: "", after: byCategory ? nil : item) else { return nil }
            return edit(.item(inserted.id), name: "", picked: nil)
        case (.new, .split(let upper, let lower)):
            guard let saved = try? store.add(name: upper, pickedKey: pickedKey),
                  let inserted = try? store.add(name: lower, after: byCategory ? nil : saved) else { return nil }
            return edit(.item(inserted.id), name: inserted.name, picked: inserted.ingredientKey, cursor: 0)
        case (.item, .split(let upper, let lower)):
            guard let item = editingItem else { return nil }
            try? store.update(item, name: upper, pickedKey: pickedKey)
            guard let inserted = try? store.add(name: lower, after: byCategory ? nil : item) else { return nil }
            return edit(.item(inserted.id), name: inserted.name, picked: inserted.ingredientKey, cursor: 0)
        case (_, .keep):
            saveDraftInPlace()
            show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
            return nil
        case (nil, _):
            return nil
        }
    }

    /// ⌫ 맨 앞 — 메모장 규칙 (빈 줄 지우기 · 윗줄과 합치기). 분류별 보기에서는 윗줄과 합치지 않아요 (미정 18 C).
    private func backspaceAtStart() -> MealEditorReset? {
        let previous = previousItem
        var action = MealLineEditing.backspaceAtStart(
            current: .init(name: draft, weekday: nil),
            previous: previous.map { .init(name: $0.name, weekday: nil, isDone: $0.isBought) })
        if sortOrder == .category {
            switch action {
            case .mergeIntoPrevious: action = .none
            case .deleteLine: action = .deleteLineAndClose
            default: break
            }
        }
        switch action {
        case .none, .removeTag:
            return nil
        case .deleteLineAndClose:
            if let current = editingItem { _ = try? store.delete(current) }
            _ = try? store.clearBlankRows(inWeekOf: now)
            editing = nil
            draft = ""
            pickedKey = nil
            return nil
        case .deleteLine:
            guard let previous else { return nil }
            if let current = editingItem { _ = try? store.delete(current) }
            return edit(.item(previous.id), name: previous.name, picked: previous.ingredientKey)
        case .mergeIntoPrevious(let name, _, let cursor):
            guard let previous else { return nil }
            if let current = editingItem { _ = try? store.delete(current) }
            try? store.update(previous, name: name)
            return edit(.item(previous.id), name: name, picked: previous.ingredientKey, cursor: cursor)
        }
    }

    /// 쓰던 줄 저장. 저장한 줄 id (새 줄을 안 만들었으면 nil).
    @discardableResult
    private func commit() -> UUID? {
        guard let editing else { return nil }
        switch editing {
        case .new:
            guard !ShoppingStore.normalizedName(draft).isEmpty else { return nil }
            guard let added = try? store.add(name: draft, pickedKey: pickedKey) else {
                show(ShoppingToast(message: Self.pageFullMessage, icon: nil))
                return nil
            }
            return added.id
        case .item(let id):
            if let item = editingItem { try? store.update(item, name: draft, pickedKey: pickedKey) }
            return id
        }
    }

    /// 화면을 열 때(앱을 다시 켤 때 · 탭을 열 때) 쓰는 줄이 없으면, 지난번에 남은 빈 줄을 정리해요 (QA B2).
    /// 글자를 다 지운 채 앱이 뒤로 가면 `saveDraftInPlace`가 빈 줄을 그대로 저장해요 — 돌아와 이어 쓸 수 있게.
    /// 그대로 앱이 꺼지면 키보드를 닫을 때의 정리(`endEditing`)가 안 일어나니 여기서 같은 규칙(`clearBlankRows`)으로 지워요.
    @discardableResult
    static func clearLeftoverBlankRows(store: ShoppingStore, now: Date, editing: Bool) -> Int {
        guard !editing else { return 0 }
        return (try? store.clearBlankRows(inWeekOf: now)) ?? 0
    }

    private func saveDraftInPlace() {
        guard let editing else { return }
        let current: ShoppingItem?
        switch editing {
        case .new: current = nil
        case .item: guard let item = editingItem else { return }; current = item
        }
        guard let saved = try? store.saveDraft(current, name: draft, pickedKey: pickedKey) else { return }
        if editing == .new { self.editing = .item(saved.id) }
    }

    /// 저장하고 키보드를 닫아요. 글자를 다 지운 줄 · 비워 둔 줄은 이때 정리해요 (결정 2026-12-14, 식단표 `endEditing`처럼) —
    /// 그 줄을 저장한 거였으면 nil을 돌려줘요.
    @discardableResult
    private func endEditing() -> UUID? {
        var saved = commit()
        if (try? store.clearBlankRows(inWeekOf: now)) ?? 0 > 0, let id = saved, store.item(id: id) == nil { saved = nil }
        editing = nil
        draft = ""
        pickedKey = nil
        suggestionsDismissedFor = nil
        return saved
    }

    private func revealEditor(_ scroller: ScrollViewProxy, animated: Bool = true) {
        guard editing != nil else { return }
        DispatchQueue.main.async {
            guard editing != nil else { return }
            if animated {
                withAnimation(.easeOut(duration: 0.2)) { scroller.scrollTo(Line.editor.id) }
            } else {
                scroller.scrollTo(Line.editor.id)
            }
        }
    }

    /// 샀어요 — 연필 · 줄 밀기 `샀음` · VoiceOver "샀어요"가 모두 이 길 (토스트 + 실행취소).
    private func markBought(_ ids: [UUID], in source: [ShoppingItem]? = nil) {
        var done: [UUID] = []
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for item in source ?? items where ids.contains(item.id) && !item.isBought && !item.name.isEmpty && !item.isStored {
                guard (try? store.setBought(item, true)) != nil else { continue }
                done.append(item.id)
            }
        }
        guard !done.isEmpty else { return }
        show(ShoppingToast(message: Self.boughtMessage(count: done.count), icon: .ds(.pencil),
                           undo: done.map { .bought($0) }))
    }

    /// VoiceOver "샀어요" / "안 산 걸로" (넣은 줄은 동작 없음).
    private func toggleBought(_ item: ShoppingItem) {
        if item.isBought {
            unmarkBought(item)
            AccessibilityNotification.Announcement("안 산 걸로 바꿨어요").post()
        } else {
            markBought([item.id])
        }
    }

    /// 안 산 걸로 — VoiceOver "안 산 걸로" · 체크 칸 `[●]` 누르기 (토스트 없음).
    private func unmarkBought(_ item: ShoppingItem) {
        unmarkBought([item])
    }

    /// 안 산 걸로 (여럿) — 남아 있는 "샀어요" 토스트가 이 줄들을 되돌리는 거면 바로 내려요 (QA B4).
    private func unmarkBought(_ targets: [ShoppingItem]) {
        let ids = targets.map(\.id)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for item in targets { _ = try? store.setBought(item, false) }
            if Self.toastCovers(toast, unbought: ids) { toast = nil }
        }
    }

    /// 토스트 실행취소가 되돌릴 "샀어요" 줄 중 하나라도 이미 안 산 걸로 돌렸나요.
    static func toastCovers(_ toast: ShoppingToast?, unbought ids: [UUID]) -> Bool {
        guard let toast else { return false }
        return toast.undo.contains { if case .bought(let id) = $0 { ids.contains(id) } else { false } }
    }

    /// 쓰는 줄 자신의 체크 칸 (QA B3) — 저장 · 키보드 닫은 뒤 그 줄을 샀어요 (다른 줄과 같은 길 · 토스트).
    /// 쓰던 글자가 비면 빈 줄이라 체크 안 해요 (`markBought`가 빈 줄을 건너뛰어요).
    private func editorCheckTapped() {
        advanceTooltip()
        guard let saved = endEditing() else { return }
        markBought([saved], in: store.items(inWeekOf: now))
    }

    /// 목록 머리 체크 칸 — 모두 샀어요(`markBought` 한 번, 토스트 하나 · 실행취소 하나) / 모두 안 산 걸로(토스트 없음).
    /// 대상이 없으면 아무 일 없음 (탭은 머리가 흡수 — 새 줄 쓰기가 열리지 않아요).
    private func headerCheckTapped() {
        advanceTooltip()
        if closeSwipe() { return }
        if editing != nil { endEditing() }
        // 방금 저장한 줄까지 보려고 저장소에서 다시 읽어요 (@Query는 다음 그리기에 바뀌어요).
        let current = store.items(inWeekOf: now)
        switch Self.headerCheckAction(current) {
        case .buyAll(let ids): markBought(ids, in: current)
        case .unbuyAll(let ids):
            unmarkBought(current.filter { ids.contains($0.id) })
        case nil: break
        }
    }

    /// 체크 칸 누르기 — 샀어요는 연필 · `샀음`과 같은 길(`markBought`), 되돌리기는 VoiceOver "안 산 걸로"와 같은 길.
    private func checkTapped(_ id: UUID) {
        advanceTooltip()
        if closeSwipe() { return }
        if editing != nil { endEditing() }
        // 키보드를 닫으며 빈 줄을 정리했을 수 있어 저장소에서 다시 찾아요 (@Query는 다음 그리기에 바뀌어요).
        guard let item = store.item(id: id) else { return }
        switch Self.checkTapAction(item) {
        case .buy: markBought([id])
        case .unbuy: unmarkBought(item)
        case nil: break
        }
    }

    /// 지우기 — 수정테이프 · 줄 밀기 `삭제` · VoiceOver "삭제" (토스트 하나 + 한 번에 실행취소). 내 주방 재료는 그대로.
    private func delete(_ ids: [UUID]) {
        guard !ids.isEmpty else { return }
        var removed: [ShoppingUndo] = []
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for id in ids {
                guard let item = items.first(where: { $0.id == id }), let gone = try? store.delete(item) else { continue }
                if editing == .item(id) { editing = nil }
                // 줄 자리(`rowFrames`)는 여기서 지우지 않아요 — 바로 실행취소하면 같은 줄이 자리를 다시 재지 않아 연필 · 수정테이프가 안 먹어요 (`RowFrameBox.remove`).
                removed.append(.deleted(gone))
            }
        }
        guard !removed.isEmpty else { return }
        show(ShoppingToast(message: Self.deletedMessage(count: removed.count), icon: .ds(.trash), undo: removed))
    }

    private func undo(_ current: ShoppingToast) {
        if current.undo.contains(where: { if case .inserted = $0 { true } else { false } }) {
            arrival = nil
            arrivalLit = false
        }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            ShoppingUndo.undoAll(current.undo, in: store)
            toast = nil
        }
    }

    // MARK: 담기 도착 강조 (식단표 담기와 같은 값 — `MealArrivalHighlight`)

    private func runArrival(_ scroller: ScrollViewProxy) async {
        guard let current = arrival else { return }
        let timing = MealArrivalHighlight.self
        try? await Task.sleep(for: .seconds(timing.scrollDelay + 0.3)) // 시트가 내려가는 동안
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        if editing == nil, let target = displayItems.first(where: { current.ids.contains($0.id) })?.id {
            withAnimation(reduceMotion ? nil : .easeOut(duration: timing.scrollDuration)) {
                scroller.scrollTo(target.uuidString, anchor: .center)
            }
        }
        try? await Task.sleep(for: .seconds(timing.startDelay))
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        withAnimation(timing.animation(on: true, reduceMotion: reduceMotion)) { arrivalLit = true }
        try? await Task.sleep(for: .seconds(timing.visibleDuration(reduceMotion: reduceMotion)))
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        withAnimation(timing.animation(on: false, reduceMotion: reduceMotion)) { arrivalLit = false }
        try? await Task.sleep(for: .seconds(reduceMotion ? 0 : timing.fadeOut))
        if arrival?.token == current.token { arrival = nil }
    }

    @ViewBuilder
    private func arrivalMark(_ item: ShoppingItem) -> some View {
        if let arrival, arrival.ids.contains(item.id) {
            MealArrivalMark(name: item.name)
                .opacity(arrivalLit ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: 지난주 가져오기 (4-7) — 자리만

    /// 새 주에 처음 열 때 이번 주가 비고 지난주에 남은 줄이 있으면 '지난주에 못 산 재료' 시트를 띄울 자리.
    /// 시트 화면(체크 목록 줄)은 새 컴포넌트라 디자인 · 사용자 OK 뒤에 만들어요 — 지금은 데이터(`ShoppingStore.importLastWeek`)만 있어요.
    private func checkLastWeekImport() {
        guard !ShoppingImportSheetDismissal().isDismissed(weekKey: weekKey), store.canImportLastWeek(now: now) else { return }
        // TODO(장보기 2차): 체크 목록 줄 + 시트 화면이 생기면 여기서 띄워요.
    }

    #if DEBUG
    private func applyDebugState() {
        if DebugLaunchOptions.opensShoppingSheet { showsSheet = true }
        if DebugLaunchOptions.opensShoppingTidy {
            tidyIDs = items.filter(ShoppingStore.canTidy).map(\.id)
            tidyDialog = TidyDialogState(questions: store.tidyQuestions(ids: tidyIDs))
            for _ in 1..<max(DebugLaunchOptions.tidyPage ?? 1, 1) { chooseTidy(.keep) }
        }
        if DebugLaunchOptions.opensTidySheet { openTidySheet() }
        if let index = DebugLaunchOptions.shoppingPickerRow, displayItems.indices.contains(index) {
            openPicker(displayItems[index].id)
        }
        if let open = DebugLaunchOptions.shoppingSwipeOpen, displayItems.indices.contains(open.index) {
            openSwipe = OpenSwipe(id: displayItems[open.index].id, edge: open.leading ? .leading : .trailing)
        }
        if let target = DebugLaunchOptions.shoppingEdit {
            let draftText = DebugLaunchOptions.shoppingDraft ?? ""
            if target == "new" {
                edit(.new, name: draftText, picked: nil)
            } else if let index = Int(target), displayItems.indices.contains(index) {
                edit(.item(displayItems[index].id), name: draftText, picked: nil)
            }
            suggestionsDismissedFor = nil
        }
    }
    #endif
}

/// VoiceOver 분류 동작 ("분류 고르기" / "냉장, 분류 바꾸기") — 이름 있는 · 안 산 줄만.
private struct PickerAction: ViewModifier {
    let name: String?
    let open: () -> Void

    func body(content: Content) -> some View {
        if let name {
            content.accessibilityAction(named: name, open)
        } else {
            content
        }
    }
}

/// VoiceOver "샀어요" / "안 산 걸로" 동작 — 넣은 줄 · 빈 줄엔 없어요.
private struct BoughtAction: ViewModifier {
    let item: ShoppingItem
    let toggle: () -> Void

    func body(content: Content) -> some View {
        if item.isStored || item.name.isEmpty {
            content
        } else {
            content.accessibilityAction(named: item.isBought ? "안 산 걸로" : "샀어요", toggle)
        }
    }
}

/// 테이프 띠 한 줄 (`.global`).
struct ShoppingTapeMark: Equatable {
    /// 띠 높이 20 (결정 12-13).
    static let height: CGFloat = DSSize.s5

    /// 그릴 띠: 지워지는 줄(글자 폭 절반 이상 한 번에 지나가 판정된 줄)만, 판정된 순서로. 자리만 모아 둔 줄은 안 그려요.
    static func shownIDs(marks: [UUID: ShoppingTapeMark], judged: [UUID]) -> [UUID] {
        judged.filter { marks[$0] != nil }
    }

    /// 띠가 이름 앞 4부터 (Figma `재료입력완료_수정테이프_지우는중` `Tape Trail` x 77 = 이름 81 − 4).
    static let leadingOutset: CGFloat = DSSpacing.s1

    /// 이름 칸 오른쪽 끝 = 영수증 오른쪽 끝 − 안쪽 20 − 분류 칸 64 − 사이 8.
    @MainActor
    static func nameColumnMaxX(receiptMaxX: CGFloat) -> CGFloat {
        receiptMaxX - ReceiptPaper<EmptyView>.insets.trailing - ReceiptColumns.categoryWidth - ReceiptColumns.nameToCategory
    }

    var y: CGFloat
    var minX: CGFloat
    var maxX: CGFloat

    /// 그리는 띠: 이름 앞 4 ~ 이름 칸 오른쪽 끝 안에서만 (손가락이 체크 칸 · 분류 칸 위여도 안 나가요) — 결정 5db0522 Q6.
    func clamped(nameMinX: CGFloat, columnMaxX: CGFloat) -> ShoppingTapeMark {
        let lower = nameMinX - Self.leadingOutset
        let upper = max(lower, columnMaxX)
        var mark = self
        mark.minX = min(max(minX, lower), upper)
        mark.maxX = min(max(maxX, lower), upper)
        return mark
    }
}

/// 실행취소로 되돌릴 것 하나.
enum ShoppingUndo: Equatable {
    case deleted(ShoppingStore.RemovedItem)
    case bought(UUID)
    case inserted(UUID)
    case tidied(ShoppingStore.TidyResult)

    @MainActor
    static func undoAll(_ changes: [ShoppingUndo], in store: ShoppingStore) {
        for change in changes.reversed() {
            switch change {
            case .deleted(let removed): _ = try? store.restore(removed)
            case .bought(let id): if let item = store.item(id: id) { try? store.setBought(item, false) }
            case .inserted(let id): if let item = store.item(id: id) { _ = try? store.delete(item) }
            case .tidied(let result): try? store.undoTidy(result)
            }
        }
    }
}

/// 장보기 토스트 (명세 3-7). 시간은 앱 공통 `Toast.displayDuration`.
struct ShoppingToast: Equatable {
    enum Icon: Equatable {
        case ds(DSIcon)
        /// 장바구니 (`Icon/tab/cart_on` = 앱 `tab_shopping_on`) — 담기 토스트 (`1678:28345`).
        case cart

        var itemIcon: ItemIcon {
            switch self {
            case .ds(let icon): .icon(icon)
            case .cart: .image(Image("tab_shopping_on"))
            }
        }
    }

    let id = UUID()
    let message: String
    let icon: Icon?
    var undo: [ShoppingUndo] = []

    static func == (lhs: ShoppingToast, rhs: ShoppingToast) -> Bool { lhs.id == rhs.id }
}

#Preview("Shopping — 목록") {
    let container = Persistence.memoryContainer()
    KitchenSeeder.bootstrap(container.mainContext)
    let store = ShoppingStore(context: container.mainContext)
    for name in ["당근", "토마토", "사과", "밀가루 (박력분)", "굴소스"] { _ = try? store.add(name: name) }
    return ShoppingTab().modelContainer(container)
}

#Preview("Shopping — 빈 장") {
    ShoppingTab().modelContainer(Persistence.memoryContainer())
}
