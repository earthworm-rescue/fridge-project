import SwiftUI
import DesignSystem

/// 요일 미정 종이 — 요일을 안 정한 요리를 월요일 종이 위에 모아요 (Figma `Undecided` 접힘 1870:38955 · 펼침 1870:39422).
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

    private var height: CGFloat {
        Self.height(isExpanded: isExpanded, lineCounts: entries.map {
            MealNameLines.lines($0.name, dynamicTypeSize: dynamicTypeSize).count
        })
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DSRadius.s3) }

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

    /// 요리 줄 — 요일 종이와 같은 자리 (첫 줄 y 59, 44 간격, x 36). 줄마다 누르는 높이 44.
    private var list: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach(entries) { entry in
                Button { onSelect(entry) } label: {
                    MealRow(entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                            linePitch: MealPlannerView.Layout.lineSpacing)
                        .contentShape(Rectangle().inset(by: -DSSpacing.s2))
                }
                .buttonStyle(.plain)
                .id(entry.id)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [id = entry.id] in onRowFrame(id, $0) }
                .accessibilityLabel(entry.isDone ? "\(entry.name), 다 만들었어요" : entry.name)
                .accessibilityHint(entry.isDone ? "다 만든 요리는 고칠 수 없어요" : "두 번 탭하면 요일을 골라요")
            }
        }
        .padding(.top, DSSpacing.s2 + DSBorderWidth.s1)
        .padding(.leading, DSSpacing.s6 + DSSpacing.s3)
        .padding(.trailing, DSSpacing.s3)
    }

    private var paper: some View {
        shape.fill(DSColor.Background.default)
            .overlay {
                shape.strokeBorder(DSColor.Primitive.gray300,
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
