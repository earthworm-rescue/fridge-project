import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// 한 주 최대 99줄 (사용자 결정 2026-12-12) — 카운터 숫자 칸(24pt, `ProgressCounter` · Filled 두 수 · Count Only 하나)에
/// 두 자리 수가 줄이지(`minimumScaleFactor`) 않고 들어가는지. 글꼴은 앱이 등록해서 앱 테스트에서 재요.
@MainActor
@Suite("Two-digit counter")
struct TwoDigitCounterTests {
    @Test("Mono/Label 14로 88 · 99를 그려도 숫자 칸 24 안에 들어가요")
    func twoDigitsFit() throws {
        let style = DSFont.monoLabel
        let font = try #require(UIFont(name: style.fontName, size: style.size))
        for text in ["88", "99", String(MealPlanStore.maxDishesPerWeek)] {
            let width = (text as NSString).size(withAttributes: [.font: font]).width
            #expect(width <= DSSize.s6, "\(text): \(width)")
        }
    }

    @Test("링: 요리 추천은 담은 수 ÷ 99, 식단표 카운터는 그은 ÷ 적은")
    func ringRatios() {
        #expect(DishPickerView.ringFraction(added: 88) == 88.0 / 99.0)
        #expect(DishPickerView.ringFraction(added: 99) == 1)
        #expect(ProgressCounter.fraction(done: 88, total: 99) == 88.0 / 99.0)
    }
}
