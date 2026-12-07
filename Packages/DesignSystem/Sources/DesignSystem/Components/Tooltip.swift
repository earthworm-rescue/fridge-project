import SwiftUI

/// `Tooltip` (Figma `1041:1297`) — 어두운 말풍선 + 꼬리. 아이콘(24pt)은 선택.
/// 안쪽 여백 16, 모서리 16, 아이콘 · 글자 사이 4, 글자 bodyLarge `Text.inverseSubtle`, 최대 너비 220 (글자 기준).
/// 꼬리(16×8)는 `arrowEdge` 쪽 가장자리에, `arrowPosition` 자리(왼쪽이면 왼쪽 끝에서 24)에 붙어요.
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
        HStack(spacing: DSSpacing.s1) {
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

/// 위를 가리키는 꼬리 (Figma `M16 8 L0 8 L8 0 Z`).
struct TooltipArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

#Preview("Tooltip") {
    VStack(spacing: DSSpacing.s6) {
        Tooltip("냉장고를 열게요!", icon: Image(systemName: "apple.logo"))
        Tooltip("냉동실을 열게요!", arrowPosition: .center)
        Tooltip("양념 선반을 볼게요!", arrowEdge: .bottom, arrowPosition: .trailing)
    }
    .padding()
}
