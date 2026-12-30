import Testing
import UIKit
@testable import Fridge

@MainActor
@Suite("Kitchen noise")
struct KitchenNoiseTests {
    private typealias Timeline = KitchenNoiseTimeline

    private func isClose(_ a: Double, _ b: Double, _ tolerance: Double = 0.0005) -> Bool { abs(a - b) <= tolerance }

    // MARK: 시간표

    @Test("A는 Figma 시각마다 Figma 값이에요", arguments: [
        (0.0, 0.0), (0.5, 0), (0.998, 0), (1.001, 1), (1.1, 1), (1.157, 1), (1.902, 0.018), (1.994, 0), (2.0, 1), (3.199, 1),
    ])
    func levelsOfA(time: Double, opacity: Double) {
        #expect(isClose(Timeline.levels(at: time).a, opacity))
    }

    @Test("B는 Figma 시각마다 Figma 값이에요", arguments: [
        (0.0, 0.0), (0.063, 1), (0.360, 0.018), (0.397, 0), (1.0, 0), (2.5, 0), (3.199, 0),
    ])
    func levelsOfB(time: Double, opacity: Double) {
        #expect(isClose(Timeline.levels(at: time).b, opacity))
    }

    @Test("구간 가운데는 절반, 1/4 지점은 cubic-bezier(0.5, 0, 0.5, 1) 값이에요")
    func easing() {
        #expect(isClose(Timeline.levels(at: 0.0315).b, 0.5, 0.002))
        // x(t) = 1.5t − 1.5t² + t³ = 0.25 → t ≈ 0.2020, y = 3t² − 2t³ ≈ 0.1059
        #expect(isClose(Timeline.levels(at: 0.063 / 4).b, 0.1059, 0.001))
    }

    @Test("3.2초마다 처음부터 되풀이해요")
    func loops() {
        #expect(Timeline.duration == 3.2)
        #expect(Timeline.levels(at: 3.2) == .none)
        for time in [0.03, 0.2, 1.1, 1.5, 2.6] {
            let first = Timeline.levels(at: time), third = Timeline.levels(at: time + 6.4)
            #expect(isClose(first.a, third.a) && isClose(first.b, third.b))
        }
    }

    @Test("Core Animation도 같은 시간표를 써요")
    func animationMatchesTable() throws {
        for keys in [Timeline.a, Timeline.b] {
            let animation = Timeline.animation(keys)
            let times = try #require(animation.keyTimes).map(\.doubleValue)
            #expect(animation.values as? [Double] == keys.map(\.opacity))
            #expect(times.first == 0 && times.last == 1 && times == times.sorted())
            #expect(zip(times, keys).allSatisfy { isClose($0 * 3.2, $1.time) })
            #expect(animation.timingFunctions?.count == keys.count - 1)
            #expect(animation.duration == 3.2 && animation.repeatCount == .infinity)
            #expect(!animation.isRemovedOnCompletion)
        }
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

    @Test("동작 줄이기는 A 1 · B 0에 멈춰 있어요")
    func reduceMotion() {
        #expect(KitchenNoiseState(reduceMotion: true).playback == .still(.init(a: 1, b: 0)))
        #expect(KitchenNoiseState(reduceMotion: true, isCovered: true).playback == .still(.init(a: 1, b: 0)))
    }

    @Test("시트가 덮거나 백그라운드면 멈춰요")
    func pauses() {
        #expect(KitchenNoiseState(isCovered: true).playback == .paused)
        #expect(KitchenNoiseState(isInBackground: true).playback == .paused)
    }

    @Test("`-kitchenNoiseFreeze`는 그 시각에 멈춰요")
    func freeze() {
        #expect(KitchenNoiseState(frozenAt: 1.1).playback == .still(Timeline.levels(at: 1.1)))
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

    private func isLooping(_ player: KitchenNoisePlayer) -> [Bool] {
        [player.a, player.b].map { $0.texture.animation(forKey: KitchenNoiseUIView.loopKey) != nil }
    }

    @Test("덮이면 그 순간에 멈추고, 다시 보이면 이어서 움직여요")
    func pausesAndResumes() throws {
        let clock = Clock()
        let player = try makePlayer(clock)
        player.apply(KitchenNoiseState())
        #expect(isLooping(player) == [true, true])

        clock.time += 1.5
        player.apply(KitchenNoiseState(isCovered: true))
        #expect(isLooping(player) == [false, false])
        #expect(isClose(player.phase, 1.5))
        #expect(isClose(Double(player.a.texture.opacity), Timeline.levels(at: 1.5).a))

        clock.time += 10
        #expect(isClose(player.phase, 1.5))
        player.apply(KitchenNoiseState())
        #expect(isLooping(player) == [true, true])
        clock.time += 0.5
        #expect(isClose(player.phase, 2.0))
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
            for view in [player.a, player.b] {
                #expect(isClose(Double(view.fadeView.alpha), scene.chromeOpacity))
            }
            // 옅어지는 동안엔 하던 대로 움직이고, 다 사라지면 멈춰요.
            #expect(isLooping(player) == [scene.chromeOpacity > 0, scene.chromeOpacity > 0])
            if scene.showsCloseup { #expect(player.a.fadeView.alpha == 0) }
        }
    }

    @Test("첫 방문 장면이 시트 뒤에서 끝나면 툭 나타나지 않고, 시트를 닫을 때 처음(투명)부터 시작해요")
    func returnsWithoutPopping() throws {
        let clock = Clock()
        let player = try makePlayer(clock)
        player.apply(KitchenNoiseState())
        clock.time += 2.5
        player.apply(KitchenNoiseState(chromeOpacity: 0, isCovered: true))
        player.apply(KitchenNoiseState(isCovered: true))
        #expect(player.phase == 0 && isLooping(player) == [false, false])
        #expect(player.a.fadeView.alpha == 1)
        #expect(player.a.texture.opacity == 0 && player.b.texture.opacity == 0)
        player.apply(KitchenNoiseState())
        #expect(player.phase == 0 && isLooping(player) == [true, true])
    }

    @Test("동작 줄이기는 다가가기가 없어 안내 카드처럼 그대로 있어요")
    func reduceMotionKeepsNoiseInFirstVisit() {
        let scene = FirstVisitDoorTimeline.frame(at: 0.3, reduceMotion: true)
        let state = KitchenNoiseState(reduceMotion: true, chromeOpacity: scene.chromeOpacity)
        #expect(state.opacity == 1 && state.playback == .still(.reducedMotion))
    }

    @Test("밤 첫 방문에는 다가가는 내내 노이즈가 없어요")
    func nightFirstVisit() {
        for time in [0, 0.1, 0.3, 0.6, 1.5] {
            let scene = FirstVisitDoorTimeline.frame(at: time)
            #expect(KitchenNoiseState(isNight: true, chromeOpacity: scene.chromeOpacity).opacity == 0)
        }
    }

    @Test("동작 줄이기로 바뀌면 멈춘 모습, 밤이면 바로 없어져요")
    func reduceMotionPlayer() throws {
        let player = try makePlayer(Clock())
        player.apply(KitchenNoiseState())
        player.apply(KitchenNoiseState(reduceMotion: true))
        #expect(isLooping(player) == [false, false])
        #expect(player.a.texture.opacity == 1 && player.b.texture.opacity == 0)
        player.apply(KitchenNoiseState(isNight: true, reduceMotion: true))
        #expect(player.a.fadeView.alpha == 0 && player.b.fadeView.alpha == 0)
    }

    @Test("그림이 준비되기 전엔 움직임이 없고, 준비되면 처음부터 시작해요")
    func waitsForImages() throws {
        let clock = Clock()
        let player = KitchenNoisePlayer(now: { clock.time })
        player.apply(KitchenNoiseState())
        #expect(isLooping(player) == [false, false])
        clock.time += 5
        player.show(try smallImages())
        #expect(isLooping(player) == [true, true])
        #expect(player.phase == 0)
    }

    @Test("누르기 · VoiceOver를 막지 않아요")
    func passive() {
        let view = KitchenNoiseUIView(keys: Timeline.a)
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
