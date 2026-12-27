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
    /// 키보드가 올라와 있을 때(탭 바를 가림) 토스트 아래 끝 ~ 키보드 위 끝. 이 값이 있으면 키보드 위에선 이 자리에 둬요 —
    /// 키보드 위 띠(식단표 요일 띠 · 체크 버튼) 위 8, 띠가 없으면(장보기) 키보드 위 8 (`keyboardGap(accessory:)`).
    /// nil이면 키보드가 있어도 앱 공통 규칙(탭 바 없음 → 아래에서 40)이에요.
    var keyboardBottom: CGFloat?
    /// 올린 화면이 탭 바를 숨기고 있지 않다고 아는지. 앱 틀의 탭 바 숨김 값(`AppTabBarHiddenKey`)은 숨겨 달라던 화면(카드 고르기)이
    /// 사라지는 애니메이션이 끝난 다음에야 풀려요 — 그 사이에 뜬 토스트가 '탭 바 없음' 자리(아래 40)에 먼저 그려졌다가 100으로 튀지 않게,
    /// 이 값이 true면 숨김 값을 기다리지 않고 처음부터 탭 바 규칙 자리에 그려요 (QA 2026-12-13).
    var tabBarShown = false
    /// 아래에서 밀려 올라오지 않고 제자리(규칙 자리)에서 나타나고 사라져요. 화면이 바뀌는 순간(카드 고르기 → 공책) 뜨는 토스트는
    /// 밀려 올라오는 길(아래 끝 → 100)이 '아래 자리에 떴다가 위로 튐'으로 보여서, 처음 보이는 프레임부터 제자리에 둬요 (QA 2026-12-13).
    /// 다른 토스트(삭제 · 완료 · 꽉 참 등)는 전처럼 밀려 올라와요.
    var appearsInPlace = false

    static func == (lhs: HostedToast, rhs: HostedToast) -> Bool {
        lhs.id == rhs.id && lhs.minBottom == rhs.minBottom && lhs.keyboardBottom == rhs.keyboardBottom
            && lhs.tabBarShown == rhs.tabBarShown
            && lhs.appearsInPlace == rhs.appearsInPlace
    }

    /// 나타나고 사라지는 모습.
    static func transition(appearsInPlace: Bool) -> AnyTransition {
        appearsInPlace ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    /// 토스트 자리에 쓸 탭 바 위 끝 (순수 계산): 앱 틀이 탭 바를 숨겼고 화면도 탭 바가 보인다고 하지 않으면 nil(탭 바 없음).
    static func tabBarTop(_ top: CGFloat?, hidden: Bool, tabBarShown: Bool) -> CGFloat? {
        hidden && !tabBarShown ? nil : top
    }

    /// 토스트 아래 끝 ~ 화면 아래 끝 (순수 계산): 앱 공통 규칙 자리와 `minBottom` 중 높은 쪽.
    /// 탭 바가 덮는 높이 — 키보드가 올라와 탭 바를 가리면(화면 아래 끝이 탭 바 위 끝보다 위) 탭 바 없음.
    static func tabBarHeight(top: CGFloat?, screenBottom: CGFloat) -> CGFloat? {
        guard let top, top < screenBottom else { return nil }
        return screenBottom - top
    }

    @MainActor
    static func bottom(tabBarHeight: CGFloat?, minBottom: CGFloat?) -> CGFloat {
        max(Toast.bottomInset(tabBarHeight: tabBarHeight), minBottom ?? 0)
    }

    /// 키보드 위 자리: 키보드에 붙어 뜨는 띠 높이(`accessory`, 없으면 0) + 8 — 식단표 쓰는 중 규칙(요일 띠 · 체크 버튼 위 8)을
    /// 장보기도 같이 써요 (2026-12-14 장보기 휴대폰 피드백: 키보드 위 토스트가 목록 가운데 떠 보임).
    @MainActor
    static func keyboardGap(accessory: CGFloat = 0) -> CGFloat {
        accessory + Toast.tabBarGap
    }

    /// 토스트 아래 끝 ~ 화면(키보드가 있으면 키보드 위) 아래 끝 (순수 계산).
    /// 키보드가 탭 바를 가렸고(`keyboardUp`) 화면이 키보드 자리를 줬으면 그 자리, 아니면 `bottom(tabBarHeight:minBottom:)`.
    @MainActor
    static func bottom(tabBarHeight: CGFloat?, minBottom: CGFloat?, keyboardUp: Bool, keyboardBottom: CGFloat?) -> CGFloat {
        if keyboardUp, let keyboardBottom { return keyboardBottom }
        return bottom(tabBarHeight: tabBarHeight, minBottom: minBottom)
    }

    /// 키보드가 탭 바를 가렸는지: 탭 바 위 끝이 보이는 화면 아래 끝(키보드 위 끝)보다 아래.
    static func keyboardCoversTabBar(top: CGFloat?, screenBottom: CGFloat) -> Bool {
        guard let top else { return false }
        return top >= screenBottom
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
    /// - Parameters:
    ///   - tabBarTop: 탭 바(유리 배경) 위 끝의 화면 y (`.global`).
    ///   - tabBarHidden: 탭 화면이 탭 바를 숨겨 달라고 했는지 — 숨겼으면 아래에서 40 (토스트가 `tabBarShown`이면 빼고).
    func hostedToastLayer(tabBarTop: CGFloat?, tabBarHidden: Bool) -> some View {
        // 이 클로저는 SwiftUI가 그리기 전용 스레드에서 부르기도 해요. `@Sendable`이라 메인 전용 코드를 넣으면 컴파일이 안 돼요 —
        // 여기선 뷰만 만들고, 배치는 모두 그 뷰의 `body`(늘 메인)에서 해요.
        overlayPreferenceValue(HostedToastKey.self) { @Sendable toast in
            HostedToastOverlay(toast: toast, tabBarTop: tabBarTop, tabBarHidden: tabBarHidden)
        }
    }
}

/// `hostedToastLayer`가 그리는 토스트 한 층. 만들기는 어느 스레드에서나, `body`는 메인에서만.
private nonisolated struct HostedToastOverlay: View {
    let toast: HostedToast?
    let tabBarTop: CGFloat?
    let tabBarHidden: Bool

    @MainActor var body: some View {
        GeometryReader { proxy in
            let screenBottom = proxy.frame(in: .global).maxY
            ZStack(alignment: .bottom) {
                if let toast {
                    Toast(message: toast.message, icon: toast.icon,
                          actionTitle: toast.actionTitle, action: toast.action)
                        .padding(.horizontal, DSSpacing.s5)
                        .padding(.bottom, HostedToast.bottom(
                            tabBarHeight: HostedToast.tabBarHeight(
                                top: HostedToast.tabBarTop(tabBarTop, hidden: tabBarHidden, tabBarShown: toast.tabBarShown),
                                screenBottom: screenBottom),
                            minBottom: toast.minBottom,
                            keyboardUp: HostedToast.keyboardCoversTabBar(top: tabBarTop, screenBottom: screenBottom),
                            keyboardBottom: toast.keyboardBottom))
                        .transition(HostedToast.transition(appearsInPlace: toast.appearsInPlace))
                        .id(toast.id)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(.snappy(duration: 0.25), value: toast)
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

/// 탭 화면이 앱 틀의 탭 바를 잠깐 숨겨 달라고 올리는 값 (식단표 "선택한 메뉴 보기" — Figma `1598:27304`에 탭 바가 없어요).
struct AppTabBarHiddenKey: PreferenceKey {
    static var defaultValue: Bool { false }
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
