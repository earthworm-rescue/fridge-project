import SwiftUI

/// `Button/Text` `1045:1590` — Figma 속성 Type × Radius × Style × Size × State (2026-12-13 정돈) → `ButtonType` × `Radius` × `Kind` × `Size`.
/// - Type: Extrude(아래 테 4 · Small 2, 눌리면 내려앉음) / Flat(테 없음).
/// - Radius: Basic(크기마다 기본 모서리 — Large·Medium `Radius/3` 12 · Small `Radius/2` 8) / Full(알약, `Radius/full`).
/// - Tinted: 바탕 `Background.tinted` · 눌림 `tintedPressed` + 아래 테 `Shadow.tinted`, 글자 `Text.onTinted`.
/// - Filled: 바탕 `Background.filled` · 눌림 `filledPressed` + 아래 테 `Shadow.filled`, 글자 `Text.primary`.
/// - Plain: 바탕 없음 (눌림만 `Background.subtlePressed`), 글자 `Text.primary`.
/// - Outline: 바탕 없음, 안쪽 테 `Border.default` 1, 글자 `Text.primary` (Flat · Basic · Small `1929:49041`, 장보기 정리 시트 `칸 고르기`, 결정 2026-12-28).
///   눌림(`1929:49047`) · 비활성(`1929:49053`)은 Plain에 같은 테를 두른 모양이에요.
///   테 1은 좌우 여백 바깥에 자리를 차지해서 Plain보다 폭이 2 넓어요 (높이는 그대로).
/// - Info: 바탕 `Background.info`(primitive/cyan/300), 글자 `Text.onInfo`(primitive/cyan/800),
///   눌림 `Background.infoPressed`(`bg/info-pressed` = primitive/cyan/400) (결정 2026-12-14, 사용자 Figma `1707:33467` `State=Pressed`).
/// - Inverse: 바탕 `Background.inverse`(gray/900), 눌림 `Background.inversePressed`(`bg/inverse-pressed` = black — 누르면 더 진해짐, Figma `1707:33477`), 글자 `Text.inverse`
///   (결정 2026-12-14, 사용자 Figma `1707:33477`). 장보기 위 바 `정리・n` (`1696:32863`).
/// 비활성: 바탕 있는 Style(Tinted·Filled·Info·Inverse)은 바탕 `Background.disabled`, Extrude 테는 `Shadow.neutral`, 글자는 모두 `Text.onDisabled`.
///
/// Figma에 있는 조합 (기본값이 이걸 따라요 — 지금 화면들은 그대로예요):
/// Tinted·Filled = Extrude, Plain · Outline = Flat, 모두 Radius Basic, Info · Inverse = Flat · Full · Medium.
///
/// 폭: Figma는 내용에 맞춰 줄고, 넓게 쓸 땐 인스턴스를 Fill로 바꿔요.
/// 지금 화면들이 Large를 꽉 채워 쓰므로 `fillsWidth` 기본값은 Large = 채움, Medium·Small = 내용 폭이에요.
public struct TextButtonStyle: ButtonStyle {
    /// Figma `Style`.
    public enum Kind: CaseIterable, Sendable {
        case tinted, filled, plain, outline, info, inverse

        /// Figma에 있는 Type — Tinted·Filled Extrude, Plain·Outline·Info·Inverse Flat.
        public var defaultType: ButtonType {
            switch self {
            case .tinted, .filled: .extrude
            case .plain, .outline, .info, .inverse: .flat
            }
        }
    }

    /// Figma `Type` — 입체(아래 테) / 평면.
    public enum ButtonType: CaseIterable, Sendable { case extrude, flat }

    /// Figma `Radius` — Basic(크기마다 기본 모서리) / Full(알약).
    public enum Radius: CaseIterable, Sendable {
        case basic, full

        /// 모서리 크기 — Basic은 `Size.cornerRadius`(12 · 12 · 8), Full은 `Radius/full`.
        public func value(for size: Size) -> CGFloat {
            switch self {
            case .basic: size.cornerRadius
            case .full: DSRadius.full
            }
        }
    }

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

        /// Radius Basic의 모서리 — Large·Medium `Radius/3` 12 · Small `Radius/2` 8.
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
    public let type: ButtonType
    public let radius: Radius
    public let fillsWidth: Bool
    let appearsDisabled: Bool
    @Environment(\.isEnabled) private var isEnabled

    /// - Parameters:
    ///   - type: 없으면 Style 기본(`Kind.defaultType`).
    ///   - radius: 없으면 Info · Inverse는 Full, 나머지는 Basic.
    ///   - appearsDisabled: 꺼진 모습(State Disabled)이지만 누르면 동작하는 버튼 — 눌러서 왜 꺼졌는지 알려 줄 때.
    public init(_ kind: Kind, size: Size = .large, type: ButtonType? = nil, radius: Radius? = nil, fillsWidth: Bool? = nil,
                appearsDisabled: Bool = false) {
        self.kind = kind
        self.size = size
        self.type = type ?? kind.defaultType
        self.radius = radius ?? (kind == .info || kind == .inverse ? .full : .basic)
        self.fillsWidth = fillsWidth ?? (size == .large)
        self.appearsDisabled = appearsDisabled
    }

    /// 아래 테 색 — Extrude이고 Style에 테 색이 있을 때만.
    var rimColor: Color? { Self.rim(kind, type: type, isEnabled: looksEnabled) }

    private var looksEnabled: Bool { isEnabled && !appearsDisabled }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius.value(for: size))
        let rimColor = rimColor
        configuration.label
            .dsFont(size.textStyle)
            .foregroundStyle(Self.foreground(kind, isEnabled: looksEnabled))
            .padding(.horizontal, size.horizontalPadding + (Self.border(kind) == nil ? 0 : DSBorderWidth.s1))
            .padding(.vertical, size.verticalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: size.height)
            // 큰 글자에서 글자 칸 + 위아래 여백이 최소 높이보다 커지면 `minHeight` 틀이 세로로 늘었다 줄었다 해요
            // (제안 높이에 따라 44 ~ 47). 그러면 같은 화면이 잴 때와 놓을 때 높이가 달라 정보 바가 아래에서 뜨고
            // (QA 2026-12-13 버그 1), 좁은 창에서는 글자가 잘려요 ('장보기 목록에 추…'). 늘 내용 높이를 써요.
            .fixedSize(horizontal: false, vertical: true)
            .background {
                if let rim = rimColor {
                    shape.fill(rim).offset(y: pressed ? 0 : size.rimHeight)
                }
                if let fill = Self.background(kind, pressed: pressed, isEnabled: looksEnabled) {
                    shape.fill(fill)
                }
                if let border = Self.border(kind) {
                    shape.strokeBorder(border, lineWidth: DSBorderWidth.s1)
                }
            }
            // 테가 있는 버튼은 눌리면 테 쪽으로 2pt 내려가요 (Figma에는 움직임 표시가 없어 기존 동작 유지).
            .offset(y: rimColor != nil && pressed ? DSSpacing.s0_5 : 0)
            .contentShape(Rectangle())
    }

    // MARK: 색 (테스트에서 확인)

    static func foreground(_ kind: Kind, isEnabled: Bool) -> Color {
        guard isEnabled else { return DSColor.Text.onDisabled }
        switch kind {
        case .tinted: return DSColor.Text.onTinted
        case .filled, .plain, .outline: return DSColor.Text.primary
        case .info: return DSColor.Text.onInfo
        case .inverse: return DSColor.Text.inverse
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
        case .plain, .outline:
            return isEnabled && pressed ? DSColor.Background.subtlePressed : nil
        case .info:
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.infoPressed : DSColor.Background.info
        case .inverse:
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.inversePressed : DSColor.Background.inverse
        }
    }

    /// 둘레 테 색 — Outline만.
    static func border(_ kind: Kind) -> Color? { kind == .outline ? DSColor.Border.default : nil }

    /// 아래 테 색. Flat · Plain · Outline · Info는 테가 없어요 (Info Extrude는 Figma에 없어요).
    static func rim(_ kind: Kind, type: ButtonType? = nil, isEnabled: Bool) -> Color? {
        guard (type ?? kind.defaultType) == .extrude else { return nil }
        switch kind {
        case .plain, .outline, .info, .inverse: return nil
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

#Preview("Text Button — Figma에 있는 조합 (Type · Radius · Style × Size × State)") {
    ScrollView {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach([TextButtonStyle.Kind.tinted, .plain, .outline, .filled], id: \.self) { kind in
                ForEach(TextButtonStyle.Size.allCases, id: \.self) { size in
                    HStack(spacing: DSSpacing.s6) {
                        Button("Label") {}.buttonStyle(TextButtonStyle(kind, size: size, fillsWidth: false))
                        Button("Label") {}.buttonStyle(TextButtonStyle(kind, size: size, fillsWidth: false))
                            .disabled(true)
                    }
                }
            }
            // Info = Flat · full · Medium (Default · Disabled) — 식단표 추천 요리 담기 '담은 요리' 버튼 (아이콘 24, 간격 `Spacing/1` 4).
            HStack(spacing: DSSpacing.s6) {
                Button {} label: {
                    HStack(spacing: DSSpacing.s1) { DSIcon.memo.view(side: DSSize.s6); Text("담은요리・3") }
                }
                .buttonStyle(TextButtonStyle(.info, size: .medium))
                Button {} label: {
                    HStack(spacing: DSSpacing.s1) { DSIcon.memoMono.view(side: DSSize.s6); Text("담은요리") }
                }
                .buttonStyle(TextButtonStyle(.info, size: .medium))
                .disabled(true)
            }
            // Inverse = Flat · full · Medium — 장보기 위 바 `정리・n` (`1696:32863`). 0개면 Disabled(회색 `정리`).
            HStack(spacing: DSSpacing.s6) {
                Button {} label: { Text("정리・4") }
                    .buttonStyle(TextButtonStyle(.inverse, size: .medium))
                Button {} label: { Text("정리") }
                    .buttonStyle(TextButtonStyle(.inverse, size: .medium))
                    .disabled(true)
            }
        }
        .padding()
    }
}

#Preview("Text Button — Type × Radius 모두 (Figma에 없는 조합 포함)") {
    ScrollView {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            ForEach(TextButtonStyle.Kind.allCases, id: \.self) { kind in
                ForEach(TextButtonStyle.ButtonType.allCases, id: \.self) { type in
                    HStack(spacing: DSSpacing.s3) {
                        ForEach(TextButtonStyle.Radius.allCases, id: \.self) { radius in
                            Button("Label") {}
                                .buttonStyle(TextButtonStyle(kind, size: .medium, type: type, radius: radius))
                        }
                    }
                }
            }
        }
        .padding()
    }
}
