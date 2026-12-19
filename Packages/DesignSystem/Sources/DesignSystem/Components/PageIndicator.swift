import SwiftUI

/// `Page Indicator` (Figma `1787:34433`, Data Display) — 한 장씩 넘기는 내용의 쪽 표시 "지금/전체" (예: `1/3`).
/// 바탕 `semantic/bg/inverse-strong` 캡슐(모서리 `Radius/full`), 안쪽 좌우 8(`Spacing/2`) · 위아래 2(`Spacing/0_5`),
/// 글자 `Round/Caption` `semantic/text/inverse`. 크기는 내용에 맞춰요 (`1/3` = 33×20).
/// Figma 설명: Dialog 내용 자리에서 하나씩 보여 줄 때 써요.
public struct PageIndicator: View {
    let page: String

    public init(_ page: String = "1/3") {
        self.page = page
    }

    public var body: some View {
        Text(page)
            .dsFont(DSFont.caption)
            .foregroundStyle(DSColor.Text.inverse)
            .lineLimit(1)
            .padding(.horizontal, DSSpacing.s2)
            .padding(.vertical, DSSpacing.s0_5)
            .background(Capsule().fill(DSColor.Background.inverseStrong))
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.spokenText(page))
    }

    /// VoiceOver: "1/3" → "3개 중 1번째". 다른 모양이면 글자 그대로.
    static func spokenText(_ page: String) -> String {
        let parts = page.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, let current = Int(parts[0]), let total = Int(parts[1]) else { return page }
        return "\(total)개 중 \(current)번째"
    }
}

#Preview("Page Indicator") {
    VStack(spacing: DSSpacing.s4) {
        PageIndicator()
        PageIndicator("2/3")
        PageIndicator("12/99")
    }
    .padding()
}
