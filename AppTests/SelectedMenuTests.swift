import CoreGraphics
import Foundation
import Testing
import DesignSystem
@testable import Fridge

/// 선택한 메뉴 보기 — 밀어서 빼기 · 왼쪽 끝 밀어 돌아가기 · 위 바 · 요정 세 문구 (사용자 결정 2026-12-12).
@MainActor
@Suite("Selected menu")
struct SelectedMenuTests {
    @Test("열: Figma 자리 왼쪽(짝수)은 왼쪽 열, 오른쪽(홀수)은 오른쪽 열 — 7번째부터도 같아요")
    func columns() {
        for index in 0..<14 {
            #expect(SelectedDishSwipe.column(at: index) == (index.isMultiple(of: 2) ? .left : .right))
        }
    }

    @Test("빼기 방향: 왼쪽 열은 왼쪽으로, 오른쪽 열은 오른쪽으로만 · 반대쪽은 제자리")
    func directionRule() {
        let far = SelectedDishSwipe.removeDistance + 1
        #expect(SelectedDishSwipe.outcome(column: .left, translation: CGSize(width: -far, height: 0)) == .remove)
        #expect(SelectedDishSwipe.outcome(column: .left, translation: CGSize(width: far, height: 0)) == .springBack)
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: far, height: 0)) == .remove)
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: -far, height: 0)) == .springBack)
        // 반대쪽으로 세게 튕겨도 제자리.
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: -far, height: 0),
                                          predicted: CGSize(width: -600, height: 0)) == .springBack)
    }

    @Test("빼기 거리: 짧게 밀면 제자리 · 문턱부터 빠져요 · 빠른 튕김은 짧아도 (최소 거리는 넘어야)")
    func thresholds() {
        let distance = SelectedDishSwipe.removeDistance
        #expect(SelectedDishSwipe.outcome(column: .left, translation: CGSize(width: -(distance - 1), height: 0)) == .springBack)
        #expect(SelectedDishSwipe.outcome(column: .left, translation: CGSize(width: -distance, height: 0)) == .remove)
        // 튕김: 바깥으로 최소 거리 + 예상 거리가 문턱 이상.
        let fling = CGSize(width: SelectedDishSwipe.flingDistance, height: 0)
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: SelectedDishSwipe.flingMinimum, height: 0),
                                          predicted: fling) == .remove)
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: SelectedDishSwipe.flingMinimum - 1, height: 0),
                                          predicted: fling) == .springBack)
        #expect(SelectedDishSwipe.outcome(column: .right, translation: CGSize(width: 40, height: 0),
                                          predicted: CGSize(width: SelectedDishSwipe.flingDistance - 1, height: 0)) == .springBack)
        // 임시 값은 4단위 · 범위 안.
        #expect(distance.truncatingRemainder(dividingBy: 4) == 0)
        #expect(distance < 200, "카드 폭보다 짧아요")
        #expect(SelectedDishSwipe.flingDistance > distance)
    }

    @Test("끄는 모습: 바깥쪽은 손가락 그대로, 안쪽은 고무줄 · 기울기는 상한")
    func visualOffset() {
        #expect(SelectedDishSwipe.visualOffset(column: .left, dx: -50) == -50)
        #expect(SelectedDishSwipe.visualOffset(column: .left, dx: 50) == 50 * SelectedDishSwipe.inwardResistance)
        #expect(SelectedDishSwipe.visualOffset(column: .right, dx: 50) == 50)
        #expect(SelectedDishSwipe.visualOffset(column: .right, dx: -50) == -50 * SelectedDishSwipe.inwardResistance)
        #expect(SelectedDishSwipe.tilt(offset: 10_000) == SelectedDishSwipe.maxTilt)
        #expect(SelectedDishSwipe.tilt(offset: -10_000) == -SelectedDishSwipe.maxTilt)
    }

    @Test("날아가기: 손을 뗀 바깥쪽 빠르기를 이어받아요 (남은 거리로 나눈 스프링 빠르기) · 안쪽 빠르기면 0 · 문턱은 그대로")
    func flyOutVelocity() {
        // 왼쪽 열: −100 옮긴 채 −1000pt/s로 놓음 → 남은 거리 402 − 100 = 302.
        let left = SelectedDishSwipe.flyOutInitialVelocity(column: .left, from: -100, velocity: -1000, width: 402)
        #expect(abs(left - 1000.0 / 302.0) < 0.0001)
        let right = SelectedDishSwipe.flyOutInitialVelocity(column: .right, from: 50, velocity: 800, width: 402)
        #expect(abs(right - 800.0 / 352.0) < 0.0001)
        // 거리로만 뺐고 안쪽으로 되돌리던 중이면 멈춘 데서 출발.
        #expect(SelectedDishSwipe.flyOutInitialVelocity(column: .right, from: 100, velocity: -300, width: 402) == 0)
        #expect(SelectedDishSwipe.flyOutInitialVelocity(column: .left, from: -100, velocity: 0, width: 402) == 0)
        // 이미 화면 밖이면 0.
        #expect(SelectedDishSwipe.flyOutInitialVelocity(column: .left, from: -402, velocity: -1000, width: 402) == 0)
        #expect(SelectedDishSwipe.removeDistance == 88)
        #expect(SelectedDishSwipe.flingMinimum == 24)
        #expect(SelectedDishSwipe.flingDistance == 220)
    }

    @Test("가로 밀기: 가로가 세로보다 클 때만 시작 (세로는 스크롤) · 예상 거리 = 거리 + 빠르기 × 0.2초")
    func horizontalSwipeStart() {
        #expect(HorizontalSwipe.beginsHorizontally(CGSize(width: 10, height: 3)))
        #expect(HorizontalSwipe.beginsHorizontally(CGSize(width: -10, height: 3)))
        #expect(!HorizontalSwipe.beginsHorizontally(CGSize(width: 3, height: 10)))
        #expect(!HorizontalSwipe.beginsHorizontally(CGSize(width: 5, height: -5)))
        #expect(HorizontalSwipe.predicted(translation: CGSize(width: 30, height: 0), velocity: CGSize(width: 1000, height: 0))
                == CGSize(width: 30 + 1000 * HorizontalSwipe.predictionTime, height: 0))
        #expect(HorizontalSwipe(phase: .ended, translation: .zero, predicted: .zero).velocity == .zero)
    }

    @Test("다 빼면 추천 화면으로 · 남아 있으면 그대로 — 빠진 요리는 추천 목록으로")
    func allRemovedNavigation() {
        #expect(DishPickerView.pageAfterRemoval(remaining: 0) == .recommend)
        #expect(DishPickerView.pageAfterRemoval(remaining: 1) == .selected)
        var deck = DishPickerDeck(seed: 3)
        deck.addCurrent()
        deck.addCurrent()
        let added = deck.added
        deck.remove(added[0])
        #expect(DishPickerView.pageAfterRemoval(remaining: deck.added.count) == .selected)
        #expect(deck.remaining.contains(added[0]))
        deck.remove(added[1])
        #expect(DishPickerView.pageAfterRemoval(remaining: deck.added.count) == .recommend)
        #expect(deck.remaining.count == deck.dishes.count)
    }

    @Test("무늬는 요리를 따라가요: 앞 카드를 빼서 한 칸씩 당겨져도 처음 받은 무늬 그대로 (사용자 결정 2026-12-12)")
    func patternStaysWithDish() {
        #expect(DishPickerDeck.styleCount == DishCardStyle.allCases.count)
        var deck = DishPickerDeck(seed: 5)
        for _ in 0..<9 { deck.addCurrent() }
        let first = deck.added
        // 처음엔 담은 자리 순서대로 돌려 써요 (7개 넘으면 처음으로).
        for (index, dish) in first.enumerated() {
            #expect(deck.selectedStyle(for: dish.key) == index % 7)
        }
        let before = Dictionary(uniqueKeysWithValues: first.map { ($0.key, deck.selectedStyle(for: $0.key)) })
        deck.remove(first[0])
        deck.remove(first[4])
        for dish in deck.added {
            #expect(deck.selectedStyle(for: dish.key) == before[dish.key] ?? nil, "\(dish.key) 무늬가 바뀌었어요")
        }
        #expect(deck.selectedStyle(for: first[0].key) == nil, "뺀 요리는 무늬를 잊어요")
        // 뺀 요리를 다시 담으면 새로 놓이는 자리로 새 무늬.
        deck.add(key: first[0].key)
        #expect(deck.added.last == first[0])
        #expect(deck.selectedStyle(for: first[0].key) == (deck.added.count - 1) % 7)
    }

    @Test("열 · 빼는 방향은 새 자리를 따라요: 앞 카드를 빼면 남은 카드의 열이 바뀌어요")
    func columnFollowsNewSlot() {
        var deck = DishPickerDeck(seed: 5)
        for _ in 0..<3 { deck.addCurrent() }
        let first = deck.added
        #expect(SelectedDishSwipe.column(at: deck.added.firstIndex(of: first[1])!) == .right)
        let style1 = deck.selectedStyle(for: first[1].key)
        deck.remove(first[0])
        // 두 번째 카드가 첫 자리(왼쪽 열)로 — 이제 왼쪽으로 밀어야 빠져요. 무늬는 그대로.
        let slot = deck.added.firstIndex(of: first[1])!
        #expect(slot == 0)
        let column = SelectedDishSwipe.column(at: slot)
        #expect(column == .left)
        let far = CGSize(width: SelectedDishSwipe.removeDistance + 1, height: 0)
        #expect(SelectedDishSwipe.outcome(column: column, translation: CGSize(width: -far.width, height: 0)) == .remove)
        #expect(SelectedDishSwipe.outcome(column: column, translation: far) == .springBack)
        #expect(deck.selectedStyle(for: first[1].key) == style1)
        #expect(SelectedDishSwipe.column(at: deck.added.firstIndex(of: first[2])!) == .right)
    }

    @Test("(확인용) 빼고 다시 담으면 옆 카드끼리 같은 무늬가 될 수 있어요 — 고치지 않고 기록만 (PM 질문거리)")
    func neighbourSamePatternCanHappen() {
        var deck = DishPickerDeck(seed: 5)
        deck.addCurrent()   // A: 자리 0 → 무늬 0
        deck.addCurrent()   // B: 자리 1 → 무늬 1
        let a = deck.added[0], b = deck.added[1]
        deck.remove(a)      // B가 자리 0으로 (무늬 1 그대로)
        deck.addCurrent()   // C: 자리 1 → 무늬 1
        let c = deck.added[1]
        #expect(deck.added == [b, c])
        #expect(deck.selectedStyle(for: b.key) == deck.selectedStyle(for: c.key), "B와 C가 바로 옆인데 무늬가 같아요")
    }

    @Test("위 바: 선택한 메뉴 보기는 왼쪽 위 뒤로 · 추천은 비어 있음 · 오른쪽 숫자 + 같은 화살표 (사용자 결정 2026-12-12 결정 고침)")
    func topBar() {
        #expect(DishPickerView.topBarLeading(.selected) == [.back])
        #expect(DishPickerView.topBarLeading(.recommend).isEmpty)
        #expect(DishPickerView.topBarTrailing(.selected) == [.counter, .commitArrow])
        #expect(DishPickerView.topBarTrailing(.recommend) == [.counter, .commitArrow])
    }

    @Test("숫자 누르기: 선택한 메뉴 보기에선 추천 화면으로(담은 건 그대로) · 추천에선 1개 이상일 때 선택한 메뉴 보기로")
    func counterNavigation() {
        #expect(DishPickerView.counterTarget(from: .selected, added: 3) == .recommend)
        #expect(DishPickerView.counterTarget(from: .selected, added: 1) == .recommend)
        #expect(DishPickerView.counterTarget(from: .recommend, added: 1) == .selected)
        #expect(DishPickerView.counterTarget(from: .recommend, added: 0) == nil)
        #expect(DishPickerView.counterHint(.recommend).contains("돌아가요"))
        #expect(DishPickerView.counterHint(nil).isEmpty)
    }

    @Test("요정 카드 그림 ~ 글자: 선택한 메뉴 보기만 8, 다른 카드(부엌)는 기본 12")
    func fairyGap() {
        #expect(DishPickerView.Layout.fairyTextGap == 8)
        #expect(FairyGuideCard(speech: FairySpeech()).leadingSpacing == 12)
    }

    @Test("요정 문구: 세 줄 · 줄바꿈 한 번씩 · 첫 줄은 Figma 문구")
    func lines() {
        let lines = DishPickerView.Layout.selectedLines
        #expect(lines.count == 3)
        #expect(lines[0] == "와, 맛있겠는데요!\n이 메뉴를 이제 식단표에 옮길게요.")
        #expect(lines[1] == "빼고 싶은 요리는\n바깥쪽으로 쓱 밀어 주세요!")
        #expect(lines[2] == "다 골랐으면\n오른쪽 위 화살표를 눌러 주세요!")
        #expect(lines.allSatisfy { $0.filter { $0 == "\n" }.count == 1 })
    }

    private func settle(_ until: @MainActor () -> Bool) async {
        for _ in 0..<5000 where !until() { await Task.yield() }
    }

    private func waitFor(_ sleeper: ManualSleeper, _ expected: [Double]) async {
        for _ in 0..<5000 where await sleeper.pending.sorted() != expected.sorted() { await Task.yield() }
    }

    @Test("요정 돌려 쓰기: 부엌과 같은 8초 · 폴짝 없음 · 차례로 ①→②→③→① · 떠나면 멈춤")
    func fairyRotation() async {
        let sleeper = ManualSleeper()
        let lines = DishPickerView.Layout.selectedLines
        let cycle = FairyLineCycle(lines: lines, speech: FairySpeech(sleep: { _ in await Task.yield() }),
                                   sleep: { try await sleeper.sleep($0) })
        #expect(FairyRotationTimer.interval == KitchenGuide.rotationInterval)
        // 동작 줄이기: 글자는 한 번에, 바로 8초를 세요.
        cycle.start(animated: false)
        #expect(cycle.speech.message == lines[0])
        #expect(cycle.speech.revealed == lines[0].count)
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        for expected in [1, 2, 0] {
            await sleeper.fire(8)
            await settle { cycle.speech.message == lines[expected] }
            #expect(cycle.speech.message == lines[expected])
            #expect(cycle.speech.hopCount == 0)
            await waitFor(sleeper, [8])
        }
        cycle.stop()
        await waitFor(sleeper, [])
        #expect(!cycle.isTimerRunning)
        #expect(await sleeper.pending.isEmpty)
        // 다시 들어오면 첫 줄부터.
        cycle.start(animated: false)
        #expect(cycle.speech.message == lines[0])
        cycle.stop()
    }

    @Test("요정 돌려 쓰기: 한 글자씩 나오는 동안은 8초를 안 세고, 다 나온 뒤부터 세요")
    func fairyWaitsForTyping() async {
        let sleeper = ManualSleeper()
        let typing = ManualSleeper()
        let cycle = FairyLineCycle(lines: DishPickerView.Layout.selectedLines,
                                   speech: FairySpeech(sleep: { try await typing.sleep($0) }),
                                   sleep: { try await sleeper.sleep($0) })
        cycle.start(animated: true)
        #expect(cycle.speech.isTyping)
        #expect(cycle.speech.revealed == 0)
        #expect(!cycle.isTimerRunning)
        // 카드를 누르면 남은 글자가 다 나오고 8초를 세요.
        cycle.speech.skip()
        cycle.cardTapped()
        await waitFor(sleeper, [8])
        #expect(await sleeper.pending == [8])
        #expect(cycle.speech.revealed == cycle.speech.message.count)
        cycle.stop()
    }
}
