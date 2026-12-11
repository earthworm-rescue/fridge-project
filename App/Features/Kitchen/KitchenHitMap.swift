import CoreGraphics

/// 부엌 그림을 눌렀을 때 갈 곳.
enum KitchenDestination: Equatable, Sendable {
    /// 그 공간 탭으로 공간 시트를 열어요.
    case space(SpaceKey)
    /// 장보기 탭으로 바꿔요 (결정 2026-12-06: 장바구니 → 장보기 화면).
    case shopping
    /// 조명을 끄거나 켜요 — 부엌이 밤 ↔ 낮 (기능 명세 10-4).
    case light
}

/// 부엌 그림의 누르는 영역 (`docs/features/kitchen-main.md` 4장, 결정 2026-12-06).
enum KitchenArea: String, CaseIterable, Sendable {
    case basket, fridge, freezer, seasoning, pantryLower, pantryUpper, pendant

    var destination: KitchenDestination {
        switch self {
        case .basket: .shopping
        case .fridge: .space(.fridge)
        case .freezer: .space(.freezer)
        case .seasoning: .space(.seasoning)
        case .pantryLower, .pantryUpper: .space(.pantry)
        case .pendant: .light
        }
    }

    /// 그림 좌표(`Illust_v2` 왼쪽 위 기준, pt)의 사각형.
    var rect: CGRect {
        switch self {
        case .fridge: CGRect(x: 3, y: 179, width: 251, height: 304)
        case .freezer: CGRect(x: 3, y: 485, width: 251, height: 152)
        case .seasoning: CGRect(x: 259, y: 188, width: 375, height: 83)
        case .pantryLower: CGRect(x: 256, y: 271, width: 382, height: 368)
        case .pantryUpper: CGRect(x: 891, y: 38, width: 256, height: 232)
        case .basket: CGRect(x: 232, y: 496, width: 158, height: 152)
        // 전등 줄 + 갓 (`Motion_pendant` 그림 (702, 0, 120, 320) 안 그려진 곳). 흔들려도 갓이 다 들어가게 넉넉히.
        case .pendant: CGRect(x: 725, y: 0, width: 75, height: 264)
        }
    }
}

/// 그림 좌표 → 갈 곳. 화면의 누르는 버튼도 이 표에서 만들어요.
enum KitchenHitMap {
    /// 그림 전체 크기 (`docs/assets-kitchen.md`).
    static let illustrationSize = CGSize(width: 1150, height: 650)

    /// 먼저 눌리는 순서. 장바구니는 뒤 가구(냉동 서랍 · 아래 찬장)보다 위에 있어요.
    static let priority: [KitchenArea] = [.basket, .fridge, .freezer, .seasoning, .pantryLower, .pantryUpper, .pendant]

    /// 점이 들어간 가장 위 영역. 없으면 `nil` (싱크대 · 오븐 · 벽지 위쪽 등).
    static func area(at point: CGPoint) -> KitchenArea? {
        priority.first { $0.rect.contains(point) }
    }

    static func destination(at point: CGPoint) -> KitchenDestination? {
        area(at: point)?.destination
    }
}
