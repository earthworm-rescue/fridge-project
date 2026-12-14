import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
import DesignSystem
@testable import Fridge

@Suite("Shopping screen")
@MainActor
struct ShoppingViewTests {
    @Test("토스트 문구 (명세 3-7 · 결정 12-13)")
    func toastMessages() {
        #expect(CountText.visible(ShoppingView.boughtMessage(count: 1)) == "재료를 샀어요.")
        #expect(CountText.visible(ShoppingView.boughtMessage(count: 3)) == "재료 3개를 샀어요.")
        #expect(CountText.visible(ShoppingView.deletedMessage(count: 1)) == "재료를 삭제했어요.")
        #expect(CountText.visible(ShoppingView.deletedMessage(count: 2)) == "재료 2개를 삭제했어요.")
        #expect(CountText.visible(ShoppingView.tidyMessage(count: 4)) == "재료 4개를 내 주방에 넣었어요.")
        #expect(CountText.visible(ShoppingView.addedMessage(count: 2, skipped: 0)) == "2개를 추가했어요.")
        #expect(CountText.visible(ShoppingView.addedMessage(count: 2, skipped: 1)).hasPrefix("2개를 추가했어요."))
        #expect(CountText.visible(ShoppingView.pageFullMessage) == "한 주에 99개까지 적을 수 있어요.")
        #expect(ShoppingView.pencilEmptyHint == "산 재료에만 쭉 그어 주세요!")
    }

    @Test("VoiceOver 줄 이름: 이름, 분류, 샀어요 / 내 주방에 넣었어요")
    func rowLabel() {
        #expect(ShoppingView.rowLabel(name: "당근", category: "냉장", bought: false, stored: false) == "당근, 냉장")
        #expect(ShoppingView.rowLabel(name: "당근", category: "냉장", bought: true, stored: false) == "당근, 냉장, 샀어요")
        #expect(ShoppingView.rowLabel(name: "당근", category: nil, bought: true, stored: true) == "당근, 내 주방에 넣었어요")
        #expect(ShoppingView.rowLabel(name: "", category: nil, bought: false, stored: false) == "빈 줄")
    }

    @Test("오른쪽 밀기 샀음: 안 그은 · 이름 있는 줄만")
    func swipeBought() {
        let item = ShoppingItem(ingredientKey: nil, name: "당근", addedAt: .now)
        #expect(ShoppingView.swipeBoughtAllowed(item))
        item.isBought = true
        #expect(!ShoppingView.swipeBoughtAllowed(item))
        #expect(!ShoppingView.swipeBoughtAllowed(ShoppingItem(ingredientKey: nil, name: "", addedAt: .now)))
    }

    @Test("체크 칸 누르기: 안 산 줄 → 샀어요, 산 줄 → 안 산 걸로, 넣은 줄 · 빈 줄은 없음")
    func checkTap() {
        let item = ShoppingItem(ingredientKey: nil, name: "당근", addedAt: .now)
        #expect(ShoppingView.checkTapAction(item) == .buy)
        item.isBought = true
        #expect(ShoppingView.checkTapAction(item) == .unbuy)
        item.storedAt = .now
        #expect(item.isStored)
        #expect(ShoppingView.checkTapAction(item) == nil)
        #expect(ShoppingView.checkTapAction(ShoppingItem(ingredientKey: nil, name: "", addedAt: .now)) == nil)
    }

    @Test("머리 체크 칸: 안 산 줄이 있으면 모두 샀어요, 모두 샀으면 모두 안 산 걸로, 넣은 줄 · 빈 줄 제외, 대상 없으면 없음")
    func headerCheck() {
        let carrot = ShoppingItem(ingredientKey: nil, name: "당근", addedAt: .now)
        let tomato = ShoppingItem(ingredientKey: nil, name: "토마토", addedAt: .now)
        tomato.isBought = true
        let apple = ShoppingItem(ingredientKey: nil, name: "사과", addedAt: .now)
        apple.isBought = true
        apple.storedAt = .now
        let blank = ShoppingItem(ingredientKey: nil, name: "", addedAt: .now)
        let all = [carrot, tomato, apple, blank]

        #expect(ShoppingView.headerCheckAction(all) == .buyAll([carrot.id]))
        #expect(!ShoppingView.headerChecked(all))
        #expect(ShoppingView.headerCheckAction(all)?.spokenName == "모두 샀어요")

        carrot.isBought = true
        #expect(ShoppingView.headerCheckAction(all) == .unbuyAll([carrot.id, tomato.id]))
        #expect(ShoppingView.headerChecked(all))
        #expect(ShoppingView.headerCheckAction(all)?.spokenName == "모두 안 산 걸로")

        // 대상 없음: 빈 목록 · 넣은 줄 · 빈 줄만
        #expect(ShoppingView.headerCheckAction([]) == nil)
        #expect(ShoppingView.headerCheckAction([apple, blank]) == nil)
        #expect(!ShoppingView.headerChecked([apple, blank]))
    }

    @Test("안 산 걸로 되돌리면 그 줄을 되돌리는 \"샀어요\" 토스트만 내려요 (QA B4)")
    func toastDismissOnUnbuy() {
        let a = UUID(), b = UUID(), c = UUID()
        let bought = ShoppingToast(message: ShoppingView.boughtMessage(count: 2), icon: .ds(.pencil),
                                   undo: [.bought(a), .bought(b)])
        #expect(ShoppingView.toastCovers(bought, unbought: [a]))
        #expect(ShoppingView.toastCovers(bought, unbought: [c, b]))
        #expect(!ShoppingView.toastCovers(bought, unbought: [c]))
        #expect(!ShoppingView.toastCovers(nil, unbought: [a]))
        // 다른 토스트(실행취소 없음 · 담기)는 그대로
        #expect(!ShoppingView.toastCovers(ShoppingToast(message: ShoppingView.pageFullMessage, icon: nil), unbought: [a]))
        #expect(!ShoppingView.toastCovers(ShoppingToast(message: "", icon: .cart, undo: [.inserted(a)]), unbought: [a]))
    }

    @Test("주간 아스키 그림 5장: 21줄 이하 · 폭이 영수증(354) 안")
    func asciiArt() {
        #expect(ShoppingAsciiArt.count == 5)
        for index in 0..<ShoppingAsciiArt.count {
            let lines = ShoppingAsciiArt.lines(index)
            #expect(!lines.isEmpty && lines.count <= 21)
            let width = CGFloat(lines.map(\.count).max() ?? 0) * ShoppingAsciiArt.advance
            #expect(width > 0 && width <= 354)
        }
        #expect(ShoppingAsciiArt.height == 126)
    }

    @Test("테이프 띠 높이 20 (결정 12-13)")
    func tapeHeight() {
        #expect(ShoppingTapeMark.height == 20)
    }
}

@Suite("Shopping screen — QA 고침")
@MainActor
struct ShoppingViewQAFixTests {
    @Test("빈 장 안내 글: 키보드가 있든 없든 Body Large 18/28 (결정 d3c3aa0)")
    func placeholderFont() {
        #expect(ShoppingView.placeholderFont.size == 18)
        #expect(ShoppingView.placeholderFont.lineHeight == 28)
    }

    @Test("툴팁 ①: 첫 줄 28 아래 8 → 36 (디자인 재확인 R1)")
    func firstTooltipTop() {
        #expect(ShoppingView.firstTooltipTop == 36)
    }

    @Test("누르는 자리 44: 정리 알약 40 + 사방 2, 새 재료 적기 44 (QA B4)")
    func hitAreas() {
        #expect(40 + ShoppingView.tidyHitOutset * 2 == 44)
        #expect(ShoppingView.newLineHitHeight == 44)
    }

    @Test("밀기 버튼은 그 줄 · 그 쪽이 열렸을 때만 접근성에 보여요 (QA B3)")
    func swipeButtonAccessibility() {
        let id = UUID()
        typealias Open = ShoppingView.OpenSwipe
        #expect(!ShoppingView.swipeButtonVisible(open: nil, id: id, edge: .leading))
        #expect(ShoppingView.swipeButtonVisible(open: Open(id: id, edge: .leading), id: id, edge: .leading))
        #expect(!ShoppingView.swipeButtonVisible(open: Open(id: id, edge: .leading), id: id, edge: .trailing))
        #expect(!ShoppingView.swipeButtonVisible(open: Open(id: UUID(), edge: .trailing), id: id, edge: .trailing))
    }

    @Test("수정테이프 띠: 지워지는 줄(판정된 줄)만 보여요 — 지나가기만 한 줄은 안 그려요 (2026-12-14 휴대폰 피드백)")
    func tapeShowsOnlyErasedRows() {
        let passed = UUID(), erased = UUID(), other = UUID()
        let marks = [passed: ShoppingTapeMark(y: 10, minX: 0, maxX: 30),
                     erased: ShoppingTapeMark(y: 54, minX: 0, maxX: 120)]
        #expect(ShoppingTapeMark.shownIDs(marks: marks, judged: []).isEmpty)
        #expect(ShoppingTapeMark.shownIDs(marks: marks, judged: [erased]) == [erased])
        #expect(ShoppingTapeMark.shownIDs(marks: marks, judged: [other, erased]) == [erased])
    }

    @Test("담기 강조 띠: 글자 폭 + 양옆 4, 받는 자리가 글자 폭뿐이어도 마지막 글자까지 덮어요 (2026-12-14 휴대폰 피드백)")
    func arrivalMarkCoversWholeName() {
        func width<V: View>(_ view: V, in proposed: CGFloat) -> CGFloat {
            let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, .large))
            return host.sizeThatFits(in: CGSize(width: proposed, height: 100)).width
        }
        for name in ["무", "요거트", "굴소스", "스리라차", "바질페스토", "양송이 버섯", "냉동라즈베리", "그릭요거트플레인무가당"] {
            let text = width(Text(name).dsFont(DSFont.bodyLarge).lineLimit(1).fixedSize(), in: 1000)
            // 장보기 줄처럼 이름 칸 폭만 받아도 (예전엔 여기서 양옆 8만큼 글자가 줄어 끝 글자가 남았어요)
            let mark = width(MealArrivalMark(name: name), in: text)
            #expect(abs(mark - (text + 2 * MealArrivalHighlight.overhang)) < 0.5, "\(name): \(mark) vs \(text)")
        }
    }

    @Test("아래 빈 곳: 쓰지 않을 땐 연필 · 테이프 그림 위 끝(256) + 16, 쓰는 중엔 예전 값 (결정 e0cd42d)")
    func bottomSpace() {
        typealias L = ShoppingView.Layout
        #expect(L.stationeryTop == 256)
        #expect(L.bottomSpace(viewportHeight: 700, editing: false) == 272)
        #expect(L.bottomSpace(viewportHeight: 700, editing: true) == 220)
        #expect(L.bottomSpace(viewportHeight: 400, editing: true) == 220)
        // 아주 큰 화면은 1/4 규칙이 더 커요.
        #expect(L.bottomSpace(viewportHeight: 1200, editing: false) == 300)
    }

    @Test("목록 머리 제목: ITEM(등록순) / ITEM(카테고리순), VoiceOver 정렬 값 (결정 29b8f19)")
    func headerTitle() {
        #expect(ShoppingRules.SortOrder.written.headerTitle == "ITEM(등록순)")
        #expect(ShoppingRules.SortOrder.category.headerTitle == "ITEM(카테고리순)")
        #expect(ShoppingRules.SortOrder.written.spokenName == "등록순")
        #expect(ShoppingRules.SortOrder.category.spokenName == "카테고리순")
    }

    @Test("목록 머리: 긴 ITEM(카테고리순)도 xLarge까지 안 잘리고 정렬 버튼 · CATEGORY와 안 겹쳐요 (402 화면, 영수증 안 362)")
    func headerTitleFits() {
        func width(_ text: String, _ size: DynamicTypeSize) -> CGFloat {
            let view = Text(text).dsFont(DSFont.monoBody).fixedSize().environment(\.dynamicTypeSize, size)
            return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 1000, height: 100)).width
        }
        for size in [DynamicTypeSize.large, .xLarge] {
            let title = width(ShoppingRules.SortOrder.category.headerTitle, size)
            let category = width("CATEGORY", size)
            // 체크 29 + 32 + 제목 + 4 + 정렬 버튼 28 + 8 + CATEGORY ≤ 362
            let used = ReceiptColumns.checkWidth + ReceiptColumns.checkToName + title + DSSpacing.s1 + DSSize.s7
                + ReceiptColumns.nameToCategory + category
            #expect(used <= 362, "\(size): \(used)")
        }
    }

    @Test("테이프 띠는 이름 앞 4 ~ 이름 칸 끝 안에서만 (Figma Tape Trail x 77, 결정 5db0522 Q6)")
    func tapeBandStaysInNameColumn() {
        let columnMax = ShoppingTapeMark.nameColumnMaxX(receiptMaxX: 402)
        #expect(columnMax == 310, "\(columnMax)")
        // 손가락이 체크 칸(x 30)에서 분류 칸(x 370)까지
        let wide = ShoppingTapeMark(y: 0, minX: 30, maxX: 370).clamped(nameMinX: 81, columnMaxX: columnMax)
        #expect(wide.minX == 77 && wide.maxX == columnMax)
        // 이름 안에서만 지나가면 그대로
        let inside = ShoppingTapeMark(y: 0, minX: 90, maxX: 130).clamped(nameMinX: 81, columnMaxX: columnMax)
        #expect(inside.minX == 90 && inside.maxX == 130)
    }

    @Test("빈 줄을 남긴 채 앱이 꺼졌다 켜지면 화면을 열 때 정리해요 — 쓰는 중이면 그대로 (QA B2)")
    func leftoverBlankRowsClearedOnAppear() throws {
        let context = ModelContext(Persistence.memoryContainer())
        try KitchenSeeder.seed(into: context)
        let store = ShoppingStore(context: context)
        let now = Date.now
        let kept = try store.add(name: "당근", at: now)
        let erased = try store.add(name: "우유", at: now)
        // 글자를 다 지운 채 뒤로 → saveDraftInPlace가 빈 이름으로 저장
        _ = try store.saveDraft(erased, name: "", at: now)
        #expect(ShoppingView.clearLeftoverBlankRows(store: store, now: now, editing: true) == 0)
        #expect(store.items(inWeekOf: now).count == 2)
        #expect(ShoppingView.clearLeftoverBlankRows(store: store, now: now, editing: false) == 1)
        #expect(store.items(inWeekOf: now).map(\.id) == [kept.id])
    }
}
