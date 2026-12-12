import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Fridge

/// 요리 추천 → 선택한 메뉴 → 공책 (명세 10-14 · 10-15, 사용자 결정 2026-12-12) — 섞기 · 돌아가기 · 담기/빼기 순서 · 옮기는 자리 · 50줄 · 첫 방문.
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

    @Test("카드 무늬: 보이는 자리 순서대로 7가지 · 링은 담은 수 ÷ 50")
    func styleAndRing() {
        #expect(DishPickerView.style(at: 0) == .pinkLineNote)
        #expect(DishPickerView.style(at: 6) == .dotted)
        #expect(DishPickerView.style(at: 7) == .pinkLineNote)
        #expect(DishPickerView.ringFraction(added: 0) == 0)
        #expect(DishPickerView.ringFraction(added: 12) == 0.24)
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

    @Test("옮기기: 마지막 적힌 줄 아래부터 담은 순서대로 · 요일 없음 · 카탈로그 키")
    func moveBelowLastWritten() throws {
        _ = try store.add(name: "A", weekday: 2, at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))       // 적힌 줄 사이 빈 줄
        _ = try store.add(name: "B", at: now.addingTimeInterval(2))
        _ = try store.add(name: "", at: now.addingTimeInterval(3))       // 아래 빈 줄
        _ = try store.add(name: "", at: now.addingTimeInterval(4))
        let dishes = Array(DishCatalog.bundled.dishes.prefix(3))
        let result = try store.moveDishes(dishes, at: now.addingTimeInterval(10))
        #expect(result == .init(inserted: 3, skipped: []))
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

    @Test("옮기기 50줄 상한: 빈 줄도 한 줄로 세고, 넘치는 요리는 넣지 않고 돌려줘요")
    func moveCapAt50() throws {
        for index in 0..<47 {
            _ = try store.add(name: index == 46 ? "" : "요리 \(index)", at: now.addingTimeInterval(Double(index)))
        }
        let dishes = Array(DishCatalog.bundled.dishes.prefix(5))
        let result = try store.moveDishes(dishes, at: now.addingTimeInterval(100))
        #expect(result.inserted == 3)
        #expect(result.skipped == Array(dishes.suffix(2)))
        #expect(store.entries(inWeekOf: now).count == 50)
        #expect(Array(names().suffix(4)) == dishes.prefix(3).map(\.name) + [""])
        let full = try store.moveDishes(dishes, at: now.addingTimeInterval(200))
        #expect(full == .init(inserted: 0, skipped: dishes))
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
