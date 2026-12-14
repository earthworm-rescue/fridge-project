import CoreGraphics
import Testing
import DesignSystem
@testable import Fridge

/// 토스트 자리 앱 전체 규칙 (사용자 결정 2026-12-12): 탭 바가 있으면 탭 바 위 8pt, 없으면 화면 아래에서 40pt.
@MainActor
@Suite("Toast position")
struct ToastPositionTests {
    @Test("탭 바 위 8 · 탭 바가 없으면 아래에서 40")
    func rule() {
        #expect(Toast.tabBarGap == 8)
        #expect(Toast.tabBarAreaInset == 12)
        #expect(Toast.screenBottomGap == 40)
        #expect(Toast.bottomInset(tabBarHeight: nil) == 40)
        // iPhone 17: 보이는 알약 위 끝 아래에서 80 (알약 아래 끝 24 + 52 + 유리 4) → Figma 탭 바 틀 위 끝 92 → 토스트 아래 끝 100 (Figma `663:25902` · `736:37985`).
        #expect(Toast.bottomInset(tabBarHeight: 80) == 100)
    }

    @Test("식단표(앱 틀): 규칙 자리, 가져오기 카드가 더 높으면 카드 위")
    func hosted() {
        #expect(HostedToast.bottom(tabBarHeight: 80, minBottom: nil) == 100)
        #expect(HostedToast.bottom(tabBarHeight: nil, minBottom: nil) == 40)
        #expect(HostedToast.bottom(tabBarHeight: 80, minBottom: 180) == 180)
    }

    @Test("키보드가 탭 바를 가리면 탭 바 없음으로 봐요")
    func keyboardCoversTabBar() {
        #expect(HostedToast.tabBarHeight(top: 794, screenBottom: 874) == 80)
        #expect(HostedToast.tabBarHeight(top: 794, screenBottom: 573) == nil)
        #expect(HostedToast.tabBarHeight(top: nil, screenBottom: 874) == nil)
    }

    @Test("공간 시트(탭 바 없음): 토스트만 있으면 아래에서 40")
    func sheet() {
        #expect(SpaceSheetView.toastBottomInset == Toast.bottomInset(tabBarHeight: nil))
    }

    @Test("키보드 위: 식단표는 요일 띠 · 체크 버튼 위 8, 장보기(띠 없음)는 키보드 위 8 (2026-12-14 장보기 휴대폰 피드백)")
    func keyboardRule() {
        #expect(HostedToast.keyboardGap() == 8)
        #expect(HostedToast.keyboardGap(accessory: 112) == 120) // 식단표: 띠 아래 8 + 요일 띠 48 + 12 + 체크 버튼 44
        #expect(HostedToast.keyboardCoversTabBar(top: 794, screenBottom: 573))
        #expect(!HostedToast.keyboardCoversTabBar(top: 794, screenBottom: 874))
        #expect(!HostedToast.keyboardCoversTabBar(top: nil, screenBottom: 573))
        // 키보드가 있고 화면이 키보드 자리를 줬으면 그 자리 (40 규칙보다 낮아도)
        #expect(HostedToast.bottom(tabBarHeight: nil, minBottom: nil, keyboardUp: true, keyboardBottom: 8) == 8)
        // 키보드가 없으면 키보드 자리는 안 써요
        #expect(HostedToast.bottom(tabBarHeight: 80, minBottom: nil, keyboardUp: false, keyboardBottom: 8) == 100)
        #expect(HostedToast.bottom(tabBarHeight: nil, minBottom: nil, keyboardUp: true, keyboardBottom: nil) == 40)
    }
}
