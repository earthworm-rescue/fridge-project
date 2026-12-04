import SwiftUI

/// `Button/Text` — Large 높이 44. Figma variant → `Kind`.
/// - Tinted: 분홍 바탕(`Background.tinted`) + 아래 그림자 테(`Shadow.tinted`), 글자 `Text.onTinted`.
/// - Plain: 바탕 없음, 글자 `Text.secondary`.
/// 비활성: Tinted는 `Background.disabled` + `Text.onDisabled`, Plain은 글자 `Text.disabled`.
public struct TextButtonStyle: ButtonStyle {
    public enum Kind { case tinted, plain }

    let kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    public init(_ kind: Kind) { self.kind = kind }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: DSSize.s11)
            .background {
                if kind == .tinted {
                    RoundedRectangle(cornerRadius: DSRadius.s4)
                        .fill(isEnabled ? DSColor.Shadow.tinted : DSColor.Background.disabled)
                        .offset(y: pressed ? 0 : DSSpacing.s1)
                    RoundedRectangle(cornerRadius: DSRadius.s4)
                        .fill(isEnabled ? (pressed ? DSColor.Background.tintedPressed : DSColor.Background.tinted)
                                        : DSColor.Background.disabled)
                }
            }
            .offset(y: kind == .tinted && pressed ? DSSpacing.s0_5 : 0)
            .contentShape(Rectangle())
    }

    private var foreground: Color {
        guard isEnabled else { return kind == .tinted ? DSColor.Text.onDisabled : DSColor.Text.disabled }
        return kind == .tinted ? DSColor.Text.onTinted : DSColor.Text.secondary
    }
}

#Preview("Text Button") {
    VStack(spacing: DSSpacing.s4) {
        Button {} label: { Label("다 썼어요!", systemImage: "bolt.fill") }
            .buttonStyle(TextButtonStyle(.tinted))
        HStack(spacing: DSSpacing.s2) {
            Button("초기화") {}.buttonStyle(TextButtonStyle(.plain)).frame(width: 115)
            Button {} label: { Label("추가하기", systemImage: "arrow.turn.down.right") }
                .buttonStyle(TextButtonStyle(.tinted))
        }
        HStack(spacing: DSSpacing.s2) {
            Button("초기화") {}.buttonStyle(TextButtonStyle(.plain)).frame(width: 115)
            Button("추가하기") {}.buttonStyle(TextButtonStyle(.tinted))
        }
        .disabled(true)
    }
    .padding()
}
