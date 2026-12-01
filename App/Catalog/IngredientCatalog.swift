import Foundation

/// `Data/ingredients.json` (Figma에서 만든 재료 시드)을 읽는 모델.
/// 공간·칸은 내부 키로 비교하고, `name`은 화면 표시에만 써요.
struct IngredientCatalog: Decodable, Sendable {
    let version: Int
    let spaces: [Space]
    let ingredients: [Ingredient]

    struct Space: Decodable, Sendable, Identifiable {
        let key: String
        let name: String
        let compartments: [Compartment]
        var id: String { key }
    }

    struct Compartment: Decodable, Sendable, Identifiable {
        let key: String
        let name: String
        var id: String { key }
    }

    struct Ingredient: Decodable, Sendable, Identifiable {
        let key: String
        let name: String
        let space: String
        let compartment: String
        /// 선반 셀 크기 (가로, 세로) — 24pt 칸 단위, 0.5 단위까지
        let cell: [Double]
        /// Figma 컴포넌트 이름. 그림이 아직 없으면 nil
        let asset: String?
        var id: String { "\(space).\(key)" }
    }

    func ingredients(in space: String, compartment: String) -> [Ingredient] {
        ingredients.filter { $0.space == space && $0.compartment == compartment }
    }

    static func load(from bundle: Bundle = .main) throws -> IngredientCatalog {
        guard let url = bundle.url(forResource: "ingredients", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(IngredientCatalog.self, from: Data(contentsOf: url))
    }
}
