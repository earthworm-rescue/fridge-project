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
    /// "선택한 메뉴 보기" 카드 무늬 번호(0–6, `DishCardStyle.cycling`) — 요리 키별. 담을 때 그 카드가 처음 놓이는 자리(`added` 안 순서)로
    /// 한 번 정하고, 다른 카드를 빼서 자리가 당겨져도 그대로예요 (사용자 결정 2026-12-12 "무늬는 그대로, 열만 바뀜"). 빼면 지워요.
    private(set) var selectedStyles: [String: Int] = [:]
    /// `remaining` 안의 가운데 카드 자리.
    private(set) var index = 0
    /// 담을 수 있는 최대 수 — 한 주 50줄 (`MealPlanStore.maxRowsPerWeek`). 다 차면 더 담지 않아요.
    let limit: Int

    /// 기본 한도 — `MealPlanStore.maxRowsPerWeek`(50)와 같아요 (테스트로 확인).
    static let defaultLimit = 50

    init(catalog: DishCatalog = .bundled, seed: UInt64, limit: Int = DishPickerDeck.defaultLimit) {
        var generator = SeededGenerator(seed: seed)
        dishes = catalog.dishes.shuffled(using: &generator)
        self.limit = limit
    }

    /// 더 담을 수 있어요 (남은 카드가 있고, 50개를 안 채웠어요).
    var canAdd: Bool { added.count < limit && !isEmpty }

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
    /// 이미 담았거나 없는 요리, 또는 50개를 다 채웠으면 아무것도 안 해요(nil).
    @discardableResult
    mutating func add(key: String) -> DishCatalog.Dish? {
        guard added.count < limit else { return nil }
        let list = remaining
        guard let at = list.firstIndex(where: { $0.key == key }) else { return nil }
        let dish = list[at]
        added.append(dish)
        selectedStyles[dish.key] = Self.wrap(added.count - 1, count: Self.styleCount)
        let count = list.count - 1
        index = count == 0 ? 0 : Self.wrap(at, count: count)
        return dish
    }

    /// 당기기 한 번 (손을 뗄 때): 끌기를 시작할 때 정한 카드(`lockedKey`)를 담아요. 정한 카드가 없으면(접근성 동작) 지금 가운데 카드.
    /// 정한 카드가 이미 빠졌으면 다른 카드를 대신 담지 않아요 (건너뛰기 · 두 번 담기 없음). 마지막 카드 뒤 · 50개를 채운 뒤엔 nil.
    @discardableResult
    mutating func pull(lockedKey: String?) -> DishCatalog.Dish? {
        guard let key = lockedKey ?? current?.key else { return nil }
        return add(key: key)
    }

    /// 담은 요리를 빼서 목록으로 돌려보내요 ("선택한 메뉴 보기"에서 카드 누르기). 가운데 카드는 그대로 둬요.
    mutating func remove(_ dish: DishCatalog.Dish) {
        guard let at = added.firstIndex(where: { $0.key == dish.key }) else { return }
        let center = current
        added.remove(at: at)
        selectedStyles[dish.key] = nil
        if let center, let newIndex = remaining.firstIndex(where: { $0.key == center.key }) {
            index = newIndex
        } else {
            index = 0
        }
    }

    /// 무늬 가짓수 (`DishCardStyle.allCases.count` — 테스트로 확인).
    static let styleCount = 7

    /// "선택한 메뉴 보기"에서 이 요리 카드의 무늬 번호 — 처음 받은 무늬 그대로. 담지 않은 요리면 nil.
    func selectedStyle(for key: String) -> Int? { selectedStyles[key] }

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
/// - 앞 카드가 떨어지는 중(다음 카드가 가운데로 오는 중)에 시작한 끌기도 받아요 (사용자 결정 2026-12-12 "오는 중에도 담기").
///   손을 떼면 바로 덱에서 담기 때문에, 그때 가운데 카드 = 가운데로 오고 있는 카드예요. 당길 때마다 한 개씩, 덱 순서대로.
struct DishPickerDragSession: Equatable {
    private(set) var started = false
    /// 시작할 때 가운데 카드 키.
    private(set) var target: String?
    /// 끌기마다 다른 번호 (취소된 끌기를 늦게 정리할 때 같은 끌기인지 봐요).
    private(set) var token = 0

    /// 끌기의 첫 움직임에서 한 번만 정해요. 이미 시작했으면 그대로.
    mutating func begin(current: String?) {
        guard !started else { return }
        started = true
        target = current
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

/// 떨어지는 카드들 (순수 계산 — 테스트로 확인해요). 담기는 손을 뗄 때 덱에 바로 하고, 떨어지는 모습은 여기 따로 그려요.
/// 빠르게 여러 번 당기면 떨어지는 카드가 여럿 겹칠 수 있어요 — 각자 끝까지 떨어지고 따로 사라져요.
struct DishPickerFlights: Equatable {
    struct Flight: Equatable, Identifiable {
        let id: Int
        let dish: DishCatalog.Dish
        /// 카드 무늬 번호 (담기 전 넘기는 목록의 무늬 그대로).
        let style: Int
        /// 손을 뗄 때 당긴 거리 — 여기서부터 떨어져요.
        let startPull: CGFloat
    }

    private(set) var flights: [Flight] = []
    private var nextID = 0

    var isEmpty: Bool { flights.isEmpty }

    /// 떨어지기 시작. 번호를 돌려줘요 (내려앉을 때 써요).
    mutating func launch(_ dish: DishCatalog.Dish, style: Int, startPull: CGFloat) -> Int {
        let id = nextID
        nextID &+= 1
        flights.append(Flight(id: id, dish: dish, style: style, startPull: startPull))
        return id
    }

    /// 내려앉았어요 — 목록에서 빼요. 이미 뺐으면 false.
    @discardableResult
    mutating func land(_ id: Int) -> Bool {
        guard let at = flights.firstIndex(where: { $0.id == id }) else { return false }
        flights.remove(at: at)
        return true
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
