import SwiftUI

/// `Button/Link` `1063:1847` — 칸 이름 뱃지 `이름 • 개수 ›` (높이 32, 알약 모양).
/// Label · Dot(2×2) · Count · 셰브런 원(24, 안 아이콘 자리 16)이 4pt 간격으로 놓여요.
/// 눌림은 알약 바탕만 `Background.subtlePressed`, 비활성은 글자 `Text.disabled` + 점·셰브런 원 40%.
/// 1차에는 칸 바텀시트가 없어서 `action`을 안 주면 눌러도 반응이 없어요 (모양은 Default).
/// `showsCount` = Figma 속성 `Show count`. 끄면 점 · 개수가 빠지고 `이름 ›`만 (빈 칸, Figma `1456:32166`).
public struct CompartmentBadge: View {
    let title: String
    let count: Int
    let showsCount: Bool
    let action: (() -> Void)?

    public init(title: String, count: Int, showsCount: Bool = true, action: (() -> Void)? = nil) {
        self.title = title
        self.count = count
        self.showsCount = showsCount
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: { BadgeLabel(title: title, count: count, showsCount: showsCount) }
            .buttonStyle(BadgeStyle())
            .accessibilityLabel("\(title), \(count)개")
    }

    /// Figma 비활성의 점·셰브런 투명도 40%. Figma도 변수 없는 값이라 토큰이 없어요.
    static let disabledIconOpacity: Double = 0.4

    private struct BadgeLabel: View {
        let title: String
        let count: Int
        let showsCount: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            HStack(spacing: DSSpacing.s1) {
                Text(title)
                    .dsFont(DSFont.label)
                    .lineLimit(1)
                if showsCount {
                    Circle() // Figma `Dot` 2×2, `primitive/brown/500`
                        .fill(DSColor.Primitive.brown500)
                        .frame(width: DSSize.s0_5, height: DSSize.s0_5)
                        .opacity(isEnabled ? 1 : CompartmentBadge.disabledIconOpacity)
                    Text("\(count)")
                        .dsFont(DSFont.label)
                        .lineLimit(1)
                }
                // Figma `Icon` 자리 16×16(`Size/4`), SF Symbol은 12pt(`Size/3`) 글꼴로 그 안에 그려요.
                Image(systemName: "chevron.right")
                    .font(.system(size: DSSize.s3, weight: .semibold))
                    .foregroundStyle(DSColor.Text.category) // 비활성에도 색은 그대로, 원 전체를 40%로
                    .frame(width: DSSize.s4, height: DSSize.s4)
                    .frame(width: DSSize.s6, height: DSSize.s6)
                    .background(Circle().fill(DSColor.Background.cardChip))
                    .opacity(isEnabled ? 1 : CompartmentBadge.disabledIconOpacity) // 원 바탕까지 40%
            }
            .foregroundStyle(isEnabled ? DSColor.Text.category : DSColor.Text.disabled)
            .padding(.leading, DSSpacing.s3)
            .padding([.top, .bottom, .trailing], DSSpacing.s1)
            .frame(height: DSSize.s8)
        }
    }

    /// 눌리면 알약 바탕만 `Background.subtlePressed` (글자·셰브런 색은 그대로).
    private struct BadgeStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .background(Capsule().fill(CompartmentBadge.background(pressed: configuration.isPressed)))
                // 그리는 높이는 32pt, 터치 영역은 위아래로 6pt씩 넓혀 44pt
                .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s8) / 2))
        }
    }

    static func background(pressed: Bool) -> Color {
        pressed ? DSColor.Background.subtlePressed : DSColor.Background.default
    }
}

#Preview("Compartment Badge") {
    VStack(alignment: .leading) {
        CompartmentBadge(title: "유제품·계란", count: 11)
        CompartmentBadge(title: "기타", count: 0)
        CompartmentBadge(title: "음료", count: 0, showsCount: false)
        CompartmentBadge(title: "비활성", count: 3).disabled(true)
    }
    .padding()
    .background(DSColor.Background.card)
}
