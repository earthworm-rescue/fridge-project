import CoreGraphics
import Foundation

/// 요리 추천(카드 고르기)의 카드 묶음과 담은 요리 (사용자 결정 2026-12-12, 명세 10-14 · 10-15). 화면과 떨어진 순수 계산이라 테스트로 확인해요.
/// - 열 때마다 카탈로그 30개를 섞어요 (`seed`가 같으면 같은 순서 — 테스트 · 화면 캡처용).
/// - 좌우로 넘기는 목록(`remaining`)은 아직 안 담은 요리만이에요. 담으면 목록에서 빠지고 `added` 끝에 붙어요(담은 순서).
/// - "선택한 메뉴 보기"에서 빼면 그 요리는 목록의 원래 자리로 돌아가요(임시 결정).
/// - 끝까지 넘기면 처음으로, 처음에서 뒤로 넘기면 끝으로 돌아가요.
struct DishPickerDeck: Equatable {
    /// 섞은 전체 순서 (담아도 그대로).
    let dishes: [DishCatalog.Dish]
    /// 담은 요리, 담은 순서.
    private(set) var added: [DishCatalog.Dish] = []
    /// `remaining` 안의 가운데 카드 자리.
    private(set) var index = 0

    init(catalog: DishCatalog = .bundled, seed: UInt64) {
        var generator = SeededGenerator(seed: seed)
        dishes = catalog.dishes.shuffled(using: &generator)
    }

    /// 화면을 열 때 쓰는 새 묶음 (무작위 씨앗).
    static func random(catalog: DishCatalog = .bundled) -> DishPickerDeck {
        DishPickerDeck(catalog: catalog, seed: UInt64.random(in: .min ... .max))
    }

    /// 넘기는 목록 — 아직 안 담은 요리 (섞은 순서).
    var remaining: [DishCatalog.Dish] {
        let keys = Set(added.map(\.key))
        return dishes.filter { !keys.contains($0.key) }
    }

    var isEmpty: Bool { remaining.isEmpty }

    /// `index`에서 `offset`만큼 떨어진 카드 (양쪽으로 돌아요). 비어 있으면 nil.
    func dish(at offset: Int) -> DishCatalog.Dish? {
        let list = remaining
        guard !list.isEmpty else { return nil }
        return list[Self.wrap(index + offset, count: list.count)]
    }

    var current: DishCatalog.Dish? { dish(at: 0) }

    /// 다음(+1) · 이전(−1) 카드로. 끝에서 처음으로 돌아가요.
    mutating func move(by step: Int) {
        let count = remaining.count
        guard count > 0 else { return }
        index = Self.wrap(index + step, count: count)
    }

    /// 가운데 카드를 담아요 (밑으로 당기기). 목록에서 빠지고, 그 오른쪽 카드가 가운데로 와요. 담은 요리를 돌려줘요.
    @discardableResult
    mutating func addCurrent() -> DishCatalog.Dish? {
        guard let dish = current else { return nil }
        added.append(dish)
        let count = remaining.count
        index = count == 0 ? 0 : Self.wrap(index, count: count)
        return dish
    }

    /// 담은 요리를 빼서 목록으로 돌려보내요 ("선택한 메뉴 보기"에서 카드 누르기). 가운데 카드는 그대로 둬요.
    mutating func remove(_ dish: DishCatalog.Dish) {
        guard let at = added.firstIndex(where: { $0.key == dish.key }) else { return }
        let center = current
        added.remove(at: at)
        if let center, let newIndex = remaining.firstIndex(where: { $0.key == center.key }) {
            index = newIndex
        } else {
            index = 0
        }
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
/// 누르기로는 담지 않아요 (사용자 결정 2026-12-12 — 담기 = 밑으로 당기기).
enum DishPickerGesture: Equatable {
    case add, next, previous, none

    /// 이만큼 움직여야 끌기로 봐요 (가로 · 세로 방향도 이때 정해요).
    static let tapSlop: CGFloat = 10
    /// (임시) 옆으로 이만큼 밀거나, 빠르게 튕기면(예상 거리) 한 장 넘겨요.
    static let swipeDistance: CGFloat = 60
    /// (임시) 밑으로 이만큼 당기면 담아요.
    static let pullDistance: CGFloat = 120

    /// 끌기 방향 — 처음 `tapSlop`을 넘을 때 더 많이 움직인 쪽으로 정하고, 손을 뗄 때까지 바꾸지 않아요.
    enum Axis: Equatable { case horizontal, vertical }

    static func axis(for translation: CGSize) -> Axis? {
        guard abs(translation.width) > tapSlop || abs(translation.height) > tapSlop else { return nil }
        return abs(translation.width) >= abs(translation.height) ? .horizontal : .vertical
    }

    /// - Parameters:
    ///   - translation: 손가락이 움직인 거리.
    ///   - predicted: 손을 뗀 빠르기로 예상한 끝 거리 (빠른 튕김). 없으면 `translation`.
    ///   - axis: 끄는 동안 정한 방향. 없으면 `translation`으로 정해요.
    static func outcome(translation: CGSize, predicted: CGSize? = nil, axis: Axis? = nil) -> DishPickerGesture {
        guard let axis = axis ?? Self.axis(for: translation) else { return .none }
        let end = predicted ?? translation
        switch axis {
        case .horizontal:
            let dx = abs(end.width) > abs(translation.width) ? end.width : translation.width
            guard abs(dx) > swipeDistance else { return .none }
            return dx < 0 ? .next : .previous
        case .vertical:
            return translation.height > pullDistance ? .add : .none
        }
    }
}
