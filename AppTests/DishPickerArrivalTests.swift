import DesignSystem
import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Fridge

/// 카드 고르기 체크 → 공책 도착 (사용자 결정 2026-12-13 A안): 체크 아이콘 · VoiceOver · 첫 새 줄 스크롤 · 강조 · 담았어요 실행취소 토스트.
@MainActor
@Suite("Dish picker arrival")
struct DishPickerArrivalTests {
    let store: MealPlanStore
    let calendar = MealWeek.calendar(timeZone: TimeZone(identifier: "Asia/Seoul")!)
    let now: Date

    init() {
        let container = Persistence.memoryContainer()
        store = MealPlanStore(context: ModelContext(container), calendar: calendar)
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 9))!
    }

    private func snapshot() -> [String] {
        store.entries(inWeekOf: now).map { "\($0.name)|\($0.order)|\($0.isDone)|\($0.weekday ?? 0)" }
    }

    @Test("체크 버튼 VoiceOver: 이름 '담기 완료' · 담은 게 있으면 옮긴다고, 없으면 돌아간다고")
    func commitVoiceOver() {
        #expect(DishPickerView.commitLabel == "담기 완료")
        #expect(DishPickerView.commitHint(added: 0) == "식단표로 돌아가요")
        #expect(DishPickerView.commitHint(added: 3) == "담은 요리 3개를 식단표에 옮겨요")
        #expect(DishPickerView.topBarTrailing(.recommend) == [.picked, .commitCheck])
    }

    @Test("실행취소: 옮긴 줄을 한꺼번에 빼서 전과 똑같아요 (적힌 줄 · 빈 줄 · 그은 줄 · 요일 · 순서)")
    func undoRestoresPriorState() throws {
        let first = try store.add(name: "라면", weekday: 2, at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))
        let done = try store.add(name: "김밥", at: now.addingTimeInterval(2))
        try store.setDone(done, true)
        _ = try store.add(name: "", at: now.addingTimeInterval(3))
        _ = first
        let before = snapshot()
        let dishes = Array(DishCatalog.bundled.dishes.prefix(4))
        let moved = try store.moveDishes(dishes, at: now.addingTimeInterval(4))
        #expect(moved.insertedIDs.count == 4)
        let toast = try #require(MealPlanView.arrivalToast(insertedIDs: moved.insertedIDs, extra: nil))
        #expect(CountText.visible(toast.message) == "요리 4개를 담았어요.")
        #expect(toast.icon == .checkCircle)
        #expect(toast.undo == moved.insertedIDs.map { .inserted($0) })
        #expect(snapshot().count == before.count + 4)
        MealUndo.undoAll(toast.undo, in: store)
        #expect(snapshot() == before)
    }

    @Test("담은 게 0개: 토스트 · 강조 없음 · 99개가 차서 못 옮기기만 했으면 그 안내만 (실행취소 없음)")
    func zeroAddedNoToast() throws {
        let empty = try store.moveDishes([], at: now)
        #expect(empty.insertedIDs.isEmpty)
        #expect(MealPlanView.arrivalToast(insertedIDs: empty.insertedIDs, extra: nil) == nil)
        let capOnly = try #require(MealPlanView.arrivalToast(insertedIDs: [], extra: MealPlanView.movePartlyFullMessage(skipped: 2)))
        #expect(CountText.visible(capOnly.message) == "99개가 다 차서 2개는 못 옮겼어요.")
        #expect(capOnly.undo.isEmpty)
    }

    @Test("일부만 옮겼으면 한 토스트: '요리 n개를 담았어요.' / '99개가 다 차서 N개는 못 옮겼어요.' 두 줄 + 옮긴 것만 실행취소")
    func combinedWithCap() throws {
        for index in 0..<97 { _ = try store.add(name: "요리\(index)", at: now.addingTimeInterval(Double(index))) }
        let dishes = Array(DishCatalog.bundled.dishes.prefix(5))
        let moved = try store.moveDishes(dishes, at: now.addingTimeInterval(200))
        #expect(moved.inserted == 2 && moved.skipped.count == 3)
        let extra = MealPlanView.commitToastMessage(skipped: moved.skipped.count)
        let toast = try #require(MealPlanView.arrivalToast(insertedIDs: moved.insertedIDs, extra: extra))
        // 화면: 첫 문장 끝에서 줄 바꿈 (사용자 결정 2026-12-13) · VoiceOver: 띄어쓰기로 이어 읽어요.
        #expect(CountText.visible(toast.message) == "요리 2개를 담았어요.\n99개가 다 차서 3개는 못 옮겼어요.")
        #expect(Toast.spokenText(toast.message) == "요리 2개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요.")
        #expect(toast.undo.count == 2)
    }

    @Test("스크롤 목표: 새로 들어간 줄 중 공책에서 가장 위 줄 (아래 빈 줄 · 위 적힌 줄이 있어도)")
    func scrollTargetIsFirstInserted() throws {
        _ = try store.add(name: "라면", at: now)
        _ = try store.add(name: "", at: now.addingTimeInterval(1))
        _ = try store.add(name: "", at: now.addingTimeInterval(2))
        let moved = try store.moveDishes(Array(DishCatalog.bundled.dishes.prefix(3)), at: now.addingTimeInterval(3))
        let list = store.entries(inWeekOf: now)
        #expect(list[1].id == moved.insertedIDs[0])
        // 넘겨준 순서와 상관없이 공책 순서로 가장 위.
        #expect(MealPlanView.arrivalScrollTarget(inserted: moved.insertedIDs.reversed(), in: list) == moved.insertedIDs[0])
        #expect(MealPlanView.arrivalScrollTarget(inserted: [UUID()], in: list) == nil)
    }

    @Test("손 움직임 줄이기: 강조는 서서히 없이 바로 켜고 · 1초 · 바로 꺼요")
    func reduceMotionHighlight() {
        #expect(MealArrivalHighlight.animation(on: true, reduceMotion: true) == nil)
        #expect(MealArrivalHighlight.animation(on: false, reduceMotion: true) == nil)
        #expect(MealArrivalHighlight.animation(on: true, reduceMotion: false) != nil)
        #expect(MealArrivalHighlight.animation(on: false, reduceMotion: false) != nil)
        #expect(MealArrivalHighlight.visibleDuration(reduceMotion: true) == MealArrivalHighlight.hold)
        #expect(MealArrivalHighlight.hold == 1.0)
    }
}
