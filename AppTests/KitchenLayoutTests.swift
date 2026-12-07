import Testing
import SwiftUI
import UIKit
import DesignSystem
@testable import Fridge

/// 안내 카드 멘트가 탭 바에 가려지지 않는지 (2026-12-08 버그 수정).
@MainActor
@Suite("Kitchen layout")
struct KitchenLayoutTests {
    /// 카드 아래 끝 = 화면 아래 20, 탭 바 유리 배경 위 끝 = 화면 아래 80 (Figma).
    @Test("Figma 자리의 탭 바는 카드 아래 60pt를 덮고, 멘트는 그 위 8pt에서 끝나요")
    func clearanceMatchesFigma() {
        #expect(KitchenMainView.tabBarClearance == 80)
        #expect(KitchenMainView.cardBottomClearance(tabBarHeightFromBottom: 80) == 68)
        // 탭 바가 더 높이 있으면 (예: 아래 안전 영역만큼 떠 있을 때) 그만큼 더 비워요.
        #expect(KitchenMainView.cardBottomClearance(tabBarHeightFromBottom: 114) == 102)
    }

    private func cardHeight(_ message: String, width: CGFloat, clearance: CGFloat,
                            dynamicType: DynamicTypeSize = .large) -> CGFloat {
        let card = GuideCard(speech: FairySpeech(message: message), bottomClearance: clearance)
            .environment(\.dynamicTypeSize, dynamicType)
        let host = UIHostingController(rootView: card)
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test("한 줄 멘트는 Figma 카드 높이 184 그대로예요", arguments: FairyLines.rotation + [FairyLines.lightsOff])
    func oneLineKeepsFigmaHeight(message: String) {
        // iPhone 17 (402pt) 카드 폭 362.
        let clearance = KitchenMainView.cardBottomClearance(tabBarHeightFromBottom: KitchenMainView.tabBarClearance)
        #expect(cardHeight(message, width: 362, clearance: clearance) == KitchenMainView.cardHeight)
    }

    @Test("줄이 늘면 카드가 위로 커져 마지막 줄도 탭 바 위에서 끝나요")
    func multiLineGrowsCard() {
        let clearance = KitchenMainView.cardBottomClearance(tabBarHeightFromBottom: KitchenMainView.tabBarClearance)
        let message = FairyLines.rotation[0]
        let oneLine = cardHeight(message, width: 362, clearance: clearance)
        // 좁은 카드 + 가장 큰 글자 → 두 줄 이상.
        let wrapped = cardHeight(message, width: 200, clearance: clearance, dynamicType: .xLarge)
        #expect(wrapped > oneLine)
        // 카드 = 위 여백 8 + 요정 76 + 2 + 멘트 전체 높이 + 아래 비움. 멘트 마지막 줄까지 비움(탭 바) 위에 있어요.
        let text = Text(message).dsFont(DSFont.bodyLarge).multilineTextAlignment(.center)
            .environment(\.dynamicTypeSize, .xLarge)
        let textHeight = UIHostingController(rootView: text)
            .sizeThatFits(in: CGSize(width: CGFloat(160), height: .greatestFiniteMagnitude)).height
        #expect(textHeight > 40, "두 줄 이상이어야 해요: \(textHeight)")
        #expect(abs(wrapped - (8 + 76 + 2 + textHeight + clearance)) < 1, "wrapped \(wrapped) text \(textHeight)")
    }
}
