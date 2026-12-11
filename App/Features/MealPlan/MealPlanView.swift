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
/// 1단계: 줄 쓰기 · 고쳐 쓰기 · 요일 고르기 · 카운터 · 스크롤 · 50줄 상한 · 첫 툴팁 · 지난주 가져오기 카드.
/// 2단계: 연필 긋기 · 지우개 문지르기 · 실행취소 토스트 · VoiceOver 동작 (Figma `657:25540` · `736:37985` · `657:22242` · `657:22603` · `663:25902`).
/// 하지 않는 것: 요리 카드 고르기(3단계 — `+`는 지금 아무 일도 안 해요), 모두 완료 축하(안내 카드가 오면).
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

    /// 줄 이름 글자 자리 (`.global`) — 연필 · 지우개 판정용. 바뀔 때마다 다시 그릴 필요가 없어서 관찰하지 않는 상자에 둬요.
    @State private var rowFrames = RowFrameBox()
    /// 공책이 보이는 자리 (`.global`) — 위 바 뒤로 스크롤된 줄은 판정에서 빼요.
    @State private var notebookViewport: CGRect = .zero
    @State private var rubTracker = MealStrokeJudge.RubTracker()
    /// 이번 지우개 끌기에서 바꾼 것 (손을 떼면 실행취소 토스트 하나로).
    @State private var eraseBatch: [MealUndo] = []
    @State private var toast: MealToast?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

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
        /// 토스트 아래 끝 ~ 화면 아래 끝 (Figma `663:25902` 토스트 y 709, 높이 52 → 874 − 761).
        static let toastBottom: CGFloat = 113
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
            // return = 줄바꿈 글자 → 지우고 저장 + 다음 줄 (세로 축 입력 칸, `editorRow` 참고). 붙여 넣은 줄바꿈도 같아요.
            if new.contains(where: \.isNewline) {
                draft = String(new.filter { !$0.isNewline })
                submit()
                return
            }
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
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { notebookViewport = $0 }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        // 연필 · 지우개 · 가져오기 카드는 화면 아래 끝 기준 (공책이 화면 아래 끝까지 닿은 다음에 얹어요).
        // 키보드가 올라와 있으면 숨겨요 (Figma에선 키보드가 덮어 안 보여요).
        .overlay(alignment: .bottomTrailing) {
            if editing == nil { bottomDecor }
        }
        .overlay(alignment: .bottom) { toastView }
    }

    /// 목록 아래 빈 곳 높이. 줄 하나(이름 28 + 간격 16) = 공책 줄 간격 44.
    private func blankHeight(viewport: CGFloat) -> CGFloat {
        let lines = CGFloat(entries.count + 1)
        let used = Layout.listTop + lines * NotebookPaper.Notebook.lineSpacing
        return max(Layout.listBottom, viewport - used)
    }

    private func row(_ entry: MealPlanEntry) -> some View {
        let id = entry.id
        let frames = rowFrames
        return MealRow(entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                       onNameFrame: { frames.frames[id] = $0 }) {
            if let weekday = entry.weekday {
                Tag(Layout.weekdayNames[weekday - 1])
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { startEditing(entry) }
        .onDisappear { frames.frames[id] = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(entry))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("두 번 탭하면 고쳐 써요")
        // 연필 · 지우개 끌기의 대신 길 (명세 6장).
        .accessibilityAction(named: entry.isDone ? "안 만든 걸로" : "다 만들었어요") { toggleDone(entry) }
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

    /// 쓰는 줄. 세로 축(`axis: .vertical`) 입력 칸이라 return이 줄바꿈 글자로 들어오고, 그걸 `draft`에서 받아 `submit()`해요.
    /// 한 줄 입력 칸은 return 때 키보드 포커스를 놓았다가(`textDidEndEditing`) 다시 잡아서, 그 사이(시뮬레이터에서 약 0.5초)
    /// 친 글자가 사라졌어요 (1단계 QA B2). 세로 축 칸은 return에도 포커스를 놓지 않아요.
    private func editorRow(prompt: String?) -> some View {
        TextField(text: $draft, prompt: prompt.map {
            Text($0).font(DSFont.headline.font).foregroundStyle(DSColor.Text.placeholder)
        }, axis: .vertical) {
            Text("요리 이름")
        }
        .lineLimit(1)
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
        return MealStationeryLayer(
            pencilBottom: Layout.pencilBottom,
            eraserBottom: eraserBottom,
            onToolStart: { showsTooltip = false },
            onPencilEnd: pencilEnded,
            onEraserMove: eraserMoved,
            onEraserEnd: eraserEnded
        ) {
            if cardShown {
                importCard
                    .padding(.horizontal, DSSpacing.s5)
                    .padding(.bottom, Layout.importCardBottom)
            }
        }
        // 화면 전체를 채워 아래 끝(홈 인디케이터 자리까지)에서 재요.
        .ignoresSafeArea(.container, edges: .bottom)
    }

    // MARK: 토스트 (명세 3-8 · 10-12 · 10-18)

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            Group {
                if toast.undo.isEmpty {
                    Toast(message: toast.message, icon: toast.icon.map { .icon($0) })
                } else {
                    Toast(message: toast.message, icon: toast.icon.map { .icon($0) }, actionTitle: "실행취소") {
                        undo(toast)
                    }
                }
            }
            .padding(.horizontal, DSSpacing.s5)
            // 가져오기 카드가 있으면 카드 위 8에 (겹치지 않게).
            .padding(.bottom, showsImportCard && editing == nil
                     ? Layout.importCardBottom + importCardHeight + DSSpacing.s2
                     : Layout.toastBottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(toast.id)
            .task(id: toast.id) {
                try? await Task.sleep(for: SpaceSheetView.SheetToast.duration(hasAction: !toast.undo.isEmpty,
                                                                              voiceOver: voiceOverEnabled))
                if self.toast?.id == toast.id { withAnimation { self.toast = nil } }
            }
        }
    }

    private func show(_ new: MealToast) {
        withAnimation(.snappy(duration: 0.25)) { toast = new }
        AccessibilityNotification.Announcement(new.message).post()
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

    /// 입력 칸에 바로 포커스를 줘요. 예전엔 한 박자 뒤(`DispatchQueue.main.async`)에 줬는데, 그 사이에 친 글자는
    /// 받을 칸이 없어 사라졌어요 (1단계 QA B2). 같은 박자에 줘도 SwiftUI가 칸이 생긴 뒤 포커스를 붙여요.
    private func focusField() {
        fieldFocused = true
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

    // MARK: 연필 · 지우개 (2단계)

    /// 판정할 줄: 지금 장의 줄 중 공책에 보이는 것 (위 바 뒤 · 화면 밖은 빼요). 고쳐 쓰는 줄은 빼요.
    private var judgeRows: [MealStrokeJudge.RowFrame] {
        entries.compactMap { entry in
            guard editing != .entry(entry.id), let frame = rowFrames.frames[entry.id] else { return nil }
            guard notebookViewport.isEmpty || notebookViewport.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return nil }
            return MealStrokeJudge.RowFrame(id: entry.id, name: frame)
        }
    }

    /// 연필을 뗐어요: 글자 폭 절반 이상 지나간 줄은 모두 다 만든 걸로 (10-10). 없으면 안내 토스트 (10-18).
    private func pencilEnded(_ stroke: [CGPoint]) -> Bool {
        let ids = Set(MealStrokeJudge.struckRows(stroke: stroke, rows: judgeRows))
        guard !ids.isEmpty else {
            show(MealToast(message: Self.pencilHint, icon: .pencil))
            return false
        }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for entry in entries where ids.contains(entry.id) {
                try? store.setDone(entry, true)
            }
        }
        return true
    }

    static let pencilHint = "다 만든 음식에만 쭉 그어 주세요!"
    static let deletedMessage = "요리를 삭제했어요."
    static let unstruckMessage = "선을 지웠어요."

    /// 지우개가 움직였어요: 문지른 줄은 바로 — 그은 줄은 선만 지우고, 안 그은 줄은 지워요 (10-11 · 12).
    private func eraserMoved(_ point: CGPoint) {
        let rubbed = rubTracker.move(to: point, rows: judgeRows)
        guard !rubbed.isEmpty else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for id in rubbed {
                guard let entry = entries.first(where: { $0.id == id }) else { continue }
                if entry.isDone {
                    eraseBatch.append(.unstruck(id: id, doneAt: entry.doneAt, strokeSeed: entry.strokeSeed))
                    try? store.setDone(entry, false)
                } else if let removed = try? store.delete(entry) {
                    rowFrames.frames[id] = nil
                    eraseBatch.append(.deleted(removed))
                }
            }
        }
        // 지우는 그 순간 실행취소 토스트 (Figma `663:25902`: 지우개가 아직 줄 위에 있을 때 토스트가 떠 있어요).
        // 같은 끌기에서 더 지우면 토스트 하나가 이번 끌기 전체를 되돌려요. 6초는 마지막으로 지운 때부터.
        show(MealToast(undoing: eraseBatch))
    }

    /// 지우개를 뗐어요: 다음 끌기는 새로 세요.
    private func eraserEnded() {
        rubTracker = MealStrokeJudge.RubTracker()
        eraseBatch = []
    }

    /// VoiceOver 동작 "다 만들었어요" / "안 만든 걸로".
    private func toggleDone(_ entry: MealPlanEntry) {
        let done = !entry.isDone
        try? store.setDone(entry, done)
        AccessibilityNotification.Announcement(done ? "다 만들었어요" : "안 만든 걸로 바꿨어요").post()
    }

    /// VoiceOver 동작 "삭제" — 지우개와 같은 실행취소 토스트.
    private func delete(_ entry: MealPlanEntry) {
        if editing == .entry(entry.id) { editing = nil }
        guard let removed = try? store.delete(entry) else { return }
        rowFrames.frames[entry.id] = nil
        show(MealToast(undoing: [.deleted(removed)]))
    }

    /// 실행취소: 지운 줄은 같은 자리 · 같은 값으로, 지운 선은 같은 모양으로 되돌려요.
    private func undo(_ current: MealToast) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for change in current.undo.reversed() {
                switch change {
                case .deleted(let removed):
                    _ = try? store.restore(removed)
                case .unstruck(let id, let doneAt, let seed):
                    if let entry = entries.first(where: { $0.id == id }) {
                        try? store.restoreDone(entry, doneAt: doneAt, strokeSeed: seed)
                    }
                }
            }
            toast = nil
        }
    }

    private func importLastWeek() {
        _ = try? store.importLastWeek(now: now)
    }

    private func dismissImport() {
        MealImportCardDismissal().dismiss(weekKey: weekKey)
        importDismissed = true
    }
}

/// 줄 이름 자리 상자. 스크롤할 때마다 바뀌지만 화면을 다시 그릴 필요는 없어서 관찰하지 않아요.
final class RowFrameBox {
    var frames: [UUID: CGRect] = [:]
}

/// 지우개 · 삭제로 바꾼 것 하나 (실행취소로 되돌려요).
enum MealUndo: Equatable {
    case deleted(MealPlanStore.RemovedEntry)
    case unstruck(id: UUID, doneAt: Date?, strokeSeed: Int?)
}

/// 식단표 토스트 (명세 3-8). 실행취소가 있으면 6초, 글자만이면 4초, VoiceOver면 실행취소 토스트 10초 (공간 시트와 같은 규칙).
struct MealToast: Equatable {
    let id = UUID()
    let message: String
    let icon: DSIcon?
    var undo: [MealUndo] = []

    init(message: String, icon: DSIcon?, undo: [MealUndo] = []) {
        self.message = message
        self.icon = icon
        self.undo = undo
    }

    /// 지우개 · 삭제 실행취소 토스트. 줄을 하나라도 지웠으면 휴지통 + "요리를 삭제했어요.",
    /// 선만 지웠으면 연필 + "선을 지웠어요." (Figma엔 삭제 토스트만 있어요 — 선 지움 토스트는 임시).
    init(undoing changes: [MealUndo]) {
        let deleted = changes.contains { if case .deleted = $0 { true } else { false } }
        self.init(message: deleted ? MealPlanView.deletedMessage : MealPlanView.unstruckMessage,
                  icon: deleted ? .trash : .pencil, undo: changes)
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
