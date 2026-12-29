import Foundation

/// 사과요정 멘트 (기능 명세 10-2 · 10-4, `docs/features/kitchen-main-fairy-night.md`).
enum FairyLines {
    /// 첫 방문 E안 (기능 명세 10-3, Figma `최초 플로우`) — 단계마다 정해진 멘트.
    /// 1번: 부엌 메인 첫 화면 (`주방/메인_최초`).
    static let firstVisit = "냉장고 문을 열어보세요!"
    /// 2번: 글자 끝 + 3초 안에 안 누르거나, 냉장고 아닌 곳을 누르면 (`주방/메인_최초_2`).
    static let firstVisitNudge = "냉장고를 톡 눌러보세요!"
    /// 3번: 냉장고를 누름 (`주방/메인_최초_3`). 1~4번엔 냉장고만 열려서 늘 이 문구예요.
    static let firstVisitOpening = "냉장고 문을 열게요!"

    /// 공간 시트 안 요정 카드 (`kitchen-space.md` 4-13).
    /// 5번: 첫 방문 중 시트 (`1456:32166`).
    static let sheetFirstVisit = "아직 재료가 없어요.\n우리 같이 재료를 채워볼까요?"
    /// 8번: 첫 방문에 재료를 넣고 시트로 돌아옴 (`1456:39089`).
    static let sheetFirstVisitDone = "잘하셨어요!\n이제 다른 재료도 채워 볼까요?"
    /// 6번: `+`를 가리키는 툴팁 (`1456:34234`).
    static let addTooltip = "여기서 재료를 추가해요!"

    /// 첫 방문 뒤 돌려 쓰는 멘트 7개 (기능 명세 10-2, 2026-12-08 사용자 결정). 처음 한 바퀴는 이 순서대로예요.
    static let rotation = [
        "냉장고 문을 톡 누르면 열려요",
        "옆으로 밀면 부엌이 더 있어요",
        "장바구니를 누르면 장보기로 가요",
        lampByDay,
        "양념 선반에는 뭐가 있을까요?",
        "냉동실에 잊은 재료는 없나요?",
        "칸에서 +를 누르면 재료를 넣어요",
    ]

    /// 4번 전등 안내. 밤에는 이미 불이 꺼져 있어서 "켤 수 있어요"예요 (2026-12-29 기획 결정).
    static let lampByDay = "전등을 누르면 불을 끌 수 있어요"
    static let lampAtNight = "전등을 누르면 불을 켤 수 있어요"

    /// 낮 · 밤에 맞춘 멘트. 전등 안내만 달라지고 나머지는 그대로예요.
    static func matching(_ line: String, isNight: Bool) -> String {
        guard line == lampByDay || line == lampAtNight else { return line }
        return isNight ? lampAtNight : lampByDay
    }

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

/// 첫 방문 진행 (기능 명세 10-3 "끝 · 끊김 · 다시 시작"). 기기에만 저장해요 (동기화 안 함).
enum FirstVisitProgress: String, Sendable {
    /// 처음부터 (1번). 1~4번에서 끊기면 여기로 돌아와요.
    case start
    /// 5번부터 — 냉장 시트까지 열었지만 재료를 아직 넣지 않았어요. 부엌 메인은 평소대로, 시트를 열면 5 · 6번.
    case fromSheet
    /// 끝 — 재료를 1개 이상 넣었어요 (또는 iCloud로 재료가 이미 있었어요).
    case done
}

/// 요정 멘트 · 첫 방문 · 부엌 낮/밤 기록 저장소 (UserDefaults).
struct FairyGuideStore {
    static let rotationKey = "kitchen.fairyRotation"
    /// 예전(D안) 참/거짓 기록. 참이었으면 끝난 것으로 읽어요.
    static let firstVisitCompleteKey = "kitchen.firstVisitComplete"
    static let firstVisitProgressKey = "kitchen.firstVisitProgress"
    static let nightKey = "kitchen.isNight"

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

    /// 첫 방문 진행. 저장값이 없으면 예전 기록(`firstVisitComplete` 참 → 끝)을 따르고, 그것도 없으면 처음.
    var firstVisitProgress: FirstVisitProgress {
        get {
            if let raw = defaults.string(forKey: Self.firstVisitProgressKey),
               let value = FirstVisitProgress(rawValue: raw) { return value }
            return defaults.bool(forKey: Self.firstVisitCompleteKey) ? .done : .start
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: Self.firstVisitProgressKey)
            defaults.removeObject(forKey: Self.firstVisitCompleteKey)
        }
    }

    /// 첫 방문이 끝났는지 (재료를 1개 이상 넣었는지). 거짓으로 두면 처음부터예요.
    var isFirstVisitComplete: Bool {
        get { firstVisitProgress == .done }
        nonmutating set { firstVisitProgress = newValue ? .done : .start }
    }

    /// 조명으로 고른 낮 · 밤 (명세 10-4). 저장값이 없으면 (처음 설치) 낮.
    var isNight: Bool {
        get { defaults.bool(forKey: Self.nightKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.nightKey) }
    }

    /// 첫 방문 · 멘트 순서 · 낮/밤을 처음으로 돌려요 (디버그 `-resetKitchenGuide`).
    func reset() {
        defaults.removeObject(forKey: Self.rotationKey)
        defaults.removeObject(forKey: Self.firstVisitCompleteKey)
        defaults.removeObject(forKey: Self.firstVisitProgressKey)
        defaults.removeObject(forKey: Self.nightKey)
    }
}
