import SwiftUI

/// `Dialog` `1065:1928` — 가운데 뜨는 확인 창 (폭 320, 모서리 32, 흰 바탕, 그림자 `Shadow/Float`).
/// 여백 사방 24(`Spacing/6`) · 제목–버튼 16(`Spacing/4`) · 버튼 사이 8(`Spacing/2`).
/// 가운데 정렬 문구 · 주 버튼(`Button/Text` Tinted Large) · 보조 버튼(Plain Large, 글자 `Text.tertiary`).
/// 보조 버튼은 Figma `Show secondary`처럼 `secondaryTitle`을 주면 보여요.
/// 뒤 어둡게(`Dim`)와 바깥 누르면 닫기는 `DialogOverlay`가 맡아요.
public struct Dialog: View {
    /// Figma 고정 폭 320. Size 토큰에 320이 없어 (Figma도 변수 없이 고정 폭) 여기 한 곳에 둬요.
    public static let width: CGFloat = 320

    let message: String
    let primaryTitle: String
    let primarySystemImage: String?
    let secondaryTitle: String?
    let onPrimary: () -> Void
    let onSecondary: () -> Void

    public init(message: String, primaryTitle: String, primarySystemImage: String? = nil,
                secondaryTitle: String? = nil, onPrimary: @escaping () -> Void,
                onSecondary: @escaping () -> Void = {}) {
        self.message = message
        self.primaryTitle = primaryTitle
        self.primarySystemImage = primarySystemImage
        self.secondaryTitle = secondaryTitle
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
    }

    public var body: some View {
        VStack(spacing: DSSpacing.s4) {
            Text(message)
                .dsFont(DSFont.headline)
                .foregroundStyle(DSColor.Text.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: DSSpacing.s2) {
                Button(action: onPrimary) {
                    HStack(spacing: DSSpacing.s1) {
                        Text(primaryTitle)
                        if let primarySystemImage { Image(systemName: primarySystemImage) }
                    }
                }
                .buttonStyle(TextButtonStyle(.tinted))
                if let secondaryTitle {
                    // Figma Dialog 안 Secondary는 Plain 글자를 `text/tertiary`로 바꿔 둔 인스턴스예요.
                    Button(action: onSecondary) {
                        Text(secondaryTitle).foregroundStyle(DSColor.Text.tertiary)
                    }
                    .buttonStyle(TextButtonStyle(.plain))
                }
            }
        }
        .padding(DSSpacing.s6)
        .frame(width: Self.width)
        .background(
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(DSColor.Background.default)
                .dsShadow(DSShadow.float) // Figma 효과 스타일 `Shadow/Float` — 글자에 번지지 않게 바탕에만
        )
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// 화면 전체를 어둡게 덮고 가운데에 `Dialog`를 띄워요. 어두운 곳을 누르면 `onDismiss`.
/// 뒤 어둡게는 Figma `bg/dim` (검정 50%) = `DSColor.Background.dim`.
public struct DialogOverlay<Content: View>: View {
    let onDismiss: () -> Void
    let content: Content

    public init(onDismiss: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.onDismiss = onDismiss
        self.content = content()
    }

    public var body: some View {
        ZStack {
            DSColor.Background.dim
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

#Preview("Dialog — 보조 버튼 없음") {
    DialogOverlay(onDismiss: {}) {
        Dialog(message: "재료를 삭제했어요", primaryTitle: "확인", onPrimary: {})
    }
}
