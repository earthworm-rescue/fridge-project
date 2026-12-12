import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

/// 꺼진 Subtle · Plain 아이콘 버튼을 그려서 아이콘 픽셀이 `primitive/gray/300`(#CECECE)인지 봐요 (2026-12-12).
/// `TEST_RUNNER_DGRAY_SNAPSHOT_DIR`을 주면 그 폴더에 PNG도 남겨요.
@MainActor
@Suite("IconButton disabled render")
struct IconButtonDisabledRenderTests {
    @Test("꺼진 Subtle(bg/subtle 바탕) · Plain(흰 바탕) 아이콘 픽셀 = #CECECE, 투명도 없음", arguments: [IconButton.Style.subtle, .plain])
    func disabledIconPixel(style: IconButton.Style) throws {
        let view = IconButton(.plus, label: "추가", style: style) {}
            .disabled(true)
            .frame(width: 44, height: 44)
            .background(Color.white)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        let image = try #require(renderer.uiImage)
        let cg = try #require(image.cgImage)
        if let dir = ProcessInfo.processInfo.environment["DGRAY_SNAPSHOT_DIR"] {
            let name = style == .subtle ? "subtle" : "plain"
            try image.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("2026-12-12-dgray-\(name).png"))
        }
        // 가장 진한 픽셀 = 아이콘 색 (투명도가 있으면 바탕과 섞여 더 밝아져요)
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var darkest = 255
        for i in stride(from: 0, to: data.count, by: 4) { darkest = min(darkest, Int(data[i])) }
        #expect(abs(darkest - 0xCE) <= 2, "아이콘 픽셀 \(darkest)")
    }
}
