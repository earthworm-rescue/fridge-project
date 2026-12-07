import SwiftUI
import UIKit

/// 내비 바를 숨긴(`toolbar(.hidden, for: .navigationBar)`) push 화면에서도 왼쪽 끝 쓸어 뒤로 가기가 되게 해요.
/// 이 화면이 보이는 동안만 `interactivePopGestureRecognizer`의 delegate를 맡고, 사라지면 원래 delegate로 돌려놔요
/// (다른 화면의 동작은 그대로). 뿌리 화면에서는 시작하지 않아요.
struct InteractivePopEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private weak var navigation: UINavigationController?
        private weak var previousDelegate: (any UIGestureRecognizerDelegate)?
        private var installed = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !installed, let navigation = navigationController,
                  let pop = navigation.interactivePopGestureRecognizer else { return }
            self.navigation = navigation
            previousDelegate = pop.delegate
            pop.delegate = self
            pop.isEnabled = true
            installed = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard installed, let pop = navigation?.interactivePopGestureRecognizer else { return }
            pop.delegate = previousDelegate
            installed = false
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigation?.viewControllers.count ?? 0) > 1
        }
    }
}
