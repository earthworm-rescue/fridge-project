import Testing
import UIKit
@testable import Fridge

@MainActor
@Suite("Kitchen noise")
struct KitchenNoiseTests {
    private typealias Timeline = KitchenNoiseTimeline

    private func isClose(_ a: Double, _ b: Double, _ tolerance: Double = 0.0005) -> Bool { abs(a - b) <= tolerance }

    // MARK: 번갈아 보이기

    @Test("A부터 같은 길이로 번갈아 보이고, 바뀌는 순간부터 새 그림이에요", arguments: [0.1, 0.4, 1.6])
    func alternates(hold: Double) {
        for step in 0..<200 {
            let expected: Timeline.Picture = step.isMultiple(of: 2) ? .a : .b
            for offset in [0, 0.25, 0.5, 0.999] {
                #expect(Timeline.picture(at: (Double(step) + offset) * hold, hold: hold) == expected)
            }
        }
        #expect(Timeline.cycle(hold: hold) == hold * 2)
    }

    @Test("Core Animation은 한 층의 그림을 섞지 않고 갈아 끼워요 — 두 장 다 · 빈 순간이 없어요", arguments: [0.1, 0.4, 1.6])
    func animationSwitchesOneLayer(hold: Double) throws {
        let images = try smallImages(), a = try #require(images.a.cgImage), b = try #require(images.b.cgImage)
        let animation = Timeline.animation(contents: [a, b], hold: hold)
        #expect(animation.keyPath == "contents")
        #expect(animation.calculationMode == .discrete)
        let values = try #require(animation.values)
        #expect(values.count == 2 && values[0] as AnyObject === a && values[1] as AnyObject === b)
        // 0 ~ 1을 빈틈없이 반씩.
        #expect(animation.keyTimes == [0, 0.5, 1])
        #expect(isClose(animation.duration, hold * 2) && animation.repeatCount == .infinity)
        #expect(!animation.isRemovedOnCompletion && !animation.autoreverses)
    }

    @Test("기본은 한 장에 0.4초, `-kitchenNoiseHold`로 바꿔요")
    func holdOption() {
        #expect(Timeline.defaultHold == 0.4)
        #if DEBUG
        #expect(DebugLaunchOptions.kitchenNoiseHold(from: "1.6") == 1.6)
        for text in [nil, "x", "0", "-1", "nan", "inf"] as [String?] {
            #expect(DebugLaunchOptions.kitchenNoiseHold(from: text) == nil)
        }
        #endif
    }

    // MARK: 언제 어떤 모습인지

    @Test("낮엔 움직이고 밤 · 카드가 다 사라진 첫 방문 장면엔 없어요")
    func dayOnly() {
        #expect(KitchenNoiseState().playback == .looping)
        #expect(KitchenNoiseState(isNight: true).playback == .hidden)
        #expect(KitchenNoiseState(chromeOpacity: 0).playback == .hidden)
        #expect(KitchenNoiseState(chromeOpacity: 0.5).playback == .looping)
        #expect(KitchenNoiseState(isNight: true, reduceMotion: true, frozenAt: 1.1).playback == .hidden)
    }

    @Test("동작 줄이기는 A에 멈춰 있어요")
    func reduceMotion() {
        #expect(KitchenNoiseState(reduceMotion: true).playback == .still(.a))
        #expect(KitchenNoiseState(reduceMotion: true, isCovered: true).playback == .still(.a))
    }

    @Test("시트가 덮거나 백그라운드면 멈춰요")
    func pauses() {
        #expect(KitchenNoiseState(isCovered: true).playback == .paused)
        #expect(KitchenNoiseState(isInBackground: true).playback == .paused)
    }

    @Test("`-kitchenNoiseFreeze`는 그 시각에 멈춰요")
    func freeze() {
        #expect(KitchenNoiseState(frozenAt: 0).playback == .still(.a))
        #expect(KitchenNoiseState(frozenAt: 0.4).playback == .still(.b))
        #expect(KitchenNoiseState(hold: 1.6, frozenAt: 0.4).playback == .still(.a))
        #if DEBUG
        #expect(DebugLaunchOptions.kitchenNoiseFreeze(from: "1.1") == 1.1)
        #expect(DebugLaunchOptions.kitchenNoiseFreeze(from: "0") == 0)
        for text in [nil, "x", "-1", "nan", "inf"] as [String?] {
            #expect(DebugLaunchOptions.kitchenNoiseFreeze(from: text) == nil)
        }
        #endif
    }

    @Test("낮 ↔ 밤이 바뀔 때만 옅어져요")
    func fades() {
        let day = KitchenNoiseState(), night = KitchenNoiseState(isNight: true)
        #expect(KitchenNoiseState.fades(from: day, to: night))
        #expect(KitchenNoiseState.fades(from: night, to: day))
        #expect(!KitchenNoiseState.fades(from: nil, to: day))
        #expect(!KitchenNoiseState.fades(from: day, to: KitchenNoiseState(isCovered: true)))
        #expect(!KitchenNoiseState.fades(from: day, to: KitchenNoiseState(chromeOpacity: 0.5)))
        #expect(!KitchenNoiseState.fades(from: KitchenNoiseState(reduceMotion: true),
                                         to: KitchenNoiseState(isNight: true, reduceMotion: true)))
    }

    // MARK: 재생

    @MainActor private final class Clock { var time: CFTimeInterval = 100 }

    private func smallImages() throws -> KitchenNoiseImages {
        let size = CGSize(width: 8, height: 8)
        return KitchenNoiseImages(a: try #require(KitchenNoiseImages.render("kitchen_noise_a", size: size, scale: 3)),
                                  b: try #require(KitchenNoiseImages.render("kitchen_noise_b", size: size, scale: 3)))
    }

    private func makePlayer(_ clock: Clock) throws -> KitchenNoisePlayer {
        let player = KitchenNoisePlayer(now: { clock.time })
        player.show(try smallImages())
        return player
    }

    private func isLooping(_ player: KitchenNoisePlayer) -> Bool {
        player.view.texture.animation(forKey: KitchenNoiseUIView.loopKey) != nil
    }

    /// 층에 지금 들어 있는 그림 (멈춰 있을 때 보이는 한 장).
    private func shows(_ image: UIImage, _ player: KitchenNoisePlayer) -> Bool {
        player.view.texture.contents as AnyObject === image.cgImage
    }

    @Test("층은 하나뿐이고 늘 불투명도 1이에요")
    func singleLayer() throws {
        let player = try makePlayer(Clock())
        player.apply(KitchenNoiseState())
        #expect(player.view.fadeView.layer.sublayers == [player.view.texture])
        #expect(player.view.texture.opacity == 1 && player.view.fadeView.alpha == 1)
    }

    @Test("덮이면 그 순간의 그림에 멈추고, 다시 보이면 이어서 움직여요")
    func pausesAndResumes() throws {
        let clock = Clock(), images = try smallImages()
        let player = KitchenNoisePlayer(now: { clock.time })
        player.show(images)
        player.apply(KitchenNoiseState())
        #expect(isLooping(player))

        clock.time += 1.3   // 0.8 + 0.5 → B
        player.apply(KitchenNoiseState(isCovered: true))
        #expect(!isLooping(player) && shows(images.b, player))
        #expect(isClose(player.phase, 0.5))
        clock.time += 10
        #expect(isClose(player.phase, 0.5))
        player.apply(KitchenNoiseState())
        #expect(isLooping(player))
        clock.time += 0.35   // 0.85 → 다음 바퀴 A
        #expect(isClose(player.phase, 0.05))
        player.apply(KitchenNoiseState(isInBackground: true))
        #expect(shows(images.a, player) && player.view.fadeView.alpha == 1)
    }

    @Test("첫 방문 다가가기에서 안내 카드와 똑같이 옅어지고, 클로즈업 전에 다 사라져요")
    func fadesWithCardInDoorScene() throws {
        let clock = Clock()
        let player = try makePlayer(clock)
        player.apply(KitchenNoiseState())
        clock.time += 2.1
        for time in [0, 0.05, 0.15, 0.25, 0.3, 0.45, 0.6, 1.5] {
            let scene = FirstVisitDoorTimeline.frame(at: time)
            player.apply(KitchenNoiseState(chromeOpacity: scene.chromeOpacity))
            #expect(isClose(Double(player.view.fadeView.alpha), scene.chromeOpacity))
            // 옅어지는 동안엔 하던 대로 번갈아 보이고, 다 사라지면 멈춰요.
            #expect(isLooping(player) == (scene.chromeOpacity > 0))
            if scene.showsCloseup { #expect(player.view.fadeView.alpha == 0) }
        }
    }

    @Test("첫 방문 장면이 시트 뒤에서 끝나면 안내 카드처럼 시트 뒤에 이미 있어요")
    func returnsBehindSheet() throws {
        let clock = Clock(), images = try smallImages()
        let player = KitchenNoisePlayer(now: { clock.time })
        player.show(images)
        player.apply(KitchenNoiseState())
        clock.time += 2.5
        player.apply(KitchenNoiseState(chromeOpacity: 0, isCovered: true))
        #expect(player.view.fadeView.alpha == 0)
        player.apply(KitchenNoiseState(isCovered: true))
        #expect(player.view.fadeView.alpha == 1 && shows(images.a, player) && !isLooping(player))
        player.apply(KitchenNoiseState())
        #expect(player.phase == 0 && isLooping(player))
    }

    @Test("동작 줄이기는 다가가기가 없어 안내 카드처럼 그대로 있어요")
    func reduceMotionKeepsNoiseInFirstVisit() {
        let scene = FirstVisitDoorTimeline.frame(at: 0.3, reduceMotion: true)
        let state = KitchenNoiseState(reduceMotion: true, chromeOpacity: scene.chromeOpacity)
        #expect(state.opacity == 1 && state.playback == .still(.a))
    }

    @Test("밤 첫 방문에는 다가가는 내내 노이즈가 없어요")
    func nightFirstVisit() {
        for time in [0, 0.1, 0.3, 0.6, 1.5] {
            let scene = FirstVisitDoorTimeline.frame(at: time)
            #expect(KitchenNoiseState(isNight: true, chromeOpacity: scene.chromeOpacity).opacity == 0)
        }
    }

    @Test("동작 줄이기로 바뀌면 A로 멈추고, 밤이면 바로 없어져요")
    func reduceMotionPlayer() throws {
        let clock = Clock(), images = try smallImages()
        let player = KitchenNoisePlayer(now: { clock.time })
        player.show(images)
        player.apply(KitchenNoiseState())
        clock.time += 0.5
        player.apply(KitchenNoiseState(reduceMotion: true))
        #expect(!isLooping(player) && shows(images.a, player))
        player.apply(KitchenNoiseState(isNight: true, reduceMotion: true))
        #expect(player.view.fadeView.alpha == 0)
    }

    @Test("그림이 준비되면 A부터 시작해요")
    func waitsForImages() throws {
        let clock = Clock()
        let player = KitchenNoisePlayer(now: { clock.time })
        player.apply(KitchenNoiseState())
        #expect(!isLooping(player) && player.view.texture.contents == nil)
        clock.time += 5
        player.show(try smallImages())
        #expect(isLooping(player) && player.phase == 0)
    }

    @Test("누르기 · VoiceOver를 막지 않아요")
    func passive() {
        let view = KitchenNoiseUIView()
        view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        #expect(view.hitTest(CGPoint(x: 50, y: 50), with: nil) == nil)
        #expect(view.accessibilityElementsHidden && !view.isAccessibilityElement)
    }

    // MARK: 그림

    @Test("화면 픽셀 크기 그대로, 불투명하게 풀어요", arguments: [
        (CGSize(width: 375, height: 667), 2.0), (CGSize(width: 402, height: 874), 3.0), (CGSize(width: 440, height: 956), 3.0),
    ])
    func rendersScreenPixels(size: CGSize, scale: Double) throws {
        for name in [KitchenNoiseImages.assetNames.a, KitchenNoiseImages.assetNames.b] {
            let image = try #require(KitchenNoiseImages.render(name, size: size, scale: scale))
            let picture = try #require(image.cgImage)
            #expect(picture.width == Int(size.width * scale) && picture.height == Int(size.height * scale))
            #expect(image.size == size)
            #expect(picture.alphaInfo == .noneSkipFirst)
        }
    }

    @Test("그림 가운데를 화면 가운데에 픽셀 그대로 맞춰요 (402×874 = 왼쪽 29 · 위 63부터)")
    func centersPattern() throws {
        // 시뮬레이터 배율의 그림이 실려 있으니 그 배율로 봐요.
        let scale = try #require(UIImage(named: "kitchen_noise_a")).scale
        for name in [KitchenNoiseImages.assetNames.a, KitchenNoiseImages.assetNames.b] {
            let whole = try #require(KitchenNoiseImages.render(name, size: CGSize(width: 460, height: 1000), scale: scale)?.cgImage)
            let screen = try #require(KitchenNoiseImages.render(name, size: CGSize(width: 402, height: 874), scale: scale)?.cgImage)
            let left = Int(29 * scale), top = Int(63 * scale), bytes = screen.width * 4
            let wholeData = try #require(whole.dataProvider?.data as Data?), screenData = try #require(screen.dataProvider?.data as Data?)
            let isSame = (0..<screen.height).allSatisfy { row in
                let from = (row + top) * whole.bytesPerRow + left * 4, to = row * screen.bytesPerRow
                return wholeData[from..<from + bytes] == screenData[to..<to + bytes]
            }
            #expect(isSame)
        }
    }

    @Test("그림보다 큰 화면은 가운데 한 장부터 이어 붙여 다 덮어요")
    func tilesLargerScreens() {
        #expect(KitchenNoiseImages.tileStarts(length: 1206, tile: 1380) == [-87])
        #expect(KitchenNoiseImages.tileStarts(length: 1380, tile: 1380) == [0])
        #expect(KitchenNoiseImages.tileStarts(length: 1500, tile: 1380) == [-1320, 60, 1440])
    }
}
