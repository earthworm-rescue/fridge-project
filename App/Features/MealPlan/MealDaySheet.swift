import SwiftUI
import DesignSystem

// 요일 종이의 **종이만** (색 · 무늬 · 접힌 모서리 · 낙서) — 사용자가 직접 그린 시안 `Section 1` (1882:50845) 값 그대로예요.
// 글자 · 요리 줄은 `MealDayPaper`가 이 위에 얹어요. 떼어 내기(다음 단계)도 같은 종이 · 접힌 모서리 뒷면 색(`fold`)을 써요.

/// 요일 하나의 색과 무늬.
struct MealDayStyle {
    enum Pattern: Equatable {
        /// 머리 줄 1pt + 44마다 0.5pt 점선 (월 · 목 · 금).
        case ruled
        /// 머리 줄만 (화) — 낙서가 있어요.
        case plain
        /// 12 간격 모눈 0.5pt (수).
        case grid
        /// 오선 · 마디 줄 · 높은음자리표 (토).
        case staff
        /// 11 간격 점 (일).
        case dots
    }

    let paper: Color
    /// 접힌 모서리 = 종이 뒷면 색.
    let fold: Color
    /// 날짜 동그라미.
    let circle: Color
    /// 빈 요일의 날짜 동그라미 (화요일만 시안에 있고, 채운 것보다 한 단계 옅어요).
    var emptyCircle: Color?
    let pattern: Pattern
    /// 무늬 선 · 점.
    let patternColor: Color
    /// 머리 줄 (y 51, 1pt). 토요일은 없어요.
    let headerLine: Color?
    /// 여백선 (x 24). 토요일은 없어요.
    let margin: Color?
    var marginWidth: CGFloat = Self.hairline
    /// 요일 · 날짜 · 요리 이름 · 그은 줄. 어두운 종이(목 갈색 · 일 파랑)는 흰색.
    var ink: Color = DSColor.Text.primary
    /// 빈 요일 글 · `+`. (임시) 어두운 종이(목 · 일)는 시안이 없어서 글자처럼 흰색.
    var emptyText: Color = DSColor.Text.placeholder
    var emptyIcon: Color = DSColor.Icon.primary

    /// Figma 가는 선 0.5.
    static let hairline: CGFloat = 0.5

    /// 빈 요일을 펼쳐 첫 줄을 쓰는 동안. 화요일은 시안(1929:52967)대로 한 단계 옅은 머리 줄 + 점선이고 여백선이 없어요.
    /// 다른 요일은 요리가 있을 때와 같은 무늬예요 (결정 2026-12-28).
    static func writingFirst(_ weekday: Int) -> MealDayStyle {
        let style = MealDayStyle.weekday(weekday)
        guard weekday == 2, let line = style.emptyCircle else { return style }
        return MealDayStyle(paper: style.paper, fold: style.fold, circle: style.circle, emptyCircle: style.emptyCircle,
                            pattern: .ruled, patternColor: line, headerLine: line, margin: nil)
    }

    static func weekday(_ weekday: Int) -> MealDayStyle {
        typealias P = DSColor.Primitive
        return switch weekday {
        case 1:
            MealDayStyle(paper: P.amber100, fold: P.amber200, circle: P.red400, pattern: .ruled,
                         patternColor: P.red400, headerLine: P.red400, margin: P.red400)
        case 2:
            MealDayStyle(paper: P.yellow200, fold: P.yellow300, circle: P.yellow500, emptyCircle: P.yellow400,
                         pattern: .plain, patternColor: P.yellow500, headerLine: P.yellow500, margin: P.yellow500)
        case 3:
            MealDayStyle(paper: P.cyan100, fold: P.cyan200, circle: P.cyan300, pattern: .grid,
                         patternColor: P.cyan300, headerLine: P.cyan300, margin: P.cyan300, marginWidth: DSBorderWidth.s1)
        case 4:
            MealDayStyle(paper: P.amber800, fold: P.amber700, circle: P.rose400, pattern: .ruled,
                         patternColor: P.rose400, headerLine: P.rose400, margin: P.rose400, ink: DSColor.Text.inverse,
                         emptyText: DSColor.Text.inverse, emptyIcon: DSColor.Icon.inverse)
        case 5:
            MealDayStyle(paper: P.rose200, fold: P.rose100, circle: P.red500, pattern: .ruled,
                         patternColor: P.red500, headerLine: P.red500, margin: P.red500)
        case 6:
            MealDayStyle(paper: P.green100, fold: P.green200, circle: P.green500, pattern: .staff,
                         patternColor: P.green400, headerLine: nil, margin: nil)
        default:
            MealDayStyle(paper: P.blue600, fold: P.blue500, circle: P.yellow500, pattern: .dots,
                         patternColor: P.blue400, headerLine: P.yellow500, margin: P.yellow500,
                         marginWidth: DSBorderWidth.s1, ink: DSColor.Text.inverse,
                         emptyText: DSColor.Text.inverse, emptyIcon: DSColor.Icon.inverse)
        }
    }
}

/// 요일 종이 한 장의 그림. 놓인 크기만큼 무늬가 이어져요.
struct MealDaySheet: View {
    let weekday: Int
    /// 빈 요일: 얇은 종이 — 접힌 모서리 · 무늬가 없어요.
    var isEmpty = false
    /// 빈 요일에 첫 줄을 쓰는 중: 접힌 모서리 없이 무늬만 있어요.
    var isWriting = false
    /// 종이 폭마다 낙서를 보일지 (좁은 종이는 글자 그림이 왼쪽으로 당겨져요).
    var doodles: (_ paperWidth: CGFloat) -> MealDayDoodles = { _ in MealDayDoodles() }
    /// 접힌 모서리 없이 네모난 종이 — 떼는 동안 `MealPeelPaper`가 접힌 모양을 직접 그려요.
    var showsFold = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var style: MealDayStyle { .weekday(weekday) }

    var body: some View {
        if isEmpty {
            RoundedRectangle(cornerRadius: DSRadius.s3, style: .circular).fill(style.paper)
                .overlay { if isWriting { MealDayPattern(style: .writingFirst(weekday)) } }
                .clipShape(RoundedRectangle(cornerRadius: DSRadius.s3, style: .circular))
                .accessibilityHidden(true)
        } else {
            paper
                .overlay { MealDayPattern(style: style) }
                .overlay { doodleArt }
                .clipShape(MealFoldedPaperShape(fold: showsFold ? MealFoldedPaper.foldSize : 0))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var paper: some View {
        if showsFold {
            MealFoldedPaper(color: style.paper, fold: style.fold)
        } else {
            Rectangle().fill(style.paper)
        }
    }

    private var doodleArt: some View {
        ZStack {
            GeometryReader { proxy in
                let doodles = doodles(proxy.size.width)
                if doodles.isOnPaper {
                    doodle("meal_day_smiley", doodles.smiley)
                        .position(x: MealDayDoodles.smiley.midX, y: MealDayDoodles.smiley.midY)
                    // 시안은 종이 맨 아랫줄 칸에 있어요 → 종이가 길어지면 맨 아랫줄을 따라 내려가요.
                    let rect = MealDayDoodles.message(paper: proxy.size)
                    doodle("meal_day_you_got_this", doodles.message).position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }

    private func doodle(_ name: String, _ state: MealDayDoodles.State) -> some View {
        Image(name)
            .opacity(state == .shown ? 1 : 0)
            .animation(MealDayDoodles.animation(to: state, reduceMotion: reduceMotion), value: state == .shown)
    }
}

/// 화요일 낙서 두 개(웃는 얼굴 · "you got this!")를 보일지.
struct MealDayDoodles: Equatable {
    enum State: Equatable {
        case shown
        /// 글자가 닿아 숨어요. `atOnce`: 다 적은 이름이 한꺼번에 나타나며 닿았어요 (두 줄 이름의 둘째 줄) — 겹쳐 보이지 않게 바로 숨겨요.
        case hidden(atOnce: Bool)
    }

    /// 요리가 있는 화요일 종이인지 — 아니면 낙서가 아예 없어요.
    var isOnPaper = false
    var smiley = State.hidden(atOnce: true)
    var message = State.hidden(atOnce: true)

    /// 숨길 땐 빨리, 다시 보일 땐 종이 높이가 다 바뀐 다음에 — 닿을락 말락 치는 동안 깜박이지 않아요. 동작 줄이기면 바로.
    static func animation(to state: State, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        return switch state {
        case .shown: .easeOut(duration: 0.2).delay(0.2)
        case .hidden(let atOnce): atOnce ? nil : .easeOut(duration: 0.15)
        }
    }

    /// 시안 자리 (종이 왼쪽 위 기준).
    static let smiley = CGRect(x: 262, y: 59, width: 51.2167, height: 51.2167)
    /// 글자 그림 90×50, 오른쪽 아래 (사용자 결정 2026-12-28 "이 자리로") — 182 종이에서 y 139 (맨 아래 7은 시안처럼 종이 끝에서 잘려요).
    /// 시안보다 좁은 종이(iPhone SE 등)에선 오른쪽 여백이 시안과 같게 왼쪽으로 당겨요. 넓은 종이는 그대로 243 (사용자 결정 2026-12-28).
    static func message(paper: CGSize) -> CGRect {
        CGRect(x: 243 - max(designWidth - paper.width, 0), y: paper.height - 43, width: 90, height: 50)
    }
    /// 시안의 종이 폭 (iPhone 17).
    private static let designWidth: CGFloat = 354

    /// 글자 한 줄 (줄바꿈된 이름은 줄마다 하나씩, 쓰는 중인 글자도).
    struct Line: Equatable {
        let width: CGFloat
        /// 방금 다 적은 요리의 줄 — 글자가 한꺼번에 나타나요.
        var isSettled = false
    }

    /// 낙서 규칙 (순수 계산, 결정 2026-12-28): 빈 줄이 없어도 보이고, 글자가 닿은 낙서만 하나씩 따로 숨어요. 글자를 지우면 다시 보여요.
    /// - Parameter lines: 위에서부터 글자 줄마다. 빈 화요일이면 비어 있어요 (낙서 없음).
    static func visible(weekday: Int, lines: [Line], paper: CGSize) -> MealDayDoodles {
        typealias L = MealPlannerView.Layout
        guard weekday == 2, !lines.isEmpty else { return MealDayDoodles() }
        func state(_ rect: CGRect) -> State {
            let touching = lines.enumerated().filter { index, line in
                line.width > 0 && CGRect(x: L.rowX, y: L.rowY + CGFloat(index) * L.lineSpacing, width: line.width, height: L.rowHeight).intersects(rect)
            }
            return touching.isEmpty ? .shown : .hidden(atOnce: touching.contains { $0.element.isSettled })
        }
        return MealDayDoodles(isOnPaper: true, smiley: state(smiley), message: state(message(paper: paper)))
    }
}

/// 종이 무늬. 좌표는 모두 종이 왼쪽 위 기준 (Figma 값).
private struct MealDayPattern: View {
    let style: MealDayStyle

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, size in draw(in: &context, size: size) }
            if style.pattern == .staff {
                GeometryReader { proxy in
                    ForEach(Array(MealDayStaff.tops(height: proxy.size.height).enumerated()), id: \.offset) { _, top in
                        Image("meal_day_clef").offset(x: MealDayStaff.clefX, y: top)
                    }
                }
            }
        }
    }

    private static let headerY: CGFloat = MealPlannerView.Layout.headerHeight + DSBorderWidth.s1

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let color = GraphicsContext.Shading.color(style.patternColor)
        let hair = MealDayStyle.hairline
        switch style.pattern {
        case .plain: break
        case .ruled:
            // Figma 점선 2 · 2: 양 끝이 반 칸이 되게 폭에 맞춰 조금 줄여요 (354pt → 1.989).
            let dash = MealDayDash.length(width: size.width)
            for y in stride(from: Self.headerY + MealPlannerView.Layout.lineSpacing, to: size.height,
                            by: MealPlannerView.Layout.lineSpacing) {
                context.stroke(.horizontal(y, to: size.width), with: color,
                               style: StrokeStyle(lineWidth: hair, dash: [dash, dash], dashPhase: dash / 2))
            }
        case .grid:
            for y in stride(from: Self.headerY + DSSpacing.s3, to: size.height, by: DSSpacing.s3) {
                context.stroke(.horizontal(y, to: size.width), with: color, lineWidth: hair)
            }
            for x in stride(from: DSSpacing.s3, to: size.width, by: DSSpacing.s3) {
                context.stroke(.vertical(x, from: Self.headerY, to: size.height), with: color, lineWidth: hair)
            }
        case .staff:
            for top in MealDayStaff.tops(height: size.height) {
                let first = top + MealDayStaff.lineInset
                for line in 0..<5 {
                    context.stroke(.horizontal(first + CGFloat(line) * MealDayStaff.lineGap, to: size.width),
                                   with: color, lineWidth: hair)
                }
                for x in stride(from: DSSpacing.s6, to: size.width, by: MealDayStaff.barGap) {
                    context.stroke(.vertical(x, from: first, to: first + 4 * MealDayStaff.lineGap), with: color, lineWidth: hair)
                }
            }
        case .dots:
            for y in stride(from: MealDayDots.first.y, to: size.height, by: MealDayDots.gap) {
                for x in stride(from: MealDayDots.first.x, to: size.width, by: MealDayDots.gap) {
                    context.fill(Path(ellipseIn: CGRect(x: x - 0.5, y: y - 0.5, width: 1, height: 1)), with: color)
                }
            }
        }
        if let margin = style.margin {
            context.stroke(.vertical(DSSpacing.s6, from: Self.headerY, to: size.height), with: .color(margin),
                           lineWidth: style.marginWidth)
        }
        if let line = style.headerLine {
            context.stroke(.horizontal(Self.headerY, to: size.width), with: .color(line), lineWidth: DSBorderWidth.s1)
        }
    }
}

/// 일요일 점: 지름 1, 11 간격 (Figma `Dotted`).
private enum MealDayDots {
    static let first = CGPoint(x: 13.5, y: 54.5)
    static let gap: CGFloat = 11
}

/// 토요일 오선 (Figma `Frame 85`–`87`): 32 높이 묶음 안에 6 간격 다섯 줄, 48마다 마디 줄, 왼쪽에 높은음자리표.
enum MealDayStaff {
    static let clefX: CGFloat = 6
    static let lineInset: CGFloat = 4
    static let lineGap: CGFloat = 6
    static let barGap: CGFloat = 48

    /// 묶음 위 끝들. 시안 세 묶음은 46 간격(55 · 101 · 147)이에요.
    /// 네 번째부터는 시안도 앱도 요리 줄과 같은 44 간격(191 · 235) — 46을 이어 가면 줄이 늘수록 글자와 어긋나요.
    static func tops(height: CGFloat) -> [CGFloat] {
        let slots = Int(((height - MealPlannerView.Layout.headerHeight) / MealPlannerView.Layout.lineSpacing).rounded(.down))
        return (0..<max(slots, 0)).map { index in
            55 + CGFloat(min(index, 2)) * 46 + CGFloat(max(index - 2, 0)) * MealPlannerView.Layout.lineSpacing
        }
    }
}

extension Path {
    static func horizontal(_ y: CGFloat, to width: CGFloat) -> Path {
        Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: width, y: y)) }
    }

    static func vertical(_ x: CGFloat, from top: CGFloat, to bottom: CGFloat) -> Path {
        Path { $0.move(to: CGPoint(x: x, y: top)); $0.addLine(to: CGPoint(x: x, y: bottom)) }
    }
}
