import Testing
import Foundation
import CoreGraphics
import UIKit
import SwiftUI
@testable import Fridge

@MainActor
@Suite("Kitchen night scene")
struct KitchenNightTests {
    private func makeGuide(_ name: String, firstVisitDone: Bool = true) throws -> KitchenGuide {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let store = FairyGuideStore(defaults: defaults)
        store.isFirstVisitComplete = firstVisitDone
        return KitchenGuide(store: store)
    }

    @Test("조명을 누르면 밤 + \"쉿, 불 껐어요\", 다시 누르면 낮 + \"다시 밝아졌어요!\"")
    func toggleSaysLines() throws {
        let guide = try makeGuide("KitchenNightTests.toggle")
        guide.enter(.appLaunch, animated: false)
        #expect(!guide.isNight)
        guide.toggleLight(animated: false)
        #expect(guide.isNight)
        #expect(guide.speech.message == FairyLines.lightsOff)
        guide.toggleLight(animated: false)
        #expect(!guide.isNight)
        #expect(guide.speech.message == FairyLines.lightsOn)
    }

    @Test("새로 들어오면 낮이에요. 시트를 닫는 것은 새로 들어온 게 아니라 밤이 그대로예요")
    func newVisitResetsNight() throws {
        let guide = try makeGuide("KitchenNightTests.reset")
        guide.enter(.appLaunch, animated: false)
        guide.toggleLight(animated: false)
        guide.enter(.sheetClosed, animated: false)
        #expect(guide.isNight)
        guide.enter(.returnFromOtherTab, animated: false)
        #expect(!guide.isNight)
        guide.toggleLight(animated: false)
        guide.enter(.returnFromBackground, animated: false)
        #expect(!guide.isNight)
    }

    @Test("앱을 다시 켜면 낮이에요")
    func relaunchIsDay() throws {
        let guide = try makeGuide("KitchenNightTests.relaunch")
        guide.toggleLight(animated: false)
        let relaunched = try makeGuide("KitchenNightTests.relaunch")
        #expect(!relaunched.isNight)
    }

    @Test("첫 방문 중에는 밤이 되어도 멘트는 그대로예요 (임시)")
    func firstVisitKeepsLine() throws {
        let guide = try makeGuide("KitchenNightTests.first", firstVisitDone: false)
        guide.enter(.appLaunch, animated: false)
        guide.toggleLight(animated: false)
        #expect(guide.isNight)
        #expect(guide.speech.message == FairyLines.firstVisit)
    }

    @Test("전등을 누르면 조명이에요")
    func pendantHitArea() {
        let area = KitchenArea.pendant
        #expect(KitchenHitMap.destination(at: CGPoint(x: area.rect.midX, y: area.rect.midY)) == .light)
        #expect(KitchenHitMap.destination(at: CGPoint(x: 760, y: 150)) == .light)
    }

    @Test("밤 조각은 낮 조각과 같은 자리 · 크기예요 (위 찬장은 밤 그림 크기)")
    func nightPiecesAlign() {
        for piece in KitchenLayer.pieces {
            guard let night = piece.night else { continue }
            if piece.asset == "kitchen_cabinet_upper" { continue }
            #expect(night.frame == piece.frame, "\(piece.asset)")
        }
    }

    @Test("밤 Lottie는 냉장고 · 토스터 · 후추만 바꿔요 (장바구니 · 전등은 그대로)")
    func nightMotions() {
        #expect(KitchenMotion.fridge.nightResourceName == "Motion_fridge_dark")
        #expect(KitchenMotion.toaster.nightResourceName == "Motion_toaster_dark")
        #expect(KitchenMotion.pepper.nightResourceName == "Motion_pepper_dark")
        #expect(KitchenMotion.basket.nightResourceName == nil)
        #expect(KitchenMotion.pendant.nightResourceName == nil)
    }

    @Test("서랍 테두리는 낮 · 밤 Lottie의 냉장고 몸통(`Fridge shape`) 색 그대로예요 (밤 = dark JSON #DBBD1E)",
          arguments: [false, true])
    func drawerOutlineMatchesFridgeBody(isNight: Bool) throws {
        let name = isNight ? try #require(KitchenMotion.fridge.nightResourceName) : KitchenMotion.fridge.resourceName
        let url = try #require(Bundle.main.url(forResource: name, withExtension: "json"))
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let layers = try #require(json["layers"] as? [[String: Any]])
        let body = try #require(Self.group(named: "Fridge shape", in: layers.flatMap { $0["shapes"] as? [[String: Any]] ?? [] }))
        let fill = try #require(Self.firstFill(in: body["it"] as? [[String: Any]] ?? []))
        let expected = fill.map { Int(($0 * 255).rounded()) }

        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        #expect(UIColor(KitchenDrawerSlide.outlineColor(isNight: isNight)).getRed(&r, green: &g, blue: &b, alpha: &a))
        let actual = [r, g, b].map { Int(($0 * 255).rounded()) }
        #expect(actual == expected)
        #expect(expected == (isNight ? [0xDB, 0xBD, 0x1E] : [0xFF, 0xDD, 0x34]))
    }

    /// Lottie 모양 안에서 이름이 `name`인 묶음(`gr`).
    private static func group(named name: String, in shapes: [[String: Any]]) -> [String: Any]? {
        for shape in shapes where shape["ty"] as? String == "gr" {
            if shape["nm"] as? String == name { return shape }
            if let found = group(named: name, in: shape["it"] as? [[String: Any]] ?? []) { return found }
        }
        return nil
    }

    /// Lottie 모양 안 첫 채우기(`fl`) 색 (0…1, sRGB).
    private static func firstFill(in shapes: [[String: Any]]) -> [Double]? {
        for shape in shapes {
            if shape["ty"] as? String == "fl",
               let k = (shape["c"] as? [String: Any])?["k"] as? [NSNumber] {
                return k.prefix(3).map(\.doubleValue)
            }
            if let items = shape["it"] as? [[String: Any]], let found = firstFill(in: items) { return found }
        }
        return nil
    }
}
