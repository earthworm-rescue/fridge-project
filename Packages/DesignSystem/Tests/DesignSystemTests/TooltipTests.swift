import SwiftUI
import Testing
@testable import DesignSystem

@Suite("Tooltip")
@MainActor
struct TooltipTests {
    @Test("한 줄 말풍선 높이 60 (안쪽 16 + 줄 높이 28 + 16, Figma 1041:1297) + 꼬리 틀 8")
    func oneLineHeight() {
        let host = UIHostingController(rootView: Tooltip("여기서 재료를 추가해요!", icon: Image(systemName: "star"),
                                                         arrowPosition: .trailing))
        let size = host.sizeThatFits(in: CGSize(width: 400, height: 400))
        #expect(abs(size.height - (60 + Tooltip.arrowSize.height)) < 0.5)
    }

    @Test("꼬리는 16×8 틀 아래 6.34에 끝이 둥근 모양 (끝이 뾰족하지 않음)")
    func arrowShape() {
        let rect = CGRect(origin: .zero, size: Tooltip.arrowSize)
        let bounds = TooltipArrow().path(in: rect).boundingRect
        #expect(abs(bounds.width - 16) < 0.01)
        #expect(abs(bounds.maxY - 8) < 0.01)
        #expect(abs(bounds.minY - (8 - 6.34315)) < 0.05)
        // 가운데 맨 위가 뾰족한 삼각형이면 (8, minY) 근처 폭이 0 — 둥근 끝은 위에서 0.5 아래에서 폭이 있어요.
        let path = TooltipArrow().path(in: rect)
        #expect(path.contains(CGPoint(x: 8, y: bounds.minY + 0.3)))
    }
}
