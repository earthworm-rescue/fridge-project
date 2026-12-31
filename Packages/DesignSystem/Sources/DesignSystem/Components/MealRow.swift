import SwiftUI
import UIKit

/// `List Row/Meal` (Figma `1059:1888`) — 식단표 한 줄.
/// 요리 이름(`Round/Body Large` 18/28, `text/primary`) + 간격 8 + 태그 Slot(`Show tag`, 보통 `Tag` Neutral 요일).
/// 이름은 '…'로 줄이지 않고 **줄바꿈**해요 (결정 2026-12-22): `Name` 최대 너비 280, 행은 위쪽 맞춤이고 내용만큼 늘어나요.
/// 줄 간격 `linePitch`: 기본은 줄 높이 28(줄이 붙어서), 공책 화면은 공책 줄 간격 44를 줘서 둘째 줄도 다음 공책 줄에 와요
/// (사용자 결정 2026-12-22 "추천대로") → 행 높이 = (줄 수 − 1) × 44 + 28.
/// 태그는 마지막 줄 글자 바로 뒤 8에 붙고, 그 줄 세로 가운데(기본 글자 크기에서 줄 위 2 — Figma 태그 묶음 위 여백 2)에 와요
/// (Figma 시안 `1842:36356`). 마지막 줄 뒤에 안 들어가면 다음 줄(한 `linePitch` 아래) 맨 앞으로 내려가요. 한 줄이면 전과 같은 모양이에요.
/// 다 만든 줄은 이름 위에 `HandDrawnStroke` Strike를 **줄마다** 그 줄 글자 폭만큼 얹어요 (Figma `657:22242` `Pencil Strike`:
/// 줄 왼쪽 끝에서 시작, 줄 위에서 10 → 선 가운데가 줄 가운데보다 2 위).
public struct MealRow<TagContent: View>: View {
    /// Figma 줄 높이 28 (한 줄일 때 행 높이).
    public static var height: CGFloat { DSFont.bodyLarge.lineHeight }
    /// Figma `Name` 최대 너비 280 (태그 하나 자리를 남긴 값, 결정 2026-12-22).
    public static var nameMaxWidth: CGFloat { MealNameLines.maxWidth }
    /// 이름과 태그 사이 8.
    public static var tagGap: CGFloat { DSSpacing.s2 }
    /// 긋기 선 위 끝 = 줄 위에서 10 (Figma `Pencil Strike` y 148, 줄 y 138).
    public static var strikeTop: CGFloat { (height - HandDrawnStroke.strikeSize.height) / 2 - DSSpacing.s0_5 }

    let name: String
    let strikeSeed: Int?
    let onNameFrame: ((CGRect) -> Void)?
    let onLineFrame: ((MealRowLineFrame) -> Void)?
    let linePitch: CGFloat?
    let nameWidth: CGFloat
    let erasure: MealRowErasure?
    let style: DSTextStyle
    let ink: Color
    let tag: TagContent
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - strikeSeed: 다 만든 줄이면 선 모양 값(`strokeSeed`), 아니면 `nil`.
    ///   - onNameFrame: 이름 글자(여러 줄이면 모든 줄을 감싼 네모)가 화면(`.global`)에서 차지하는 자리 (연필 · 지우개 판정용).
    ///   - onLineFrame: 글자 줄마다 화면(`.global`)에서 차지하는 자리 (줄마다 따로 판정할 때).
    ///   - linePitch: 줄 위 끝 사이 간격. `nil`이면 줄 높이(28). 공책 화면은 공책 줄 간격 44.
    ///   - nameWidth: 이름이 줄바꿈되는 폭. 기본 280은 태그 하나 자리를 남긴 값이에요 (리스트 뷰의 태그 없는 요리는 행 끝까지).
    ///   - erasure: 지우개가 지나간 자리 — 이름 글자 · 긋기 선을 그 길만큼 지워 보여요 (태그는 그대로).
    ///   - style: 이름 글꼴. 줄 칸 높이는 글꼴과 상관없이 28이고, 글자는 그 가운데에 와요 (요일 미정 종이는 16/20).
    ///   - ink: 이름 글자 · 긋기 선 색 (어두운 요일 종이는 흰색).
    public init(_ name: String, strikeSeed: Int? = nil, linePitch: CGFloat? = nil,
                nameWidth: CGFloat = MealNameLines.maxWidth, onNameFrame: ((CGRect) -> Void)? = nil, onLineFrame: ((MealRowLineFrame) -> Void)? = nil,
                erasure: MealRowErasure? = nil, style: DSTextStyle = DSFont.bodyLarge, ink: Color = DSColor.Text.primary,
                @ViewBuilder tag: () -> TagContent) {
        self.name = name
        self.strikeSeed = strikeSeed
        self.linePitch = linePitch
        self.nameWidth = nameWidth
        self.onNameFrame = onNameFrame
        self.onLineFrame = onLineFrame
        self.erasure = erasure
        self.style = style
        self.ink = ink
        self.tag = tag()
    }

    public var body: some View {
        let lines = MealNameLines.lines(name, style: style, dynamicTypeSize: dynamicTypeSize, width: nameWidth)
        // 줄 칸은 글자 크기와 상관없이 Figma 줄 높이 28 그대로 (전처럼 — 공책 줄 간격 44를 지키려고, QA 2026-12-22 xLarge 밀림).
        // 큰 글자는 28 칸 가운데에서 위아래로 조금 넘쳐 그려져요.
        let lineHeight = Self.height
        let pitch = max(linePitch ?? lineHeight, lineHeight)
        let strikeErasure = erasure?.strikeOnly == true ? erasure : nil
        MealRowLayout(lineHeight: lineHeight, pitch: pitch, gap: Self.tagGap) {
            VStack(alignment: .leading, spacing: pitch - lineHeight) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    lineText(line)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                            onLineFrame?(MealRowLineFrame(index: index, count: lines.count, frame: $0))
                        }
                        .overlay(alignment: .topLeading) {
                            if let strikeSeed {
                                HandDrawnStroke(.strike(seed: strikeSeed), color: ink)
                                    .padding(.top, Self.strikeTop)
                                    .mask { MealRowEraseMask(erasure: strikeErasure, top: CGFloat(index) * pitch) }
                                    .transition(.opacity)
                            }
                        }
                }
            }
            .frame(minHeight: lineHeight, alignment: .topLeading)
            // 글자 · 긋기 선 층만 지워요 (`strikeOnly`면 위에서 선만). 자국이 없을 때도 같은 모양(꽉 찬 네모)이라 줄이 다시 만들어지지 않아요.
            .mask { MealRowEraseMask(erasure: strikeErasure == nil ? erasure : nil) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onNameFrame?($0) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityAddTraits(.isStaticText)
            // 마지막 줄 폭을 재는 보이지 않는 글자 (태그 자리 — 화면 글자와 같은 폭이에요).
            lineText(lines.last ?? "").hidden().accessibilityHidden(true)
            tag
        }
        .frame(maxWidth: .infinity, minHeight: lineHeight, alignment: .topLeading)
    }

    private func lineText(_ line: String) -> some View {
        Text(line)
            .dsFont(style)
            .foregroundStyle(ink)
            .lineLimit(1)
            .fixedSize()
            .frame(height: Self.height)
    }
}

/// 요리 이름 줄 나누기 — SwiftUI `Text`가 `MealRow.nameMaxWidth` 폭에서 줄을 바꾸는 자리와 같아요
/// (TextKit 기본 줄바꿈 규칙 `.standard` — 한글은 띄어쓰기 단위, 띄어쓰기 없이 길면 글자 단위. 테스트로 SwiftUI와 같은 그림인지 확인해요).
/// 줄마다 따로 그려서, 마지막 줄 끝 · 줄마다 긋기 선 폭을 정확히 알아요.
public enum MealNameLines {
    /// Figma `Name` 최대 너비 280 (결정 2026-12-22).
    public static let maxWidth: CGFloat = 280

    /// 이름 줄 하나의 글자 폭 (화면 글자와 같은 글꼴).
    public static func width(_ line: String, style: DSTextStyle = DSFont.bodyLarge,
                             dynamicTypeSize: DynamicTypeSize = .large) -> CGFloat {
        guard let font = font(style, for: dynamicTypeSize) else { return maxWidth }
        return (line as NSString).size(withAttributes: [.font: font, .kern: style.tracking]).width
    }

    /// 줄들 (줄 끝 띄어쓰기는 뺌). 빈 이름은 빈 줄 하나.
    public static func lines(_ name: String, style: DSTextStyle = DSFont.bodyLarge, dynamicTypeSize: DynamicTypeSize = .large,
                             width: CGFloat = maxWidth) -> [String] {
        guard !name.isEmpty, let font = font(style, for: dynamicTypeSize) else { return [name] }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineBreakStrategy = .standard
        let storage = NSTextStorage(string: name, attributes: [
            .font: font, .paragraphStyle: paragraph, .kern: style.tracking,
        ])
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        var lines: [String] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, _ in
            let chars = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let line = (name as NSString).substring(with: chars)
            lines.append(String(line.reversed().drop(while: \.isWhitespace).reversed()))
        }
        return lines.isEmpty ? [name] : lines
    }

    /// 이름 글꼴(기본 `Round/Body Large`)을 글자 크기 설정에 맞춰 키운 것 (`.custom(_:size:relativeTo:)`과 같은 비율).
    static func font(_ style: DSTextStyle = DSFont.bodyLarge, for dynamicTypeSize: DynamicTypeSize) -> UIFont? {
        guard let base = style.uiFont else { return nil }
        guard dynamicTypeSize != .large else { return base }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return UIFontMetrics(forTextStyle: style.relativeTo.uiTextStyle).scaledFont(for: base, compatibleWith: traits)
    }
}

/// `MealRow` 글자 줄 하나의 자리 (`onLineFrame`).
public struct MealRowLineFrame: Equatable, Sendable {
    /// 몇 번째 줄 (0부터).
    public let index: Int
    /// 이름 줄 수.
    public let count: Int
    /// 화면(`.global`) 자리 — 그 줄 글자 폭 × 줄 높이.
    public let frame: CGRect
}

/// `MealRow` 배치: 이름 묶음(줄들) · 마지막 줄 폭 재기(보이지 않음) · 태그.
/// 태그는 마지막 줄 끝 + 8, 그 줄 세로 가운데. 행 폭에 안 들어가면 다음 줄(한 `pitch` 아래) 맨 앞으로 내려가요 (행이 한 줄 늘어요).
struct MealRowLayout: Layout {
    let lineHeight: CGFloat
    var pitch: CGFloat? = nil
    let gap: CGFloat

    struct Placement: Equatable {
        var tag: CGPoint
        var size: CGSize
    }

    /// 순수 계산 (테스트용). `nameSize`: 이름 묶음, `lastLineWidth`: 마지막 줄 글자 폭, `tagSize`: 태그 (없으면 nil).
    static func place(width: CGFloat?, nameSize: CGSize, lastLineWidth: CGFloat, tagSize: CGSize?,
                      lineHeight: CGFloat, pitch: CGFloat? = nil, gap: CGFloat) -> Placement {
        let nameHeight = max(nameSize.height, lineHeight)
        guard let tagSize else {
            return Placement(tag: .zero, size: CGSize(width: width ?? nameSize.width, height: nameHeight))
        }
        let lastTop = nameHeight - lineHeight
        var x = lastLineWidth + gap
        var top = lastTop
        if let width, x + tagSize.width > width {
            x = 0
            top = lastTop + max(pitch ?? lineHeight, lineHeight)
        }
        let tag = CGPoint(x: x, y: top + (lineHeight - tagSize.height) / 2)
        let height = max(nameHeight, top + lineHeight)
        return Placement(tag: tag, size: CGSize(width: width ?? max(nameSize.width, x + tagSize.width), height: height))
    }

    private func placement(_ proposal: ProposedViewSize, _ subviews: Subviews) -> (Placement, CGSize) {
        let nameSize = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        let lastWidth = subviews.count > 1 ? subviews[1].sizeThatFits(.unspecified).width : nameSize.width
        let tagSize = subviews.count > 2 ? subviews[2].sizeThatFits(.unspecified) : nil
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return (Self.place(width: width, nameSize: nameSize, lastLineWidth: lastWidth, tagSize: tagSize,
                           lineHeight: lineHeight, pitch: pitch, gap: gap), nameSize)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        placement(proposal, subviews).0.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (placed, nameSize) = placement(ProposedViewSize(width: bounds.width, height: bounds.height), subviews)
        let origin = bounds.origin
        subviews.first?.place(at: origin, proposal: ProposedViewSize(nameSize))
        if subviews.count > 1 {
            let last = subviews[1]
            last.place(at: CGPoint(x: origin.x, y: origin.y + max(nameSize.height, lineHeight) - lineHeight),
                       proposal: .unspecified)
        }
        if subviews.count > 2 {
            subviews[2].place(at: CGPoint(x: origin.x + placed.tag.x, y: origin.y + placed.tag.y), proposal: .unspecified)
        }
    }
}

public extension MealRow where TagContent == EmptyView {
    /// 태그 없는 줄 (`Show tag` 끔).
    init(_ name: String, strikeSeed: Int? = nil, linePitch: CGFloat? = nil,
         nameWidth: CGFloat = MealNameLines.maxWidth, onNameFrame: ((CGRect) -> Void)? = nil,
         onLineFrame: ((MealRowLineFrame) -> Void)? = nil, erasure: MealRowErasure? = nil,
         style: DSTextStyle = DSFont.bodyLarge, ink: Color = DSColor.Text.primary) {
        self.init(name, strikeSeed: strikeSeed, linePitch: linePitch, nameWidth: nameWidth, onNameFrame: onNameFrame, onLineFrame: onLineFrame,
                  erasure: erasure, style: style, ink: ink) { EmptyView() }
    }
}

/// 지우개가 지나간 자리 (이름 글자 왼쪽 위 = 0 기준 좌표).
public struct MealRowErasure: Equatable, Sendable {
    /// 지나간 길들. 점 하나짜리 길은 동그라미로 지워요.
    public var strokes: [[CGPoint]]
    /// 지우는 폭.
    public var lineWidth: CGFloat
    /// 1 = 다 지움, 0 = 하나도 안 지움. 애니메이션으로 바꾸면 지운 자국이 서서히 되돌아와요.
    public var strength: Double
    /// 긋기 선만 지우고 이름 글자는 그대로 둬요 (다 만든 요리를 되돌릴 때).
    public var strikeOnly: Bool

    public init(strokes: [[CGPoint]], lineWidth: CGFloat, strength: Double = 1, strikeOnly: Bool = false) {
        self.strikeOnly = strikeOnly
        self.strokes = strokes
        self.lineWidth = lineWidth
        self.strength = strength
    }
}

/// 꽉 찬 네모 위에 지우개 길을 `.destinationOut`으로 그린 가림판. 알파만 쓰여 색이 필요 없어요 (`.foreground`).
struct MealRowEraseMask: View, Animatable {
    var erasure: MealRowErasure?
    /// 이 층의 위 끝 (이름 글자 위 끝 = 0 기준) — 여러 줄 이름의 둘째 줄부터 선.
    var top: CGFloat = 0

    /// 긋기 선이 기울어(±1°) 글자 틀 밖으로 살짝 나가도 잘리지 않게 가림판을 넓혀요.
    private static let outset: CGFloat = DSSpacing.s2

    nonisolated var animatableData: Double {
        get { erasure?.strength ?? 0 }
        set { erasure?.strength = newValue }
    }

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .foreground)
            guard let erasure, erasure.strength > 0, !erasure.strokes.isEmpty else { return }
            context.blendMode = .destinationOut
            context.opacity = erasure.strength
            let width = erasure.lineWidth
            // 길 · 동그라미를 한 층에 다 그린 뒤 한 번에 지워요 (겹친 곳이 되돌리는 동안 두 번 지워지지 않게).
            context.drawLayer { layer in
                layer.translateBy(x: Self.outset, y: Self.outset - top)
                for stroke in erasure.strokes where !stroke.isEmpty {
                    if stroke.count == 1 {
                        let p = stroke[0]
                        layer.fill(Path(ellipseIn: CGRect(x: p.x - width / 2, y: p.y - width / 2, width: width, height: width)),
                                   with: .foreground)
                    } else {
                        var line = Path()
                        line.addLines(stroke)
                        layer.stroke(line, with: .foreground,
                                     style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                    }
                }
            }
        }
        .padding(-Self.outset)
    }
}

#Preview("List Row / Meal") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        MealRow("치킨샌드위치", strikeSeed: 0) { Tag("월요일") } // Figma 657:22242
        MealRow("김치치즈밥")
        MealRow("고사리나물", strikeSeed: 3,
                erasure: MealRowErasure(strokes: [[CGPoint(x: 10, y: 6), CGPoint(x: 40, y: 22), CGPoint(x: 20, y: 8)]],
                                        lineWidth: 22))
        MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", strikeSeed: 2) { Tag("토요일") } // 줄바꿈 (Figma 1842:36356)
        MealRow("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", linePitch: NotebookPaper.Notebook.lineSpacing) {
            Tag("토요일") // 공책 화면: 둘째 줄도 다음 공책 줄(44)
        }
        MealRow("아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄바꿈 돼요") { Tag("일요일") }
    }
    .frame(width: 346)
    .padding()
}
