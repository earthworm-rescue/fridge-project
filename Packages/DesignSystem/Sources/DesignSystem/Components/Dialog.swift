import SwiftUI

/// `Dialog` — 가운데 뜨는 확인 창 (폭 320, 모서리 32, 흰 바탕).
/// 가운데 정렬 문구 · 주 버튼(`Button/Text` Tinted Large) · 보조 텍스트 버튼(Plain).
/// 뒤 어둡게(`Dim`)와 바깥 누르면 닫기는 `DialogOverlay`가 맡아요.
public struct Dialog: View {
    let message: String
    let primaryTitle: String
    let primarySystemImage: String?
    let secondaryTitle: String
    let onPrimary: () -> Void
    let onSecondary: () -> Void

    public init(message: String, primaryTitle: String, primarySystemImage: String? = nil,
                secondaryTitle: String, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void) {
        self.message = message
        self.primaryTitle = primaryTitle
        self.primarySystemImage = primarySystemImage
        self.secondaryTitle = secondaryTitle
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    public var body: some View {
        VStack(spacing: DSSpacing.s6) {
            Text(message)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(DSColor.Text.primary)
                .multilineTextAlignment(.center)
                .lineSpacing(DSSpacing.s2)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: DSSpacing.s2) {
                Button(action: onPrimary) {
                    HStack(spacing: DSSpacing.s1) {
                        Text(primaryTitle)
                        if let primarySystemImage { Image(systemName: primarySystemImage) }
                    }
                }
                .buttonStyle(TextButtonStyle(.tinted))
                Button(secondaryTitle, action: onSecondary)
                    .buttonStyle(TextButtonStyle(.plain))
            }
        }
        .padding(.top, DSSpacing.s8)
        .padding(.horizontal, DSSpacing.s6)
        .padding(.bottom, DSSpacing.s3)
        .frame(width: 320)
        .background(RoundedRectangle(cornerRadius: DSRadius.s8).fill(DSColor.Background.default))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// 화면 전체를 어둡게 덮고 가운데에 `Dialog`를 띄워요. 어두운 곳을 누르면 `onDismiss`.
/// Figma `Dim` 색은 토큰이 없어 `Background.inverseStrong` 40%로 그려요.
public struct DialogOverlay<Content: View>: View {
    let onDismiss: () -> Void
    let content: Content

    public init(onDismiss: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.onDismiss = onDismiss
        self.content = content()
    }

    public var body: some View {
        ZStack {
            DSColor.Background.inverseStrong.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
                .accessibilityLabel("닫기")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.escape, onDismiss)
            content
        }
    }
}

#Preview("Dialog") {
    DialogOverlay(onDismiss: {}) {
        Dialog(message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
               primaryTitle: "장보기 목록에 추가하고 삭제", primarySystemImage: "arrow.turn.down.right",
               secondaryTitle: "재료만 삭제할게요", onPrimary: {}, onSecondary: {})
    }
}
