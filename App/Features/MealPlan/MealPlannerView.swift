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
        /// 마지막 종이 아래 끝 ~ 화면 아래 끝: 귀퉁이 종이(152) 위 8 — 탭 바(92)보다도 위예요. (임시)
        @MainActor static let bottom: CGFloat = MealSwitchPaper.hitSize.height + spacing
        /// 빈 요일 50, 요리가 있는 날은 적어도 182.
        static let emptyHeight: CGFloat = 50
        static let minHeight: CGFloat = 182
        /// 요일 머리 50 (그 아래 끝부터 공책 줄) · 줄 간격 44.
        static let headerHeight: CGFloat = 50
        static let lineSpacing: CGFloat = NotebookPaper.Notebook.lineSpacing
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

/// 요일 종이 색 — Figma 시안 값 그대로예요.
/// 명세 규칙(접힌 모서리 X/300, 줄 · 동그라미 X/400)과 다른 곳: 월요일(모서리 gray/200, 줄 · 동그라미 cyan/200) · 금요일(줄 · 동그라미 rose/300).
/// 빨간 여백선은 시안처럼 월 · 수 · 금 · 일에만 있어요.
struct MealDayPalette {
    let paper: Color
    let fold: Color
    let line: Color
    let margin: Color?

    static func weekday(_ weekday: Int) -> MealDayPalette {
        typealias P = DSColor.Primitive
        return switch weekday {
        case 1: MealDayPalette(paper: P.gray100, fold: P.gray200, line: P.cyan200, margin: P.red400)
        case 2: MealDayPalette(paper: P.yellow200, fold: P.yellow300, line: P.yellow400, margin: nil)
        case 3: MealDayPalette(paper: P.blue200, fold: P.blue300, line: P.blue400, margin: P.rose400)
        case 4: MealDayPalette(paper: P.orange200, fold: P.orange300, line: P.orange400, margin: nil)
        case 5: MealDayPalette(paper: P.rose200, fold: P.rose300, line: P.rose300, margin: P.orange500)
        case 6: MealDayPalette(paper: P.cyan200, fold: P.cyan300, line: P.cyan400, margin: nil)
        default: MealDayPalette(paper: P.lime200, fold: P.lime300, line: P.lime400, margin: P.orange500)
        }
    }
}

/// 요일 종이 한 장 (Figma `Day`).
struct MealDayPaper: View {
    let day: MealPlannerDay
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var palette: MealDayPalette { .weekday(day.weekday) }
    private var isEmpty: Bool { day.entries.isEmpty }

    static let weekdayNames = ["월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일"]
    static let emptyMessage = "요리가 없어요."

    private var height: CGFloat {
        MealPlannerView.dayHeight(lineCounts: day.entries.map {
            MealNameLines.lines($0.name, dynamicTypeSize: dynamicTypeSize).count
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !isEmpty { list }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: height, alignment: .top)
        .background { paper }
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
                .overlay { Circle().strokeBorder(palette.line, lineWidth: DSBorderWidth.s1) }
                .padding(.trailing, DSSpacing.s2)
            Text(Self.weekdayNames[day.weekday - 1])
                .dsFont(DSFont.body)
            if isEmpty {
                Text(Self.emptyMessage)
                    .dsFont(DSFont.body)
                    .foregroundStyle(DSColor.Text.placeholder)
                    .padding(.leading, DSSpacing.s4)
                Spacer(minLength: 0)
                // 누르면 무엇을 할지 아직 안 정해져서 그림만 둬요.
                DSIcon.plus.view(side: DSSize.s6)
                    .foregroundStyle(DSColor.Icon.primary)
                    .padding(.trailing, DSSpacing.s4)
                    // Figma y 13 (날짜 동그라미 가운데보다 2 위).
                    .offset(y: -DSSpacing.s0_5)
            }
        }
        .foregroundStyle(DSColor.Text.primary)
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
                        linePitch: MealPlannerView.Layout.lineSpacing)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
            }
        }
        .padding(.top, DSSpacing.s2 + DSBorderWidth.s1)
        .padding(.leading, DSSpacing.s6 + DSSpacing.s3)
        .padding(.trailing, DSSpacing.s3)
    }

    @ViewBuilder
    private var paper: some View {
        if isEmpty {
            RoundedRectangle(cornerRadius: DSRadius.s3).fill(palette.paper)
        } else {
            MealFoldedPaper(color: palette.paper, fold: palette.fold)
                .overlay {
                    Canvas { context, size in Self.drawLines(in: &context, size: size, palette: palette) }
                        .accessibilityHidden(true)
                }
                .clipShape(MealFoldedPaperShape(fold: MealFoldedPaper.foldSize))
        }
    }

    /// 첫 줄 2pt 실선(y 50–52), 그 아래 44마다 1pt 점선, 여백선 x 24 (1pt, y 52부터).
    private static func drawLines(in context: inout GraphicsContext, size: CGSize, palette: MealDayPalette) {
        let first = MealPlannerView.Layout.headerHeight + DSBorderWidth.s2 / 2
        context.stroke(hLine(first, width: size.width), with: .color(palette.line), lineWidth: DSBorderWidth.s2)
        // Figma 점선 2 · 2: 양 끝이 반 칸이 되게 폭에 맞춰 조금 줄여요 (354pt → 1.989).
        let dash = dashLength(width: size.width)
        var y = first + MealPlannerView.Layout.lineSpacing
        while y < size.height {
            context.stroke(hLine(y, width: size.width), with: .color(palette.line),
                           style: StrokeStyle(lineWidth: DSBorderWidth.s1, dash: [dash, dash], dashPhase: dash / 2))
            y += MealPlannerView.Layout.lineSpacing
        }
        if let margin = palette.margin {
            var path = Path()
            path.move(to: CGPoint(x: DSSpacing.s6, y: first + DSBorderWidth.s2 / 2))
            path.addLine(to: CGPoint(x: DSSpacing.s6, y: size.height))
            context.stroke(path, with: .color(margin), lineWidth: DSBorderWidth.s1)
        }
    }

    /// `unit`: Figma 점선 칸 (요일 종이 2, 요일 미정 종이 4).
    static func dashLength(width: CGFloat, unit: CGFloat = DSSpacing.s0_5) -> CGFloat {
        let pair = unit * 2
        return width / max((width / pair).rounded(), 1) / 2
    }

    private static func hLine(_ y: CGFloat, width: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: width, y: y))
        return path
    }
}
