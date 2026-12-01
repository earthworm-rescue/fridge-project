import SwiftUI
import DesignSystem

/// 임시 첫 화면: 재료 시드가 잘 들어왔는지 공간 › 칸 › 재료 수로 보여줘요.
/// 실제 화면(주방, 식단표, 장보기)은 기능 명세가 나오면 바꿔요.
struct RootView: View {
    @State private var catalog: IngredientCatalog?
    @State private var loadError: String?

    var body: some View {
        NavigationStack {
            List {
                if let catalog {
                    ForEach(catalog.spaces) { space in
                        Section(space.name) {
                            ForEach(space.compartments) { compartment in
                                let count = catalog.ingredients(in: space.key, compartment: compartment.key).count
                                LabeledContent(compartment.name, value: "\(count)")
                            }
                        }
                    }
                } else if let loadError {
                    Text(loadError).foregroundStyle(DSColor.Text.danger)
                }
            }
            .navigationTitle("냉장고")
        }
        .task {
            do { catalog = try IngredientCatalog.load() }
            catch { loadError = "재료 데이터를 읽지 못했어요: \(error.localizedDescription)" }
        }
    }
}

#Preview {
    RootView()
}
