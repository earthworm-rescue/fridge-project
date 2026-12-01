import Foundation

/// `Data/ingredients.json` (Figma에서 만든 재료 시드)을 읽는 모델.
/// 공간·칸은 내부 키로 비교하고, `name`은 화면 표시에만 써요.
/// 카탈로그는 앱 번들에서 읽기만 해요 (동기화하지 않아요).
struct IngredientCatalog: Decodable, Sendable {
    let version: Int
    let spaces: [Space]
    let ingredients: [Ingredient]
    /// 재료 키 → 재료. 키 232개는 모두 겹치지 않아요 (기능 명세 3-1).
    let ingredientsByKey: [String: Ingredient]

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

    struct Ingredient: Decodable, Sendable, Identifiable, Hashable {
        let key: String
        let name: String
        let space: String
        let compartment: String
        /// 선반 셀 크기 (가로, 세로) — 24pt 칸 단위, 0.5 단위까지
        let cell: [Double]
        /// Figma 컴포넌트 이름. 그림이 아직 없으면 nil
        let asset: String?
        var id: String { "\(space).\(key)" }

        var cellWidth: Double { cell.first ?? 1 }
        var cellHeight: Double { cell.count > 1 ? cell[1] : 1 }
    }

    private enum CodingKeys: String, CodingKey { case version, spaces, ingredients }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        spaces = try c.decode([Space].self, forKey: .spaces)
        ingredients = try c.decode([Ingredient].self, forKey: .ingredients)
        ingredientsByKey = Dictionary(ingredients.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func ingredients(in space: String, compartment: String) -> [Ingredient] {
        ingredients.filter { $0.space == space && $0.compartment == compartment }
    }

    func ingredient(forKey key: String) -> Ingredient? { ingredientsByKey[key] }

    func space(_ key: String) -> Space? { spaces.first { $0.key == key } }

    static func load(from bundle: Bundle = .main) throws -> IngredientCatalog {
        guard let url = bundle.url(forResource: "ingredients", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(IngredientCatalog.self, from: Data(contentsOf: url))
    }

    /// 앱 번들에 든 카탈로그. 번들에 항상 들어 있어서 읽기 실패는 빌드 문제예요.
    static let bundled: IngredientCatalog = {
        do { return try load() }
        catch { fatalError("Data/ingredients.json을 읽지 못했어요: \(error)") }
    }()
}
