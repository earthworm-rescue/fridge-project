import SwiftUI
import Testing
@testable import DesignSystem

/// `dsFont` 줄 높이 칸 — 글자가 Figma 줄 높이 칸을 차지해요 (사용자 결정 2026-12-13 "1번으로 앱 전체 맞춰줘").
@Suite("Line box")
@MainActor
struct LineBoxTests {
    private func height<V: View>(_ view: V, width: CGFloat = 1000) -> CGFloat {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, .large))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test("한 줄 = Figma 줄 높이, 두 줄 = 2 × 줄 높이 (모든 텍스트 스타일)", arguments: DSFont.all)
    func textOccupiesFigmaLineHeight(style: DSTextStyle) {
        let one = height(Text("냉장고 Fridge 123").dsFont(style))
        let two = height(Text("냉장고 Fridge 123\n두 번째 줄").dsFont(style))
        #expect(one == style.lineHeight, "\(style.figmaName) 한 줄 \(one)")
        #expect(two == style.lineHeight * 2, "\(style.figmaName) 두 줄 \(two)")
    }

    @Test("자동 줄바꿈으로 세 줄이어도 3 × 줄 높이", arguments: [DSFont.bodyLarge, DSFont.headline, DSFont.label])
    func wrappedLines(style: DSTextStyle) {
        let long = String(repeating: "가나다라마바 ", count: 6)
        let text = Text(long).dsFont(style).fixedSize(horizontal: false, vertical: true)
        let measured = height(text, width: style.size * 15)
        let lines = (measured / style.lineHeight).rounded()
        #expect(lines >= 3)
        #expect(measured == lines * style.lineHeight, "\(style.figmaName) \(measured)")
    }

    @Test("글자는 칸 세로 가운데 — 위아래 반 간격이 같아요 (Body Large 28: 글꼴 기본 줄 높이 약 22.4)")
    func textCenteredInBox() throws {
        let font = try #require(DSFont.bodyLarge.uiFont)
        #expect(font.lineHeight < DSFont.bodyLarge.lineHeight)
        #expect(abs(DSFont.bodyLarge.lineSpacing - (28 - font.lineHeight)) < 0.01)
    }

    @Test("글자가 아닌 묶음(글자보다 큰 아이콘 등)은 높이를 그대로 둬요 — 버튼 라벨 높이가 늘지 않게")
    func nonTextContentKeepsHeight() throws {
        // Body 16/20 라벨 + 24 아이콘 (예: '담은 요리' 버튼) → 24 그대로
        #expect(DSLineBox.boxHeight(content: 24, lineHeight: 20, spacing: DSFont.body.lineSpacing) == 24)
        // 글자 한 줄 높이(화면 픽셀로 올림) + 반 간격 둘 → 28
        let natural = try #require(DSFont.bodyLarge.uiFont).lineHeight
        #expect(DSLineBox.boxHeight(content: (natural * 3).rounded(.up) / 3, lineHeight: 28,
                                    spacing: DSFont.bodyLarge.lineSpacing) == 28)
        let icon = Color.clear.frame(width: 24, height: 24)
        #expect(height(HStack { icon; Text("담은요리") }.dsFont(DSFont.body)) == 24)
    }

    @Test("큰 글자(xLarge)에서도 줄 수 × 커진 줄 높이", arguments: [DSFont.bodyLarge, DSFont.body, DSFont.monoLabel])
    func dynamicTypeScales(style: DSTextStyle) {
        let metrics = style.lineMetrics(for: .xLarge)
        #expect(metrics.lineHeight > style.lineHeight)
        let two = UIHostingController(rootView: Text("가나다\n라마바").dsFont(style).environment(\.dynamicTypeSize, .xLarge))
            .sizeThatFits(in: CGSize(width: 1000, height: CGFloat.greatestFiniteMagnitude)).height
        #expect(abs(two - metrics.lineHeight * 2) < 0.5, "\(style.figmaName) \(two) vs \(metrics.lineHeight * 2)")
    }
}
