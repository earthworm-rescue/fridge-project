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
/// 1단계: 줄 쓰기 · 고쳐 쓰기 · 요일 고르기 · 카운터 · 스크롤 · 요리 99개 상한(`MealPlanStore.maxDishesPerWeek`) · 첫 툴팁 · 지난주 가져오기 카드.
/// 2단계: 연필 긋기 · 지우개 문지르기 · 실행취소 토스트 · VoiceOver 동작 (Figma `657:25540` · `736:37985` · `657:22242` · `657:22603` · `663:25902`).
/// 3단계: `+` → 요리 추천(`DishPickerView`, Figma `241:11788`) — 밑으로 당겨 담기 → 화살표 → 선택한 메뉴 보기(`1598:27304`)
/// → 화살표로 공책에 옮기기 · `직접 써서 추가할래요` → 새 줄. 설치 후 식단표 탭에 처음 들어가면 공책 대신 요리 추천부터 (한 번만).
/// 하지 않는 것: 모두 완료 축하(안내 카드가 오면).
struct MealPlanView: View {
    let now: Date
    /// 보던 화면 · 스크롤 자리 (탭을 옮겨도 남아요).
    let memory: MealPlanMemory

    @Environment(\.modelContext) private var context
    @Query private var entries: [MealPlanEntry]

    /// 지금 쓰는 줄. `nil`이면 키보드 없음.
    @State private var editing: EditTarget?
    @State private var draft = ""
    @State private var draftWeekday: Int?
    /// 입력 칸에 넣을 글자 · 커서 (줄을 옮길 때마다 새 `token`). ⌫로 윗줄과 합치면 커서는 이은 자리.
    @State private var editorReset = MealEditorReset()

    /// 포스트잇 뷰의 종이에 바로 쓰는 중이면 그 종이 (`MealPaperWriting.swift`). 리스트 뷰에서 쓰거나 안 쓰면 nil.
    /// 쓰는 줄(`editing` · `draft`)은 리스트 뷰와 같이 써요.
    @State private var paper: MealPaperSession?
    /// 다 쓴 뒤 연필 · 지우개 · 귀퉁이 종이 · 탭 바를 언제 다시 보일지 (키보드가 다 내려간 다음).
    @State private var toolsGate = MealToolsGate()
    /// 종이에서 방금 다 쓴 줄 — 입력 칸이 이름 줄로 바뀔 때 두 글자가 겹쳐 보이지 않게 바로 바꿔요. 도구가 나오면 nil.
    @State private var settledID: UUID?
    /// 이름을 눌러 고친 요리가 있는지 — 도구가 다시 나올 때 꾹 누르기를 한 번 알려요.
    @State private var renamedDish = false
    /// 요일 미정 종이를 이번에 접거나 편 상태 (안 건드렸으면 nil).
    @State private var toggledUnset: Bool?

    @State private var showsTooltip = false
    @AppStorage(MealPlanTooltipRecord.key) private var tooltipShown = false
    /// 이 주의 가져오기 카드가 끝났는지 (× · 가져오기 · 요리 저장, `MealImportCardRecord`) · 카드를 껐는지 (`MealImportAskRecord`). 끝나기 전엔 탭을 열 때마다
    /// · 다 지우고 닫은 뒤에도 빈 장이면 카드가 보여요 (사용자 결정 2026-12-14 "모두 추천대로").
    @State private var importFinished = true
    @State private var importCardHeight: CGFloat = GuideCard<EmptyView, EmptyView, EmptyView>.minHeight

    /// 줄 이름 글자 자리 (`.global`) — 연필 · 지우개 판정용. 바뀔 때마다 다시 그릴 필요가 없어서 관찰하지 않는 상자에 둬요.
    @State private var rowFrames = RowFrameBox()
    /// 공책이 보이는 자리 (`.global`) — 위 바 뒤로 스크롤된 줄은 판정에서 빼요.
    @State private var notebookViewport: CGRect = .zero
    /// 쓰는 동안 요일 고르기 띠의 위 끝 (`.global`).
    @State private var dayPickerTop: CGFloat?
    /// 지우개 문지르기 · 왼쪽 → 오른쪽 한 번 긋기 — 한 번 끌기에 여러 줄, 줄마다 따로 판정 (사용자 결정 2026-12-12 연속 지우기).
    @State private var eraserTracker = MealStrokeJudge.EraserTracker()
    /// 지우개 자국 (문지른 자리가 지워져 보여요, 사용자 결정 2026-12-12). 줄마다 따로 관찰해 문지르는 줄만 다시 그려요.
    @State private var eraseBoard = MealEraseBoard()
    @State private var toast: MealToast?
    /// 밀어서 버튼이 열린 줄 — 한 번에 한 줄만 (사용자 결정 2026-12-12 줄 밀기).
    @State private var openSwipe: OpenSwipe?
    /// 방금 누른 오른쪽 밀기 버튼 — 버튼이 다 들어갈 때까지 누른 글자 그대로 둬요 (`완료`가 닫히며 `되돌리기`로 바뀌어 보이지 않게).
    @State private var closingSwipe: ClosingSwipe?
    /// 연필 · 지우개를 들고 있으면 줄이 안 밀려요 (사용자 결정 2026-12-12).
    @State private var toolHeld = false
    /// 목록 위 끝의 화면 y (스크롤하면 바뀌어요 — 열린 줄 밀기 닫기용).
    @State private var listTop: CGFloat?
    /// 요리 추천 — 열려 있으면 그 카드 묶음 (열 때마다 새로 섞어요). nil이면 닫힘.
    @State private var picker: DishPickerDeck?
    /// 플래너 빈 요일의 `+` 시트 (`MealMoveSheet`). nil이면 닫힘.
    @State private var moveTarget: MealMoveTarget?
    /// 지난주에 못 만든 요리 시트 (`MealImportSheet`). nil이면 닫힘.
    @State private var importTarget: MealImportTarget?
    /// "앞으로도 …여쭤볼까요?" 다이얼로그 (앱에서 한 번). nil이면 닫힘.
    @State private var importAsk: MealImportAsk?
    /// 가져온 뒤 시트(와 다이얼로그)가 닫히면 띄울 토스트.
    @State private var importedToast: MealToast?
    /// 가져온 횟수 (`MealPlannerView.importCount`).
    @State private var importCount = 0
    /// 플래너 종이마다의 이름 자리 (연필 · 지우개 판정용).
    @State private var plannerFrames = MealPlannerFrames()
    /// 플래너에서 떼는 중인 요일 종이.
    @State private var peel = MealPeelModel()
    /// 식단표 화면 폭 — 귀퉁이 종이 누르는 곳에서 탭 바 자리를 뺄 때 써요.
    @State private var pageWidth: CGFloat = 0
    /// 지금 보는 화면 — 처음엔 리스트, 다음부턴 보던 화면 (`memory`).
    @State private var screen: MealPlanScreen
    /// 전환 중이면 나타나는 화면 (`screen`은 다 덮은 뒤에 바뀌어요). nil이면 전환 중 아님.
    @State private var incoming: MealPlanScreen?
    /// 귀퉁이 종이를 눌러 출렁임이 끝나기를 기다리는 중 (`MealSwitchPress`). 그동안 식단표는 눌리지 않아요.
    @State private var switchWait: SwitchWait?
    /// 귀퉁이 종이가 커진 정도 (0 = 귀퉁이 종이, 1 = 다 덮음).
    @State private var switchProgress: CGFloat = 1
    /// 꾹 누르면 뜨는 요일 메뉴 (앱 틀이 그려요). 앱 틀 밖(미리보기)이면 nil.
    @Environment(LiftedMenuPresenter.self) private var menus: LiftedMenuPresenter?
    /// 메뉴가 닫힌 뒤 VoiceOver 초점이 돌아갈 요리.
    @AccessibilityFocusState private var focus: MealPlannerFocus?
    /// 카드 고르기에서 옮겨 온 줄들 — 도착하면 첫 줄까지 스크롤하고 1초쯤 형광펜처럼 강조해요 (사용자 결정 2026-12-13 A안). nil이면 없음.
    @State private var arrival: MealArrival?
    /// 도착 강조가 켜져 있는지 (켜고 끄는 걸 애니메이션해요 — 손 움직임 줄이기면 바로).
    @State private var arrivalLit = false
    /// 강조를 도중에 끝낸 횟수 (`MealPlannerView.arrivalCuts`).
    @State private var arrivalCuts = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.scenePhase) private var scenePhase

    struct OpenSwipe: Equatable {
        let id: UUID
        let edge: SwipeActionsEdge
    }

    struct ClosingSwipe: Equatable {
        let token = UUID()
        let id: UUID
        let toggle: MealDoneToggle
    }

    enum EditTarget: Equatable {
        case new
        case entry(UUID)
    }

    /// 공책 한 줄: 저장된 줄, 또는 지금 쓰는 줄. 쓰는 줄은 어느 자리에 있든 같은 ID라서 입력 칸 하나가 줄 사이를 옮겨 다녀요
    /// — return · ⌫로 줄이 바뀌어도 키보드 포커스가 끊기지 않아요 (B2).
    private enum Line: Identifiable {
        case row(MealPlanEntry)
        case editor

        var id: String {
            switch self {
            case .row(let entry): entry.id.uuidString
            case .editor: "editor"
            }
        }
    }

    private var lines: [Line] {
        var result = entries.map { editing == .entry($0.id) ? Line.editor : .row($0) }
        if editing == .new { result.append(.editor) }
        return result
    }

    /// Figma 값: 목록 안쪽 왼쪽 32 · 오른쪽 24 · 위 20, 줄 사이 16 (줄 28 + 16 = 공책 줄 간격 44).
    enum Layout {
        static let listLeading: CGFloat = DSSpacing.s8
        static let listTrailing: CGFloat = DSSpacing.s6
        static let listTop: CGFloat = DSSpacing.s5
        static let rowSpacing: CGFloat = DSSpacing.s4
        /// 탭 바 · 연필에 가리지 않게 목록 아래에 더 두는 자리.
        static let listBottom: CGFloat = 200
        /// 쓰는 동안 목록 아래에 더 두는 자리: 띠 아래 8 + 요일 고르기 띠 48 + 띠 위 12 + 체크 버튼 44 (Figma `657:24954`).
        /// 체크 버튼은 오른쪽에만 있지만, 긴 줄 끝 태그도 가리지 않게 목록 전체를 그 위까지 올려요.
        @MainActor static var dayPickerInset: CGFloat {
            DSSpacing.s2 + DayPicker.height + doneButtonGap + DSSize.s11
        }
        /// 체크 버튼(44 자리) ~ 요일 띠 위 끝 12, 화면 오른쪽 끝 ~ 버튼 12 (Figma `1583:25311`: x 346 · y 455, 띠 y 511).
        static let doneButtonGap: CGFloat = DSSpacing.s3
        /// 화면 아래 끝에서 연필 · 지우개 · 가져오기 카드 아래 끝까지 (Figma 93 · 193 · 100).
        static let pencilBottom: CGFloat = 93
        static let eraserBottom: CGFloat = 193
        /// 두 뷰가 같은 자리 (Figma 1985:56222 · 2005:48223).
        static let importCardBottom: CGFloat = 100
        /// Figma 툴팁 위 끝은 `+` 아래 끝에서 4, 오른쪽 끝은 화면 오른쪽에서 12.
        static let tooltipTop: CGFloat = DSSpacing.s2 + DSSize.s10 + DSSpacing.s1 // 위 바 안쪽 8 + `+` 40 + 4
        static let tooltipTrailing: CGFloat = DSSpacing.s3
        /// 줄 밀기 (Figma `1647:40597` 삭제): 왼쪽으로 밀면 글자가 38 왼쪽으로 (이름 x 32 → −6). 임시 값 — `docs/decisions.md` 미정.
        static let swipeDeleteShift: CGFloat = 38
        /// 왼쪽으로 밀린 글자는 공책 여백선(화면 x 24)에서 잘려요 — 목록 왼쪽 안쪽 32 − 24.
        static let swipeLeadingOverflow: CGFloat = listLeading - DSSpacing.s6
        static let placeholder = "이번주에 할 요리가 떠올랐나요?"
        static let weekdayNames = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"]
    }

    init(now: Date, memory: MealPlanMemory = .shared) {
        self.now = now
        self.memory = memory
        let key = MealWeek.key(for: now)
        memory.open(weekKey: key)
        _screen = State(initialValue: memory.screen)
        _entries = Query(filter: #Predicate<MealPlanEntry> { $0.weekKey == key },
                         sort: [SortDescriptor(\.order), SortDescriptor(\.createdAt)])
    }

    private var store: MealPlanStore { MealPlanStore(context: context, page: now) }
    private var weekKey: String { MealWeek.key(for: now) }
    /// 요리 99개(빈 줄은 안 셈) 또는 빈 줄까지 198줄 — 새 줄을 더 못 써요.
    private var isFull: Bool { MealPlanStore.isFull(entries) }
    /// 카운터 — 이름 없는 빈 줄은 빼요 (2026-12-11 사용자 결정). 쓰는 줄은 입력 칸 글자로 세요 — 글자를 다 지우면 바로 빠져요
    /// (사용자 결정 2026-12-14).
    private var counter: MealPlanStore.Counter {
        let editingID: UUID? = if case .entry(let id) = editing { id } else { nil }
        return MealPlanStore.counter(for: entries, editingID: editingID, draft: draft, includesNewLine: editing == .new)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            board
        }
        .background(DSColor.Background.default)
        .overlay(alignment: .topTrailing) { tooltip }
        .overlay(alignment: .bottom) { dayPicker }
        // 카드 고르기가 열리면 공책은 VoiceOver에서도 숨겨요.
        .accessibilityHidden(picker != nil || menus?.isActive == true)
        // 요리 카드 고르기: 공책 위를 전체로 덮어요 (탭 바는 앱 틀이 그 위에 그려요).
        .overlay {
            if let deck = picker {
                DishPickerView(deck: deck, onCommit: commitPicked, onTypeInstead: typeInsteadOfPicker)
                    .transition(.opacity)
            }
        }
        .dsFloatingSheet(item: $moveTarget, onDismiss: { closeMoveSheet() }) { target in
            MealMoveSheet(target: target, onMove: { move($0, to: target.weekday) }, onCancel: { closeMoveSheet() })
                .appTextSizeLimit()
        }
        .dsFloatingSheet(item: $importTarget, onDismiss: closeImportSheet, onDismissed: finishImport) { target in
            MealImportSheet(target: target, onImport: importDishes, onCancel: closeImportSheet)
                .appTextSizeLimit()
        }
        .dsDialog(item: $importAsk, onDismiss: { answerImportAsk() }) { _ in
            // 요정은 떠 있기만 하고 입은 다문 채 움직이지 않아요 (말하는 요정이 아니에요).
            Dialog(image: { FairyView(mouth: .closed, hopCount: 0) },
                   message: MealImportText.ask, primaryTitle: MealImportText.askYes, primaryIcon: .arrowCurl,
                   secondaryTitle: MealImportText.askNo,
                   onPrimary: { answerImportAsk() }, onSecondary: { answerImportAsk(turnsCardOff: true) })
        }
        .onAppear {
            // 탭을 열 때마다 다시 봐요 — 장에 요리가 있으면 그 주 카드는 끝 (사용자 결정 2026-12-14).
            noteImportCard()
            // 설치 후 처음 들어오면 공책 대신 요리 추천부터 (한 번만, 사용자 결정 2026-12-12).
            if DishPickerIntroRecord().consume() {
                openPicker(animated: false)
                return
            }
            #if DEBUG
            if let progress = DebugLaunchOptions.mealSwitchFreeze {
                incoming = screen.other
                switchProgress = progress
            }
            if let index = DebugLaunchOptions.mealMenuOpen { openMenuForDebug(index) }
            if let weekday = DebugLaunchOptions.mealDayDone {
                for entry in entries where entry.weekday == weekday && !entry.isDone { try? store.setDone(entry, true) }
            }
            if let freeze = DebugLaunchOptions.mealPeelFreeze { freezePeel(freeze.weekday, tip: freeze.tip) }
            if let sheet = DebugLaunchOptions.mealMoveSheet { openMoveSheetForDebug(sheet.weekday, selecting: sheet.selected) }
            if let picks = DebugLaunchOptions.mealImportSheet { openImportSheetForDebug(selecting: picks) }
            if DebugLaunchOptions.opensMealImportAsk { importAsk = MealImportAsk() }
            if DebugLaunchOptions.opensDishPicker { openPicker(animated: false) }
            if let open = DebugLaunchOptions.mealSwipeOpen, entries.indices.contains(open.index) {
                openSwipe = OpenSwipe(id: entries[open.index].id, edge: open.leading ? .leading : .trailing)
            }
            #endif
        }
        #if DEBUG
        .onChange(of: entries.map(\.id), initial: true) {
            memory.tapPaper = tapPaper
            memory.saveDraft = saveDraftInPlace
            memory.dragEraser = { point in if let point { eraserMoved(point) } else { eraserEnded() } }
        }
        #endif
        .onChange(of: screen) { _, new in memory.screen = new }
        // 다른 탭으로 가면 메뉴도 같이 닫혀요.
        .onDisappear {
            menus?.dismiss(animated: false)
            // 귀퉁이 종이가 출렁이는 동안 탭을 옮겼으면, 돌아왔을 때 바뀐 화면이 보여요.
            if let wait = switchWait {
                memory.screen = wait.from.other
                switchWait = nil
            }
            endPaperArrival()
            // 쓰다가 탭 · 주가 바뀌면 쓰던 글자를 저장해요 (리스트 뷰 · 포스트잇 뷰).
            if editing != nil { endEditing() }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .task(id: switchWait) {
            guard let wait = switchWait else { return }
            try? await Task.sleep(for: wait.duration, tolerance: .zero)
            if !Task.isCancelled { finishSwitchWait() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in toolsGate.keyboardShows() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            withAnimation(MealToolsGate.fade) { toolsGate.keyboardHid() }
        }
        .task(id: toolsGate.wait) {
            guard toolsGate.wait != nil else { return }
            try? await Task.sleep(for: MealToolsGate.timeout)
            if !Task.isCancelled { withAnimation(MealToolsGate.fade) { toolsGate.timedOut() } }
        }
        .onChange(of: menus?.isActive == true) { _, isActive in
            if !isActive { withAnimation(MealToolsGate.fade) { toolsGate.menuClosed() } }
        }
        .onChange(of: showsTools) { _, shows in
            guard shows else { return }
            settledID = nil
            showPressHintOnce()
        }
        // 토스트 시간 (DS `Toast.displayDuration`: 실행취소 6초 · 글자만 3초 · VoiceOver 실행취소 10초).
        .task(id: toast?.id) {
            guard let current = toast else { return }
            try? await Task.sleep(for: Toast.displayDuration(hasAction: !current.undo.isEmpty, voiceOver: voiceOverEnabled))
            if toast?.id == current.id { withAnimation { toast = nil } }
        }
        .task(id: closingSwipe?.token) {
            guard closingSwipe != nil else { return }
            try? await Task.sleep(for: .milliseconds(350)) // 줄 밀기가 닫히는 움직임(0.25초)이 끝난 뒤
            if !Task.isCancelled { closingSwipe = nil }
        }
        // 31번째 글자부터 막는 건 입력 칸(`MealLineField`)이 해요 (한글 조합이 끝난 뒤 잘라요).
        .onChange(of: draft) { _, new in
            if !new.isEmpty { showsTooltip = false }
        }
        // 요리가 한 줄이라도 장에 저장되면 그 주 가져오기 카드는 끝 — 다 지워도 다시 안 떠요 (사용자 결정 2026-12-14).
        // 쓰는 중인 글자는 저장 전이라 안 세요 — 쳤다가 다 지우고 닫으면 카드가 다시 보여요.
        .onChange(of: MealPlanStore.isBlankPage(entries)) { _, blank in
            if !blank { noteImportCard() }
        }
        // 앱이 뒤로 가면(비활성 · 백그라운드) 쓰던 줄을 그 자리에서 저장해요 — 키보드는 그대로 (사용자 결정 2026-12-11).
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveDraftInPlace()
                finishSwitchWait(animated: false)
                // 떼는 중에 앱을 떠나면 실행하지 않고 제자리로.
                peel.cancel()
            }
        }
    }

    // MARK: 위 바

    private var topBar: some View {
        TopBar {
            DateField(MealWeek.label(for: now), accessibilityLabel: MealWeek.accessibilityLabel(for: now))
        } trailing: {
            if counter.total > 0 {
                ProgressCounter(done: counter.done, total: counter.total)
            }
            IconButton(.plus, label: "요리 카드 고르기", style: .accent) { openPicker() }
                .accessibilityHint("요리 카드를 넘겨 보며 골라요")
        }
        .zIndex(1)
    }

    // MARK: 리스트 ↔ 플래너

    /// 위 바 아래 전체. 전환할 때만 두 화면을 겹쳐 두고, 새 화면이 귀퉁이 종이 모양으로 커지며 덮어요.
    /// 층 순서 (Figma): 화면 내용 → 귀퉁이 종이 → 연필 · 지우개 (탭 바는 앱 틀이 이 위에 그려요).
    private var board: some View {
        ZStack {
            if shows(.list) { page(.list) { notebook } }
            if shows(.planner) {
                page(.planner) {
                    MealPlannerView(days: MealPlannerDay.week(of: now, entries: entries),
                                    unset: MealPlannerDay.unset(entries: entries),
                                    onTapDish: tapPlannerDish,
                                    onPressDish: { openMenu($0, from: .planner) },
                                    canPress: canPressMenu, liftedID: menus?.liftedID, focus: $focus,
                                    onAddToDay: { editing == nil ? openMoveSheet($0) : endEditing() },
                                    onToggleDone: { perform(MealDoneToggle(isDone: $0.isDone), on: $0.id) },
                                    onDelete: delete,
                                    peel: peel,
                                    canPeel: !toolHeld && menus?.isActive != true && editing == nil,
                                    onPeel: peeled,
                                    editor: paperEditor, settledID: settledID, arrival: paperArrival, arrivalCuts: arrivalCuts,
                                    onTapPaper: tapPaper,
                                    onWrite: write,
                                    toggledUnset: $toggledUnset, importCount: importCount,
                                    minBottom: showsImportCard ? Layout.importCardBottom + importCardHeight + DSSpacing.s2 : 0,
                                    frames: plannerFrames, eraseBoard: eraseBoard, memory: memory)
                }
            }
        }
        // 연필 · 지우개 · 가져오기 카드는 화면 아래 끝 기준 (공책이 화면 아래 끝까지 닿은 다음에 얹어요).
        // 쓰는 중엔 숨기고, 키보드가 다 내려간 다음에 제자리에서 나와요 (Figma에선 키보드가 덮어 안 보여요).
        .overlay(alignment: .bottomTrailing) {
            if showsTools {
                bottomDecor
                    // 플래너에서도 리스트와 똑같이 긋고 지워요. 화면이 바뀌는 중엔 쉬어요.
                    .allowsHitTesting(incoming == nil && switchWait == nil)
                    .transition(.opacity)
            }
        }
        // 종이에 쓰는 동안엔 탭 바도 숨겨요 (리스트 뷰는 지금처럼 키보드 뒤에 가려져요).
        .background { Color.clear.preference(key: AppTabBarHiddenKey.self, value: toolsGate.hidesTabBar(isWritingOnPaper: paper != nil)) }
        // 토스트는 여기서 그리지 않고 앱 틀(`RootView`)의 탭 바 위 층에 올려요 (사용자 실기기 2026-12-11 "토스트가 탭 바 아래에 뜸").
        .hostedToast(hostedToast)
        // 떼는 종이 · 어두운 바탕도 앱 틀의 맨 위 층에 (탭 바까지 어두워져요).
        .mealPeel(peel)
    }

    /// 연필 · 지우개 · 귀퉁이 종이 · 가져오기 카드가 보일지.
    private var showsTools: Bool { toolsGate.showsTools(isWriting: editing != nil) }

    private func shows(_ page: MealPlanScreen) -> Bool { screen == page || incoming == page }

    private func page(_ kind: MealPlanScreen, @ViewBuilder content: () -> some View) -> some View {
        ZStack(alignment: .bottomLeading) {
            content()
            MealSwitchPaper(view: kind, pageWidth: pageWidth, isActive: showsTools && picker == nil) { requestSwitch(from: kind, after: $0) }
                // 내용은 키보드 위까지만이지만 귀퉁이 종이는 늘 화면 맨 아래에.
                .pinnedToScreenBottom(ignoring: .all, alignment: .bottomLeading)
        }
        .background(DSColor.Background.default)
        .modifier(MealSwitchReveal(screen: kind, progress: incoming == kind ? switchProgress : 1))
        .ignoresSafeArea(.container, edges: .bottom)
        .allowsHitTesting(incoming == nil && switchWait == nil)
        .accessibilityHidden(incoming != nil && incoming != kind)
        .zIndex(incoming == kind ? 1 : 0)
    }

    private struct SwitchWait: Equatable {
        let id = UUID()
        let from: MealPlanScreen
        let duration: Duration
    }

    /// 귀퉁이 종이를 눌렀어요: 출렁임이 끝난 다음에 바꿔요. 기다리는 동안 또 눌러도 한 번만 바뀌어요.
    private func requestSwitch(from kind: MealPlanScreen, after wait: Duration) {
        guard switchWait == nil else { return }
        if wait > .zero {
            switchWait = SwitchWait(from: kind, duration: wait)
        } else {
            switchScreen(from: kind)
        }
    }

    /// 기다림이 끝났어요. 그 사이 다른 일(쓰기 · 카드 고르기 · 메뉴 · 떼기 · 연필)이 시작됐으면 안 바꿔요.
    /// `animated` false: 앱이 뒤로 가서 다 못 기다렸어요 — 누른 건 살리고 움직임 없이 바꿔요.
    private func finishSwitchWait(animated: Bool = true) {
        guard let wait = switchWait else { return }
        switchWait = nil
        guard !toolHeld, !peel.isActive, editing == nil, picker == nil, moveTarget == nil, importTarget == nil, importAsk == nil, menus?.isActive != true else { return }
        if animated {
            switchScreen(from: wait.from)
        } else {
            endPaperArrival()
            screen = wait.from.other
        }
    }

    private func switchScreen(from kind: MealPlanScreen) {
        guard incoming == nil, screen == kind else { return }
        endPaperArrival()
        showsTooltip = false
        openSwipe = nil
        guard let animation = MealSwitchMotion.animation(reduceMotion: reduceMotion) else {
            screen = kind.other
            return
        }
        switchProgress = 0
        incoming = kind.other
        Task { @MainActor in
            // 새 화면이 귀퉁이 종이 크기로 한 번 그려진 다음부터 커져요.
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(animation, completionCriteria: .logicallyComplete) {
                switchProgress = 1
            } completion: {
                screen = kind.other
                incoming = nil
            }
        }
    }

    // MARK: 요일 종이 떼어 내기

    /// 켜진 버튼을 실행하고 실행취소 토스트를 띄워요. VoiceOver 동작도 이 길이에요.
    private func peeled(_ choice: MealPeelChoice, weekday: Int) {
        finishPaper()
        let dishes = entries.filter { $0.weekday == weekday && MealPlanStore.counts($0) }
        switch choice {
        case .delete:
            erase(dishes.map(\.id))
        // 연필 · 지우개로 한 것과 같은 길 (같은 선 · 토스트 · 실행취소).
        case .done(.complete):
            complete(Set(dishes.map(\.id)))
        case .done(.restore):
            erase([], restoring: dishes.map(\.id))
        case .unset:
            var moved: MealToast?
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { moved = Self.unsetWeekday(dishes, in: store) }
            if let moved { show(moved) }
        }
    }

    /// 요리들의 요일만 빼고 실행취소 토스트를 돌려줘요. 다 만든 요리도 그은 채로 같이 가요
    /// (사용자 결정 2026-12-27 "미정으로").
    static func unsetWeekday(_ dishes: [MealPlanEntry], in store: MealPlanStore) -> MealToast? {
        move(dishes, to: nil, in: store)
    }

    /// 요리들을 그 요일로(nil = 요일 미정) 옮기고 실행취소 토스트를 돌려줘요. 적은 순서 · 완료 · 그은 선은 그대로예요.
    /// 이미 그 요일인 요리는 건드리지 않아요 — 옮긴 게 없으면 토스트도 없어요.
    static func move(_ dishes: [MealPlanEntry], to weekday: Int?, in store: MealPlanStore) -> MealToast? {
        var changes: [MealUndo] = []
        for entry in dishes where entry.weekday != weekday {
            let from = entry.weekday
            if assign(weekday, to: entry, in: store) { changes.append(.moved(entry.id, from: from, to: weekday)) }
        }
        return changes.isEmpty ? nil : MealToast(changingDay: changes, to: weekday)
    }

    #if DEBUG
    /// 확인용: 종이 자리를 잰 다음 떼는 모습에서 멈춰요.
    private func freezePeel(_ weekday: Int, tip: CGPoint) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard let day = MealPlannerDay.week(of: now, entries: entries).first(where: { $0.weekday == weekday }),
                  peel.begin(day, reduceMotion: true) else { return }
            let rest = MealPeelFold.restTip(paper: peel.frame.size)
            peel.drag(CGSize(width: tip.x - rest.x, height: tip.y - rest.y), of: weekday)
        }
    }
    #endif

    // MARK: 꾹 누르면 뜨는 요일 메뉴 (Figma 1886:51878)

    /// 연필 · 지우개를 들었거나, 떼는 중 · 전환 중이면 안 열려요.
    private var isMenuFree: Bool {
        !toolHeld && !peel.isActive && incoming == nil && switchWait == nil && picker == nil && menus?.isActive != true
    }

    /// 쓰는 중도 아니고 메뉴도 열 수 있는 때 (짧게 누르기 · 빈 곳 누르기).
    private var canOpenMenu: Bool { isMenuFree && editing == nil }

    /// 쓰는 중에도 다른 요리는 꾹 누르면 메뉴가 떠요 (사용자 2026-12-29 "커서가 있을 경우 … 메뉴가 안뜨네"). 쓰는 그 줄은 시스템 글자 메뉴 그대로.
    private func canPressMenu(_ entry: MealPlanEntry) -> Bool { isMenuFree && editing != .entry(entry.id) }

    /// 누른 요리를 띄우고 메뉴를 열어요. 다 만든 요리도 같아요 (그은 채로 옮겨 가요).
    private func openMenu(_ entry: MealPlanEntry, from kind: MealPlanScreen) {
        guard let menus, canPressMenu(entry), screen == kind, MealPlanStore.counts(entry) else { return }
        let box = kind == .planner ? plannerFrames.box(for: entry.weekday) : rowFrames
        guard let name = box.frames[entry.id] else { return }
        showsTooltip = false
        openSwipe = nil
        let id = entry.id
        // 쓰던 줄은 저장하고 키보드를 내려요. 떠오르는 것은 누른 그 자리에서 시작하고(자리는 위에서 먼저 쟀어요),
        // 쓰던 줄 · 키보드가 없어지며 줄이 움직였으면 닫을 때 새 자리로 돌아가요.
        if editing != nil {
            endEditing()
            toolsGate.menuOpened()
        }
        menus.present(LiftedMenu(
            sourceID: id,
            origin: MealDishMenu.liftedOrigin(name: name, on: kind),
            title: "\(entry.name) 메뉴",
            items: MealDishMenu.items(for: entry.weekday, isDone: entry.isDone) { perform($0, on: id) },
            preview: AnyView(MealLiftedRow(name: entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                                           weekday: entry.weekday, screen: kind,
                                           nameWidth: kind == .list ? nameWidth(entry) : MealNameLines.maxWidth)),
            onClose: { _ in returnFocus(to: id) },
            sourceOrigin: { box.frames[id].map { MealDishMenu.liftedOrigin(name: $0, on: kind) } }))
    }

    private func perform(_ action: MealDishMenu.Action, on id: UUID) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        switch action {
        case .assign(let weekday):
            // 다른 옮기기와 같은 토스트 · 실행취소 (사용자 결정 2026-12-28). VoiceOver도 이 토스트를 읽어요.
            var moved: MealToast?
            withAnimation(MealSwitchMotion.animation(reduceMotion: reduceMotion)) {
                moved = Self.move([entry], to: weekday, in: store)
            }
            if let moved {
                if screen == .planner { arriveOnPaper(moved.undo, to: weekday) }
                show(moved)
            }
        case .toggle(let toggle):
            perform(toggle, on: id)
        case .delete:
            erase([id])
        }
    }

    /// VoiceOver 초점을 그 요리(옮겼으면 새 자리)로. 접힌 `요일 미정` 종이로 들어갔으면 그 머리로.
    private func returnFocus(to id: UUID) {
        guard voiceOverEnabled, let entry = entries.first(where: { $0.id == id }) else { return }
        let isTucked = screen == .planner && entry.weekday == nil && !memory.isUnsetExpanded
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            focus = isTucked ? .unsetHeader : .dish(id)
        }
    }

    /// 포스트잇 뷰에서 요리 이름을 짧게 눌렀어요: 그 자리에서 바로 고쳐요 (사용자 결정 2026-12-28 "바로 고치기").
    /// 커서는 리스트 뷰처럼 글자 끝이에요. 쓰던 줄이 있으면 저장하고 옮겨 가요 (다른 종이여도 — 키보드는 그대로 떠 있어요).
    private func tapPlannerDish(_ entry: MealPlanEntry) {
        // 꾹 눌러 메뉴를 연 손가락을 떼는 것은 누르기가 아니에요.
        guard editing != nil || canOpenMenu, editing != .entry(entry.id) else { return }
        guard !entry.isDone else {
            if editing != nil { endEditing() }
            showDoneLocked()
            return
        }
        finishComposing()
        if let paper, paper.weekday != entry.weekday { MealLineField.holdFocus() }
        showsTooltip = false
        let open = {
            if editing != nil { savePaperDraft() }
            paper = MealPaperSession(weekday: entry.weekday, tapped: entry.id)
            edit(.entry(entry.id), name: entry.name, weekday: entry.weekday)
        }
        // 이름 줄 → 입력 칸은 리스트 뷰처럼 바로 바꿔요 (서서히 바꾸면 같은 글자가 겹쳐 보여요. 종이 높이만 부드럽게). 쓰던 빈 줄이 없어질 때는 줄도 같이 움직여요.
        animatePaper(keepsRows: editing == nil || !MealPlanStore.normalizedName(draft).isEmpty, open)
    }

    /// 키보드가 다 내려갔어요: 이름을 처음 고쳤으면 꾹 누르기를 한 번 알려요. 다른 토스트가 떠 있으면 다음에 고칠 때로 미뤄요.
    private func showPressHintOnce() {
        guard renamedDish else { return }
        renamedDish = false
        let record = MealPressHintRecord()
        guard toast == nil, !record.isShown else { return }
        record.markShown()
        show(MealToast(message: Self.pressHint, icon: nil))
    }

    static let pressHint = "꾹 누르면 요일을 바꿀 수 있어요."

    /// 줄이 보이는 곳. 쓰는 동안 `viewport`는 체크 버튼 위까지라(`Layout.dayPickerInset`), 그 옆에 보이는 줄도 눌리게 요일 띠 위 끝까지 늘려요.
    static func shownArea(_ viewport: CGRect, dayPickerTop: CGFloat?) -> CGRect {
        guard let dayPickerTop, dayPickerTop > viewport.minY else { return viewport }
        return CGRect(x: viewport.minX, y: viewport.minY, width: viewport.width, height: dayPickerTop - viewport.minY)
    }

    /// 리스트에서 누른 자리의 줄 (빈 줄 빼고).
    private func listDish(at point: CGPoint) -> MealPlanEntry? {
        guard Self.shownArea(notebookViewport, dayPickerTop: editing == nil ? nil : dayPickerTop).contains(point) else { return nil }
        var rows: [UUID: CGRect] = [:]
        for entry in entries where MealPlanStore.counts(entry) {
            guard let name = rowFrames.frames[entry.id] else { continue }
            let tag = entry.weekday == nil ? nil : rowFrames.tagFrames[entry.id]
            rows[entry.id] = tag.map(name.union) ?? name
        }
        let id = MealPlannerView.pressedRow(at: point, frames: rows)
        return entries.first { $0.id == id }
    }

    #if DEBUG
    /// 확인용: 줄 자리를 잰 다음 그 줄(0부터)의 메뉴를 열어요.
    private func openMenuForDebug(_ index: Int) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard entries.indices.contains(index) else { return }
            openMenu(entries[index], from: screen)
        }
    }
    #endif

    // MARK: 빈 요일의 `+` — 요일 미정 요리를 골라 옮기기 (Figma 1898:47764)

    private func openMoveSheet(_ weekday: Int) {
        guard canOpenMenu, moveTarget == nil else { return }
        let target = MealMoveTarget(weekday: weekday, entries: MealPlannerDay.unset(entries: entries))
        guard !target.dishes.isEmpty else { return }
        showsTooltip = false
        moveTarget = target
    }

    /// `first`: 옮긴 첫 요리 — VoiceOver 초점이 거기로, 안 옮기고 닫았으면 `+`로 돌아가요.
    private func closeMoveSheet(movedTo first: UUID? = nil) {
        guard let weekday = moveTarget?.weekday else { return }
        moveTarget = nil
        guard voiceOverEnabled else { return }
        Task { @MainActor in
            // 시트가 다 내려간 다음에야 이 화면이 초점을 받아요.
            try? await Task.sleep(for: .seconds(FloatingSheetMotion.duration + 0.2))
            focus = first.map { .dish($0) } ?? .add(weekday)
        }
    }

    private func move(_ ids: [UUID], to weekday: Int) {
        let picked = entries.filter { ids.contains($0.id) }
        var moved: MealToast?
        withAnimation(MealSwitchMotion.animation(reduceMotion: reduceMotion)) {
            moved = Self.setWeekday(weekday, to: picked, in: store)
        }
        closeMoveSheet(movedTo: moved == nil ? nil : picked.first?.id)
        if let moved {
            arriveOnPaper(moved.undo, to: weekday)
            show(moved)
        }
    }

    /// 요일 미정 요리들에 요일을 정하고 실행취소 토스트를 돌려줘요. 적은 순서 · 완료 · 그은 선은 그대로예요.
    static func setWeekday(_ weekday: Int, to dishes: [MealPlanEntry], in store: MealPlanStore) -> MealToast? {
        move(dishes.filter { $0.weekday == nil }, to: weekday, in: store)
    }

    #if DEBUG
    /// 확인용: 시트를 열고 앞에서부터 `count`개를 골라 둬요.
    private func openMoveSheetForDebug(_ weekday: Int, selecting count: Int) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            var target = MealMoveTarget(weekday: weekday, entries: MealPlannerDay.unset(entries: entries))
            guard !target.dishes.isEmpty else { return }
            target.selected = Set(target.dishes.prefix(count).map(\.id))
            moveTarget = target
        }
    }
    #endif

    /// 요일을 정해요 (`nil`이면 다시 요일 미정) — 리스트가 줄을 저장하는 것과 같은 길(`MealPlanStore.update`). 이름은 그대로예요.
    /// 다 만든 요리도 바꿔요 — 그은 선 · 완료는 그대로 (글자 고치기는 여전히 막혀요).
    @discardableResult
    static func assign(_ weekday: Int?, to entry: MealPlanEntry, in store: MealPlanStore) -> Bool {
        (try? store.update(entry, name: entry.name, weekday: weekday)) != nil
    }

    // MARK: 포스트잇에 바로 적기 (결정 2026-12-28, Figma 1929:51529 · 1929:52967 · 1929:54386)

    private var paperEditor: MealPaperEditor? {
        guard let paper, let editing else { return nil }
        let entryID: UUID? = if case .entry(let id) = editing { id } else { nil }
        let weekday = paper.weekday
        // 종이를 옮겨 간 뒤 앞 종이의 칸이 늦게 보낸 글자는 버려요 — 누른 요리 이름을 덮어쓰지 않게.
        let text = Binding(get: { draft }, set: { new in
            if let now = self.paper, now.weekday == weekday { draft = new }
        })
        return MealPaperEditor(weekday: weekday, entryID: entryID, afterID: paper.after, text: text, reset: editorReset,
                               onReturn: { submitOnPaper(selection: $0) },
                               onBackspaceAtStart: backspaceOnPaper,
                               onFocusChange: focusChanged, onClose: endEditing)
    }

    /// 종이의 빈 곳을 눌렀어요: 쓰는 중이면 리스트 뷰처럼 닫기만 하고, 아니면 그 종이에 새 줄을 써요.
    private func tapPaper(_ weekday: Int?) {
        if editing != nil {
            endEditing()
        } else if canOpenMenu { // 꾹 눌러 메뉴를 연 손가락을 떼는 것은 누르기가 아니에요.
            startWriting(on: weekday)
        }
    }

    /// VoiceOver 동작 "수요일에 요리 적기". 다른 종이에 쓰던 중이면 닫을 때처럼 저장하고 그 종이로 옮겨 가요.
    private func write(on weekday: Int?) {
        guard let paper, editing != nil else {
            if canOpenMenu { startWriting(on: weekday) }
            return
        }
        guard paper.weekday != weekday else { return }
        finishComposing()
        MealLineField.holdFocus()
        // 닫았다 다시 열지 않고 바로 옮겨 가요 — 키보드가 내려갔다 툭 올라오지 않게.
        animatePaper { savePaperDraftInPlace() }
        guard !MealPlanStore.isFull(store.entries(weekKey: weekKey)) else {
            endEditing()
            show(MealToast(message: Self.pageFullMessage, icon: nil))
            return
        }
        startWriting(on: weekday)
    }

    /// 조합 중인 글자를 먼저 끝내요 — 옮겨 간 뒤에 끝나면 새 줄에 옛 글자가 들어가요.
    private func finishComposing() {
        if let field = MealLineField.Field.focused, field.markedTextRange != nil { field.unmarkText() }
    }

    private func startWriting(on weekday: Int?) {
        showsTooltip = false
        // `entries`(Query)는 다음 그리기에서야 늘어나서 저장소에서 바로 봐요 (담은 요리를 막 옮긴 뒤 `직접 쓰기`).
        guard !MealPlanStore.isFull(store.entries(weekKey: weekKey)) else {
            show(MealToast(message: Self.pageFullMessage, icon: nil))
            return
        }
        animatePaper {
            paper = MealPaperSession(weekday: weekday)
            edit(.new, name: "", weekday: weekday)
        }
    }

    /// 종이에 쓰던 중이면 저장하고 닫아요 (VoiceOver로 다른 요리를 지우거나 완료함).
    private func finishPaper() {
        if paper != nil { endEditing() }
    }

    /// 종이가 펼쳐지고 길어지는 움직임. 동작 줄이기면 바로.
    /// `keepsRows`: 종이 높이와 아래 종이들만 움직이고 줄은 바로 바꿔요 — 같은 글자 · 다른 줄의 글자가 겹쳐 지나가지 않게.
    private func animatePaper<Result>(keepsRows: Bool = false, _ change: () -> Result) -> Result {
        var transaction = Transaction(animation: reduceMotion ? nil : .easeOut(duration: 0.2))
        transaction.keepsPaperRows = keepsRows
        return withTransaction(transaction, change)
    }

    /// 쓰는 종이에 보이는 요리들 (적은 순서). 리스트 뷰의 빈 줄은 종이에 없어서 빼요.
    private var paperEntries: [MealPlanEntry] {
        store.entries(weekKey: weekKey).filter { $0.weekday == paper?.weekday && MealPlanStore.counts($0) }
    }

    /// 쓰던 글자를 이 종이에 저장하고 그 줄을 돌려줘요. 포스트잇엔 빈 줄이 없어서, 글자가 없으면 줄을 지워요 (nil).
    /// 고쳐 쓰던 줄이 그 사이 다른 기기에서 지워졌으면 새 줄로 남겨요.
    @discardableResult
    private func savePaperDraft(_ name: String? = nil) -> MealPlanEntry? {
        guard let paper, let editing else { return nil }
        let name = name ?? draft
        let current: MealPlanEntry? = if case .entry(let id) = editing { store.entry(id: id) } else { nil }
        guard !MealPlanStore.normalizedName(name).isEmpty else {
            if let current { _ = try? store.delete(current) }
            return nil
        }
        if let current, current.id == paper.tapped, current.name != MealPlanStore.normalizedName(name) { renamedDish = true }
        let saved: MealPlanEntry?
        if current == nil, let after = paper.after.flatMap({ store.entry(id: $0) }) {
            saved = try? store.add(name: name, weekday: paper.weekday, after: after)
        } else {
            saved = try? store.saveDraft(current, name: name, weekday: paper.weekday)
        }
        guard let saved else { return nil }
        settledID = saved.id
        // 접혀 있던 요일 미정 종이는 적은 요리가 보이게 펼쳐 둬요.
        if paper.weekday == nil {
            toggledUnset = true
            memory.isUnsetExpanded = true
        }
        return saved
    }

    /// return: 저장하고 같은 종이의 다음 줄로. 빈 줄이면 끝나요 (리스트 뷰는 빈 줄을 하나 더 남겨요 — 포스트잇엔 빈 줄이 없어요).
    /// 글자 가운데면 리스트 뷰처럼 두 줄로 나눠요 (둘 다 이 종이).
    private func submitOnPaper(selection: Range<Int>) -> MealEditorReset? {
        guard let paper, let editing else { return nil }
        guard !MealPlanStore.normalizedName(draft).isEmpty else {
            endEditing()
            return nil
        }
        let others = store.entries(weekKey: weekKey).filter { editing != .entry($0.id) }
        let action = MealLineEditing.returnPressed(current: .init(name: draft, weekday: paper.weekday), selection: selection,
                                                   dishCount: MealPlanStore.dishCount(others) + 1,
                                                   lineCount: others.count + 1)
        return animatePaper {
            switch action {
            case .newLineBelow:
                guard let saved = savePaperDraft() else { return nil }
                if MealPlanStore.isFull(store.entries(weekKey: weekKey)) {
                    show(MealToast(message: Self.pageFullMessage, icon: nil))
                    return edit(.entry(saved.id), name: saved.name, weekday: paper.weekday)
                }
                // 적힌 요리에서 누르면 리스트 뷰처럼 바로 아래에, 맨 아래 새 줄에서 누르면 그대로 맨 아래에.
                if editing != .new || paper.after != nil { self.paper?.after = saved.id }
                return edit(.new, name: "", weekday: paper.weekday)
            case .split(let upper, let lower):
                // 맨 앞에서 누르면 윗줄이 비어요 — 빈 줄은 안 만들어요.
                guard !upper.isEmpty, let saved = savePaperDraft(upper),
                      let inserted = try? store.add(name: lower, weekday: paper.weekday, after: saved) else { return nil }
                return edit(.entry(inserted.id), name: inserted.name, weekday: paper.weekday, cursor: 0)
            case .keep:
                savePaperDraftInPlace()
                show(MealToast(message: Self.pageFullMessage, icon: nil))
                return nil
            }
        }
    }

    /// 빈 칸 · 맨 앞 ⌫: 리스트 뷰와 같은 규칙으로 같은 종이의 윗줄 요리로 올라가요 (전부터 있던 요리도, 사용자 결정 2026-12-28).
    /// 종이의 첫 줄 맨 앞에서 멈추고 다른 종이로는 안 넘어가요.
    private func backspaceOnPaper() -> MealEditorReset? {
        guard let paper, let editing else { return nil }
        let currentID: UUID? = if case .entry(let id) = editing { id } else { nil }
        let previous = MealPaperLine.above(paperEntries, editing: currentID, after: paper.after).last
        // 요일은 종이가 정해서 태그 규칙은 안 써요.
        let action = MealLineEditing.backspaceAtStart(
            current: .init(name: draft, weekday: nil),
            previous: previous.map { .init(name: $0.name, weekday: nil, isDone: $0.isDone) })
        func deleteCurrent() {
            if let currentID, let current = store.entry(id: currentID) { _ = try? store.delete(current) }
        }
        switch action {
        case .none, .removeTag:
            return nil
        case .deleteLineAndClose:
            // 윗줄이 그은 요리라 못 올라가요: 빈 줄만 지우고 키보드를 내려요. 포커스는 `endEditing`처럼 종이 움직임 밖에서 먼저.
            MealLineField.Field.focused?.resignFirstResponder()
            animatePaper {
                deleteCurrent()
                closeEditor()
            }
            return nil
        // 줄은 바로 바꾸고 종이 높이만 부드럽게 — 길게 눌러 이어 지울 때 글자가 겹쳐 지나가지 않게.
        case .deleteLine:
            guard let previous else { return nil }
            return animatePaper(keepsRows: true) {
                deleteCurrent()
                return edit(.entry(previous.id), name: previous.name, weekday: paper.weekday)
            }
        case .mergeIntoPrevious(let name, _, let cursor):
            guard let previous else { return nil }
            return animatePaper(keepsRows: true) {
                deleteCurrent()
                try? store.update(previous, name: name, weekday: paper.weekday)
                return edit(.entry(previous.id), name: name, weekday: paper.weekday, cursor: cursor)
            }
        }
    }

    /// 키보드를 닫지 않고 저장해요 (앱이 뒤로 갈 때). 다음에 또 저장해도 줄이 두 번 생기지 않게 그 줄을 고쳐 쓰는 걸로 바꿔요.
    private func savePaperDraftInPlace() {
        editing = savePaperDraft().map { .entry($0.id) } ?? .new
    }

    // MARK: 공책

    private var notebook: some View {
        GeometryReader { proxy in
          ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: Layout.rowSpacing) {
                    ForEach(lines) { line in
                        switch line {
                        case .row(let entry): row(entry)
                        case .editor: editorRow(prompt: editing == .new && entries.isEmpty ? Layout.placeholder : nil)
                        }
                    }
                    if editing == .new {
                        EmptyView()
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
                .modifier(MealScrollMemory(scroller: scroller, start: memory.listOffset) { memory.listOffset = $0 })
                .background(alignment: .top) { NotebookPaper(.notebook) }
                .background {
                    // 열린 줄 밀기가 있으면 꾹 눌러도 메뉴는 안 떠요 (먼저 닫아요).
                    LongPressCatcher(canPress: { openSwipe == nil && listDish(at: $0).map(canPressMenu) == true },
                                     onPress: { listDish(at: $0).map { openMenu($0, from: .list) } })
                }
                // 공책 왼쪽 여백(Figma `Leftside` `1648:40781`: x 0–24 흰 바탕 + 가로 줄 + 오른쪽 여백 선)은 줄들 **위** 층이에요 —
                // 밀린 줄 글자 · 나오는 완료 버튼이 여백 선 아래로 들어가요 (사용자 휴대폰 피드백 2026-12-12, Figma `1647:40597` · `1648:41484`).
                .overlay(alignment: .topLeading) { NotebookMarginCover() }
                // 스크롤하면 열린 줄 밀기를 닫아요 (iOS 기본처럼, QA 2026-12-12). 목록 위 끝의 화면 y가 움직이면 스크롤 —
                // iOS 17 · 18 같은 길 (`onScrollPhaseChange` · `onScrollGeometryChange`는 18+라 안 써요).
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
                    if openSwipe != nil, let last = listTop, Self.scrolled(from: last, to: top) { openSwipe = nil }
                    listTop = top
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollDisabled(menus?.liftedID != nil)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { notebookViewport = $0 }
            // 쓰는 동안 목록 아래에 요일 고르기 띠(48) + 띠 아래 8만큼 자리를 더해요 — 마지막 줄도 띠 위로 올라와요 (QA 버그 1).
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if editing != nil {
                    Color.clear.frame(height: Layout.dayPickerInset).allowsHitTesting(false)
                }
            }
            // 쓰는 줄이 늘 띠 위에 보이게 스크롤해요: 줄을 고를 때 · return · ⌫로 줄이 바뀔 때 · 글자를 칠 때 · 키보드가 올라와
            // 보이는 높이가 바뀔 때 (QA 버그 1).
            .onChange(of: editing) { _, _ in revealEditor(scroller) }
            .onChange(of: editorReset.token) { _, _ in revealEditor(scroller) }
            .onChange(of: draft) { _, _ in revealEditor(scroller, animated: false) }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in revealEditor(scroller) }
            // 카드 고르기에서 돌아오면: 새로 들어간 첫 줄까지 스크롤 · 새 줄 강조 (사용자 결정 2026-12-13 A안).
            .task(id: arrival?.token) {
                await runArrival(on: nil) {
                    guard let ids = arrival?.ids, let target = Self.arrivalScrollTarget(inserted: ids, in: entries) else { return }
                    scroller.scrollTo(target.uuidString, anchor: .center)
                }
            }
          }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    /// 쓰는 줄(입력 칸)이 보이게 가장 적게 스크롤해요. 줄이 새로 그려진 다음에 재도록 한 박자 뒤에 해요.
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

    /// 목록 아래 빈 곳 높이. 줄 하나(이름 28 + 간격 16) = 공책 줄 간격 44, 줄바꿈된 이름은 줄마다 공책 줄 하나(44) 더 (결정 2026-12-22).
    private func blankHeight(viewport: CGFloat) -> CGFloat {
        let lines = CGFloat(entries.count + 1)
        let used = Layout.listTop + lines * NotebookPaper.Notebook.lineSpacing
            + Self.wrappedExtraHeight(entries.map { ($0.name, nameWidth($0)) },
                                      tagDrops: entries.filter { rowFrames.tagDropped($0.id) }.count)
        return max(Layout.listBottom, viewport - used)
    }

    /// 이름이 두 줄 넘게 바뀐 줄들이 더 차지하는 높이 (기본 글자 크기, 늘어난 줄마다 공책 줄 간격 44).
    /// 태그가 마지막 줄 뒤에 안 들어가 내려간 줄(`tagDrops`)도 한 줄 더.
    static func wrappedExtraHeight(_ rows: [(name: String, width: CGFloat)], tagDrops: Int = 0) -> CGFloat {
        let extra = rows.reduce(0) { $0 + MealNameLines.lines($1.name, width: $1.width).count - 1 } + tagDrops
        return CGFloat(extra) * NotebookPaper.Notebook.lineSpacing
    }

    private func nameWidth(_ entry: MealPlanEntry) -> CGFloat { Self.nameWidth(hasTag: entry.weekday != nil, pageWidth: pageWidth) }

    /// 이름이 줄바꿈되는 폭: 요일 태그가 있으면 280 (태그 자리), 없으면 행 오른쪽 끝까지 (사용자 결정 2026-12-31).
    static func nameWidth(hasTag: Bool, pageWidth: CGFloat) -> CGFloat {
        hasTag ? MealNameLines.maxWidth : max(MealNameLines.maxWidth, pageWidth - Layout.listLeading - Layout.listTrailing)
    }

    private func row(_ entry: MealPlanEntry) -> some View {
        let id = entry.id
        let frames = rowFrames
        // 줄 밀기 (사용자 결정 2026-12-12, Figma `1648:41484` 완료 · `1647:40597` 삭제): 오른쪽 → 완료, 왼쪽 → 삭제.
        // 다 만든 줄은 오른쪽이 되돌리기예요 (Figma `1898:42469`). 연필 · 지우개를 들고 있거나 쓰는 중(키보드)이면 안 밀리고, 빈 줄은 오른쪽이 막혀요.
        return SwipeActionsRow(
            openEdge: openSwipe?.id == id ? openSwipe?.edge : nil,
            onOpenChange: { edge in openSwipe = edge.map { OpenSwipe(id: id, edge: $0) } },
            onSwipeBegan: { swipeBegan(id) },
            isEnabled: Self.swipeEnabled(toolHeld: toolHeld, editing: editing != nil) && menus?.isActive != true,
            allowsLeading: MealPlanStore.counts(entry),
            trailingShift: Layout.swipeDeleteShift,
            leadingOverflow: Layout.swipeLeadingOverflow,
            // 오른쪽으로 밀린 긴 이름은 화면 오른쪽 끝까지 나가요 (2026-12-31 기획 결정).
            trailingOverflow: Layout.listTrailing,
            // 버튼은 흐려지지 않고 여백 가림막(`NotebookMarginCover`) 아래에서 미끄러져 나와요.
            fadesActions: false
        ) {
            MealErasableRow(slot: eraseBoard.slot(id), isDone: entry.isDone) { erasure, isStruck in
                // 둘째 줄부터도 다음 공책 줄(44)에 써요 (사용자 결정 2026-12-22 "추천대로").
                MealRow(entry.name, strikeSeed: isStruck ? (entry.strokeSeed ?? 0) : nil,
                        linePitch: NotebookPaper.Notebook.lineSpacing, nameWidth: nameWidth(entry),
                        onNameFrame: { frames.frames[id] = $0 }, onLineFrame: { frames.setLine($0, for: id) },
                        erasure: erasure) {
                    if let weekday = entry.weekday {
                        weekdayTag(weekday)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.tagFrames[id] = $0 }
                    }
                }
                .background(alignment: .topLeading) { arrivalMark(entry) }
            }
            .opacity(menus?.liftedID == id ? 0 : 1)
        } leading: {
            let toggle = closingSwipe.flatMap { $0.id == id ? $0.toggle : nil } ?? MealDoneToggle(isDone: entry.isDone)
            swipeButton(toggle.title, icon: toggle.icon, kind: .filled) {
                closingSwipe = ClosingSwipe(id: id, toggle: toggle)
                openSwipe = nil
                perform(toggle, on: id)
            }
        } trailing: {
            swipeButton("삭제", icon: .eraser, kind: .tinted) {
                openSwipe = nil
                delete(entry)
            }
        }
        .contentShape(Rectangle())
        // 글자 · 태그를 누르면 고쳐 쓰기, 그 오른쪽 빈 공간은 키보드가 올라와 있으면 내리기(2026-12-11) · 내려가 있으면
        // 글자 끝에서 고쳐 쓰기(2026-12-13, 그은 줄은 안내 토스트), 빈 줄은 어디를 눌러도 그 줄에 쓰기 (`MealStrokeJudge.rowTap`).
        .onTapGesture { location in rowTapped(entry, at: location) }
        .onDisappear { frames.remove(id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(entry))
        .accessibilityAddTraits(.isButton)
        // VoiceOver 두 번 탭은 누른 자리와 상관없이 고쳐 쓰기 (그은 줄은 안내 토스트).
        .accessibilityAction { startEditing(entry) }
        .accessibilityHint(entry.isDone ? "다 만든 요리는 고칠 수 없어요" : "두 번 탭하면 고쳐 써요")
        // 연필 · 지우개 · 줄 밀기의 대신 길 (명세 6장): 안 그은 줄은 "완료"(줄 밀기 완료와 같은 길 · 실행취소 토스트),
        // 그은 줄은 "안 만든 상태로 되돌리기". "삭제"는 모든 줄 (줄 밀기 삭제와 같은 길).
        .accessibilityActions {
            if MealPlanStore.counts(entry) { Button("요일 바꾸기") { openMenu(entry, from: .list) } }
        }
        .accessibilityFocused($focus, equals: .dish(id))
        .accessibilityAction(named: entry.isDone ? Self.restoreActionName : "완료") {
            perform(MealDoneToggle(isDone: entry.isDone), on: id)
        }
        .accessibilityAction(named: "삭제") { delete(entry) }
    }

    /// 줄 밀기 버튼 (Figma `Button/Text` Small: 아이콘 16 + 4 + 글자, 완료 = Filled + 연필, 삭제 = Tinted + 지우개).
    /// 그리는 높이 28(줄과 같음), 누르는 영역은 위아래로 넓혀 44.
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

    /// 줄 밀기가 되는지: 연필 · 지우개를 들고 있지 않고, 쓰는 중(키보드)이 아닐 때 (사용자 결정 2026-12-12 · 쓰는 중은 임시).
    static func swipeEnabled(toolHeld: Bool, editing: Bool) -> Bool { !toolHeld && !editing }

    /// 목록이 세로로 움직였는지 (스크롤) — 0.5pt 아래 떨림은 무시해요.
    static func scrolled(from old: CGFloat, to new: CGFloat) -> Bool { abs(new - old) > 0.5 }

    /// 다른 줄을 밀기 시작하면 열린 줄은 닫혀요 (한 번에 한 줄).
    private func swipeBegan(_ id: UUID) {
        showsTooltip = false
        closingSwipe = nil
        if openSwipe?.id != id { openSwipe = nil }
    }

    /// 열린 줄을 닫았으면 `true` (그 누르기는 닫기만 해요 — iOS 기본처럼).
    private func closeSwipe() -> Bool {
        guard openSwipe != nil else { return false }
        openSwipe = nil
        return true
    }

    /// 요일 태그 (Figma `806:127297` Badge: Neutral 태그 + 요일 그림 12).
    private func weekdayTag(_ weekday: Int) -> some View {
        Tag(Layout.weekdayNames[weekday - 1], icon: DSIcon.weekday(weekday)?.image)
    }

    private func rowLabel(_ entry: MealPlanEntry) -> String {
        var parts = [entry.name.isEmpty ? "빈 줄" : entry.name]
        if let weekday = entry.weekday { parts.append(Layout.weekdayNames[weekday - 1]) }
        if entry.isDone { parts.append("다 만들었어요") }
        return parts.joined(separator: ", ")
    }

    /// 빈 장 첫 줄 안내 글 스타일: 키보드가 있든 없든 `Round/Body Large` 18/28 (사용자 결정 2026-12-14 "있으나 없으나 18로",
    /// 장보기와 같음 — 전엔 키보드가 없으면 Headline 20/32). 줄 칸 높이는 32 그대로, 글자 28이 가운데.
    static var emptyPagePromptStyle: DSTextStyle { DSFont.bodyLarge }

    /// 빈 장 첫 줄 칸 높이 — 키보드가 있든 없든 32 (Figma 식단표 `Row` 높이 32, 안내 글이 18/28이어도 줄 자리는 그대로).
    static var emptyPagePromptRowHeight: CGFloat { DSFont.headline.lineHeight }

    /// 빈 장 첫 줄 안내 (키보드 없음, `text/placeholder`).
    private var placeholderRow: some View {
        Button { startNew() } label: {
            Text(Layout.placeholder)
                .dsFont(Self.emptyPagePromptStyle)
                .foregroundStyle(DSColor.Text.placeholder)
                .lineLimit(1)
                // 칸 높이 32, 글자 28은 세로 가운데 (쓰는 줄 `editorRow`와 같은 자리).
                .frame(maxWidth: .infinity, minHeight: Self.emptyPagePromptRowHeight, alignment: .leading)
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

    /// 쓰는 줄: 입력 칸(글자 폭만큼) + 고른 요일 태그. 태그는 글자(커서) 바로 오른쪽에 붙어요 (사이 8 = 커서 자리 4 + 4).
    /// 요일은 글자 없이도 고를 수 있고, 고르면 태그가 바로 보여요 (2026-12-11 사용자 결정).
    private func editorRow(prompt: String?) -> some View {
        HStack(spacing: DSSpacing.s1) {
            MealLineField(text: $draft,
                          reset: editorReset,
                          placeholder: prompt ?? "요리 이름",
                          placeholderStyle: prompt == nil ? DSFont.bodyLarge : Self.emptyPagePromptStyle,
                          onReturn: { submit(selection: $0) },
                          onBackspaceAtStart: backspaceAtStart,
                          onFocusChange: focusChanged)
            if let weekday = draftWeekday { weekdayTag(weekday) }
        }
        .frame(maxWidth: .infinity,
               minHeight: prompt == nil ? MealRow<EmptyView>.height : Self.emptyPagePromptRowHeight,
               alignment: .leading)
        // 쓰는 줄의 글자 · 태그 오른쪽 빈 공간을 누르면 키보드를 내려요 (다른 적은 줄과 같아요). 입력 칸은 UIKit이라 칸 안 누르기는 칸이 받아요.
        .contentShape(Rectangle())
        .onTapGesture { tapBlank() }
    }

    // MARK: 요일 고르기 · 툴팁 · 아래 그림

    @ViewBuilder
    private var dayPicker: some View {
        // Figma `657:24954`: 키보드 위 8. 글자가 없어도 보여요 — 요일을 먼저 고를 수 있어요 (2026-12-11 사용자 결정).
        if editing != nil, paper == nil {
            VStack(alignment: .trailing, spacing: Layout.doneButtonGap) {
                // 키보드 내리기 체크 버튼 (사용자 결정 2026-12-11, Figma `657:24954` `1583:25311`): 쓰던 줄을 저장하고 키보드를 내려요.
                // DS `IconButton` Tinted: 원 44 · 체크 20 · 아래 테 4, 색은 `Button/Text` Tinted와 같은 토큰 (사용자 결정).
                IconButton(.check, label: "키보드 내리기", style: .tinted) { endEditing() }
                    .accessibilityHint("적은 줄을 저장해요")
                    .frame(width: DSSize.s11, height: DSSize.s11)
                    .padding(.trailing, Layout.doneButtonGap - DSSpacing.s2)
                DayPicker(selection: $draftWeekday)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { dayPickerTop = $0 }
            }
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
        Self.showsImportCard(finished: importFinished, page: entries, canImport: store.canImportLastWeek(now: now))
    }

    /// 가져오기 카드를 보일지: 그 주 카드가 안 끝났고(× · 가져오기 · 요리 저장 전) · 빈 장이고 · 가져올 요리가 있을 때.
    /// (쓰는 중엔 연필 · 지우개 · 카드 층을 통째로 숨겨요.)
    static func showsImportCard(finished: Bool, page: [MealPlanEntry], canImport: Bool) -> Bool {
        !finished && MealPlanStore.isBlankPage(page) && canImport
    }

    private var bottomDecor: some View {
        let cardShown = showsImportCard
        return MealStationeryLayer(
            pencilBottom: Layout.pencilBottom,
            // 카드가 떠 있으면 연필 · 지우개는 그 뒤로 가려요 (Figma 1985:56222).
            eraserBottom: Layout.eraserBottom,
            onToolStart: {
                showsTooltip = false
                openSwipe = nil
                // 끌기가 끝났다는 알림 없이 끊긴 지우개 끌기가 남아 있으면 먼저 마무리해요 (흐려진 줄이 남지 않게).
                if !eraseBoard.model.judged.isEmpty { eraserEnded() }
            },
            pencilStart: { MealStrokeJudge.pencilStart(path: $0, rows: judgeRows) },
            onPencilEnd: pencilEnded,
            onEraserMove: eraserMoved,
            onEraserEnd: eraserEnded,
            onToolHeldChange: { held in
                toolHeld = held
                if held { openSwipe = nil }
            }
        ) {
            if cardShown {
                importCard
                    .padding(.horizontal, DSSpacing.s5)
                    .padding(.bottom, Layout.importCardBottom)
            }
        }
        // 화면 전체를 채워 아래 끝(홈 인디케이터 자리까지)에서 재요. 키보드가 떠 있어도 자리는 그대로예요.
        .pinnedToScreenBottom(ignoring: .all, alignment: .bottomTrailing)
    }

    // MARK: 토스트 (명세 3-8 · 10-12 · 10-18)

    /// 앱 틀에 올릴 토스트. 자리는 앱 공통 규칙(탭 바 영역 위 8 — `Toast.bottomInset`)을 앱 틀이 정하고, 가져오기 카드가 있으면 카드 위 8,
    /// 쓰는 중이면 요일 띠 · 체크 버튼 위 8.
    private var hostedToast: HostedToast? {
        guard let toast else { return nil }
        // 쓰는 중(키보드 위)엔 요일 띠 · 체크 버튼 위 8 — 키보드가 탭 바를 가려 탭 바 규칙 대신 이 자리.
        let onPaper = toolsGate.hidesTabBar(isWritingOnPaper: paper != nil)
        let minBottom: CGFloat? = onPaper
            ? nil
            : editing != nil
            ? HostedToast.keyboardGap(accessory: Layout.dayPickerInset)
            : showsImportCard && picker == nil
            ? Layout.importCardBottom + importCardHeight + DSSpacing.s2
            : nil
        return HostedToast(id: toast.id, message: toast.message, icon: toast.itemIcon,
                           actionTitle: toast.undo.isEmpty ? nil : "실행취소",
                           action: toast.undo.isEmpty ? nil : { undo(toast) },
                           minBottom: minBottom,
                           // 종이에 쓰는 중엔 키보드 위에 띠가 없어서 키보드 위 8 (장보기와 같아요).
                           keyboardBottom: onPaper ? HostedToast.keyboardGap() : nil,
                           // 탭 바를 숨기는 건 카드 고르기(선택한 메뉴 보기)뿐 — 닫혀 있으면 탭 바가 보여요. 고르기를 닫으며 띄운
                           // 담았어요 토스트도 처음부터 탭 바 위 자리에 (앱 틀의 숨김 값은 고르기가 다 사라진 뒤에 풀려요, QA 2026-12-13).
                           tabBarShown: picker == nil,
                           appearsInPlace: toast.appearsInPlace)
    }

    private func show(_ new: MealToast) {
        withAnimation(.snappy(duration: 0.25)) { toast = new }
        Toast.announce(new.message)
    }

    /// 지난주 요리 가져오기 카드 (Figma `1985:56222` 리스트 뷰 · `2005:48223` 포스트잇 뷰: 요정 · 문구 · 요리보기 · × 한 줄).
    private var importCard: some View {
        GuideCard(actionPlacement: .trailing, closeLabel: "닫기", onClose: dismissImport,
                  leadingSpacing: DSSpacing.s3, shadow: DSShadow.float) {
            FairyView(mouth: .closed, hopCount: 0)
        } message: {
            Text(MealImportText.card)
        } action: {
            Button(MealImportText.open, action: openImportSheet)
                .buttonStyle(TextButtonStyle(.tinted, size: .small))
                .accessibilityHint(MealImportText.openHint)
                .accessibilityFocused($focus, equals: .importCard)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { importCardHeight = $0 }
    }

    // MARK: 동작

    private func startNew(allowsTooltip: Bool = true) {
        openSwipe = nil
        guard !isFull else { return }
        if editing != nil { commit() }
        guard !isFull else { return }
        if allowsTooltip, entries.isEmpty, !tooltipShown {
            // 첫 방문 · 첫 입력 때 한 번만 (명세 10-17).
            tooltipShown = true
            showsTooltip = true
        }
        edit(.new, name: "", weekday: nil)
    }

    private func rowTapped(_ entry: MealPlanEntry, at location: CGPoint) {
        // 꾹 눌러 메뉴를 연 손가락을 떼는 것은 누르기가 아니에요.
        guard menus?.isActive != true else { return }
        if closeSwipe() { return }
        // 요리가 99개면 빈 줄에 더 쓸 수 없어요 — 꽉 참 토스트 (빈 줄에 쓰면 100번째 요리가 돼서).
        if entry.name.isEmpty, editing != .entry(entry.id), Self.blocksBlankRow(entries) {
            if editing != nil { endEditing() }
            show(MealToast(message: Self.pageFullMessage, icon: nil))
            return
        }
        let local = rowFrames.localContent(entry.id, hasTag: entry.weekday != nil)
        let end = MealStrokeJudge.contentEnd(atY: location.y, lines: local.lines, tag: local.tag)
        let action = MealStrokeJudge.rowTap(x: location.x, contentEnd: end,
                                            isBlank: entry.name.isEmpty, keyboardUp: editing != nil)
        switch action {
        case .edit where entry.isDone: showDoneLocked()
        case .edit: startEditing(entry)
        case .dismiss: tapBlank()
        }
    }

    /// 그은(다 만든) 줄은 고쳐 쓸 수 없어요 — 누르면 안내 토스트 (사용자 실기기 결정 2026-12-11).
    /// 아이콘은 연필 안내 토스트와 같은 연필 (그은 줄 = 연필로 한 일이라서).
    private func showDoneLocked() {
        showsTooltip = false
        show(MealToast(message: Self.doneLockedMessage, icon: .pencil))
    }

    /// 빈 줄을 고쳐 쓰지 못하는 장: 요리가 이미 99개 (빈 줄에 이름을 쓰면 100번째가 돼요).
    static func blocksBlankRow(_ list: [MealPlanEntry]) -> Bool {
        MealPlanStore.dishCount(list) >= MealPlanStore.maxDishesPerWeek
    }

    private func startEditing(_ entry: MealPlanEntry) {
        guard !entry.isDone else { showDoneLocked(); return }
        if entry.name.isEmpty, Self.blocksBlankRow(entries) {
            show(MealToast(message: Self.pageFullMessage, icon: nil))
            return
        }
        if editing != nil { commit() }
        showsTooltip = false
        edit(.entry(entry.id), name: entry.name, weekday: entry.weekday)
    }

    /// 쓰는 줄을 바꿔요. 입력 칸이 없었으면 화면에 들어오는 순간 바로 포커스를 잡아요 (`MealLineField`, B2).
    /// 돌려주는 값은 입력 칸에 바로 넣을 글자 · 커서예요 (return · ⌫ 콜백에서 그대로 돌려줘요).
    @discardableResult
    private func edit(_ target: EditTarget, name: String, weekday: Int?, cursor: Int? = nil) -> MealEditorReset {
        toolsGate.startedWriting()
        editing = target
        draft = name
        draftWeekday = weekday
        editorReset = editorReset.next(text: name, cursor: cursor)
        return editorReset
    }

    private func tapBlank() {
        // 꾹 눌러 메뉴를 연 손가락을 떼는 것은 누르기가 아니에요.
        guard menus?.isActive != true else { return }
        showsTooltip = false
        if closeSwipe() { return }
        if editing != nil {
            endEditing()
        } else {
            startNew()
        }
    }

    /// 입력 칸 포커스가 빠졌어요 (키보드를 끌어 내림 등). 줄을 옮기는 동안 잠깐 빌 수 있어서, 한 박자 뒤에도 비어 있으면 닫아요.
    private func focusChanged(_ focused: Bool) {
        guard !focused else { return }
        DispatchQueue.main.async {
            if !MealLineField.isAnyFieldFocused, editing != nil { endEditing() }
        }
    }

    private var editingEntry: MealPlanEntry? {
        guard case .entry(let id) = editing else { return nil }
        // `entries`(Query)는 다음 그리기에서야 바뀌어서, 막 저장한 줄도 찾게 저장소에서 바로 봐요 (화면이 사라질 때 저장).
        return store.entry(id: id)
    }

    /// 쓰는 줄 바로 윗줄 (새 줄이면 마지막 줄). 맨 첫 줄이면 nil.
    private var previousEntry: MealPlanEntry? {
        switch editing {
        case .new: return entries.last
        case .entry(let id):
            guard let index = entries.firstIndex(where: { $0.id == id }), index > 0 else { return nil }
            return entries[index - 1]
        case nil: return nil
        }
    }

    /// return: 요일을 골랐든 안 골랐든 **항상 줄바꿈** — 지금 줄을 저장하고(빈 줄도) 바로 아래 새 줄로. 키보드는 그대로예요
    /// (2026-12-11 사용자 결정). 요리가 99개 차면(빈 줄은 안 셈) 줄은 더 생기지 않고 지금 줄에 남아요.
    /// 글자 가운데 · 맨 앞에서 누르면 메모장처럼 두 줄로 나눠요 (사용자 결정 2026-12-11 "두 줄로 나누기", `MealLineEditing.returnPressed`):
    /// 커서 앞 글자는 이 줄(요일 태그도 이 줄), 커서 뒤 글자는 바로 아래 새 줄, 커서는 아랫줄 맨 앞. 나누면 요리 99개를 넘으면 안 나눠요(임시).
    /// 입력 칸에 넣을 새 글자를 돌려줘요 (그대로면 nil).
    private func submit(selection: Range<Int>) -> MealEditorReset? {
        showsTooltip = false
        guard editing != nil else { return nil }
        // 지금 쓰는 줄은 입력 칸의 글자로 세요 (저장된 이름이 아니라).
        let others = entries.filter { editing != .entry($0.id) }
        let current = MealPlanStore.normalizedName(draft).isEmpty ? 0 : 1
        let action = MealLineEditing.returnPressed(current: .init(name: draft, weekday: draftWeekday),
                                                   selection: selection,
                                                   dishCount: MealPlanStore.dishCount(others) + current,
                                                   lineCount: others.count + 1)
        switch (editing, action) {
        case (.new, .newLineBelow):
            switch Self.returnOnNewLine(name: draft, weekday: draftWeekday, in: store) {
            case .nextLine: return edit(.new, name: "", weekday: nil)
            case .stay(let saved):
                show(MealToast(message: Self.pageFullMessage, icon: nil))
                return edit(.entry(saved.id), name: saved.name, weekday: saved.weekday)
            case nil: return nil
            }
        case (.entry, .newLineBelow):
            guard let entry = editingEntry else { return nil }
            try? store.update(entry, name: draft, weekday: draftWeekday)
            // 꽉 찼으면 새 줄 없이 지금 줄에 남아요 (새 줄을 써도 요리를 더 못 적어서).
            if MealPlanStore.isFull(store.entries(weekKey: weekKey)) {
                show(MealToast(message: Self.pageFullMessage, icon: nil))
                return nil
            }
            guard let inserted = try? store.add(name: "", after: entry) else { return nil }
            return edit(.entry(inserted.id), name: "", weekday: nil)
        case (.new, .split(let upper, let lower)):
            guard let saved = try? store.add(name: upper, weekday: draftWeekday),
                  let inserted = try? store.add(name: lower, after: saved) else { return nil }
            return edit(.entry(inserted.id), name: inserted.name, weekday: nil, cursor: 0)
        case (.entry, .split(let upper, let lower)):
            guard let entry = editingEntry else { return nil }
            try? store.update(entry, name: upper, weekday: draftWeekday)
            guard let inserted = try? store.add(name: lower, after: entry) else { return nil }
            return edit(.entry(inserted.id), name: inserted.name, weekday: nil, cursor: 0)
        case (_, .keep):
            // 요리 99개가 차서 안 나눠요(임시): 지금 줄을 그 자리에서 저장만 하고 커서도 그 자리 + 꽉 참 토스트.
            saveDraftInPlace()
            show(MealToast(message: Self.pageFullMessage, icon: nil))
            return nil
        case (nil, _):
            return nil
        }
    }

    enum NewLineReturn: Equatable {
        /// 저장하고 맨 아래 새 줄로.
        case nextLine
        /// 저장했더니 꽉 참 — 새 줄 없이 저장한 줄에 남아요.
        case stay(MealPlanEntry)
    }

    /// 새 줄(맨 아래)에서 글자 끝 return: 지금 줄을 저장(빈 줄도)하고, 꽉 차지 않았으면 다음 새 줄로 (테스트용으로 떼 둔 규칙).
    /// 꽉 참 = 요리 99개(빈 줄은 안 셈) 또는 빈 줄까지 198줄. 저장이 안 되면(이미 꽉 참) nil.
    static func returnOnNewLine(name: String, weekday: Int?, in store: MealPlanStore,
                                at date: Date = .now) -> NewLineReturn? {
        guard let saved = try? store.add(name: name, weekday: weekday, at: date) else { return nil }
        return MealPlanStore.isFull(store.entries(weekKey: saved.weekKey)) ? .stay(saved) : .nextLine
    }

    /// 빈 칸 · 맨 앞에서 ⌫ (한글 조합 중이 아닐 때) — 메모장 규칙 (`MealLineEditing`, 2026-12-11 사용자 결정).
    /// 입력 칸에 넣을 새 글자를 돌려줘요 (그대로면 nil).
    private func backspaceAtStart() -> MealEditorReset? {
        showsTooltip = false
        let previous = previousEntry
        let action = MealLineEditing.backspaceAtStart(
            current: .init(name: draft, weekday: draftWeekday),
            previous: previous.map { .init(name: $0.name, weekday: $0.weekday, isDone: $0.isDone) })
        switch action {
        case .none:
            return nil
        case .removeTag:
            draftWeekday = nil
            return nil
        case .deleteLineAndClose:
            // 윗줄이 그은 줄이라 그 줄로 못 옮겨요: 이 빈 줄만 지우고 키보드를 내려요.
            if let current = editingEntry { _ = try? store.delete(current) }
            stopWriting()
            draft = ""
            draftWeekday = nil
            return nil
        case .deleteLine:
            guard let previous else { return nil }
            if let current = editingEntry { _ = try? store.delete(current) }
            return edit(.entry(previous.id), name: previous.name, weekday: previous.weekday)
        case .mergeIntoPrevious(let name, let weekday, let cursor):
            guard let previous else { return nil }
            if let current = editingEntry { _ = try? store.delete(current) }
            try? store.update(previous, name: name, weekday: weekday)
            return edit(.entry(previous.id), name: name, weekday: weekday, cursor: cursor)
        }
    }

    /// 쓰던 줄을 저장해요. 새 줄은 글자나 요일이 있을 때만 남기고(아무것도 없으면 버려요), 고쳐 쓰던 줄은 지워도 빈 줄로 남아요.
    private func commit() {
        guard let editing else { return }
        switch editing {
        case .new:
            guard Self.keepsNewLine(name: draft, weekday: draftWeekday) else { return }
            _ = try? store.add(name: draft, weekday: draftWeekday, at: .now)
        case .entry:
            if let entry = editingEntry {
                try? store.update(entry, name: draft, weekday: draftWeekday, at: .now)
            }
        }
    }

    /// 새 줄을 남길지: 글자나 고른 요일이 있을 때.
    static func keepsNewLine(name: String, weekday: Int?) -> Bool {
        !MealPlanStore.normalizedName(name).isEmpty || weekday != nil
    }

    /// 쓰는 줄을 키보드를 닫지 않고 저장해요 (앱이 뒤로 갈 때). 새 줄이었으면 이제 그 줄을 고쳐 쓰는 걸로 바꿔요 —
    /// 입력 칸은 같은 자리 · 같은 글자라 그대로예요 (`editorReset`을 바꾸지 않아요).
    private func saveDraftInPlace() {
        guard let editing else { return }
        guard paper == nil else { return savePaperDraftInPlace() }
        let current: MealPlanEntry?
        switch editing {
        case .new:
            guard Self.keepsNewLine(name: draft, weekday: draftWeekday) else { return }
            current = nil
        case .entry: guard let entry = editingEntry else { return }; current = entry
        }
        guard let saved = try? store.saveDraft(current, name: draft, weekday: draftWeekday) else { return }
        if editing == .new { self.editing = .entry(saved.id) }
    }

    /// 저장하고 키보드를 닫아요 (입력 칸이 사라지며 포커스를 놓아요).
    /// 요리가 하나도 없는 장이면 남은 빈 줄을 지워 처음처럼 빈 장(첫 줄 안내 글)으로 돌려요 (사용자 결정 2026-12-14).
    private func endEditing() {
        // 종이 움직임(`animatePaper`) 밖에서 먼저 — 안에서 놓으면 종이 높이가 키보드의 출렁이는 곡선을 따라가요.
        MealLineField.Field.focused?.resignFirstResponder()
        if paper != nil {
            let close = {
                savePaperDraft()
                closeEditor()
            }
            // 있던 요리를 고쳤으면 줄은 그 자리 그대로라 종이 높이만 움직여요.
            let keepsRows = if case .entry = editing { !MealPlanStore.normalizedName(draft).isEmpty } else { false }
            animatePaper(keepsRows: keepsRows, close)
        } else {
            commit()
            closeEditor()
        }
    }

    /// 쓰는 줄이 없어져요 — 키보드가 떠 있으면 다 내려갈 때까지 도구를 숨겨 둬요. `editing`을 비우는 곳은 여기뿐이에요.
    private func stopWriting() {
        toolsGate.stoppedWriting(onPaper: paper != nil)
        // 입력 칸을 지우기 전에 포커스부터 놓아요 — 칸이 먼저 사라지면 키보드가 내려가는 움직임 없이 툭 없어져요.
        MealLineField.Field.focused?.resignFirstResponder()
        editing = nil
    }

    private func closeEditor() {
        stopWriting()
        paper = nil
        _ = try? store.clearBlankPage(inWeekOf: now)
        draft = ""
        draftWeekday = nil
        showsTooltip = false
    }

    // MARK: 연필 · 지우개 (2단계)

    /// 판정할 줄: 지금 화면(리스트 · 플래너)에 보이는 줄 (위 바 뒤 · 화면 밖은 빼요). 고쳐 쓰는 줄은 빼요.
    private var judgeRows: [MealStrokeJudge.RowFrame] {
        screen == .planner
            ? Self.judgeRows(entries, viewport: plannerFrames.viewport) { plannerFrames.box(for: $0.weekday) }
            : Self.judgeRows(entries.filter { editing != .entry($0.id) }, viewport: notebookViewport) { _ in rowFrames }
    }

    /// 순수 계산: 줄 자리 상자(`box`)에 있고 `viewport` 안에 보이는 글자 줄들.
    static func judgeRows(_ entries: [MealPlanEntry], viewport: CGRect,
                          box: (MealPlanEntry) -> RowFrameBox) -> [MealStrokeJudge.RowFrame] {
        // 여러 줄 이름은 글자 줄마다 하나씩 (줄마다 따로 판정 — 사용자 결정 2026-12-22 "추천대로").
        entries.flatMap { entry -> [MealStrokeJudge.RowFrame] in
            let box = box(entry)
            guard let frame = box.frames[entry.id] else { return [] }
            let lines = box.lines(entry.id)
            let pieces = lines.isEmpty ? [frame] : lines
            return pieces.enumerated().compactMap { index, line in
                guard viewport.isEmpty || viewport.contains(CGPoint(x: line.midX, y: line.midY)) else { return nil }
                return MealStrokeJudge.RowFrame(id: entry.id, name: line, isBlank: entry.name.isEmpty, line: index,
                                                origin: frame.origin)
            }
        }
    }

    /// 연필을 뗐어요: 글자 폭 절반 이상 지나간 줄은 모두 다 만든 걸로 (10-10). 못 그었으면 경우에 맞는 안내 토스트 (10-18).
    private func pencilEnded(_ stroke: [CGPoint]) -> Bool {
        let ids: Set<UUID>
        switch MealStrokeJudge.judgePencil(stroke: stroke, rows: judgeRows) {
        case .struck(let struck): ids = Set(struck)
        case .missedEmpty:
            show(MealToast(message: Self.pencilEmptyHint, icon: .pencil))
            return false
        case .tooShort:
            show(MealToast(message: Self.pencilShortHint, icon: .pencil))
            return false
        case .noStroke:
            // 들었다 놓기만 했어요 — 안내 없음 (사용자 결정 2026-12-12).
            return false
        }
        complete(ids)
        return true
    }

    /// 다 만든 걸로 — 연필 밑줄 · 줄 밀기 `완료` · VoiceOver "완료"가 모두 이 길 하나예요 (사용자 결정 2026-12-12 "연필 밑줄과 같게").
    /// 0.2초에 긋기 선이 생기고, 실행취소 토스트(삭제 토스트와 같은 틀)를 띄워요.
    private func complete(_ ids: Set<UUID>) {
        var completed: MealToast?
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            completed = Self.markDone(entries.filter { ids.contains($0.id) }, in: store)
        }
        guard let completed else { return }
        show(completed)
    }

    /// 줄들을 다 만든 걸로 바꾸고 실행취소 토스트를 돌려줘요 (이미 그은 줄 · 빈 줄은 건너뜀 — 바꾼 게 없으면 nil). 연필 · 줄 밀기 공통.
    static func markDone(_ targets: [MealPlanEntry], in store: MealPlanStore) -> MealToast? {
        var done: [UUID] = []
        for entry in targets where !entry.isDone && !entry.name.isEmpty {
            guard (try? store.setDone(entry, true)) != nil else { continue }
            done.append(entry.id)
        }
        return done.isEmpty ? nil : MealToast(completing: done)
    }

    /// 빈 곳(빈 줄 · 줄 아래 빈 화면)에 → 로 그었을 때 (Figma 문구). 들었다 놓기만 했을 때는 안 띄워요 (`PencilResult.noStroke`).
    static let pencilEmptyHint = "다 만든 음식에만 밑줄을 쫙쫙!"
    /// 요리 줄 위에 글자 폭 절반이 안 되게 그었을 때.
    static let pencilShortHint = "조금 더 길게 쓱 그어 주세요!"
    static let deletedMessage = "요리를 삭제했어요."
    /// (임시) 완료 실행취소 토스트 — Figma에 시안이 없어 삭제 토스트 문구에 맞췄어요 (`docs/decisions.md` 미정).
    static func completedMessage(count: Int) -> String {
        count == 1 ? "요리를 완료했어요." : "요리 \(CountText.count(count, "개를")) 완료했어요."
    }
    /// 그은 줄을 눌렀을 때 (사용자가 고른 문구).
    static let doneLockedMessage = "다 만든 요리는 고칠 수 없어요"

    /// 지우개 · 삭제 실행취소 토스트 문구 (사용자 결정 2026-12-12, Figma '식단표/메인/식단추가'): 한 줄 "요리를 삭제했어요.",
    /// 여러 줄 "요리 n개를 삭제했어요." (전 "N줄을 지웠어요"). 줄 밀기 삭제도 같은 문구.
    static func erasedMessage(count: Int) -> String {
        count == 1 ? deletedMessage : "요리 \(CountText.count(count, "개를")) 삭제했어요."
    }

    /// 그은 요리를 안 만든 상태로 되돌린 토스트 (사용자 문구 2026-12-27). 줄 밀기 · 메뉴의 `되돌리기`도 이 문구예요.
    static func restoredMessage(count: Int) -> String {
        (count == 1 ? "" : "요리 \(CountText.count(count, "개를")) ") + "안 만든 상태로 되돌렸어요."
    }

    /// 한 번 끌기에 지운 요리와 되돌린 요리가 섞였을 때.
    static func erasedMessage(deleted: Int, restored: Int) -> String {
        guard restored > 0 else { return erasedMessage(count: deleted) }
        guard deleted > 0 else { return restoredMessage(count: restored) }
        return "요리 \(CountText.count(deleted, "개를")) 삭제하고 \(CountText.count(restored, "개를")) 되돌렸어요."
    }

    static let restoreActionName = "안 만든 상태로 되돌리기"

    /// 지우개가 움직였어요: 문지른 줄은 지워요. 그은 줄은 **선만** 지워 안 만든 요리로 되돌려요 (사용자 결정 2026-12-27,
    /// 2026-12-11 "그은 줄도 줄째 삭제"를 바꿈). 같은 요리는 한 끌기에 한 번만 판정해서, 선을 지운 뒤 삭제하려면 손을 떼고 다시 문질러요.
    /// 왼쪽 → 오른쪽으로 한 번 그어 글자 폭 절반 이상 지나간 줄도 지워요 (사용자 결정 2026-12-11, `PassTracker`).
    /// 연속 지우기 (사용자 결정 2026-12-12): 한 번 끌기에 여러 줄을 지울 수 있어요 — 줄마다 좌우로 문질러야 해요 (`EraserTracker`).
    /// 판정된 줄은 0.15초에 흐려지고 **손을 뗄 때까지 자리를 지켜요** (아랫줄이 지우개 밑으로 올라오지 않게). 손을 떼면 한 번에 지우고
    /// 토스트 하나로 한 번에 되돌려요 (`eraserEnded`).
    /// 지우개 자국 (사용자 결정 2026-12-12): 닿는 순간부터 그 줄 띠 안에서 지나간 자리의 글자 · 긋기 선이 지워져 보이고,
    /// 판정 안 된 줄은 지우개가 그 줄을 벗어나면 0.2초에 되돌아와요. 동작 줄이기가 켜져 있으면 자국 없이 판정 때 바로 감춰요.
    private func eraserMoved(_ point: CGPoint) {
        let rows = judgeRows
        let animates = !reduceMotion
        if animates {
            withAnimation(.easeOut(duration: MealEraseMarks.restoreDuration)) { eraseBoard.update { $0.leave(point, rows: rows) } }
            eraseBoard.update { $0.add(point, rows: rows) }
        }
        for id in eraserTracker.move(to: point, rows: rows) where entries.contains(where: { $0.id == id }) {
            eraseBoard.update { $0.judge(id) }
            withAnimation(animates ? .easeOut(duration: MealEraseMarks.fadeDuration) : nil) { eraseBoard.slot(id).fading = true }
        }
    }

    /// 지우개를 뗐어요: 이번 끌기에 판정된 줄을 한 번에 지우고(그은 줄은 선만) 실행취소 토스트 하나를 띄워요 (한 줄 = "요리를 삭제했어요.",
    /// 여러 줄 = "요리 n개를 삭제했어요."). 판정이 안 된 자국은 0.2초에 되돌려요 (줄 데이터는 그대로). 다음 끌기는 새로 세요.
    private func eraserEnded() {
        eraserTracker = MealStrokeJudge.EraserTracker()
        var ended = (drag: 0, judged: [UUID]())
        withAnimation(reduceMotion ? nil : .easeOut(duration: MealEraseMarks.restoreDuration)) { ended = eraseBoard.end() }
        let done = Set(entries.filter(\.isDone).map(\.id))
        erase(ended.judged.filter { !done.contains($0) }, restoring: ended.judged.filter(done.contains))
        let board = eraseBoard
        let drag = ended.drag
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MealEraseMarks.restoreDuration))
            board.update { $0.finishRestore(drag: drag) }
        }
    }

    /// 줄 밀기 · 메뉴 · VoiceOver 동작의 `완료` / `되돌리기` — 연필 / 지우개로 한 것과 같은 길이에요 (같은 선 · 토스트 · 실행취소).
    private func perform(_ toggle: MealDoneToggle, on id: UUID) {
        finishPaper()
        switch toggle {
        case .complete: complete([id])
        case .restore: erase([], restoring: [id])
        }
    }

    /// 지우개로 판정된 줄들을 판정 순서대로 지우고 토스트 하나를 띄워요 (실행취소는 모두 한 번에 — `undo`가 거꾸로 되돌려요).
    /// `restoring`은 줄을 남기고 긋기 선만 지울 요리들이에요.
    private func erase(_ ids: [UUID], restoring: [UUID] = []) {
        guard !ids.isEmpty || !restoring.isEmpty else { return }
        var removed: [MealUndo] = [], restored: [MealUndo] = []
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            for id in ids {
                guard let entry = entries.first(where: { $0.id == id }),
                      let gone = try? store.delete(entry) else { continue }
                if editing == .entry(id) { stopWriting() }
                removed.append(.deleted(gone))
            }
            restored = Self.unmarkDone(entries.filter { restoring.contains($0.id) }, in: store)
            for id in restoring { eraseBoard.clear(id) }
        }
        // 칸의 모습(흐림)은 그대로 둬요 — 줄이 사라지는 0.2초 동안 글자가 다시 보이지 않게 (d8b1d73).
        for id in ids { eraseBoard.remove(id) }
        guard !removed.isEmpty || !restored.isEmpty else { return }
        if !removed.isEmpty { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { tidyBlankPage() } }
        show(MealToast(erasing: removed, restoring: restored))
    }

    /// 그은 요리들을 안 만든 상태로 (이름 · 요일 · 순서는 그대로). 실행취소하면 같은 선 모양으로 돌아와요.
    static func unmarkDone(_ targets: [MealPlanEntry], in store: MealPlanStore) -> [MealUndo] {
        targets.filter(\.isDone).compactMap { entry in
            let undo = MealUndo.restored(entry.id, doneAt: entry.doneAt, strokeSeed: entry.strokeSeed)
            return (try? store.setDone(entry, false)) == nil ? nil : undo
        }
    }

    /// VoiceOver 동작 "삭제" — 지우개와 같은 실행취소 토스트.
    private func delete(_ entry: MealPlanEntry) {
        finishPaper()
        if editing == .entry(entry.id) { stopWriting() }
        guard let removed = try? store.delete(entry) else { return }
        eraseBoard.remove(entry.id)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { tidyBlankPage() }
        show(MealToast(undoing: [.deleted(removed)]))
    }

    /// 키보드 없이(지우개 · 줄 밀기 삭제 · VoiceOver 삭제) 지운 뒤: 요리가 하나도 안 남았으면 빈 줄을 모두 지워 처음 빈 장(안내 글)으로
    /// (사용자 결정 2026-12-14 "모두 추천대로", 키보드를 닫을 때와 같은 규칙). 실행취소는 지운 요리만 되돌려요 — 정리한 빈 줄은 안 돌아와요.
    private func tidyBlankPage() {
        _ = Self.tidyAfterDelete(in: store, now: now, editing: editing != nil)
    }

    /// 순수 규칙: 쓰는 중(키보드)이면 정리하지 않아요 — 쓰는 줄이 빈 줄일 수 있고, 키보드를 닫을 때 `endEditing`이 정리해요.
    /// 지운 빈 줄 수를 돌려줘요.
    @discardableResult
    static func tidyAfterDelete(in store: MealPlanStore, now: Date, editing: Bool) -> Int {
        guard !editing else { return 0 }
        return (try? store.clearBlankPage(inWeekOf: now)) ?? 0
    }

    /// 실행취소: 지운 줄은 같은 자리 · 같은 값으로 (그은 줄은 같은 선 모양으로) 되돌려요.
    private func undo(_ current: MealToast) {
        // 되돌릴 요리를 종이에서 고쳐 쓰는 중이면 먼저 저장하고 닫아요 — 나중에 저장하면 되돌린 게 다시 바뀌어요.
        if paper != nil, case .entry(let id) = editing, current.undo.contains(where: { $0.changedID == id }) { finishPaper() }
        // 실행취소는 줄 데이터만 되돌려요 — 자국은 모두 치워요.
        eraseBoard.removeAll()
        let undoesImport = current.undo.contains { if case .imported = $0 { true } else { false } }
        // 가져온 요리를 고쳐 쓰는 중이었으면 저장하고 닫아요 (리스트 뷰도).
        if undoesImport, case .entry(let id) = editing, current.undo.contains(where: { $0.changedID == id }) { endEditing() }
        // 담기를 되돌리면 강조도 같이 끝내요.
        if current.undo.contains(where: { if case .inserted = $0 { true } else { false } }) {
            arrival = nil
            arrivalLit = false
        }
        endPaperArrival()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            MealUndo.undoAll(current.undo, in: store)
            toast = nil
            if undoesImport { reopenImportCard() }
        }
    }

    // MARK: 요리 카드 고르기 (3단계, 명세 10-14 · 10-15)

    /// 줄이 꽉 찼을 때 (직접 써서 추가할래요). 숫자는 `MealPlanStore.maxDishesPerWeek`(99).
    static let pageFullMessage = "한 주에 \(CountText.count(MealPlanStore.maxDishesPerWeek, "개까지")) 적을 수 있어요."

    /// 선택한 메뉴를 옮길 때 요리 99개가 차서 못 넣은 요리가 있을 때. (2026-12-12: 빈 줄은 안 세서 "99줄" → "99개")
    static func movePartlyFullMessage(skipped: Int) -> String {
        "\(CountText.count(MealPlanStore.maxDishesPerWeek, "개가")) 다 차서 \(CountText.count(skipped, "개는")) 못 옮겼어요."
    }

    /// 카드 고르기 체크 · `직접 써서 추가할래요 →` 뒤 도착 (사용자 결정 2026-12-13 A안): 옮긴 줄이 있으면 강조 + "요리 n개를 담았어요."
    /// 실행취소 토스트, 없으면 강조 · 토스트 없이 (못 옮긴 안내 `extra`만 있으면 그 토스트만).
    /// - Parameters:
    ///   - extra: 같이 알릴 말 (99개가 차서 못 옮김 · 꽉 참). 옮긴 게 있으면 담았어요 토스트 다음 줄에 붙여 한 토스트로 (문장 끝 줄 바꿈, 사용자 결정 2026-12-13).
    ///   - scrolls: 첫 새 줄까지 스크롤할지 — `직접 써서 추가할래요 →`는 새로 쓰는 줄로 스크롤하니 안 해요.
    private func arrive(_ result: MealPlanStore.MoveResult, extra: String?, scrolls: Bool) {
        // 포스트잇 뷰에서 카드로 담았을 땐 토스트만 — 강조는 요일을 옮길 때만이에요 (`arriveOnPaper`).
        if !result.insertedIDs.isEmpty, screen == .list {
            arrivalLit = false
            arrival = MealArrival(ids: result.insertedIDs, scrolls: scrolls)
        }
        if let toast = Self.arrivalToast(insertedIDs: result.insertedIDs, extra: extra) { show(toast) }
    }

    /// 도착 토스트 — 순수 계산. 옮긴 게 있으면 "요리 n개를 담았어요." (+ `extra`) · 체크 동그라미 · 실행취소(옮긴 줄을 한꺼번에 빼요).
    /// 옮긴 게 없으면 `extra`만 (실행취소 없음), 그것도 없으면 nil (토스트 없음).
    /// 둘 다 고르기 화면이 사라지는 동안 뜨니 밀려 올라오지 않고 탭 바 위 제자리에서 나타나요 (`appearsInPlace`, QA 2026-12-13).
    static func arrivalToast(insertedIDs: [UUID], extra: String?) -> MealToast? {
        if !insertedIDs.isEmpty { return MealToast(moving: insertedIDs, extra: extra) }
        return extra.map { MealToast(message: $0, icon: nil, appearsInPlace: true) }
    }

    /// 도착 토스트 문구 — 사용자 결정 2026-12-13 "요리 n개를 담았어요." + 같이 알릴 말(99개 꽉 참)은 다음 줄에.
    /// 두 문장이면 첫 문장 끝에서 줄을 바꿔요 (사용자 결정 2026-12-13 "문장 끝에서 바꾸기", `Toast.sentences`).
    /// VoiceOver는 줄 바꿈 대신 띄어쓰기로 이어 읽어요 (`Toast.spokenText`).
    static func movedMessage(count: Int, extra: String? = nil) -> String {
        Toast.sentences(["요리 \(CountText.count(count, "개를")) 담았어요.", extra ?? ""])
    }

    /// 도착 뒤 스크롤할 줄 — 새로 들어간 줄 중 공책에서 가장 위 줄 (순수 계산). 공책에 없으면 nil.
    static func arrivalScrollTarget(inserted: [UUID], in list: [MealPlanEntry]) -> UUID? {
        let ids = Set(inserted)
        return list.first { ids.contains($0.id) }?.id
    }

    /// 도착: (그리기 한 박자 뒤) 첫 새 줄까지 스크롤 → 고르기 화면이 사라진 뒤 강조 켜기 → 1초 → 끄기 (`MealArrivalHighlight`).
    /// 포스트잇 뷰도 같은 길이에요 — `paper`가 있는 도착은 포스트잇 뷰가, 없는 도착은 리스트 뷰가 맡아요.
    private func runArrival(on paper: MealArrival.Paper?, scroll: () -> Void) async {
        guard let current = arrival, current.paper == paper else { return }
        let timing = MealArrivalHighlight.self
        // `entries`(Query)는 다음 그리기에서야 새 줄이 들어와요.
        try? await Task.sleep(for: .seconds(timing.scrollDelay))
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        let offset = memory.plannerOffset
        if current.scrolls, editing == nil {
            withAnimation(reduceMotion ? nil : .easeOut(duration: timing.scrollDuration), scroll)
        }
        try? await Task.sleep(for: .seconds(timing.startDelay))
        if paper != nil { await paperScrollStops(from: offset) }
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        withAnimation(timing.animation(on: true, reduceMotion: reduceMotion)) { arrivalLit = true }
        try? await Task.sleep(for: .seconds(timing.visibleDuration(reduceMotion: reduceMotion)))
        guard !Task.isCancelled, arrival?.token == current.token else { return }
        // 띠는 다 흐려진 다음에 치워요. 시간으로 재면 바쁜 기기에서 띠만 먼저 없어지고 목 · 일 종이에 검은 이름이 잠깐 남아요.
        withAnimation(timing.animation(on: false, reduceMotion: reduceMotion)) { arrivalLit = false } completion: {
            if arrival?.token == current.token { arrival = nil }
        }
    }

    /// 포스트잇 뷰: 옮겨 간 자리까지 스크롤했으면 다 멈춘 다음에 강조를 켜요 (결정 2026-12-28 "거기까지 스크롤한 다음 켜요").
    /// 스크롤이 필요 없었으면 바로 돌아가서 리스트 뷰와 같은 시간이에요.
    private func paperScrollStops(from start: CGFloat) async {
        guard !reduceMotion, abs(memory.plannerOffset - start) > 1 else { return }
        let timing = MealArrivalHighlight.self
        try? await Task.sleep(for: .seconds(timing.scrollDuration - timing.startDelay))
        // 바쁜 기기 · 손으로 이어 스크롤할 때도 영영 기다리지는 않아요.
        for _ in 0..<20 {
            let last = memory.plannerOffset
            try? await Task.sleep(for: .milliseconds(34))
            if Task.isCancelled || abs(memory.plannerOffset - last) < 0.5 { return }
        }
    }

    /// 포스트잇 뷰에서 요리를 옮겼어요 (꾹 누르기 메뉴 · 빈 요일의 시트): 옮겨 간 종이의 이름을 모두 강조해요 (사용자 결정 2026-12-28).
    private func arriveOnPaper(_ changes: [MealUndo], to weekday: Int?) {
        endPaperArrival()
        arrivalLit = false
        arrival = .onPaper(changes, to: weekday, isUnsetExpanded: memory.isUnsetExpanded)
    }

    /// 포스트잇 뷰의 강조를 끝내요 (실행취소 · 뷰 바꿈 · 탭 바꿈 — 돌아왔을 때 또 켜지지 않게).
    private func endPaperArrival() {
        guard arrival?.paper != nil else { return }
        arrival = nil
        arrivalLit = false
        arrivalCuts += 1
    }

    private var paperArrival: MealPaperArrival? {
        guard let arrival, arrival.paper != nil else { return nil }
        return MealPaperArrival(arrival: arrival, isLit: arrivalLit) { await runArrival(on: arrival.paper, scroll: $0) }
    }

    /// 새 줄 강조 — 이름 글자 뒤에 깔리는 형광펜 띠 (글자 폭 + 양옆 4, 줄 높이 28). 줄 밀기와 같이 움직여요.
    @ViewBuilder
    private func arrivalMark(_ entry: MealPlanEntry) -> some View {
        if let arrival, arrival.marks(entry.id, on: nil) {
            MealArrivalMark(name: entry.name, wraps: true, width: nameWidth(entry))
                .opacity(arrivalLit ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// `+`(또는 첫 방문): 쓰던 줄을 저장하고 요리 추천을 열어요. 열 때마다 새로 섞고, 담은 요리는 0부터.
    private func openPicker(animated: Bool = true) {
        showsTooltip = false
        openSwipe = nil
        if editing != nil { endEditing() }
        var deck = DishPickerDeck.random()
        #if DEBUG
        if let seed = DebugLaunchOptions.dishPickerSeed { deck = DishPickerDeck(seed: seed) }
        for _ in 0..<DebugLaunchOptions.dishPickerPreadd { deck.addCurrent() }
        #endif
        withAnimation(animated && !reduceMotion ? .easeOut(duration: 0.2) : nil) { picker = deck }
    }

    /// 카드 고르기 오른쪽 위 체크 (추천 · 선택한 메뉴 보기 같은 길, 사용자 결정 2026-12-12 · 2026-12-13): 담은 요리를 마지막 적힌 줄 아래부터
    /// 담은 순서대로 넣고 공책으로. 요리 99개를 넘는 건 넣지 않아요. 도착하면 첫 새 줄로 스크롤 · 강조 · 담았어요 토스트 (`arrive`).
    /// 담은 게 없으면 아무것도 안 넣고 닫기만 (강조 · 토스트 없음). 플래너에서 열었으면 플래너에 그대로 있어요.
    private func commitPicked(_ dishes: [DishCatalog.Dish]) {
        let result = (try? store.moveDishes(dishes))
            ?? MealPlanStore.MoveResult(inserted: 0, skipped: dishes)
        closePicker()
        arrive(result, extra: Self.commitToastMessage(skipped: result.skipped.count), scrolls: true)
    }

    /// 체크로 옮긴 뒤 같이 알릴 말 — 요리 99개가 차서 못 옮긴 게 있을 때만 (순수 계산).
    static func commitToastMessage(skipped: Int) -> String? {
        skipped > 0 ? movePartlyFullMessage(skipped: skipped) : nil
    }

    private func closePicker() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { picker = nil }
    }

    /// `직접 써서 추가할래요 →` 다음에 할 일 — 순수 계산 (사용자 결정 2026-12-12).
    enum TypeInsteadOutcome: Equatable {
        /// 공책 맨 아래 새 줄에 커서 + 키보드.
        case newRow
        case toast(String)
    }

    /// - Parameters:
    ///   - fullAfterMove: 담은 요리를 옮긴 뒤 장이 꽉 찼는지 (`MealPlanStore.isFull` — 요리 99개, 빈 줄은 안 셈).
    ///   - skipped: 요리 99개가 차서 못 옮긴 요리 수.
    static func typeInsteadOutcome(fullAfterMove: Bool, skipped: Int) -> TypeInsteadOutcome {
        if skipped > 0 { return .toast(movePartlyFullMessage(skipped: skipped)) }
        if fullAfterMove { return .toast(pageFullMessage) }
        return .newRow
    }

    /// `직접 써서 추가할래요 →` 뒤 첫 새 줄까지 스크롤할지 — 순수 계산. 새로 쓰는 줄(키보드)이 열리면 그 줄로 스크롤하니 안 하고,
    /// 99개가 차서 새 줄이 안 열리면 체크와 똑같이 첫 새 줄까지 (QA 2026-12-13: 공책이 맨 위에 남아 새 줄 · 강조가 안 보였어요).
    static func typeInsteadScrollsToArrival(_ outcome: TypeInsteadOutcome) -> Bool {
        outcome != .newRow
    }

    /// `직접 써서 추가할래요 →`: 담은 요리를 체크와 같은 규칙(마지막 적힌 줄 아래 · 담은 순서 · 요일 없음 · 빈 줄 그대로 · 요리 99개)으로 옮기고,
    /// 닫고 새 줄(리스트 뷰는 공책 맨 아래, 포스트잇 뷰는 요일 미정 종이)에 커서 + 키보드 (임시: 키보드도 바로 열어요). 다 못 옮겼거나 꽉 찼으면 새 줄 없이 토스트.
    /// 도착은 체크와 같아요 — 옮긴 줄 강조 · 담았어요 실행취소 토스트 (사용자 결정 2026-12-13 A안). 스크롤은 새 줄이 열리면 새로 쓰는 줄 쪽, 99개가 차서 안 열리면 체크처럼 첫 새 줄로 (`typeInsteadScrollsToArrival`).
    private func typeInsteadOfPicker(_ dishes: [DishCatalog.Dish]) {
        var result = MealPlanStore.MoveResult(inserted: 0, skipped: [])
        if !dishes.isEmpty {
            result = (try? store.moveDishes(dishes)) ?? MealPlanStore.MoveResult(inserted: 0, skipped: dishes)
        }
        closePicker()
        // `entries`(Query)는 다음 그리기에서야 늘어나서, 꽉 찼는지는 저장소에서 바로 봐요.
        let full = MealPlanStore.isFull(store.entries(weekKey: weekKey))
        let outcome = Self.typeInsteadOutcome(fullAfterMove: full, skipped: result.skipped.count)
        var extra: String?
        if case .toast(let message) = outcome { extra = message }
        arrive(result, extra: extra, scrolls: Self.typeInsteadScrollsToArrival(outcome))
        // 옮긴 요리가 있으면 빈 공책이 아니라서 첫 입력 툴팁은 띄우지 않아요.
        guard outcome == .newRow else { return }
        // 보던 화면에 그대로 있어요 — 포스트잇 뷰면 요일 미정 종이에 써요 (결정 2026-12-28).
        if screen == .planner { startWriting(on: nil) } else { startNew(allowsTooltip: dishes.isEmpty) }
    }

    // MARK: 지난주 요리 가져오기 (Figma 1990:59264, 결정 2026-12-30)

    /// 장에 요리가 있으면 그 주 카드는 끝으로 기록하고, 카드를 보일지 다시 봐요.
    private func noteImportCard() {
        let finished = MealImportCardRecord().note(page: entries, weekKey: weekKey)
        importFinished = finished || MealImportAskRecord().isCardOff
    }

    private func openImportSheet() {
        guard canOpenMenu, importTarget == nil, importAsk == nil else { return }
        let target = MealImportTarget(entries: store.pendingLastWeekEntries(now: now))
        guard !target.dishes.isEmpty else { return }
        showsTooltip = false
        importTarget = target
    }

    /// 시트의 × · 바깥 누르기 — 아무것도 기록하지 않고 카드로 돌아가요.
    private func closeImportSheet() {
        importTarget = nil
        moveFocus(to: .importCard)
    }

    /// 시트의 `n개 가져오기` · `모두 가져오기`. 두 번 눌러도 한 번만 가져와요.
    private func importDishes(_ ids: [UUID]) {
        guard importTarget != nil, !ids.isEmpty else { return }
        importTarget = nil
        guard let imported = try? store.importLastWeek(ids: Set(ids), now: now), !imported.isEmpty else { return }
        MealImportCardRecord().finish(weekKey: weekKey)
        importFinished = true
        // 가져온 요리는 모두 요일 미정이라, 포스트잇 뷰에서는 그 종이가 펼쳐진 채 맨 위부터 보여요 (사용자 결정 2026-12-30).
        toggledUnset = true
        memory.isUnsetExpanded = true
        memory.plannerOffset = 0
        importCount += 1
        importedToast = MealToast(importing: imported.map(\.id))
    }

    /// 시트가 다 내려간 뒤: 처음이면 다이얼로그 먼저, 아니면 바로 토스트.
    private func finishImport() {
        guard importedToast != nil else { return }
        if !askAboutImport() { showImportedToast() }
    }

    /// 앱에서 한 번만 물어요. 물었으면 true.
    private func askAboutImport() -> Bool {
        guard MealImportAskRecord().consume() else { return false }
        importAsk = MealImportAsk()
        return true
    }

    /// 바깥 누르기 · `좋아!`는 아무것도 안 바꿔요. `이제 안물어봐도 돼`면 카드가 더는 안 나와요.
    private func answerImportAsk(turnsCardOff: Bool = false) {
        guard importAsk != nil else { return }
        importAsk = nil
        if turnsCardOff {
            MealImportAskRecord().turnCardOff()
            importFinished = true
        }
        showImportedToast()
    }

    private func showImportedToast() {
        guard let imported = importedToast else { return }
        importedToast = nil
        show(imported)
        if let first = imported.undo.first?.changedID { moveFocus(to: .dish(first)) }
    }

    /// 덮던 화면이 다 닫힌 다음에야 이 화면이 초점을 받아요.
    private func moveFocus(to target: MealPlannerFocus) {
        guard voiceOverEnabled else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(FloatingSheetMotion.duration + 0.2))
            focus = target
        }
    }

    /// 가져오기를 되돌렸어요: 장이 다시 비었으면 카드도 돌아와요. 그사이 적은 요리가 있거나 카드를 껐으면 안 나와요.
    private func reopenImportCard() {
        guard MealPlanStore.isBlankPage(store.entries(weekKey: weekKey)) else { return }
        MealImportCardRecord().reopen(weekKey: weekKey)
        importFinished = MealImportAskRecord().isCardOff
    }

    private func dismissImport() {
        guard importTarget == nil, importAsk == nil else { return }
        MealImportCardRecord().finish(weekKey: weekKey)
        importFinished = true
        _ = askAboutImport()
    }

    #if DEBUG
    /// 확인용: 시트를 열고 그 줄들(0부터)을 골라 둬요.
    private func openImportSheetForDebug(selecting picks: [Int]) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            var target = MealImportTarget(entries: store.pendingLastWeekEntries(now: now))
            guard !target.dishes.isEmpty else { return }
            target.selected = Set(picks.filter(target.dishes.indices.contains).map { target.dishes[$0].id })
            importTarget = target
            guard DebugLaunchOptions.runsMealImport else { return }
            try? await Task.sleep(for: .seconds(1))
            importDishes(target.dishes.map(\.id).filter(target.selected.contains))
        }
    }
    #endif
}

/// 줄 하나를 지우개 자국 칸과 이어요: 칸을 이 뷰에서 읽어, 자국이 바뀌면 이 줄만 다시 그려요.
/// 판정이 끝난 줄은 남은 글자(태그 포함)를 흐리게 해요. 그은 줄(`isDone`)은 긋기 선만 지우고 흐려요 —
/// `content`의 둘째 값이 지금 선을 그릴지예요.
struct MealErasableRow<Content: View>: View {
    let slot: MealEraseSlot
    let isDone: Bool
    @ViewBuilder let content: (MealRowErasure?, Bool) -> Content

    var body: some View {
        content(slot.mark.map {
            MealRowErasure(strokes: $0.strokes, lineWidth: MealEraseMarks.eraseWidth, strength: $0.strength, strikeOnly: isDone)
        }, isDone && !slot.fading)
        .opacity(slot.fading && !isDone ? 0 : 1)
    }
}

/// 줄 이름 자리 상자. 스크롤할 때마다 바뀌지만 화면을 다시 그릴 필요는 없어서 관찰하지 않아요.
final class RowFrameBox {
    /// 이름 묶음(모든 글자 줄) 자리 (화면 좌표).
    var frames: [UUID: CGRect] = [:]
    /// 글자 줄마다의 자리 (화면 좌표) · 그때 줄 수.
    private var lineFrames: [UUID: (count: Int, frames: [Int: CGRect])] = [:]
    /// 요일 태그 자리 (화면 좌표, 줄 누르기 판정용).
    var tagFrames: [UUID: CGRect] = [:]

    func setLine(_ line: MealRowLineFrame, for id: UUID) {
        var entry = lineFrames[id] ?? (line.count, [:])
        if entry.count != line.count { entry = (line.count, [:]) }
        entry.frames[line.index] = line.frame
        lineFrames[id] = entry
    }

    /// 글자 줄 자리들 (위에서부터). 아직 다 안 쟀으면 빈 배열.
    func lines(_ id: UUID) -> [CGRect] {
        guard let entry = lineFrames[id] else { return [] }
        let frames = (0..<entry.count).compactMap { entry.frames[$0] }
        return frames.count == entry.count ? frames : []
    }

    /// 줄 누르기용: 글자 줄 · 태그 자리 (이름 묶음 왼쪽 위 = 0 기준 — 줄을 누른 자리와 같은 기준).
    func localContent(_ id: UUID, hasTag: Bool) -> (lines: [CGRect], tag: CGRect?) {
        guard let frame = frames[id] else { return ([], nil) }
        let shift = { (rect: CGRect) in rect.offsetBy(dx: -frame.minX, dy: -frame.minY) }
        let lines = lines(id)
        return ((lines.isEmpty ? [frame] : lines).map(shift), hasTag ? tagFrames[id].map(shift) : nil)
    }

    /// 태그가 마지막 글자 줄 뒤에 안 들어가 다음 줄로 내려갔는지.
    func tagDropped(_ id: UUID) -> Bool {
        guard let tag = tagFrames[id], let last = lines(id).last ?? frames[id] else { return false }
        return tag.minY > last.maxY
    }

    /// 줄 뷰가 사라질 때(`onDisappear`)만 불러요. 요리를 지울 때 미리 지우면, 바로 실행취소했을 때 같은 줄 뷰가 같은 자리로
    /// 돌아오면서 자리를 다시 재지 않아 빈 채로 남아요 (꾹 누르기 · 연필 · 지우개가 안 먹어요).
    func remove(_ id: UUID) {
        frames[id] = nil
        lineFrames[id] = nil
        tagFrames[id] = nil
    }
}

/// 지우개 · 삭제 · 완료로 바꾼 것 하나 (실행취소로 되돌려요).
enum MealUndo: Equatable {
    case deleted(MealPlanStore.RemovedEntry)
    /// 연필 · 줄 밀기로 다 만든 걸로 바꾼 줄 — 실행취소하면 안 그은 줄로 (선 모양 · 그은 시각도 지워져 전과 같아요).
    case completed(UUID)
    /// 지우개로 긋기 선만 지운 줄 — 실행취소하면 같은 시각 · 같은 선 모양으로 다시 그어요.
    case restored(UUID, doneAt: Date?, strokeSeed: Int?)
    /// 카드 고르기에서 옮겨 넣은 줄 — 실행취소하면 빼요 (다른 줄의 `order`는 안 바꿨으니 전과 똑같아요, 사용자 결정 2026-12-13 A안).
    case inserted(UUID)
    /// 지난주에서 가져온 줄 — 실행취소하면 그사이 고쳤어도 빼고, 가져오기 카드가 돌아와요 (결정 2026-12-31).
    case imported(UUID)
    /// 요일을 옮긴 요리 (메뉴 · 떼어 내기 · 빈 요일의 `+`, nil = 요일 미정) — 실행취소하면 원래 요일로
    /// (그 사이 또 다른 요일로 옮겼으면 그대로 둬요).
    case moved(UUID, from: Int?, to: Int?)

    /// 지금 장에 남아 있는, 바뀐 요리.
    var changedID: UUID? {
        switch self {
        case .deleted: nil
        case .completed(let id), .inserted(let id), .imported(let id), .restored(let id, _, _), .moved(let id, _, _): id
        }
    }

    /// 토스트 하나의 실행취소: 바꾼 것을 모두 한 번에, 거꾸로 되돌려요 (지우개 한 번 끌기로 지운 여러 줄도 같은 자리 · 같은 값으로).
    @MainActor
    static func undoAll(_ changes: [MealUndo], in store: MealPlanStore) {
        for change in changes.reversed() {
            switch change {
            case .deleted(let removed):
                _ = try? store.restore(removed)
            case .completed(let id):
                if let entry = store.entry(id: id) { try? store.setDone(entry, false) }
            case .restored(let id, let doneAt, let strokeSeed):
                if let entry = store.entry(id: id), !entry.isDone {
                    try? store.restoreDone(entry, doneAt: doneAt, strokeSeed: strokeSeed)
                }
            case .inserted(let id), .imported(let id):
                if let entry = store.entry(id: id) { _ = try? store.delete(entry) }
            case .moved(let id, let from, let to):
                if let entry = store.entry(id: id), entry.weekday == to {
                    try? store.update(entry, name: entry.name, weekday: from)
                }
            }
        }
    }
}

/// 줄 밀기 · 꾹 누르기 메뉴에서 요리 상태에 따라 바뀌는 한 자리: 안 만든 요리는 `완료`, 다 만든 요리는 `되돌리기`.
enum MealDoneToggle: Equatable {
    case complete, restore

    init(isDone: Bool) { self = isDone ? .restore : .complete }

    var title: String { self == .complete ? "완료" : "되돌리기" }
    var icon: DSIcon { self == .complete ? .pencil : .change }
}

/// 식단표 토스트 (명세 3-8). 시간은 앱 공통 DS `Toast.displayDuration` (실행취소 6초 · 글자만 3초 · VoiceOver 실행취소 10초).
struct MealToast: Equatable {
    let id = UUID()
    let message: String
    let icon: DSIcon?
    var undo: [MealUndo] = []
    /// 밀려 올라오지 않고 제자리에서 나타나요 — 카드 고르기에서 공책으로 넘어오며 뜨는 도착 토스트 (`HostedToast.appearsInPlace`).
    var appearsInPlace = false

    init(message: String, icon: DSIcon?, undo: [MealUndo] = [], appearsInPlace: Bool = false) {
        self.message = message
        self.icon = icon
        self.undo = undo
        self.appearsInPlace = appearsInPlace
    }

    /// 토스트에 그리는 그림. `되돌리기`는 어두운 바탕에서 안 보이는 위 화살표만 흰색이에요 (메뉴 · 줄 밀기 버튼은 원래 색).
    var itemIcon: ItemIcon? { icon.map { $0 == .change ? .changeOnInverse : .icon($0) } }

    /// 지우개 · 삭제 실행취소 토스트: 휴지통 + "요리를 삭제했어요." + 실행취소 (Figma `663:25902`).
    init(undoing changes: [MealUndo]) {
        self.init(message: MealPlanView.deletedMessage, icon: .trash, undo: changes)
    }

    /// 완료 실행취소 토스트 (사용자 결정 2026-12-12): 삭제 토스트와 같은 틀 · 연필 그림 + "요리를 완료했어요." + 실행취소.
    /// 연필로 여러 줄을 한 번에 그으면 "요리 n개를 완료했어요." — 실행취소는 모두 한 번에.
    init(completing ids: [UUID]) {
        self.init(message: MealPlanView.completedMessage(count: ids.count), icon: .pencil, undo: ids.map { .completed($0) })
    }

    /// 지우개 한 번 끌기의 토스트 (사용자 결정 2026-12-12): 한 줄이면 위와 똑같고, 여러 줄이면 "요리 n개를 삭제했어요." + 실행취소 —
    /// 같은 틀 · 같은 휴지통. 실행취소는 지운 줄을 모두 한 번에 되돌려요.
    /// 되돌리기만 했으면 `되돌리기` 그림, 삭제가 하나라도 섞였으면 휴지통이에요 (결정 2026-12-28).
    init(erasing deleted: [MealUndo], restoring restored: [MealUndo] = []) {
        self.init(message: MealPlanView.erasedMessage(deleted: deleted.count, restored: restored.count),
                  icon: deleted.isEmpty && !restored.isEmpty ? .change : .trash, undo: deleted + restored)
    }

    /// 요일을 옮긴 토스트: 그 요일 그림 (메뉴 · 태그와 같은 그림), 미정이면 쪽지 그림 + 실행취소 (한 번에 되돌려요).
    init(changingDay changes: [MealUndo], to weekday: Int?) {
        self.init(message: MealMoveText.moved(count: changes.count, weekday: weekday),
                  icon: weekday.map(DSIcon.weekday) ?? .memo, undo: changes)
    }

    /// 지난주 요리를 가져온 토스트 (Figma 2005:47756): 연필 그림 + 실행취소 (한 번에 되돌려요).
    init(importing ids: [UUID]) {
        self.init(message: MealImportText.imported(count: ids.count), icon: .pencil, undo: ids.map { .imported($0) })
    }

    /// 카드 고르기 도착 토스트 (사용자 결정 2026-12-13 A안): 삭제 · 완료 토스트와 같은 틀 · 체크 동그라미(`Icon/illust/check_circle`, 재료 추가
    /// "담았어요" 토스트와 같은 그림) + "요리 n개를 담았어요." + 실행취소 — 옮긴 줄을 한꺼번에 빼요.
    init(moving ids: [UUID], extra: String? = nil) {
        self.init(message: MealPlanView.movedMessage(count: ids.count, extra: extra), icon: .checkCircle,
                  undo: ids.map { .inserted($0) }, appearsInPlace: true)
    }
}

/// 카드 고르기에서 옮겨 온 줄들 (도착 강조 한 번).
struct MealArrival: Equatable {
    let token = UUID()
    /// 옮긴 줄 ID (공책 위 → 아래).
    let ids: [UUID]
    /// 첫 새 줄까지 스크롤할지.
    let scrolls: Bool
    /// 포스트잇 뷰에서 옮겨 간 종이 (없으면 리스트 뷰). 요일을 옮기면 사라지는 옛 줄에는 띠가 안 켜지게 종이까지 봐요.
    var paper: Paper?

    /// 1(월)–7(일), nil = 요일 미정.
    struct Paper: Equatable { let weekday: Int? }

    func marks(_ id: UUID, on paper: Paper?) -> Bool { self.paper == paper && ids.contains(id) }

    /// 포스트잇 뷰에서 옮긴 요리들. 접힌 `요일 미정`으로 가면 펴지 않고 토스트만이라 nil이에요 (결정 2026-12-28).
    static func onPaper(_ changes: [MealUndo], to weekday: Int?, isUnsetExpanded: Bool) -> MealArrival? {
        let ids = changes.compactMap(\.changedID)
        guard !ids.isEmpty, weekday != nil || isUnsetExpanded else { return nil }
        return MealArrival(ids: ids, scrolls: true, paper: Paper(weekday: weekday))
    }
}

/// (임시) 도착 강조 값 — Figma 시안이 없어 개발이 정했어요. 휴대폰에서 보고 다듬어요 (`docs/decisions.md` 미정 2026-12-13).
enum MealArrivalHighlight {
    /// 형광펜 색: `primitive/lime/400` 70% (카드 고르기의 연두 버튼과 같은 계열).
    static let color = DSColor.Primitive.lime400.opacity(0.7)
    /// 글자 양옆으로 더 칠하는 폭.
    static let overhang: CGFloat = DSSpacing.s1
    /// 스크롤 전 기다림 (공책 줄이 새로 그려지게 한 박자).
    static let scrollDelay = 0.05
    static let scrollDuration = 0.3
    /// 스크롤 뒤 강조를 켜기까지 (고르기 화면이 0.2초에 사라진 뒤).
    static let startDelay = 0.2
    static let fadeIn = 0.15
    /// 다 켜진 채로 있는 시간.
    static let hold = 1.0
    static let fadeOut = 0.4

    /// 켜고 끄는 애니메이션 — 손 움직임 줄이기면 nil(바로 켜고 바로 꺼요).
    static func animation(on: Bool, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        return on ? .easeOut(duration: fadeIn) : .easeInOut(duration: fadeOut)
    }

    /// 켜기 시작 ~ 끄기 시작. 손 움직임 줄이기면 켜진 채 `hold`만.
    static func visibleDuration(reduceMotion: Bool) -> Double {
        reduceMotion ? hold : fadeIn + hold
    }
}

/// 새 줄 강조 띠 — 이름 글자 뒤에 깔리는 형광펜 (글자 폭 + 양옆 `overhang`, 줄 높이 28 = `dsFont` 줄 높이 칸).
/// 식단표 · 장보기가 같이 써요. 글자 폭은 받는 자리와 상관없이 글자 그대로의 폭(`fixedSize`)이에요 — 받는 자리가 글자 폭뿐이면
/// 양옆 여백만큼 글자가 줄어들어 띠가 마지막 글자를 못 덮었어요 (2026-12-14 장보기 휴대폰 피드백: 요거트 · 스리라차 · 바질페스토).
/// 식단표 줄(`wraps`)은 이름이 `MealRow`처럼 줄바꿈되니 띠도 줄마다 그 줄 글자 폭으로, 공책 줄마다 깔아요 (결정 2026-12-22).
struct MealArrivalMark: View {
    let name: String
    var wraps = false
    /// 이름이 줄바꿈되는 폭 (`wraps`일 때, 그 줄의 `MealRow`와 같게).
    var width = MealNameLines.maxWidth
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if wraps {
            // 줄 사이는 `MealRow`와 같이 공책 줄 간격 44 − 줄 높이.
            VStack(alignment: .leading, spacing: NotebookPaper.Notebook.lineSpacing - MealRow<EmptyView>.height) {
                ForEach(Array(MealNameLines.lines(name, dynamicTypeSize: dynamicTypeSize, width: width).enumerated()), id: \.offset) {
                    band($0.element)
                }
            }
        } else {
            band(name)
        }
    }

    private func band(_ text: String) -> some View {
        Text(text)
            .dsFont(DSFont.bodyLarge)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .hidden()
            .frame(height: wraps ? MealRow<EmptyView>.height : nil)
            .padding(.horizontal, MealArrivalHighlight.overhang)
            .background(MealArrivalHighlight.color, in: RoundedRectangle(cornerRadius: DSRadius.s1))
            .offset(x: -MealArrivalHighlight.overhang)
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

/// 공책 왼쪽 여백 가림막 — Figma `Leftside` (`1648:40781`, 식단표 줄 밀기 화면 `1647:40597` · `1648:41484`):
/// 줄 목록 위에 얹는 x 0–24 흰 띠. 같은 공책 줄무늬(가로 줄 + x 24 여백 선)를 그대로 그려 평소엔 보이지 않고,
/// 왼쪽으로 밀린 글자 · 오른쪽으로 밀 때 나오는 완료 버튼이 이 아래로 지나가요. 누르기는 아래 줄로 그대로 가요.
private struct NotebookMarginCover: View {
    var body: some View {
        // 점선이 뒤 공책과 딱 맞게 공책 전체 폭을 알려 줘요.
        GeometryReader { proxy in
            NotebookPaper(.notebook, pageWidth: proxy.size.width)
                .background(DSColor.Background.default)
                // 여백 선(1pt, x 24 가운데)까지 덮어요.
                .frame(width: NotebookPaper.Notebook.marginX + DSBorderWidth.s1 / 2)
                .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
