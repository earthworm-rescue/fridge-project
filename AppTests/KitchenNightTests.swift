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
    @Test("밤에는 전등 Lottie를 옮겨 갓 꼭지가 흔들리는 불빛 축과 같은 자리예요 (`Illust_v2_dark` 갓 위 끝 156.37)")
    func nightPendantShadeMeetsLightApex() {
        let night = KitchenMotion.pendant.nightFrame
        let shadeTop = CGPoint(x: night.minX + KitchenMotion.pendantShadeTop.x,
                               y: night.minY + KitchenMotion.pendantShadeTop.y)
        #expect(abs(shadeTop.x - KitchenNightLight.pivot.x) < 0.001)
        #expect(abs(shadeTop.y - KitchenNightLight.pivot.y) < 0.001)
        // 낮 자리에서 20pt 위로 (밤 그림의 전등 묶음 y −20).
        #expect(abs(night.minY - (KitchenMotion.pendant.frame.minY - 20)) < 0.01)
        #expect(abs(night.minX - KitchenMotion.pendant.frame.minX) < 1)
        // 낮은 그대로, 다른 움직임도 그대로.
        for motion in KitchenMotion.allCases where motion != .pendant {
            #expect(motion.nightFrame == motion.frame)
        }
    }

    @Test("`pendantShadeTop`은 Lottie 파일의 갓 회전 축과 같아요")
    func pendantShadeTopMatchesLottie() throws {
        let url = try #require(Bundle.main.url(forResource: KitchenMotion.pendant.resourceName, withExtension: "json"))
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let layers = try #require(json["layers"] as? [[String: Any]])
        let lamp = try #require(layers.first { $0["nm"] as? String == "Pendant lamp" })
        let lampIndex = try #require(lamp["ind"] as? Int)
        // 갓 = `Pendant lamp`의 자식 중 회전 키프레임이 있는 `Union`.
        let shade = try #require(layers.first {
            $0["nm"] as? String == "Union" && $0["parent"] as? Int == lampIndex
                && (($0["ks"] as? [String: Any])?["r"] as? [String: Any])?["a"] as? Int == 1
        })
        func point(_ layer: [String: Any], _ key: String) throws -> CGPoint {
            let ks = try #require(layer["ks"] as? [String: Any])
            let value = try #require((ks[key] as? [String: Any])?["k"] as? [Double])
            return CGPoint(x: value[0], y: value[1])
        }
        let lampPosition = try point(lamp, "p")
        let shadePosition = try point(shade, "p")
        #expect(abs(lampPosition.x + shadePosition.x - KitchenMotion.pendantShadeTop.x) < 0.01)
        #expect(abs(lampPosition.y + shadePosition.y - KitchenMotion.pendantShadeTop.y) < 0.01)
    }

    @Test("갓 Lottie와 흔들리는 불빛은 같은 시계예요: 한 바퀴 시간 · 회전 키프레임이 같고, 진행값은 시계에서 바로 나와요")
    func pendantAndLightShareOneTimeline() throws {
        let url = try #require(Bundle.main.url(forResource: KitchenMotion.pendant.resourceName, withExtension: "json"))
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let frameRate = try #require(json["fr"] as? Double)
        let start = try #require(json["ip"] as? Double)
        let end = try #require(json["op"] as? Double)
        let frames = end - start
        #expect(abs(frames / frameRate - KitchenNightLight.cycle) < 0.0001)

        // 갓(`Union`, 회전 키프레임 있음)의 키프레임 = 불빛 키프레임 (진행값 0–1, 도).
        let layers = try #require(json["layers"] as? [[String: Any]])
        let lamp = try #require(layers.first { $0["nm"] as? String == "Pendant lamp" })
        let shade = try #require(layers.first {
            $0["nm"] as? String == "Union" && $0["parent"] as? Int == lamp["ind"] as? Int
                && (($0["ks"] as? [String: Any])?["r"] as? [String: Any])?["a"] as? Int == 1
        })
        let rotation = try #require((shade["ks"] as? [String: Any])?["r"] as? [String: Any])
        let keys = try #require(rotation["k"] as? [[String: Any]])
        let lottieKeys = try keys.map { key -> (Double, Double) in
            let time = try #require(key["t"] as? Double)
            let value = try #require((key["s"] as? [Double])?.first)
            return ((time - start) / frames, value)
        }
        let lightKeys = KitchenNightLight.keyframes.filter { $0.time < 1 }
        #expect(lottieKeys.count >= lightKeys.count)
        for (lottie, light) in zip(lottieKeys, lightKeys) {
            #expect(abs(lottie.0 - light.time) < 0.0001)
            #expect(abs(lottie.1 - light.angle) < 0.0001)
        }

        // 같은 경과 시간 → Lottie 진행값과 불빛 각도가 같은 순간을 가리켜요.
        #expect(KitchenNightLight.pendantProgress(at: 0) == 0)
        #expect(abs(KitchenNightLight.pendantProgress(at: 0.64) - 0.32) < 0.0001)
        #expect(abs(KitchenNightLight.pendantProgress(at: 2.64) - 0.32) < 0.0001)
        // Lottie 0.32초(19.2프레임) = 갓 6°.
        #expect(abs(KitchenNightLight.pendantProgress(at: 0.32) - 0.16) < 0.0001)
        #expect(abs(KitchenNightLight.angle(at: 0.32) - 6) < 0.0001)
        #expect(abs(KitchenNightLight.angle(at: 2.32) - 6) < 0.0001)
    }

    @Test("바닥 불빛은 원뿔과 같은 각도에서 498.19 × sin θ만큼 옆으로 밀려요 (Figma 키프레임 값)")
    func floorLightSlidesWithCone() {
        // 코드 각도는 시계 방향 + (Figma 각도의 반대). Figma −6° = 코드 +6°.
        #expect(abs(KitchenNightLight.floorLightOffset(angle: 6) - -52.07) < 0.01)
        #expect(abs(KitchenNightLight.floorLightOffset(angle: -8) - 69.33) < 0.01)
        #expect(abs(KitchenNightLight.floorLightOffset(angle: 4.8) - -41.69) < 0.01)
        #expect(abs(KitchenNightLight.floorLightOffset(angle: -2.6) - 22.60) < 0.01)
        #expect(KitchenNightLight.floorLightOffset(angle: 0) == 0)
        // 흔들림 키프레임 순간 (2.0초 반복): 0.32초 −52.07, 0.59초 +69.33.
        #expect(abs(KitchenNightLight.floorLightOffset(angle: KitchenNightLight.angle(at: 0.32)) - -52.07) < 0.01)
        #expect(abs(KitchenNightLight.floorLightOffset(angle: KitchenNightLight.angle(at: 0.59)) - 69.33) < 0.01)
    }

    @Test("늘린 원뿔은 흔들려도 바닥 선까지 닿아요: 바닥 불빛 양 끝 바로 위가 늘 빛 안이에요",
          arguments: [0.0, 6, -8, 4.8, -2.6, 1.2])
    func extendedConeReachesFloor(angle: Double) {
        let swing = KitchenNightLight.rotation(angle)
        let mask = KitchenNightLight.maskPath.applying(swing)
        let beam = KitchenNightLight.beamPath.applying(swing)
        let floor = KitchenNightLight.floorLight.frame
        let dx = KitchenNightLight.floorLightOffset(angle: angle)
        let y = KitchenNightLight.clip.maxY - 2
        // 바닥 불빛 띠의 양 끝(밀린 자리)에서 안쪽으로 16pt — 원뿔 옆 선 모양(손 그림 물결)만큼 여유를 둬요.
        for x in [floor.minX + dx + 16, floor.midX + dx, floor.maxX + dx - 16] {
            let point = CGPoint(x: x, y: y)
            #expect(mask.contains(point), "mask \(angle)° x \(x)")
            #expect(beam.contains(point), "beam \(angle)° x \(x)")
        }
        // 원뿔 꼭지 = 흔들림 축.
        #expect(abs(KitchenNightLight.triangle[0].x - KitchenNightLight.pivot.x) < 0.25)
        #expect(KitchenNightLight.triangle[1].y > KitchenNightLight.clip.maxY + 55)
    }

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
