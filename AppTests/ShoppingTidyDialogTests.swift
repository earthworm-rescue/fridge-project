import Foundation
import SwiftData
import Testing
import SwiftUI
import UIKit
import DesignSystem
@testable import Fridge

/// 정리 때 다른 칸에 있는 같은 재료 → 얼럿 캐러셀 (결정 2026-12-19) — 나누기 · 옮기기 · 두기 · 실행취소 · 상태.
@MainActor
@Suite("Shopping tidy dialog")
struct ShoppingTidyDialogTests {
    let container: ModelContainer
    let context: ModelContext
    let store: ShoppingStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date
    let earlier: Date

    init() throws {
        container = Persistence.memoryContainer()
        context = ModelContext(container)
        try KitchenSeeder.seed(into: context)
        store = ShoppingStore(context: context, calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9))!
        earlier = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!
    }

    private var inventory: KitchenInventory { KitchenInventory(context: context) }

    private func bought(_ name: String, to space: SpaceKey? = nil, _ compartment: String? = nil) throws -> ShoppingItem {
        let item = try store.add(name: name, at: now)
        if let space, let compartment { try store.setCustomCompartment(item, space: space, compartment: compartment, at: now) }
        try store.setBought(item, true, at: now)
        return item
    }

    private func owned(_ key: String, _ space: SpaceKey, _ compartment: String, percent: Int? = 20) throws -> OwnedItem {
        let item = try #require(try inventory.add(ingredientKey: key, to: space, compartmentKey: compartment, at: earlier))
        item.setAmountPercent(space.tracksAmount ? percent : nil)
        try context.save()
        return item
    }

    @Test("묻는 줄: 내 주방에 있는데 장보기에서 다른 칸(다른 공간 포함)으로 바꾼 줄만")
    func questionsOnlyForMovedRows() throws {
        _ = try owned("orange_juice", .fridge, "drinks")
        _ = try owned("milk", .fridge, "dairyEgg")
        _ = try owned("carrot", .fridge, "vegetablesFruit")
        let juice = try bought("오렌지주스", to: .fridge, "others")      // 같은 공간 다른 칸 → 묻기
        let milk = try bought("우유", to: .freezer, "snacksIce")          // 다른 공간 → 묻기
        _ = try bought("당근")                                           // 안 바꾼 줄 → 지금 규칙
        _ = try bought("두부", to: .fridge, "others")                     // 내 주방에 없음 → 새로
        let questions = store.tidyQuestions(at: now)
        #expect(questions.map(\.id) == [juice.id, milk.id])
        #expect(questions[0].from == .init(space: .fridge, compartment: "drinks"))
        #expect(questions[0].to == .init(space: .fridge, compartment: "others"))
        #expect(questions[1].to == .init(space: .freezer, compartment: "snacksIce"))
        // 묻기만 하고 아무것도 저장하지 않아요
        #expect(!juice.isStored && !milk.isStored)
    }

    @Test("같은 칸으로 정한 줄은 묻지 않고 양만 채워요")
    func sameCompartmentFillsWithoutAsking() throws {
        let juiceOwned = try owned("orange_juice", .fridge, "others")
        _ = try bought("오렌지주스", to: .fridge, "others")
        #expect(store.tidyQuestions(at: now).isEmpty)
        try store.tidy(at: now)
        #expect(juiceOwned.amountPercent == 100 && juiceOwned.compartmentKey == "others")
    }

    @Test("바꾼 칸으로 옮기기: 원래 재료를 고른 칸으로 옮기고 양 100, addedAt 그대로, 한 곳에만 · 실행취소로 전 자리 · 전 양")
    func moveThenUndo() throws {
        let milkOwned = try owned("milk", .fridge, "dairyEgg", percent: 30)
        let previousUpdated = milkOwned.updatedAt
        let milk = try bought("우유", to: .freezer, "snacksIce")
        let result = try store.tidy(answers: [milk.id: .move], at: now)
        #expect(result.count == 1 && milk.isStored)
        #expect(milkOwned.spaceKey == "freezer" && milkOwned.compartmentKey == "snacksIce")
        #expect(milkOwned.amountPercent == 100 && milkOwned.addedAt == earlier)
        let all = SpaceKey.allCases.flatMap { inventory.items(in: $0) }.filter { $0.ingredientKey == "milk" }
        #expect(all.count == 1)
        try store.undoTidy(result, at: now)
        #expect(milkOwned.spaceKey == "fridge" && milkOwned.compartmentKey == "dairyEgg")
        #expect(milkOwned.amountPercent == 30 && milkOwned.updatedAt == previousUpdated)
        #expect(!milk.isStored)
    }

    @Test("양념 칸으로 옮기면 양 nil, 양념에서 나오면 양 100 · 실행취소로 전 양(nil)")
    func moveAcrossSeasoning() throws {
        let item = try store.add(name: "곤드레나물", at: now)
        try store.setCustomCompartment(item, space: .seasoning, compartment: "pastesSauces", at: now)
        try store.setBought(item, true, at: now)
        let custom = try #require(try inventory.addCustom(name: "곤드레나물", space: .freezer, compartment: "riceBread", at: earlier))
        custom.setAmountPercent(40)
        var result = try store.tidy(answers: [item.id: .move], at: now)
        #expect(custom.spaceKey == "seasoning" && custom.amountPercent == nil)
        try store.undoTidy(result, at: now)
        #expect(custom.spaceKey == "freezer" && custom.amountPercent == 40)

        custom.spaceKey = "seasoning"; custom.compartmentKey = "pastesSauces"; custom.setAmountPercent(nil)
        try store.setBought(item, false, at: now) // 산 줄의 칸은 체크를 풀어야 고쳐요
        try store.setCustomCompartment(item, space: .fridge, compartment: "others", at: now)
        try store.setBought(item, true, at: now)
        result = try store.tidy(answers: [item.id: .move], at: now)
        #expect(custom.spaceKey == "fridge" && custom.amountPercent == 100)
        try store.undoTidy(result, at: now)
        #expect(custom.spaceKey == "seasoning" && custom.amountPercent == nil)
    }

    @Test("원래 칸에 두기(답이 없을 때도): 원래 칸에서 양만 채우고 새로 만들지 않아요")
    func keepFillsInPlace() throws {
        let juiceOwned = try owned("orange_juice", .fridge, "drinks")
        let juice = try bought("오렌지주스", to: .freezer, "snacksIce")
        let result = try store.tidy(answers: [juice.id: .keep], at: now)
        #expect(juiceOwned.spaceKey == "fridge" && juiceOwned.compartmentKey == "drinks" && juiceOwned.amountPercent == 100)
        #expect(!inventory.items(in: .freezer).contains { $0.ingredientKey == "orange_juice" })
        try store.undoTidy(result, at: now)
        #expect(juiceOwned.amountPercent == 20)
    }

    @Test("여러 곳에 있으면 고른 공간에 있는 것을 원래 칸으로 물어요")
    func prefersSameSpace() throws {
        _ = try owned("milk", .fridge, "dairyEgg")
        let inFreezer = try owned("milk", .freezer, "riceBread")
        _ = try bought("우유", to: .freezer, "snacksIce")
        let question = try #require(store.tidyQuestions(at: now).first)
        #expect(question.ownedID == inFreezer.id)
        #expect(question.from == .init(space: .freezer, compartment: "riceBread"))
    }

    @Test("섞어서: 묻는 줄 · 바로 넣는 줄을 한 번에 정리, 실행취소 하나로 모두")
    func mixedTidyUndo() throws {
        let milkOwned = try owned("milk", .fridge, "dairyEgg")
        let milk = try bought("우유", to: .fridge, "others")
        let carrot = try bought("당근")
        let result = try store.tidy(answers: [milk.id: .move], at: now)
        #expect(result.count == 2 && milk.isStored && carrot.isStored)
        #expect(milkOwned.compartmentKey == "others")
        #expect(inventory.items(in: .fridge).contains { $0.ingredientKey == "carrot" })
        try store.undoTidy(result, at: now)
        #expect(milkOwned.compartmentKey == "dairyEgg")
        #expect(!inventory.items(in: .fridge).contains { $0.ingredientKey == "carrot" })
        #expect(!milk.isStored && !carrot.isStored)
    }

    // MARK: 중간에 닫기 (결정 2026-12-22 — 사용자 "벌써 정리 한 건 반영 하게끔 하면 안돼?" + 답 안 한 장은 "장보기에 남기기")

    /// 4장 중 2장 답하고 닫기 — 화면 `dismissTidy`와 같은 호출 (`tidy(answers: state.answers, skipUnanswered: true)`).
    @Test("중간에 닫기: 답한 2장 + 묻지 않는 줄은 정리, 답 안 한 2장은 장보기에 남음 · 실행취소로 모두 되돌림")
    func midCloseAppliesAnswered() throws {
        let juiceOwned = try owned("orange_juice", .fridge, "drinks")
        let milkOwned = try owned("milk", .fridge, "dairyEgg")
        let eggOwned = try owned("egg", .fridge, "dairyEgg", percent: 30)
        let appleOwned = try owned("apple", .fridge, "vegetablesFruit", percent: 40)
        let juice = try bought("오렌지주스", to: .fridge, "others")
        let milk = try bought("우유", to: .freezer, "snacksIce")
        let egg = try bought("계란", to: .fridge, "others")
        let apple = try bought("사과", to: .fridge, "others")
        let carrot = try bought("당근")                          // 묻지 않는 줄
        var state = try #require(TidyDialogState(questions: store.tidyQuestions(at: now)))
        #expect(state.questions.map(\.id) == [juice.id, milk.id, egg.id, apple.id])
        state.choose(.move)   // 오렌지주스 → 냉장 기타
        state.choose(.keep)   // 우유 → 원래 칸
        #expect(!state.isFinished && state.title.hasSuffix("(3/4)"))

        let result = try store.tidy(answers: state.answers, skipUnanswered: true, at: now)
        #expect(result.count == 3)
        #expect(juice.isStored && milk.isStored && carrot.isStored)
        #expect(!egg.isStored && !apple.isStored)
        #expect(juiceOwned.compartmentKey == "others" && juiceOwned.amountPercent == 100)
        #expect(milkOwned.compartmentKey == "dairyEgg" && milkOwned.amountPercent == 100)
        #expect(inventory.items(in: .fridge).contains { $0.ingredientKey == "carrot" })
        // 답 안 한 재료는 손대지 않아요
        #expect(eggOwned.compartmentKey == "dairyEgg" && eggOwned.amountPercent == 30)
        #expect(appleOwned.compartmentKey == "vegetablesFruit" && appleOwned.amountPercent == 40)
        #expect(!inventory.items(in: .fridge).contains { $0.ingredientKey == "egg" && $0.id != eggOwned.id })

        // 다시 `정리`: 남은 두 줄만 1쪽부터
        let reopened = try #require(TidyDialogState(questions: store.tidyQuestions(at: now)))
        #expect(reopened.questions.map(\.id) == [egg.id, apple.id])
        #expect(reopened.title == TidyDialogState.baseTitle + " (1/2)")
        #expect(reopened.currentAnswer == nil)

        // 실행취소: 정리한 것만 되돌려요
        try store.undoTidy(result, at: now)
        #expect(!juice.isStored && !milk.isStored && !carrot.isStored)
        #expect(juiceOwned.compartmentKey == "drinks" && juiceOwned.amountPercent == 20)
        #expect(milkOwned.amountPercent == 20)
        #expect(!inventory.items(in: .fridge).contains { $0.ingredientKey == "carrot" })
        #expect(store.tidyQuestions(at: now).map(\.id) == [juice.id, milk.id, egg.id, apple.id])
    }

    @Test("중간에 닫기: 첫 장에서 바로 닫으면 묻지 않는 줄만 정리, 그것도 없으면 아무것도 안 바뀜(토스트 없음)")
    func midCloseOnFirstPage() throws {
        _ = try owned("orange_juice", .fridge, "drinks")
        let juice = try bought("오렌지주스", to: .fridge, "others")
        let state = try #require(TidyDialogState(questions: store.tidyQuestions(at: now)))
        let result = try store.tidy(answers: state.answers, skipUnanswered: true, at: now)
        #expect(result.count == 0)   // 화면은 0이면 토스트를 안 띄워요 (`finishTidy`)
        #expect(!juice.isStored)
        #expect(store.tidyQuestions(at: now).map(\.id) == [juice.id])
    }

    @Test("끝까지 고르기는 그대로: 답 없는 줄은 원래 칸에 두기(skipUnanswered 기본 꺼짐)")
    func normalFinishUnchanged() throws {
        let juiceOwned = try owned("orange_juice", .fridge, "drinks")
        let juice = try bought("오렌지주스", to: .fridge, "others")
        let result = try store.tidy(answers: [:], at: now)
        #expect(result.count == 1 && juice.isStored)
        #expect(juiceOwned.compartmentKey == "drinks" && juiceOwned.amountPercent == 100)
    }

    // MARK: 캐러셀 상태

    private func questions(_ count: Int) -> [ShoppingStore.TidyQuestion] {
        (0..<count).map { _ in
            .init(id: UUID(), name: "우유", ownedID: UUID(), from: .init(space: .fridge, compartment: "dairyEgg"),
                  to: .init(space: .freezer, compartment: "snacksIce"))
        }
    }

    @Test("캐러셀: 고르면 다음 장, 마지막 장까지 고르면 끝 · 쪽 표시 1/3, 하나면 숨김")
    func carouselAdvances() throws {
        #expect(TidyDialogState(questions: []) == nil)
        #expect(TidyDialogState(questions: questions(1))?.pageText == nil)
        let qs = questions(3)
        var state = try #require(TidyDialogState(questions: qs))
        #expect(state.pageText == "1/3")
        state.choose(.move)
        #expect(state.pageText == "2/3" && !state.isFinished)
        state.choose(.keep)
        state.choose(.move)
        #expect(state.isFinished)
        #expect(state.answers == [qs[0].id: .move, qs[1].id: .keep, qs[2].id: .move])
    }

    @Test("캐러셀: 밀어서 앞 장으로 돌아가 다시 고르면 답이 바뀌어요, 첫 장에선 그대로")
    func carouselGoBack() throws {
        let qs = questions(2)
        var state = try #require(TidyDialogState(questions: qs))
        state.goBack()
        #expect(state.index == 0)
        state.choose(.move)
        state.goBack()
        #expect(state.index == 0 && state.currentAnswer == .move)
        state.choose(.keep)
        #expect(state.index == 1 && state.answers[qs[0].id] == .keep)
        state.choose(.keep)
        #expect(state.isFinished)
    }

    @Test("문구: 제목은 모든 장 같음, 자리 글자 `공간>칸`, 라벨 · 버튼 (시안 1775:34266)")
    func dialogCopy() {
        #expect(ShoppingView.tidyTitle == "이 재료는 어디에 옮길까요?")
        #expect(ShoppingView.tidyFromLabel == "원래 칸" && ShoppingView.tidyToLabel == "바꾼 칸")
        #expect(ShoppingView.tidyMoveTitle == "바꾼 칸으로 옮기기" && ShoppingView.tidyKeepTitle == "원래 칸에 두기")
        #expect(ShoppingView.tidyPlaceText(space: "냉장", compartment: "음료") == "냉장>음료")
        #expect(ShoppingView.tidyPlaceText(space: "냉동", compartment: "밥, 면, 빵") == "냉동>밥, 면, 빵")
    }

    @Test("카드 값: 재료 이름 · 원래 칸 → 바꾼 칸을 상태에서 바로")
    func cardValues() throws {
        let qs = questions(2)
        var state = try #require(TidyDialogState(questions: qs))
        #expect(state.card == .init(id: qs[0].id, name: "우유",
                                    from: .init(space: .fridge, compartment: "dairyEgg"),
                                    to: .init(space: .freezer, compartment: "snacksIce")))
        state.choose(.move)
        #expect(state.card.id == qs[1].id)
    }

    // MARK: 제목 쪽 번호 · 쪽 점 (결정 2026-12-20, `장보기 indicator` 1791:36614)

    @Test("제목: 끝에 (5/20), 재료 하나면 번호 없음")
    func titleWithPage() throws {
        #expect(TidyDialogState.title(index: 4, count: 20) == "이 재료는 어디에 옮길까요? (5/20)")
        #expect(TidyDialogState.title(index: 0, count: 5) == "이 재료는 어디에 옮길까요? (1/5)")
        #expect(TidyDialogState.title(index: 0, count: 1) == "이 재료는 어디에 옮길까요?")
        var state = try #require(TidyDialogState(questions: questions(3)))
        #expect(state.title == "이 재료는 어디에 옮길까요? (1/3)")
        state.choose(.move)
        #expect(state.title == "이 재료는 어디에 옮길까요? (2/3)")
        let single = try #require(TidyDialogState(questions: questions(1)))
        #expect(single.title == "이 재료는 어디에 옮길까요?" && single.dots.isEmpty)
    }

    /// 점 크기들, 현재 점 자리는 `*` 표시 (예: "6* 6 6 4 2").
    private func pattern(_ dots: [TidyPageDots.Dot]) -> String {
        dots.map { "\(Int($0.size))\($0.isCurrent ? "*" : "")" }.joined(separator: " ")
    }

    /// 첫 장부터 `page`(1부터) 장까지 앞으로 넘긴 상태.
    private func state(count: Int, forwardTo page: Int) throws -> TidyDialogState {
        var state = try #require(TidyDialogState(questions: questions(count)))
        for _ in 1..<page { state.choose(.move) }
        #expect(state.index == page - 1)
        return state
    }

    @Test("점: 1 · 2 · 5장 — 1장은 없음, 5장 이하는 모두 6")
    func dotsFewPages() throws {
        #expect(try state(count: 1, forwardTo: 1).dots.isEmpty)
        #expect(pattern(try state(count: 2, forwardTo: 1).dots) == "6* 6")
        #expect(pattern(try state(count: 2, forwardTo: 2).dots) == "6 6*")
        #expect(pattern(try state(count: 5, forwardTo: 1).dots) == "6* 6 6 6 6")
        #expect(pattern(try state(count: 5, forwardTo: 3).dots) == "6 6 6* 6 6")
        #expect(pattern(try state(count: 5, forwardTo: 5).dots) == "6 6 6 6 6*")
    }

    @Test("점: 20장 앞으로 — Figma 1/20 · 3/20 · 4/20 · 5/20 · 18/20 · 19/20 · 20/20")
    func dotsTwentyForward() throws {
        let expected: [Int: String] = [
            1: "6* 6 6 4 2",
            2: "6 6* 6 4 2",
            3: "6 6 6* 4 2",
            4: "4 6 6 6* 4 2",
            5: "2 4 6 6 6* 4 2",
            18: "2 4 6 6 6* 4 2",
            19: "2 4 6 6 6* 4",
            20: "2 4 6 6 6*",
        ]
        for (page, dots) in expected {
            #expect(pattern(try state(count: 20, forwardTo: page).dots) == dots, "page \(page)/20")
        }
    }

    @Test("점: 6장 — 앞으로 끝까지")
    func dotsSixPages() throws {
        let expected = ["6* 6 6 4 2", "6 6* 6 4 2", "6 6 6* 4 2", "4 6 6 6* 4 2", "2 4 6 6 6* 4", "2 4 6 6 6*"]
        for (offset, dots) in expected.enumerated() {
            #expect(pattern(try state(count: 6, forwardTo: offset + 1).dots) == dots, "page \(offset + 1)/6")
        }
    }

    @Test("점: 뒤로 — 묶음 처음을 넘을 때만 한 칸 당겨요 (앞으로의 거울)")
    func dotsBackward() throws {
        var state = try state(count: 20, forwardTo: 5) // 묶음 3–5장
        #expect(pattern(state.dots) == "2 4 6 6 6* 4 2")
        state.goBack() // 4/20: 묶음 그대로
        #expect(pattern(state.dots) == "2 4 6 6* 6 4 2")
        state.goBack() // 3/20: 묶음 그대로
        #expect(pattern(state.dots) == "2 4 6* 6 6 4 2")
        state.goBack() // 2/20: 묶음 2–4장으로 당김
        #expect(pattern(state.dots) == "4 6* 6 6 4 2")
        state.goBack() // 1/20: 묶음 1–3장
        #expect(pattern(state.dots) == "6* 6 6 4 2")
        state.choose(.move) // 다시 앞으로 2/20: 묶음 그대로
        #expect(pattern(state.dots) == "6 6* 6 4 2")

        var end = try self.state(count: 20, forwardTo: 20)
        end.goBack() // 19/20: 묶음 18–20장 그대로
        #expect(pattern(end.dots) == "2 4 6 6* 6")
        end.goBack() // 18/20
        #expect(pattern(end.dots) == "2 4 6* 6 6")
        end.goBack() // 17/20: 묶음 17–19장
        #expect(pattern(end.dots) == "2 4 6* 6 6 4")
    }

    // MARK: 카드 그림 — 앱에 없는 재료는 Etc (사용자 결정 2026-12-22 (가), Figma `Illust/Ingredient/Etc` 1791:34798)

    @Test("카드 그림: 앱 재료는 그 재료, 앱에 없는 재료는 Etc 32×16")
    func cardIllustration() throws {
        let (juice, juiceCell) = ShoppingView.tidyIllustrationAsset(ingredientKey: "orange_juice")
        #expect(juice == "orange_juice" && juiceCell == ShelfCellSize(width: 1, height: 2))
        for key in [nil, "없는_재료"] as [String?] {
            let (asset, cell) = ShoppingView.tidyIllustrationAsset(ingredientKey: key)
            #expect(asset == "etc")
            let fit = TidyMoveCard<EmptyView>.illustrationSide / max(cell.points.width, cell.points.height)
            #expect(cell.points.width * fit == 32 && cell.points.height * fit == 16)
        }
    }

    @Test("Etc 그림 에셋: 선반 36×18 · 카드 52×26 (Figma 컴포넌트 36×18)")
    func etcAsset() throws {
        let shelf = try #require(UIImage(named: IngredientCatalog.Unknown.assetName))
        #expect(shelf.size == CGSize(width: 36, height: 18))
        let card = try #require(UIImage(named: IngredientIllustration.cardAssetName(IngredientCatalog.Unknown.assetName)))
        #expect(card.size == CGSize(width: 52, height: 26))
    }
}
