import SwiftUI

/// `Toast` (Figma `814:1173`) — 화면 아래 짧은 알림 + 선택 동작.
/// 어두운 둥근 네모(`Background.inverse`, 테두리 1pt `Border.strong`, 모서리 16, 안쪽 여백 12)에
/// 아이콘 20 + 문구 18pt, 오른쪽에 분홍 알약 버튼(`Toast Action`, 높이 28).
/// 폭은 내용에 맞추고 최소 160 · 최대 362, 넘치면 문구가 줄바꿈돼요.
/// 동작은 0~2개 — 예: `보러가기`, `실행취소` (실행취소를 남길지는 기획이 정해요).
public struct Toast: View {
    /// 토스트 오른쪽 알약 버튼 하나.
    public struct Action {
        let title: String
        let handler: () -> Void

        public init(_ title: String, handler: @escaping () -> Void) {
            self.title = title
            self.handler = handler
        }
    }

    let message: String
    let icon: ItemIcon?
    let actions: [Action]

    /// 아이콘 자리: 앱 그림(`Icon/illust/*`, 예: `.image(Image("icon_trash"))`)은 원래 색 그대로, SF Symbol은 `.system`.
    public init(message: String, icon: ItemIcon?, actions: [Action]) {
        self.message = message
        self.icon = icon
        self.actions = actions
    }

    /// 동작 0~1개 (예: `실행취소` 또는 `보러가기`).
    public init(message: String, icon: ItemIcon?, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        var actions: [Action] = []
        if let actionTitle, let action { actions.append(Action(actionTitle, handler: action)) }
        self.init(message: message, icon: icon, actions: actions)
    }

    public init(message: String, systemImage: String? = nil, actions: [Action]) {
        self.init(message: message, icon: systemImage.map(ItemIcon.system), actions: actions)
    }

    /// 동작 0~1개 (예: `실행취소` 또는 `보러가기`).
    public init(message: String, systemImage: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.init(message: message, icon: systemImage.map(ItemIcon.system), actionTitle: actionTitle, action: action)
    }

    /// 흰 + 분홍 두 겹으로 그리는 심볼 (Figma `Icon/illust/check_circle`).
    static func isTwoLayer(_ systemImage: String) -> Bool { systemImage == "checkmark.circle.fill" }

    public var body: some View {
        HuggingWidth(min: 160, max: 362) {
        HStack(spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s1) {
                switch icon {
                case .system(let systemImage):
                    // (임시) 앱 그림이 없는 아이콘은 SF Symbol.
                    // `check_circle`은 흰 체크 + 분홍 원, 한 겹 심볼(basket)은 Figma 회색 그림처럼 `gray/300`.
                    Image(systemName: systemImage)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Self.isTwoLayer(systemImage) ? DSColor.Icon.inverse : DSColor.Primitive.gray300,
                                         DSColor.Background.accent)
                        .font(.system(size: 17, weight: .medium))
                        .frame(width: DSSize.s5, height: DSSize.s5)
                        .accessibilityHidden(true)
                case .image:
                    icon?.view(symbolSize: 17)
                case nil:
                    EmptyView()
                }
                HuggingWidth(max: 257) { // Figma 문구 최대 폭
                    Text(message)
                        .dsFont(DSFont.bodyLarge)
                        .foregroundStyle(DSColor.Text.inverse)
                        .fixedSize(horizontal: false, vertical: true)
                        // 한 줄일 때도 Body Large 줄 높이 28 → 토스트 높이 52 (Figma, 디자인 QA 2026-12-07)
                        .frame(minHeight: DSSize.s7)
                }
            }
            ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                Button(action.title, action: action.handler)
                    .buttonStyle(ToastActionStyle())
            }
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background {
            RoundedRectangle(cornerRadius: DSRadius.s4)
                .fill(DSColor.Background.inverse)
                .overlay {
                    RoundedRectangle(cornerRadius: DSRadius.s4)
                        .strokeBorder(DSColor.Border.strong, lineWidth: DSBorderWidth.s1)
                }
                // Figma drop shadow `shadow/ambient`: 검정 8% · x0 y8 · blur 14 → SwiftUI radius 7
                // TODO: DSShadow.toast (ds-audit-fixes 브랜치에서 토큰이 들어오면 바꿔요)
                .shadow(color: DSColor.Primitive.black.opacity(0.08), radius: 7, y: DSSpacing.s2)
        }
        .accessibilityElement(children: .contain)
    }
}

/// 내용 폭에 맞추되 `min`~`max` 안으로 (넘치면 안쪽이 줄바꿈). `frame(maxWidth:)`와 달리 늘어나지 않아요.
private struct HuggingWidth: Layout {
    var min: CGFloat = 0
    var max: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let available = Swift.min(proposal.width ?? max, max)
        // 한 줄로 필요한 폭 → 넘치면 available에서 줄바꿈
        let ideal = child.sizeThatFits(.unspecified).width
        let width = Swift.max(Swift.min(ideal, available), min)
        let size = child.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

/// `Toast Action` — `Button/Text` Tinted · Small: 분홍 바탕 + 아래 2pt 그림자 테, 글자 14pt `Text.onTinted`.
/// 그리는 높이 28, 누르는 영역 44.
private struct ToastActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .dsFont(DSFont.label)
            .foregroundStyle(DSColor.Text.onTinted)
            .lineLimit(1)
            .padding(.horizontal, DSSpacing.s2)
            .frame(height: DSSize.s7)
            .background {
                RoundedRectangle(cornerRadius: DSRadius.s2)
                    .fill(DSColor.Shadow.tinted)
                    .offset(y: pressed ? 0 : DSSpacing.s0_5)
                RoundedRectangle(cornerRadius: DSRadius.s2)
                    .fill(pressed ? DSColor.Background.tintedPressed : DSColor.Background.tinted)
            }
            .offset(y: pressed ? DSSpacing.s0_5 : 0)
            .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s7) / 2))
    }
}

#Preview("Toast") {
    VStack(spacing: DSSpacing.s4) {
        Toast(message: "재료를 삭제했어요.", systemImage: "trash.fill", actionTitle: "실행취소") {} // 앱은 `icon_trash` 그림 (Figma 745:61798)
        Toast(message: "장보기 목록에 추가했어요.", systemImage: "basket.fill", actionTitle: "보러가기") {}
        Toast(message: "장보기 목록에 추가했어요.", systemImage: "basket.fill",
              actions: [.init("보러가기") {}, .init("실행취소") {}])
        Toast(message: "이미 추가한 재료예요.", systemImage: "checkmark.circle.fill") // Figma 1116:27737
        Toast(message: "토스트 메시지가 아주 길면 최대 폭 362에서 줄바꿈돼요. 이렇게요.", actionTitle: "실행취소") {}
    }
    .padding()
}
