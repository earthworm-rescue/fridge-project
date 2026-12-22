import SwiftUI
import Testing
@testable import DesignSystem

@Suite("Dialog")
@MainActor
struct DialogTests {
    @Test("두 줄 문구 + 버튼 두 개 창 높이 224 (Figma 다 썼어요 창 — 문구 줄 높이 32를 위아래 반씩 포함)")
    func twoLineHeight() {
        let dialog = Dialog(message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
                            primaryTitle: "장보기 목록에 추가하고 삭제", primaryIcon: .arrowCurl,
                            secondaryTitle: "재료만 삭제할게요", onPrimary: {})
        let size = UIHostingController(rootView: dialog).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(abs(size.width - Dialog.width) < 0.5)
        #expect(abs(size.height - 224) < 0.5, "높이 \(size.height)")
    }

    @Test("문구 칸 = 줄 수 × 32 (반줄 여백은 `dsFont` 줄 높이 칸이 맡아요, 2026-12-13 — 예전 `messageVerticalPadding` 대신)")
    func messageLineBox() {
        let message = Text("재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?")
            .dsFont(DSFont.headline)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: Dialog.width - DSSpacing.s6 * 2)
        let size = UIHostingController(rootView: message).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(size.height == 64, "높이 \(size.height)")
    }

    @Test("내용 자리 꺼짐(기본): 한 줄 제목 + 버튼 두 개 = 192 (Figma `Dialog` 1065:1928)")
    func noContentHeight() {
        let dialog = Dialog(message: "Title", primaryTitle: "Label", primaryIcon: .arrowCurl,
                            secondaryTitle: "Label", onPrimary: {})
        let size = UIHostingController(rootView: dialog).sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(abs(size.width - 320) < 0.5)
        #expect(abs(size.height - 192) < 0.5, "높이 \(size.height)")
    }

    @Test("내용 자리 켬: 제목과 버튼 사이, 폭 272 채움, 위아래 간격 16 (Figma `Content` Slot 1857:37403)")
    func contentSlot() {
        var contentWidth: CGFloat = 0
        let dialog = Dialog(message: "Title", primaryTitle: "Label", primaryIcon: .arrowCurl,
                            secondaryTitle: "Label", onPrimary: {}) {
            Color.clear.frame(height: 100)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
        }
        let host = UIHostingController(rootView: dialog)
        let size = host.sizeThatFits(in: CGSize(width: 402, height: 874))
        #expect(abs(size.width - 320) < 0.5)
        #expect(abs(size.height - (192 + 100 + 16)) < 0.5, "높이 \(size.height)")
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        #expect(abs(contentWidth - 272) < 0.5, "폭 \(contentWidth)")
    }
}
