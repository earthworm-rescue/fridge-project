import SwiftUI

/// `Toast` (Figma `814:1173`) — 화면 아래 짧은 알림 + 선택 동작.
/// 어두운 둥근 네모(`Background.inverse`, 테두리 1pt `Border.strong`, 모서리 16, 안쪽 여백 12)에
/// 아이콘 20 + 문구 18pt, 오른쪽에 분홍 알약 버튼(`Toast Action`, 높이 28).
/// 폭은 내용에 맞추고 최소 160 · 최대 362, 넘치면 문구가 줄바꿈돼요. 두 문장이면 `Toast.sentences`로 문장 끝에서 줄을 바꿔요.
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

    /// 아이콘 자리 20×20: 그림(`Icon/illust/*`, 예: `.icon(.trash)`, `.image(Image("tab_shopping_on"))`)은 원래 색 그대로.
    public init(message: String, icon: ItemIcon? = nil, actions: [Action]) {
        self.message = message
        self.icon = icon
        self.actions = actions
    }

    /// 동작 0~1개 (예: `실행취소` 또는 `보러가기`).
    public init(message: String, icon: ItemIcon? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        var actions: [Action] = []
        if let actionTitle, let action { actions.append(Action(actionTitle, handler: action)) }
        self.init(message: message, icon: icon, actions: actions)
    }

    public var body: some View {
        HuggingWidth(min: 160, max: 362) {
        HStack(spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s1) {
                icon?.view(symbolSize: 17)
                    .foregroundStyle(DSColor.Icon.inverse) // SF Symbol(미리보기용)만 칠해져요
                HuggingWidth(max: 257) { // Figma 문구 최대 폭
                    // `lineSpacing`은 줄 사이에만 들어가요 → 첫 줄 위 · 마지막 줄 아래 반 간격을 채워
                    // 줄마다 28이 되게 (두 줄 토스트 12 + 28×2 + 12 = 80, 디자인 QA 2026-12-13).
                    LineBoxHeight(style: DSFont.bodyLarge) {
                        Text(message)
                            .dsFont(DSFont.bodyLarge)
                            .foregroundStyle(DSColor.Text.inverse)
                            .fixedSize(horizontal: false, vertical: true)
                            // 줄 바꿈용 단어 이음표(U+2060)는 VoiceOver에 넘기지 않아요 (QA 2026-12-13).
                            .accessibilityLabel(Self.spokenText(message))
                    }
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

public extension Toast {
    /// 문장 사이 줄 바꿈 — 두 문장 토스트는 첫 문장 끝에서 줄을 바꿔요 (사용자 결정 2026-12-13 "문장 끝에서 바꾸기").
    nonisolated static let sentenceBreak = "\n"

    /// 여러 문장을 한 토스트 문구로 — 문장마다 한 줄 (`sentenceBreak`). 빈 문장은 빼요.
    /// 예: `sentences(["요리 3개를 담았어요.", "99개가 다 차서 2개는 못 옮겼어요."])` → 두 줄.
    /// VoiceOver(`spokenText`)는 줄 바꿈 대신 띄어쓰기로 이어 읽어요.
    nonisolated static func sentences(_ sentences: [String]) -> String {
        sentences.filter { !$0.isEmpty }.joined(separator: sentenceBreak)
    }

    /// VoiceOver가 읽을 토스트 문구 — 줄 바꿈을 막으려고 넣은 단어 이음표(U+2060, 앱 `CountText`)를 빼고,
    /// 문장 사이 줄 바꿈(`sentenceBreak`)은 띄어쓰기로 바꾼 글자 (한 문장씩 이어 읽게).
    /// 토스트 라벨과 알림(`announce`)이 같이 써요.
    nonisolated static func spokenText(_ message: String) -> String {
        message.replacingOccurrences(of: "\u{2060}", with: "")
            .replacingOccurrences(of: sentenceBreak, with: " ")
    }

    /// 토스트를 띄울 때 VoiceOver로 문구를 바로 읽어 줘요 (이음표를 뺀 글자로). 앱의 모든 토스트 알림이 이 길을 써요.
    @MainActor
    static func announce(_ message: String) {
        AccessibilityNotification.Announcement(spokenText(message)).post()
    }

    /// 토스트를 보여 주는 시간 — 앱의 모든 토스트가 이 값을 써요 (공간 시트 · 재료 추가 · 식단표).
    /// 글자만 있으면 3초, 버튼(`실행취소` · `보러가기`)이 있으면 6초, VoiceOver가 켜져 있으면 버튼 토스트 10초.
    /// 글자만 4초 → 3초: 사용자 실기기 "떠 있는 시간이 조금 긴 듯, 살짝 짧게" (2026-12-11, 임시 값 — `docs/decisions.md`).
    /// 버튼 토스트 6초는 그대로 (4초일 때 실행취소를 놓쳤어요, 2026-12-07 결정).
    static func displayDuration(hasAction: Bool, voiceOver: Bool) -> Duration {
        guard hasAction else { return .seconds(3) }
        return voiceOver ? .seconds(10) : .seconds(6)
    }
}

public extension Toast {
    /// 토스트 자리 규칙 (앱 전체, 사용자 결정 2026-12-12 "탭 바가 있을 경우 탭 바 영역으로부터 8pt, 탭 바 없을 경우 하단에서 40pt").
    /// 탭 바 영역 위로 띄우는 간격.
    static var tabBarGap: CGFloat { DSSpacing.s2 }
    /// Figma `Tab Bar` 틀(영역) 위 끝 ~ 보이는 유리 알약 위 끝 (식단표 `663:25902` · `736:37985`: 틀 위 끝 아래에서 92, 알약 위 끝 80).
    /// "탭 바 영역으로부터 8pt"는 틀 위 8 = 알약 위 12 + 8 → iPhone 17 아래에서 100 (Figma 토스트 y 722 · 높이 52).
    static var tabBarAreaInset: CGFloat { DSSpacing.s3 }
    /// 탭 바가 없을 때(시트 · 탭 바를 숨긴 화면) 화면 아래 끝에서 띄우는 간격.
    static var screenBottomGap: CGFloat { DSSpacing.s10 }

    /// 토스트 아래 끝 ~ 화면 아래 끝.
    /// - Parameter tabBarHeight: 화면 아래 끝 ~ 보이는 탭 바(유리 알약) 위 끝. 탭 바가 없으면 `nil`.
    static func bottomInset(tabBarHeight: CGFloat?) -> CGFloat {
        guard let tabBarHeight else { return screenBottomGap }
        return tabBarHeight + tabBarAreaInset + tabBarGap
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

/// 여러 줄 글자를 Figma 줄 높이 칸(`lineHeight` × 줄 수)에 맞춰요.
/// SwiftUI 글자 높이 = 줄 수 × 글꼴 줄 높이 + (줄 수 − 1) × `lineSpacing`이라 반 간격 둘(= `lineSpacing` 하나)이 모자라요.
/// 그만큼 더하고, 화면 픽셀 반올림(1pt 미만)은 줄 높이 배수로 맞춰요. 글자는 칸 가운데에 놓여요.
private struct LineBoxHeight: Layout {
    let style: DSTextStyle

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(proposal)
        let height = size.height + style.lineSpacing
        let snapped = (height / style.lineHeight).rounded() * style.lineHeight
        return CGSize(width: size.width, height: abs(height - snapped) < 1 ? snapped : height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: bounds.width, height: nil))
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
        Toast(message: "재료를 삭제했어요.", icon: .icon(.trash), actionTitle: "실행취소") {} // Figma 745:61798
        // 앱은 장보기 탭 그림 `tab_shopping_on`(앱 에셋)을 넣어요 — 패키지 미리보기에는 없어 SF Symbol로.
        Toast(message: "장보기 목록에 추가했어요.", icon: .system("basket.fill"), actionTitle: "보러가기") {}
        Toast(message: "장보기 목록에 추가했어요.", icon: .system("basket.fill"),
              actions: [.init("보러가기") {}, .init("실행취소") {}])
        Toast(message: "이미 추가한 재료예요.", icon: .icon(.checkCircle)) // Figma 1116:27737
        Toast(message: "토스트 메시지가 아주 길면 최대 폭 362에서 줄바꿈돼요. 이렇게요.", actionTitle: "실행취소") {}
        // 두 문장: 첫 문장 끝에서 줄 바꿈 (식단표 담았어요 + 99개 꽉 참)
        Toast(message: Toast.sentences(["요리 9개를 담았어요.", "99개가 다 차서 3개는 못 옮겼어요."]),
              icon: .icon(.checkCircle), actionTitle: "실행취소") {}
    }
    .padding()
}
