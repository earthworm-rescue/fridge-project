import Foundation

/// 사과요정 멘트 (기능 명세 10-2 · 10-4, `docs/features/kitchen-main-fairy-night.md`).
enum FairyLines {
    /// 첫 방문(공간 시트를 처음 열 때까지) 고정 멘트.
    static let firstVisit = "움직이는 곳을 눌러보세요!"

    /// 첫 방문 뒤 돌려 쓰는 멘트 7개 (기능 명세 10-2, 2026-12-08 사용자 결정). 처음 한 바퀴는 이 순서대로예요.
    static let rotation = [
        "냉장고 문을 톡 누르면 열려요",
        "옆으로 밀면 부엌이 더 있어요",
        "장바구니를 누르면 장보기로 가요",
        "전등을 누르면 불을 끌 수 있어요",
        "양념 선반에는 뭐가 있을까요?",
        "냉동실에 잊은 재료는 없나요?",
        "칸에서 +를 누르면 재료를 넣어요",
    ]

    /// 조명을 꺼 밤이 될 때 · 다시 켜 낮이 될 때.
    static let lightsOff = "쉿, 불 껐어요"
    static let lightsOn = "다시 밝아졌어요!"
}

/// 부엌 화면에 들어오는 방법. 새로 들어온 것만 멘트가 바뀌어요 (기능 명세 10-2).
enum KitchenEntry: Equatable, Sendable {
    /// 앱을 새로 열었어요.
    case appLaunch
    /// 백그라운드에서 돌아왔어요 (제어 센터를 내렸다 올린 것처럼 잠깐 멈춘 것은 아니에요).
    case returnFromBackground
    /// 다른 탭(식단표 · 장보기)에서 부엌 탭으로 돌아왔어요.
    case returnFromOtherTab
    /// 공간 시트를 닫았어요 — 새로 들어온 게 아니에요.
    case sheetClosed

    var isNewVisit: Bool {
        switch self {
        case .appLaunch, .returnFromBackground, .returnFromOtherTab: true
        case .sheetClosed: false
        }
    }
}

/// 돌려 쓰는 멘트의 순서와 위치. 앱을 다시 켜도 이어지도록 저장해요.
/// 처음 한 바퀴는 1 → 7 순서대로, 그다음 바퀴부터는 섞되 바로 전 멘트가 다시 먼저 나오지 않아요.
struct FairyRotation: Codable, Equatable, Sendable {
    /// 이번 바퀴의 멘트 순서 (`FairyLines.rotation`의 번호).
    var order: [Int]
    /// 다음에 말할 `order` 자리.
    var position: Int
    /// 바로 전에 말한 멘트 번호.
    var last: Int?

    static func initial(count: Int = FairyLines.rotation.count) -> FairyRotation {
        FairyRotation(order: Array(0..<count), position: 0, last: nil)
    }

    /// 다음 멘트 번호를 꺼내고 위치를 한 칸 옮겨요. 바퀴가 끝나면 새로 섞어요.
    mutating func next<G: RandomNumberGenerator>(count: Int = FairyLines.rotation.count, using generator: inout G) -> Int {
        precondition(count > 0)
        // 멘트 수가 바뀌었거나 저장값이 망가졌으면 처음부터 순서대로.
        if order.count != count || Set(order) != Set(0..<count) {
            self = .initial(count: count)
        }
        if position >= order.count {
            order = Self.shuffled(count: count, avoidingFirst: last, using: &generator)
            position = 0
        }
        let line = order[position]
        position += 1
        last = line
        return line
    }

    mutating func next(count: Int = FairyLines.rotation.count) -> Int {
        var generator = SystemRandomNumberGenerator()
        return next(count: count, using: &generator)
    }

    /// 섞은 순서. 첫 번호가 `avoidingFirst`이면 다른 자리와 바꿔요 (멘트가 2개 이상일 때).
    static func shuffled<G: RandomNumberGenerator>(count: Int, avoidingFirst previous: Int?,
                                                   using generator: inout G) -> [Int] {
        var order = Array(0..<count).shuffled(using: &generator)
        if count > 1, let previous, order.first == previous {
            let swapIndex = Int.random(in: 1..<count, using: &generator)
            order.swapAt(0, swapIndex)
        }
        return order
    }
}

/// 요정 멘트 · 첫 방문 기록 저장소 (UserDefaults).
struct FairyGuideStore {
    static let rotationKey = "kitchen.fairyRotation"
    static let firstVisitCompleteKey = "kitchen.firstVisitComplete"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var rotation: FairyRotation {
        get {
            guard let data = defaults.data(forKey: Self.rotationKey),
                  let value = try? JSONDecoder().decode(FairyRotation.self, from: data) else { return .initial() }
            return value
        }
        nonmutating set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.rotationKey)
        }
    }

    /// 공간 시트를 한 번이라도 열었는지. 열기 전에 앱을 끄면 다음에도 첫 방문이에요.
    var isFirstVisitComplete: Bool {
        get { defaults.bool(forKey: Self.firstVisitCompleteKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.firstVisitCompleteKey) }
    }

    /// 첫 방문 · 멘트 순서를 처음으로 돌려요 (디버그 `-resetKitchenGuide`).
    func reset() {
        defaults.removeObject(forKey: Self.rotationKey)
        defaults.removeObject(forKey: Self.firstVisitCompleteKey)
    }
}
