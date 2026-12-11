import SwiftUI

/// `Button/Icon` `1032:1331` — 둥근 아이콘 버튼. 그리는 원은 28pt(`Size/7`), 아이콘 자리 20pt(`Size/5`),
/// 터치 영역은 44pt(`Size/11`)예요.
/// - Subtle: 바탕 `Background.subtle`. Plain: 바탕 없음.
/// - 눌림: 두 스타일 모두 바탕 `Background.subtlePressed` (`IconButtonStyle`).
public struct IconButton: View {
    public enum Style: CaseIterable, Sendable { case subtle, plain }

    /// 그리는 원 지름 — Figma 28 (`Size/7`).
    public static let diameter: CGFloat = DSSize.s7
    /// 아이콘 자리 — Figma 20×20 (`Size/5`).
    public static let iconSize: CGFloat = DSSize.s5
    /// SF Symbol 글꼴 크기 — `Size/4` 16.
    public static let symbolSize: CGFloat = DSSize.s4

    let systemName: String
    let label: String
    let style: Style
    let action: () -> Void

    public init(systemName: String, label: String, style: Style = .subtle, action: @escaping () -> Void) {
        self.systemName = systemName
        self.label = label
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // Figma `Icon` 프레임 20×20 안에 SF Symbol을 16pt(`Size/4`) 글꼴로 그려요
            // (Figma 선 아이콘도 20 자리 안쪽에 여백을 두고 그려져 있어요).
            Image(systemName: systemName)
                .font(.system(size: Self.symbolSize, weight: .medium))
                .frame(width: Self.iconSize, height: Self.iconSize)
                .foregroundStyle(DSColor.Icon.secondary)
        }
        .buttonStyle(IconButtonStyle(style))
        .accessibilityLabel(label)
    }
}

/// `Button/Icon`의 눌림 모양. 눌리면 원 바탕이 `Background.subtlePressed`로 바뀌어요 (흐리게 하지 않아요).
public struct IconButtonStyle: ButtonStyle {
    let style: IconButton.Style

    public init(_ style: IconButton.Style = .subtle) { self.style = style }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: IconButton.diameter, height: IconButton.diameter)
            .background(Circle().fill(Self.background(style, pressed: configuration.isPressed)))
            .frame(width: DSSize.s11, height: DSSize.s11)
            .contentShape(Rectangle())
    }

    static func background(_ style: IconButton.Style, pressed: Bool) -> Color {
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
public struct IconPairLabel: View {
    let systemName: String

    public init(systemName: String) { self.systemName = systemName }

    public var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .medium))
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
        IconButton(systemName: "trash", label: "삭제") {}
        IconButton(systemName: "arrow.left", label: "뒤로", style: .plain) {}
        IconPair {
            Button {} label: { IconPairLabel(systemName: "plus") }.accessibilityLabel("재료 추가")
        } trailing: {
            Button {} label: { IconPairLabel(systemName: "xmark") }.accessibilityLabel("닫기")
        }
    }
    .padding()
}

#Preview("Icon Button — 눌림") {
    // 눌린 모양을 그대로 보여 주려고 스타일 바탕을 직접 그려요.
    HStack(spacing: DSSpacing.s4) {
        ForEach(IconButton.Style.allCases, id: \.self) { style in
            ForEach([false, true], id: \.self) { pressed in
                Image(systemName: "trash")
                    .font(.system(size: IconButton.symbolSize, weight: .medium))
                    .frame(width: IconButton.iconSize, height: IconButton.iconSize)
                    .foregroundStyle(DSColor.Icon.secondary)
                    .frame(width: IconButton.diameter, height: IconButton.diameter)
                    .background(Circle().fill(IconButtonStyle.background(style, pressed: pressed)))
            }
        }
    }
    .padding()
}
