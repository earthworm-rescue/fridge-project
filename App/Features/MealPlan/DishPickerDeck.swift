import CoreGraphics
import Foundation

/// 요리 카드 고르기의 카드 묶음 (명세 10-14 · 10-15, 3단계). 화면과 떨어진 순수 계산이라 테스트로 확인해요.
/// - 열 때마다 카탈로그 30개를 섞어요 (`seed`가 같으면 같은 순서 — 테스트 · 화면 캡처용).
/// - 끝까지 넘기면 처음으로, 처음에서 뒤로 넘기면 끝으로 돌아가요 (10-15 "끝까지 넘기면 처음으로").
struct DishPickerDeck: Equatable {
    let dishes: [DishCatalog.Dish]
    private(set) var index = 0

    init(catalog: DishCatalog = .bundled, seed: UInt64) {
        var generator = SeededGenerator(seed: seed)
        dishes = catalog.dishes.shuffled(using: &generator)
    }

    /// 화면을 열 때 쓰는 새 묶음 (무작위 씨앗).
    static func random(catalog: DishCatalog = .bundled) -> DishPickerDeck {
        DishPickerDeck(catalog: catalog, seed: UInt64.random(in: .min ... .max))
    }

    var isEmpty: Bool { dishes.isEmpty }

    /// `index`에서 `offset`만큼 떨어진 카드 (양쪽으로 돌아요). 비어 있으면 nil.
    func dish(at offset: Int) -> DishCatalog.Dish? {
        guard !dishes.isEmpty else { return nil }
        return dishes[Self.wrap(index + offset, count: dishes.count)]
    }

    var current: DishCatalog.Dish? { dish(at: 0) }

    /// 다음(+1) · 이전(−1) 카드로. 끝에서 처음으로 돌아가요.
    mutating func move(by step: Int) {
        guard !dishes.isEmpty else { return }
        index = Self.wrap(index + step, count: dishes.count)
    }

    static func wrap(_ value: Int, count: Int) -> Int {
        ((value % count) + count) % count
    }
}

/// 씨앗이 같으면 같은 수를 내는 난수 (SplitMix64). 기기 · 실행이 달라도 같아요.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// 가운데 카드에서 손을 뗐을 때 할 일 (순수 계산 — 테스트로 확인해요).
/// 손가락마다(`DishCardTouchSurface`) 손을 뗄 때마다 딱 한 번 판정하고,
/// 애니메이션이나 잠금을 기다리지 않아서 아주 빠르게 두 번 눌러도 두 번 다 넣어요 (빠지거나 겹치지 않음).
enum DishPickerGesture: Equatable {
    case add, next, previous, none

    /// 이만큼 안에서 떼면 누르기.
    static let tapSlop: CGFloat = 10
    /// 이만큼 밀면 넘기기 · 끌어 내리면 넣기.
    static let swipeDistance: CGFloat = 60
    static let pullDistance: CGFloat = 80

    static func outcome(translation: CGSize) -> DishPickerGesture {
        let dx = translation.width
        let dy = translation.height
        if abs(dx) <= tapSlop, abs(dy) <= tapSlop { return .add }
        if abs(dx) > abs(dy), abs(dx) > swipeDistance { return dx < 0 ? .next : .previous }
        if dy > pullDistance { return .add }
        return .none
    }
}
