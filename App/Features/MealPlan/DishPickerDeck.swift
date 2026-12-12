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
        return add(key: dish.key)
    }

    /// 정한 요리를 담아요 (끌기를 시작할 때 가운데였던 카드 — QA 버그 1). 목록에서 빠지고, 그 오른쪽 카드가 가운데로 와요.
    /// 이미 담았거나 없는 요리면 아무것도 안 해요(nil).
    @discardableResult
    mutating func add(key: String) -> DishCatalog.Dish? {
        let list = remaining
        guard let at = list.firstIndex(where: { $0.key == key }) else { return nil }
        let dish = list[at]
        added.append(dish)
        let count = list.count - 1
        index = count == 0 ? 0 : Self.wrap(at, count: count)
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

    /// 넘기는 목록(`remaining`)의 카드 무늬 번호(0–6, `DishCardStyle.cycling`) — 요리 키별 (사용자 결정 2026-12-12 "옆 카드는 다른 무늬").
    var styleIndices: [String: Int] {
        let list = remaining
        let positions = list.map { dish in dishes.firstIndex(where: { $0.key == dish.key }) ?? 0 }
        let styles = Self.neighborSafeStyles(positions: positions)
        return Dictionary(uniqueKeysWithValues: zip(list.map(\.key), styles))
    }

    /// 무늬 정하기 — 순수 계산. 섞은 자리 순서대로 7가지를 돌려 쓰되(담아 빠져도 다른 카드 무늬는 되도록 그대로),
    /// 바로 옆(앞) 카드와 같으면 다음 무늬로 넘어가요. 마지막 카드는 끝 넘기로 붙는 첫 카드와도 달라야 해요.
    /// - Parameter positions: 넘기는 목록 순서대로, 각 카드의 섞은 자리.
    static func neighborSafeStyles(positions: [Int], styleCount: Int = 7) -> [Int] {
        var result: [Int] = []
        result.reserveCapacity(positions.count)
        for (i, position) in positions.enumerated() {
            var style = wrap(position, count: styleCount)
            let previous = result.last
            // 3장 이상일 때만 마지막의 오른쪽 이웃이 첫 카드 (2장이면 첫 카드 = 앞 카드).
            let wrapNeighbor = i == positions.count - 1 && positions.count > 2 ? result.first : nil
            var tries = 0
            while (style == previous || style == wrapNeighbor), tries < styleCount {
                style = (style + 1) % styleCount
                tries += 1
            }
            result.append(style)
        }
        return result
    }

    static func wrap(_ value: Int, count: Int) -> Int {
        ((value % count) + count) % count
    }
}

/// 끌기 한 번의 기록 (순수 계산 — 테스트로 확인해요, QA 버그 1 "빠르게 여러 번 당기면 다른 요리가 담김").
/// - 끌기가 **시작될 때** 가운데 카드를 담을 대상으로 정해 두고, 손을 뗄 때 그 카드를 담아요 (그 사이 덱 자리가 바뀌어도 같은 카드).
/// - 카드가 떨어지는 동안(약 0.2초) 시작한 끌기는 끝날 때까지 통째로 무시해요 (담지도 넘기지도 않아요).
struct DishPickerDragSession: Equatable {
    private(set) var started = false
    /// 떨어지는 중에 시작한 끌기.
    private(set) var ignored = false
    /// 시작할 때 가운데 카드 키.
    private(set) var target: String?
    /// 끌기마다 다른 번호 (취소된 끌기를 늦게 정리할 때 같은 끌기인지 봐요).
    private(set) var token = 0

    /// 끌기의 첫 움직임에서 한 번만 정해요. 이미 시작했으면 그대로.
    mutating func begin(current: String?, busy: Bool) {
        guard !started else { return }
        started = true
        ignored = busy
        target = busy ? nil : current
        token &+= 1
    }

    /// 손을 뗐어요: 기록을 돌려주고 비워요 (번호는 이어서 써요).
    mutating func end() -> DishPickerDragSession {
        let ended = self
        self = DishPickerDragSession(token: token)
        return ended
    }

    private init(token: Int) { self.token = token }
    init() {}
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
