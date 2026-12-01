import Foundation

/// 공간 4개의 내부 키 (기능 명세 3-2). 화면 글자는 표시 이름을 써요.
enum SpaceKey: String, CaseIterable, Identifiable, Sendable {
    case fridge, freezer, pantry, seasoning

    var id: String { rawValue }

    /// 카탈로그 기본 표시 이름. 저장된 표시 이름이 있으면 그쪽을 써요.
    var defaultName: String {
        IngredientCatalog.bundled.space(rawValue)?.name ?? rawValue
    }

    /// 조미료 공간 재료는 양을 저장하지 않아요.
    var tracksAmount: Bool { self != .seasoning }

    /// (임시) `Icon/illust/*` 그림이 아직 앱에 없어서 SF Symbol로 대신해요.
    var iconSystemName: String {
        switch self {
        case .fridge: "carrot.fill"
        case .freezer: "snowflake"
        case .pantry: "basket.fill"
        case .seasoning: "flask.fill"
        }
    }
}

/// 보유 재료의 양 3단계. 저장값은 `rawValue` (기능 명세 3-3: `plenty` / `normal` / `low`).
enum Amount: String, CaseIterable, Sendable {
    case low, normal, plenty

    var label: String {
        switch self {
        case .low: "조금"
        case .normal: "보통"
        case .plenty: "넉넉"
        }
    }

    /// (임시) 새로 넣은 재료의 기본 양 — `docs/decisions.md`
    static let defaultForNewItem: Amount = .normal
}
