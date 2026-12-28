import SwiftUI
import Testing
import UIKit
@testable import DesignSystem
@testable import Fridge

@MainActor
@Suite("Lifted menu")
struct LiftedMenuTests {
    private let phone = CGSize(width: 402, height: 874)
    private let phoneInsets = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
    private let card = CGSize(width: 240, height: 420)

    private func place(_ origin: CGPoint, preview: CGSize = CGSize(width: 93, height: 44), menu: CGSize? = nil,
                       screen: CGSize? = nil, insets: EdgeInsets? = nil) -> LiftedMenuPlacement {
        .make(origin: origin, preview: preview, menu: menu ?? card, screen: screen ?? phone, insets: insets ?? phoneInsets)
    }

    @Test("시안 자리: 리스트는 줄 아래 8, 플래너는 줄 위 8")
    func figma() {
        let list = place(CGPoint(x: 24, y: 306))
        #expect(list.preview.origin == CGPoint(x: 24, y: 306) && list.menu == CGRect(x: 24, y: 358, width: 240, height: 420))
        let planner = place(CGPoint(x: 48, y: 571))
        #expect(planner.preview.origin == CGPoint(x: 48, y: 571) && planner.menu == CGRect(x: 48, y: 143, width: 240, height: 420))
    }

    @Test("어느 자리 · 작은 화면 · 긴 이름 · 큰 메뉴여도 줄과 메뉴가 안전 영역 안에 있고 겹치지 않아요")
    func alwaysOnScreen() {
        let small = (CGSize(width: 375, height: 667), EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0))
        for (screen, insets) in [(phone, phoneInsets), small] {
            for menu in [card, CGSize(width: 240, height: 332), CGSize(width: 359, height: 1100)] {
                for preview in [CGSize(width: 93, height: 44), CGSize(width: 304, height: 132)] {
                    for y in stride(from: CGFloat(-40), through: screen.height, by: 13) {
                        let result = place(CGPoint(x: 48, y: y), preview: preview, menu: menu, screen: screen, insets: insets)
                        let safe = CGRect(x: 8, y: insets.top + 8, width: screen.width - 16,
                                          height: screen.height - insets.top - 8 - max(insets.bottom, 8)).insetBy(dx: -0.01, dy: -0.01)
                        #expect(safe.contains(result.menu) && safe.contains(result.preview), "\(screen) y \(y)")
                        #expect(result.menu.intersection(result.preview).isEmpty)
                        // 다 들어가면 줄어들지 않아요.
                        if menu.height + preview.height + 8 <= safe.height - 0.02 { #expect(result.menu.height == menu.height) }
                    }
                }
            }
        }
    }

    @Test("항목은 한 번만 실행되고, 닫힌 뒤 알려 줘요")
    func presenter() {
        let presenter = LiftedMenuPresenter()
        var ran = 0, closed: [LiftedMenu.Outcome] = []
        let item = LiftedMenuItem(id: "a", icon: .memo, title: "가") { ran += 1 }
        func menu() -> LiftedMenu {
            LiftedMenu(sourceID: UUID(), origin: .zero, title: "", items: [item], preview: AnyView(EmptyView())) { closed.append($0) }
        }
        #expect(presenter.present(menu()))
        #expect(!presenter.present(menu())) // 이미 떠 있어요
        presenter.open(reduceMotion: true)
        presenter.perform(item)
        presenter.perform(item)
        #expect(ran == 1 && closed == [.performed] && presenter.menu == nil)
        presenter.present(menu())
        presenter.dismiss(animated: false)
        presenter.dismiss()
        #expect(ran == 1 && closed == [.performed, .dismissed] && presenter.liftedID == nil)
    }

    @Test("할 일이 없는 항목(지금 요일)은 닫히기만 해요")
    func selectedOnlyCloses() throws {
        var done: [MealDishMenu.Action] = [], closed: [LiftedMenu.Outcome] = []
        let items = MealDishMenu.items(for: 3, isDone: true) { done.append($0) }
        let presenter = LiftedMenuPresenter()
        presenter.present(LiftedMenu(sourceID: UUID(), origin: .zero, title: "", items: items, preview: AnyView(EmptyView())) { closed.append($0) })
        presenter.perform(try #require(items.first { $0.state == .selected }))
        #expect(done.isEmpty && closed == [.dismissed] && presenter.menu == nil)
        for item in items { item.action?() }
        #expect(done == [1, 2, 4, 5, 6, 7].map { .assign($0) } + [.toggle(.restore), .assign(nil), .delete])
    }

    @Test("글자 칸 · 떼어 내기 손잡이에서 시작한 꾹 누르기는 받지 않아요")
    func excluded() {
        let scroll = UIScrollView(), row = UIView(), text = UITextView(), inside = UIView(), handle = MealPeelHandle.HandleView()
        scroll.addSubview(row)
        scroll.addSubview(text)
        scroll.addSubview(handle)
        text.addSubview(inside)
        typealias Catcher = LongPressCatcher.CatcherView
        #expect(Catcher.accepts(row))
        #expect(!Catcher.accepts(text) && !Catcher.accepts(inside) && !Catcher.accepts(handle))
    }

    @Test("누른 자리의 줄: 줄 칸 44 안에서 가까운 줄 · 사이가 좁아도 하나만")
    func pressedRow() {
        let a = UUID(), b = UUID()
        let frames = [a: CGRect(x: 60, y: 100, width: 80, height: 28), b: CGRect(x: 60, y: 140, width: 80, height: 28)]
        #expect(MealPlannerView.pressedRow(at: CGPoint(x: 300, y: 93), frames: frames) == a)
        #expect(MealPlannerView.pressedRow(at: CGPoint(x: 60, y: 133), frames: frames) == a)
        #expect(MealPlannerView.pressedRow(at: CGPoint(x: 60, y: 135), frames: frames) == b)
        #expect(MealPlannerView.pressedRow(at: CGPoint(x: 60, y: 177), frames: frames) == nil)
    }

    @Test("꾹 누르기 안내: 앞 버전에서 올라오면(저장한 것 없음) 아직 안 본 것이고, 한 번 보면 계속 본 거예요")
    func pressHintRecord() throws {
        let suite = "LiftedMenuTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: MealSwitchHintRecord.key) // 앞 버전이 남긴 다른 기록과 상관없어요
        #expect(!MealPressHintRecord(defaults: defaults).isShown)
        MealPressHintRecord(defaults: defaults).markShown()
        #expect(MealPressHintRecord(defaults: defaults).isShown)
    }

    @Test("꾹 누른 만큼 지나면 메뉴를 못 열 때도 알리고, 새로 손이 닿으면 지워요")
    func longTouch() {
        let catcher = LongPressCatcher.CatcherView()
        var events: [Bool] = []
        catcher.onLongTouch = { events.append($0) }
        #expect(!catcher.gestureRecognizerShouldBegin(catcher.press)) // `canPress`가 false
        #expect(events == [true])
        _ = catcher.gestureRecognizer(catcher.press, shouldReceive: UITouch())
        #expect(events == [true, false])
    }

    @Test("가져오기 카드는 귀퉁이 종이 위 8 (Figma 1888:43435: 카드 아래 끝 714 · 화면 874)")
    func importCard() {
        #expect(MealPlanView.Layout.importCardBottom == 160)
        #expect(MealPlanView.Layout.importCardBottom - MealSwitchPaper.artSize.height == 8)
    }
}
