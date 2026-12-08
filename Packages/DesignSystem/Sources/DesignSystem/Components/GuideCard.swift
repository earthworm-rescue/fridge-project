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
/// 왼쪽 그림 자리(사과요정 80×76) + 12 + 오른쪽 문구(남은 폭, 왼쪽 정렬). 안쪽 여백 위 · 아래 12, 좌 · 우 20,
/// 세로 가운데. 높이는 `minHeight`(100) — 문구 두 줄까지는 그대로이고, 세 줄 이상(큰 글자)이면 커져요.
/// 모서리 32. 앱은 Figma의 배경 흐림 · Glass 대신 흰 배경 + 옅은 그림자 (임시).
///
/// 문구 자리에는 `.dsFont(DSFont.bodyLarge)`와 `mode.textColor`가 기본으로 걸려요.
public struct GuideCard<Leading: View, Message: View>: View {
    /// Figma 카드 높이. 두 줄 문구까지 이 높이예요.
    public static var minHeight: CGFloat { 100 }

    let mode: GuideCardMode
    let leading: Leading
    let message: Message

    public init(mode: GuideCardMode = .day,
                @ViewBuilder leading: () -> Leading,
                @ViewBuilder message: () -> Message) {
        self.mode = mode
        self.leading = leading()
        self.message = message()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: DSSpacing.s3) {
            leading
            message
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(mode.textColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, DSSpacing.s3)
        .padding(.horizontal, DSSpacing.s5)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight)
        .background {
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
        .contentShape(RoundedRectangle(cornerRadius: DSRadius.s8))
    }
}

public extension GuideCard where Message == Text {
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

#Preview("Guide Card / Large Text") {
    GuideCard("칸에서 +를 누르면 재료를 넣어요") { PreviewFairy() }
        .padding(DSSpacing.s5)
        .environment(\.dynamicTypeSize, .xLarge)
}
