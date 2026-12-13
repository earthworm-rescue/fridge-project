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

    /// 실제 버튼(아이콘 · 간격 · 문구 + `TextButtonStyle(.info, size: .medium)`)을 그려 잰 폭.
    private func buttonSize(_ count: Int) -> CGSize {
        let button = Button {} label: { DishPickerView.pickedButtonLabel(count: count) }
            .buttonStyle(TextButtonStyle(.info, size: .medium))
            .environment(\.dynamicTypeSize, .large)
        return UIHostingController(rootView: button)
            .sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
    }

    /// Figma `식단표/재료추가/1개 이상` "담은요리・3" 121 · `식단표/재료추가/다 담음` "담은요리・30" 129
    /// (안쪽 16 + 아이콘 24 + 간격 `Spacing/1` 4 + 글자 + 16, 높이 40).
    /// Figma 글자 상자는 폭을 정수로 올려요(61 · 69) — 앱은 실제 글자 폭(60.3 · 68.7)이라 1 미만 작아요.
    @Test("폭: Figma '담은요리・3' 121 · '담은요리・30' 129 (아이콘과 글자 사이 4)", arguments: [(3, 121.0), (30, 129.0)])
    func widthMatchesFigma(count: Int, figma: Double) {
        let size = buttonSize(count)
        #expect(size.height == 40)
        #expect(abs(size.width - figma) < 1, "폭 \(size.width) ≠ Figma \(figma)")
        #expect(size.width <= figma)
    }

    @Test("두 자리면 폭이 늘어요")
    func widthGrows() {
        #expect(buttonSize(12).width > buttonSize(3).width)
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
