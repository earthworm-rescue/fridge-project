import SwiftUI
import SwiftData
import DesignSystem

/// 공간 시트 (`743:47125`). 머리 · 공간 탭 · 칸 카드 · 정보 바(시트 안 오버레이) · 실행취소 토스트.
struct SpaceSheetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \OwnedItem.addedAt, order: .reverse) private var items: [OwnedItem]
    @Query(sort: \KitchenCompartment.sortIndex) private var compartments: [KitchenCompartment]
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    /// 탭(밑줄)과 옆으로 넘기는 페이지 (2026-12-07 스와이프 요청).
    @State private var paging: SpacePageSync
    @State private var pageProgress: SpacePageProgress
    @State private var selectedID: UUID?
    @State private var showAdd = false
    @State private var toast: SheetToast?
    /// `다 썼어요` 확인 창을 띄운 재료.
    @State private var usedUpItemID: UUID?
    private let initialSelectionKey: String?
    private let showUsedUpDialogOnAppear: Bool
    private let initialBrowseSpace: SpaceKey?

    struct SheetToast: Equatable {
        let id = UUID()
        let message: String
        var systemImage: String? = nil
        /// 있으면 `실행취소` 버튼을 보여요.
        var removed: KitchenInventory.RemovedItem? = nil
    }

    init(initialSpace: SpaceKey, initialSelectionKey: String? = nil, showUsedUpDialog: Bool = false,
         openAddIngredient: Bool = false, browseSpace: SpaceKey? = nil) {
        _showAdd = State(initialValue: openAddIngredient)
        self.initialBrowseSpace = browseSpace
        _paging = State(initialValue: SpacePageSync(space: initialSpace))
        _pageProgress = State(initialValue: SpacePageProgress(space: initialSpace))
        self.initialSelectionKey = initialSelectionKey
        self.showUsedUpDialogOnAppear = showUsedUpDialog
    }

    private var inventory: KitchenInventory { KitchenInventory(context: context) }

    /// 탭 바에 선택된 공간. 정보 바 · 재료 추가 · 칸 옮기기가 이 공간을 따라요.
    private var space: SpaceKey { paging.space }

    /// 탭을 누르면 밑줄 · 아이콘 · 레이블은 바로 바뀌고(애니메이션 없음), 페이지만 넘어가요.
    /// 손 움직임 줄이기에서는 넘어가는 애니메이션 없이 바로 그 페이지로 가요.
    private var tabSelection: Binding<SpaceKey> {
        Binding(
            get: { paging.space },
            set: { newSpace in
                paging.selectTab(newSpace)
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { paging.page = newSpace }
            }
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                SpacePagerTabBar(items: SpaceKey.allCases.map {
                    SegmentTabItem(id: $0, title: spaceName($0), icon: .image(Image($0.iconAsset)))
                }, selection: tabSelection, progress: pageProgress)
                GeometryReader { geo in
                    spacePager(size: geo.size)
                }
                // Figma `Shelves`(691pt)는 화면 아래 끝까지 써요. 아래 안전 영역까지 칸을 늘려 (QA B2)
                // iPhone 17에서 줄 높이 ≈ 157pt가 되게 해요.
                .ignoresSafeArea(.container, edges: .bottom)
            }
            .background(DSColor.Background.default)
            .overlay(alignment: .bottom) { bottomOverlay }
            .overlay { usedUpDialog }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showAdd) {
                AddIngredientView(space: space, browsing: initialBrowseSpace)
            }
        }
        .onChange(of: paging.space) { selectedID = nil }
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
                    .dsFont(DSFont.title)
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

    // MARK: 공간 페이지

    /// 공간마다 한 페이지씩 옆으로 넘겨요 (냉장 → 냉동 → 실온 → 양념, 양 끝은 고무줄처럼 튕겨요).
    /// 세로 스크롤은 페이지 안의 `ScrollView`가 맡아, 세로에 가까운 끌기로는 탭이 넘어가지 않아요.
    /// 페이지는 `LazyHStack`이 아니라 `HStack`이라 4개가 모두 살아 있어 각자 세로 스크롤 위치를 지켜요.
    private func spacePager(size: CGSize) -> some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(SpaceKey.allCases) { pageSpace in
                    ScrollView {
                        compartmentGrid(for: pageSpace, size: size)
                            .padding(DSSpacing.s5)
                            .frame(minHeight: size.height, alignment: .top)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedID = nil } // 빈 곳을 누르면 정보 바를 닫아요
                            // 맨 위에서 아래로 당기면 시트가 닫혀요 (지금 공간 페이지만).
                            .background(SheetContentScrollTracker(isActive: pageSpace == space))
                    }
                    .frame(width: size.width, height: size.height)
                    // VoiceOver는 지금 탭의 페이지만 읽어요. 공간을 바꾸는 길은 탭이에요.
                    .accessibilityHidden(pageSpace != space)
                    .id(pageSpace)
                }
            }
            .scrollTargetLayout()
            // 밑줄이 손가락(과 탭을 눌렀을 때 넘어가는 애니메이션)을 따라가도록 스크롤 위치를 알려요.
            .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView(axis: .horizontal)).minX } action: {
                pageProgress.update(contentOffset: $0, pageWidth: size.width)
            }
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $paging.page)
        .modifier(SpacePageSettleOnIdle(paging: $paging))
        // 시트를 앱 안에서 열면(부엌을 눌러서) `scrollPosition` 처음 값만으로는 첫 페이지에 머물러요.
        // 처음 공간 페이지로 직접 옮겨요 (애니메이션 없음).
        .onAppear { proxy.scrollTo(paging.space) }
        }
    }

    // MARK: 칸 영역

    @ViewBuilder
    private func compartmentGrid(for space: SpaceKey, size: CGSize) -> some View {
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
                        card(rows[0][0], in: space).frame(height: rowHeight)
                        card(rows[1][0], in: space).frame(height: rowHeight)
                    }
                    card(CompartmentArrangement.fridgeDoor, in: space).frame(width: doorWidth, height: rowHeight * 2 + gap)
                }
                card(rows[2][0], in: space).frame(height: rowHeight)
                card(rows[3][0], in: space).frame(height: rowHeight)
            }
        } else {
            VStack(spacing: gap) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(row, id: \.self) { key in card(key, in: space) }
                    }
                    .frame(height: rowHeight)
                }
            }
        }
    }

    private func card(_ compartmentKey: String, in space: SpaceKey) -> some View {
        let inCompartment = items.filter { $0.spaceKey == space.rawValue && $0.compartmentKey == compartmentKey }
        let limit = CompartmentArrangement.visibleLimit(space: space, compartment: compartmentKey)
        let visible = Array(inCompartment.prefix(limit))
        return CompartmentCard(title: compartmentName(compartmentKey, in: space), count: inCompartment.count) {
            // 최근 순으로 들어가는 만큼만 (최대 6/10/6). 넘치는 그림은 자르거나 줄이지 않고 빼요 (QA B2-2).
            GeometryReader { geo in
                let sizes = visible.map {
                    ShelfCellSize(width: $0.ingredient?.cellWidth ?? 1, height: $0.ingredient?.cellHeight ?? 1).points
                }
                let fitting = ShelfLayout.fittingCount(sizes: sizes, maxWidth: geo.size.width, maxHeight: geo.size.height)
                ShelfLayout {
                    ForEach(visible.prefix(fitting), id: \.id) { item in
                        ShelfItemView(item: item, isSelected: item.id == selectedID) {
                            withAnimation(.snappy(duration: 0.2)) { selectedID = item.id }
                        }
                        .shelfCell(item.ingredient?.cellWidth ?? 1, item.ingredient?.cellHeight ?? 1)
                    }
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
                Group {
                    if toast.removed != nil {
                        Toast(message: toast.message, systemImage: toast.systemImage,
                              actionTitle: "실행취소") { undo(toast) }
                    } else {
                        Toast(message: toast.message, systemImage: toast.systemImage)
                    }
                }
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
            onUsedUp: { usedUpItemID = item.id }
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
        toast = SheetToast(message: message, removed: removed)
    }

    private func undo(_ current: SheetToast) {
        if let removed = current.removed { try? inventory.restore(removed) }
        toast = nil
    }

    // MARK: 다 썼어요 확인 창 (Figma `743:55582`, 결정 2026-12-04)

    @ViewBuilder
    private var usedUpDialog: some View {
        if let id = usedUpItemID, let item = items.first(where: { $0.id == id }) {
            DialogOverlay(onDismiss: { usedUpItemID = nil }) { // 닫으면 아무 일도 없어요
                Dialog(
                    message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
                    primaryTitle: "장보기 목록에 추가하고 삭제",
                    primarySystemImage: "arrow.turn.down.right",
                    secondaryTitle: "재료만 삭제할게요",
                    onPrimary: {
                        usedUpItemID = nil
                        guard (try? inventory.moveToShoppingList(item)) != nil else { return }
                        selectedID = nil
                        // (임시) `보러가기`는 장보기 화면이 생기면, 실행취소는 없음
                        toast = SheetToast(message: "장보기 목록에 추가했어요.", systemImage: "basket.fill")
                    },
                    onSecondary: {
                        usedUpItemID = nil
                        remove(item, message: "삭제했어요") // 휴지통과 같은 토스트 + 실행취소 (임시)
                    }
                )
            }
            .transition(.opacity)
        }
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
        if showUsedUpDialogOnAppear { usedUpItemID = selectedID }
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
