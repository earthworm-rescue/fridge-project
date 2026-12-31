import SwiftUI

/// `Guide Card` 모드 (Figma `1481:21768` `Mode=Day` `1481:21581` · `Mode=Night` `1481:21583`).
public enum GuideCardMode: Sendable, CaseIterable {
    /// 흰 카드 + 옅은 그림자, 검은 글자.
    case day
    /// 밤 장면 전용: `gray/800` 카드, 흰 글자 (대비 9.1:1).
    case night

    public var background: Color {
        switch self {
        case .day: DSColor.Background.default
        case .night: DSColor.Background.inverseMuted
        }
    }

    public var textColor: Color {
        switch self {
        case .day: DSColor.Text.primary
        case .night: DSColor.Text.inverse
        }
    }
}

/// `Guide Card` — 탭 바와 떨어져 떠 있는 가로 안내 카드 (Figma `1481:21768`, 기능 명세 kitchen-main 3-4).
///
/// 왼쪽 그림 자리(사과요정 80×76) + 12 + 가운데 `Content`(남은 폭, 왼쪽 정렬) [+ 12 + 오른쪽 닫기]. 안쪽 여백 위 · 아래 12, 좌 · 우 20,
/// 세로 가운데. 높이는 `minHeight`(100) — 문구 두 줄까지는 그대로이고, 세 줄 이상(큰 글자)이거나 버튼을 켜면 커져요.
/// 모서리 32. 앱은 Figma의 배경 흐림 · Glass 대신 흰 배경 + 옅은 그림자 (임시).
///
/// 문구 자리에는 `.dsFont(DSFont.bodyLarge)`와 `mode.textColor`가 기본으로 걸려요.
///
/// 2026-12-11 넓힘 (Figma 새 속성, 기본은 모두 꺼짐 — 기존 카드는 그대로):
/// - `Show button` + `Button`: 버튼 Slot (`action`). 자리는 `actionPlacement` — `.below`: 문구 아래 8 (컴포넌트 기본),
///   `.trailing`: 문구 오른쪽 12에 한 줄로 (식단표 새 주 화면 `1573:22976`의 카드 `1574:24265`, 사용자가 고친 모양). 기본 모양은 `Button/Text` Tinted Small
///   (`TextButtonStyle(.tinted, size: .small)`) — Slot에 넣는 쪽이 스타일을 붙여요.
/// - `Show close`: 오른쪽 끝 × 닫기 (`Button/Icon` Plain 28 + `Icon/stroke/close` 20, `IconButton(.close, style: .plain)`).
///   `onClose`가 있으면 보여요. 그리는 원은 28이지만 터치는 44 — 넓힌 만큼 바깥으로 내어 Figma 자리에 원이 오게 해요.
///
/// 2026-12-12: 그림 ~ 문구 간격 8 (`DSSpacing.s2`) — 사용자 결정 "모두 8로 통일" (예전 12). Figma 컴포넌트 설명 · 부엌 시안은 아직 12 — 사용자 확인 중.
///
/// 2026-12-31: 카드마다 `leadingSpacing`(그림 ~ 문구)과 `shadow`를 바꿀 수 있어요. 안 주면 위 모양 그대로예요.
/// 식단표 가져오기 카드만 12 + `Shadow/Float`를 써요 (Figma `1985:56222` · `2005:48223`).
public struct GuideCard<Leading: View, Message: View, Action: View>: View {
    /// 버튼 자리.
    public enum ActionPlacement: Sendable { case below, trailing }

    /// Figma 카드 높이. 두 줄 문구까지 이 높이예요 (버튼을 켜지 않았을 때).
    public static var minHeight: CGFloat { 100 }

    let mode: GuideCardMode
    let leading: Leading
    let message: Message
    let action: Action
    let actionPlacement: ActionPlacement
    let closeLabel: String
    let onClose: (() -> Void)?
    let gap: CGFloat
    /// nil이면 모드의 기본 그림자.
    let shadow: DSShadowStyle?

    /// 그림 ~ 문구 간격 기본값.
    public static var leadingSpacing: CGFloat { DSSpacing.s2 }

    /// - Parameters:
    ///   - leadingSpacing: 그림 ~ 문구 간격 (기본 8).
    ///   - shadow: 그림자 토큰. nil이면 모드의 기본 그림자.
    ///   - action: 문구 아래 버튼 (`Show button`).
    ///   - closeLabel: 닫기 버튼 VoiceOver 이름.
    ///   - onClose: 있으면 오른쪽에 닫기 ×를 보여요 (`Show close`).
    public init(mode: GuideCardMode = .day,
                actionPlacement: ActionPlacement = .below,
                closeLabel: String = "닫기",
                onClose: (() -> Void)? = nil,
                leadingSpacing: CGFloat = Self.leadingSpacing,
                shadow: DSShadowStyle? = nil,
                @ViewBuilder leading: () -> Leading,
                @ViewBuilder message: () -> Message,
                @ViewBuilder action: () -> Action) {
        self.mode = mode
        self.leading = leading()
        self.message = message()
        self.action = action()
        self.actionPlacement = actionPlacement
        self.closeLabel = closeLabel
        self.onClose = onClose
        self.gap = leadingSpacing
        self.shadow = shadow
    }

    public var body: some View {
        HStack(alignment: .center, spacing: gap) {
            leading
            HStack(alignment: .center, spacing: DSSpacing.s3) { content }
        }
        .padding(.vertical, DSSpacing.s3)
        .padding(.horizontal, DSSpacing.s5)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight)
        .background { cardBackground }
        .contentShape(RoundedRectangle(cornerRadius: DSRadius.s8))
    }

    /// 그림 오른쪽 — 문구 [+ 버튼] [+ 닫기], 서로 12.
    @ViewBuilder
    private var content: some View {
        switch actionPlacement {
        case .below:
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                styledMessage
                // 버튼이 없으면 `EmptyView`라 자리도 간격도 생기지 않아요.
                action
            }
        case .trailing:
            styledMessage
            action.fixedSize()
        }
        if let onClose {
            IconButton(.close, label: closeLabel, style: .plain, action: onClose)
                // 원 28 · 터치 44: 오른쪽으로 8 내어 원이 Figma 자리(안쪽 여백 20 안쪽 끝)에 와요.
                .padding(.horizontal, -DSSpacing.s2)
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        if let shadow {
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(mode.background)
                .dsShadow(shadow)
        } else {
            defaultBackground
        }
    }

    @ViewBuilder
    private var defaultBackground: some View {
        switch mode {
        case .day:
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(mode.background)
                .shadow(color: DSColor.Shadow.neutral.opacity(0.5), radius: DSSpacing.s3, y: DSSpacing.s1)
        case .night:
            // Figma 밤 카드: 그림자 0/0/16, 검정 8%.
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(mode.background)
                .shadow(color: DSColor.Primitive.black.opacity(0.08), radius: DSSpacing.s2)
        }
    }

    private var styledMessage: some View {
        message
            .dsFont(DSFont.bodyLarge)
            .foregroundStyle(mode.textColor)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public extension GuideCard where Action == EmptyView {
    /// 버튼 없는 카드 (기존 모양). `onClose`를 주면 닫기 ×만 보여요.
    init(mode: GuideCardMode = .day,
         closeLabel: String = "닫기",
         onClose: (() -> Void)? = nil,
         @ViewBuilder leading: () -> Leading,
         @ViewBuilder message: () -> Message) {
        self.init(mode: mode, closeLabel: closeLabel, onClose: onClose,
                  leading: leading, message: message, action: { EmptyView() })
    }
}

public extension GuideCard where Message == Text, Action == EmptyView {
    /// 문구가 글자 하나뿐인 카드.
    init(_ text: String, mode: GuideCardMode = .day, @ViewBuilder leading: () -> Leading) {
        self.init(mode: mode, leading: leading) { Text(text) }
    }
}

private struct PreviewFairy: View {
    var body: some View {
        RoundedRectangle(cornerRadius: DSRadius.s4)
            .fill(DSColor.Primitive.lime600.opacity(0.4))
            .frame(width: 80, height: 76)
    }
}

#Preview("Guide Card / Modes") {
    VStack(spacing: DSSpacing.s6) {
        GuideCard("냉장고 문을 톡 누르면 열려요") { PreviewFairy() }
        GuideCard("아직 재료가 없어요.\n우리 같이 재료를 채워볼까요?") { PreviewFairy() }
        GuideCard("쉿, 불 껐어요", mode: .night) { PreviewFairy() }
    }
    .padding(DSSpacing.s5)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(DSColor.Primitive.orange100)
}

#Preview("Guide Card / Button + Close") {
    // 식단표 새 주 (Figma 1573:23049): 문구 두 줄 + 가져오기 버튼 + 닫기 → 362×116.
    GuideCard(onClose: {}) {
        PreviewFairy()
    } message: {
        Text("지난주에 못 만든 요리가\n3개 있어요")
    } action: {
        Button("가져오기") {}.buttonStyle(TextButtonStyle(.tinted, size: .small))
    }
    .frame(width: 362)
    .padding(DSSpacing.s5)
    .background(DSColor.Primitive.orange100)
}

#Preview("Guide Card / Trailing Button + Close") {
    // 식단표 새 주 (Figma 1573:22976 카드 1574:24265): 요정 · 문구 · 가져오기 · × 한 줄, 362×100.
    GuideCard(actionPlacement: .trailing, onClose: {}) {
        PreviewFairy()
    } message: {
        Text("지난주에 못 만든 요리가 3개 있어요.")
    } action: {
        Button("가져오기") {}.buttonStyle(TextButtonStyle(.tinted, size: .small))
    }
    .frame(width: 362)
    .padding(DSSpacing.s5)
    .background(DSColor.Primitive.orange100)
}

#Preview("Guide Card / Large Text") {
    GuideCard("칸에서 +를 누르면 재료를 넣어요") { PreviewFairy() }
        .padding(DSSpacing.s5)
        .environment(\.dynamicTypeSize, .xLarge)
}
