import DesignSystem
import Foundation
import SwiftUI
import Testing
import UIKit
@testable import Fridge

/// 추천 요리 담기 위 '담은 요리' 버튼 (사용자 결정 2026-12-13, Figma `Picked Dishes Button` 1659:24706 · 1659:24642) — 숫자 · 링 대신.
@MainActor
@Suite("Picked dishes button")
struct PickedDishesButtonTests {
    @Test("문구: Figma 그대로 '담은요리・3' (U+30FB) · 0개면 '담은요리'")
    func title() {
        #expect(DishPickerView.Layout.pickedTitle(count: 3) == "담은요리\u{30FB}3")
        #expect(DishPickerView.Layout.pickedTitle(count: 0) == "담은요리")
        #expect(DishPickerView.Layout.pickedTitle(count: 12) == "담은요리・12")
    }

    @Test("VoiceOver: 이름 '담은 요리 n개' · 추천 화면 힌트 '담은 요리를 보고 뺄 수 있어요' · 0개면 꺼짐")
    func voiceOver() {
        #expect(DishPickerView.pickedLabel(count: 3) == "담은 요리 3개")
        #expect(DishPickerView.counterHint(DishPickerView.counterTarget(from: .recommend, added: 3)) == "담은 요리를 보고 뺄 수 있어요")
        #expect(DishPickerView.counterTarget(from: .recommend, added: 0) == nil)
    }

    @Test("두 자리면 폭이 늘어요 (Figma 3 → 117, Round/Body 16)")
    func widthGrows() throws {
        let style = DSFont.body
        let font = try #require(UIFont(name: style.fontName, size: style.size))
        func width(_ n: Int) -> CGFloat {
            (DishPickerView.Layout.pickedTitle(count: n) as NSString).size(withAttributes: [.font: font]).width
        }
        #expect(width(12) > width(3))
        // 버튼 = 안쪽 16 + 아이콘 24 + 글자 + 16. Figma 117 (글자 61).
        #expect(abs(16 + 24 + width(3) + 16 - 117) < 2)
    }

    @Test("담을 때 버튼은 출렁이지 않아요 (사용자 결정 2026-12-13) — 아래 그림 네 개만 들썩여요")
    func noJolt() {
        var jiggle = DishPickerJiggle()
        let kicked = jiggle.kick(at: 0, reduceMotion: false)
        #expect(kicked)
        let springs = Mirror(reflecting: jiggle).children.filter { $0.value is DecorJiggle }.compactMap(\.label)
        #expect(springs == ["notebook", "pencil", "eraser", "paper"])
        #expect(jiggle.restTime == [jiggle.notebook, jiggle.pencil, jiggle.eraser, jiggle.paper].map(\.restTime).max())
    }
}
