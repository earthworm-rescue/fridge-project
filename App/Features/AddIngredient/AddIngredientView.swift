import SwiftUI
import SwiftData
import DesignSystem

/// 재료 추가 (`757:68274`). 공간 시트 안 `NavigationStack` push (임시 A).
/// 고른 재료는 각자 집 공간 · 칸(카탈로그)에 들어가요 (결정 2026-12-07 A). `space`는 처음 고른 왼쪽 목록과 돌아갈 탭이에요.
struct AddIngredientView: View {
    let space: SpaceKey
    /// 어디서 열었는지 — 내 주방(공간 시트 push) · 장보기(`재료 보기` 시트, 명세 shopping 4-3).
    var purpose: Purpose = .kitchen

    enum Purpose {
        /// 내 주방: 고른 재료를 각자 집 공간 · 칸에 넣어요. `Added` = 집 공간에 이미 있음.
        case kitchen
        /// 장보기: 제목 `재료 보기` · 오른쪽 닫기. `Added` = 이번 주 장에 아직 안 그은 같은 재료가 있음 (`added`).
        /// `N개 추가하기`는 고른 순서대로 `onAdd`에 넘기고 시트를 닫아요 (넣는 건 장보기 화면이 해요).
        case shopping(added: Set<String>, onAdd: ([String]) -> Void)
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AddedElsewhereToastCenter.self) private var elsewhereToast: AddedElsewhereToastCenter?
    @Query private var items: [OwnedItem]
    @Query(sort: \KitchenCompartment.sortIndex) private var compartments: [KitchenCompartment]
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    @State private var browsing: SpaceKey
    @State private var picked: IngredientPicks
    /// "이미 추가한 재료예요." 토스트 (Figma 1116:25054). 바뀔 때마다 새 id라 다시 눌러도 시간이 새로 가요.
    @State private var addedToastID: UUID?

    init(space: SpaceKey, browsing: SpaceKey? = nil, purpose: Purpose = .kitchen) {
        self.space = space
        self.purpose = purpose
        _browsing = State(initialValue: browsing ?? space) // 처음에는 지금 탭의 공간
        #if DEBUG
        _picked = State(initialValue: IngredientPicks(DebugLaunchOptions.pickIngredientKeys))
        #else
        _picked = State(initialValue: IngredientPicks())
        #endif
    }

    private var inventory: KitchenInventory { KitchenInventory(context: context) }
    private let catalog = IngredientCatalog.bundled

    /// 집 공간(카탈로그 `space`)에 이미 있는 재료 — `Added`.
    private var addedKeys: Set<String> {
        if case .shopping(let added, _) = purpose { return added }
        return Set(items.compactMap { item in
            guard let key = item.ingredientKey, catalog.ingredient(forKey: key)?.space == item.spaceKey else { return nil }
            return key
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            if case .shopping = purpose {
                // 장보기 `재료 보기` 시트 (Figma `1678:34192`): 손잡이 · 제목 · 오른쪽 닫기.
                SheetHeader("재료 보기") {
                    IconButton(.close, label: "닫기") { dismiss() }
                        .padding(.trailing, -(DSSize.s11 - IconButton.diameter) / 2)
                }
            } else {
                kitchenHeader
            }

            HStack(spacing: 0) {
                spaceList
                ingredientList
            }
            // Figma `Content` 위쪽 테: 머리 아래 화면 폭 전체 1pt 가로 구분선 (디자인 QA 2026-12-09 C5). 내용 자리는 그대로.
            .overlay(alignment: .top) {
                Rectangle().fill(DSColor.Border.default).frame(height: DSBorderWidth.s1)
            }
        }
        .background(DSColor.Background.default)
        .overlay(alignment: .bottom) { bottomBar }
        .overlay(alignment: .bottom) { addedToast }
        .animation(.snappy(duration: 0.25), value: addedToastID)
        #if DEBUG
        .onAppear { if DebugLaunchOptions.showsAddedToast { addedToastID = UUID() } }
        #endif
        .task(id: addedToastID) {
            guard let current = addedToastID else { return }
            #if DEBUG
            if DebugLaunchOptions.showsAddedToast { return } // QA 스크린샷용: 안 사라져요
            #endif
            try? await Task.sleep(for: Toast.displayDuration(hasAction: false, voiceOver: false)) // 앱 공통 글자만 토스트 시간 (DS)
            if addedToastID == current { addedToastID = nil }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var kitchenHeader: some View {
        VStack(spacing: 0) {
            SheetHandle()
            // Figma Sheet Header: 왼쪽 20 · 버튼과 제목 사이 8 (`IconButton` 원 28pt가 44pt 틀 안쪽 8이라 spacing 0 + 12)
            HStack(spacing: 0) {
                IconButton(.back, label: "뒤로") { dismiss() } // (임시) 고른 것은 묻지 않고 버려요
                Text("재료 추가")
                    .dsFont(DSFont.title)
                    .foregroundStyle(DSColor.Text.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DSSpacing.s3)
            .frame(minHeight: DSSize.s12)
        }
    }

    // MARK: 왼쪽 공간 목록

    private var pickedSpaces: Set<String> { picked.spaceKeys(in: catalog) }

    private var spaceList: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(SpaceKey.allCases) { key in
                // 주황 점: 이 공간 목록에서 지금 고른 재료(칩)가 있음 (결정 2026-12-07)
                CategoryNavItem(title: spaceName(key), icon: .image(Image(key.iconAsset)),
                                isSelected: key == browsing,
                                showsDot: pickedSpaces.contains(key.rawValue)) { browsing = key }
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
                    // 두 줄 이름 카드(110)가 있는 줄에서도 카드 위끝을 맞춰요 (Figma, 디자인 QA 2026-12-09 C4).
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(60), spacing: DSSpacing.s1, alignment: .top), count: 4),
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
        if addedKeys.contains(key) { return .added } // Added 판정은 재료의 집 공간 기준
        return picked.contains(key) ? .selected : .default
    }

    private func toggle(_ key: String) {
        guard !addedKeys.contains(key) else {
            // 이미 있는 재료는 고르지 않고 알려만 줘요.
            addedToastID = UUID()
            Toast.announce(Self.addedToastMessage)
            return
        }
        picked.toggle(key)
    }

    static let addedToastMessage = "이미 추가한 재료예요."

    /// Figma 1116:27737 — 가운데, 버튼 줄 위 32 (Figma 31). 칩 줄 위에 겹쳐요.
    @ViewBuilder
    private var addedToast: some View {
        if addedToastID != nil {
            Toast(message: Self.addedToastMessage, icon: .icon(.checkCircle))
                .padding(.bottom, DSSize.s11 + DSSpacing.s1 + DSSpacing.s8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .allowsHitTesting(false)
        }
    }

    // MARK: 아래 버튼 줄

    /// 목록 아래 여백: 버튼 줄 102 (스펙), 칩 줄이 보이면 칩 28 + 간격 12 더 (Figma 898:57123 높이 108 vs 770:70384 68).
    /// 칩 줄 ScrollView를 위아래로 넓히는 값: (44 − 28) ÷ 2 = 8 → ✕ 누르는 영역이 온전히 44pt.
    static let chipRowHitInset: CGFloat = (DSSize.s11 - Chip.rowHeight) / 2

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
        // 바 전체가 누름을 먹어요: 칩 줄 빈 곳 · 버튼 위 여백을 눌러도 뒤에 가려진 카드가 골라지지 않게 (QA 2026-12-09 버그 B).
        // 칩 ✕ · 버튼은 자기 누름이 먼저라 그대로예요.
        .contentShape(Rectangle())
        .onTapGesture {}
    }

    /// 고른 순서대로 칩. 많아도 쌓지 않고 한 줄 가로 스와이프 (사용자 결정 2026-12-07, Figma 898:57900):
    /// 스크롤 막대 없음, 줄 높이 28 고정, 오른쪽 끝 칩이 화면 끝에서 잘려 보여 넘길 수 있음을 알려요.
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
            // ✕ 누르는 영역 44pt가 ScrollView에 잘리지 않게 위아래로 8씩 넓히고(QA 2026-12-07),
            // 바깥 레이아웃은 음수 여백으로 되돌려 보이는 줄 높이 · 간격은 28 · 12 그대로예요.
            .contentMargins(.vertical, Self.chipRowHitInset, for: .scrollContent)
            .frame(height: Chip.rowHeight + 2 * Self.chipRowHitInset)
            .padding(.vertical, -Self.chipRowHitInset)
            // 칩이 늘면 새로 고른(맨 끝) 칩으로 스크롤해요. 빼거나 초기화할 때는 그대로 (사용자 결정 2026-12-07).
            .onChange(of: picked.keys) { old, new in
                guard new.count > old.count, let last = new.last else { return }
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
                Label { Text(picked.addButtonTitle) } icon: { DSIcon.arrowCurl.view(side: DSSize.s5) }
                    .labelStyle(TrailingIconLabelStyle())
            }
            .buttonStyle(TextButtonStyle(.tinted))
        }
        .disabled(picked.isEmpty)
        .padding(.horizontal, DSSpacing.s5)
    }

    // MARK: 추가

    /// 고른 재료를 각자 집 공간 · 칸에 넣고 공간 시트(열어 둔 탭)로 돌아가요. 묻지 않아요.
    private func startAdding() {
        if case .shopping(_, let onAdd) = purpose {
            let keys = picked.keys
            picked.clear()
            dismiss()
            onAdd(keys)
            return
        }
        let base = Date.now
        var added: [String] = []
        for (index, key) in picked.keys.enumerated() {
            // 나중에 고른 재료가 조금 더 최근 — 장면에서 고른 순서가 유지돼요.
            if (try? inventory.addToHome(ingredientKey: key, at: base.addingTimeInterval(Double(index) * 0.001))) != nil {
                added.append(key)
            }
        }
        // 지금 시트 공간이 아닌 제 공간에 들어간 게 있으면 시트에서 토스트로 알려요 (결정 2026-12-07, 4-11).
        if let message = AddedElsewhereNotice.message(addedKeys: added, currentSpace: space, catalog: catalog,
                                                      spaceName: spaceName) {
            elsewhereToast?.show(message)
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
