import SwiftUI
import SwiftData
import DesignSystem

/// 식단표 탭 — 공책 한 장(이번 주)에 요리를 한 줄씩 적어요 (명세 `docs/features/meal-plan.md`, 1단계 공책 기본).
/// 주가 바뀌면 새 장이 되도록, 앱이 다시 앞으로 올 때 오늘 날짜로 다시 그려요.
struct MealPlanTab: View {
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        MealPlanView(now: now)
            .id(MealWeek.key(for: now))
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { now = .now }
            }
    }
}

/// 공책 화면 (Figma 빈 화면 `657:25264` · 키보드 `657:24662` · 툴팁 `657:23199` · 입력 중 `657:24954` · 목록 `175:9366`
/// · 새 주 가져오기 `1573:22976`).
///
/// 1단계에서 하는 것: 줄 쓰기 · 고쳐 쓰기 · 요일 고르기 · 카운터 · 스크롤 · 50줄 상한 · 첫 툴팁 · 지난주 가져오기 카드.
/// 하지 않는 것: 연필 긋기 · 지우개(2단계 — 연필 · 지우개는 그림만 놓아요, 누르거나 끌 수 없음), 요리 카드 고르기(3단계 — `+`는 지금 아무 일도 안 해요).
struct MealPlanView: View {
    let now: Date

    @Environment(\.modelContext) private var context
    @Query private var entries: [MealPlanEntry]

    /// 지금 쓰는 줄. `nil`이면 키보드 없음.
    @State private var editing: EditTarget?
    @State private var draft = ""
    @State private var draftWeekday: Int?
    @FocusState private var fieldFocused: Bool

    @State private var showsTooltip = false
    @AppStorage(MealPlanTooltipRecord.key) private var tooltipShown = false
    @State private var importDismissed = false
    @State private var importCardHeight: CGFloat = GuideCard<EmptyView, EmptyView, EmptyView>.minHeight

    enum EditTarget: Equatable {
        case new
        case entry(UUID)
    }

    /// Figma 값: 목록 안쪽 왼쪽 32 · 오른쪽 24 · 위 20, 줄 사이 16 (줄 28 + 16 = 공책 줄 간격 44).
    private enum Layout {
        static let listLeading: CGFloat = DSSpacing.s8
        static let listTrailing: CGFloat = DSSpacing.s6
        static let listTop: CGFloat = DSSpacing.s5
        static let rowSpacing: CGFloat = DSSpacing.s4
        /// 탭 바 · 연필에 가리지 않게 목록 아래에 더 두는 자리.
        static let listBottom: CGFloat = 200
        /// 화면 아래 끝에서 연필 · 지우개 · 가져오기 카드 아래 끝까지 (Figma 93 · 193 · 100).
        static let pencilBottom: CGFloat = 93
        static let eraserBottom: CGFloat = 193
        static let importCardBottom: CGFloat = 100
        /// Figma 툴팁 위 끝은 `+` 아래 끝에서 4, 오른쪽 끝은 화면 오른쪽에서 12.
        static let tooltipTop: CGFloat = DSSpacing.s2 + DSSize.s10 + DSSpacing.s1 // 위 바 안쪽 8 + `+` 40 + 4
        static let tooltipTrailing: CGFloat = DSSpacing.s3
        static let placeholder = "이번주에 할 요리가 떠올랐나요?"
        static let weekdayNames = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"]
    }

    init(now: Date) {
        self.now = now
        let key = MealWeek.key(for: now)
        _entries = Query(filter: #Predicate<MealPlanEntry> { $0.weekKey == key },
                         sort: [SortDescriptor(\.order), SortDescriptor(\.createdAt)])
    }

    private var store: MealPlanStore { MealPlanStore(context: context) }
    private var weekKey: String { MealWeek.key(for: now) }
    private var isFull: Bool { entries.count >= MealPlanStore.maxRowsPerWeek }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            notebook
        }
        .background(DSColor.Background.default)
        .overlay(alignment: .topTrailing) { tooltip }
        .overlay(alignment: .bottom) { dayPicker }
        .onAppear { importDismissed = MealImportCardDismissal().isDismissed(weekKey: weekKey) }
        .onChange(of: draft) { _, new in
            // 31번째 글자부터 막아요 (명세 10-20).
            if new.count > MealPlanStore.maxNameLength { draft = String(new.prefix(MealPlanStore.maxNameLength)) }
            if !new.isEmpty { showsTooltip = false }
        }
        .onChange(of: fieldFocused) { _, focused in
            guard !focused else { return }
            // return 뒤 다음 줄로 넘어갈 때 잠깐 포커스가 빠질 수 있어서, 한 박자 뒤에도 빠져 있으면 닫아요.
            DispatchQueue.main.async {
                if !fieldFocused, editing != nil { endEditing() }
            }
        }
    }

    // MARK: 위 바

    private var topBar: some View {
        TopBar {
            DateField(MealWeek.label(for: now), accessibilityLabel: MealWeek.accessibilityLabel(for: now))
        } trailing: {
            if !entries.isEmpty {
                ProgressCounter(done: entries.filter(\.isDone).count, total: entries.count)
            }
            // TODO(3단계): 요리 카드 고르기 화면을 열어요. 지금은 툴팁만 닫아요.
            IconButton(.plus, label: "요리 카드 고르기", style: .accent) {
                showsTooltip = false
            }
            .accessibilityHint("곧 만들어요")
        }
        .zIndex(1)
    }

    // MARK: 공책

    private var notebook: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Layout.rowSpacing) {
                    ForEach(entries) { entry in
                        if editing == .entry(entry.id) {
                            editorRow(prompt: nil)
                        } else {
                            row(entry)
                        }
                    }
                    if editing == .new {
                        editorRow(prompt: entries.isEmpty ? Layout.placeholder : nil)
                    } else if entries.isEmpty {
                        placeholderRow
                    } else if !isFull {
                        newLineRow
                    }
                    // 목록 아래 빈 곳: 누르면 쓰는 중이면 닫고(저장), 아니면 새 줄을 써요.
                    // 높이 = 화면에서 줄들이 쓰고 남은 만큼 (적어도 탭 바 · 연필 자리 `listBottom`).
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: blankHeight(viewport: proxy.size.height))
                        .contentShape(Rectangle())
                        .onTapGesture { tapBlank() }
                        .accessibilityHidden(true)
                }
                .padding(.leading, Layout.listLeading)
                .padding(.trailing, Layout.listTrailing)
                .padding(.top, Layout.listTop)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(alignment: .top) { NotebookPaper(.notebook) }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        // 연필 · 지우개 · 가져오기 카드는 화면 아래 끝 기준 (공책이 화면 아래 끝까지 닿은 다음에 얹어요).
        // 키보드가 올라와 있으면 숨겨요 (Figma에선 키보드가 덮어 안 보여요).
        .overlay(alignment: .bottomTrailing) {
            if editing == nil { bottomDecor }
        }
    }

    /// 목록 아래 빈 곳 높이. 줄 하나(이름 28 + 간격 16) = 공책 줄 간격 44.
    private func blankHeight(viewport: CGFloat) -> CGFloat {
        let lines = CGFloat(entries.count + 1)
        let used = Layout.listTop + lines * NotebookPaper.Notebook.lineSpacing
        return max(Layout.listBottom, viewport - used)
    }

    private func row(_ entry: MealPlanEntry) -> some View {
        MealRow(entry.name) {
            if let weekday = entry.weekday {
                Tag(Layout.weekdayNames[weekday - 1])
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { startEditing(entry) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(entry))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("두 번 탭하면 고쳐 써요")
        .accessibilityAction(named: "삭제") { delete(entry) }
    }

    private func rowLabel(_ entry: MealPlanEntry) -> String {
        var parts = [entry.name]
        if let weekday = entry.weekday { parts.append(Layout.weekdayNames[weekday - 1]) }
        if entry.isDone { parts.append("다 만들었어요") }
        return parts.joined(separator: ", ")
    }

    /// 빈 장 첫 줄 안내 (Figma `Round/Headline` 20/32, `text/placeholder`).
    private var placeholderRow: some View {
        Button { startNew() } label: {
            Text(Layout.placeholder)
                .dsFont(DSFont.headline)
                .foregroundStyle(DSColor.Text.placeholder)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: DSFont.headline.lineHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Layout.placeholder)
        .accessibilityHint("두 번 탭하면 요리를 적어요")
    }

    /// 목록 다음 빈 줄 — 누르면 새 줄을 써요. 보이는 건 공책 줄뿐이에요.
    private var newLineRow: some View {
        Button { startNew() } label: {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: DSSize.s11)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(height: MealRow<EmptyView>.height)
        .accessibilityLabel("새 요리 적기")
    }

    private func editorRow(prompt: String?) -> some View {
        TextField(text: $draft, prompt: prompt.map {
            Text($0).font(DSFont.headline.font).foregroundStyle(DSColor.Text.placeholder)
        }) {
            Text("요리 이름")
        }
        .dsFont(DSFont.bodyLarge)
        .foregroundStyle(DSColor.Text.primary)
        .tint(DSColor.Text.primary)
        .focused($fieldFocused)
        .submitLabel(.return)
        .autocorrectionDisabled()
        .onSubmit(submit)
        .frame(minHeight: prompt == nil ? MealRow<EmptyView>.height : DSFont.headline.lineHeight)
    }

    // MARK: 요일 고르기 · 툴팁 · 아래 그림

    @ViewBuilder
    private var dayPicker: some View {
        // Figma `657:24954`: 글자를 쓰기 시작하면 키보드 위 8에 떠요 (빈 줄에 커서만 있을 땐 없음).
        if editing != nil, fieldFocused, !draft.isEmpty || draftWeekday != nil {
            DayPicker(selection: $draftWeekday)
                .padding(.horizontal, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s2)
        }
    }

    @ViewBuilder
    private var tooltip: some View {
        if showsTooltip {
            Tooltip("요리가 떠오르지 않을 때는\n여기서!", icon: DSIcon.kitchenGloves.image,
                    arrowEdge: .top, arrowPosition: .trailing)
                // 말풍선 폭만큼만 차지해요 (꼬리 줄이 화면 폭으로 늘어나 말풍선이 가운데로 가지 않게).
                .fixedSize()
                .padding(.top, Layout.tooltipTop)
                .padding(.trailing, Layout.tooltipTrailing)
                .onTapGesture { showsTooltip = false }
                .transition(.opacity)
        }
    }

    private var showsImportCard: Bool {
        entries.isEmpty && !importDismissed && store.canImportLastWeek(now: now)
    }

    private var bottomDecor: some View {
        let cardShown = showsImportCard
        // 지우개는 카드와 겹치지 않게 카드 위 끝에서 4 위로 올려요 (Figma 193은 카드와 7pt 겹쳐요 — 사용자 요청: 겹치지 않게).
        let eraserBottom = cardShown
            ? max(Layout.eraserBottom, Layout.importCardBottom + importCardHeight + DSSpacing.s1)
            : Layout.eraserBottom
        return ZStack(alignment: .bottomTrailing) {
            // 1단계: 그림만 (누르거나 끌 수 없어요 — 2단계에서 긋기 · 지우기).
            StationeryTool(.pencil)
                .padding(.trailing, DSSpacing.s6)
                .padding(.bottom, Layout.pencilBottom)
                .allowsHitTesting(false)
            StationeryTool(.eraser)
                .padding(.trailing, DSSpacing.s6)
                .padding(.bottom, eraserBottom)
                .allowsHitTesting(false)
            if cardShown {
                importCard
                    .padding(.horizontal, DSSpacing.s5)
                    .padding(.bottom, Layout.importCardBottom)
            }
        }
        // 화면 전체를 채워 아래 끝(홈 인디케이터 자리까지)에서 재요.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    /// 지난주 요리 가져오기 카드 (Figma `1573:22976` 카드 `1574:24265`: 요정 · 문구 · 가져오기 · × 한 줄).
    private var importCard: some View {
        let count = store.pendingLastWeekEntries(now: now).count
        return GuideCard(actionPlacement: .trailing, closeLabel: "닫기", onClose: dismissImport) {
            FairyView(mouth: .closed, hopCount: 0)
        } message: {
            Text("지난주에 못 만든 요리가 \(count)개 있어요.")
                .accessibilityLabel("지난주에 못 만든 요리가 \(count)개 있어요")
        } action: {
            Button("가져오기", action: importLastWeek)
                .buttonStyle(TextButtonStyle(.tinted, size: .small))
                .accessibilityHint("못 만든 요리를 이번 주로 옮겨요")
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { importCardHeight = $0 }
    }

    // MARK: 동작

    private func startNew() {
        guard !isFull else { return }
        if editing != nil { commit() }
        guard entries.count < MealPlanStore.maxRowsPerWeek else { return }
        if entries.isEmpty, !tooltipShown {
            // 첫 방문 · 첫 입력 때 한 번만 (명세 10-17).
            tooltipShown = true
            showsTooltip = true
        }
        editing = .new
        draft = ""
        draftWeekday = nil
        focusField()
    }

    /// 입력 칸이 화면에 생긴 다음 박자에 포커스를 줘요 (같은 박자엔 칸이 아직 없어 무시될 수 있어요).
    private func focusField() {
        DispatchQueue.main.async { fieldFocused = true }
    }

    private func startEditing(_ entry: MealPlanEntry) {
        if editing != nil { commit() }
        showsTooltip = false
        editing = .entry(entry.id)
        draft = entry.name
        draftWeekday = entry.weekday
        focusField()
    }

    private func tapBlank() {
        showsTooltip = false
        if editing != nil {
            endEditing()
        } else {
            startNew()
        }
    }

    /// return: 저장하고 다음 빈 줄로. 빈 줄에서 return이면 닫아요 (명세 10-6).
    private func submit() {
        showsTooltip = false
        let isEmpty = MealPlanStore.normalizedName(draft) == nil
        if isEmpty, editing == .new {
            endEditing()
            return
        }
        commit()
        guard entries.count < MealPlanStore.maxRowsPerWeek else {
            endEditing()
            return
        }
        editing = .new
        draft = ""
        draftWeekday = nil
        fieldFocused = true
    }

    /// 쓰던 줄을 저장해요. 빈 이름이면 새 줄은 버리고, 고쳐 쓰던 줄은 원래대로 둬요.
    private func commit() {
        guard let editing else { return }
        switch editing {
        case .new:
            _ = try? store.add(name: draft, weekday: draftWeekday, at: .now)
        case .entry(let id):
            if let entry = entries.first(where: { $0.id == id }) {
                try? store.update(entry, name: draft, weekday: draftWeekday, at: .now)
            }
        }
    }

    /// 저장하고 키보드를 닫아요.
    private func endEditing() {
        commit()
        editing = nil
        draft = ""
        draftWeekday = nil
        fieldFocused = false
        showsTooltip = false
    }

    private func delete(_ entry: MealPlanEntry) {
        if editing == .entry(entry.id) { editing = nil }
        _ = try? store.delete(entry)
        AccessibilityNotification.Announcement("요리를 삭제했어요").post()
    }

    private func importLastWeek() {
        _ = try? store.importLastWeek(now: now)
    }

    private func dismissImport() {
        MealImportCardDismissal().dismiss(weekKey: weekKey)
        importDismissed = true
    }
}

#Preview("Meal Plan — 목록") {
    let container = Persistence.memoryContainer()
    let store = MealPlanStore(context: container.mainContext)
    for (index, name) in ["치킨샌드위치", "김치치즈밥", "고사리나물"].enumerated() {
        _ = try? store.add(name: name, weekday: index == 0 ? 1 : nil)
    }
    return MealPlanTab().modelContainer(container)
}

#Preview("Meal Plan — 빈 장") {
    MealPlanTab().modelContainer(Persistence.memoryContainer())
}
