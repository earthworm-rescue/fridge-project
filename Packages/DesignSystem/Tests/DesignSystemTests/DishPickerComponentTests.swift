import CoreGraphics
import SwiftUI
import UIKit
import Testing
@testable import DesignSystem

/// 식단표 3단계 컴포넌트 값이 Figma와 같은지 — Dish Card `1573:22673`, Progress Counter Count Only `1573:22726`,
/// Top Bar Dish Picker `1573:22727`.
@MainActor
@Suite("Dish picker components")
struct DishPickerComponentTests {
    @Test("Dish Card: 200×234 · 그림 자리 121×142 (y 19) · 이름 y 176 · 폭 168 · 줄 높이 42")
    func dishCardGeometry() {
        #expect(DishCard<EmptyView>.size == CGSize(width: 200, height: 234))
        #expect(DishCard<EmptyView>.illustrationSize == CGSize(width: 121, height: 142))
        #expect(DishCard<EmptyView>.illustrationTop == 19)
        #expect(DishCard<EmptyView>.patternTop == 20)
        #expect(DishCard<EmptyView>.nameTop == 176)
        #expect(DishCard<EmptyView>.nameWidth == 168)
        #expect(DishCard<EmptyView>.nameLineHeight == 42)
        #expect(DishCard<EmptyView>.Color.allCases.count == 3)
    }

    @Test("Dish Card 바탕: Pink bg/accent · Yellow yellow/200 · Sky cyan/100")
    func dishCardColors() {
        #expect(DishCard<EmptyView>.background(.pink) == DSColor.Background.accent)
        #expect(DishCard<EmptyView>.background(.yellow) == DSColor.Primitive.yellow200)
        #expect(DishCard<EmptyView>.background(.sky) == DSColor.Primitive.cyan100)
        #expect(DSColor.Background.accent == Color(hex: 0xFFB2E3))
        #expect(DSColor.Primitive.yellow200 == Color(hex: 0xFFF8D6))
        #expect(DSColor.Primitive.cyan100 == Color(hex: 0xE1FBFF))
    }

    @Test("Progress Counter Count Only: 원 하나 40×40 · 링은 받은 진행률(0–1로 잘라요)")
    func countOnly() {
        #expect(ProgressCounter(count: 3, fraction: 0.25).ringFraction == 0.25)
        #expect(ProgressCounter(count: 3, fraction: 0.25).done == 3)
        #expect(ProgressCounter(count: 0, fraction: -1).ringFraction == 0)
        #expect(ProgressCounter(count: 0, fraction: 2).ringFraction == 1)
        #expect(ProgressCounter(count: 0, fraction: .nan).ringFraction == 0)
        #expect(ProgressCounter(done: 1, total: 4).ringFraction == 0.25)
        #expect(ProgressCounter.size(.countOnly) == CGSize(width: 40, height: 40))
        #expect(ProgressCounter.size(.filled) == CGSize(width: 74, height: 40))
        #expect(ProgressCounter.fraction(done: 5, total: 0) == 0)
        #expect(ProgressCounter.Style.allCases == [.filled, .countOnly])
    }

    @Test("Dish Card Yellow 낙서 판: 200×142, 그림이 패키지에 있어요 (Figma Pattern 1573:22509)")
    func yellowPattern() {
        #expect(DishCard<EmptyView>.yellowPatternHeight == 142)
        #expect(UIImage(named: "dish_card_pattern_yellow", in: .module, with: nil) != nil)
    }

    @Test("Top Bar Dish Picker: 높이 56 (위아래 8 + 40)")
    func topBarHeight() {
        #expect(TopBar<EmptyView, EmptyView>.height == 56)
    }
}
