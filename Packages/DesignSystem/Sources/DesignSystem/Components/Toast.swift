import SwiftUI

/// `Toast` — 짧은 알림 + 선택 동작(예: 실행취소).
public struct Toast: View {
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    public init(message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s3) {
            Text(message)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DSColor.Text.inverse)
            Spacer(minLength: 0)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DSColor.Text.accent)
                    .frame(minWidth: DSSize.s11, minHeight: DSSize.s11)
                    .contentShape(Rectangle())
            }
        }
        .padding(.leading, DSSpacing.s5)
        .padding(.trailing, DSSpacing.s3)
        .frame(minHeight: DSSize.s12)
        .background(Capsule().fill(DSColor.Background.inverse))
        .accessibilityElement(children: .contain)
    }
}

#Preview("Toast") {
    VStack {
        Toast(message: "삭제했어요", actionTitle: "실행취소") {}
        Toast(message: "다 썼어요")
    }
    .padding()
}
