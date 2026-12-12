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
    @Test("Dish Card: 200×234 · 그림 자리 142×142 (y 20) · 이름 y 176 · 폭 168 · 줄 높이 42 · 스타일 7개")
    func dishCardGeometry() {
        #expect(DishCard<EmptyView>.size == CGSize(width: 200, height: 234))
        #expect(DishCard<EmptyView>.illustrationSize == CGSize(width: 142, height: 142))
        #expect(DishCard<EmptyView>.illustrationTop == 20)
        #expect(DishCard<EmptyView>.patternTop == 20)
        #expect(DishCard<EmptyView>.nameTop == 176)
        #expect(DishCard<EmptyView>.nameWidth == 168)
        #expect(DishCard<EmptyView>.nameLineHeight == 42)
        #expect(DishCard<EmptyView>.Style.allCases.count == 7)
    }

    @Test("Dish Card 바탕 · 이름 색: Figma 변수 그대로, Dotted 이름만 흰색")
    func dishCardColors() {
        #expect(DishCard<EmptyView>.background(.pinkLineNote) == DSColor.Background.accent)
        #expect(DishCard<EmptyView>.background(.stickyNote) == DSColor.Primitive.yellow200)
        #expect(DishCard<EmptyView>.background(.grid) == DSColor.Primitive.cyan100)
        #expect(DishCard<EmptyView>.background(.highlightGrid) == DSColor.Primitive.amber100)
        #expect(DishCard<EmptyView>.background(.musicNote) == DSColor.Primitive.green100)
        #expect(DishCard<EmptyView>.background(.manuscript) == DSColor.Primitive.gray100)
        #expect(DishCard<EmptyView>.background(.dotted) == DSColor.Primitive.blue600)
        #expect(DishCard<EmptyView>.nameColor(.dotted) == DSColor.Primitive.white)
        for style in DishCardStyle.allCases where style != .dotted {
            #expect(DishCard<EmptyView>.nameColor(style) == DSColor.Primitive.blue900)
        }
        #expect(DSColor.Background.accent == Color(hex: 0xFFB2E3))
    }

    @Test("Dish Card 스타일 돌려 쓰기: 자리 순서대로 7개, 8번째는 처음부터")
    func dishCardCycling() {
        #expect((0..<7).map(DishCardStyle.cycling) == DishCardStyle.allCases)
        #expect(DishCardStyle.cycling(7) == .pinkLineNote)
        #expect(DishCardStyle.cycling(13) == .dotted)
        #expect(DishCardStyle.cycling(-1) == .dotted)
        for style in DishCardStyle.allCases {
            if let asset = style.patternAsset {
                #expect(UIImage(named: asset, in: .module, with: nil) != nil)
            }
        }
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

    @Test("Dish Card 그림 무늬 판: 200×142, 그림이 패키지에 있어요 (Figma Pattern 1573:22509 등)")
    func patternImages() {
        #expect(DishCard<EmptyView>.patternHeight == 142)
        #expect(UIImage(named: "dish_card_pattern_yellow", in: .module, with: nil) != nil)
    }

    @Test("Top Bar Dish Picker: 높이 56 (위아래 8 + 40)")
    func topBarHeight() {
        #expect(TopBar<EmptyView, EmptyView>.height == 56)
    }
}
