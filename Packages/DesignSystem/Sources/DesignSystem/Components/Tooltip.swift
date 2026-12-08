import SwiftUI

/// `Tooltip` (Figma `1041:1297`) — 어두운 말풍선 + 꼬리. 아이콘(24pt)은 선택.
/// 안쪽 여백 16, 모서리 16, 아이콘 · 글자 사이 4 (위로 맞춤), 글자 bodyLarge(줄 높이 28) `Text.inverseSubtle`,
/// 최대 너비 220 (글자 기준). 한 줄이면 말풍선 높이 60 (16 + 28 + 16, Figma).
/// 꼬리(16×8 틀, 끝이 둥근 모양은 아래 6.34)는 `arrowEdge` 쪽 가장자리에, `arrowPosition` 자리(왼쪽이면 왼쪽 끝에서 24)에 붙어요.
public struct Tooltip: View {
    public enum ArrowEdge: Sendable { case top, bottom }
    public enum ArrowPosition: Sendable { case leading, center, trailing }

    let message: String
    let icon: Image?
    let arrowEdge: ArrowEdge
    let arrowPosition: ArrowPosition

    /// 꼬리 크기 (Figma 16×8).
    public static let arrowSize = CGSize(width: DSSize.s4, height: DSSize.s2)
    /// 왼쪽 · 오른쪽 꼬리의 가장자리에서 떨어진 거리 (Figma x 24).
    public static let arrowInset: CGFloat = DSSpacing.s6
    static let maxTextWidth: CGFloat = 220

    public init(_ message: String, icon: Image? = nil,
                arrowEdge: ArrowEdge = .top, arrowPosition: ArrowPosition = .leading) {
        self.message = message
        self.icon = icon
        self.arrowEdge = arrowEdge
        self.arrowPosition = arrowPosition
    }

    /// 말풍선 안에서 꼬리 끝(뾰족한 점)의 x — 바깥에서 꼬리를 가리킬 곳에 맞출 때 써요.
    public static func arrowTipX(position: ArrowPosition, bubbleWidth: CGFloat) -> CGFloat {
        switch position {
        case .leading: arrowInset + arrowSize.width / 2
        case .center: bubbleWidth / 2
        case .trailing: bubbleWidth - arrowInset - arrowSize.width / 2
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            if arrowEdge == .top { arrow }
            bubble
            if arrowEdge == .bottom { arrow }
        }
        .compositingGroup()
        .shadow(color: DSColor.Primitive.black.opacity(0.08), radius: DSSpacing.s1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(message)
    }

    private var bubble: some View {
        HStack(alignment: .top, spacing: DSSpacing.s1) {
            if let icon {
                icon
                    .resizable()
                    .frame(width: DSSize.s6, height: DSSize.s6)
            }
            Text(message)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.inverseSubtle)
                .frame(maxWidth: Self.maxTextWidth, alignment: .leading)
                .fixedSize(horizontal: true, vertical: true)
                // Figma 줄 높이 28: `lineSpacing`은 줄 사이에만 들어가서, 위아래에 절반씩 더해 줄마다 28이 되게 해요.
                .padding(.vertical, DSFont.bodyLarge.lineSpacing / 2)
        }
        .padding(DSSpacing.s4)
        .background(RoundedRectangle(cornerRadius: DSRadius.s4).fill(DSColor.Background.inverse))
    }

    private var arrow: some View {
        GeometryReader { geo in
            TooltipArrow()
                .fill(DSColor.Background.inverse)
                .frame(width: Self.arrowSize.width, height: Self.arrowSize.height)
                .rotationEffect(arrowEdge == .bottom ? .degrees(180) : .zero)
                .offset(x: Self.arrowTipX(position: arrowPosition, bubbleWidth: geo.size.width)
                        - Self.arrowSize.width / 2)
        }
        .frame(height: Self.arrowSize.height)
    }
}

/// 위를 가리키는 꼬리 (Figma `Arrow Shape`: 16×8 틀의 아래 6.34에 끝이 둥근 삼각형
/// `M0 6.343 H16 L10.828 1.172 C9.266 -0.391 6.734 -0.391 5.172 1.172 Z`).
struct TooltipArrow: Shape {
    /// Figma 꼬리 모양 크기 (틀 16×8 안).
    static let shapeSize = CGSize(width: 16, height: 6.34315)

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / Self.shapeSize.width
        let sy = rect.width / Self.shapeSize.width
        let top = rect.maxY - Self.shapeSize.height * sy
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: top + y * sy) }
        var path = Path()
        path.move(to: p(0, 6.34315))
        path.addLine(to: p(16, 6.34315))
        path.addLine(to: p(10.8284, 1.17157))
        path.addCurve(to: p(5.17158, 1.17157), control1: p(9.26633, -0.390523), control2: p(6.73367, -0.390526))
        path.closeSubpath()
        return path
    }
}

#Preview("Tooltip") {
    // Figma `1041:1297`의 6가지 (꼬리 위/아래 × 왼쪽/가운데/오른쪽). 한 줄 말풍선 높이 60.
    VStack(spacing: DSSpacing.s6) {
        Tooltip("여기서 재료를 추가해요!", icon: Image(systemName: "hand.raised.fill"), arrowPosition: .trailing)
        Tooltip("툴팁 메시지를 입력하세요.", icon: Image(systemName: "hand.raised.fill"), arrowPosition: .center)
        Tooltip("툴팁 메시지를 입력하세요.", arrowPosition: .leading)
        Tooltip("툴팁 메시지를 입력하세요.", arrowEdge: .bottom, arrowPosition: .trailing)
        Tooltip("툴팁 메시지를 입력하세요.", arrowEdge: .bottom, arrowPosition: .center)
        Tooltip("두 줄이면 줄마다 28씩 높아져요.\n두 번째 줄", arrowEdge: .bottom, arrowPosition: .leading)
    }
    .padding()
}
