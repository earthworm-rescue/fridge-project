import Testing
import Foundation
@testable import Fridge

struct TabSlideTests {
    @Test("오른쪽 탭은 오른쪽에서, 왼쪽 탭은 왼쪽에서 들어오고 건너뛰어도 거리가 같아요")
    func followsDirection() {
        let distance = TabSlideTuning.distance
        #expect(TabSlideTuning.start(from: 0, to: 1, reduceMotion: false) == distance)
        #expect(TabSlideTuning.start(from: 0, to: 2, reduceMotion: false) == distance)
        #expect(TabSlideTuning.start(from: 2, to: 1, reduceMotion: false) == -distance)
        #expect(TabSlideTuning.start(from: 2, to: 0, reduceMotion: false) == -distance)
    }

    @Test("동작 줄이기거나 같은 탭이면 안 움직여요")
    func staysStill() {
        #expect(TabSlideTuning.start(from: 0, to: 1, reduceMotion: true) == 0)
        #expect(TabSlideTuning.start(from: 1, to: 1, reduceMotion: false) == 0)
    }
}
