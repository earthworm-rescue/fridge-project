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
/// 요리를 꾹 누르면 요일 메뉴가 뜨고(`MealDishMenu`), 짧게 누르면 꾹 누르라는 안내가 떠요.
/// 연필 · 지우개는 리스트와 같은 판정을 써요 (이름 자리를 `frames`에 적어 둬요). 빈 요일의 `+`는 요일 미정 요리를 골라 옮기는 시트를 열어요 (미정 요리가 없으면 `+`도 없어요).
/// 요리가 있는 요일 종이는 접힌 모서리를 끌어 떼요 (`MealPeel.swift`).
struct MealPlannerView: View {
    let days: [MealPlannerDay]
    var unset: [MealPlanEntry] = []
    /// 요리를 짧게 / 꾹 눌렀어요.
    var onTapDish: (MealPlanEntry) -> Void = { _ in }
    var onPressDish: (MealPlanEntry) -> Void = { _ in }
    /// 꾹 누르기를 받을 수 있는지 (연필 · 떼어 내기 · 전환 중엔 `false`).
    var canPress: () -> Bool = { false }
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
    /// 이름 자리 · 보이는 영역 (`.global`). 스크롤마다 바뀌어서 관찰하지 않는 상자에 둬요.
    let frames: MealPlannerFrames
    let eraseBoard: MealEraseBoard
    let memory: MealPlanMemory

    /// 이번에 접거나 편 상태. 아직 안 건드렸으면(nil) 기억한 대로 (`MealPlanMemory` — 처음엔 접힘).
    @State private var toggledUnset: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Layout {
        /// 종이 사이 8 · 맨 위 8 · 양옆 24.
        static let spacing: CGFloat = DSSpacing.s2
        static let side: CGFloat = DSSpacing.s6
        /// 마지막 종이 아래 끝 ~ 화면 아래 끝 (Figma 1880:40561 · 1881:44269 둘 다 140).
        static let bottom: CGFloat = 140
        /// (임시) 빈 일요일에 `+`가 보일 때만: 맨 끝까지 내렸을 때 일요일 `+`가 지우개(화면 아래 241까지) 위로 올라와요.
        /// 다른 빈 요일은 스크롤하면 연필 · 지우개를 벗어나서 그대로 140이에요.
        static let bottomWithSundayAdd: CGFloat = 240
        /// 빈 요일 50, 요리가 있는 날은 적어도 182.
        static let emptyHeight: CGFloat = 50
        static let minHeight: CGFloat = 182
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

    var body: some View {
        ScrollViewReader { scroller in
            scroll(scroller)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.viewport = $0 }
                // 요일 미정이 하나도 없어 종이가 사라지면 다음엔 다시 접힌 채로 나와요.
                .onChange(of: unset.isEmpty) { _, isEmpty in if isEmpty { unsetExpanded.wrappedValue = false } }
        }
    }

    private var unsetExpanded: Binding<Bool> {
        Binding(get: { toggledUnset ?? memory.isUnsetExpanded }, set: {
            toggledUnset = $0
            memory.isUnsetExpanded = $0
        })
    }

    private func scroll(_ scroller: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(spacing: Layout.spacing) {
                if !unset.isEmpty {
                    MealUnsetPaper(entries: unset, isExpanded: unsetExpanded,
                                   focus: focus) { row($0, pitch: $1, style: $2, inset: $3) }
                }
                ForEach(days) { day in
                    MealDayPaper(day: day, focus: focus, onAdd: unset.isEmpty ? nil : { onAddToDay(day.weekday) },
                                 onPeel: { onPeel($0, day.weekday) }) { entry in
                        row(entry, pitch: Layout.lineSpacing, ink: MealDayStyle.weekday(day.weekday).ink)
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
            .padding(.bottom, Self.bottomPadding(days: days, showsAdd: !unset.isEmpty))
            .background {
                LongPressCatcher(canPress: { canPress() && dish(at: $0) != nil },
                                 onPress: { dish(at: $0).map(onPressDish) })
            }
            .modifier(MealScrollMemory(scroller: scroller, start: memory.plannerOffset) { memory.plannerOffset = $0 })
        }
        .scrollDisabled(peel.isActive || liftedID != nil)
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

    /// 요리 이름 한 줄 — 요일 종이 · 요일 미정 종이가 같이 써요. 이름 자리를 그 종이 상자에 적고, 지우개 자국을 그려요.
    private func row(_ entry: MealPlanEntry, pitch: CGFloat, style: DSTextStyle = DSFont.bodyLarge,
                     inset: CGFloat = DSSpacing.s2, ink: Color = DSColor.Text.primary) -> some View {
        let id = entry.id
        return MealPinnedFrames(box: frames.box(for: entry.weekday)) { box in
            MealErasableRow(slot: eraseBoard.slot(id), isDone: entry.isDone) { erasure, isStruck in
                MealRow(entry.name, strikeSeed: isStruck ? (entry.strokeSeed ?? 0) : nil, linePitch: pitch,
                        onNameFrame: { box.frames[id] = $0 }, onLineFrame: { box.setLine($0, for: id) },
                        erasure: erasure, style: style, ink: ink)
            }
            .onDisappear { box.remove(id) }
        }
        .opacity(liftedID == id ? 0 : 1)
        .contentShape(Rectangle().inset(by: -inset))
        .onTapGesture { onTapDish(entry) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("두 번 탭하면 요일을 바꿔요")
        // VoiceOver는 꾹 누르기 대신 두 번 탭 · "요일 바꾸기"로 메뉴를 열어요.
        .accessibilityAction { onPressDish(entry) }
        .modifier(MealRowActions(entry: entry, onChangeDay: onPressDish, onToggleDone: onToggleDone, onDelete: onDelete))
        .accessibilityFocused(focus, equals: .dish(id))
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
    var focus: AccessibilityFocusState<MealPlannerFocus?>.Binding?
    /// 빈 요일의 `+`. nil이면 `+`가 없어요 (옮겨 올 요일 미정 요리가 없을 때).
    var onAdd: (() -> Void)?
    /// VoiceOver 동작 (떼어 내기 대신).
    var onPeel: (MealPeelChoice) -> Void = { _ in }
    @ViewBuilder let row: (MealPlanEntry) -> Row
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: MealDayStyle { .weekday(day.weekday) }
    private var isEmpty: Bool { day.entries.isEmpty }

    private var weekdayName: String { MealDayText.weekdays[day.weekday - 1] }

    private var lines: [[String]] { day.entries.map { MealNameLines.lines($0.name, dynamicTypeSize: dynamicTypeSize) } }

    private var height: CGFloat { MealPlannerView.dayHeight(lineCounts: lines.map(\.count)) }

    private var doodles: MealDayDoodles {
        guard day.weekday == 2 else { return MealDayDoodles() }
        return .visible(weekday: day.weekday,
                        lineWidths: lines.joined().map { MealNameLines.width($0, dynamicTypeSize: dynamicTypeSize) },
                        paperHeight: height)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !isEmpty { list }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: height, alignment: .top)
        .background { MealDaySheet(weekday: day.weekday, isEmpty: isEmpty, doodles: doodles, showsFold: showsFold) }
        .accessibilityElement(children: .contain)
    }

    private var dayNumber: Int { MealWeek.calendar().component(.day, from: day.date) }

    /// 요일 머리 50: 날짜 동그라미 30 (x 24, y 12) · 8 · 요일 · 16 · 빈 요일 글.
    private var header: some View {
        HStack(spacing: 0) {
            headerText
            if isEmpty, let onAdd {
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
            if isEmpty {
                Text(MealDayText.empty)
                    .dsFont(DSFont.body)
                    .foregroundStyle(style.emptyText)
                    .padding(.leading, DSSpacing.s4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(weekdayName) \(dayNumber)일" + (isEmpty ? ", \(MealDayText.empty)" : ""))
        .accessibilityAddTraits(.isHeader)
        // 떼어 내기 대신 — 요리마다의 "삭제"와 헷갈리지 않게 요일을 붙여요.
        .accessibilityActions {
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
            ForEach(day.entries) { row($0) }
        }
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
