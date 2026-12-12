import SwiftUI

/// `List Row/Meal` (Figma `1059:1888`) — 식단표 한 줄.
/// 요리 이름(`Round/Body Large` 18/28, `text/primary`) + 간격 8 + 태그 Slot(`Show tag`, 보통 `Tag` Neutral 요일).
/// 높이 28. 이름이 한 줄에 안 들어가면 끝을 …로 줄여요 (태그는 줄이지 않아요).
/// 다 만든 줄은 이름 위에 `HandDrawnStroke` Strike를 이름 글자 폭만큼 얹어요 (Figma `657:22242` `Pencil Strike`:
/// 이름 왼쪽 끝에서 시작, 줄 위에서 10 → 선 가운데가 줄 가운데보다 2 위).
public struct MealRow<TagContent: View>: View {
    /// Figma 줄 높이 28.
    public static var height: CGFloat { DSFont.bodyLarge.lineHeight }
    /// 긋기 선 위 끝 = 줄 위에서 10 (Figma `Pencil Strike` y 148, 줄 y 138).
    public static var strikeTop: CGFloat { (height - HandDrawnStroke.strikeSize.height) / 2 - DSSpacing.s0_5 }

    let name: String
    let strikeSeed: Int?
    let onNameFrame: ((CGRect) -> Void)?
    let erasure: MealRowErasure?
    let tag: TagContent

    /// - Parameters:
    ///   - strikeSeed: 다 만든 줄이면 선 모양 값(`strokeSeed`), 아니면 `nil`.
    ///   - onNameFrame: 이름 글자가 화면(`.global`)에서 차지하는 자리를 알려 줘요 (연필 · 지우개 판정용).
    ///   - erasure: 지우개가 지나간 자리 — 이름 글자 · 긋기 선을 그 길만큼 지워 보여요 (태그는 그대로).
    public init(_ name: String, strikeSeed: Int? = nil, onNameFrame: ((CGRect) -> Void)? = nil,
                erasure: MealRowErasure? = nil, @ViewBuilder tag: () -> TagContent) {
        self.name = name
        self.strikeSeed = strikeSeed
        self.onNameFrame = onNameFrame
        self.erasure = erasure
        self.tag = tag()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(name)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: Self.height)
                .overlay(alignment: .topLeading) {
                    if let strikeSeed {
                        HandDrawnStroke(.strike(seed: strikeSeed))
                            .padding(.top, Self.strikeTop)
                            .transition(.opacity)
                    }
                }
                // 글자 · 긋기 선 층만 지워요. 자국이 없을 때도 같은 모양(꽉 찬 네모)이라 줄이 다시 만들어지지 않아요.
                .mask { MealRowEraseMask(erasure: erasure) }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onNameFrame?($0) }
            tag
        }
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
    }
}

public extension MealRow where TagContent == EmptyView {
    /// 태그 없는 줄 (`Show tag` 끔).
    init(_ name: String, strikeSeed: Int? = nil, onNameFrame: ((CGRect) -> Void)? = nil,
         erasure: MealRowErasure? = nil) {
        self.init(name, strikeSeed: strikeSeed, onNameFrame: onNameFrame, erasure: erasure) { EmptyView() }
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

    public init(strokes: [[CGPoint]], lineWidth: CGFloat, strength: Double = 1) {
        self.strokes = strokes
        self.lineWidth = lineWidth
        self.strength = strength
    }
}

/// 꽉 찬 네모 위에 지우개 길을 `.destinationOut`으로 그린 가림판. 알파만 쓰여 색이 필요 없어요 (`.foreground`).
struct MealRowEraseMask: View, Animatable {
    var erasure: MealRowErasure?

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
                layer.translateBy(x: Self.outset, y: Self.outset)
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
        MealRow("아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄어요 끝") { Tag("일요일") }
    }
    .frame(width: 346)
    .padding()
}
