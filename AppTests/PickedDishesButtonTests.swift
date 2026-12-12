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

    @Test("담을 때 버튼도 살짝 통 (작게) · '다 담음' 들썩임 · 손 움직임 줄이기면 안 튀어요")
    func jolt() {
        var jiggle = DishPickerJiggle()
        let kicked = jiggle.kick(at: 0, reduceMotion: false)
        #expect(kicked)
        #expect(jiggle.button.restTime > 0)
        let peak = (0..<60).map { abs(jiggle.button.pose(at: Double($0) / 60).y) }.max() ?? 0
        #expect(peak > 1 && peak <= 4)
        var quiet = DishPickerJiggle()
        let quietKicked = quiet.kick(at: 0, reduceMotion: false, lead: 0, strength: 0.5, button: false)
        #expect(quietKicked)
        #expect(quiet.button.pose(at: 0.3) == DecorPose())
        var reduced = DishPickerJiggle()
        let reducedKicked = reduced.kick(at: 0, reduceMotion: true)
        #expect(!reducedKicked)
        #expect(reduced.button.pose(at: 0.3) == DecorPose())
    }
}
