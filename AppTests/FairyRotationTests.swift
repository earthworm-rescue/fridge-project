import Testing
import Foundation
@testable import Fridge

/// 같은 씨앗이면 같은 수를 내는 난수 (섞기 테스트용).
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite("Fairy line rotation")
struct FairyRotationTests {
    @Test("처음 한 바퀴는 1 → 7 순서대로예요")
    func firstCycleInOrder() {
        var rotation = FairyRotation.initial()
        var generator = SeededGenerator(state: 1)
        let lines = (0..<7).map { _ in rotation.next(using: &generator) }
        #expect(lines == [0, 1, 2, 3, 4, 5, 6])
        #expect(FairyLines.rotation.count == 7)
    }

    @Test("다음 바퀴부터는 일곱 줄을 한 번씩 섞어 쓰고, 바퀴가 넘어갈 때 바로 전 멘트가 다시 나오지 않아요",
          arguments: UInt64(0)..<200)
    func shuffledCyclesNeverRepeatPrevious(seed: UInt64) {
        var rotation = FairyRotation.initial()
        var generator = SeededGenerator(state: seed)
        var previous: Int?
        for cycle in 0..<6 {
            var seen: [Int] = []
            for _ in 0..<7 {
                let line = rotation.next(using: &generator)
                #expect(line != previous, "cycle \(cycle)")
                previous = line
                seen.append(line)
            }
            #expect(Set(seen) == Set(0..<7))
        }
    }

    @Test("저장값이 망가졌거나 멘트 수가 바뀌면 처음부터 순서대로예요")
    func invalidStateRestarts() {
        var rotation = FairyRotation(order: [0, 0, 1], position: 1, last: 0)
        #expect(rotation.next() == 0)
        #expect(rotation.next() == 1)
    }

    @Test("순서 · 위치가 저장돼 앱을 다시 켜도 이어져요")
    func persistsAcrossLaunches() throws {
        let defaults = try #require(UserDefaults(suiteName: "FairyRotationTests.persist"))
        defaults.removePersistentDomain(forName: "FairyRotationTests.persist")
        let store = FairyGuideStore(defaults: defaults)
        var rotation = store.rotation
        _ = rotation.next()
        _ = rotation.next()
        store.rotation = rotation

        let reopened = FairyGuideStore(defaults: defaults)
        var restored = reopened.rotation
        #expect(restored == rotation)
        #expect(restored.next() == 2)

        reopened.reset()
        #expect(reopened.rotation == .initial())
        #expect(!reopened.isFirstVisitComplete)
    }

    @Test("새로 들어온 것: 앱 열기 · 백그라운드에서 돌아오기 · 다른 탭에서 돌아오기. 시트 닫기는 아니에요")
    func whatCountsAsEntering() {
        #expect(KitchenEntry.appLaunch.isNewVisit)
        #expect(KitchenEntry.returnFromBackground.isNewVisit)
        #expect(KitchenEntry.returnFromOtherTab.isNewVisit)
        #expect(!KitchenEntry.sheetClosed.isNewVisit)
    }
}

@MainActor
@Suite("Kitchen guide lines")
struct KitchenGuideLineTests {
    private func makeStore(_ name: String) throws -> FairyGuideStore {
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return FairyGuideStore(defaults: defaults)
    }

    @Test("첫 방문 중에는 몇 번을 새로 들어와도 같은 멘트예요")
    func firstVisitLineIsFixed() throws {
        let store = try makeStore("KitchenGuideLineTests.first")
        let guide = KitchenGuide(store: store)
        guide.enter(.appLaunch, animated: false)
        #expect(guide.speech.message == FairyLines.firstVisit)
        guide.enter(.returnFromOtherTab, animated: false)
        guide.enter(.returnFromBackground, animated: false)
        #expect(guide.speech.message == FairyLines.firstVisit)
        #expect(store.rotation == .initial())
    }

    @Test("첫 방문 중 시트를 열면 \"5번부터\"로 저장되고, 닫으면 바로 돌려 쓰기 멘트예요")
    func rotationStartsAfterFirstSheet() throws {
        let store = try makeStore("KitchenGuideLineTests.after")
        let guide = KitchenGuide(store: store)
        guide.enter(.appLaunch, animated: false)
        guide.spaceSheetOpened(hasItems: false)
        #expect(guide.isFirstVisit, "재료를 넣기 전까지는 첫 방문이에요")
        #expect(store.firstVisitProgress == .fromSheet)
        guide.enter(.sheetClosed, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[0], "부엌 카드의 첫 방문 멘트는 닫으면 바로 바뀌어요")
        guide.enter(.returnFromOtherTab, animated: false)
        #expect(guide.speech.message == FairyLines.rotation[1])
        #expect(guide.overlay == nil, "5번부터 상태의 부엌 메인은 평소 화면")
    }

    @Test("시트를 열기 전에 앱을 끄면 다음에도 1번부터, 연 뒤면 5번부터예요")
    func firstVisitSurvivesRelaunch() throws {
        let store = try makeStore("KitchenGuideLineTests.relaunch")
        KitchenGuide(store: store).enter(.appLaunch, animated: false)
        let relaunched = KitchenGuide(store: store)
        #expect(relaunched.progress == .start)
        relaunched.enter(.appLaunch, animated: false)
        #expect(relaunched.speech.message == FairyLines.firstVisit)
        relaunched.spaceSheetOpened(hasItems: false)
        let third = KitchenGuide(store: store)
        #expect(third.progress == .fromSheet)
        #expect(third.isFirstVisit)
        third.enter(.appLaunch, animated: false)
        #expect(third.speech.message == FairyLines.rotation[0])
        #expect(!third.locksKitchen)
    }
}
