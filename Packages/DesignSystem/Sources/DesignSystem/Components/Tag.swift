import SwiftUI

/// `Tag` (Figma `1058:1835`) — 요일 · 끼니 태그.
/// `Style=Neutral` `1058:1801`: 바탕 `bg/subtle`, 둥근 끝, 안쪽 좌우 8 · 위아래 4, 아이콘(12, 선택) · 글자 간격 2,
/// 글자 `Round/Caption` `text/secondary`.
/// `Style=Accent`(분홍, 요리 종류)는 아직 쓰는 화면이 없어 만들지 않았어요 (쓸 때 `Style`에 더해요).
public struct Tag: View {
    public enum Style: CaseIterable, Sendable { case neutral }

    let label: String
    let icon: Image?
    let style: Style

    /// - Parameter icon: 12×12 그림 (Figma `Show icon`). 없으면 글자만.
    public init(_ label: String, icon: Image? = nil, style: Style = .neutral) {
        self.label = label
        self.icon = icon
        self.style = style
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s0_5) {
            if let icon {
                icon.resizable().scaledToFit()
                    .frame(width: DSSize.s3, height: DSSize.s3)
                    .accessibilityHidden(true)
            }
            Text(label)
                .dsFont(DSFont.caption)
                .foregroundStyle(DSColor.Text.secondary)
                .lineLimit(1)
                .frame(height: DSFont.caption.lineHeight)
        }
        .padding(.horizontal, DSSpacing.s2)
        .padding(.vertical, DSSpacing.s1)
        .background(Capsule().fill(DSColor.Background.subtle))
        .fixedSize()
    }
}

#Preview("Tag / Neutral") {
    HStack {
        Tag("월요일")
        Tag("월요일", icon: DSIcon.energy.image)
    }
    .padding()
}
