import SwiftUI

/// `Button/Text` `1045:1590` — Figma variant → `Kind` × `Size`.
/// - Tinted: 바탕 `Background.tinted` · 눌림 `tintedPressed` + 아래 테 `Shadow.tinted`, 글자 `Text.onTinted`.
/// - Filled: 바탕 `Background.filled` · 눌림 `filledPressed` + 아래 테 `Shadow.filled`, 글자 `Text.primary`.
/// - Plain: 바탕 없음 (눌림만 `Background.subtlePressed`), 글자 `Text.primary`.
/// 비활성: Tinted·Filled는 바탕 `Background.disabled` + 테 `Shadow.neutral`, 글자는 모두 `Text.onDisabled`.
///
/// 폭: Figma는 내용에 맞춰 줄고, 넓게 쓸 땐 인스턴스를 Fill로 바꿔요.
/// 지금 화면들이 Large를 꽉 채워 쓰므로 `fillsWidth` 기본값은 Large = 채움, Medium·Small = 내용 폭이에요.
public struct TextButtonStyle: ButtonStyle {
    public enum Kind: CaseIterable, Sendable { case tinted, filled, plain }

    public enum Size: CaseIterable, Sendable {
        case large, medium, small

        /// 높이 — Large `Size/11` 44 · Medium `Size/10` 40 · Small `Size/7` 28.
        public var height: CGFloat {
            switch self {
            case .large: DSSize.s11
            case .medium: DSSize.s10
            case .small: DSSize.s7
            }
        }

        /// 모서리 — Large·Medium `Radius/3` 12 · Small `Radius/2` 8.
        public var cornerRadius: CGFloat {
            switch self {
            case .large, .medium: DSRadius.s3
            case .small: DSRadius.s2
            }
        }

        /// 좌우 여백 — Large·Medium `Spacing/4` 16 · Small `Spacing/2` 8.
        public var horizontalPadding: CGFloat {
            switch self {
            case .large, .medium: DSSpacing.s4
            case .small: DSSpacing.s2
            }
        }

        /// 위아래 여백 — Large·Medium `Spacing/2` 8 · Small `Spacing/1` 4.
        public var verticalPadding: CGFloat {
            switch self {
            case .large, .medium: DSSpacing.s2
            case .small: DSSpacing.s1
            }
        }

        /// 아래 테(바닥 그림자) 두께 — Large·Medium 4 · Small 2.
        public var rimHeight: CGFloat {
            switch self {
            case .large, .medium: DSSpacing.s1
            case .small: DSSpacing.s0_5
            }
        }

        /// 글자 — Large `Round/Body Large` · Medium `Round/Body` · Small `Round/Label`.
        public var textStyle: DSTextStyle {
            switch self {
            case .large: DSFont.bodyLarge
            case .medium: DSFont.body
            case .small: DSFont.label
            }
        }
    }

    public let kind: Kind
    public let size: Size
    public let fillsWidth: Bool
    @Environment(\.isEnabled) private var isEnabled

    public init(_ kind: Kind, size: Size = .large, fillsWidth: Bool? = nil) {
        self.kind = kind
        self.size = size
        self.fillsWidth = fillsWidth ?? (size == .large)
    }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: size.cornerRadius)
        configuration.label
            .dsFont(size.textStyle)
            .foregroundStyle(Self.foreground(kind, isEnabled: isEnabled))
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: size.height)
            .background {
                if let rim = Self.rim(kind, isEnabled: isEnabled) {
                    shape.fill(rim).offset(y: pressed ? 0 : size.rimHeight)
                }
                if let fill = Self.background(kind, pressed: pressed, isEnabled: isEnabled) {
                    shape.fill(fill)
                }
            }
            // 테가 있는 버튼은 눌리면 테 쪽으로 2pt 내려가요 (Figma에는 움직임 표시가 없어 기존 동작 유지).
            .offset(y: Self.rim(kind, isEnabled: isEnabled) != nil && pressed ? DSSpacing.s0_5 : 0)
            .contentShape(Rectangle())
    }

    // MARK: 색 (테스트에서 확인)

    static func foreground(_ kind: Kind, isEnabled: Bool) -> Color {
        guard isEnabled else { return DSColor.Text.onDisabled }
        switch kind {
        case .tinted: return DSColor.Text.onTinted
        case .filled, .plain: return DSColor.Text.primary
        }
    }

    static func background(_ kind: Kind, pressed: Bool, isEnabled: Bool) -> Color? {
        switch kind {
        case .tinted:
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.tintedPressed : DSColor.Background.tinted
        case .filled:
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.filledPressed : DSColor.Background.filled
        case .plain:
            return isEnabled && pressed ? DSColor.Background.subtlePressed : nil
        }
    }

    /// 아래 테 색. Plain은 테가 없어요.
    static func rim(_ kind: Kind, isEnabled: Bool) -> Color? {
        switch kind {
        case .plain: return nil
        case .tinted: return isEnabled ? DSColor.Shadow.tinted : DSColor.Shadow.neutral
        case .filled: return isEnabled ? DSColor.Shadow.filled : DSColor.Shadow.neutral
        }
    }
}

#Preview("Text Button — 화면에서 쓰는 모양") {
    VStack(spacing: DSSpacing.s4) {
        Button {} label: { Label { Text("다 썼어요!") } icon: { DSIcon.energy.view(side: DSSize.s5) } }
            .buttonStyle(TextButtonStyle(.tinted))
        HStack(spacing: DSSpacing.s2) {
            Button("초기화") {}.buttonStyle(TextButtonStyle(.plain)).frame(width: 115)
            Button {} label: { Label { Text("추가하기") } icon: { DSIcon.arrowCurl.view(side: DSSize.s5) } }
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

#Preview("Text Button — Style × Size × State") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        ForEach(TextButtonStyle.Kind.allCases, id: \.self) { kind in
            ForEach(TextButtonStyle.Size.allCases, id: \.self) { size in
                HStack(spacing: DSSpacing.s6) {
                    Button("Label") {}.buttonStyle(TextButtonStyle(kind, size: size, fillsWidth: false))
                    Button("Label") {}.buttonStyle(TextButtonStyle(kind, size: size, fillsWidth: false))
                        .disabled(true)
                }
            }
        }
    }
    .padding()
}
