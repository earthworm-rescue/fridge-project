import SwiftUI

/// `Dialog` `1065:1928` — 가운데 뜨는 확인 창 (폭 320, 모서리 32, 흰 바탕, 그림자 `Shadow/Float`).
/// 여백 사방 24(`Spacing/6`) · 제목–버튼 16(`Spacing/4`) · 버튼 사이 8(`Spacing/2`).
/// 가운데 정렬 문구 · 주 버튼(`Button/Text` Tinted Large, 글자 뒤 아이콘 20 `primaryIcon`) · 보조 버튼(Plain Large, 글자 `Text.tertiary`).
/// 보조 버튼은 Figma `Show secondary`처럼 `secondaryTitle`을 주면 보여요.
/// 내용 자리는 Figma `Content` Slot(`1857:37403`) + `Show content`(기본 꺼짐): `content`를 주면 제목과 버튼 사이에
/// 폭을 채워(272) 넣고, 위아래 간격은 창 간격 16 그대로예요. 안 주면 예전 창과 같아요.
/// 그림 자리는 Figma `Image` Slot(`2028:39678`) + `Show image`(기본 꺼짐): `image`를 주면 제목 위에 폭을 채워(272) 가운데로 넣고,
/// 높이는 그림을 따르고 아래 간격은 창 간격 16 그대로예요 (가져오기 묻기 창 `1990:58305`는 요정 80×76). 안 주면 예전 창과 같아요.
/// 꾸밈 그림이라 VoiceOver는 읽지 않아요.
/// 뒤 어둡게(`Dim`)와 바깥 누르면 닫기는 `DialogOverlay`가 맡아요.
public struct Dialog<ImageSlot: View, Content: View>: View {
    /// Figma `Image` Slot — nil이면 `Show image` 꺼짐.
    let image: ImageSlot?
    let message: String
    let primaryTitle: String
    let primaryIcon: DSIcon?
    let secondaryTitle: String?
    let onPrimary: () -> Void
    let onSecondary: () -> Void
    /// Figma `Content` Slot — nil이면 `Show content` 꺼짐.
    let content: Content?

    /// 아래 `init`들이 함께 써요.
    init(image: ImageSlot?, message: String, primaryTitle: String, primaryIcon: DSIcon?,
         secondaryTitle: String?, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void,
         content: Content?) {
        self.image = image
        self.message = message
        self.primaryTitle = primaryTitle
        self.primaryIcon = primaryIcon
        self.secondaryTitle = secondaryTitle
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
        self.content = content
    }

    public var body: some View {
        VStack(spacing: DSSpacing.s4) {
            if let image {
                image
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
            Text(message)
                .dsFont(DSFont.headline)
                .foregroundStyle(DSColor.Text.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true) // 줄마다 32 (`dsFont` 줄 높이 칸)
            if let content {
                content.frame(maxWidth: .infinity)
            }
            VStack(spacing: DSSpacing.s2) {
                Button(action: onPrimary) {
                    HStack(spacing: DSSpacing.s1) {
                        Text(primaryTitle)
                        if let primaryIcon { primaryIcon.view(side: DSSize.s5) } // 선 아이콘은 버튼 글자색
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
        .frame(width: DialogMetrics.width)
        .background(
            DialogMetrics.cardShape
                .fill(DSColor.Background.default)
                .dsShadow(DSShadow.float) // Figma 효과 스타일 `Shadow/Float` — 글자에 번지지 않게 바탕에만
        )
        // 창 안(가장자리 포함)을 누르면 아무 일도 없어요 — 뒤 어두운 곳(닫기)까지 내려가지 않게 창 모양 전체가 누르기를 받아요.
        // 버튼은 자기 누르기가 먼저라 그대로예요 (QA 2026-12-22: 위 · 아래 가장자리 안쪽 9pt를 누르면 닫히던 것).
        .contentShape(DialogMetrics.cardShape)
        .onTapGesture {}
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// Figma 고정 폭 320. Size 토큰에 320이 없어 (Figma도 변수 없이 고정 폭) 여기 한 곳에 둬요.
enum DialogMetrics {
    static let width: CGFloat = 320
    /// 창 모양 (모서리 32) — 바탕 그리기와 누르기 받는 자리가 같은 모양을 써요.
    static let cardShape = RoundedRectangle(cornerRadius: DSRadius.s8)
}

public extension Dialog where ImageSlot == EmptyView, Content == EmptyView {
    /// Figma 고정 폭 320 (`Dialog.width`).
    static var width: CGFloat { DialogMetrics.width }

    /// 그림 · 내용 자리 없는 창 (`Show content` 꺼짐, Figma 기본).
    init(message: String, primaryTitle: String, primaryIcon: DSIcon? = nil,
         secondaryTitle: String? = nil, onPrimary: @escaping () -> Void,
         onSecondary: @escaping () -> Void = {}) {
        self.init(image: nil, message: message, primaryTitle: primaryTitle, primaryIcon: primaryIcon,
                  secondaryTitle: secondaryTitle, onPrimary: onPrimary, onSecondary: onSecondary, content: nil)
    }
}

public extension Dialog where ImageSlot == EmptyView {
    /// 내용 자리(`Show content` 켬)가 있는 창.
    init(message: String, primaryTitle: String, primaryIcon: DSIcon? = nil,
         secondaryTitle: String? = nil, onPrimary: @escaping () -> Void,
         onSecondary: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.init(image: nil, message: message, primaryTitle: primaryTitle, primaryIcon: primaryIcon,
                  secondaryTitle: secondaryTitle, onPrimary: onPrimary, onSecondary: onSecondary, content: content())
    }
}

public extension Dialog where Content == EmptyView {
    /// 제목 위 그림 자리(`Show image` 켬)가 있는 창.
    init(@ViewBuilder image: () -> ImageSlot, message: String, primaryTitle: String,
         primaryIcon: DSIcon? = nil, secondaryTitle: String? = nil, onPrimary: @escaping () -> Void,
         onSecondary: @escaping () -> Void = {}) {
        self.init(image: image(), message: message, primaryTitle: primaryTitle, primaryIcon: primaryIcon,
                  secondaryTitle: secondaryTitle, onPrimary: onPrimary, onSecondary: onSecondary, content: nil)
    }
}

/// 화면 전체를 어둡게 덮고 화면 전체(안전 영역 무시)의 가운데에 `Dialog`를 띄워요. 어두운 곳을 누르면 `onDismiss`
/// — 버튼 동작은 실행하지 않고 닫기만 해요 (결정 2026-12-22). 창 안을 누르면 닫히지 않아요.
/// VoiceOver 닫기 동작(escape)도 `onDismiss` — 어두운 곳과 창 둘 다에 붙어 있어요.
/// 뒤 어둡게는 Figma `bg/dim` (검정 50%) = `DSColor.Background.dim`.
/// 시트 안에서 띄우면 시트 위 띠까지 덮지 못해요 — 그땐 `dsDialog(item:onDismiss:content:)`를 써요.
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
                .onTapGesture(perform: onDismiss)
                .accessibilityLabel("닫기")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, onDismiss) // 누르기와 같은 닫기 (`onTapGesture`만으로는 접근성 누르기가 안 돼요)
                .accessibilityAction(.escape, onDismiss)
            content
                // VoiceOver 두 손가락 Z 문지르기: 초점이 창 안 버튼에 있을 때도 닫혀요. 창(`Dialog`)이 `isModal`이라
                // 초점이 어두운 곳으로 못 가서, 어두운 곳에만 붙이면 창 안에서는 받을 곳이 없어요.
                .accessibilityAction(.escape, onDismiss)
        }
        // Figma는 창을 화면 전체(상태 막대 포함) 가운데에 놓아요 — 어둡게도 창 자리도 안전 영역을 무시해요.
        .ignoresSafeArea()
    }
}

/// 페이드 시간 — 어둡게 · 창이 함께 나타나고 사라져요.
let dialogFadeDuration: Double = 0.2

public extension View {
    /// `item`이 생기면 화면 전체를 덮는 창(`DialogOverlay`)을 띄워요. 시트 안에서 써도 시트 위 띠 · 상태 막대까지 어두워져요.
    /// 투명한 전체 화면 덮개 위에 그려서, 시트처럼 올라오지 않고 페이드로 나타나고 사라져요.
    /// 어두운 곳을 누르면 `onDismiss` — 보통 `item`을 `nil`로 만들어요.
    func dsDialog<Item: Equatable, Content: View>(
        item: Binding<Item?>, onDismiss: @escaping () -> Void,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(DialogPresenter(item: item, onDismiss: onDismiss, dialog: content))
    }
}

struct DialogPresenter<Item: Equatable, DialogContent: View>: ViewModifier {
    @Binding var item: Item?
    let onDismiss: () -> Void
    let dialog: (Item) -> DialogContent

    /// 사라지는 페이드 동안에도 창 내용을 그대로 그리려고 마지막 값을 들고 있어요.
    @State private var shownItem: Item?
    @State private var coverPresented = false
    @State private var visible = false
    /// 띄운 화면이 받는 글자 크기 (앱 상한 xLarge가 걸린 값).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $coverPresented) {
                Group {
                    if let shownItem {
                        DialogOverlay(onDismiss: onDismiss) { dialog(shownItem) }
                    }
                }
                // 덮개는 새 화면이라 바깥 글자 크기 상한(`dynamicTypeSize(...xLarge)`)을 물려받지 않고 기기 설정(AX5까지)을 따라요.
                // 띄운 화면의 글자 크기를 그대로 넘겨 다른 화면과 같이 묶어요 (QA 2026-12-13 기존 문제).
                .environment(\.dynamicTypeSize, dynamicTypeSize)
                .opacity(visible ? 1 : 0)
                .presentationBackground(.clear)
                .onAppear { withAnimation(.easeOut(duration: dialogFadeDuration)) { visible = true } }
            }
            .onChange(of: item, initial: true) { _, new in
                if let new {
                    shownItem = new
                    if coverPresented { // 사라지는 중에 다시 띄웠어요
                        withAnimation(.easeOut(duration: dialogFadeDuration)) { visible = true }
                    } else {
                        withoutAnimation { coverPresented = true }
                    }
                } else if coverPresented {
                    withAnimation(.easeIn(duration: dialogFadeDuration)) {
                        visible = false
                    } completion: {
                        guard item == nil else { return } // 페이드 중 다시 띄웠으면 그대로 둬요
                        withoutAnimation { coverPresented = false }
                        shownItem = nil
                    }
                }
            }
    }

    private func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }
}

#Preview("Dialog") {
    DialogOverlay(onDismiss: {}) {
        Dialog(message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
               primaryTitle: "장보기 목록에 추가하고 삭제", primaryIcon: .arrowCurl,
               secondaryTitle: "재료만 삭제할게요", onPrimary: {}, onSecondary: {})
    }
}

#Preview("Dialog — 내용 자리 (Show content)") {
    DialogOverlay(onDismiss: {}) {
        Dialog(message: "Title", primaryTitle: "Label", primaryIcon: .arrowCurl, secondaryTitle: "Label",
               onPrimary: {}) {
            RoundedRectangle(cornerRadius: DSRadius.s3).fill(DSColor.Background.subtle).frame(height: 100)
        }
    }
}

#Preview("Dialog — 그림 자리 (Show image)") {
    DialogOverlay(onDismiss: {}) {
        Dialog(image: {
            RoundedRectangle(cornerRadius: DSRadius.s3).fill(DSColor.Background.subtle).frame(width: 80, height: 76)
        }, message: "Title\nTitle", primaryTitle: "Label", primaryIcon: .arrowCurl, secondaryTitle: "Label", onPrimary: {})
    }
}

#Preview("Dialog — 보조 버튼 없음") {
    DialogOverlay(onDismiss: {}) {
        Dialog(message: "재료를 삭제했어요", primaryTitle: "확인", onPrimary: {})
    }
}
