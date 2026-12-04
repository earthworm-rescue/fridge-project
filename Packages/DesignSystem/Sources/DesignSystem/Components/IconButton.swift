import SwiftUI

/// `Button/Icon` — 둥근 아이콘 버튼. 그려지는 크기는 작아도 터치 영역은 44pt예요.
public struct IconButton: View {
    public enum Style { case subtle, plain }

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
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DSColor.Icon.secondary)
                .frame(width: DSSize.s8, height: DSSize.s8)
                .background(Circle().fill(style == .subtle ? DSColor.Background.subtle : .clear))
                .frame(width: DSSize.s11, height: DSSize.s11)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        .accessibilityLabel(label)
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
        IconPair {
            Button {} label: { IconPairLabel(systemName: "plus") }.accessibilityLabel("재료 추가")
        } trailing: {
            Button {} label: { IconPairLabel(systemName: "xmark") }.accessibilityLabel("닫기")
        }
    }
    .padding()
}
