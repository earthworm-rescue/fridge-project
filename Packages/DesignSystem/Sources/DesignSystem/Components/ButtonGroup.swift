import SwiftUI

/// `Button Group` (Figma `1065:1809`) — 바텀시트 아래 버튼 묶음. 사이 8(`Spacing/2`), 위 맞춤.
/// - Secondary(선택, Figma `Show secondary`): `Button/Text` Plain Large, 폭 115. 큰 글자에서 한 줄에 안 들어갈 때만 글자만큼 넓어지고, Primary가 그만큼 좁아져요 (결정 2026-12-28).
/// - Primary: `Button/Text` Tinted Large(남은 폭), 글자 뒤 아이콘 20(선택, 보통 `Icon/stroke/arrow_curl`, 글자색).
///   꺼짐(`isPrimaryEnabled == false`)은 `Button/Text` Disabled — 바탕 `bg/disabled` · 아래 테 `shadow/neutral` · 글자 · 아이콘 `text/on-disabled`
///   (칸 고르기 처음 `1756:34279`).
/// - `secondaryBlockedReason`을 주면 Secondary가 꺼진 모습(글자 `text/on-disabled`)이 되지만 누르면 `action`은 불려요 —
///   화면이 까닭을 `Tooltip`으로 알려 줘요 (장보기 정리 시트 `1918:47503`). VoiceOver는 꺼진 버튼으로 읽고 까닭을 값으로 읽어요.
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

    /// Secondary 기본 폭 115 — Figma도 변수 없는 고정 폭이에요. 글자가 한 줄에 안 들어가면 더 넓어져요.
    public static let secondaryWidth: CGFloat = 115

    let primary: Item
    let secondary: Item?
    let isPrimaryEnabled: Bool
    let secondaryBlockedReason: String?
    let onSecondaryFrame: ((CGRect) -> Void)?

    /// - Parameter onSecondaryFrame: Secondary가 실제로 놓인 자리(화면 기준). 폭이 글자에 따라 달라져서, 자리가 필요한 화면이 받아요.
    public init(primary: Item, secondary: Item? = nil, isPrimaryEnabled: Bool = true,
                secondaryBlockedReason: String? = nil, onSecondaryFrame: ((CGRect) -> Void)? = nil) {
        self.primary = primary
        self.secondary = secondary
        self.isPrimaryEnabled = isPrimaryEnabled
        self.secondaryBlockedReason = secondaryBlockedReason
        self.onSecondaryFrame = onSecondaryFrame
    }

    public var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.s2) {
            if let secondary {
                SecondaryWidthLayout(minWidth: Self.secondaryWidth) { secondaryButton(secondary) }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onSecondaryFrame?($0) }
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

    @ViewBuilder
    private func secondaryButton(_ item: Item) -> some View {
        if let secondaryBlockedReason {
            Button(item.title, action: item.action)
                .buttonStyle(TextButtonStyle(.plain, appearsDisabled: true))
                .accessibilityHidden(true)
                .overlay { BlockedButtonElement(label: item.title, reason: secondaryBlockedReason, action: item.action) }
        } else {
            Button(item.title, action: item.action)
                .buttonStyle(TextButtonStyle(.plain))
        }
    }
}

/// 폭 = `minWidth`와 한 줄 글자 폭(좌우 여백 포함) 중 큰 쪽. 버튼이 그 폭을 꽉 채워요.
private struct SecondaryWidthLayout: Layout {
    let minWidth: CGFloat

    private func width(_ subviews: Subviews) -> CGFloat {
        max(minWidth, subviews.first?.sizeThatFits(.unspecified).width ?? 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(subviews)
        return CGSize(width: width,
                      height: subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: proposal.height)).height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// VoiceOver가 읽는 꺼진 버튼: "모두 정리하기, 칸을 먼저 골라 주세요, 흐리게 표시됨, 버튼". 두 번 탭하면 `action`은 불려요.
/// SwiftUI `.disabled`는 두 번 탭까지 막아서 UIKit 요소로 만들어요. 손 누르기는 밑의 버튼이 받아요.
private struct BlockedButtonElement: UIViewRepresentable {
    let label: String
    let reason: String
    let action: () -> Void

    func makeUIView(context: Context) -> ElementView {
        let view = ElementView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = true
        view.accessibilityTraits = [.button, .notEnabled]
        return view
    }

    func updateUIView(_ view: ElementView, context: Context) {
        view.accessibilityLabel = label
        view.accessibilityValue = reason
        view.action = action
    }

    final class ElementView: UIView {
        var action: () -> Void = {}

        override func accessibilityActivate() -> Bool {
            action()
            return true
        }
    }
}

#Preview("Button Group") {
    VStack(spacing: DSSpacing.s6) {
        ButtonGroup(primary: .init("이 칸으로 정하기", icon: .arrowCurl) {})
        ButtonGroup(primary: .init("이 칸으로 정하기", icon: .arrowCurl) {}, isPrimaryEnabled: false)
        ButtonGroup(primary: .init("2개 추가하기", icon: .arrowCurl) {}, secondary: .init("초기화") {})
        ButtonGroup(primary: .init("재료 정리하기", icon: .arrowCurl) {}, secondary: .init("모두 정리하기") {},
                    isPrimaryEnabled: false, secondaryBlockedReason: "칸을 먼저 골라 주세요")
    }
    .padding(DSSpacing.s5)
}
