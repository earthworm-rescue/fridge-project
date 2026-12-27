import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Fridge

@MainActor
@Suite("Meal peel")
struct MealPeelTests {
    private let paper = CGSize(width: 354, height: 270)
    private let store = MealPlanStore(context: ModelContext(Persistence.memoryContainer()))

    private func near(_ a: CGPoint, _ x: CGFloat, _ y: CGFloat, _ gap: CGFloat) -> Bool {
        abs(a.x - x) <= gap && abs(a.y - y) <= gap
    }

    @Test("처음 모습은 평소 접힌 모서리 32와 같아요")
    func rest() {
        for size in [paper, CGSize(width: 327, height: 182)] {
            let fold = MealPeelFold(tip: MealPeelFold.restTip(paper: size), paper: size)
            #expect(near(fold.top, size.width - 32, 0, 0.01))
            #expect(near(fold.side, size.width, 32, 0.01))
        }
    }

    @Test("시안 두 장: 같은 규칙으로 2pt 안에서 맞아요")
    func matchesMocks() {
        let left = MealPeelFold(tip: CGPoint(x: 72, y: 245), paper: paper)
        #expect(near(left.tip, 72, 245, 0.01))
        #expect(near(left.top, 72, 0, 0.01))
        #expect(near(left.side, 354, 220.5, 2.1))
        let right = MealPeelFold(tip: CGPoint(x: 247.5, y: 262.5), paper: paper)
        #expect(near(right.tip, 247.5, 262.5, 0.01))
        #expect(near(right.top, 72, 0, 0.01))
        #expect(near(right.side, 354, 116, 2.1))
    }

    @Test("어디로 끌어도 접힌 조각이 종이 안에 있어요")
    func staysInside() {
        for size in [paper, CGSize(width: 327, height: 182), CGSize(width: 354, height: 1000)] {
            for x in stride(from: CGFloat(-400), through: 800, by: 50) {
                for y in stride(from: CGFloat(-400), through: 1400, by: 50) {
                    let fold = MealPeelFold(tip: CGPoint(x: x, y: y), paper: size)
                    let box = CGRect(x: -0.01, y: -0.01, width: size.width + 0.02, height: size.height + 0.02)
                    for point in [fold.tip, fold.top, fold.side] {
                        #expect(box.contains(point), "\(size) \(x),\(y) → \(point)")
                    }
                    #expect(fold.top.x >= MealPeelFold.pinX - 0.01)
                    #expect(fold.top.x <= size.width - 31.9)
                }
            }
        }
    }

    @Test("왼쪽 = 삭제, 오른쪽 아래 = 미정으로, 조금 끌거나 가운데면 아무것도 안 켜져요")
    func choice() {
        func at(_ x: CGFloat, _ y: CGFloat) -> MealPeelChoice? { .at(CGPoint(x: x, y: y), paper: paper) }
        #expect(at(72, 245) == .delete)
        #expect(at(247.5, 262.5) == .unset)
        #expect(at(100, 32) == .delete)
        #expect(at(322, 32) == nil)
        #expect(at(300, 100) == nil)
        #expect(at(177, 250) == nil)
    }

    @Test("위로 미는 건 스크롤, 나머지 방향은 떼기")
    func startDirection() {
        typealias H = MealPeelHandle.HandleView
        #expect(!H.starts(velocity: CGPoint(x: 10, y: -200)))
        #expect(H.starts(velocity: CGPoint(x: -200, y: -10)))
        #expect(H.starts(velocity: CGPoint(x: 10, y: 200)))
    }

    private func day(_ weekday: Int) -> MealPlannerDay {
        MealPlannerDay.week(of: .now, entries: store.entries(inWeekOf: .now))[weekday - 1]
    }

    @Test("빈 요일은 못 떼고, 떼는 중엔 다른 종이를 못 떼요")
    func begin() throws {
        _ = try store.add(name: "카레", weekday: 3)
        _ = try store.add(name: "김밥", weekday: 4)
        let model = MealPeelModel()
        for weekday in 1...7 { model.setFrame(CGRect(origin: .zero, size: paper), for: weekday) }
        #expect(!model.begin(day(1), reduceMotion: true))
        #expect(model.begin(day(3), reduceMotion: true))
        #expect(!model.begin(day(4), reduceMotion: true))
        // 다른 종이의 끌기는 무시해요.
        model.drag(CGSize(width: -250, height: 200), of: 4)
        #expect(model.choice == nil)
        model.drag(CGSize(width: -250, height: 200), of: 3)
        #expect(model.choice == .delete)
    }

    @Test("끊기면 켜져 있어도 실행하지 않고, 안 켜진 채 놓아도 실행하지 않아요")
    func cancelled() throws {
        _ = try store.add(name: "카레", weekday: 3)
        let model = MealPeelModel()
        model.setFrame(CGRect(origin: .zero, size: paper), for: 3)
        var ran: [MealPeelChoice] = []
        model.begin(day(3), reduceMotion: true)
        model.drag(CGSize(width: -250, height: 200), of: 3)
        model.cancel()
        model.release(3) { choice, _ in ran.append(choice) }
        #expect(!model.isActive)
        model.begin(day(3), reduceMotion: true)
        model.drag(CGSize(width: -20, height: 20), of: 3)
        model.release(3) { choice, _ in ran.append(choice) }
        #expect(!model.isActive && ran.isEmpty)
        model.begin(day(3), reduceMotion: true)
        model.drag(CGSize(width: -75, height: 230), of: 3)
        model.release(3) { choice, _ in ran.append(choice) }
        #expect(!model.isActive && ran == [.unset])
    }

    @Test("미정으로: 다 만든 요리까지 요일만 빠지고, 실행취소하면 요일 · 순서 · 그은 선이 그대로")
    func unsetAndUndo() throws {
        let names = ["가지볶음", "나물", "된장국", "라면"]
        for (index, name) in names.enumerated() { _ = try store.add(name: name, weekday: index == 1 ? 5 : 3) }
        let done = try #require(store.entries(inWeekOf: .now).last)
        try store.setDone(done, true)
        func snapshot() -> [String] {
            store.entries(inWeekOf: .now).map { "\($0.name) \($0.weekday ?? 0) \($0.order) \($0.isDone) \($0.strokeSeed ?? -1) \($0.doneAt?.timeIntervalSince1970 ?? 0)" }
        }
        let before = snapshot()
        let toast = try #require(MealPlanView.unsetWeekday(day(3).entries, in: store))
        #expect(CountText.visible(toast.message) == "요리 3개를 미정으로 옮겼어요.")
        #expect(store.entries(inWeekOf: .now).map(\.weekday) == [nil, 5, nil, nil])
        #expect(done.isDone)
        MealUndo.undoAll(toast.undo, in: store)
        #expect(snapshot() == before)
        #expect(MealPlanView.unsetWeekday([], in: store) == nil)
    }

    @Test("미정으로 옮긴 뒤 다른 요일을 골랐으면 실행취소가 덮어쓰지 않아요")
    func undoKeepsLaterChoice() throws {
        let entry = try store.add(name: "카레", weekday: 3)
        let toast = try #require(MealPlanView.unsetWeekday([entry], in: store))
        #expect(toast.message == "요리를 미정으로 옮겼어요.")
        MealPlanView.assign(6, to: entry, in: store)
        MealUndo.undoAll(toast.undo, in: store)
        #expect(entry.weekday == 6)
    }

    @Test("확인용 인자")
    func freezeArgument() {
        let freeze = DebugLaunchOptions.peelFreeze("3:247.5,262.5")
        #expect(freeze?.weekday == 3 && freeze?.tip == CGPoint(x: 247.5, y: 262.5))
        #expect(DebugLaunchOptions.peelFreeze("9:1,2") == nil)
        #expect(DebugLaunchOptions.peelFreeze("3") == nil)
    }
}
