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

/// 플래너 화면 — 요일마다 종이 한 장 (Figma `식단표/메인/플래너_SwitchPaper` 1864:38057).
/// 요일을 안 정한 요리는 맨 위 `요일 미정` 종이에서 요일을 골라요 (`MealUnsetPaper`).
/// 요일 종이는 보기만 해요: 줄 누르기 · 연필 · 지우개 · 빈 요일 `+` · 종이 떼기는 아직 안 정해져서 동작이 없어요.
struct MealPlannerView: View {
    let days: [MealPlannerDay]
    var unset: [MealPlanEntry] = []
    /// `요일 미정` 종이의 요리를 눌렀어요.
    var onSelectUnset: (MealPlanEntry) -> Void = { _ in }
    /// 종이를 접었거나 다른 곳을 눌렀어요 — 열린 요일 고르기를 닫아요.
    var onDismissPicker: () -> Void = {}
    /// 요일을 고르는 중인 요리 — 열린 요일 고르기에 가리면 그 줄이 보이게 스크롤해요.
    var assigningID: UUID?
    /// 화면 아래 끝 ~ 요일 고르기 위 끝.
    var pickerInset: CGFloat = 0
    /// `요일 미정` 종이를 펼친 채로 시작 (확인용).
    var startsExpanded: Bool = Self.debugStartsExpanded

    /// `요일 미정` 줄 자리 · 보이는 영역 (`.global`). 스크롤마다 바뀌어서 관찰하지 않는 상자에 둬요.
    @State private var frames = FrameBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    final class FrameBox {
        var rows: [UUID: CGRect] = [:]
        var viewport: CGRect = .zero
    }

    enum Layout {
        /// 종이 사이 8 · 맨 위 8 · 양옆 24.
        static let spacing: CGFloat = DSSpacing.s2
        static let side: CGFloat = DSSpacing.s6
        /// 마지막 종이 아래 끝 ~ 화면 아래 끝 (Figma 1880:40561 · 1881:44269 둘 다 140).
        static let bottom: CGFloat = 140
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

    /// 누른 줄이 요일 고르기에 가리면, 줄 칸(이름 위아래 8 = 44) 아래 끝이 요일 고르기 위 끝에 닿을 만큼만 올리는
    /// `scrollTo` 기준점 y (순수 계산). 안 가리면 `nil` — 스크롤하지 않아요.
    static func revealAnchorY(row: CGRect, viewport: CGRect, pickerInset: CGFloat) -> CGFloat? {
        let covered = row.maxY + DSSpacing.s2 - (viewport.maxY - pickerInset)
        let room = viewport.height - row.height
        guard covered > 0.5, room > 0 else { return nil }
        // `scrollTo`는 줄의 y 비율 지점과 화면의 같은 비율 지점을 맞춰요: 줄 위 끝 = 비율 × (화면 높이 − 줄 높이).
        return (row.minY - covered - viewport.minY) / room
    }

    private func revealAssigning(_ scroller: ScrollViewProxy) {
        guard let assigningID, let row = frames.rows[assigningID],
              let y = Self.revealAnchorY(row: row, viewport: frames.viewport, pickerInset: pickerInset) else { return }
        withAnimation(MealSwitchMotion.animation(reduceMotion: reduceMotion)) {
            scroller.scrollTo(assigningID, anchor: UnitPoint(x: 0.5, y: y))
        }
    }

    var body: some View {
        ScrollViewReader { scroller in
            scroll
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.viewport = $0 }
                .onChange(of: assigningID) { _, _ in revealAssigning(scroller) }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(spacing: Layout.spacing) {
                if !unset.isEmpty {
                    MealUnsetPaper(entries: unset, startsExpanded: startsExpanded,
                                   onSelect: onSelectUnset, onCollapse: onDismissPicker,
                                   onRowFrame: { frames.rows[$0] = $1 })
                }
                ForEach(days) { MealDayPaper(day: $0) }
            }
            .padding(.horizontal, Layout.side)
            .padding(.top, Layout.spacing)
            .padding(.bottom, Layout.bottom)
            .contentShape(Rectangle())
            .onTapGesture(perform: onDismissPicker)
        }
        #if DEBUG
        .defaultScrollAnchor(DebugLaunchOptions.mealPlannerEnd ? .bottom : .top)
        #endif
    }

    private static var debugStartsExpanded: Bool {
        #if DEBUG
        DebugLaunchOptions.mealUnsetExpanded
        #else
        false
        #endif
    }
}

/// 요일 종이 한 장 (Figma `Day`).
struct MealDayPaper: View {
    let day: MealPlannerDay
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: MealDayStyle { .weekday(day.weekday) }
    private var isEmpty: Bool { day.entries.isEmpty }

    static let weekdayNames = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"]
    static let emptyMessage = "요리가 없어요."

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
        .background { MealDaySheet(weekday: day.weekday, isEmpty: isEmpty, doodles: doodles) }
        .accessibilityElement(children: .contain)
    }

    private var dayNumber: Int { MealWeek.calendar().component(.day, from: day.date) }

    /// 요일 머리 50: 날짜 동그라미 30 (x 24, y 12) · 8 · 요일 · 16 · 빈 요일 글.
    private var header: some View {
        HStack(spacing: 0) {
            Text("\(dayNumber)")
                .dsFont(DSFont.body)
                .fixedSize()
                .frame(width: 30, height: 30)
                .overlay { Circle().strokeBorder(isEmpty ? style.emptyCircle ?? style.circle : style.circle, lineWidth: DSBorderWidth.s1) }
                .padding(.trailing, DSSpacing.s2)
            Text(Self.weekdayNames[day.weekday - 1])
                .dsFont(DSFont.body)
            if isEmpty {
                Text(Self.emptyMessage)
                    .dsFont(DSFont.body)
                    .foregroundStyle(style.emptyText)
                    .padding(.leading, DSSpacing.s4)
                Spacer(minLength: 0)
                // 누르면 무엇을 할지 아직 안 정해져서 그림만 둬요.
                DSIcon.plus.view(side: DSSize.s6)
                    .foregroundStyle(style.emptyIcon)
                    .padding(.trailing, DSSpacing.s4)
                    // Figma y 13 (날짜 동그라미 가운데보다 2 위).
                    .offset(y: -DSSpacing.s0_5)
            }
        }
        .foregroundStyle(style.ink)
        .padding(.leading, DSSpacing.s6)
        .padding(.top, DSSpacing.s3)
        .frame(height: MealPlannerView.Layout.headerHeight, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.weekdayNames[day.weekday - 1]) \(dayNumber)일" + (isEmpty ? ", \(Self.emptyMessage)" : ""))
        .accessibilityAddTraits(.isHeader)
    }

    /// 요리 줄 (첫 줄 y 59, 44 간격, x 36). 끼니 태그는 데이터가 없어서 이름만 보여요.
    private var list: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach(day.entries) { entry in
                MealRow(entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                        linePitch: MealPlannerView.Layout.lineSpacing, ink: style.ink)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
            }
        }
        .padding(.top, DSSpacing.s2 + DSBorderWidth.s1)
        .padding(.leading, DSSpacing.s6 + DSSpacing.s3)
        .padding(.trailing, DSSpacing.s3)
    }

    /// `unit`: Figma 점선 칸 (요일 종이 2, 요일 미정 종이 4).
    static func dashLength(width: CGFloat, unit: CGFloat = DSSpacing.s0_5) -> CGFloat {
        let pair = unit * 2
        return width / max((width / pair).rounded(), 1) / 2
    }
}
