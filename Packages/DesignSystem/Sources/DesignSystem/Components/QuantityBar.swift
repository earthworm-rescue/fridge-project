import SwiftUI

/// `Quantity Bar`의 단계 (Figma variant `Low` / `Normal` / `Plenty`).
public enum QuantityLevel: Int, CaseIterable, Sendable {
    case low, normal, plenty

    public var label: String {
        switch self {
        case .low: "조금"
        case .normal: "보통"
        case .plenty: "넉넉"
        }
    }

    /// 채움 색 (컴포넌트 값): 조금 = 빨강, 보통 = 노랑, 넉넉 = 초록.
    var fill: Color {
        switch self {
        case .low: DSColor.Background.danger
        case .normal: DSColor.Background.warning
        case .plenty: DSColor.Background.success
        }
    }

    /// 막대에서 채움 끝 위치 (Figma 322pt 막대 기준 약 80 / 170 / 265pt).
    var fraction: CGFloat {
        switch self {
        case .low: 0.25
        case .normal: 0.53
        case .plenty: 0.82
        }
    }

    static func nearest(to fraction: CGFloat) -> QuantityLevel {
        allCases.min { abs($0.fraction - fraction) < abs($1.fraction - fraction) } ?? .normal
    }
}

/// `Quantity Bar` — 끌거나 눌러서 3단계 중 가장 가까운 단계로 맞춰요 (임시 A).
/// 손을 떼는 순간 `level`이 바뀌어요.
public struct QuantityBar: View {
    @Binding var level: QuantityLevel
    @State private var dragFraction: CGFloat?

    public init(level: Binding<QuantityLevel>) {
        self._level = level
    }

    public var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let shown = dragFraction.map(QuantityLevel.nearest(to:)) ?? level
            let fillWidth = max(DSSize.s8, (dragFraction ?? shown.fraction) * width)
            ZStack(alignment: .leading) {
                Capsule().fill(DSColor.Background.subtle)
                HStack(spacing: DSSpacing.s2) {
                    Spacer(minLength: 0)
                    Text(shown.label)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DSColor.Text.inverse)
                        .lineLimit(1)
                    Circle()
                        .fill(DSColor.Background.default)
                        .frame(width: DSSize.s6, height: DSSize.s6)
                }
                .padding(.trailing, DSSpacing.s1)
                .frame(width: fillWidth, height: DSSize.s8)
                .background(Capsule().fill(shown.fill))
                .animation(.snappy(duration: 0.2), value: dragFraction == nil ? shown : nil)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { dragFraction = min(max($0.location.x / width, 0), 1) }
                    .onEnded {
                        let fraction = min(max($0.location.x / width, 0), 1)
                        dragFraction = nil
                        level = QuantityLevel.nearest(to: fraction)
                    }
            )
        }
        .frame(height: DSSize.s8)
        .frame(minHeight: DSSize.s11)
        .accessibilityElement()
        .accessibilityLabel("양")
        .accessibilityValue(level.label)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: level = QuantityLevel(rawValue: level.rawValue + 1) ?? level
            case .decrement: level = QuantityLevel(rawValue: level.rawValue - 1) ?? level
            @unknown default: break
            }
        }
    }
}

#Preview("Quantity Bar") {
    @Previewable @State var level = QuantityLevel.normal
    VStack(spacing: DSSpacing.s4) {
        QuantityBar(level: $level)
        QuantityBar(level: .constant(.plenty))
        QuantityBar(level: .constant(.low))
    }
    .frame(width: 322)
    .padding()
}
