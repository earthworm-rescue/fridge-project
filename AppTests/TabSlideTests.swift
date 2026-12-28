import Testing
import Foundation
@testable import Fridge

struct TabSlideTests {
    @Test("다른 탭으로 가면 오른쪽에서 밀려 들어와요")
    func slidesFromTheRight() {
        #expect(TabSlideTuning.start(from: 0, to: 1, reduceMotion: false, followsTabDirection: false) == TabSlideTuning.distance)
        #expect(TabSlideTuning.start(from: 2, to: 0, reduceMotion: false, followsTabDirection: false) == TabSlideTuning.distance)
    }

    @Test("방향을 따르게 하면 왼쪽 탭은 왼쪽에서 들어와요")
    func followsDirection() {
        #expect(TabSlideTuning.start(from: 0, to: 2, reduceMotion: false, followsTabDirection: true) == TabSlideTuning.distance)
        #expect(TabSlideTuning.start(from: 2, to: 1, reduceMotion: false, followsTabDirection: true) == -TabSlideTuning.distance)
    }

    @Test("동작 줄이기거나 같은 탭이면 안 움직여요")
    func staysStill() {
        #expect(TabSlideTuning.start(from: 0, to: 1, reduceMotion: true) == 0)
        #expect(TabSlideTuning.start(from: 1, to: 1, reduceMotion: false) == 0)
    }
}
