import SwiftUI
import UIKit

/// 시트를 칸 영역에서 아래로 당겨 닫을 수 있게 해요 (2026-12-07 사용자 결정 "좋아").
///
/// iOS 시트(`UISheetPresentationController`)는 자기가 지켜보는 스크롤 뷰가 맨 위일 때만 아래로 당기면
/// 시트를 끌어 내려 닫아요 — 목록 중간이면 그냥 스크롤돼요. 공간 시트는 머리 · 탭 아래에 가로 페이지가 있고
/// 그 안에 공간마다 세로 스크롤이 있어서, 시트가 어느 스크롤 뷰도 지켜보지 않았어요(칸 영역에서 당기면
/// 안 닫힘). 지금 페이지의 세로 스크롤을 공개 API `UIViewController.setContentScrollView(_:)`로
/// 알려 줘서, 시스템 시트 동작(맨 위에서만 · 손가락을 따라 내려오고 · 놓으면 닫힘/되돌아감)을 그대로 써요.
///
/// 페이지 세로 `ScrollView`의 내용 뒤(`background`)에 두고, 그 페이지가 지금 공간일 때만 알려요.
struct SheetContentScrollTracker: UIViewRepresentable {
    let isActive: Bool

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        guard isActive else { return }
        // 화면에 붙은 뒤에야 위쪽 스크롤 뷰 · 뷰 컨트롤러를 찾을 수 있어요.
        DispatchQueue.main.async { Self.attach(from: view) }
    }

    private static func attach(from view: UIView) {
        guard let scrollView = sequence(first: view.superview, next: { $0?.superview })
            .lazy.compactMap({ $0 as? UIScrollView }).first else { return }
        var responder: UIResponder? = view
        while let next = responder, !(next is UIViewController) { responder = next.next }
        // 가장 가까운 뷰 컨트롤러부터 시트로 띄운 맨 위 컨트롤러까지 모두 알려요
        // (SwiftUI `NavigationStack`이 안에 컨트롤러를 더 두기 때문).
        var controller = responder as? UIViewController
        while let current = controller {
            current.setContentScrollView(scrollView)
            controller = current.parent
        }
    }
}
