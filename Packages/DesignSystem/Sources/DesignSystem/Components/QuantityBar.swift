import SwiftUI

/// `Quantity Bar`의 단계 (Figma variant `Low` / `Normal` / `Plenty`).
/// 저장값은 0–100 정수이고, 단계는 그 값에서 계산해요 (기능 명세 3-6, 결정 2026-12-07).
public enum QuantityLevel: Int, CaseIterable, Sendable {
    case low, normal, plenty

    /// 0–33 조금 · 34–66 보통 · 67–100 넉넉. 범위 밖 값은 0–100으로 자른 뒤 계산해요.
    public init(percent: Int) {
        switch QuantityLevel.clamp(percent) {
        case ...33: self = .low
        case ...66: self = .normal
        default: self = .plenty
        }
    }

    /// 0–100으로 자르기.
    public static func clamp(_ percent: Int) -> Int { min(max(percent, 0), 100) }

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
}

/// `Quantity Bar` — 0–100% 막대. 끌면 채움이 손가락을 따라 끊김 없이 움직이고(단계에 맞추지 않음),
/// 손을 뗄 때 한 번 `percent`를 바꿔요. 막대를 누르기만 해도 그 위치 값이 돼요.
/// 글자 · 색은 값에서 계산한 단계(`QuantityLevel(percent:)`)를 따라요.
public struct QuantityBar: View {
    @Binding var percent: Int
    /// 끄는 동안의 값 (아직 저장 전).
    @State private var dragPercent: Int?

    /// VoiceOver 조절 동작 한 번에 바뀌는 양 (기능 명세 3-6).
    public static let accessibilityStep = 10

    public init(percent: Binding<Int>) {
        self._percent = percent
    }

    /// 막대 위 x 위치 → 0–100 정수.
    static func percent(atX x: CGFloat, width: CGFloat) -> Int {
        guard width > 0 else { return 0 }
        return QuantityLevel.clamp(Int((x / width * 100).rounded()))
    }

    /// 값 → 채움 폭. 0에서도 손잡이가 보이게 최소 32pt.
    static func fillWidth(percent: Int, width: CGFloat) -> CGFloat {
        max(DSSize.s8, CGFloat(QuantityLevel.clamp(percent)) / 100 * width)
    }

    /// VoiceOver 위아래 쓸기: ±10, 0과 100에서 멈춰요.
    static func adjusted(_ percent: Int, increment: Bool) -> Int {
        QuantityLevel.clamp(percent + (increment ? accessibilityStep : -accessibilityStep))
    }

    public var body: some View {
        let shownPercent = dragPercent ?? QuantityLevel.clamp(percent)
        let level = QuantityLevel(percent: shownPercent)
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(DSColor.Background.subtle)
                HStack(spacing: DSSpacing.s1) {
                    Spacer(minLength: 0)
                    Text(level.label)
                        .dsFont(DSFont.label)
                        .foregroundStyle(DSColor.Text.inverse)
                        .lineLimit(1)
                        .fixedSize()
                    Circle()
                        .fill(DSColor.Background.default)
                        .frame(width: DSSize.s6, height: DSSize.s6)
                }
                .padding(.leading, DSSpacing.s2)
                .padding(.trailing, DSSpacing.s1)
                .frame(width: Self.fillWidth(percent: shownPercent, width: width), height: DSSize.s8)
                .background(Capsule().fill(level.fill))
                .clipShape(Capsule())
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { dragPercent = Self.percent(atX: $0.location.x, width: width) }
                    .onEnded {
                        let value = Self.percent(atX: $0.location.x, width: width)
                        dragPercent = nil
                        percent = value // 손을 뗄 때 한 번 저장
                    }
            )
        }
        .frame(height: DSSize.s8)
        .frame(minHeight: DSSize.s11)
        .sensoryFeedback(.selection, trigger: level) // 단계 경계를 넘을 때
        .accessibilityElement()
        .accessibilityLabel("양")
        .accessibilityValue("\(level.label), \(shownPercent)퍼센트")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: percent = Self.adjusted(percent, increment: true)
            case .decrement: percent = Self.adjusted(percent, increment: false)
            @unknown default: break
            }
        }
    }
}

#Preview("Quantity Bar") {
    @Previewable @State var percent = 50
    VStack(spacing: DSSpacing.s4) {
        QuantityBar(percent: .constant(10))
        QuantityBar(percent: $percent)
        QuantityBar(percent: .constant(90))
        Text("\(percent)%").dsFont(DSFont.label)
    }
    .frame(width: 322)
    .padding()
}
