import SwiftUI
import SwiftData
import DesignSystem

/// 재료 추가 (`757:68274`). 공간 시트 안 `NavigationStack` push (임시 A).
/// 고른 재료는 모두 `space`(공간 시트의 지금 탭)에 들어가요.
struct AddIngredientView: View {
    let space: SpaceKey

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [OwnedItem]
    @Query(sort: \KitchenCompartment.sortIndex) private var compartments: [KitchenCompartment]
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    @State private var browsing: SpaceKey
    @State private var picked: IngredientPicks
    // "어느 칸에 둘까요?" 흐름
    @State private var pendingAsks: [String] = []
    @State private var chosen: [String: String] = [:]
    @State private var asking: String?
    @State private var dialogShown = false

    init(space: SpaceKey, browsing: SpaceKey? = nil) {
        self.space = space
        _browsing = State(initialValue: browsing ?? space) // 처음에는 지금 탭의 공간
        #if DEBUG
        _picked = State(initialValue: IngredientPicks(DebugLaunchOptions.pickIngredientKeys))
        #else
        _picked = State(initialValue: IngredientPicks())
        #endif
    }

    private var inventory: KitchenInventory { KitchenInventory(context: context) }
    private let catalog = IngredientCatalog.bundled

    private var addedKeys: Set<String> {
        Set(items.filter { $0.spaceKey == space.rawValue }.compactMap(\.ingredientKey))
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHandle()
            HStack(spacing: DSSpacing.s1) {
                IconButton(systemName: "arrow.left", label: "뒤로") { dismiss() } // (임시) 고른 것은 묻지 않고 버려요
                Text("재료 추가")
                    .dsFont(DSFont.title)
                    .foregroundStyle(DSColor.Text.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DSSpacing.s3)
            .frame(minHeight: DSSize.s12)

            HStack(spacing: 0) {
                spaceList
                ingredientList
            }
        }
        .background(DSColor.Background.default)
        .overlay(alignment: .bottom) { bottomBar }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("어느 칸에 둘까요?", isPresented: $dialogShown, titleVisibility: .visible,
                            presenting: asking) { key in
            ForEach(compartments.filter { $0.spaceKey == space.rawValue }) { compartment in
                Button(compartment.displayName) { chosen[key] = compartment.key }
            }
            Button("취소", role: .cancel) {}
        } message: { key in
            Text("\(catalog.ingredient(forKey: key)?.name ?? key)을(를) \(spaceName(space))에 넣을 칸을 골라 주세요.")
        }
        .onChange(of: dialogShown) {
            guard !dialogShown else { return }
            // 시트가 완전히 닫힌 뒤 다음 재료를 물어요.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                asking = nil
                askNextOrCommit()
            }
        }
    }

    // MARK: 왼쪽 공간 목록

    private var spaceList: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(SpaceKey.allCases) { key in
                CategoryNavItem(title: spaceName(key), icon: .image(Image(key.iconAsset)),
                                isSelected: key == browsing) { browsing = key }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, DSSpacing.s3)
        .padding(.leading, DSSpacing.s5)
        .padding(.trailing, DSSpacing.s3)
        .frame(width: 120, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .trailing) {
            Rectangle().fill(DSColor.Border.default).frame(width: DSBorderWidth.s1)
        }
    }

    // MARK: 오른쪽 재료 목록

    private var ingredientList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // 카탈로그 재료가 없는 칸(예: 냉동 고기·생선)은 제목도 숨겨요 (QA B6).
                ForEach((catalog.space(browsing.rawValue)?.compartments ?? []).filter {
                    !catalog.ingredients(in: browsing.rawValue, compartment: $0.key).isEmpty
                }) { compartment in
                    Text(compartmentName(compartment.key, in: browsing))
                        .dsFont(DSFont.body)
                        .foregroundStyle(DSColor.Text.secondary)
                        .padding(.top, DSSpacing.s4)
                        .padding(.leading, DSSpacing.s3)
                        .padding(.bottom, DSSpacing.s2)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(60), spacing: DSSpacing.s1), count: 4),
                              alignment: .leading, spacing: DSSpacing.s1) {
                        ForEach(catalog.ingredients(in: browsing.rawValue, compartment: compartment.key)) { ingredient in
                            IngredientSelectCard(
                                name: ingredient.name, assetName: ingredient.key,
                                cell: ShelfCellSize(width: ingredient.cellWidth, height: ingredient.cellHeight),
                                state: state(of: ingredient.key)
                            ) { toggle(ingredient.key) }
                        }
                    }
                    .padding(.leading, DSSpacing.s3)
                    .padding(.trailing, DSSpacing.s5)
                    .padding(.bottom, DSSpacing.s3)
                }
            }
            .padding(.bottom, listBottomInset) // 아래 버튼 줄(+ 칩 줄)에 가리지 않게
        }
        .id(browsing)
        .frame(maxWidth: .infinity)
    }

    private func state(of key: String) -> IngredientSelectCard.State {
        if addedKeys.contains(key) { return .added } // Added 판정은 지금 공간 기준
        return picked.contains(key) ? .selected : .default
    }

    private func toggle(_ key: String) {
        guard !addedKeys.contains(key) else { return }
        picked.toggle(key)
    }

    // MARK: 아래 버튼 줄

    /// 목록 아래 여백: 버튼 줄 102 (스펙), 칩 줄이 보이면 칩 28 + 간격 12 더 (Figma 898:57123 높이 108 vs 770:70384 68).
    private var listBottomInset: CGFloat {
        102 + (picked.isEmpty ? 0 : Chip.rowHeight + DSSpacing.s3)
    }

    /// Figma `Bottom Bar` 898:57123 — 위 20 · 좌우 20 · 아래 4, 칩 줄과 버튼 줄 사이 12.
    /// 고른 게 없으면 칩 줄은 없어요 (770:70384).
    private var bottomBar: some View {
        VStack(spacing: DSSpacing.s3) {
            if !picked.isEmpty { chipRow }
            buttonRow
        }
        .padding(.top, DSSpacing.s5)
        .padding(.bottom, DSSpacing.s1)
        .background(DSColor.Background.default)
    }

    /// 고른 순서대로 칩. 가로로 스크롤하고, 넘치면 화면 끝까지 이어져요 (Figma 898:57900).
    private var chipRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DSSpacing.s1) {
                    ForEach(picked.keys, id: \.self) { key in
                        let name = catalog.ingredient(forKey: key)?.name ?? key
                        Chip(name, removeAccessibilityLabel: "\(name) 빼기") { picked.unpick(key) }
                            .id(key)
                    }
                }
            }
            .contentMargins(.horizontal, DSSpacing.s5, for: .scrollContent)
            .frame(height: Chip.rowHeight)
            // 새로 고른 칩이 보이게 끝으로 스크롤해요.
            .onChange(of: picked.keys.last) { _, last in
                guard let last else { return }
                withAnimation { proxy.scrollTo(last, anchor: .trailing) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("고른 재료")
    }

    private var buttonRow: some View {
        HStack(spacing: DSSpacing.s2) {
            Button("초기화") { picked.clear() }
                .buttonStyle(TextButtonStyle(.plain))
                .frame(width: 115)
            Button(action: startAdding) {
                // 1개 이상이면 "N개 추가하기" (Figma 898:54565), 0개는 "추가하기" (770:70384)
                Label(picked.addButtonTitle, systemImage: "arrow.turn.down.right")
                    .labelStyle(TrailingIconLabelStyle())
            }
            .buttonStyle(TextButtonStyle(.tinted))
        }
        .disabled(picked.isEmpty)
        .padding(.horizontal, DSSpacing.s5)
    }

    // MARK: 추가

    private func startAdding() {
        chosen = [:]
        pendingAsks = picked.keys.filter { inventory.autoCompartmentKey(for: $0, in: space) == nil }
        askNextOrCommit()
    }

    /// 자동 배정이 안 되는 재료는 하나씩 한 번 물어요 (임시: confirmationDialog). 취소하면 그 재료는 넣지 않아요.
    private func askNextOrCommit() {
        if !pendingAsks.isEmpty {
            asking = pendingAsks.removeFirst()
            dialogShown = true
            return
        }
        commit()
    }

    private func commit() {
        let base = Date.now
        for (index, key) in picked.keys.enumerated() {
            guard let compartment = chosen[key] ?? inventory.autoCompartmentKey(for: key, in: space) else { continue }
            // 나중에 고른 재료가 조금 더 최근 — 장면에서 고른 순서가 유지돼요.
            _ = try? inventory.add(ingredientKey: key, to: space, compartmentKey: compartment,
                                   at: base.addingTimeInterval(Double(index) * 0.001))
        }
        picked.clear()
        dismiss()
    }

    // MARK: 이름

    private func spaceName(_ key: SpaceKey) -> String {
        spaces.first { $0.key == key.rawValue }?.displayName ?? key.defaultName
    }

    private func compartmentName(_ key: String, in space: SpaceKey) -> String {
        compartments.first { $0.spaceKey == space.rawValue && $0.key == key }?.displayName
            ?? catalog.space(space.rawValue)?.compartments.first { $0.key == key }?.name ?? key
    }
}

/// 글자 뒤에 아이콘 (`추가하기 ↪`).
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: DSSpacing.s1) {
            configuration.title
            configuration.icon
        }
    }
}

#Preview {
    let container = Persistence.memoryContainer()
    KitchenSeeder.bootstrap(container.mainContext)
    _ = try? KitchenInventory(context: container.mainContext).add(ingredientKey: "cola", to: .fridge)
    return NavigationStack { AddIngredientView(space: .fridge) }.modelContainer(container)
}
