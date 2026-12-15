import SwiftUI

/// `List Row/Group Header` (Figma `1130:16391`) — 접고 펴는 무리 머리 (칸 고르기 시트의 공간 줄: 냉장 · 냉동 · 실온 · 양념).
/// 높이 44(`Size/11`), 위아래 8 · 좌우 0, 사이 8. [아이콘 24(슬롯, Figma `Show icon`)] · 이름 `Round/Body Large` `text/primary`(남는 폭)
/// · [꺾쇠 — `Button/Icon` Plain 모양(안쪽 4 + 아이콘 20, `icon/secondary`), 접힘 `caret-down` · 펼침 `caret-up`(Figma `Show chevron`)].
/// 줄 전체가 누르는 자리예요 (44 높이). VoiceOver: 이름 + "펼쳐짐" / "접힘", 버튼.
public struct ListGroupHeader<Icon: View>: View {
    /// 줄 높이 44 (`Size/11`).
    public static var height: CGFloat { DSSize.s11 }
    /// 앞 아이콘 24 (`Size/6`).
    public static var iconSide: CGFloat { DSSize.s6 }

    let title: String
    let isExpanded: Bool
    let showsChevron: Bool
    let action: () -> Void
    let icon: Icon

    /// - Parameters:
    ///   - isExpanded: 펼침이면 `caret-up`, 접힘이면 `caret-down`.
    ///   - showsChevron: Figma `Show chevron`.
    ///   - icon: 앞 아이콘 (24×24 자리에 맞춰요). 없으면 `EmptyView` 판을 써요.
    public init(_ title: String, isExpanded: Bool, showsChevron: Bool = true, action: @escaping () -> Void,
                @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.isExpanded = isExpanded
        self.showsChevron = showsChevron
        self.action = action
        self.icon = icon()
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.s2) {
                if Icon.self != EmptyView.self {
                    icon.frame(width: Self.iconSide, height: Self.iconSide)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .dsFont(DSFont.bodyLarge)
                    .foregroundStyle(DSColor.Text.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if showsChevron {
                    // Figma `Chevron` = `Button/Icon` Plain (안쪽 4, 바탕 없음) + `Icon/stroke/caret-*` 20.
                    (isExpanded ? DSIcon.caretUp : DSIcon.caretDown).view(side: IconButton.iconSize)
                        .foregroundStyle(DSColor.Icon.secondary)
                        .padding(DSSpacing.s1)
                }
            }
            .padding(.vertical, DSSpacing.s2)
            .frame(height: Self.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isExpanded ? "펼쳐짐" : "접힘")
    }
}

extension ListGroupHeader where Icon == EmptyView {
    /// 앞 아이콘 없는 머리 (Figma `Show icon` 끔).
    public init(_ title: String, isExpanded: Bool, showsChevron: Bool = true, action: @escaping () -> Void) {
        self.init(title, isExpanded: isExpanded, showsChevron: showsChevron, action: action) { EmptyView() }
    }
}

#Preview("List Row/Group Header") {
    VStack(spacing: 0) {
        ListGroupHeader("냉장", isExpanded: false, action: {}) { DSIcon.energy.image }
        ListGroupHeader("냉동", isExpanded: true, action: {}) { DSIcon.energy.image }
        ListGroupHeader("아이콘 없음", isExpanded: false, action: {})
    }
    .padding(.horizontal, DSSpacing.s5)
}
