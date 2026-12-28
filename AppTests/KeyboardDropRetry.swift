import Foundation
import Testing
import UIKit

/// iOS가 키보드 연결을 스스로 끊어 입력 칸의 포커스를 뺏은 경우에만 그 테스트를 처음부터 다시 해요.
///
/// 시뮬레이터가 키보드가 뜨는 사이 5초 넘게 멈추면 iOS 키보드 쪽(InputUI)이 앱을 기다리다 연결을 끊고
/// (`timed out with … assertions remaining, disconnecting`), UIKit이 직접 `resignFirstResponder`를 불러요.
/// 앱은 키보드가 내려갔을 때처럼 저장하고 닫아요 — 맞는 동작이지만 이어서 쓰는 걸 보는 테스트는 볼 수가 없어요.
/// 포커스를 놓은 곳이 정확히 그 UIKit 함수일 때만이에요. 앱이 놓은 것 · 다른 까닭의 실패는 그대로 실패해요.
struct KeyboardDropRetry: SuiteTrait, TestTrait, TestScoping {
    static let attempts = 3
    let isRecursive = true

    func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
        for _ in 0..<Self.attempts {
            let watch = DropWatch()
            defer { watch.stop() }
            try await withKnownIssue("iOS가 키보드 연결을 끊었어요 — 처음부터 다시 해요", isIntermittent: true) {
                try await function()
            } matching: { _ in watch.spoilsIssue() }
            guard watch.spoiled else { return }
        }
        Issue.record("iOS가 키보드 연결을 \(Self.attempts)번 끊어서 확인하지 못했어요")
    }
}

extension Trait where Self == KeyboardDropRetry {
    static var retriesKeyboardDrop: Self { Self() }
}

private final class DropWatch: @unchecked Sendable {
    private let lock = NSLock()
    private var dropped = false
    private var hasSpoiledIssue = false
    private var token: (any NSObjectProtocol)?

    init() {
        token = NotificationCenter.default.addObserver(forName: UITextField.textDidEndEditingNotification, object: nil, queue: nil) { [weak self] _ in
            guard Thread.callStackSymbols.contains(where: { $0.contains("_UIRemoteKeyboards queue_failedConnection:") }) else { return }
            self?.lock.withLock { self?.dropped = true }
        }
    }

    func stop() { token.map(NotificationCenter.default.removeObserver) }

    /// 끊긴 뒤에 생긴 실패인지.
    func spoilsIssue() -> Bool {
        lock.withLock {
            if dropped { hasSpoiledIssue = true }
            return dropped
        }
    }

    var spoiled: Bool { lock.withLock { hasSpoiledIssue } }
}
