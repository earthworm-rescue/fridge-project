import SwiftUI
import DesignSystem

/// 앱 틀(`RootView`)이 탭 바 **위** 층에 그려 주는 토스트 (사용자 실기기 2026-12-11 "토스트가 탭 바 레이어 아래에 뜸").
/// 탭 화면(지금은 식단표)은 토스트를 직접 그리지 않고 `.hostedToast(_:)`로 올려요. 시간 · 실행취소는 그 화면이 맡아요.
/// 시트(공간 시트 · 재료 추가)는 탭 바를 덮으니 그 안 토스트는 원래대로 시트 안에서 그려요.
struct HostedToast: Equatable {
    let id: UUID
    let message: String
    var icon: ItemIcon?
    var actionTitle: String?
    var action: (() -> Void)?
    /// 이보다 아래로는 내려가지 않아요 (토스트 아래 끝 ~ 화면 아래 끝). 화면에 탭 바 위로 떠 있는 것(식단표 가져오기 카드)이 있을 때만.
    /// 자리는 보통 앱 공통 규칙(`Toast.bottomInset` — 탭 바 영역(알약 위 12) 위 8, 탭 바가 없으면 아래에서 40)을 앱 틀이 정해요.
    var minBottom: CGFloat?

    static func == (lhs: HostedToast, rhs: HostedToast) -> Bool {
        lhs.id == rhs.id && lhs.minBottom == rhs.minBottom
    }

    /// 토스트 아래 끝 ~ 화면 아래 끝 (순수 계산): 앱 공통 규칙 자리와 `minBottom` 중 높은 쪽.
    /// 탭 바가 덮는 높이 — 키보드가 올라와 탭 바를 가리면(화면 아래 끝이 탭 바 위 끝보다 위) 탭 바 없음.
    static func tabBarHeight(top: CGFloat?, screenBottom: CGFloat) -> CGFloat? {
        guard let top, top < screenBottom else { return nil }
        return screenBottom - top
    }

    static func bottom(tabBarHeight: CGFloat?, minBottom: CGFloat?) -> CGFloat {
        max(Toast.bottomInset(tabBarHeight: tabBarHeight), minBottom ?? 0)
    }
}

private struct HostedToastKey: PreferenceKey {
    static var defaultValue: HostedToast? { nil }
    static func reduce(value: inout HostedToast?, nextValue: () -> HostedToast?) {
        value = value ?? nextValue()
    }
}

extension View {
    /// 이 화면의 토스트를 앱 틀의 토스트 층에 올려요 (nil이면 없음).
    func hostedToast(_ toast: HostedToast?) -> some View {
        preference(key: HostedToastKey.self, value: toast)
    }

    /// 안쪽 화면이 올린 토스트를 이 뷰 맨 위(탭 바 위)에 그려요. 앱 틀에서 한 번만 써요.
    /// - Parameter tabBarTop: 탭 바(유리 배경) 위 끝의 화면 y (`.global`). 탭 바가 안 보이면 `nil` → 아래에서 40.
    func hostedToastLayer(tabBarTop: CGFloat?) -> some View {
        overlayPreferenceValue(HostedToastKey.self) { toast in
            GeometryReader { proxy in
            let screenBottom = proxy.frame(in: .global).maxY
            ZStack(alignment: .bottom) {
                if let toast {
                    Toast(message: toast.message, icon: toast.icon,
                          actionTitle: toast.actionTitle, action: toast.action)
                        .padding(.horizontal, DSSpacing.s5)
                        .padding(.bottom, HostedToast.bottom(tabBarHeight: HostedToast.tabBarHeight(top: tabBarTop, screenBottom: screenBottom),
                                                             minBottom: toast.minBottom))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .id(toast.id)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(.snappy(duration: 0.25), value: toast)
            }
            .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}

/// 탭 화면이 앱 틀의 탭 바를 잠깐 숨겨 달라고 올리는 값 (식단표 "선택한 메뉴 보기" — Figma `1598:27304`에 탭 바가 없어요).
struct AppTabBarHiddenKey: PreferenceKey {
    static var defaultValue: Bool { false }
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
