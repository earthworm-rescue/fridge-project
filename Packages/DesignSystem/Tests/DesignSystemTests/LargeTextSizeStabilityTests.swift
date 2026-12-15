import SwiftUI
import Testing
@testable import DesignSystem

/// 큰 글자(앱 상한 xLarge)에서 높이가 제안 높이에 따라 바뀌지 않아요 (QA 2026-12-13 버그 1).
/// 줄 높이 칸이 커져 버튼 글자 + 여백이 최소 높이(44)를 넘으면 `minHeight` 틀이 44 ~ 47 사이로 늘었다 줄었다 했어요.
/// 그러면 정보 바를 잴 때(259)와 놓을 때(256.33) 높이가 달라 아래 끝이 안전 영역 끝에 닿지 않고,
/// `ignoresSafeArea`가 안 먹어 바가 화면 아래에서 37pt 떴어요.
@Suite("Large text size stability")
@MainActor
struct LargeTextSizeStabilityTests {
    private func size<V: View>(_ view: V, width: CGFloat, height: CGFloat,
                               dynamicTypeSize: DynamicTypeSize = .xLarge) -> CGSize {
        UIHostingController(rootView: view.environment(\.dynamicTypeSize, dynamicTypeSize))
            .sizeThatFits(in: CGSize(width: width, height: height))
    }

    private static let proposals: [CGFloat] = [.greatestFiniteMagnitude, 300, 200, 40, 0]

    @Test("정보 바 높이는 제안 높이와 상관없이 같아요 (기본 · xLarge)", arguments: [DynamicTypeSize.large, .xLarge])
    func infoBarHeightIsStable(dynamicTypeSize: DynamicTypeSize) {
        let bar = InfoBar(title: "우유", subtitle: "유제품, 계란", quantity: .constant(50),
                          onDelete: {}, onClose: {}, onUsedUp: {}) { IconPairLabel(.move) }
        let heights = Self.proposals.map {
            size(bar, width: 362, height: $0, dynamicTypeSize: dynamicTypeSize).height
        }
        #expect(Set(heights).count == 1, "\(heights)")
    }

    @Test("기본 글자에서 정보 바 높이는 그대로 (제목 줄 54 · 사용자 승인 +6)")
    func infoBarDefaultHeight() {
        let bar = InfoBar(title: "우유", subtitle: "유제품, 계란", quantity: .constant(50),
                          onDelete: {}, onClose: {}, onUsedUp: {}) { IconPairLabel(.move) }
        let height = size(bar, width: 362, height: .greatestFiniteMagnitude, dynamicTypeSize: .large).height
        #expect(abs(height - 232) < 0.5, "높이 \(height)")
    }

    @Test("Large 글자 버튼: xLarge에서 내용 높이(> 44)를 늘 지켜요")
    func textButtonKeepsContentHeight() {
        let button = Button {} label: {
            Label { Text("다 썼어요!") } icon: { DSIcon.energy.view(side: DSSize.s5) }
        }
        .buttonStyle(TextButtonStyle(.tinted))
        let heights = Self.proposals.map { size(button, width: 322, height: $0).height }
        #expect(Set(heights).count == 1, "\(heights)")
        #expect(heights[0] > TextButtonStyle.Size.large.height)
        // 기본 글자에서는 Figma 44 그대로
        #expect(size(button, width: 322, height: 0, dynamicTypeSize: .large).height == TextButtonStyle.Size.large.height)
    }

    @Test("좁은 자리에서도 버튼 글자가 잘리지 않고 여러 줄로 다 보여요 ('장보기 목록에 추…' 회귀)")
    func textButtonWrapsInsteadOfTruncating() {
        let button = Button {} label: {
            HStack(spacing: DSSpacing.s1) { Text("장보기 목록에 추가하고 삭제"); DSIcon.arrowCurl.view(side: DSSize.s5) }
        }
        .buttonStyle(TextButtonStyle(.tinted))
        .frame(width: 160)
        let squeezed = size(button, width: 160, height: 40, dynamicTypeSize: .accessibility5).height
        let free = size(button, width: 160, height: .greatestFiniteMagnitude, dynamicTypeSize: .accessibility5).height
        #expect(squeezed == free, "\(squeezed) vs \(free)")
        #expect(free > TextButtonStyle.Size.large.height * 2)
    }
}
