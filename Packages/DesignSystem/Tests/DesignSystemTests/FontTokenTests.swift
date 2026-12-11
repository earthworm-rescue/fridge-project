import Testing
import UIKit
@testable import DesignSystem

@Suite("Font tokens")
struct FontTokenTests {
    @Test("DSFont는 Figma 텍스트 스타일의 글꼴 · 크기 · 줄 높이를 그대로 가져요",
          arguments: [
              (DSFont.title, "Round/Title", "mr_round-Medium", 24.0, 32.0),
              (DSFont.headline, "Round/Headline", "mr_round-Medium", 20, 32),
              (DSFont.bodyLarge, "Round/Body Large", "mr_round-Medium", 18, 28),
              (DSFont.body, "Round/Body", "mr_round-Medium", 16, 20),
              (DSFont.label, "Round/Label", "mr_round-Medium", 14, 20),
              (DSFont.caption, "Round/Caption", "mr_round-Medium", 12, 16),
              (DSFont.monoLabel, "Mono/Label", "IBMPlexMono-Medium", 14, 24),
              (DSFont.monoBody, "Mono/Body", "IBMPlexMono-Regular", 12, 20),
              (DSFont.monoCaption, "Mono/Caption", "IBMPlexMono-Medium", 10, 16),
          ] as [(DSTextStyle, String, String, CGFloat, CGFloat)])
    func styleMatchesFigma(style: DSTextStyle, figmaName: String, fontName: String,
                           size: CGFloat, lineHeight: CGFloat) {
        #expect(style.figmaName == figmaName)
        #expect(style.fontName == fontName)
        #expect(style.size == size)
        #expect(style.lineHeight == lineHeight)
        #expect(style.tracking == 0)
    }

    @Test("스타일은 9개 (Mono/Caption 2026-12-07 추가), 이름이 겹치지 않아요")
    func allStylesListed() {
        #expect(DSFont.all.count == 9)
        #expect(Set(DSFont.all.map(\.figmaName)).count == 9)
    }

    @Test("패키지만 돌릴 때도 (DEBUG) 저장소의 글꼴 파일을 등록해 써요")
    func previewRegistrationResolvesFonts() {
        for style in DSFont.all {
            #expect(style.uiFont != nil, "\(style.fontName) 등록 안 됨")
        }
    }
}
