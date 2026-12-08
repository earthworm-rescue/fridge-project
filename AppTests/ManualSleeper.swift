import Foundation

/// 기다림을 테스트가 직접 끝내는 시계. 기다리는 시간들을 모아 두고 `fire`로 깨워요.
/// 취소된 기다림은 바로 빠져요 — `pending`에는 아직 살아 있는 시계만 남아요.
actor ManualSleeper {
    private var waiters: [(id: UUID, seconds: Double, continuation: CheckedContinuation<Void, Never>)] = []
    private var cancelled: Set<UUID> = []

    func sleep(_ seconds: Double) async throws {
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if cancelled.remove(id) != nil {
                    continuation.resume()
                } else {
                    waiters.append((id, seconds, continuation))
                }
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
        try Task.checkCancellation()
    }

    private func cancel(_ id: UUID) {
        if let index = waiters.firstIndex(where: { $0.id == id }) {
            waiters.remove(at: index).continuation.resume()
        } else {
            cancelled.insert(id)
        }
    }

    var pending: [Double] { waiters.map(\.seconds) }

    func fire(_ seconds: Double) {
        let ready = waiters.filter { $0.seconds == seconds }
        waiters.removeAll { $0.seconds == seconds }
        ready.forEach { $0.continuation.resume() }
    }
}
