import Testing
import Foundation
import CoreGraphics
@testable import Fridge

@Suite("Kitchen illustration motions")
struct KitchenMotionTests {
    @Test("Figma 위치를 그림 좌표로 바꾼 사각형",
          arguments: [(KitchenMotion.fridge, CGRect(x: -9, y: 167, width: 272, height: 484)),
                      (.toaster, CGRect(x: 354, y: 269.54, width: 110, height: 126.92)),
                      (.pendant, CGRect(x: 702, y: 0, width: 120, height: 320)),
                      // 후추는 Figma 값이 이미 그림 좌표라 +476을 더하지 않아요.
                      (.pepper, CGRect(x: 301, y: 156, width: 60, height: 102))])
    func sceneFrames(motion: KitchenMotion, expected: CGRect) {
        #expect(motion.frame == expected)
    }

    @Test("좌표 차이는 아래 찬장 조각(Figma x −220.47 → 그림 x 255.53)과 같아요")
    func offsetMatchesLowerCabinet() throws {
        let cabinet = try #require(KitchenLayer.pieces.first { $0.asset == "kitchen_cabinet_lower" })
        #expect(abs(-220.47 + KitchenMotion.figmaToScene.width - cabinet.frame.minX) < 0.01)
    }

    @Test("냉장고 · 토스터 · 전등 Lottie는 꼭 앱 번들에 있어요", arguments: [KitchenMotion.fridge, .toaster, .pendant])
    func requiredFilesBundled(motion: KitchenMotion) {
        #expect(motion.isBundled())
    }

    @Test("번들에 있는 Lottie는 Figma 크기와 같아요 (없는 파일은 건너뜀 — 후추는 사용자가 내보낼 예정)",
          arguments: KitchenMotion.allCases)
    func bundledFile(motion: KitchenMotion) throws {
        guard let url = Bundle(for: BundleMarker.self).url(forResource: motion.resourceName, withExtension: "json")
                ?? Bundle.main.url(forResource: motion.resourceName, withExtension: "json") else {
            #expect(!motion.isBundled())
            return
        }
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        #expect((json["w"] as? NSNumber)?.doubleValue == Double(motion.figmaFrame.width.rounded()))
        #expect((json["h"] as? NSNumber)?.doubleValue == Double(motion.figmaFrame.height.rounded()))
    }

    @Test("Lottie가 대신 그리는 냉장고 조각(몸통 · 왼쪽 문)은 PDF로 그리지 않아요")
    func replacedPiecesAreNotDrawn() {
        let assets = Set(KitchenLayer.pieces.map(\.asset))
        for replaced in ["kitchen_fridge_body", "kitchen_fridge_left_door"] {
            #expect(!assets.contains(replaced))
        }
    }

    @Test("그리는 순서는 Figma 자식 순서 (냉장고 → 흔들리는 오른쪽 문 → 서랍 → 위 찬장 → 앞 배경 → 장바구니 → 토스터 → 양념 선반 → 후추 → 전등)")
    func drawingOrder() {
        #expect(KitchenLayer.drawingOrder.map(\.id) == [
            "kitchen_background", "kitchen_cabinet_lower", "Motion_fridge", "kitchen_fridge_right_door", "kitchen_freezer_drawer", "kitchen_cabinet_upper",
            "kitchen_background_front", "kitchen_basket", "Motion_toaster", "kitchen_seasoning_shelf", "Motion_pepper", "Motion_pendant",
        ])
    }

    @Test("양념 선반은 새 그림(1322:92940) 자리, 후추는 선반 위에 놓여요")
    func shelfAndPepperFrames() throws {
        let shelf = try #require(KitchenLayer.pieces.first { $0.asset == "kitchen_seasoning_shelf" })
        #expect(shelf.frame == CGRect(x: 259, y: 188, width: 375.37, height: 83.39))
        let pepper = KitchenMotion.pepper.frame
        #expect(shelf.frame.contains(CGPoint(x: pepper.midX, y: pepper.maxY - 1)))
        #expect(pepper.minY < shelf.frame.minY)
    }

    @Test("냉장고 눌림 부분은 냉장 · 냉동 누르는 영역을 덮어요")
    func fridgePressRegionsCoverHitAreas() throws {
        let motion = KitchenMotion.fridge
        for area in [KitchenArea.fridge, .freezer] {
            let region = try #require(motion.pressRegions[area])
            let scene = region.offsetBy(dx: motion.frame.minX, dy: motion.frame.minY)
            #expect(scene.contains(area.rect))
        }
        #expect(KitchenMotion.toaster.pressRegions.isEmpty)
        #expect(KitchenMotion.pendant.pressRegions.isEmpty)
        #expect(KitchenMotion.pepper.pressRegions.isEmpty)
    }
}

@Suite("Fridge door wobble")
struct KitchenDoorWobbleTests {
    let cycle = KitchenDoorWobble.cycle

    @Test("Motion_fridge와 같은 2.64초(159프레임 @60fps) 반복")
    func cycleMatchesLottie() {
        #expect(abs(cycle - 159.0 / 60.0) < 0.01)
    }

    @Test("Figma 키프레임: 0.07초까지 닫힘, 0.29초에 15°, 1.2초 뒤로는 닫힘")
    func figmaKeyframes() {
        #expect(KitchenDoorWobble.angle(at: 0) == 0)
        #expect(KitchenDoorWobble.angle(at: 0.02705 * cycle) == 0)
        #expect(abs(KitchenDoorWobble.angle(at: 0.12 * cycle) - 15) < 0.001)
        #expect(abs(KitchenDoorWobble.angle(at: 0.35 * cycle) - 15) < 0.001)
        #expect(KitchenDoorWobble.angle(at: 0.24 * cycle) == 0)
        for t in stride(from: 0.46, through: 0.99, by: 0.05) {
            #expect(KitchenDoorWobble.angle(at: t * cycle) == 0)
        }
    }

    @Test("각도는 0…15° 안이고 반복해도 같아요")
    func boundedAndPeriodic() {
        for step in 0..<264 {
            let t = Double(step) / 100
            let angle = KitchenDoorWobble.angle(at: t)
            #expect(angle >= -0.001 && angle <= 15.001)
            #expect(abs(angle - KitchenDoorWobble.angle(at: t + cycle * 3)) < 0.001)
        }
    }

    @Test("문 그림은 냉장 누르는 영역 위에 있어요")
    func doorOverFridgeHitArea() {
        let door = KitchenDoorWobble.doorFrame
        #expect(door.intersection(KitchenArea.fridge.rect).width > 120)
        #expect(door.intersection(KitchenArea.fridge.rect).height > 300)
    }
}

@Suite("Freezer drawer slide")
struct KitchenDrawerSlideTests {
    let cycle = KitchenDrawerSlide.cycle

    @Test("Figma 키프레임: 1.2초까지(문 차례) 멈춤, 1.41–1.49초 · 2.02–2.09초에 다 나옴, 2.41초 뒤 닫힘")
    func figmaKeyframes() {
        #expect(KitchenDrawerSlide.progress(at: 0) == 0)
        #expect(KitchenDrawerSlide.progress(at: 0.45 * cycle) == 0)
        #expect(abs(KitchenDrawerSlide.progress(at: 0.55 * cycle) - 1) < 0.001)
        #expect(abs(KitchenDrawerSlide.progress(at: 0.78 * cycle) - 1) < 0.001)
        #expect(KitchenDrawerSlide.progress(at: 0.66 * cycle) == 0)
        #expect(KitchenDrawerSlide.progress(at: 0.95 * cycle) == 0)
    }

    @Test("문 흔들림과 서랍은 같은 때 움직이지 않아요")
    func doorAndDrawerTakeTurns() {
        for step in 0..<264 {
            let t = Double(step) / 100
            #expect(KitchenDoorWobble.angle(at: t) == 0 || KitchenDrawerSlide.progress(at: t) == 0)
            let p = KitchenDrawerSlide.progress(at: t)
            #expect(p >= -0.001 && p <= 1.001)
        }
    }

    @Test("서랍 그림은 냉동 누르는 영역 위, Lottie 서랍 자리(그림 x 2.1, y 486.3)에 있어요")
    func drawerFrame() {
        let drawer = KitchenDrawerSlide.drawerFrame
        #expect(drawer.intersection(KitchenArea.freezer.rect).width > 240)
        #expect(drawer.intersection(KitchenArea.freezer.rect).height > 145)
        #expect(abs(drawer.minX - 2.1) < 1.5 && abs(drawer.minY - 486.3) < 1.5)
    }

    @Test("테두리는 멈춰 있을 땐 없고, 나오면 몸통 테두리 두께(3.5pt)까지")
    func outlineWidth() {
        #expect(KitchenDrawerSlide.outlineWidth(at: 0) == 0)
        #expect(KitchenDrawerSlide.outlineWidth(at: 0.1) > 0)
        #expect(KitchenDrawerSlide.outlineWidth(at: 0.25) == 3.5)
        #expect(KitchenDrawerSlide.outlineWidth(at: 1) == 3.5)
    }

    @Test("Lottie 안에서 숨기는 묶음 이름이 파일 속 이름과 같아요")
    func hiddenKeypathsExistInLottie() throws {
        let url = try #require(Bundle.main.url(forResource: KitchenMotion.fridge.resourceName, withExtension: "json"))
        let text = try String(contentsOf: url, encoding: .utf8)
        for keypath in [KitchenDoorWobble.lottieDoorKeypath, KitchenDrawerSlide.lottieDrawerKeypath] {
            let group = keypath.split(separator: ".")[1]
            #expect(text.contains("\"nm\":\"\(group)\"") || text.contains("\"nm\": \"\(group)\""))
        }
    }
}

private final class BundleMarker {}
