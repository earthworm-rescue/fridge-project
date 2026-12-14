import Testing
import DesignSystem
@testable import Fridge

/// 빈 장 첫 줄 안내 글 크기 (사용자 결정 2026-12-14 "18 유지", Figma `식단표/메인/빈화면_키보드` `657:24662`).
@MainActor
@Suite("Meal empty page prompt style")
struct MealEmptyPromptStyleTests {
    @Test("키보드가 올라오면 Body Large 18/28")
    func keyboardUpIsBodyLarge() {
        let style = MealPlanView.emptyPagePromptStyle(keyboardUp: true)
        #expect(style == DSFont.bodyLarge)
        #expect(style.size == 18)
        #expect(style.lineHeight == 28)
    }

    @Test("키보드가 없으면 Headline 20/32 그대로")
    func keyboardDownIsHeadline() {
        let style = MealPlanView.emptyPagePromptStyle(keyboardUp: false)
        #expect(style == DSFont.headline)
        #expect(style.size == 20)
        #expect(style.lineHeight == 32)
    }

    @Test("줄 칸 높이는 두 경우 모두 32 (Figma Row 32)")
    func rowHeightStays32() {
        #expect(MealPlanView.emptyPagePromptRowHeight == 32)
    }
}
