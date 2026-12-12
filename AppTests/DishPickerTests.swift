import CoreGraphics
import DesignSystem
import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Fridge

/// 요리 추천 → 선택한 메뉴 → 공책 (명세 10-14 · 10-15, 사용자 결정 2026-12-12) — 섞기 · 돌아가기 · 담기/빼기 순서 · 옮기는 자리 · 99줄 · 첫 방문.
@MainActor
@Suite("Dish picker")
struct DishPickerTests {
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        let container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    @Test("섞기: 30개 모두 한 번씩 · 씨앗이 같으면 같은 순서 · 다르면 다른 순서")
    func seededShuffle() {
        let a = DishPickerDeck(seed: 42)
        let b = DishPickerDeck(seed: 42)
        let c = DishPickerDeck(seed: 7)
        #expect(a.dishes.count == 30)
        #expect(Set(a.dishes.map(\.key)) == Set(DishCatalog.bundled.dishes.map(\.key)))
        #expect(a.dishes.map(\.key) == b.dishes.map(\.key))
        #expect(a.dishes.map(\.key) != c.dishes.map(\.key))
        #expect(a.dishes.map(\.key) != DishCatalog.bundled.dishes.map(\.key))
        #expect(a.index == 0)
    }

    @Test("넘기기: 끝 다음은 처음, 처음 이전은 끝 · 양옆 카드도 돌아요")
    func wrapsAround() {
        var deck = DishPickerDeck(seed: 1)
        let first = deck.dishes[0]
        let last = deck.dishes[29]
        #expect(deck.dish(at: -1) == last)
        #expect(deck.dish(at: 1) == deck.dishes[1])
        deck.move(by: -1)
        #expect(deck.current == last)
        #expect(deck.dish(at: 1) == first)
        deck.move(by: 1)
        #expect(deck.current == first)
        for _ in 0..<30 { deck.move(by: 1) }
        #expect(deck.current == first)
        #expect(DishPickerDeck.wrap(-31, count: 30) == 29)
    }

    @Test("빈 카탈로그: 카드 없음, 넘겨도 멈추지 않음")
    func emptyDeck() {
        var deck = DishPickerDeck(catalog: DishCatalog(dishes: []), seed: 1)
        #expect(deck.isEmpty)
        #expect(deck.current == nil)
        deck.move(by: 1)
        #expect(deck.index == 0)
    }

    @Test("담기 · 빼기 순서: 담으면 목록에서 빠지고 담은 순서대로 쌓여요 · 빼면 원래 자리로 돌아가요")
    func addRemoveOrdering() {
        var deck = DishPickerDeck(seed: 3)
        let order = deck.dishes
        // 가운데 담기 → 오른쪽 카드가 가운데로.
        #expect(deck.addCurrent() == order[0])
        #expect(deck.current == order[1])
        deck.move(by: 2)
        #expect(deck.addCurrent() == order[3])
        #expect(deck.current == order[4])
        deck.move(by: -2)   // 목록 [1,2,4,5…] 에서 4 → 1
        #expect(deck.current == order[1])
        #expect(deck.addCurrent() == order[1])
        #expect(deck.added == [order[0], order[3], order[1]])
        #expect(deck.remaining.count == 27)
        #expect(!deck.remaining.contains(order[0]))
        // 같은 요리를 두 번 담을 수 없어요 (목록에 없으니까).
        #expect(Set(deck.added.map(\.key)).count == deck.added.count)
        // 빼기: 담은 순서는 유지, 뺀 요리는 섞은 순서의 원래 자리로, 가운데 카드는 그대로.
        let center = deck.current
        deck.remove(order[3])
        #expect(deck.added == [order[0], order[1]])
        #expect(deck.current == center)
        #expect(deck.remaining.firstIndex(of: order[3]) == deck.remaining.firstIndex(of: order[2])! + 1)
        // 끝 카드 담기 → 처음으로 돌아가요.
        while deck.current != deck.remaining.last { deck.move(by: 1) }
        let last = deck.current
        deck.addCurrent()
        #expect(deck.current == deck.remaining.first)
        #expect(deck.added.last == last)
    }

    /// 화면 흐름 흉내: 끌기 시작(첫 움직임)에 가운데 카드를 정하고, 손을 떼면 덱에서 바로 담고 떨어지는 카드를 띄워요.
    /// 떨어지기 끝(0.2초 뒤)은 `land`로 따로 불러요 — 덱에는 영향이 없어요.
    private struct PullSim {
        var deck: DishPickerDeck
        var session = DishPickerDragSession()
        var flights = DishPickerFlights()
        var landed = 0
        var centersAtStart: [String?] = []

        mutating func begin() {
            session.begin(current: deck.current?.key)
            centersAtStart.append(deck.current?.key)
        }

        @discardableResult
        mutating func release() -> Int? {
            let ended = session.end()
            guard ended.started, let dish = deck.pull(lockedKey: ended.target) else { return nil }
            return flights.launch(dish, style: 0, startPull: 130)
        }

        mutating func land(_ id: Int?) {
            if let id, flights.land(id) { landed += 1 }
        }

        @discardableResult
        mutating func pull() -> Int? {
            begin()
            return release()
        }
    }

    @Test("빠르게 여러 번 당기기 (오는 중에도 담기): 떨어지는 중에 시작한 끌기도 받아요 — N번 = N개, 덱 순서대로")
    func rapidPullsWhileFlying() {
        var sim = PullSim(deck: DishPickerDeck(seed: 7))
        let order = sim.deck.dishes
        // 5번을 떨어지기 끝을 기다리지 않고 연달아 (떨어지는 카드가 겹쳐요).
        let ids = (0..<5).map { _ in sim.pull() }
        #expect(ids.allSatisfy { $0 != nil })
        #expect(sim.flights.flights.count == 5)
        #expect(sim.deck.added.map(\.key) == order.prefix(5).map(\.key))
        #expect(sim.centersAtStart == order.prefix(5).map { Optional($0.key) })
        // 늦게 내려앉아도, 순서가 섞여 내려앉아도 덱은 그대로 · 각 카드는 한 번만 내려앉아요.
        for id in ids.reversed() { sim.land(id) }
        sim.land(ids[0])
        #expect(sim.flights.isEmpty)
        #expect(sim.landed == 5)
        #expect(sim.deck.added.count == 5)
        #expect(Set(sim.deck.added.map(\.key)).count == 5)
    }

    @Test("끌기 시작 때 정한 카드: 그 사이 덱이 움직여도 · 떨어지기가 끝나는 순간 시작해도 건너뛰기 · 두 번 담기 없음")
    func lockedTargetAtDragStart() {
        var sim = PullSim(deck: DishPickerDeck(seed: 7))
        let order = sim.deck.dishes
        // 앞 카드가 떨어지는 중에 시작 → 그 사이 앞 카드가 내려앉음 → 손 뗌: 시작 때 가운데로 오던 카드(order[1]).
        let first = sim.pull()
        sim.begin()
        sim.land(first)
        let second = sim.release()
        #expect(second != nil)
        #expect(sim.deck.added.map(\.key) == [order[0].key, order[1].key])
        // 떨어지기가 끝나는 바로 그때 시작(내려앉기 먼저 · 시작 먼저 둘 다) — 다음 카드 하나씩.
        sim.land(second)
        sim.pull()
        #expect(sim.deck.added.last == order[2])
        // 시작 뒤 덱 자리가 바뀌어도(옆으로 넘김) 시작 때 카드.
        sim.begin()
        sim.deck.move(by: 3)
        sim.release()
        #expect(sim.deck.added.last == order[3])
        #expect(Set(sim.deck.added.map(\.key)).count == 4)
        // 정한 카드가 이미 빠졌으면 다른 카드를 대신 담지 않아요.
        #expect(sim.deck.pull(lockedKey: order[0].key) == nil)
        #expect(sim.deck.added.count == 4)
        // 한 끌기에서 begin이 여러 번 불려도 처음 정한 카드 그대로.
        var one = DishPickerDragSession()
        one.begin(current: "a")
        one.begin(current: "b")
        #expect(one.end().target == "a")
        #expect(!one.started)
    }

    @Test("마지막 카드 · 99개: 남은 카드 뒤로는 안 담고, 한도를 채우면 더 안 담아요")
    func lastCardAndCap() {
        // 마지막 카드: 30장을 빠르게 다 당긴 뒤 더 당겨도 아무것도 안 담겨요.
        var sim = PullSim(deck: DishPickerDeck(seed: 3))
        let order = sim.deck.dishes
        for _ in 0..<order.count { sim.pull() }
        #expect(sim.deck.isEmpty)
        #expect(!sim.deck.canAdd)
        #expect(sim.pull() == nil)
        #expect(sim.centersAtStart.last == .some(nil))
        #expect(sim.deck.added.map(\.key) == order.map(\.key))
        #expect(sim.flights.flights.count == order.count)
        #expect(sim.deck.pull(lockedKey: nil) == nil)

        // 한도: 기본은 한 주 99줄 (사용자 결정 2026-12-12 50 → 99).
        #expect(MealPlanStore.maxDishesPerWeek == 99)
        #expect(DishPickerDeck(seed: 1).limit == 99)
        var capped = PullSim(deck: DishPickerDeck(seed: 3, limit: 3))
        for _ in 0..<5 { capped.pull() }
        #expect(capped.deck.added.map(\.key) == order.prefix(3).map(\.key))
        #expect(!capped.deck.canAdd)
        #expect(capped.flights.flights.count == 3)
        // 한도에서 빼면 다시 담을 수 있어요.
        capped.deck.remove(order[0])
        #expect(capped.deck.canAdd)
        #expect(capped.pull() != nil)
        #expect(capped.deck.added.count == 3)
    }

    @Test("카드 무늬: 옆 카드는 다른 무늬 — 끝 넘기 자리 · 담고 뺀 뒤에도 (사용자 결정 2026-12-12)")
    func neighborStylesDiffer() {
        func check(_ styles: [Int], _ note: Comment) {
            guard styles.count > 1 else { return }
            for i in styles.indices {
                let next = styles[(i + 1) % styles.count]
                #expect(styles[i] != next, note)
            }
        }
        // 차례대로 돌리기: 0…6, 0…
        #expect(DishPickerDeck.neighborSafeStyles(positions: Array(0..<8)) == [0, 1, 2, 3, 4, 5, 6, 1])
        // 30장: 29번(무늬 1)과 0번(무늬 0)은 원래 다르고, 29장이면 28번(0)이 0번과 같아 다음 무늬로.
        check(DishPickerDeck.neighborSafeStyles(positions: Array(0..<30)), "30")
        #expect(DishPickerDeck.neighborSafeStyles(positions: Array(0..<29)).last == 1)
        // 빠진 자리 때문에 같은 무늬가 붙으면 다음 무늬로.
        #expect(DishPickerDeck.neighborSafeStyles(positions: [0, 7, 8]) == [0, 1, 2])
        for count in 1...40 { check(DishPickerDeck.neighborSafeStyles(positions: Array(0..<count)), "\(count)") }
        // 실제 덱: 하나씩 담고, 몇 개 빼면서 매번 확인.
        var deck = DishPickerDeck(seed: 7)
        func deckStyles() -> [Int] { deck.remaining.map { deck.styleIndices[$0.key]! } }
        check(deckStyles(), "start")
        for step in 0..<29 {
            deck.move(by: step % 5)
            deck.addCurrent()
            check(deckStyles(), "add \(step)")
        }
        for dish in deck.added.prefix(10) {
            deck.remove(dish)
            check(deckStyles(), "remove")
        }
    }

    @Test("직접 추가할래요: 옮긴 뒤 새 줄 · 다 못 옮겼으면 토스트 · 꽉 찼으면 토스트")
    func typeInsteadOutcome() throws {
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: false, skipped: 0) == .newRow)
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: true, skipped: 0) == .toast("한 주에 99개까지 적을 수 있어요"))
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: true, skipped: 3) == .toast("99개가 다 차서 3개는 못 옮겼어요"))
        // 옮기는 규칙은 체크와 같은 `moveDishes` (마지막 적힌 줄 아래 · 담은 순서 · 요일 없음 · 빈 줄 그대로).
        _ = try store.add(name: "라면", at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))
        let dishes = Array(DishCatalog.bundled.dishes.prefix(2))
        let result = try store.moveDishes(dishes, at: now.addingTimeInterval(2))
        #expect(names() == ["라면"] + dishes.map(\.name) + [""])
        #expect(store.entries(inWeekOf: now).allSatisfy { $0.weekday == nil })
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: MealPlanStore.isFull(store.entries(inWeekOf: now)),
                                                skipped: result.skipped.count) == .newRow)
    }

    @Test("출렁임 끝: 스프링이 정확히 제자리(0 · 0°)에 멈춰요")
    func jiggleSettlesAtRest() {
        var jiggle = DishPickerJiggle()
        let start: TimeInterval = 1000
        let started = jiggle.kick(at: start, reduceMotion: false)
        #expect(started)
        for item in [jiggle.notebook, jiggle.pencil, jiggle.eraser, jiggle.paper] {
            // 첫 충격(lead) + 시간차 전에는 가만히, 그 뒤엔 위로 튀어요 (거의 정한 높이까지).
            let hit = start + DishPickerJiggle.lead + item.feel.delay
            #expect(item.pose(at: hit - 0.001) == DecorPose())
            let samples = stride(from: 0.0, through: 1.0, by: 0.002).map { item.pose(at: hit + $0) }
            let top = samples.map(\.y).min() ?? 0
            #expect(abs(Double(top) + item.feel.lift) < item.feel.lift * 0.05)
            // 기울기도 흔들려요 (양쪽으로).
            #expect(samples.contains { $0.degrees * item.feel.tilt > 0 })
            #expect(samples.contains { $0.degrees * item.feel.tilt < 0 })
            // 다 멈추는 시각부터는 정확히 0.
            #expect(item.pose(at: item.restTime) == DecorPose())
            #expect(item.pose(at: item.restTime + 5) == DecorPose())
            #expect(item.restTime < start + 3)
        }
        #expect(jiggle.restTime == [jiggle.notebook, jiggle.pencil, jiggle.eraser, jiggle.paper].map(\.restTime).max())
    }

    @Test("출렁임: 움직이는 중에 또 쳐도 지금 위치 · 속도에서 이어 가요 (처음부터 다시 · 튐 없음)")
    func jiggleRapidKicksContinue() {
        let feel = DishPickerDecor.pencilFeel
        var item = DecorJiggle(feel)
        let start: TimeInterval = 50
        item.kick(at: start)
        let second = start + feel.delay + 0.12
        let before = item.lift.state(at: second)
        #expect(before.value < -1)
        var kicked = item
        kicked.kick(at: second)
        // 치는 순간: 위치 · 속도 그대로 (새 충격은 시간차 뒤에 속도에 더해져요).
        let after = kicked.lift.state(at: second)
        #expect(abs(after.value - before.value) < 0.000_1)
        #expect(abs(after.velocity - before.velocity) < 0.000_1)
        #expect(kicked.pose(at: second) == item.pose(at: second))
        // 충격이 들어가는 순간에도 위치는 이어져요 (속도만 더해져요).
        let hit = second + feel.delay
        let justBefore = kicked.lift.state(at: hit - 0.000_01)
        let justAfter = kicked.lift.state(at: hit + 0.000_01)
        #expect(abs(justAfter.value - justBefore.value) < 0.01)
        #expect(abs(justAfter.velocity - (justBefore.velocity + DecorJiggle.liftKick(feel))) < abs(DecorJiggle.liftKick(feel)) * 0.7)
        // 프레임마다 크게 튀지 않아요 (1/120초 동안 움직임이 쌓기 한도 속도의 2배 이하 — 처음부터 다시 하면 수십 pt를 뛰어요).
        let maxStep = abs(DecorJiggle.liftKick(feel)) * DecorJiggle.maxStack * 2 / 120
        var previous = kicked.lift.state(at: start).value
        for frame in stride(from: start, through: start + 3, by: 1.0 / 120) {
            let value = kicked.lift.state(at: frame).value
            #expect(abs(value - previous) <= maxStep)
            previous = value
        }
        // 여러 번 쳐도 결국 정확히 제자리.
        kicked.kick(at: hit + 0.05)
        #expect(kicked.pose(at: kicked.restTime) == DecorPose())
        #expect(kicked.restTime > item.restTime)
    }

    @Test("출렁임: 손 움직임 줄이기면 치지 않아요")
    func jiggleReduceMotion() {
        var jiggle = DishPickerJiggle()
        let started = jiggle.kick(at: 10, reduceMotion: true)
        #expect(!started)
        #expect(jiggle == DishPickerJiggle())
        #expect(jiggle.pencil.pose(at: 10.2) == DecorPose())
    }

    @Test("다 담으면 카드 없음 · 넘겨도 멈추지 않음")
    func addAll() {
        var deck = DishPickerDeck(seed: 9)
        for _ in 0..<30 { deck.addCurrent() }
        #expect(deck.isEmpty)
        #expect(deck.current == nil)
        #expect(deck.addCurrent() == nil)
        deck.move(by: 1)
        #expect(deck.added.count == 30)
        deck.remove(deck.added[5])
        #expect(deck.current == deck.dishes.first { !deck.added.contains($0) })
    }

    @Test("손 뗐을 때: 누르기는 아무 일 없음 · 밑으로 당기면 담기 · 옆으로 밀거나 튕기면 한 장")
    func gestureOutcome() {
        #expect(DishPickerGesture.outcome(translation: .zero) == .none)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 6, height: -8)) == .none)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 0, height: 121)) == .add)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 0, height: 100)) == .none)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 0, height: -200)) == .none)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: -61, height: 5)) == .next)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 61, height: 5)) == .previous)
        // 짧게 빠르게 튕기기 (예상 거리).
        #expect(DishPickerGesture.outcome(translation: CGSize(width: -30, height: 0),
                                          predicted: CGSize(width: -200, height: 0)) == .next)
        // 방향은 처음 정한 대로: 세로로 시작했으면 옆으로 흘러도 넘기지 않아요.
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 90, height: 130), axis: .vertical) == .add)
        #expect(DishPickerGesture.outcome(translation: CGSize(width: 90, height: 200), axis: .horizontal) == .previous)
        #expect(DishPickerGesture.axis(for: CGSize(width: 5, height: 5)) == nil)
        #expect(DishPickerGesture.axis(for: CGSize(width: 20, height: 11)) == .horizontal)
        #expect(DishPickerGesture.axis(for: CGSize(width: 3, height: 15)) == .vertical)
    }

    @Test("카드 자리: 가운데 0 · 양옆 ±240 (기울기 −15° · 14°) · 끄는 동안 사이 값")
    func carouselSlots() {
        #expect(DishPickerView.carouselSlot(0) == .init(x: 0, y: 0, degrees: 0, opacity: 1))
        #expect(DishPickerView.carouselSlot(-1) == .init(x: -240, y: 37.5, degrees: -15, opacity: 1))
        #expect(DishPickerView.carouselSlot(1) == .init(x: 240, y: 37.5, degrees: 14, opacity: 1))
        #expect(DishPickerView.carouselSlot(2).opacity == 0)
        #expect(DishPickerView.carouselSlot(0.5).x == 120)
    }

    @Test("카드 무늬: 보이는 자리 순서대로 7가지 · 링은 담은 수 ÷ 99")
    func styleAndRing() {
        #expect(DishPickerView.style(at: 0) == .pinkLineNote)
        #expect(DishPickerView.style(at: 6) == .dotted)
        #expect(DishPickerView.style(at: 7) == .pinkLineNote)
        #expect(DishPickerView.ringFraction(added: 0) == 0)
        #expect(DishPickerView.ringFraction(added: 12) == 12.0 / 99.0)
        #expect(DishPickerView.ringFraction(added: 99) == 1)
        #expect(DishPickerView.ringFraction(added: 50) < 1)
        // 그림이 없는 요리는 빈 자리 (에셋 없음).
        #expect(DishPickerView.illustration(for: DishCatalog.bundled.dishes[0]) == nil)
    }

    @Test("흩어 놓기: Figma 6자리 · 7번째부터 718 아래로 되풀이")
    func scatter() {
        #expect(DishPickerScatter.spot(0) == DishPickerScatter.spots[0])
        #expect(DishPickerScatter.spot(7).centerY == DishPickerScatter.spots[1].centerY + 718)
        #expect(DishPickerScatter.spot(7).centerXFromMiddle == DishPickerScatter.spots[1].centerXFromMiddle)
        #expect(DishPickerScatter.contentHeight(count: 0) == 0)
        #expect(DishPickerScatter.contentHeight(count: 6) > 874 - 118)
    }

    // MARK: 공책에 옮기기 (사용자 결정 2026-12-12 "적힌 줄 아래 이어서")

    private func names() -> [String] { store.entries(inWeekOf: now).map(\.name) }

    @Test("요리 추천으로 정확히 99개까지 채워요 (빈 줄이 있어도) · 100번째는 안 들어가요")
    func pickerFillsTo99() throws {
        // 손으로 쓴 요리 10개 + 빈 줄 7개 (휴대폰 녹화처럼 return으로 생긴 빈 줄).
        for index in 0..<17 {
            _ = try store.add(name: index % 2 == 1 && index < 15 ? "" : "손\(index)", at: now.addingTimeInterval(Double(index)))
        }
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 10)
        // 담기 한도는 한 번에 99 — 30장 카탈로그를 여러 번 옮겨 채워요.
        var moved = 0
        var round = 0
        while !MealPlanStore.isFull(store.entries(inWeekOf: now)) {
            let result = try store.moveDishes(DishCatalog.bundled.dishes, at: now.addingTimeInterval(Double(100 + round)))
            moved += result.inserted
            round += 1
            #expect(round < 10)
        }
        #expect(moved == 89)
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 99)
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: true, skipped: 0) == .toast(MealPlanView.pageFullMessage))
        let more = try store.moveDishes(Array(DishCatalog.bundled.dishes.prefix(1)), at: now.addingTimeInterval(500))
        #expect(more.inserted == 0)
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 99)
    }

    @Test("직접 써서 추가할래요 →: 담은 요리로 정확히 99개 · 넘치면 토스트 · 딱 차면 꽉 참 토스트")
    func typeInsteadFillsTo99() throws {
        for index in 0..<75 {
            _ = try store.add(name: index % 5 == 4 ? "" : "손\(index)", at: now.addingTimeInterval(Double(index)))
        }
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 60)
        // 30 + 9 = 39개를 옮겨 딱 99개 → 새 줄 대신 꽉 참 토스트.
        _ = try store.moveDishes(DishCatalog.bundled.dishes, at: now.addingTimeInterval(100))
        let last = try store.moveDishes(Array(DishCatalog.bundled.dishes.prefix(9)), at: now.addingTimeInterval(101))
        #expect(last.skipped.isEmpty)
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 99)
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: MealPlanStore.isFull(store.entries(inWeekOf: now)),
                                                skipped: last.skipped.count) == .toast("한 주에 99개까지 적을 수 있어요"))
        let over = try store.moveDishes(Array(DishCatalog.bundled.dishes.prefix(3)), at: now.addingTimeInterval(102))
        #expect(MealPlanView.typeInsteadOutcome(fullAfterMove: true, skipped: over.skipped.count)
                == .toast("99개가 다 차서 3개는 못 옮겼어요"))
    }

    @Test("옮기기: 마지막 적힌 줄 아래부터 담은 순서대로 · 요일 없음 · 카탈로그 키")
    func moveBelowLastWritten() throws {
        _ = try store.add(name: "A", weekday: 2, at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))       // 적힌 줄 사이 빈 줄
        _ = try store.add(name: "B", at: now.addingTimeInterval(2))
        _ = try store.add(name: "", at: now.addingTimeInterval(3))       // 아래 빈 줄
        _ = try store.add(name: "", at: now.addingTimeInterval(4))
        let dishes = Array(DishCatalog.bundled.dishes.prefix(3))
        let result = try store.moveDishes(dishes, at: now.addingTimeInterval(10))
        #expect(result.inserted == 3 && result.skipped.isEmpty && result.insertedIDs.count == 3)
        #expect(names() == ["A", "", "B"] + dishes.map(\.name) + ["", ""])
        let moved = store.entries(inWeekOf: now).filter { $0.dishKey != nil }
        #expect(moved.map(\.dishKey) == dishes.map(\.key))
        #expect(moved.allSatisfy { $0.weekday == nil && !$0.isDone })
        // 한 번 더 옮기면 새 마지막 적힌 줄 아래로.
        _ = try store.moveDishes([DishCatalog.bundled.dishes[5]], at: now.addingTimeInterval(20))
        #expect(names() == ["A", "", "B"] + dishes.map(\.name) + [DishCatalog.bundled.dishes[5].name, "", ""])
    }

    @Test("옮기기: 빈 장 · 빈 줄만 있는 장은 맨 위부터")
    func moveIntoBlankPage() throws {
        let dishes = Array(DishCatalog.bundled.dishes.prefix(2))
        _ = try store.moveDishes(dishes, at: now)
        #expect(names() == dishes.map(\.name))
        for entry in store.entries(inWeekOf: now) { _ = try store.delete(entry) }
        _ = try store.add(name: "", at: now)
        _ = try store.moveDishes(dishes, at: now.addingTimeInterval(5))
        #expect(names() == dishes.map(\.name) + [""])
    }

    @Test("옮기기 상한 = 요리 99개: 빈 줄은 안 세고, 넘치는 요리는 넣지 않고 돌려줘요")
    func moveCapAt99() throws {
        // 요리 95개 + 빈 줄 3개 (빈 줄이 자리를 먹지 않아요 — 2026-12-12 휴대폰 버그 "92개에서 멈춤").
        for index in 0..<98 {
            _ = try store.add(name: index >= 95 ? "" : "요리 \(index)", at: now.addingTimeInterval(Double(index)))
        }
        let dishes = Array(DishCatalog.bundled.dishes.prefix(6))
        let result = try store.moveDishes(dishes, at: now.addingTimeInterval(100))
        #expect(result.inserted == 4)
        #expect(result.skipped == Array(dishes.suffix(2)))
        #expect(MealPlanStore.dishCount(store.entries(inWeekOf: now)) == 99)
        #expect(store.entries(inWeekOf: now).count == 102)
        #expect(Array(names().suffix(7)) == dishes.prefix(4).map(\.name) + ["", "", ""])
        #expect(MealPlanStore.isFull(store.entries(inWeekOf: now)))
        let full = try store.moveDishes(dishes, at: now.addingTimeInterval(200))
        #expect(full.inserted == 0 && full.skipped == dishes && full.insertedIDs.isEmpty)
        #expect(MealPlanStore.insertionOrders(rows: [], count: 0).isEmpty)
        #expect(MealPlanStore.insertionOrders(rows: [(0, true), (1, false)], count: 2) == [1.0 / 3.0, 2.0 / 3.0])
    }

    // MARK: 설치 후 처음엔 요리 추천부터

    @Test("첫 방문 기록: 처음 한 번만 true, 그 뒤로는 false · 지우면 다시 처음")
    func introRecord() throws {
        let defaults = try #require(UserDefaults(suiteName: "DishPickerIntroTests"))
        defaults.removePersistentDomain(forName: "DishPickerIntroTests")
        let record = DishPickerIntroRecord(defaults: defaults)
        #expect(record.shouldShow)
        #expect(record.consume())
        #expect(!record.shouldShow)
        #expect(!record.consume())
        #expect(!DishPickerIntroRecord(defaults: defaults).consume())
        defaults.removeObject(forKey: DishPickerIntroRecord.key)
        #expect(record.consume())
        defaults.removePersistentDomain(forName: "DishPickerIntroTests")
    }

    // MARK: 휴대폰 피드백 (사용자 결정 2026-12-12)

    @Test("숫자 누르기: 1개 이상 담았을 때만 선택한 메뉴 보기로 · 0개면 반응 없음")
    func counterTapGating() {
        #expect(!DishPickerView.counterOpensSelected(added: 0))
        #expect(DishPickerView.counterOpensSelected(added: 1))
        #expect(DishPickerView.counterOpensSelected(added: 99))
        var deck = DishPickerDeck(seed: 3)
        #expect(!DishPickerView.counterOpensSelected(added: deck.added.count))
        deck.addCurrent()
        #expect(DishPickerView.counterOpensSelected(added: deck.added.count))
        // 다 빼면 다시 반응 없음.
        deck.remove(deck.added[0])
        #expect(!DishPickerView.counterOpensSelected(added: deck.added.count))
    }

    @Test("첫 담기 툴팁: 설치 후 처음 한 번만 · 문구")
    func addTooltipOnce() throws {
        let suite = "DishPickerAddTooltipTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let record = DishPickerAddTooltipRecord(defaults: defaults)
        #expect(record.shouldShow)
        #expect(record.consume())
        #expect(!record.shouldShow)
        #expect(!record.consume())
        // 화면을 다시 열어도(새 기록 값) 다시 안 떠요.
        #expect(!DishPickerAddTooltipRecord(defaults: defaults).consume())
        #expect(DishPickerAddTooltipRecord.message == "담은 요리는 여기서 볼 수 있어요!")
        #expect(DishPickerAddTooltipRecord.key != DishPickerIntroRecord.key)
        #expect(DishPickerAddTooltipRecord.key != MealPlanTooltipRecord.key)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("첫 담기 툴팁 자리: 꼬리 끝이 숫자 가운데 (화면 오른쪽에서 92) · 4단위")
    func addTooltipPlacement() {
        let trailing = DishPickerView.Layout.addTooltipTrailing
        #expect(trailing == 60)
        // 말풍선 오른쪽 끝 ~ 꼬리 끝 32 → 화면 오른쪽 ~ 꼬리 끝 92 = 위 바 안쪽 24 + 화살표 40 + 8 + 숫자 반 20.
        #expect(trailing + Tooltip.arrowInset + Tooltip.arrowSize.width / 2 == 92)
        #expect(DishPickerView.Layout.addTooltipTop == 52)
    }

    @Test("화살표: 체크와 같은 옮기기 — 담은 게 없으면 아무것도 안 넣고 토스트도 없음")
    func arrowCommitReusesCheckPath() throws {
        _ = try store.add(name: "라면", at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))
        // 빈 경우: 줄이 그대로예요.
        let empty = try store.moveDishes([], at: now.addingTimeInterval(2))
        #expect(empty.inserted == 0 && empty.skipped.isEmpty && empty.insertedIDs.isEmpty)
        #expect(names() == ["라면", ""])
        #expect(MealPlanView.commitToastMessage(skipped: empty.skipped.count) == nil)
        // 담은 게 있으면 체크와 같은 규칙 (마지막 적힌 줄 아래 · 담은 순서 · 빈 줄 그대로).
        let dishes = Array(DishCatalog.bundled.dishes.prefix(3))
        let moved = try store.moveDishes(dishes, at: now.addingTimeInterval(3))
        #expect(moved.inserted == 3 && moved.skipped.isEmpty)
        #expect(names() == ["라면"] + dishes.map(\.name) + [""])
        #expect(MealPlanView.commitToastMessage(skipped: 0) == nil)
        #expect(MealPlanView.commitToastMessage(skipped: 2) == "99개가 다 차서 2개는 못 옮겼어요")
    }

    @Test("문구: 위 안내 두 줄 · 연두색 버튼")
    func feedbackCopy() {
        #expect(DishPickerView.Layout.guideText == "먹고 싶은 요리를 아래로 쓱 당겨서\n이번 주 식단에 담아 보세요!")
        #expect(DishPickerView.Layout.typeInsteadTitle == "직접 써서 추가할래요")
    }

    @Test("출렁임 값: 가벼운 연필 · 지우개는 크고 통통, 무거운 공책은 작고 느리고 덜 출렁")
    func jiggleFeel() {
        let notebook = DishPickerDecor.notebookFeel
        for light in [DishPickerDecor.pencilFeel, DishPickerDecor.eraserFeel] {
            #expect(light.lift > notebook.lift)
            #expect(abs(light.tilt) > abs(notebook.tilt))
            #expect(light.response < notebook.response)
            #expect(light.dampingFraction < notebook.dampingFraction)
            #expect(light.delay > notebook.delay)
        }
        for feel in [notebook, DishPickerDecor.pencilFeel, DishPickerDecor.eraserFeel, DishPickerDecor.paperFeel] {
            #expect(feel.dampingFraction > 0 && feel.dampingFraction < 1)
            #expect(feel.delay <= 0.05)
            // 조금 느리게 (사용자 2026-12-12 "들썩이는 속도가 조금 느렸으면"): 가장 빠른 것도 0.45초 넘게.
            #expect(feel.response >= 0.45)
        }
        // 시간차는 20ms 안팎씩 (예전 40ms에서 줄임).
        #expect(DishPickerDecor.pencilFeel.delay - notebook.delay >= 0.015)
        #expect(DishPickerDecor.eraserFeel.delay - DishPickerDecor.pencilFeel.delay >= 0.015)
        // 일찍 시작 (사용자 2026-12-12 "시작 타이밍이 좀 빨랐으면"): 마지막 물건도 카드가 내려앉는 0.2초 전에 들썩여요.
        #expect(DishPickerJiggle.lead > 0)
        #expect(DishPickerJiggle.lead + DishPickerDecor.eraserFeel.delay < 0.2)
        // 화살표 낙서 튀기 높이는 4단위.
        #expect(DishPickerDecor.DoodleBounce.height.truncatingRemainder(dividingBy: 4) == 0)
    }

    /// 디자인 QA: 오른쪽 모눈 종이는 화면 오른쪽 끝 기준 — 넓은 폰(430 · 440)에서도 오른쪽 틈이 없어요.
    @Test("Grid paper is anchored to the right edge", arguments: [
        (CGFloat(402), CGFloat(874)), (430, 932), (440, 956),
    ])
    func gridPaperAnchoredRight(width: CGFloat, height: CGFloat) {
        let paper = DishPickerDecor.gridPaperFrame(width: width, bottom: height)
        // 보이는 폭은 늘 260.12 — 402에서의 모습 그대로 오른쪽으로 옮겨져요.
        #expect(abs((width - paper.minX) - 260.123) < 0.01)
        // 그림 오른쪽 끝이 화면 밖 → 틈 없음.
        #expect(paper.maxX > width + 20)
        // 아래 끝 기준 위 끝 (874 화면에서 726.23).
        #expect(abs((height - paper.minY) - (874 - 726.23)) < 0.01)
        if width == 402 {
            // 402폭에서는 예전 자리(왼쪽 위 141.88, 726.23)와 같아요.
            #expect(abs(paper.minX - 141.88) < 0.01)
            #expect(abs(paper.minY - 726.23) < 0.01)
        }
    }
}
