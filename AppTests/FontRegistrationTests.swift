import Testing
import UIKit
import CoreText
import DesignSystem
@testable import Fridge

@Suite("Fonts")
struct FontRegistrationTests {
    @Test("앱 번들의 UIAppFonts로 디자인 글꼴이 등록돼요")
    func customFontsAreRegistered() throws {
        for name in ["mr_round-Medium", "IBMPlexMono-Medium", "IBMPlexMono-Regular"] {
            let font = try #require(UIFont(name: name, size: 16), "\(name) 없음")
            // DesignSystem의 DEBUG 대체 등록이 아니라 앱 번들 파일에서 온 글꼴인지 확인
            let url = CTFontCopyAttribute(font as CTFont, kCTFontURLAttribute) as? URL
            #expect(url?.path.hasPrefix(Bundle.main.bundlePath) == true, "\(name): \(url?.path ?? "nil")")
        }
        let fonts = Bundle.main.object(forInfoDictionaryKey: "UIAppFonts") as? [String]
        #expect(fonts?.count == 3)
    }

    @Test("모든 DSFont 토큰이 등록된 글꼴을 가리켜요")
    func everyTokenResolves() {
        for style in DSFont.all {
            #expect(UIFont(name: style.fontName, size: style.size) != nil, "\(style.figmaName)")
        }
    }
}
