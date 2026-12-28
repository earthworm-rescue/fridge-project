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

    @Test("시안 세 장: 같은 규칙으로 2pt 안에서 맞아요")
    func matchesMocks() {
        let left = MealPeelFold(tip: CGPoint(x: 72, y: 245), paper: paper)
        #expect(near(left.tip, 72, 245, 0.01))
        #expect(near(left.top, 72, 0, 0.01))
        #expect(near(left.side, 354, 220.5, 2.1))
        let middle = MealPeelFold(tip: CGPoint(x: 163, y: 256), paper: paper)
        #expect(near(middle.tip, 163, 256, 0.01))
        #expect(near(middle.top, 72, 0, 0.01))
        #expect(near(middle.side, 354, 164, 2.1))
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

    @Test("시안 세 장의 끝 자리 = 거기 켜진 버튼, 조금 끌면 아무것도 안 켜져요")
    func choice() {
        func at(_ x: CGFloat, _ y: CGFloat) -> MealPeelChoice? { .at(CGPoint(x: x, y: y), paper: paper) }
        #expect(at(72, 245) == .delete)
        #expect(at(163, 256) == .done(.complete))
        #expect(at(247.5, 262.5) == .unset)
        #expect(at(100, 32) == .delete)
        #expect(at(322, 32) == nil)
        #expect(at(300, 100) == nil)
        #expect(at(177, 100) == nil)
        #expect(MealPeelChoice.at(CGPoint(x: 163, y: 256), paper: paper, toggle: .restore) == .done(.restore))
    }

    /// 가장 짧은 종이 · 시안 · 아주 긴 종이 × 375 · 402 · 440 화면의 종이 너비.
    nonisolated private static let papers: [CGSize] = [327, 354, 392].flatMap { width in
        [182, 270, 1200].map { CGSize(width: width, height: $0) }
    }

    /// 접힌 모서리에서 `end`만큼 곧게 끄는 동안 차례로 켜진 버튼 (같은 게 이어지면 한 번).
    private func lit(to end: CGSize, on size: CGSize) throws -> [MealPeelChoice?] {
        let model = MealPeelModel()
        model.setFrame(CGRect(origin: .zero, size: size), for: 3)
        try #require(model.begin(day(3), reduceMotion: true))
        var seen: [MealPeelChoice?] = [model.choice]
        for step in 1...200 {
            let part = CGFloat(step) / 200
            model.drag(CGSize(width: end.width * part, height: end.height * part), of: 3)
            if seen.last != model.choice { seen.append(model.choice) }
        }
        return seen
    }

    @Test("곧게 왼쪽 = 삭제만, 곧게 아래 = 요일 미정만 (손이 조금 비뚤어져도), 대각선은 완료에서 끝나요", arguments: papers)
    func straightPulls(size: CGSize) throws {
        _ = try store.add(name: "카레", weekday: 3)
        for drift in [-60, 0, 60] as [CGFloat] {
            #expect(try lit(to: CGSize(width: -size.width, height: drift), on: size) == [nil, .delete], "왼쪽 \(drift)")
            #expect(try lit(to: CGSize(width: drift, height: 700), on: size) == [nil, .unset], "아래 \(drift)")
        }
        // 아래로 짧게만 끌어도 (끝에서 60 비뚤어진 채).
        #expect(try lit(to: CGSize(width: -60, height: 140), on: size).last == .unset)
        let reach = size.width * 0.45
        #expect(try lit(to: CGSize(width: -reach, height: reach), on: size).last == .done(.complete))
        #expect(try lit(to: CGSize(width: -size.width * 0.75, height: 200), on: size).last == .delete)
    }

    @Test("대각선으로 곧게 끌면 요일 미정이 스치지 않아요: 꺼짐 → 완료 → (멀리 끌면) 삭제", arguments: papers)
    func diagonalPulls(size: CGSize) throws {
        _ = try store.add(name: "카레", weekday: 3)
        for degrees in [35, 40, 45, 50, 55, 60] as [CGFloat] {
            let angle = degrees * .pi / 180
            for length in [200, 260, 320, 500, 900] as [CGFloat] {
                let seen = try lit(to: CGSize(width: -cos(angle) * length, height: sin(angle) * length), on: size)
                let path: [MealPeelChoice?] = [nil, .done(.complete), .delete]
                #expect(seen == Array(path.prefix(seen.count)), "\(degrees)도 \(length): \(seen)")
            }
        }
        // 45도: 모서리에서 `삭제` 경계까지의 가로 거리 × √2를 넘으면 삭제.
        let edge = (size.width * (1 - MealPeelTuning.deleteEnd) - MealFoldedPaper.foldSize + MealPeelTuning.hysteresis)
        for (across, end) in [(edge - 3, MealPeelChoice.done(.complete)), (edge + 3, .delete)] {
            #expect(try lit(to: CGSize(width: -across, height: across), on: size).last == end)
        }
    }

    @Test("경계에서 손이 조금 떨려도 켜진 버튼이 안 바뀌어요")
    func hysteresis() {
        typealias T = MealPeelTuning
        func at(_ x: CGFloat, _ y: CGFloat, _ current: MealPeelChoice?) -> MealPeelChoice? {
            .at(CGPoint(x: x, y: y), paper: paper, current: current)
        }
        let kinds: [(MealPeelChoice, MealPeelChoice, CGFloat)] = [
            (.delete, .done(.complete), paper.width * T.deleteEnd), (.done(.complete), .unset, paper.width * T.doneEnd),
        ]
        for (left, right, edge) in kinds {
            for x in [edge - T.hysteresis + 1, edge + T.hysteresis - 1] {
                #expect(at(x, 258, left) == left)
                #expect(at(x, 258, right) == right)
            }
            #expect(at(edge + T.hysteresis + 1, 258, left) == right)
            #expect(at(edge - T.hysteresis - 1, 258, right) == left)
        }
        // 아래로 당긴 거리의 경계도.
        let low = MealFoldedPaper.foldSize + T.pullDown
        #expect(at(300, low - 1, nil) == nil)
        #expect(at(300, low - 1, .unset) == .unset)
        #expect(at(300, low - T.hysteresis - 1, .unset) == nil)
        // 각도의 경계도 (모서리에서 아래로 150 — `완료` 자리보다 오른쪽).
        func across(_ degrees: CGFloat) -> CGFloat { 322 - 150 / tan(degrees * .pi / 180) }
        #expect(at(across(T.unsetAngle - 1), 182, nil) == nil)
        #expect(at(across(T.unsetAngle + 1), 182, nil) == .unset)
        #expect(at(across(T.unsetAngle - 1), 182, .unset) == .unset)
        #expect(at(across(T.unsetAngle - T.angleHysteresis - 1), 182, .unset) == nil)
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

    @Test("실행하면 그 자리에서 사라지기만 해요 — 뒤에서 종이가 줄거나 밀려도 안 움직여요", arguments: [
        (MealPeelChoice.delete, CGSize(width: -230, height: 210), CGRect(x: 24, y: 432, width: 354, height: 50)),
        // 요일 미정 종이가 새로 생기면 줄어든 종이가 58 내려가요.
        (.unset, CGSize(width: -75, height: 230), CGRect(x: 24, y: 490, width: 354, height: 50)),
    ])
    func staysPutAfterCommit(choice: MealPeelChoice, translation: CGSize, collapsed: CGRect) throws {
        _ = try store.add(name: "카레", weekday: 3)
        let model = MealPeelModel()
        var finish: (() -> Void)?
        model.animate = { _, changes, completion in changes(); finish = completion }
        model.setFrame(CGRect(origin: CGPoint(x: 24, y: 432), size: paper), for: 3)
        model.begin(day(3))
        model.drag(translation, of: 3)
        #expect(model.choice == choice)
        let frame = model.frame, tip = model.tip
        // 요리를 지우는 도중에도, 다 지운 뒤에도 새 자리가 와요.
        model.release(3) { _, _ in model.setFrame(collapsed, for: 3) }
        #expect(model.isActive && model.frame == frame && model.tip == tip && model.choice == choice)
        model.setFrame(collapsed.offsetBy(dx: 0, dy: -20), for: 3)
        #expect(model.frame == frame && model.tip == tip && model.choice == choice)
        finish?()
        #expect(!model.isActive)
    }

    @Test("끄는 중 · 돌아가는 중에 화면이 밀리면 자리만 따라가고, 크기와 접힌 모양은 그대로")
    func followsPositionWhileReturning() throws {
        _ = try store.add(name: "카레", weekday: 3)
        let model = MealPeelModel()
        var finish: (() -> Void)?
        model.animate = { _, changes, completion in changes(); finish = completion }
        model.setFrame(CGRect(origin: CGPoint(x: 24, y: 432), size: paper), for: 3)
        model.begin(day(3))
        model.drag(CGSize(width: -40, height: 230), of: 3)
        let tip = model.tip
        model.setFrame(CGRect(x: 24, y: 490, width: 354, height: 182), for: 3)
        #expect(model.frame == CGRect(origin: CGPoint(x: 24, y: 490), size: paper))
        #expect(model.tip == tip)
        model.cancel(3)
        model.setFrame(CGRect(x: 24, y: 432, width: 354, height: 226), for: 3)
        #expect(model.isActive)
        #expect(model.frame == CGRect(origin: CGPoint(x: 24, y: 432), size: paper))
        #expect(model.tip == MealPeelFold.restTip(paper: paper))
        finish?()
        #expect(!model.isActive)
    }

    @Test("완료: 종이는 떨어지지 않고 제자리로 돌아가면서 안 만든 요리에만 선이 생겨요")
    func doneReturns() throws {
        let names = ["카레", "김밥", "나물"]
        for name in names { _ = try store.add(name: name, weekday: 3) }
        let first = try #require(day(3).entries.first)
        try store.setDone(first, true)
        let seed = first.strokeSeed
        let model = MealPeelModel()
        var finish: (() -> Void)?
        model.animate = { _, changes, completion in changes(); finish = completion }
        model.setFrame(CGRect(origin: CGPoint(x: 24, y: 432), size: paper), for: 3)
        model.begin(day(3))
        model.drag(CGSize(width: -159, height: 224), of: 3)
        #expect(model.choice == .done(.complete))
        var toast: MealToast?
        model.release(3) { _, weekday in toast = MealPlanView.markDone(day(weekday).entries, in: store) }
        // 돌아가는 중: 진하기 그대로, 접힌 모서리는 처음 자리, 그리는 사본에도 저장된 것과 같은 선.
        #expect(model.isActive && model.paperOpacity == 1 && model.hiddenWeekday == 3)
        #expect(model.tip == MealPeelFold.restTip(paper: paper))
        #expect(model.choice == .done(.complete))
        #expect(model.day?.entries.map(\.isDone) == [true, true, true])
        #expect(model.day?.entries.map(\.strokeSeed) == day(3).entries.map(\.strokeSeed))
        finish?()
        #expect(!model.isActive && model.hiddenWeekday == nil && model.choice == nil)
        // 이미 완료한 요리는 그대로, 실행취소도 이번에 바꾼 둘만.
        let done = try #require(toast)
        #expect(CountText.visible(done.message) == "요리 2개를 완료했어요.")
        #expect(first.strokeSeed == seed)
        MealUndo.undoAll(done.undo, in: store)
        #expect(day(3).entries.map(\.isDone) == [true, false, false])
        #expect(first.strokeSeed == seed)
    }

    @Test("모두 완료한 날이면 가운데가 되돌리기, 하나라도 남았으면 완료")
    func toggleKind() throws {
        for name in ["카레", "김밥"] { _ = try store.add(name: name, weekday: 3) }
        for (count, toggle) in [(0, MealDoneToggle.complete), (1, .complete), (2, .restore)] {
            for entry in day(3).entries.prefix(count) { try store.setDone(entry, true) }
            let model = MealPeelModel()
            model.setFrame(CGRect(origin: .zero, size: paper), for: 3)
            model.begin(day(3), reduceMotion: true)
            model.drag(CGSize(width: -159, height: 224), of: 3)
            #expect(model.choice == .done(toggle))
            var ran: [MealPeelChoice] = []
            model.release(3) { choice, _ in ran.append(choice) }
            #expect(!model.isActive && ran == [.done(toggle)])
        }
    }

    @Test("그림자: 버튼 줄이 종이에 겹칠 때만, 접힌 모양과 상관없이")
    func shadowOnlyWhenOverlapping() {
        func overlaps(_ minY: CGFloat, _ height: CGFloat, screen: CGFloat = 874) -> Bool {
            MealPeelButtons.overlaps(paper: CGRect(x: 24, y: minY, width: 354, height: height), screenHeight: screen)
        }
        #expect(!overlaps(432, 270)) // 시안: 종이 아래 10
        // 버튼이 화면 아래에서 멈추는 자리(806)에 종이 끝이 닿을 때까지는 없음.
        #expect(!overlaps(500, 296))
        #expect(!overlaps(500, 306))
        #expect(overlaps(500, 307))
        #expect(overlaps(200, 1200))
        #expect(overlaps(-600, 1450)) // 위가 화면 밖인 긴 종이
        #expect(overlaps(780, 182)) // 아래에 조금만 보이는 종이
        #expect(!overlaps(850, 182)) // 버튼 줄보다 아래에서 시작
        #expect(overlaps(400, 270, screen: 667))
        #expect(!overlaps(190, 182, screen: 667))
    }

    /// 접어도 버튼 줄 자리(종이 아래쪽)엔 늘 종이가 남아 있어요 — 그래서 종이 자리만 보면 돼요.
    @Test("어떻게 접어도 종이 왼쪽은 아래 끝까지 남아요", arguments: papers)
    func leftStripStays(size: CGSize) {
        for x in stride(from: CGFloat(-300), through: 400, by: 50) {
            for y in stride(from: CGFloat(0), through: 1300, by: 50) {
                let path = MealPeelPaperShape(tip: CGPoint(x: x, y: y)).path(in: CGRect(origin: .zero, size: size))
                for down in stride(from: CGFloat(20), to: size.height - 20, by: 40) {
                    #expect(path.contains(CGPoint(x: 40, y: down)), "\(size) \(x),\(y) \(down)")
                }
            }
        }
    }

    @Test("버튼 세 개: 시안 자리(가운데 145 · 147), 가장 큰 글자로 375 화면에서도 안 겹치고 안 잘려요")
    func buttonLayout() {
        func size(_ choice: MealPeelChoice?, _ toggle: MealDoneToggle, _ type: DynamicTypeSize) -> CGSize {
            let view = MealPeelButtons(choice: choice, toggle: toggle).environment(\.dynamicTypeSize, type).fixedSize()
            return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 1000, height: 1000))
        }
        // 가장 좁게 줄였을 때의 폭 = 버튼 셋 + 사이 8 둘.
        let base = size(nil, .complete, .large)
        #expect(abs(base.width - (85 + 86 + 111 + 16)) <= 3, "\(base)")
        for toggle in [MealDoneToggle.complete, .restore] {
            for choice in [nil, .delete, .done(toggle), .unset] as [MealPeelChoice?] {
                let width = size(choice, toggle, .xLarge).width
                #expect(width <= 375 - 24, "\(toggle) \(String(describing: choice)) \(width)")
            }
        }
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
        #expect(CountText.visible(toast.message) == "요리 3개를 미정으로 이동했어요.")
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
        #expect(toast.message == "요리를 미정으로 이동했어요.")
        MealPlanView.assign(6, to: entry, in: store)
        MealUndo.undoAll(toast.undo, in: store)
        #expect(entry.weekday == 6)
    }

    @Test("확인용 인자")
    func freezeArgument() {
        let freeze = DebugLaunchOptions.peelFreeze("3:247.5,262.5")
        #expect(freeze?.weekday == 3 && freeze?.tip == CGPoint(x: 247.5, y: 262.5))
        #expect(DebugLaunchOptions.peelFreeze("3:163,256")?.tip == CGPoint(x: 163, y: 256))
        #expect(DebugLaunchOptions.peelFreeze("9:1,2") == nil)
        #expect(DebugLaunchOptions.peelFreeze("3") == nil)
    }
}
