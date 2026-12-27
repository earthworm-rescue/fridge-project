import SwiftUI
import Testing
import UIKit
@testable import DesignSystem

@Suite("DSIcon — Figma 아이콘 그림")
struct DSIconTests {
    @Test("모든 아이콘 그림이 패키지 에셋에 있어요", arguments: DSIcon.allCases)
    func assetExists(icon: DSIcon) throws {
        let image = try #require(UIImage(named: icon.assetName, in: .module, with: nil))
        #expect(image.size == CGSize(width: icon.nativeSide, height: icon.nativeSide))
    }

    @Test("선 아이콘(Icon/stroke)은 템플릿, 그림(Icon/illust)은 원래 색", arguments: DSIcon.allCases)
    func renderingMode(icon: DSIcon) throws {
        let image = try #require(UIImage(named: icon.assetName, in: .module, with: nil))
        #expect(image.renderingMode == (icon.isTemplate ? .alwaysTemplate : .alwaysOriginal))
    }

    @Test("선택한 메뉴 보기 뒤로: Figma `Icon/stroke/arrow_curl_left` 그림이 따로 있어요 (arrow_curl 뒤집기 아님)")
    func arrowCurlLeft() throws {
        #expect(DSIcon.arrowCurlLeft.assetName == "icon_arrow_curl_left")
        #expect(DSIcon.arrowCurlLeft.isTemplate)
        #expect(DSIcon.arrowCurlLeft.nativeSide == DSSize.s6)
        let left = try #require(UIImage(named: DSIcon.arrowCurlLeft.assetName, in: .module, with: nil))
        let right = try #require(UIImage(named: DSIcon.arrowCurl.assetName, in: .module, with: nil))
        #expect(left.pngData() != right.pngData())
    }

    @Test("정리 얼럿 카드 화살표: Figma `Icon/stroke/arrow` 962:4250 — 24 선 아이콘, 동그라미 없음")
    func arrow() throws {
        #expect(DSIcon.arrow.assetName == "icon_arrow")
        #expect(DSIcon.arrow.isTemplate)
        #expect(DSIcon.arrow.nativeSide == DSSize.s6)
    }

    @Test("어두운 바탕의 change: 위 화살표만 흰색(icon/inverse)이고 아래 화살표 · 원래 그림은 그대로")
    @MainActor func changeOnInverse() throws {
        func pixels(_ view: some View) throws -> [[UInt8]] {
            let renderer = ImageRenderer(content: view.frame(width: 20, height: 20).background(DSColor.Background.inverse))
            renderer.scale = 3
            let image = try #require(renderer.cgImage)
            var data = [UInt8](repeating: 0, count: 60 * 60 * 4)
            let context = try #require(CGContext(data: &data, width: 60, height: 60, bitsPerComponent: 8, bytesPerRow: 240,
                                                 space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: 60, height: 60))
            return stride(from: 0, to: data.count, by: 4).map { Array(data[$0..<$0 + 3]) }
        }
        func whites(_ rows: ArraySlice<[UInt8]>) -> Int { rows.filter { $0.allSatisfy { $0 > 240 } }.count }
        let plain = try pixels(ItemIcon.icon(.change).view(symbolSize: 17))
        let toast = try pixels(ItemIcon.changeOnInverse.view(symbolSize: 17))
        #expect(whites(plain[...]) == 0)
        #expect(whites(toast[..<1800]) > 100 && whites(toast[1800...]) == 0) // 위 절반만 흰색
        #expect(plain[2100...] == toast[2100...]) // 아래 화살표는 그대로
    }

    @Test("Status Tag 톤 → Figma positive · caution · warning 그림")
    func statusTagIcons() {
        #expect(StatusTag.Tone.success.icon == .statusPositive)
        #expect(StatusTag.Tone.warning.icon == .statusCaution)
        #expect(StatusTag.Tone.danger.icon == .statusWarning)
    }

    @Test("요일 1–7 → Figma Badge 그림 (월 달 … 일 해), 그 밖은 없음")
    func weekdayIcons() {
        #expect(DSIcon.weekday(1) == .weekdayMon)
        #expect(DSIcon.weekday(2) == .weekdayTue)
        #expect(DSIcon.weekday(7) == .weekdaySun)
        #expect(DSIcon.weekday(0) == nil)
        #expect(DSIcon.weekday(8) == nil)
        #expect(!DSIcon.weekdayFri.isTemplate)
    }
}
