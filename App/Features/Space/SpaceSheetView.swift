import SwiftUI
import SwiftData
import DesignSystem

/// 공간 시트 (`743:47125`). 머리 · 공간 탭 · 칸 카드 · 정보 바(시트 안 오버레이) · 실행취소 토스트.
struct SpaceSheetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \OwnedItem.addedAt, order: .reverse) private var items: [OwnedItem]
    @Query(sort: \KitchenCompartment.sortIndex) private var compartments: [KitchenCompartment]
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    @State private var space: SpaceKey
    @State private var selectedID: UUID?
    @State private var showAdd = false
    @State private var toast: UndoToast?
    private let initialSelectionKey: String?

    struct UndoToast: Equatable {
        let id = UUID()
        let message: String
        let removed: KitchenInventory.RemovedItem
    }

    init(initialSpace: SpaceKey, initialSelectionKey: String? = nil) {
        _space = State(initialValue: initialSpace)
        self.initialSelectionKey = initialSelectionKey
    }

    private var inventory: KitchenInventory { KitchenInventory(context: context) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                SpaceTabBar(items: SpaceKey.allCases.map {
                    SegmentTabItem(id: $0, title: spaceName($0), systemImage: $0.iconSystemName)
                }, selection: $space)
                GeometryReader { geo in
                    ScrollView {
                        compartmentGrid(size: geo.size)
                            .padding(DSSpacing.s5)
                            .frame(minHeight: geo.size.height, alignment: .top)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedID = nil } // 빈 곳을 누르면 정보 바를 닫아요
                    }
                    .id(space) // 탭을 바꾸면 스크롤은 맨 위 (임시)
                }
            }
            .background(DSColor.Background.default)
            .overlay(alignment: .bottom) { bottomOverlay }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showAdd) {
                AddIngredientView(space: space)
            }
        }
        .onChange(of: space) { selectedID = nil }
        .onAppear(perform: applyInitialSelection)
        .task(id: toast?.id) {
            guard let current = toast?.id else { return }
            try? await Task.sleep(for: .seconds(4))
            if toast?.id == current { withAnimation { toast = nil } }
        }
    }

    // MARK: 머리

    private var header: some View {
        VStack(spacing: 0) {
            SheetHandle()
            HStack(spacing: DSSpacing.s2) {
                // (임시) 제목 B `내 재료 보기` — docs/decisions.md
                Text("내 재료 보기")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(DSColor.Text.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                IconPair {
                    Button { selectedID = nil; showAdd = true } label: { IconPairLabel(systemName: "plus") }
                        .buttonStyle(PressDimStyle())
                        .accessibilityLabel("재료 추가")
                } trailing: {
                    Button { dismiss() } label: { IconPairLabel(systemName: "xmark") }
                        .buttonStyle(PressDimStyle())
                        .accessibilityLabel("닫기")
                }
            }
            .padding(.horizontal, DSSpacing.s5)
            .frame(minHeight: DSSize.s12)
        }
    }

    // MARK: 칸 영역

    @ViewBuilder
    private func compartmentGrid(size: CGSize) -> some View {
        let gap = DSSpacing.s2
        let rowCount: CGFloat = 4
        let rowHeight = max(120, (size.height - DSSpacing.s5 * 2 - gap * (rowCount - 1)) / rowCount)
        let contentWidth = size.width - DSSpacing.s5 * 2
        let rows = CompartmentArrangement.rows(for: space)

        if space == .fridge {
            // 1~2줄: 왼쪽 2열(유제품·계란, 고기·생선) + 오른쪽 1열 음료 문칸 (Figma 239 : 115)
            let doorWidth = ((contentWidth - gap) * 115 / 354).rounded()
            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    VStack(spacing: gap) {
                        card(rows[0][0]).frame(height: rowHeight)
                        card(rows[1][0]).frame(height: rowHeight)
                    }
                    card(CompartmentArrangement.fridgeDoor).frame(width: doorWidth, height: rowHeight * 2 + gap)
                }
                card(rows[2][0]).frame(height: rowHeight)
                card(rows[3][0]).frame(height: rowHeight)
            }
        } else {
            VStack(spacing: gap) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(row, id: \.self) { key in card(key) }
                    }
                    .frame(height: rowHeight)
                }
            }
        }
    }

    private func card(_ compartmentKey: String) -> some View {
        let inCompartment = items.filter { $0.spaceKey == space.rawValue && $0.compartmentKey == compartmentKey }
        let limit = CompartmentArrangement.visibleLimit(space: space, compartment: compartmentKey)
        let visible = Array(inCompartment.prefix(limit))
        return CompartmentCard(title: compartmentName(compartmentKey, in: space), count: inCompartment.count) {
            ShelfLayout {
                ForEach(visible, id: \.id) { item in
                    ShelfItemView(item: item, isSelected: item.id == selectedID) {
                        withAnimation(.snappy(duration: 0.2)) { selectedID = item.id }
                    }
                    .shelfCell(item.ingredient?.cellWidth ?? 1, item.ingredient?.cellHeight ?? 1)
                }
            }
        }
    }

    // MARK: 정보 바 · 토스트

    private var selectedItem: OwnedItem? {
        guard let selectedID else { return nil }
        return items.first { $0.id == selectedID && $0.spaceKey == space.rawValue }
    }

    @ViewBuilder
    private var bottomOverlay: some View {
        VStack(spacing: DSSpacing.s2) {
            if let toast {
                Toast(message: toast.message, actionTitle: "실행취소") { undo(toast) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if let item = selectedItem {
                infoBar(for: item)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, DSSpacing.s5)
        .animation(.snappy(duration: 0.25), value: selectedID)
        .animation(.snappy(duration: 0.25), value: toast)
    }

    private func infoBar(for item: OwnedItem) -> some View {
        let quantity: Binding<QuantityLevel>? = (item.space?.tracksAmount ?? false)
            ? Binding(
                get: { (item.amountLevel ?? .normal).quantityLevel },
                set: { try? inventory.setAmount(Amount($0), for: item) }
            )
            : nil
        return InfoBar(
            title: item.displayName,
            subtitle: compartmentName(item.compartmentKey, in: space), // (임시) 칸 이름 A
            quantity: quantity,
            onDelete: { remove(item, message: "삭제했어요") },
            onClose: { selectedID = nil },
            onUsedUp: { remove(item, message: "다 썼어요") } // 장보기 담기는 장보기 기능 단계에서
        ) {
            // (임시) 칸 옮기기 A: 시스템 메뉴, 같은 공간 칸만, 지금 칸 체크
            Menu {
                ForEach(spaceCompartments) { compartment in
                    Button {
                        try? inventory.move(item, to: compartment.key)
                    } label: {
                        if compartment.key == item.compartmentKey {
                            Label(compartment.displayName, systemImage: "checkmark")
                        } else {
                            Text(compartment.displayName)
                        }
                    }
                }
            } label: {
                IconPairLabel(systemName: "arrow.left.arrow.right")
            }
            .accessibilityLabel("칸 옮기기")
        }
    }

    private func remove(_ item: OwnedItem, message: String) {
        guard let removed = try? inventory.remove(item) else { return }
        selectedID = nil
        toast = UndoToast(message: message, removed: removed)
    }

    private func undo(_ current: UndoToast) {
        try? inventory.restore(current.removed)
        toast = nil
    }

    // MARK: 이름

    private var spaceCompartments: [KitchenCompartment] {
        compartments.filter { $0.spaceKey == space.rawValue }
    }

    private func spaceName(_ key: SpaceKey) -> String {
        spaces.first { $0.key == key.rawValue }?.displayName ?? key.defaultName
    }

    private func compartmentName(_ key: String, in space: SpaceKey) -> String {
        compartments.first { $0.spaceKey == space.rawValue && $0.key == key }?.displayName
            ?? IngredientCatalog.bundled.space(space.rawValue)?.compartments.first { $0.key == key }?.name
            ?? key
    }

    private func applyInitialSelection() {
        guard let key = initialSelectionKey, selectedID == nil else { return }
        selectedID = items.first { $0.spaceKey == space.rawValue && $0.ingredientKey == key }?.id
    }
}

#Preview {
    let container = Persistence.memoryContainer()
    KitchenSeeder.bootstrap(container.mainContext)
    let inventory = KitchenInventory(context: container.mainContext)
    for key in ["milk", "unsalted_butter", "egg", "water", "cola", "beef", "tofu", "green_onion"] {
        _ = try? inventory.add(ingredientKey: key, to: .fridge)
    }
    return SpaceSheetView(initialSpace: .fridge).modelContainer(container)
}
