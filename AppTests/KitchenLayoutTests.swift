import Testing
import SwiftUI
import UIKit
import DesignSystem
@testable import Fridge

/// 안내 카드 자리 · 크기 (Figma `Guide Card` `1481:21768`, 기능 명세 3-4, 2026-12-08 새 카드).
@MainActor
@Suite("Kitchen layout")
struct KitchenLayoutTests {
    @Test("카드는 탭 바 위 20에 떠 있어요: iPhone 17 (874)에서 카드 아래 774, 위 674, 그림 아래 650")
    func cardSitsAboveTabBar() {
        #expect(KitchenMainView.tabBarClearance == 80)
        let bottom = KitchenMainView.cardBottom(screenHeight: 874, tabBarMinY: nil)
        #expect(bottom == 774)
        #expect(bottom - FairyGuideCard.height == 674)
        #expect(KitchenMainView.illustrationTop(cardBottom: bottom) + KitchenHitMap.illustrationSize.height == 650)
        // 실제 탭 바를 재서 넘기면 그 위 20.
        #expect(KitchenMainView.cardBottom(screenHeight: 874, tabBarMinY: 794) == 774)
        #expect(KitchenMainView.cardBottom(screenHeight: 874, tabBarMinY: 760) == 740)
    }

    private func cardHeight(_ message: String, width: CGFloat = 362, mode: GuideCardMode = .day,
                            dynamicType: DynamicTypeSize = .large) -> CGFloat {
        let card = FairyGuideCard(speech: FairySpeech(message: message), mode: mode)
            .environment(\.dynamicTypeSize, dynamicType)
        let host = UIHostingController(rootView: card)
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    private func textHeight(_ message: String, width: CGFloat, dynamicType: DynamicTypeSize = .large) -> CGFloat {
        let text = Text(message).dsFont(DSFont.bodyLarge).environment(\.dynamicTypeSize, dynamicType)
        return UIHostingController(rootView: text)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test("한 줄 · 두 줄 멘트는 높이 100 그대로예요 (8초마다 바뀌어도 들썩이지 않아요)",
          arguments: FairyLines.rotation + [FairyLines.lightsOff, FairyLines.lightsOn, FairyLines.firstVisit,
                                            FairyLines.firstVisitNudge, FairyLines.firstVisitOpening,
                                            FairyLines.sheetFirstVisit, FairyLines.sheetFirstVisitDone,
                                            FairyLines.sheetEmpty])
    func upToTwoLinesKeepHeight(message: String) {
        #expect(cardHeight(message) == 100)
        #expect(cardHeight(message, mode: .night) == 100)
        // 글자 자리 폭 230 (362 − 20 − 80 − 12 − 20).
        #expect(textHeight(message, width: 230) <= 76)
    }

    @Test("아주 큰 글자에서 세 줄 이상이면 카드가 커지고, 멘트 전체가 카드 안에 들어가요")
    func threeLinesGrow() {
        let message = "아직 재료가 없어요.\n우리 같이 재료를 채워볼까요?"
        let text = textHeight(message, width: 230, dynamicType: .xLarge)
        let card = cardHeight(message, dynamicType: .xLarge)
        if text > 76 {
            #expect(abs(card - (text + 24)) < 1, "card \(card) text \(text)")
        } else {
            #expect(card == 100)
        }
        // 폭이 좁은 화면(320)에서 큰 글자면 확실히 세 줄 이상 → 카드가 커져요.
        let narrowText = textHeight(message, width: 320 - 40 - 80 - 12 - 40, dynamicType: .xLarge)
        let narrowCard = cardHeight(message, width: 320 - 40, dynamicType: .xLarge)
        #expect(narrowText > 76, "\(narrowText)")
        #expect(abs(narrowCard - (narrowText + 24)) < 1, "card \(narrowCard) text \(narrowText)")
    }

    #if DEBUG
    @Test("(Debug) 요정 버튼: 설정 버튼 자리 — 오른쪽에서 24 (너비 402에서 x 338, 가운데 358), 위 바 안 y 8, 동그라미 40, 아이콘 24, 누르는 영역 44")
    func debugReplayButtonFrame() {
        #expect(DebugReplayFirstVisitButton.minX(screenWidth: 402) == 338)
        #expect(DebugReplayFirstVisitButton.trailingInset == 24)
        #expect(DebugReplayFirstVisitButton.topInBar == 8)
        #expect(DebugReplayFirstVisitButton.size == 40)
        #expect(DebugReplayFirstVisitButton.iconSize == 24)
        #expect(DebugReplayFirstVisitButton.size + DebugReplayFirstVisitButton.hitInset * 2 == 44)
    }
    #endif
}
