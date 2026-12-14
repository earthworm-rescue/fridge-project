import SwiftUI

/// `Button/Icon` `1032:1331` — 둥근 아이콘 버튼. 터치 영역은 44pt(`Size/11`)예요.
/// - Subtle · Plain: 그리는 원 28pt(`Size/7`), 아이콘 20pt(`Size/5`) `Icon.secondary`.
///   Subtle 바탕 `Background.subtle`, Plain 바탕 없음, 눌림은 둘 다 `Background.subtlePressed`.
/// - Accent (`1032:1319` · 눌림 `1032:1323` · 비활성 `1032:1327`): 원 40pt(`Size/10`, 안쪽 8), 아이콘 24pt(`Size/6`) `Icon.inverse`,
///   바탕 `bg/accent` · 눌림 `bg/accent-pressed` · 비활성 `bg/disabled`. 식단표 `+` · 카드 고르기 체크.
/// - Tinted (식단표 키보드 내리기 체크, 화면 `657:24954`의 `1583:25311`): 원 44pt(`Size/11`), 아이콘 20pt(`Size/5`),
///   색은 `Button/Text` Tinted(`TextButtonStyle(.tinted)`)와 같은 토큰 — 바탕 `Background.tinted` · 눌림 `tintedPressed`,
///   아이콘 `Icon.onTinted`, 아래 테 4 `Shadow.tinted` (Figma `Style=Tinted` `1588:22461` · 눌림 `1588:22488` · 비활성 `1588:22496`). 비활성은 바탕 `Background.disabled` · 테 `Shadow.neutral` · 아이콘 `Icon.onDisabled`.
///   Figma 안쪽 여백은 좌우 16 · 위아래 8이지만 크기를 44×44로 고정해 아이콘이 가운데(12, 12)에 와요 — 그 모양 그대로예요.
/// - Muted (Figma `Style=Muted` `1629:23463`, 사용자 결정 2026-12-12): Accent와 같은 크기 — 원 40pt(`Size/10`, 안쪽 8), 아이콘 24pt(`Size/6`),
///   바탕 `bg/muted`(gray/200), 아이콘 `icon/secondary`(gray/600). 누르는 영역 44. 카드 고르기 "선택한 메뉴 보기" 뒤로.
///   눌림 · 비활성은 Figma에 없어서 다른 스타일 규칙을 따라요: 눌림 = 바탕 한 단계 진하게(Subtle gray/100 → gray/200, Accent rose/300 → rose/400와 같이
///   gray/200 → `primitive/gray/300`, 이름 붙은 semantic 토큰이 없어 primitive), 비활성 = `bg/disabled` + 아이콘 `icon/on-disabled`.
/// - 비활성 아이콘: Accent · Tinted · Muted는 `icon/on-disabled`(gray/500, 사용자 결정 2026-12-12).
///   Subtle · Plain은 `primitive/gray/300`(#CECECE)을 투명도 없이(100%) 써요 — 옛 모양(gray/600 40%가 흰 바탕 #CBCBCB ·
///   gray/100 바탕 #C5C5C5)과 가장 가까운 primitive gray (사용자 결정 2026-12-12, Figma `1035:1463` · `1061:1809`).
///   Muted는 Figma에 Disabled 변형이 없어 지금처럼 `icon/on-disabled` 그대로예요.
public struct IconButton: View {
    public enum Style: CaseIterable, Sendable { case subtle, plain, accent, tinted, muted }

    /// 그리는 원 지름 — Subtle · Plain 28 (`Size/7`).
    public static let diameter: CGFloat = DSSize.s7
    /// 아이콘 자리 — Subtle · Plain 20×20 (`Size/5`).
    public static let iconSize: CGFloat = DSSize.s5

    /// 스타일별 원 지름 — Accent 40 (`Size/10`).
    public static func diameter(_ style: Style) -> CGFloat {
        switch style {
        case .accent, .muted: DSSize.s10
        case .tinted: DSSize.s11
        case .subtle, .plain: diameter
        }
    }
    /// Tinted 아래 테 두께 4 (`Button/Text` Large · Medium과 같음).
    public static let tintedRimHeight: CGFloat = DSSpacing.s1
    /// 스타일별 아이콘 크기 — Accent 24 (`Size/6`).
    public static func iconSize(_ style: Style) -> CGFloat { style == .accent || style == .muted ? DSSize.s6 : iconSize }
    let icon: DSIcon
    let mirrored: Bool
    let label: String
    @Environment(\.isEnabled) private var isEnabled
    let style: Style
    let action: () -> Void
    /// 담는 컴포넌트가 정한 아이콘 색 (켜져 있을 때만). 예: `ListHeader` 정렬 버튼은 Figma 값 `icon/primary`.
    @Environment(\.iconButtonIconColor) private var iconColorOverride

    /// - Parameters:
    ///   - icon: Figma 아이콘 그림. 선 아이콘은 `Icon.secondary`로 칠하고, 그림 아이콘은 원래 색 그대로예요.
    ///   - label: VoiceOver 이름.
    ///   - mirrored: 아이콘을 좌우로 뒤집어요. Figma에 왼쪽 그림이 따로 있으면 그 그림을 써요 (예: `arrow_curl_left` → `.arrowCurlLeft`).
    public init(_ icon: DSIcon, label: String, style: Style = .subtle, mirrored: Bool = false,
                action: @escaping () -> Void) {
        self.icon = icon
        self.mirrored = mirrored
        self.label = label
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // Figma `Icon` 프레임 20×20에 아이콘 그림을 그대로 그려요.
            icon.view(side: Self.iconSize(style))
                // 선 아이콘만 칠해져요 (그림은 원래 색)
                .foregroundStyle(IconButtonStyle.foreground(style, isEnabled: isEnabled, override: iconColorOverride))
                .scaleEffect(x: mirrored ? -1 : 1, y: 1)
        }
        .buttonStyle(IconButtonStyle(style))
        .accessibilityLabel(label)
    }
}

/// `Button/Icon`의 눌림 모양. 눌리면 원 바탕이 `Background.subtlePressed`로 바뀌어요 (흐리게 하지 않아요).
public struct IconButtonStyle: ButtonStyle {
    let style: IconButton.Style

    public init(_ style: IconButton.Style = .subtle) { self.style = style }

    @Environment(\.isEnabled) private var isEnabled

    @ViewBuilder
    public func makeBody(configuration: Configuration) -> some View {
        let side = IconButton.diameter(style)
        if style == .tinted {
            tintedBody(configuration, side: side)
        } else {
            plainBody(configuration, side: side)
        }
    }

    /// Tinted: 44 원 + 아래 테 4. 눌리면 테 쪽으로 2 내려가고 테가 숨어요 (`TextButtonStyle`과 같은 움직임).
    private func tintedBody(_ configuration: Configuration, side: CGFloat) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .frame(width: side, height: side)
            .background {
                Circle().fill(Self.rim(isEnabled: isEnabled)).offset(y: pressed ? 0 : IconButton.tintedRimHeight)
                Circle().fill(Self.background(.tinted, pressed: pressed, isEnabled: isEnabled))
            }
            .offset(y: pressed ? DSSpacing.s0_5 : 0)
            .contentShape(Rectangle())
    }

    @ViewBuilder
    private func plainBody(_ configuration: Configuration, side: CGFloat) -> some View {
        let drawn = configuration.label
            .frame(width: side, height: side)
            .background(Circle().fill(Self.background(style, pressed: configuration.isPressed, isEnabled: isEnabled)))
        if style == .accent || style == .muted {
            // Accent · Muted(40)는 자리를 그리는 원 크기 40으로만 차지하고, 누르는 영역만 사방 2씩 넓혀 44로 둬요.
            // (자리까지 44면 위 바에서 `+`가 Figma보다 2pt 안쪽 · 카운터와 사이 10이 돼요 — 식단표 QA D1.)
            drawn.contentShape(Rectangle().inset(by: -Self.accentHitOutset))
        } else {
            drawn
                .frame(width: DSSize.s11, height: DSSize.s11)
                .contentShape(Rectangle())
        }
    }

    /// Accent 버튼의 누르는 영역이 그리는 원(40) 밖으로 나가는 양 — 사방 2 → 44.
    public static let accentHitOutset: CGFloat = (DSSize.s11 - DSSize.s10) / 2

    static func background(_ style: IconButton.Style, pressed: Bool, isEnabled: Bool = true) -> Color {
        if style == .tinted {
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.tintedPressed : DSColor.Background.tinted
        }
        if style == .accent {
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.accentPressed : DSColor.Background.accent
        }
        if style == .muted {
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? mutedPressed : DSColor.Background.muted
        }
        if pressed { return DSColor.Background.subtlePressed }
        return style == .subtle ? DSColor.Background.subtle : .clear
    }

    /// Muted 눌림 바탕 — `bg/muted`(gray/200)보다 한 단계 진하게. Figma에 눌림 변형 · semantic 토큰이 없어 primitive (임시).
    public static let mutedPressed = DSColor.Primitive.gray300

    /// 아이콘 색. Tinted는 Figma `1588:22461` `icon/on-tinted` (= `Button/Text` Tinted 글자와 같은 red500).
    /// 비활성: Subtle · Plain은 `primitive/gray/300`(투명도 100%), Accent · Tinted · Muted는 `icon/on-disabled` (2026-12-12).
    static func foreground(_ style: IconButton.Style, isEnabled: Bool = true, override: Color?) -> Color {
        guard isEnabled, let override else { return foreground(style, isEnabled: isEnabled) }
        return override
    }

    static func foreground(_ style: IconButton.Style, isEnabled: Bool = true) -> Color {
        guard isEnabled else {
            return style == .subtle || style == .plain ? subtleDisabledIcon : DSColor.Icon.onDisabled
        }
        switch style {
        case .accent: return DSColor.Icon.inverse
        case .tinted: return DSColor.Icon.onTinted
        case .muted, .subtle, .plain: return DSColor.Icon.secondary
        }
    }

    /// Subtle · Plain 비활성 아이콘 색 — Figma가 primitive 변수에 바로 묶여 있어 primitive (semantic 토큰 없음, 사용자 결정 2026-12-12).
    public static let subtleDisabledIcon = DSColor.Primitive.gray300

    /// Tinted 아래 테 색 (`Button/Text` Tinted와 같음).
    static func rim(isEnabled: Bool = true) -> Color {
        isEnabled ? DSColor.Shadow.tinted : DSColor.Shadow.neutral
    }
}

/// `Button/Icon Pair` — 회색 알약 안에 아이콘 두 개와 세로 구분선 (73×28).
/// 칸 하나는 36×28로 그리지만, 터치 영역은 44×44로 넓혀요.
public struct IconPair<Leading: View, Trailing: View>: View {
    let leading: Leading
    let trailing: Trailing

    public init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: 0) {
            leading
            Rectangle().fill(DSColor.Primitive.gray300).frame(width: DSBorderWidth.s1, height: DSSize.s3)
            trailing
        }
        .frame(height: DSSize.s11)
        .background(Capsule().fill(DSColor.Background.subtle).frame(height: DSSize.s7))
    }
}

/// `IconPair` 안 아이콘 한 칸의 모양. `Button`이나 `Menu`의 라벨로 써요.
/// 아이콘 자리 20×20 (`Size/5`). 선 아이콘은 `Icon.secondary`, 그림 아이콘(예: `.move`)은 원래 색.
public struct IconPairLabel: View {
    let icon: DSIcon

    public init(_ icon: DSIcon) { self.icon = icon }

    public var body: some View {
        icon.view(side: DSSize.s5)
            .foregroundStyle(DSColor.Icon.secondary)
            .frame(width: DSSize.s9, height: DSSize.s11)
            .contentShape(Rectangle().inset(by: -DSSpacing.s1))
    }
}

/// 눌림 상태를 살짝 흐리게 보여주는 기본 스타일.
public struct PressDimStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

#Preview("Icon Button / Icon Pair") {
    HStack {
        IconButton(.trash, label: "삭제") {}
        IconButton(.back, label: "뒤로", style: .plain) {}
        IconButton(.plus, label: "요리 카드 고르기", style: .accent) {}
        IconButton(.plus, label: "요리 카드 고르기", style: .accent) {}.disabled(true)
        IconButton(.check, label: "키보드 내리기", style: .tinted) {}
        IconButton(.arrowCurlLeft, label: "뒤로", style: .muted) {}
        IconPair {
            Button {} label: { IconPairLabel(.plus) }.accessibilityLabel("재료 추가")
        } trailing: {
            Button {} label: { IconPairLabel(.close) }.accessibilityLabel("닫기")
        }
    }
    .padding()
}

#Preview("Icon Button — 눌림") {
    // 눌린 모양을 그대로 보여 주려고 스타일 바탕을 직접 그려요.
    HStack(spacing: DSSpacing.s4) {
        ForEach(IconButton.Style.allCases, id: \.self) { style in
            ForEach([false, true], id: \.self) { pressed in
                DSIcon.plus.view(side: IconButton.iconSize(style))
                    .foregroundStyle(IconButtonStyle.foreground(style))
                    .frame(width: IconButton.diameter(style), height: IconButton.diameter(style))
                    .background(Circle().fill(IconButtonStyle.background(style, pressed: pressed)))
            }
        }
    }
    .padding()
}

private struct IconButtonIconColorKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    /// `IconButton` 아이콘 색을 담는 컴포넌트가 바꿀 때 (비활성 색은 그대로). DS 안에서만 써요.
    var iconButtonIconColor: Color? {
        get { self[IconButtonIconColorKey.self] }
        set { self[IconButtonIconColorKey.self] = newValue }
    }
}
