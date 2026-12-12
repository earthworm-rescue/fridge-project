import CoreGraphics
import Foundation
import Testing
@testable import Fridge

/// 요리 추천 '다 담음' 상태 (Figma `1628:37120`, 사용자 · PM 결정 2026-12-12).
@MainActor
@Suite("Dish picker all added")
struct DishPickerAllAddedTests {
    @Test("바뀌는 때: 남은 카드가 없고 떨어지는 카드도 다 내려앉은 뒤 (숫자가 다 찬 뒤)")
    func switchesAfterLastCardLands() {
        #expect(DishPickerAllAdded.isAllAdded(remaining: 0, flying: 0))
        #expect(!DishPickerAllAdded.isAllAdded(remaining: 0, flying: 1), "마지막 카드가 떨어지는 중")
        #expect(!DishPickerAllAdded.isAllAdded(remaining: 1, flying: 0))
        var deck = DishPickerDeck(seed: 9)
        while deck.canAdd { deck.addCurrent() }
        #expect(deck.added.count == 30)
        #expect(DishPickerAllAdded.isAllAdded(remaining: deck.remaining.count, flying: 0))
    }

    @Test("들어가기 · 나오기: 같은 상태를 다시 알려도 다시 날아오지 않아요 (선택한 메뉴 보기 · 백그라운드에서 돌아옴)")
    func reentryRules() {
        var state = DishPickerAllAdded()
        let r1 = state.update(allAdded: false)
        #expect(r1 == .none)
        let r2 = state.update(allAdded: true)
        #expect(r2 == .enter)
        #expect(state.entries == 1)
        // 화면을 다시 그리거나 선택한 메뉴 보기에서 그대로 돌아와도 같은 상태.
        let r3 = state.update(allAdded: true)
        #expect(r3 == .none)
        #expect(state.isShowing)
        // 선택한 메뉴 보기에서 요리를 빼면 끝나요.
        let r4 = state.update(allAdded: false)
        #expect(r4 == .leave)
        #expect(!state.isShowing)
        let r5 = state.update(allAdded: false)
        #expect(r5 == .none)
        // 다시 다 담으면 또 날아와요.
        let r6 = state.update(allAdded: true)
        #expect(r6 == .enter)
        #expect(state.entries == 2)
    }

    @Test("새로 연 카드 고르기 화면은 새 상태 — 처음부터 다 담음이면 날아와요")
    func freshScreenFliesIn() {
        var state = DishPickerAllAdded()
        let r7 = state.update(allAdded: true)
        #expect(r7 == .enter)
    }

    @Test("아래 그림 들썩임: 자리 잡을 때 보통 세기 한 번, 그 뒤 4.5초마다 반 세기 · 다시 시작해도 첫 들썩임은 한 번만")
    func kickSchedule() {
        var state = DishPickerAllAdded()
        _ = state.update(allAdded: true)
        let first = state.nextKick()
        #expect(abs(first.delay - (DishPickerAllAdded.flyInDelay + DishPickerAllAdded.firstKickDelay)) < 1e-9)
        #expect(first.strength == 1)
        state.didKick()
        let repeatKick = state.nextKick()
        #expect(repeatKick.delay == 4.5)
        #expect(repeatKick.strength == 0.5)
        // 백그라운드에서 돌아와 되풀이를 다시 시작해도 반 세기부터.
        #expect(state.nextKick() == repeatKick)
        // 빼고 다시 다 담으면 첫 들썩임부터.
        _ = state.update(allAdded: false)
        _ = state.update(allAdded: true)
        #expect(state.nextKick().strength == 1)
    }

    @Test("세기: 0.5로 치면 처음 속도가 반 — 높이 · 기울기도 반쯤 · 기본 1은 예전과 같아요")
    func strengthScalesKick() {
        var full = DishPickerJiggle()
        var half = DishPickerJiggle()
        var legacy = DishPickerJiggle()
        let r8 = full.kick(at: 0, reduceMotion: false, strength: 1)
        #expect(r8)
        let r9 = half.kick(at: 0, reduceMotion: false, strength: 0.5)
        #expect(r9)
        let r10 = legacy.kick(at: 0, reduceMotion: false)
        #expect(r10)
        // 같은 스프링이라 반 세기는 언제나 정확히 반 (선형).
        for t in stride(from: 0.05, through: 0.6, by: 0.05) {
            let f = full.pencil.pose(at: t), h = half.pencil.pose(at: t), l = legacy.pencil.pose(at: t)
            #expect(abs(h.y - f.y / 2) < 0.01)
            #expect(abs(h.degrees - f.degrees / 2) < 0.01)
            #expect(l == f)
        }
        #expect(half.restTime < full.restTime)
        // 0 세기는 치지 않아요.
        var none = DishPickerJiggle()
        let r11 = none.kick(at: 0, reduceMotion: false, strength: 0)
        #expect(!r11)
        #expect(none.kicks == 0)
    }

    @Test("동작 줄이기: 들썩이지 않아요 · 둥실은 계산하지 않아도 0초는 제자리")
    func reduceMotion() {
        var jiggle = DishPickerJiggle()
        let r12 = jiggle.kick(at: 0, reduceMotion: true, strength: DishPickerAllAdded.repeatStrength)
        #expect(!r12)
        #expect(jiggle.kicks == 0)
        #expect(jiggle.notebook.pose(at: 0.3) == DecorPose())
        #expect(DishPickerAllAdded.floatPose(elapsed: 0) == DecorPose())
    }

    @Test("둥실: 0초 제자리에서 위로 · ±5pt · 3.2초 주기 · 기울기 ±1.5° (올라가는 동안 코가 들려요)")
    func floatPose() {
        let period = DishPickerAllAdded.floatPeriod
        #expect(period == 3.2)
        #expect(DishPickerAllAdded.floatPose(elapsed: -1) == DecorPose())
        let quarter = DishPickerAllAdded.floatPose(elapsed: period / 4)
        #expect(abs(quarter.y + 5) < 1e-6, "1/4 주기에 가장 높이 (위가 −)")
        let early = DishPickerAllAdded.floatPose(elapsed: 0.05)
        #expect(early.y < 0 && early.y > -1, "위로 부드럽게 출발")
        #expect(abs(early.degrees) < 0.1, "기울기도 0에서 부드럽게")
        var maxY: CGFloat = 0, maxTilt = 0.0
        for i in 0...640 {
            let t = Double(i) / 100
            let pose = DishPickerAllAdded.floatPose(elapsed: t)
            maxY = max(maxY, abs(pose.y))
            maxTilt = max(maxTilt, abs(pose.degrees))
        }
        #expect(maxY <= 5.0001)
        #expect(maxTilt <= 1.5001 && maxTilt > 1.49)
        // 두 번째 주기 올라가는 중(위치 0, 위로)에 코가 가장 들려요 (반시계 = −).
        let rising = DishPickerAllAdded.floatPose(elapsed: period)
        #expect(abs(rising.y) < 1e-6)
        #expect(abs(rising.degrees + 1.5) < 1e-6)
        // 주기마다 같아요.
        #expect(abs(DishPickerAllAdded.floatPose(elapsed: 5).y - DishPickerAllAdded.floatPose(elapsed: 5 + period).y) < 1e-6)
    }

    @Test("글 · 자리: 사용자 결정 띄어쓰기 · Figma 자리 · 임시 값")
    func copyAndLayout() {
        #expect(DishPickerAllAdded.guideText == "추천 요리를 모두 담았어요!\n담은 요리를 확인해 볼까요?")
        #expect(DishPickerAllAdded.announcement == "추천 요리를 모두 담았어요")
        #expect(DishPickerAllAdded.planeTop == 193.35)
        #expect(DishPickerAllAdded.planeSize == CGSize(width: 233.299, height: 177.546))
        #expect(DishPickerAllAdded.trailSize == CGSize(width: 78.163, height: 104.391))
        // 쉴 때 비행기 · 자국이 아래 그림(지우개 위 끝, 화면 y 682 = 위 바 아래 564)과 겹치지 않아요.
        #expect(DishPickerAllAdded.trailCenterY + DishPickerAllAdded.trailSize.height / 2 < 564)
        #expect(DishPickerAllAdded.repeatInterval == 4.5)
        #expect(DishPickerAllAdded.repeatStrength == 0.5)
        #expect(DishPickerAllAdded.flyInStartOffset == CGSize(width: -72, height: 56))
    }
}
