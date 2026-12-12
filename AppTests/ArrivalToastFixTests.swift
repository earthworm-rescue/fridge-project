import CoreText
import Foundation
import SwiftData
import Testing
import UIKit
@testable import Fridge

/// QA 2026-12-13 도착 토스트 버그 3개: 탭 바 자리 튐 · "3 / 개는" 줄 갈라짐 · 99 근처 토스트 · 강조 안 보임(재현 안 됨).
@MainActor
@Suite("Arrival toast fixes")
struct ArrivalToastFixTests {
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        let container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    // MARK: 1. 탭 바 자리

    @Test("고르기를 닫으며 띄운 토스트: 앱 틀의 숨김 값이 아직 true여도 처음부터 탭 바 규칙 자리 (100)")
    func tabBarShownOverridesStaleHidden() {
        // 탭 바 위 끝 794, 화면 아래 874 (iPhone 17) → 탭 바 80 → 토스트 아래 끝 100.
        let top = HostedToast.tabBarTop(794, hidden: true, tabBarShown: true)
        #expect(top == 794)
        #expect(HostedToast.bottom(tabBarHeight: HostedToast.tabBarHeight(top: top, screenBottom: 874), minBottom: nil) == 100)
        // 고르기가 열려 있으면(선택한 메뉴 보기) 그대로 탭 바 없음 → 40.
        let hiddenTop = HostedToast.tabBarTop(794, hidden: true, tabBarShown: false)
        #expect(hiddenTop == nil)
        #expect(HostedToast.bottom(tabBarHeight: HostedToast.tabBarHeight(top: hiddenTop, screenBottom: 874), minBottom: nil) == 40)
        // 숨기지 않았으면 전과 같아요.
        #expect(HostedToast.tabBarTop(794, hidden: false, tabBarShown: false) == 794)
        // 키보드가 탭 바를 가리면(화면 아래 끝이 탭 바 위) 여전히 탭 바 없음 — 쓰는 중 자리는 `minBottom`이 정해요.
        #expect(HostedToast.tabBarHeight(top: HostedToast.tabBarTop(794, hidden: false, tabBarShown: true), screenBottom: 573) == nil)
    }

    @Test("자리 값이 바뀌면 다른 토스트로 봐요 (층이 다시 그려요)")
    func equalityIncludesTabBarShown() {
        let id = UUID()
        let a = HostedToast(id: id, message: "a", tabBarShown: false)
        let b = HostedToast(id: id, message: "a", tabBarShown: true)
        #expect(a != b)
    }

    @Test("도착 토스트만 제자리에서 나타나요 — 삭제 · 완료 · 꽉 참 등 다른 토스트는 전처럼 밀려 올라와요")
    func onlyArrivalAppearsInPlace() throws {
        #expect(MealPlanView.arrivalToast(insertedIDs: [UUID()], extra: nil)?.appearsInPlace == true)
        #expect(MealPlanView.arrivalToast(insertedIDs: [], extra: MealPlanView.movePartlyFullMessage(skipped: 1))?.appearsInPlace == true)
        #expect(MealToast(undoing: []).appearsInPlace == false)
        #expect(MealToast(erasing: []).appearsInPlace == false)
        #expect(MealToast(completing: [UUID()]).appearsInPlace == false)
        #expect(MealToast(message: MealPlanView.pageFullMessage, icon: nil).appearsInPlace == false)
        #expect(HostedToast(id: UUID(), message: "a").appearsInPlace == false)
    }

    // MARK: 2. 숫자 + 개

    /// 지금 화면에 뜨는 "n개" 토스트 문구 모두.
    private var countMessages: [String] {
        [
            MealPlanView.movedMessage(count: 3),
            MealPlanView.movedMessage(count: 12, extra: MealPlanView.movePartlyFullMessage(skipped: 3)),
            MealPlanView.movedMessage(count: 2, extra: MealPlanView.pageFullMessage),
            MealPlanView.movePartlyFullMessage(skipped: 3),
            MealPlanView.pageFullMessage,
            MealPlanView.completedMessage(count: 4),
            MealPlanView.erasedMessage(count: 5),
            AddedElsewhereNotice.message(addedKeys: ["milk", "egg"], currentSpace: .pantry) ?? "",
            AddedElsewhereNotice.message(addedKeys: ["milk", "egg", "frozen_strawberry"], currentSpace: .pantry) ?? "",
        ]
    }

    @Test("숫자와 뒤 글자(개 + 조사) 사이사이에 단어 이음표 · 보이는 글자는 그대로")
    func joinerPlacement() {
        #expect(CountText.count(3, "개는") == "3\u{2060}개\u{2060}는")
        #expect(CountText.count(99, "개까지") == "99\u{2060}개\u{2060}까\u{2060}지")
        #expect(CountText.visible(CountText.count(12, "개를")) == "12개를")
        for message in countMessages {
            #expect(!message.isEmpty)
            // 숫자 바로 뒤에 이음표 없이 '개'가 오는 곳이 없어요.
            #expect(message.range(of: "[0-9]개", options: .regularExpression) == nil, "\(message)")
            #expect(message.contains("\u{2060}개"), "\(message)")
        }
    }

    /// `text`를 `width` 폭에 놓았을 때 줄마다의 글자 (보이는 글자).
    private func lines(_ text: String, width: CGFloat) -> [String] {
        let font = UIFont.systemFont(ofSize: 15)
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 10_000), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
        let ns = text as NSString
        return (CTFrameGetLines(frame) as? [CTLine] ?? []).map {
            let range = CTLineGetStringRange($0)
            return CountText.visible(ns.substring(with: NSRange(location: range.location, length: range.length)))
        }
    }

    @Test("한글 줄 바꿈(음절 사이 어디서나)에서도 숫자와 '개…'가 한 줄에 — 이음표 없으면 갈라지는 폭이 있어요")
    func lineBreakKeepsCountTogether() {
        let message = MealPlanView.movedMessage(count: 9, extra: MealPlanView.movePartlyFullMessage(skipped: 3))
        let plain = CountText.visible(message)
        var plainSplits = 0
        for width in stride(from: CGFloat(60), through: 400, by: 1) {
            let joined = lines(message, width: width)
            #expect(joined.joined() == plain)
            for (line, next) in zip(joined, joined.dropFirst()) {
                // 줄이 숫자로 끝나고 다음 줄이 글자로 시작하면 갈라진 것.
                #expect(!(line.last?.isNumber == true && next.first?.isNumber == false), "폭 \(width): \(joined)")
            }
            let split = lines(plain, width: width)
            plainSplits += zip(split, split.dropFirst()).filter { $0.last?.isNumber == true && $1.first?.isNumber == false }.count
        }
        // 이음표 없는 문구는 어떤 폭에선 "3 / 개는"처럼 갈라져요 (QA가 본 그대로) — 이 테스트가 그걸 잡아낼 수 있다는 확인.
        #expect(plainSplits > 0)
    }

    // MARK: 3. 99 근처 도착 (재현 안 됨 — 계산 쪽 원인 후보를 막아 둬요)

    @Test("99 근처 어떤 조합이든: 담은 게 있으면 토스트가 꼭 있고, 옮긴 줄 ID는 저장된 새 줄 · 강조 대상과 같아요")
    func nearCapAlwaysToastAndIDs() throws {
        let dishes = DishCatalog.bundled.dishes
        for existing in [90, 95, 97, 98, 99] {
            for picked in [1, 2, 9, 12] {
                let container = Persistence.memoryContainer()
                let store = MealPlanStore(context: ModelContext(container), calendar: calendar)
                // 빈 줄 섞기 (빈 줄은 상한에 안 세요).
                for index in 0..<existing {
                    _ = try store.add(name: "요리 \(index + 1)", at: now.addingTimeInterval(Double(index)))
                    if index % 10 == 0 { _ = try store.add(name: "", at: now.addingTimeInterval(Double(index) + 0.5)) }
                }
                let result = try store.moveDishes(Array(dishes.prefix(picked)), at: now.addingTimeInterval(500))
                let fits = min(picked, 99 - existing)
                #expect(result.inserted == fits && result.insertedIDs.count == fits)
                #expect(result.skipped.count == picked - fits)
                // 결과를 돌려줄 때는 이미 저장돼 있어요 (다음 그리기의 Query가 바로 봐요).
                let list = store.entries(inWeekOf: now)
                let listIDs = Set(list.map(\.id))
                #expect(result.insertedIDs.allSatisfy(listIDs.contains))
                let extra = MealPlanView.commitToastMessage(skipped: result.skipped.count)
                let toast = MealPlanView.arrivalToast(insertedIDs: result.insertedIDs, extra: extra)
                #expect(toast != nil, "existing \(existing) picked \(picked)")
                if fits > 0 {
                    #expect(MealPlanView.arrivalScrollTarget(inserted: result.insertedIDs, in: list) == result.insertedIDs.first)
                    #expect(toast?.undo.count == fits)
                }
            }
        }
    }

    @Test("같은 이름 줄이 이미 있어도 강조 · 스크롤 · 실행취소는 ID로 — 새 줄만")
    func duplicateNamesUseIDs() throws {
        let dish = DishCatalog.bundled.dishes[0]
        let old = try store.add(name: dish.name, dishKey: dish.key, at: now)
        _ = try store.add(name: "라면", at: now.addingTimeInterval(1))
        let result = try store.moveDishes([dish, dish], at: now.addingTimeInterval(2))
        #expect(result.insertedIDs.count == 2)
        #expect(Set(result.insertedIDs).count == 2)
        #expect(!result.insertedIDs.contains(old.id))
        let list = store.entries(inWeekOf: now)
        #expect(MealPlanView.arrivalScrollTarget(inserted: result.insertedIDs, in: list) == list[2].id)
        let toast = try #require(MealPlanView.arrivalToast(insertedIDs: result.insertedIDs, extra: nil))
        MealUndo.undoAll(toast.undo, in: store)
        #expect(store.entries(inWeekOf: now).map(\.id) == [old.id, list[1].id])
    }
}
