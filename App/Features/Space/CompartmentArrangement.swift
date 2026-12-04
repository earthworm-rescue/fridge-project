import Foundation
import DesignSystem

/// 공간별 칸 자리 (기능 명세 4-4)와 장면에 보이는 재료 수 (4-7, 임시 값).
enum CompartmentArrangement {
    /// 위 → 아래 줄. 한 줄에 칸이 2개면 반씩 나눠요 (임시).
    /// 냉장은 1~2줄 오른쪽에 음료 문칸이 세로로 길게 있어서 화면에서 따로 그려요 (`fridgeDoor`).
    static func rows(for space: SpaceKey) -> [[String]] {
        switch space {
        case .fridge: [["dairyEgg"], ["meatFish"], ["others"], ["vegetablesFruit"]]
        case .freezer: [["snacksIce", "riceBread"], ["readyMeals"], ["meatFish"], ["vegetablesFruit"]]
        case .pantry: [["snacksTea", "driedSeafood"], ["cannedInstant"], ["grainsNoodles"], ["vegetablesFruit"]]
        case .seasoning: [["pastesSauces"], ["soySauceOilVinegar"], ["powdersSpices"], ["sweetenersSyrups"]]
        }
    }

    /// 냉장 1~2줄 오른쪽 세로로 긴 칸.
    static let fridgeDoor = "drinks"

    /// 화면에 나오는 모든 칸 키.
    static func allKeys(for space: SpaceKey) -> [String] {
        rows(for: space).flatMap { $0 } + (space == .fridge ? [fridgeDoor] : [])
    }

    /// (임시) 좁은 칸 6개, 한 줄 전체 칸 10개, 음료 문칸 6개.
    static func visibleLimit(space: SpaceKey, compartment: String) -> Int {
        if space == .fridge {
            return ["dairyEgg", "meatFish", fridgeDoor].contains(compartment) ? 6 : 10
        }
        let row = rows(for: space).first { $0.contains(compartment) } ?? []
        return row.count > 1 ? 6 : 10
    }
}

extension Amount {
    /// DesignSystem `QuantityLevel` ↔ 앱 `Amount`.
    init(_ level: QuantityLevel) {
        switch level {
        case .low: self = .low
        case .normal: self = .normal
        case .plenty: self = .plenty
        }
    }

    var quantityLevel: QuantityLevel {
        switch self {
        case .low: .low
        case .normal: .normal
        case .plenty: .plenty
        }
    }
}
