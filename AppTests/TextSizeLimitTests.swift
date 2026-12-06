import SwiftUI
import Testing
@testable import Fridge

/// 글자 크기 상한 (docs/decisions.md Dynamic Type 임시 C, QA 2026-12-06 B1).
@MainActor
@Suite("Text size limit")
struct TextSizeLimitTests {
    /// 화면이 실제로 받는 글자 크기를 기록해요.
    private final class Box { var size: DynamicTypeSize? }

    private struct Probe: View {
        let box: Box
        @Environment(\.dynamicTypeSize) private var size
        var body: some View {
            box.size = size
            return Color.clear.frame(width: 1, height: 1)
        }
    }

    private func renderedSize(setting: DynamicTypeSize, limited: Bool) -> DynamicTypeSize? {
        let box = Box()
        let probe = Probe(box: box)
        let view = Group {
            if limited { probe.appTextSizeLimit() } else { probe }
        }
        .environment(\.dynamicTypeSize, setting)
        _ = ImageRenderer(content: view).uiImage
        return box.size
    }

    @Test("가장 큰 글자 설정이어도 xLarge까지만 커져요",
          arguments: [DynamicTypeSize.xxLarge, .xxxLarge, .accessibility1, .accessibility5])
    func capsLargeSettings(setting: DynamicTypeSize) {
        #expect(renderedSize(setting: setting, limited: true) == .xLarge)
    }

    @Test("xLarge보다 작은 설정은 그대로예요", arguments: [DynamicTypeSize.small, .large, .xLarge])
    func keepsSmallerSettings(setting: DynamicTypeSize) {
        #expect(renderedSize(setting: setting, limited: true) == setting)
    }

    @Test("상한이 없으면 설정 그대로 커져요 (테스트가 실제로 차이를 잡는지 확인)")
    func probeSeesUnlimitedSize() {
        #expect(renderedSize(setting: .accessibility5, limited: false) == .accessibility5)
    }
}
