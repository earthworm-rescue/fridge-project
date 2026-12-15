import SwiftUI

/// `Button Group` (Figma `1065:1809`) — 바텀시트 아래 버튼 묶음. 사이 8(`Spacing/2`), 위 맞춤.
/// - Secondary(선택, Figma `Show secondary`): `Button/Text` Plain Large, 폭 115.
/// - Primary: `Button/Text` Tinted Large(남은 폭), 글자 뒤 아이콘 20(선택, 보통 `Icon/stroke/arrow_curl`, 글자색).
///   꺼짐(`isPrimaryEnabled == false`)은 `Button/Text` Disabled — 바탕 `bg/disabled` · 아래 테 `shadow/neutral` · 글자 · 아이콘 `text/on-disabled`
///   (칸 고르기 처음 `1756:34279`).
public struct ButtonGroup: View {
    /// 버튼 하나.
    public struct Item {
        public var title: String
        public var icon: DSIcon?
        public var action: () -> Void

        public init(_ title: String, icon: DSIcon? = nil, action: @escaping () -> Void) {
            self.title = title
            self.icon = icon
            self.action = action
        }
    }

    /// Secondary 폭 115 — Figma도 변수 없는 고정 폭이에요.
    public static let secondaryWidth: CGFloat = 115

    let primary: Item
    let secondary: Item?
    let isPrimaryEnabled: Bool

    public init(primary: Item, secondary: Item? = nil, isPrimaryEnabled: Bool = true) {
        self.primary = primary
        self.secondary = secondary
        self.isPrimaryEnabled = isPrimaryEnabled
    }

    public var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.s2) {
            if let secondary {
                Button(secondary.title, action: secondary.action)
                    .buttonStyle(TextButtonStyle(.plain))
                    .frame(width: Self.secondaryWidth)
            }
            Button(action: primary.action) {
                HStack(spacing: DSSpacing.s1) {
                    Text(primary.title)
                    if let icon = primary.icon { icon.view(side: DSSize.s5) } // 선 아이콘은 버튼 글자색
                }
            }
            .buttonStyle(TextButtonStyle(.tinted))
            .disabled(!isPrimaryEnabled)
        }
    }
}

#Preview("Button Group") {
    VStack(spacing: DSSpacing.s6) {
        ButtonGroup(primary: .init("이 칸으로 정하기", icon: .arrowCurl) {})
        ButtonGroup(primary: .init("이 칸으로 정하기", icon: .arrowCurl) {}, isPrimaryEnabled: false)
        ButtonGroup(primary: .init("2개 추가하기", icon: .arrowCurl) {}, secondary: .init("초기화") {})
    }
    .padding(DSSpacing.s5)
}
