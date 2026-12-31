import CoreGraphics
import Testing
@testable import DesignSystem

@Suite("Notebook paper")
struct NotebookPaperTests {
    @Test("가로 점선: 점 2 · 사이 3을 양 끝이 반 점이 되게 폭에 맞춰요 (Figma 402pt = 2.01 · 3.015)")
    func dash() {
        let figma = NotebookPaper.Notebook.dash(width: 402)
        #expect(abs(figma[0] - 2.01) < 0.0001 && abs(figma[1] - 3.015) < 0.0001)
        for width in [320, 375, 393, 402, 430, 440] as [CGFloat] {
            let dash = NotebookPaper.Notebook.dash(width: width)
            let count = width / (dash[0] + dash[1])
            #expect(abs(count - count.rounded()) < 0.0001)
            #expect(abs(dash[0] - 2) < 0.03 && abs(dash[1] - 3) < 0.03)
        }
    }
}
