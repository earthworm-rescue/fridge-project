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

/// 칸 표시 이름 글자 규칙 (결정 2026-12-15 "칸 상세 제목만 쉼표 후 붙여쓰기 하고 다른 문법들은 모두 쉼표 후 띄어쓰기").
/// 저장 · 카탈로그 이름은 쉼표 뒤 한 칸(`유제품, 계란`)이 기본이고, 그대로 쓰면 돼요.
/// 칸 상세 화면 제목(Figma `Sheet Header` Title)처럼 붙여 써야 하는 곳만 `compact(_:)`를 써요.
enum CompartmentName {
    /// 쉼표 뒤 띄어쓰기를 없애요: `유제품, 계란` → `유제품,계란`. 쉼표가 없으면 그대로.
    static func compact(_ name: String) -> String {
        name.replacingOccurrences(of: ", ", with: ",")
    }
}

extension IngredientCatalog {
    /// 앱 재료 목록에 없는 재료(이름으로 넣은 재료)의 그림 — Figma `Illust/Ingredient/Etc` `1791:34798` (36×18, 사용자 결정 2026-12-22 (가)).
    /// 에셋은 `tools/export_ingredients.py`의 `EXTRAS`가 만들어요. 칸 크기는 Figma 컴포넌트 ÷ 24 = 1.5 × 0.75.
    /// 화면마다 크기 (사용자 결정 2026-12-22): 정리 카드 32×16 · 칸 상세 52×26(다른 재료처럼 긴 변 52) ·
    /// 선반 24×12 — 선반 배치 칸은 지금처럼 1×1(24)이라 다른 재료 자리는 그대로, 그림은 칸 아래에 붙여요(선반 바닥 정렬 규칙).
    enum Unknown {
        static let assetName = "etc"
        static let cellWidth = 1.5
        static let cellHeight = 0.75
        /// 선반 그림 크기 (칸 단위) — 1×0.5 = 24×12, 선반 칸 1×1 안 아래.
        static let shelfArtWidth = 1.0
        static let shelfArtHeight = 0.5
    }
}
