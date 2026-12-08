import UIKit
import Observation

/// 밤 불빛 그림(PDF 벡터)을 미리 비트맵으로 그려 둔 것 — 첫 방문 밤 다가가기에서 써요 (명세 10-3, QA 2026-12-09).
///
/// 밤 다가가기는 밤 그림을 밤 → 낮으로 옅게 해요 (`KitchenIllustration.nightBlend`). 흔들리는 불빛(`KitchenNightLight`)은
/// 묶어 그리고(compositingGroup · 마스크 · 곱하기) 그 위에 불투명도를 바꾸는데, 그 안 그림이 벡터면 SwiftUI가 다가가기 첫
/// 프레임들에 그 PDF를 메인 스레드에서 다시 그려(`CGContextDrawPDFPage`) 0.11초씩 두 번 멈췄어요 — 다가가기가 툭 튀어요.
/// 그래서 1번이 보이는 동안 뒤 스레드에서 같은 크기 · 같은 배율의 비트맵으로 그려 두고, 옅게 하는 동안은 이 비트맵을 써요.
/// 모습은 SwiftUI가 그리는 것과 같아요 (같은 크기로 한 번 그린 그림).
@MainActor @Observable
final class KitchenPieceBitmaps {
    static let shared = KitchenPieceBitmaps()

    init() {}

    /// 그림 이름 → 비트맵. 다 그려야 한꺼번에 들어와요 (반만 바뀌지 않게).
    private(set) var images: [String: UIImage] = [:]
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var preparedScale: CGFloat?

    /// 그릴 것: 밤 불빛(`KitchenNightLight`) 안 그림 — 불빛 받은 가구 · 바닥 불빛.
    static var sources: [(asset: String, size: CGSize)] {
        [KitchenNightLight.litFurniture, KitchenNightLight.floorLight].map { ($0.asset, $0.frame.size) }
    }

    func image(_ asset: String) -> UIImage? { images[asset] }

    /// 뒤 스레드에서 그려 둬요. 이미 그렸거나 그리는 중이면 아무것도 안 해요.
    func prepare(scale: CGFloat) {
        guard preparedScale != scale else { return }
        preparedScale = scale
        task?.cancel()
        let sources = Self.sources.map { Source(asset: $0.asset, size: $0.size) }
        task = Task.detached(priority: .userInitiated) { [weak self] in
            var drawn: [String: UIImage] = [:]
            for source in sources {
                if Task.isCancelled { return }
                guard let image = Self.render(source.asset, size: source.size, scale: scale) else { continue }
                drawn[source.asset] = image
            }
            await MainActor.run { [drawn] in
                guard let self, !Task.isCancelled else { return }
                self.images = drawn
            }
        }
    }

    /// 다 썼어요 (첫 방문 밤이 끝남) — 메모리를 돌려줘요.
    func release() {
        task?.cancel()
        task = nil
        preparedScale = nil
        if !images.isEmpty { images = [:] }
    }

    private struct Source: Sendable {
        let asset: String
        let size: CGSize
    }

    nonisolated private static func render(_ asset: String, size: CGSize, scale: CGFloat) -> UIImage? {
        guard let source = UIImage(named: asset) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        // 비트맵은 픽셀 단위로 올림돼요 (763.44 → 763.67pt). 그림을 그 판에 꽉 채워 그려, 뷰가 원래 크기로 줄여 그릴 때
        // 그림 비율이 그대로이게 해요.
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            source.draw(in: context.format.bounds)
        }
        // 미리 풀어 둬요 — 그릴 때 다시 풀지 않게.
        return image.preparingForDisplay() ?? image
    }
}
