import SwiftUI
import Testing
@testable import DesignSystem

@Suite("PageIndicator")
@MainActor
struct PageIndicatorTests {
    @Test("기본 `1/3` 크기 = Figma 33×20 (내용 맞춤)")
    func defaultSize() {
        let size = UIHostingController(rootView: PageIndicator()).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(abs(size.height - 20) < 0.5, "높이 \(size.height)")
        #expect(abs(size.width - 33) < 1, "폭 \(size.width)")
    }

    @Test("글자가 길면 폭이 늘어나요, 높이는 그대로")
    func growsWithContent() {
        let size = UIHostingController(rootView: PageIndicator("12/99")).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(size.width > 33 && abs(size.height - 20) < 0.5)
    }

    @Test("VoiceOver 읽기: 1/3 → 3개 중 1번째")
    func spoken() {
        #expect(PageIndicator.spokenText("1/3") == "3개 중 1번째")
        #expect(PageIndicator.spokenText("끝") == "끝")
    }
}
