import SwiftUI
import DesignSystem

/// 플래너의 하루: 요일 · 날짜 · 그날 요리 (적은 순서).
struct MealPlannerDay: Identifiable {
    /// 1(월)–7(일).
    let weekday: Int
    let date: Date
    let entries: [MealPlanEntry]

    var id: Int { weekday }

    /// 월요일부터 일요일까지 늘 7일. 요일을 안 정한 요리는 여기 말고 `unset`에 모여요.
    /// 이름 없는 빈 줄은 요리로 세지 않아서(`MealPlanStore.counts`) 빼요. `entries`는 이미 적은 순서예요.
    @MainActor
    static func week(of date: Date, entries: [MealPlanEntry], calendar: Calendar = MealWeek.calendar()) -> [MealPlannerDay] {
        let monday = MealWeek.start(of: date, calendar: calendar)
        let groups = Dictionary(grouping: entries.filter(MealPlanStore.counts), by: \.weekday)
        return (1...7).map { weekday in
            MealPlannerDay(weekday: weekday,
                           date: calendar.date(byAdding: .day, value: weekday - 1, to: monday) ?? monday,
                           entries: groups[weekday] ?? [])
        }
    }

    /// 요일을 안 정한 요리 (적은 순서, 빈 줄은 빼요) — `요일 미정` 종이에 모여요.
    @MainActor
    static func unset(entries: [MealPlanEntry]) -> [MealPlanEntry] {
        entries.filter { MealPlanStore.counts($0) && $0.weekday == nil }
    }
}

/// 플래너 화면 — 요일마다 종이 한 장 (Figma `Section 1` 1882:50845: 접힘 1880:40561 · 펼침 1881:44269).
/// 요일을 안 정한 요리는 맨 위 `요일 미정` 종이에 모여요 (`MealUnsetPaper`).
/// 요리를 꾹 누르면 요일 메뉴가 뜨고(`MealDishMenu`), 짧게 누르면 그 자리에서 고쳐요.
/// 연필 · 지우개는 리스트와 같은 판정을 써요 (이름 자리를 `frames`에 적어 둬요). 빈 요일의 `+`는 요일 미정 요리를 골라 옮기는 시트를 열어요 (미정 요리가 없으면 `+`도 없어요).
/// 요리가 있는 요일 종이는 접힌 모서리를 끌어 떼요 (`MealPeel.swift`).
struct MealPlannerView: View {
    let days: [MealPlannerDay]
    var unset: [MealPlanEntry] = []
    /// 요리를 짧게 / 꾹 눌렀어요.
    var onTapDish: (MealPlanEntry) -> Void = { _ in }
    var onPressDish: (MealPlanEntry) -> Void = { _ in }
    /// 꾹 누르기를 받을 수 있는지 (연필 · 떼어 내기 · 전환 중 · 지금 쓰는 줄이면 `false`).
    var canPress: (MealPlanEntry) -> Bool = { _ in false }
    /// 메뉴와 함께 떠오른 요리 — 원래 자리는 비워 둬요.
    var liftedID: UUID?
    var focus: AccessibilityFocusState<MealPlannerFocus?>.Binding
    /// 빈 요일의 `+` (1–7).
    var onAddToDay: (Int) -> Void = { _ in }
    /// VoiceOver 동작 (연필 · 지우개 대신).
    var onToggleDone: (MealPlanEntry) -> Void = { _ in }
    var onDelete: (MealPlanEntry) -> Void = { _ in }
    /// 떼는 종이 (`MealPeel.swift`). 끄는 중에 새로 시작할 수 있는지 · 켜진 버튼 실행(VoiceOver 동작도 같은 길).
    var peel = MealPeelModel()
    var canPeel = true
    var onPeel: (MealPeelChoice, _ weekday: Int) -> Void = { _, _ in }
    /// 지금 쓰는 줄 (키보드가 떠 있을 때만, `MealPaperWriting.swift`).
    var editor: MealPaperEditor?
    /// 방금 다 쓴 줄 (`MealPaperSwap`).
    var settledID: UUID?
    /// 막 옮겨 온 요리들 강조.
    var arrival: MealPaperArrival?
    /// 강조를 도중에 끝낼 때마다 하나씩 늘어요. 꺼지는 중이던 검은 이름 · 선도 띠와 함께 바로 끝나게 이름을 새로 그려요 —
    /// 색은 벌써 종이 색으로 바뀌는 중이라, 띠만 없애면 어두운 종이에 검은 글자가 남아 흐려져요 (QA 2026-12-28).
    var arrivalCuts = 0
    /// 종이의 빈 곳을 눌렀어요 (1–7, nil = 요일 미정). 쓰는 중이면 종이 사이를 눌러도 와요 — 키보드를 닫아요.
    var onTapPaper: (Int?) -> Void = { _ in }
    /// VoiceOver 동작으로 그 종이에 적기.
    var onWrite: (Int?) -> Void = { _ in }
    /// 요일 미정 종이를 이번에 접거나 편 상태. 아직 안 건드렸으면(nil) 기억한 대로 (`MealPlanMemory` — 처음엔 접힘).
    var toggledUnset: Binding<Bool?> = .constant(nil)
    /// 지난주 요리를 가져올 때마다 하나씩 늘어요 — 맨 위(`요일 미정` 종이)로 올라가요.
    var importCount = 0
    /// 마지막 종이 아래로 적어도 비워 둘 자리 (가져오기 카드가 종이를 가리지 않게).
    var minBottom: CGFloat = 0
    /// 이름 자리 · 보이는 영역 (`.global`). 스크롤마다 바뀌어서 관찰하지 않는 상자에 둬요.
    let frames: MealPlannerFrames
    let eraseBoard: MealEraseBoard
    let memory: MealPlanMemory

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Layout {
        /// 종이 사이 8 · 맨 위 8 · 양옆 24.
        static let spacing: CGFloat = DSSpacing.s2
        static let side: CGFloat = DSSpacing.s6
        /// 마지막 종이 아래 끝 ~ 화면 아래 끝 (Figma 1880:40561 · 1881:44269 둘 다 140).
        static let bottom: CGFloat = 140
        /// 막 옮겨 온 요리 이름 아래로 비워 둘 높이 — 같이 뜨는 토스트(위 끝이 화면 아래에서 152)에 띠가 안 가리게.
        static let arrivalBottom: CGFloat = 160
        /// (임시) 빈 일요일에 `+`가 보일 때만: 맨 끝까지 내렸을 때 일요일 `+`가 지우개(화면 아래 241까지) 위로 올라와요.
        /// 다른 빈 요일은 스크롤하면 연필 · 지우개를 벗어나서 그대로 140이에요.
        static let bottomWithSundayAdd: CGFloat = 240
        /// 빈 요일 50, 요리가 있는 날은 적어도 182.
        static let emptyHeight: CGFloat = 50
        static let minHeight: CGFloat = 182
        /// 빈 종이를 펼쳐 첫 줄을 쓰는 동안 (Figma 1929:53113).
        static let writingFirstHeight: CGFloat = 96
        /// 요일 머리 50 (그 아래 끝부터 공책 줄) · 줄 간격 44.
        static let headerHeight: CGFloat = 50
        static let lineSpacing: CGFloat = NotebookPaper.Notebook.lineSpacing
        /// 요리 줄: 첫 줄 위 끝 y 59, x 36, 높이 28.
        static let rowX: CGFloat = DSSpacing.s6 + DSSpacing.s3
        static let rowY: CGFloat = 59
        static let rowHeight: CGFloat = 28
    }

    /// 종이 높이 (순수 계산). `lineCounts`: 요리마다 이름 줄 수.
    /// - 요리 3개까지 182, 4개째부터 하나에 44씩 (5개 = 270).
    /// - 줄바꿈된 이름은 늘어난 줄마다 44씩 더 (결정 2026-12-22). 시안 토요일: 요리 2개 중 하나가 두 줄 = 182 + 44 = 226.
    static func dayHeight(lineCounts: [Int]) -> CGFloat {
        guard !lineCounts.isEmpty else { return Layout.emptyHeight }
        let base = max(Layout.minHeight, Layout.headerHeight + CGFloat(lineCounts.count) * Layout.lineSpacing)
        let extra = lineCounts.reduce(0) { $0 + max($1, 1) - 1 }
        return base + CGFloat(extra) * Layout.lineSpacing
    }

    /// 쓰는 동안의 종이 높이 (순수 계산). `saved`: 쓰는 줄 말고 적힌 요리마다 이름 줄 수.
    /// 빈 요일은 한 줄만 펼치고, 요리가 있으면 쓰는 줄을 한 줄로 세요 — 꽉 찬 종이만 한 줄(44) 길어져요.
    /// `isEmptyPaper`: 적힌 요리가 하나도 없는 종이 — 하나뿐인 요리를 고쳐 쓸 땐 종이가 줄지 않아요.
    static func writingHeight(saved: [Int], isEmptyPaper: Bool) -> CGFloat {
        isEmptyPaper ? Layout.writingFirstHeight : dayHeight(lineCounts: saved + [1])
    }

    /// 마지막 종이 아래 자리 (순수 계산).
    static func bottomPadding(days: [MealPlannerDay], showsAdd: Bool) -> CGFloat {
        showsAdd && days.last?.entries.isEmpty == true ? Layout.bottomWithSundayAdd : Layout.bottom
    }

    /// 누른 자리의 요리 (순수 계산): 줄 칸(글자 줄 위아래 8까지) 안에서 가장 가까운 줄.
    static func pressedRow(at point: CGPoint, frames: [UUID: CGRect]) -> UUID? {
        frames.filter { $0.value.minY - DSSpacing.s2 <= point.y && point.y < $0.value.maxY + DSSpacing.s2 }
            .min { abs($0.value.midY - point.y) < abs($1.value.midY - point.y) }?.key
    }

    private func dish(at point: CGPoint) -> MealPlanEntry? {
        guard frames.viewport.contains(point) else { return nil }
        let entries = unset + days.flatMap(\.entries)
        var rows: [UUID: CGRect] = [:]
        for entry in entries { rows[entry.id] = frames.box(for: entry.weekday).frames[entry.id] }
        let id = Self.pressedRow(at: point, frames: rows)
        return entries.first { $0.id == id }
    }

    @State private var viewportHeight: CGFloat = 0
    private static let topID = "meal-planner-top"

    var body: some View {
        ScrollViewReader { scroller in
            scroll(scroller)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.viewport = $0 }
                // 요일 미정이 하나도 없어 종이가 사라지면 다음엔 다시 접힌 채로 나와요.
                .onChange(of: unset.isEmpty) { _, isEmpty in if isEmpty { unsetExpanded.wrappedValue = false } }
                // 쓰는 줄이 늘 키보드 위에 보이게 (리스트와 같은 때: 줄이 바뀔 때 · 글자를 칠 때 · 보이는 높이가 바뀔 때).
                .onChange(of: editor?.reset.token) { _, _ in reveal(scroller) }
                .onChange(of: TypedText(paper: editor.map { $0.weekday ?? 0 }, text: editor?.text.wrappedValue)) { old, new in
                    // 이름을 눌러 쓰기 시작하거나 다른 종이로 옮겨 가도 글자가 바뀌어요 — 친 게 아니니 위의 부드러운 스크롤을 끊지 않아요.
                    if old.paper == new.paper { reveal(scroller, animated: false) }
                }
                .onChange(of: importCount) { _, _ in
                    // 새 종이가 그려진 다음에. 시트 뒤라 움직임 없이 바로 옮겨요.
                    DispatchQueue.main.async { scroller.scrollTo(Self.topID, anchor: .top) }
                }
                .task(id: arrival?.arrival.token) { await arrival?.run { scroller.scrollTo(MealPaperArrival.scrollID) } }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    viewportHeight = $0
                    reveal(scroller)
                }
        }
    }

    private struct TypedText: Equatable {
        /// 쓰는 종이 (0 = 요일 미정). 안 쓰면 nil.
        let paper: Int?
        let text: String?
    }

    /// 쓰는 종이가 머리까지 보이게 가장 적게 스크롤해요 (다 안 들어가면 쓰는 줄 먼저, `MealPaperReveal`). 종이가 다시 그려진 다음에 재도록 한 박자 뒤에 해요.
    private func reveal(_ scroller: ScrollViewProxy, animated: Bool = true) {
        guard editor != nil else { return }
        DispatchQueue.main.async {
            withAnimation(animated && !reduceMotion ? .easeOut(duration: 0.2) : nil) {
                scroller.scrollTo(MealPaperReveal.id)
            }
        }
    }

    /// 그 종이(1–7, nil = 요일 미정)에 쓰는 줄.
    private func editor(on weekday: Int?) -> MealPaperEditor? { editor.flatMap { $0.weekday == weekday ? $0 : nil } }

    private var unsetExpanded: Binding<Bool> {
        Binding(get: { toggledUnset.wrappedValue ?? memory.isUnsetExpanded }, set: {
            toggledUnset.wrappedValue = $0
            memory.isUnsetExpanded = $0
        })
    }

    private func scroll(_ scroller: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(spacing: Layout.spacing) {
                if !unset.isEmpty || editor(on: nil) != nil {
                    MealUnsetPaper(entries: unset, editor: editor(on: nil), settledID: settledID,
                                   onTapPaper: { onTapPaper(nil) }, onCloseWriting: editor?.onClose, onWrite: { onWrite(nil) },
                                   viewport: viewportHeight, isExpanded: unsetExpanded,
                                   focus: focus) { row($0, on: nil, style: $1) }
                }
                ForEach(days) { day in
                    MealDayPaper(day: day, editor: editor(on: day.weekday), settledID: settledID, viewport: viewportHeight, focus: focus,
                                 onAdd: unset.isEmpty ? nil : { onAddToDay(day.weekday) },
                                 onTapPaper: { onTapPaper(day.weekday) }, onWrite: { onWrite(day.weekday) },
                                 onPeel: { onPeel($0, day.weekday) }) { entry in
                        row(entry, on: day.weekday, ink: MealDayStyle.weekday(day.weekday).ink)
                    }
                    // 떼는 동안 이 종이는 맨 위 층이 대신 그려요.
                    .opacity(peel.hiddenWeekday == day.weekday ? 0 : 1)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { peel.setFrame($0, for: day.weekday) }
                    .overlay(alignment: .topTrailing) {
                        if !day.entries.isEmpty || peel.hiddenWeekday == day.weekday { peelHandle(day) }
                    }
                }
            }
            .padding(.horizontal, Layout.side)
            .padding(.top, Layout.spacing)
            .padding(.bottom, max(minBottom, Self.bottomPadding(days: days, showsAdd: !unset.isEmpty)))
            .overlay(alignment: .top) { Color.clear.frame(height: 1).id(Self.topID).allowsHitTesting(false).accessibilityHidden(true) }
            // 쓰는 중엔 종이 사이 빈 곳을 눌러도 키보드를 닫아요.
            .background {
                if let editor {
                    Color.clear.contentShape(Rectangle()).onTapGesture(perform: editor.onClose).accessibilityHidden(true)
                }
            }
            .background {
                LongPressCatcher(canPress: { dish(at: $0).map(canPress) == true },
                                 onPress: { dish(at: $0).map(onPressDish) },
                                 onLongTouch: { frames.isLongTouch = $0 })
            }
            .modifier(MealScrollMemory(scroller: scroller, start: memory.plannerOffset) { memory.plannerOffset = $0 })
        }
        .scrollDisabled(peel.isActive || liftedID != nil)
        .scrollDismissesKeyboard(.interactively)
        // 종이가 키보드(둥근 모서리 · 비치는 유리) 뒤까지 이어져 보이게, 아래쪽은 자르지 않아요 (시안).
        .scrollClipDisabled()
        .clipShape(MealOpenBottomShape())
        #if DEBUG
        .defaultScrollAnchor(DebugLaunchOptions.mealPlannerEnd ? .bottom : .top)
        #endif
    }

    /// 접힌 모서리 손잡이. 톡 누르면 아무 일도 없어요.
    private func peelHandle(_ day: MealPlannerDay) -> some View {
        MealPeelHandle(isEnabled: canPeel) { event in
            switch event {
            case .began: peel.begin(day, clipTop: frames.viewport.minY, reduceMotion: reduceMotion)
            case .moved(let translation): peel.drag(translation, of: day.weekday)
            case .ended: peel.release(day.weekday, perform: onPeel)
            case .cancelled: peel.cancel(day.weekday)
            }
        }
        .frame(width: MealPeelHandle.size.width, height: MealPeelHandle.size.height)
        .offset(x: DSSpacing.s2)
        .accessibilityHidden(true)
    }

    private func tapsName(_ entry: MealPlanEntry, at location: CGPoint) -> Bool {
        let lines = frames.box(for: entry.weekday).localContent(entry.id, hasTag: false).lines
        guard !lines.isEmpty else { return true }
        return location.x <= MealStrokeJudge.contentEnd(atY: location.y, lines: lines, tag: nil) + MealStrokeJudge.rowTapSlack
    }

    /// 막 옮겨 온 요리의 형광펜 띠 — 리스트 뷰와 같은 띠예요. 맨 위 요리에는 스크롤 자리도 달아요.
    @ViewBuilder
    private func arrivalMark(_ entry: MealPlanEntry, on paper: Int?) -> some View {
        if let arrival, arrival.arrival.marks(entry.id, on: .init(weekday: paper)) {
            MealArrivalMark(name: entry.name, wraps: true)
                .opacity(arrival.isLit ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .background(alignment: .topLeading) {
                    let dishes = paper.map { day in days.first { $0.weekday == day }?.entries ?? [] } ?? unset
                    if MealPlanView.arrivalScrollTarget(inserted: arrival.arrival.ids, in: dishes) == entry.id {
                        Color.clear
                            .frame(width: 1, height: Layout.headerHeight + Layout.rowHeight + Layout.arrivalBottom)
                            .id(MealPaperArrival.scrollID)
                            .padding(.top, -Layout.headerHeight)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        }
    }

    /// 요리 이름 한 줄 — 요일 종이 · 요일 미정 종이가 같이 써요. 이름 자리를 그 종이 상자에 적고, 지우개 자국을 그려요.
    /// `paper`: 이 줄을 그리는 종이 — 요일을 옮기는 동안 사라지는 옛 줄은 `entry.weekday`와 달라요.
    private func row(_ entry: MealPlanEntry, on paper: Int?, style: DSTextStyle = DSFont.bodyLarge,
                     ink: Color = DSColor.Text.primary) -> some View {
        let id = entry.id
        return MealPinnedFrames(box: frames.box(for: entry.weekday)) { box in
            MealErasableRow(slot: eraseBoard.slot(id), isDone: entry.isDone) { erasure, isStruck in
                MealRow(entry.name, strikeSeed: isStruck ? (entry.strokeSeed ?? 0) : nil, linePitch: Layout.lineSpacing,
                        onNameFrame: { box.frames[id] = $0 }, onLineFrame: { box.setLine($0, for: id) },
                        erasure: erasure, style: style, ink: arrival?.ink(id, on: paper, paperInk: ink) ?? ink)
                    .id(arrivalCuts)
                    .transition(.identity)
                    .background(alignment: .topLeading) { arrivalMark(entry, on: paper) }
            }
            .onDisappear { box.remove(id) }
        }
        .opacity(liftedID == id ? 0 : 1)
        .contentShape(Rectangle().inset(by: -DSSpacing.s2))
        // 이름(+ 여유 8)을 누르면 요리, 그 오른쪽 빈 곳은 종이를 누른 거예요 (리스트와 같은 판정).
        .onTapGesture { location in
            guard tapsName(entry, at: location) else { return onTapPaper(entry.weekday) }
            // 쓰는 중에 꾹 눌렀다 뗀 건(메뉴가 안 열려요) 고치기가 아니에요.
            if !frames.isLongTouch { onTapDish(entry) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(entry.isDone ? MealPlanView.doneLockedMessage : "두 번 탭하면 고쳐 써요")
        // 두 번 탭은 리스트 뷰처럼 고쳐 쓰기, 꾹 누르기 메뉴는 "요일 바꾸기" 동작으로 열어요.
        .accessibilityAction { onTapDish(entry) }
        .modifier(MealRowActions(entry: entry, onChangeDay: onPressDish, onToggleDone: onToggleDone, onDelete: onDelete))
        .accessibilityFocused(focus, equals: .dish(id))
    }
}

/// 아래쪽만 열린 자르기 (화면 아래 끝 너머까지).
struct MealOpenBottomShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + 1000))
    }
}

/// 줄이 처음 놓인 종이의 자리 상자를 끝까지 써요. 요일을 옮기면 사라지는 옛 줄이 다시 그려지면서 새 요일을 읽어,
/// 새 종이에 막 적힌 자리를 지우는 일이 있었어요 (그러면 그 요리는 꾹 누르기 · 연필 · 지우개가 안 먹어요).
private struct MealPinnedFrames<Content: View>: View {
    @State private var box: RowFrameBox
    private let content: (RowFrameBox) -> Content

    init(box: RowFrameBox, @ViewBuilder content: @escaping (RowFrameBox) -> Content) {
        _box = State(initialValue: box)
        self.content = content
    }

    var body: some View { content(box) }
}

/// 메뉴가 닫힌 뒤 VoiceOver 초점이 돌아갈 곳.
enum MealPlannerFocus: Hashable {
    case dish(UUID)
    case unsetHeader
    /// 빈 요일의 `+` (1–7).
    case add(Int)
    /// 가져오기 카드의 `요리보기`.
    case importCard
}

/// 연필 · 지우개 대신 쓰는 VoiceOver 동작 (리스트 줄과 같은 이름).
struct MealRowActions: ViewModifier {
    let entry: MealPlanEntry
    let onChangeDay: (MealPlanEntry) -> Void
    let onToggleDone: (MealPlanEntry) -> Void
    let onDelete: (MealPlanEntry) -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityAction(named: "요일 바꾸기") { onChangeDay(entry) }
            .accessibilityAction(named: entry.isDone ? MealPlanView.restoreActionName : "완료") { onToggleDone(entry) }
            .accessibilityAction(named: "삭제") { onDelete(entry) }
    }
}

/// 요일 종이 한 장 (Figma `Day`).
struct MealDayPaper<Row: View>: View {
    let day: MealPlannerDay
    var showsFold = true
    /// 이 종이에 쓰는 줄.
    var editor: MealPaperEditor?
    var settledID: UUID?
    /// 키보드 위로 보이는 높이 (쓰는 종이를 스크롤로 보여 줄 때).
    var viewport: CGFloat = 0
    var focus: AccessibilityFocusState<MealPlannerFocus?>.Binding?
    /// 빈 요일의 `+`. nil이면 `+`가 없어요 (옮겨 올 요일 미정 요리가 없을 때).
    var onAdd: (() -> Void)?
    /// 빈 곳을 눌렀어요 (쓰는 중이면 어디를 눌러도).
    var onTapPaper: () -> Void = {}
    /// VoiceOver 동작 "월요일에 요리 적기".
    var onWrite: (() -> Void)?
    /// VoiceOver 동작 (떼어 내기 대신).
    var onPeel: (MealPeelChoice) -> Void = { _ in }
    @ViewBuilder let row: (MealPlanEntry) -> Row
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: MealDayStyle { .weekday(day.weekday) }
    /// 쓰는 줄 말고 적힌 요리들.
    private var saved: [MealPlanEntry] { day.entries.filter { $0.id != editor?.entryID } }
    private var isEmpty: Bool { day.entries.isEmpty }
    private var isWriting: Bool { editor != nil }

    private var weekdayName: String { MealDayText.weekdays[day.weekday - 1] }

    private var lines: [[String]] { saved.map { MealNameLines.lines($0.name, dynamicTypeSize: dynamicTypeSize) } }

    private var height: CGFloat {
        let counts = lines.map(\.count)
        return isWriting ? MealPlannerView.writingHeight(saved: counts, isEmptyPaper: isEmpty) : MealPlannerView.dayHeight(lineCounts: counts)
    }

    private var editorTop: CGFloat {
        let above = editor?.above(day.entries) ?? []
        return MealPaperReveal.rowTop(firstRow: MealPlannerView.Layout.rowY,
                                      lineCounts: above.map { MealNameLines.lines($0.name, dynamicTypeSize: dynamicTypeSize).count })
    }

    private func doodles(paperWidth: CGFloat) -> MealDayDoodles {
        guard day.weekday == 2 else { return MealDayDoodles() }
        // 쓰는 줄은 한 줄이고, 종이에 놓인 그 자리에서 세요.
        let texts = (editor?.lines(day.entries) ?? day.entries.map(MealPaperLine.row)).flatMap { line -> [(String, Bool)] in
            switch line {
            case .row(let entry):
                MealNameLines.lines(entry.name, dynamicTypeSize: dynamicTypeSize).map { ($0, entry.id == settledID) }
            case .editor:
                [(editor?.text.wrappedValue ?? "", false)]
            }
        }
        return .visible(weekday: day.weekday,
                        lines: isEmpty ? [] : texts.map { .init(width: MealNameLines.width($0.0, dynamicTypeSize: dynamicTypeSize), isSettled: $0.1) },
                        paper: CGSize(width: paperWidth, height: height))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !isEmpty || isWriting { list }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .paperHeight(height)
        .background { MealDaySheet(weekday: day.weekday, isEmpty: isEmpty, isWriting: isWriting, doodles: { doodles(paperWidth: $0) }, showsFold: showsFold) }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTapPaper)
        .geometryGroup()
        .modifier(MealPaperReveal(isWriting: isWriting, paperHeight: height, rowTop: editorTop, viewport: viewport))
        .accessibilityElement(children: .contain)
    }

    private var dayNumber: Int { MealWeek.calendar().component(.day, from: day.date) }

    /// 요일 머리 50: 날짜 동그라미 30 (x 24, y 12) · 8 · 요일 · 16 · 빈 요일 글.
    private var header: some View {
        HStack(spacing: 0) {
            headerText
            if isEmpty, !isWriting, let onAdd {
                Spacer(minLength: 0)
                if let focus {
                    addButton(onAdd).accessibilityFocused(focus, equals: .add(day.weekday))
                } else {
                    addButton(onAdd)
                }
            }
        }
        .foregroundStyle(style.ink)
        .padding(.leading, DSSpacing.s6)
        .padding(.top, DSSpacing.s3)
        .frame(height: MealPlannerView.Layout.headerHeight, alignment: .top)
    }

    private var showsEmptyText: Bool { isEmpty && !isWriting }

    private var headerText: some View {
        HStack(spacing: 0) {
            Text("\(dayNumber)")
                .dsFont(DSFont.body)
                .fixedSize()
                .frame(width: 30, height: 30)
                .overlay { Circle().strokeBorder(isEmpty ? style.emptyCircle ?? style.circle : style.circle, lineWidth: DSBorderWidth.s1) }
                .padding(.trailing, DSSpacing.s2)
            Text(weekdayName)
                .dsFont(DSFont.body)
            if showsEmptyText {
                Text(MealDayText.empty)
                    .dsFont(DSFont.body)
                    .foregroundStyle(style.emptyText)
                    .padding(.leading, DSSpacing.s4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(weekdayName) \(dayNumber)일" + (showsEmptyText ? ", \(MealDayText.empty)" : ""))
        .accessibilityAddTraits(.isHeader)
        // 떼어 내기 대신 — 요리마다의 "삭제"와 헷갈리지 않게 요일을 붙여요.
        .accessibilityActions {
            if let onWrite { Button(MealPaperText.writeAction(day.weekday), action: onWrite) }
            if !isEmpty {
                Button("\(weekdayName) 요리 모두 삭제") { onPeel(.delete) }
                let toggle = MealDoneToggle(isDone: day.entries.allSatisfy(\.isDone))
                Button("\(weekdayName) 요리 모두 " + (toggle == .complete ? "완료" : MealPlanView.restoreActionName)) { onPeel(.done(toggle)) }
                Button("\(weekdayName) 요리 모두 요일 미정으로") { onPeel(.unset) }
            }
        }
    }

    /// 빈 요일의 `+` 24 (x 314, y 13 — 날짜 동그라미 가운데보다 2 위). 누르는 곳은 44.
    private func addButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            DSIcon.plus.view(side: DSSize.s6)
                .foregroundStyle(style.emptyIcon)
                .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s6) / 2))
        }
        .buttonStyle(.plain)
        .padding(.trailing, DSSpacing.s4)
        .offset(y: -DSSpacing.s0_5)
        .accessibilityLabel(MealMoveText.addLabel(day.weekday))
        .accessibilityHint(MealMoveText.addHint)
    }

    /// 요리 줄 (첫 줄 y 59, 44 간격, x 36). 끼니 태그는 데이터가 없어서 이름만 보여요.
    private var list: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach(editor?.lines(day.entries) ?? day.entries.map(MealPaperLine.row)) { line in
                switch line {
                case .row(let entry):
                    row(entry).transition(MealPaperSwap.row(entry.id, isWriting: isWriting, settledID: settledID))
                case .editor:
                    if let editor {
                        MealPaperEditorRow(editor: editor, ink: style.ink).transition(.identity)
                    }
                }
            }
        }
        .paperRows()
        .padding(.top, DSSpacing.s2 + DSBorderWidth.s1)
        .padding(.leading, DSSpacing.s6 + DSSpacing.s3)
        .padding(.trailing, DSSpacing.s3)
    }

}

enum MealDayText {
    static let weekdays = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"]
    static let empty = "요리가 없어요."
}

enum MealDayDash {
    /// `unit`: Figma 점선 칸 (요일 종이 2, 요일 미정 종이 4).
    static func length(width: CGFloat, unit: CGFloat = DSSpacing.s0_5) -> CGFloat {
        let pair = unit * 2
        return width / max((width / pair).rounded(), 1) / 2
    }
}
