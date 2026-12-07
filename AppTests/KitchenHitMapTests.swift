import Testing
import CoreGraphics
@testable import Fridge

@Suite("Kitchen illustration hit areas")
struct KitchenHitMapTests {
    @Test("기능 명세 7장의 예시 점이 맞는 공간을 돌려줘요")
    func specExamples() {
        #expect(KitchenHitMap.destination(at: CGPoint(x: 60, y: 300)) == .space(.fridge))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 100, y: 560)) == .space(.freezer))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 350, y: 220)) == .space(.seasoning))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 450, y: 500)) == .space(.pantry))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 700, y: 500)) == nil)
    }

    @Test("영역마다 가운데 점은 그 영역의 갈 곳이에요",
          arguments: [(KitchenArea.fridge, KitchenDestination.space(.fridge)),
                      (.freezer, .space(.freezer)),
                      (.seasoning, .space(.seasoning)),
                      (.pantryLower, .space(.pantry)),
                      (.pantryUpper, .space(.pantry)),
                      (.basket, .shopping)])
    func centerOfEachArea(area: KitchenArea, expected: KitchenDestination) {
        let center = CGPoint(x: area.rect.midX, y: area.rect.midY)
        #expect(KitchenHitMap.area(at: center) == area)
        #expect(KitchenHitMap.destination(at: center) == expected)
    }

    @Test("냉장고 위 문 왼쪽 · 오른쪽 모두 냉장")
    func bothFridgeDoors() {
        #expect(KitchenHitMap.destination(at: CGPoint(x: 60, y: 330)) == .space(.fridge))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 190, y: 330)) == .space(.fridge))
    }

    @Test("조리대(토스터 · 식빵)는 실온")
    func counterIsPantry() {
        #expect(KitchenHitMap.destination(at: CGPoint(x: 400, y: 370)) == .space(.pantry))
    }

    @Test("장바구니가 뒤의 냉동 서랍 · 아래 찬장보다 먼저 눌려요")
    func basketOverlapsFurniture() {
        // 냉동 서랍과 겹치는 곳
        #expect(KitchenArea.freezer.rect.contains(CGPoint(x: 240, y: 560)))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 240, y: 560)) == .shopping)
        // 아래 찬장과 겹치는 곳
        #expect(KitchenArea.pantryLower.rect.contains(CGPoint(x: 330, y: 600)))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 330, y: 600)) == .shopping)
        // 장바구니 바로 밖은 다시 뒤 가구
        #expect(KitchenHitMap.destination(at: CGPoint(x: 230, y: 560)) == .space(.freezer))
        #expect(KitchenHitMap.destination(at: CGPoint(x: 395, y: 600)) == .space(.pantry))
    }

    @Test("싱크대 · 오븐 · 벽지 위쪽 · 바닥 · 그림 밖은 반응 없음 (전등은 2026-12-07부터 조명)",
          arguments: [CGPoint(x: 760, y: 450),   // 싱크대
                      CGPoint(x: 1000, y: 520),  // 오븐
                      CGPoint(x: 680, y: 100),   // 전등 왼쪽 벽
                      CGPoint(x: 400, y: 100),   // 벽지 위쪽
                      CGPoint(x: 100, y: 100),   // 냉장고 위 벽
                      CGPoint(x: 100, y: 645),   // 냉장고 아래 바닥
                      CGPoint(x: 1000, y: 300),  // 위 찬장 아래 벽
                      CGPoint(x: -5, y: 300),
                      CGPoint(x: 1200, y: 300)])
    func deadZones(point: CGPoint) {
        #expect(KitchenHitMap.destination(at: point) == nil)
    }

    @Test("모든 영역은 44pt보다 크고 그림 안에 있어요", arguments: KitchenArea.allCases)
    func areasAreLargeAndInside(area: KitchenArea) {
        #expect(area.rect.width >= 44 && area.rect.height >= 44)
        #expect(CGRect(origin: .zero, size: KitchenHitMap.illustrationSize).contains(area.rect))
    }

    @Test("우선순위 표에 모든 영역이 한 번씩, 장바구니가 맨 앞")
    func priorityCoversAll() {
        #expect(Set(KitchenHitMap.priority) == Set(KitchenArea.allCases))
        #expect(KitchenHitMap.priority.count == KitchenArea.allCases.count)
        #expect(KitchenHitMap.priority.first == .basket)
    }
}
