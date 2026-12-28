import SwiftUI
import DesignSystem

/// 요일 미정 종이 — 요일을 안 정한 요리를 월요일 종이 위에 모아요 (Figma `Undecided` 접힘 1880:40664 · 펼친 화면 1881:44269).
/// 점선 테두리의 흰 종이. 머리를 누르면 접고 펴고, 요리 이름을 꾹 누르면 요일을 바꿔요 (`MealPlannerView`). 요리가 없으면 화면이 이 종이를 아예 안 그려요.
///
/// 처음엔 접힘 (접고 편 상태는 플래너가 들고 있어요).
struct MealUnsetPaper<Row: View>: View {
    let entries: [MealPlanEntry]
    /// 이 종이에 쓰는 줄. 쓰는 동안은 접혀 있었어도 펼쳐져요.
    var editor: MealPaperEditor?
    var settledID: UUID?
    /// 빈 곳을 눌렀어요 (쓰는 중이면 어디를 눌러도).
    var onTapPaper: () -> Void = {}
    /// 어느 종이에든 쓰는 중이면 있어요 — 머리를 눌러도 접고 펴지 않고 저장하고 닫기만 해요 (PM 결정 2026-12-28).
    var onCloseWriting: (() -> Void)?
    /// VoiceOver 동작 "요일 미정에 요리 적기".
    var onWrite: () -> Void = {}
    /// 키보드 위로 보이는 높이 (쓰는 종이를 스크롤로 보여 줄 때).
    var viewport: CGFloat = 0
    @Binding var isExpanded: Bool
    /// 메뉴에서 옮긴 요리가 접힌 이 종이로 들어오면 VoiceOver 초점이 머리로 와요.
    var focus: AccessibilityFocusState<MealPlannerFocus?>.Binding
    /// 이름 줄 (글꼴은 이 종이가 정해요).
    @ViewBuilder let row: (_ entry: MealPlanEntry, _ style: DSTextStyle) -> Row

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 쓰는 줄 말고 적힌 요리들.
    private var saved: [MealPlanEntry] { entries.filter { $0.id != editor?.entryID } }
    private var isOpen: Bool { isExpanded || editor != nil }
    private var count: Int { saved.count + (editor?.hasName == true ? 1 : 0) }

    private var lineCounts: [Int] {
        saved.map { MealNameLines.lines($0.name, style: MealUnsetLayout.nameStyle, dynamicTypeSize: dynamicTypeSize).count }
            + (editor == nil ? [] : [1])
    }

    private var editorTop: CGFloat {
        let above = editor?.above(entries) ?? []
        return MealPaperReveal.rowTop(firstRow: MealUnsetLayout.rowY, lineCounts: above.map {
            MealNameLines.lines($0.name, style: MealUnsetLayout.nameStyle, dynamicTypeSize: dynamicTypeSize).count
        })
    }

    private var height: CGFloat {
        editor != nil && entries.isEmpty
            ? MealPlannerView.Layout.writingFirstHeight
            : MealUnsetLayout.height(isExpanded: isOpen, lineCounts: lineCounts)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DSRadius.s3, style: .circular) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isOpen { list }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .modifier(MealPaperHeight(height: height, isWriting: editor != nil || entries.contains { $0.id == settledID }))
        .background { paper }
        .clipShape(shape)
        .contentShape(shape)
        .onTapGesture(perform: onTapPaper)
        .modifier(MealPaperReveal(isWriting: editor != nil, paperHeight: height, rowTop: editorTop, viewport: viewport))
        .accessibilityElement(children: .contain)
    }

    /// 머리 50: `?` 동그라미 30 (x 24, y 12) · 8 · 요일 미정 · 8 · 개수 · 꺾쇠 24 (x 314, y 13). 전체가 누르는 곳이에요.
    private var header: some View {
        Button {
            if let onCloseWriting { return onCloseWriting() }
            withAnimation(MealSwitchMotion.animation(reduceMotion: reduceMotion)) { isExpanded.toggle() }
        } label: {
            HStack(spacing: DSSpacing.s2) {
                Text("?")
                    .foregroundStyle(DSColor.Text.secondary)
                    .fixedSize()
                    .frame(width: 30, height: 30)
                    .overlay { Circle().strokeBorder(DSColor.Primitive.gray300, lineWidth: DSBorderWidth.s1) }
                Text(MealUnsetLayout.title)
                    .foregroundStyle(DSColor.Text.primary)
                Text(MealUnsetLayout.countText(count))
                    .foregroundStyle(DSColor.Text.placeholder)
                Spacer(minLength: 0)
                (isOpen ? DSIcon.caretUp : DSIcon.caretDown).view(side: DSSize.s6)
                    .foregroundStyle(DSColor.Icon.primary)
                    .padding(.trailing, DSSpacing.s4)
                    // Figma y 13 (동그라미 가운데보다 2 위).
                    .offset(y: -DSSpacing.s0_5)
            }
            .dsFont(DSFont.body)
            .padding(.leading, DSSpacing.s6)
            .padding(.top, DSSpacing.s3)
            .frame(height: MealPlannerView.Layout.headerHeight, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(MealUnsetLayout.title), \(MealUnsetLayout.countText(count))")
        .accessibilityValue(isOpen ? "펼쳐짐" : "접힘")
        .accessibilityAction(named: MealPaperText.writeAction(nil), onWrite)
        .accessibilityFocused(focus, equals: .unsetHeader)
    }

    /// 요리 줄 (x 36). 줄 간격은 점선과 같은 44예요.
    private var list: some View {
        VStack(alignment: .leading, spacing: MealPlannerView.Layout.lineSpacing - MealPlannerView.Layout.rowHeight) {
            ForEach(editor?.lines(entries) ?? entries.map(MealPaperLine.row)) { line in
                switch line {
                case .row(let entry):
                    row(entry, MealUnsetLayout.nameStyle)
                        .transition(MealPaperSwap.row(entry.id, isWriting: editor != nil, settledID: settledID))
                case .editor:
                    if let editor {
                        MealPaperEditorRow(editor: editor, style: MealUnsetLayout.nameStyle).transition(.identity)
                    }
                }
            }
        }
        .padding(.top, MealUnsetLayout.rowY - MealPlannerView.Layout.headerHeight)
        .padding(.leading, MealPlannerView.Layout.rowX)
        .padding(.trailing, DSSpacing.s3)
    }

    private var paper: some View {
        shape.fill(DSColor.Background.default)
            .overlay {
                // 시안 두 장의 테두리 색이 달라요: 접힘 `border/default`(gray/200), 펼침 gray/300.
                shape.strokeBorder(isOpen ? DSColor.Primitive.gray300 : DSColor.Border.default,
                                   style: StrokeStyle(lineWidth: DSBorderWidth.s1, dash: [DSSpacing.s1, DSSpacing.s1]))
            }
            .overlay {
                if isOpen { Canvas { context, size in Self.drawLines(in: &context, size: size) } }
            }
            .accessibilityHidden(true)
    }

    /// 머리 아래엔 줄이 없고, 요리 줄 사이에 1pt 점선 (4 · 4, 자리는 `MealUnsetLayout.ruleYs`).
    private static func drawLines(in context: inout GraphicsContext, size: CGSize) {
        let dash = MealDayDash.length(width: size.width, unit: DSSpacing.s1)
        for y in MealUnsetLayout.ruleYs(height: size.height) {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(path, with: .color(DSColor.Primitive.gray200),
                           style: StrokeStyle(lineWidth: DSBorderWidth.s1, dash: [dash, dash], dashPhase: dash / 2))
        }
    }
}

/// 요일 미정 종이의 글 · 자리 (순수 계산).
enum MealUnsetLayout {
    static let title = "요일 미정"
    static func countText(_ count: Int) -> String { "\(count)개" }

    /// 접힘 50 · 펼침은 요일 종이와 같아요: 세 줄까지 182, 그다음부터 한 줄에 44씩 (줄바꿈된 이름은 늘어난 줄도, 결정 2026-12-28).
    static func height(isExpanded: Bool, lineCounts: [Int]) -> CGFloat {
        isExpanded ? MealPlannerView.dayHeight(lineCounts: lineCounts) : MealPlannerView.Layout.headerHeight
    }

    /// 점선 자리 (선 가운데 y): 첫 줄 아래 93.5부터 44마다. 종이 아래 끝에 붙는 줄은 테두리와 겹쳐서 안 그려요.
    static func ruleYs(height: CGFloat) -> [CGFloat] {
        let pitch = MealPlannerView.Layout.lineSpacing
        return Array(stride(from: MealPlannerView.Layout.headerHeight + pitch - DSBorderWidth.s1 / 2, to: height - pitch / 2, by: pitch))
    }

    /// 이름 글꼴 18/28 — 요일 종이 · 시안과 같아요 (사용자 결정 2026-12-28). 머리(요일 미정 · 개수)는 16 그대로.
    static let nameStyle = DSFont.bodyLarge
    /// 첫 줄 위 끝: 시안과 요일 종이처럼 59 (글자 가운데는 머리 아래 50 · 첫 점선 94의 가운데보다 1 아래).
    static let rowY: CGFloat = MealPlannerView.Layout.rowY
}
