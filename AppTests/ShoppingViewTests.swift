import Foundation
import Testing
@testable import Fridge

@Suite("Shopping screen")
@MainActor
struct ShoppingViewTests {
    @Test("토스트 문구 (명세 3-7 · 결정 12-13)")
    func toastMessages() {
        #expect(CountText.visible(ShoppingView.boughtMessage(count: 1)) == "재료를 샀어요.")
        #expect(CountText.visible(ShoppingView.boughtMessage(count: 3)) == "재료 3개를 샀어요.")
        #expect(CountText.visible(ShoppingView.deletedMessage(count: 1)) == "재료를 삭제했어요.")
        #expect(CountText.visible(ShoppingView.deletedMessage(count: 2)) == "재료 2개를 삭제했어요.")
        #expect(CountText.visible(ShoppingView.tidyMessage(count: 4)) == "재료 4개를 내 주방에 넣었어요.")
        #expect(CountText.visible(ShoppingView.addedMessage(count: 2, skipped: 0)) == "2개를 추가했어요.")
        #expect(CountText.visible(ShoppingView.addedMessage(count: 2, skipped: 1)).hasPrefix("2개를 추가했어요."))
        #expect(CountText.visible(ShoppingView.pageFullMessage) == "한 주에 99개까지 적을 수 있어요.")
        #expect(ShoppingView.pencilEmptyHint == "산 재료에만 쭉 그어 주세요!")
    }

    @Test("VoiceOver 줄 이름: 이름, 분류, 샀어요 / 내 주방에 넣었어요")
    func rowLabel() {
        #expect(ShoppingView.rowLabel(name: "당근", category: "냉장", bought: false, stored: false) == "당근, 냉장")
        #expect(ShoppingView.rowLabel(name: "당근", category: "냉장", bought: true, stored: false) == "당근, 냉장, 샀어요")
        #expect(ShoppingView.rowLabel(name: "당근", category: nil, bought: true, stored: true) == "당근, 내 주방에 넣었어요")
        #expect(ShoppingView.rowLabel(name: "", category: nil, bought: false, stored: false) == "빈 줄")
    }

    @Test("오른쪽 밀기 샀음: 안 그은 · 이름 있는 줄만")
    func swipeBought() {
        let item = ShoppingItem(ingredientKey: nil, name: "당근", addedAt: .now)
        #expect(ShoppingView.swipeBoughtAllowed(item))
        item.isBought = true
        #expect(!ShoppingView.swipeBoughtAllowed(item))
        #expect(!ShoppingView.swipeBoughtAllowed(ShoppingItem(ingredientKey: nil, name: "", addedAt: .now)))
    }

    @Test("주간 아스키 그림 5장: 21줄 이하 · 폭이 영수증(354) 안")
    func asciiArt() {
        #expect(ShoppingAsciiArt.count == 5)
        for index in 0..<ShoppingAsciiArt.count {
            let lines = ShoppingAsciiArt.lines(index)
            #expect(!lines.isEmpty && lines.count <= 21)
            let width = CGFloat(lines.map(\.count).max() ?? 0) * ShoppingAsciiArt.advance
            #expect(width > 0 && width <= 354)
        }
        #expect(ShoppingAsciiArt.height == 126)
    }

    @Test("테이프 띠 높이 20 (결정 12-13)")
    func tapeHeight() {
        #expect(ShoppingTapeMark.height == 20)
    }
}
