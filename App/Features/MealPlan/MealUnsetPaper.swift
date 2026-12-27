import SwiftUI
import DesignSystem

/// 요일 미정 종이 — 요일을 안 정한 요리를 월요일 종이 위에 모아요 (Figma `Undecided` 접힘 1880:40664 · 펼친 화면 1881:44269).
/// 점선 테두리의 흰 종이. 머리를 누르면 접고 펴고, 요리 이름을 누르면 요일을 골라요. 요리가 없으면 화면이 이 종이를 아예 안 그려요.
///
/// 임시: 처음엔 접힘 · 접고 편 상태는 기억하지 않아요 (플래너를 새로 열거나 종이가 사라지면 다시 접힘).
struct MealUnsetPaper: View {
    let entries: [MealPlanEntry]
    /// 요리 이름을 눌렀어요.
    let onSelect: (MealPlanEntry) -> Void
    /// 접었어요 (열려 있던 요일 고르기도 닫아요).
    let onCollapse: () -> Void
    /// 이름 줄 자리 (`.global`).
    let onRowFrame: (UUID, CGRect) -> Void

    @State private var isExpanded: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let title = "요일 미정"
    static func countText(_ count: Int) -> String { "\(count)개" }

    init(entries: [MealPlanEntry], startsExpanded: Bool = false,
         onSelect: @escaping (MealPlanEntry) -> Void, onCollapse: @escaping () -> Void,
         onRowFrame: @escaping (UUID, CGRect) -> Void = { _, _ in }) {
        self.entries = entries
        self.onSelect = onSelect
        self.onCollapse = onCollapse
        self.onRowFrame = onRowFrame
        _isExpanded = State(initialValue: startsExpanded)
    }

    /// 접힘 50 · 펼침은 요일 종이와 같은 규칙 (적어도 182, 4개부터 44씩, 줄바꿈된 줄마다 44).
    static func height(isExpanded: Bool, lineCounts: [Int]) -> CGFloat {
        isExpanded ? MealPlannerView.dayHeight(lineCounts: lineCounts) : MealPlannerView.Layout.headerHeight
    }

    /// 이름 글꼴 16/20 (Figma 1881:44269 펼친 종이 — 요일 종이의 18/28보다 작아요).
    static let nameStyle = DSFont.body
    /// 첫 줄 위 끝 (글자 가운데 y 71).
    static let rowY: CGFloat = 57

    /// 이름 줄 간격. 시안은 40(글자 줄 24 + 16)이지만 점선은 44마다예요.
    /// (임시) 세 줄까지는 시안 그대로 40, 네 줄부터는 이름이 점선에 걸려서 점선과 같은 44.
    static func linePitch(lineCounts: [Int]) -> CGFloat {
        lineCounts.reduce(0) { $0 + max($1, 1) } <= 3 ? 40 : MealPlannerView.Layout.lineSpacing
    }

    private var lineCounts: [Int] {
        entries.map { MealNameLines.lines($0.name, style: Self.nameStyle, dynamicTypeSize: dynamicTypeSize).count }
    }

    private var height: CGFloat { Self.height(isExpanded: isExpanded, lineCounts: lineCounts) }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DSRadius.s3, style: .circular) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded { list }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: height, alignment: .top)
        .background { paper }
        .clipShape(shape)
        .accessibilityElement(children: .contain)
    }

    /// 머리 50: `?` 동그라미 30 (x 24, y 12) · 8 · 요일 미정 · 8 · 개수 · 꺾쇠 24 (x 314, y 13). 전체가 누르는 곳이에요.
    private var header: some View {
        Button {
            withAnimation(MealSwitchMotion.animation(reduceMotion: reduceMotion)) { isExpanded.toggle() }
            if !isExpanded { onCollapse() }
        } label: {
            HStack(spacing: DSSpacing.s2) {
                Text("?")
                    .foregroundStyle(DSColor.Text.secondary)
                    .fixedSize()
                    .frame(width: 30, height: 30)
                    .overlay { Circle().strokeBorder(DSColor.Primitive.gray300, lineWidth: DSBorderWidth.s1) }
                Text(Self.title)
                    .foregroundStyle(DSColor.Text.primary)
                Text(Self.countText(entries.count))
                    .foregroundStyle(DSColor.Text.placeholder)
                Spacer(minLength: 0)
                (isExpanded ? DSIcon.caretUp : DSIcon.caretDown).view(side: DSSize.s6)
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
        .accessibilityLabel("\(Self.title), \(Self.countText(entries.count))")
        .accessibilityValue(isExpanded ? "펼쳐짐" : "접힘")
    }

    /// 요리 줄 (x 36). 줄 사이 빈 곳도 반씩 누르는 곳이에요 (줄마다 40 · 44).
    private var list: some View {
        let pitch = Self.linePitch(lineCounts: lineCounts)
        let gap = pitch - MealPlannerView.Layout.rowHeight
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(entries) { entry in
                Button { onSelect(entry) } label: {
                    MealRow(entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                            linePitch: pitch, style: Self.nameStyle)
                        .contentShape(Rectangle().inset(by: -gap / 2))
                }
                .buttonStyle(.plain)
                .id(entry.id)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [id = entry.id] in onRowFrame(id, $0) }
                .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
                .accessibilityHint(entry.isDone ? "다 만든 요리는 고칠 수 없어요" : "두 번 탭하면 요일을 골라요")
            }
        }
        .padding(.top, Self.rowY - MealPlannerView.Layout.headerHeight)
        .padding(.leading, MealPlannerView.Layout.rowX)
        .padding(.trailing, DSSpacing.s3)
    }

    private var paper: some View {
        shape.fill(DSColor.Background.default)
            .overlay {
                // 시안 두 장의 테두리 색이 달라요: 접힘 `border/default`(gray/200), 펼침 gray/300.
                shape.strokeBorder(isExpanded ? DSColor.Primitive.gray300 : DSColor.Border.default,
                                   style: StrokeStyle(lineWidth: DSBorderWidth.s1, dash: [DSSpacing.s1, DSSpacing.s1]))
            }
            .overlay {
                if isExpanded { Canvas { context, size in Self.drawLines(in: &context, size: size) } }
            }
            .accessibilityHidden(true)
    }

    /// 머리 아래엔 줄이 없고, 요리 줄마다 아래에 1pt 점선 (선 가운데 y 93.5부터 44마다, 4 · 4).
    private static func drawLines(in context: inout GraphicsContext, size: CGSize) {
        let dash = MealDayPaper.dashLength(width: size.width, unit: DSSpacing.s1)
        let pitch = MealPlannerView.Layout.lineSpacing
        var y = MealPlannerView.Layout.headerHeight - DSBorderWidth.s1 / 2 + pitch
        while y < size.height {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(path, with: .color(DSColor.Primitive.gray200),
                           style: StrokeStyle(lineWidth: DSBorderWidth.s1, dash: [dash, dash], dashPhase: dash / 2))
            y += pitch
        }
    }
}
