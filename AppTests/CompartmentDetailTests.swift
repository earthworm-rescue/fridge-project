import Foundation
import SwiftData
import Testing
import UIKit
import DesignSystem
@testable import Fridge

@MainActor
@Suite("Compartment detail")
struct CompartmentDetailTests {
    let context: ModelContext
    let inventory: KitchenInventory

    init() throws {
        context = ModelContext(Persistence.memoryContainer())
        try KitchenSeeder.seed(into: context)
        inventory = KitchenInventory(context: context)
    }

    private func all() throws -> [OwnedItem] { try context.fetch(FetchDescriptor<OwnedItem>()) }

    @Test("그 공간 · 그 칸의 재료만, 장면 개수 제한 없이 전부, 최근 담은 순")
    func itemsOfCompartment() throws {
        let keys = ["milk", "unsalted_butter", "egg", "sliced_cheese", "yogurt_cup", "cream_cheese", "pizza_cheese"]
        for (index, key) in keys.enumerated() {
            try inventory.add(ingredientKey: key, to: .fridge, at: Date(timeIntervalSince1970: Double(1_000 - index)))
        }
        try inventory.add(ingredientKey: "cola", to: .fridge)          // 같은 공간 다른 칸
        try inventory.add(ingredientKey: "milk", to: .freezer, compartmentKey: "snacksIce") // 다른 공간

        let items = CompartmentDetail.items(try all(), space: .fridge, compartment: "dairyEgg")
        #expect(items.count == 7) // 장면은 최대 6개지만 상세는 전부
        #expect(items.compactMap(\.ingredientKey) == keys)
        #expect(CompartmentDetail.items(try all(), space: .freezer, compartment: "snacksIce").count == 1)
        #expect(CompartmentDetail.items(try all(), space: .fridge, compartment: "meatFish").isEmpty)
    }

    @Test("양 태그는 amountPercent에서: 33 조금 · 34 보통 · 66 보통 · 67 넉넉", arguments: [
        (33, QuantityLevel.low), (34, .normal), (66, .normal), (67, .plenty), (0, .low), (100, .plenty),
    ])
    func statusFromPercent(percent: Int, level: QuantityLevel) throws {
        let item = try #require(try inventory.add(ingredientKey: "milk", to: .fridge))
        try inventory.setAmount(percent: percent, for: item)
        #expect(CompartmentDetail.statusLevel(for: item) == level)
    }

    @Test("양념 재료는 태그가 없어요")
    func seasoningHasNoTag() throws {
        let item = try #require(try inventory.add(ingredientKey: "gochujang", to: .seasoning))
        #expect(CompartmentDetail.statusLevel(for: item) == nil)
    }

    @Test("아직 옮기지 않은 옛 기록도 옮길 값으로 태그를 보여요 (low → 조금)")
    func legacyItemTag() throws {
        let item = OwnedItem(ingredientKey: "egg", spaceKey: "fridge", compartmentKey: "dairyEgg", amountPercent: nil)
        item.amount = "low"
        context.insert(item)
        #expect(CompartmentDetail.statusLevel(for: item) == .low)
        item.amount = "plenty"
        #expect(CompartmentDetail.statusLevel(for: item) == .plenty)
    }

    @Test("칸 상세에서 `+`로 넣은 재료는 지금 공간의 맞는 칸으로 자동으로 가요 (칸 고르기 없음)")
    func addFromDetailGoesToMappedCompartment() throws {
        // 냉장 유제품·계란 상세에서 추가 → 재료 추가 화면은 공간만 알아요. 콜라는 음료 칸으로.
        let cola = try #require(try inventory.add(ingredientKey: "cola", to: .fridge))
        #expect(cola.compartmentKey == "drinks")
        #expect(CompartmentDetail.items(try all(), space: .fridge, compartment: "dairyEgg").isEmpty)
        #expect(CompartmentDetail.items(try all(), space: .fridge, compartment: "drinks").count == 1)
    }
}

@Suite("Sheet toast duration")
struct SheetToastDurationTests {
    @Test func undoToastStaysSixSeconds() {
        #expect(SpaceSheetView.SheetToast.duration(hasAction: true, voiceOver: false) == .seconds(6))
    }

    @Test func textOnlyToastStaysFourSeconds() {
        #expect(SpaceSheetView.SheetToast.duration(hasAction: false, voiceOver: false) == .seconds(4))
        #expect(SpaceSheetView.SheetToast.duration(hasAction: false, voiceOver: true) == .seconds(4))
    }

    @Test func undoToastStaysTenSecondsWithVoiceOver() {
        #expect(SpaceSheetView.SheetToast.duration(hasAction: true, voiceOver: true) == .seconds(10))
    }

    @Test("삭제 토스트는 Figma처럼 휴지통 그림 + \"재료를 삭제했어요.\" + 실행취소 (휴지통 · 재료만 삭제 같은 토스트)")
    func deleteToastMatchesFigma() {
        let removed = KitchenInventory.RemovedItem(
            ingredientKey: "egg", customName: nil, spaceKey: "fridge", compartmentKey: "others",
            amountPercent: 27, amount: nil, addedAt: .distantPast, updatedAt: .distantPast)
        let toast = SpaceSheetView.SheetToast.deleted(removed)
        #expect(toast.message == "재료를 삭제했어요.")
        #expect(toast.iconAsset == "icon_trash")
        #expect(UIImage(named: "icon_trash") != nil)
        #expect(toast.removed == removed) // 실행취소 버튼 → 6초 (VoiceOver 10초)
    }
}
