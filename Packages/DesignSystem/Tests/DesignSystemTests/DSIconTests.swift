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
