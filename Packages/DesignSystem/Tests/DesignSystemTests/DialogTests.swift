import SwiftUI
import Testing
@testable import DesignSystem

@Suite("Dialog")
@MainActor
struct DialogTests {
    @Test("두 줄 문구 + 버튼 두 개 창 높이 224 (Figma 다 썼어요 창 — 문구 줄 높이 32를 위아래 반씩 포함)")
    func twoLineHeight() {
        let dialog = Dialog(message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
                            primaryTitle: "장보기 목록에 추가하고 삭제", primarySystemImage: "arrow.turn.down.right",
                            secondaryTitle: "재료만 삭제할게요", onPrimary: {})
        let size = UIHostingController(rootView: dialog).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(abs(size.width - Dialog.width) < 0.5)
        #expect(abs(size.height - 224) < 0.5, "높이 \(size.height)")
    }

    @Test("문구 위아래 반줄 여백 = (32 − 글꼴 기본 줄 높이) / 2")
    func messageHalfLeading() throws {
        let font = try #require(DSFont.headline.uiFont)
        #expect(abs(Dialog.messageVerticalPadding - (32 - font.lineHeight) / 2) < 0.01)
        #expect(Dialog.messageVerticalPadding > 0)
    }
}
