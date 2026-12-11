import SwiftUI

/// `Button/Icon` `1032:1331` — 둥근 아이콘 버튼. 터치 영역은 44pt(`Size/11`)예요.
/// - Subtle · Plain: 그리는 원 28pt(`Size/7`), 아이콘 20pt(`Size/5`) `Icon.secondary`.
///   Subtle 바탕 `Background.subtle`, Plain 바탕 없음, 눌림은 둘 다 `Background.subtlePressed`.
/// - Accent (`1032:1319` · 눌림 `1032:1323` · 비활성 `1032:1327`): 원 40pt(`Size/10`, 안쪽 8), 아이콘 24pt(`Size/6`) `Icon.inverse`,
///   바탕 `bg/accent` · 눌림 `bg/accent-pressed` · 비활성 `bg/disabled`. 식단표 `+` · 카드 고르기 체크.
public struct IconButton: View {
    public enum Style: CaseIterable, Sendable { case subtle, plain, accent }

    /// 그리는 원 지름 — Subtle · Plain 28 (`Size/7`).
    public static let diameter: CGFloat = DSSize.s7
    /// 아이콘 자리 — Subtle · Plain 20×20 (`Size/5`).
    public static let iconSize: CGFloat = DSSize.s5

    /// 스타일별 원 지름 — Accent 40 (`Size/10`).
    public static func diameter(_ style: Style) -> CGFloat { style == .accent ? DSSize.s10 : diameter }
    /// 스타일별 아이콘 크기 — Accent 24 (`Size/6`).
    public static func iconSize(_ style: Style) -> CGFloat { style == .accent ? DSSize.s6 : iconSize }
    let icon: DSIcon
    let label: String
    let style: Style
    let action: () -> Void

    /// - Parameters:
    ///   - icon: Figma 아이콘 그림. 선 아이콘은 `Icon.secondary`로 칠하고, 그림 아이콘은 원래 색 그대로예요.
    ///   - label: VoiceOver 이름.
    public init(_ icon: DSIcon, label: String, style: Style = .subtle, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // Figma `Icon` 프레임 20×20에 아이콘 그림을 그대로 그려요.
            icon.view(side: Self.iconSize(style))
                // 선 아이콘만 칠해져요 (그림은 원래 색)
                .foregroundStyle(style == .accent ? DSColor.Icon.inverse : DSColor.Icon.secondary)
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
        let drawn = configuration.label
            .frame(width: side, height: side)
            .background(Circle().fill(Self.background(style, pressed: configuration.isPressed, isEnabled: isEnabled)))
        if style == .accent {
            // Accent(40)는 자리를 그리는 원 크기 40으로만 차지하고, 누르는 영역만 사방 2씩 넓혀 44로 둬요.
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
        if style == .accent {
            guard isEnabled else { return DSColor.Background.disabled }
            return pressed ? DSColor.Background.accentPressed : DSColor.Background.accent
        }
        if pressed { return DSColor.Background.subtlePressed }
        return style == .subtle ? DSColor.Background.subtle : .clear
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
                    .foregroundStyle(style == .accent ? DSColor.Icon.inverse : DSColor.Icon.secondary)
                    .frame(width: IconButton.diameter(style), height: IconButton.diameter(style))
                    .background(Circle().fill(IconButtonStyle.background(style, pressed: pressed)))
            }
        }
    }
    .padding()
}
