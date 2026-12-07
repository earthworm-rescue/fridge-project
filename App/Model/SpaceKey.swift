import Foundation

/// 공간 4개의 내부 키 (기능 명세 3-2). 화면 글자는 표시 이름을 써요.
enum SpaceKey: String, CaseIterable, Identifiable, Sendable {
    case fridge, freezer, pantry, seasoning

    var id: String { rawValue }

    /// 카탈로그 기본 표시 이름. 저장된 표시 이름이 있으면 그쪽을 써요.
    var defaultName: String {
        IngredientCatalog.bundled.space(rawValue)?.name ?? rawValue
    }

    /// 양념 공간 재료는 양을 저장하지 않아요.
    var tracksAmount: Bool { self != .seasoning }

    /// 공간 탭·내비 아이콘 그림 (`Assets.xcassets/Icons`, Figma `Icon/illust/*`). 컬러, 원래 색 그대로.
    /// 대응표: `docs/assets-icons.md`
    var iconAsset: String { "icon_space_\(rawValue)" }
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

    /// 0–33 조금 · 34–66 보통 · 67–100 넉넉 (사용자 결정 2026-12-07, 기능 명세 3-6).
    /// 범위 밖 값은 0–100으로 자른 뒤 계산해요.
    init(percent: Int) {
        switch Amount.clamp(percent) {
        case ...33: self = .low
        case ...66: self = .normal
        default: self = .plenty
        }
    }

    static func clamp(_ percent: Int) -> Int { min(max(percent, 0), 100) }

    /// (임시) 새로 넣은 재료 · 양념에서 꺼낸 재료의 기본 양 50(보통) — `docs/decisions.md`
    static let defaultPercent = 50

    /// 옛 3단계 기록 → 값 (임시, 옛 막대 그림 위치 25 / 53 / 82%와 가깝게). 기능 명세 3-6 "옛 기록 옮기기".
    var migratedPercent: Int {
        switch self {
        case .low: 20
        case .normal: 50
        case .plenty: 85
        }
    }
}
