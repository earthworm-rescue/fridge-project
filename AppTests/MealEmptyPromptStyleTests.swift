import Testing
import DesignSystem
@testable import Fridge

/// 빈 장 첫 줄 안내 글 크기 (사용자 결정 2026-12-14 "있으나 없으나 18로", decisions d9a717d).
@MainActor
@Suite("Meal empty page prompt style")
struct MealEmptyPromptStyleTests {
    @Test("키보드가 있든 없든 Body Large 18/28")
    func promptIsBodyLarge() {
        let style = MealPlanView.emptyPagePromptStyle
        #expect(style == DSFont.bodyLarge)
        #expect(style.size == 18)
        #expect(style.lineHeight == 28)
    }

    @Test("줄 칸 높이는 32 그대로 (Figma Row 32)")
    func rowHeightStays32() {
        #expect(MealPlanView.emptyPagePromptRowHeight == 32)
    }
}
