import SwiftUI
import SwiftData
import DesignSystem

/// 공간 시트 (`743:47125`). 머리 · 공간 탭 · 칸 카드 · 정보 바(시트 안 오버레이) · 실행취소 토스트.
/// 칸 뱃지 → 칸 상세(`675:26224`), `+` → 재료 추가 — 둘 다 시트 안 `NavigationStack` push.
/// 정보 바 · 토스트 · `다 썼어요` 확인 창은 칸 상세 위에도 같이 떠요 (`752:66999`).
struct SpaceSheetView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \OwnedItem.addedAt, order: .reverse) private var allItems: [OwnedItem]
    @Query(sort: \KitchenCompartment.sortIndex) private var compartments: [KitchenCompartment]
    #if DEBUG
    @Environment(\.debugReplayItemFilter) private var replayFilter
    #endif
    /// 보이는 재료. Debug 첫 방문 다시 보기 중이면 그 전 재료는 빼요 (`DebugReplayItemFilter`).
    private var items: [OwnedItem] {
        #if DEBUG
        replayFilter?.visible(allItems) ?? allItems
        #else
        allItems
        #endif
    }
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]

    /// 탭(밑줄)과 옆으로 넘기는 페이지 (2026-12-07 스와이프 요청).
    @State private var paging: SpacePageSync
    @State private var pageProgress: SpacePageProgress
    @State private var selectedID: UUID?
    @State private var path: [Route]
    @State private var toast: SheetToast?
    /// 재료 추가 화면이 맡기는 "다른 공간에 넣었어요" 문구 → 위 `toast` 자리로 (한 번에 하나, 정보 바 위).
    @State private var elsewhereToast = AddedElsewhereToastCenter()
    /// `다 썼어요` 확인 창을 띄운 재료.
    @State private var usedUpItemID: UUID?
    private let initialSelectionKey: String?
    private let showUsedUpDialogOnAppear: Bool
    /// 요정 카드 · + 툴팁 (`kitchen-space.md` 4-13 · 4-14). `nil`이면 안 그려요 (미리보기).
    private let guide: SheetGuide?
    /// + 버튼 자리 (화면 좌표). 툴팁 꼬리를 그 가운데 아래에 붙여요.
    @State private var addButtonFrame: CGRect = .zero
    @State private var tooltipSize: CGSize = .zero
    @AccessibilityFocusState private var cardFocused: Bool

    /// 시트 안에서 넘어가는 화면.
    enum Route: Hashable {
        /// 칸 상세 (칸 키).
        case compartment(String)
        /// 재료 추가. `browsing`은 왼쪽 목록에서 처음 고를 공간 (nil이면 지금 탭).
        case add(browsing: SpaceKey?)
    }

    struct SheetToast: Equatable {
        let id = UUID()
        let message: String
        /// 아이콘 그림 (없으면 글자만).
        var glyph: Glyph? = nil
        /// 있으면 `실행취소` 버튼을 보여요.
        var removed: KitchenInventory.RemovedItem? = nil

        /// 보여 주는 시간은 DS `Toast.displayDuration` (실행취소가 있으면 6초, 글만 있으면 3초, VoiceOver를 켜면 실행취소 토스트는 10초).
        /// 삭제 토스트 (Figma "삭제 토스트" `745:61798`, 결정 2026-12-11): 휴지통 그림 + 문구 + `실행취소`.
        static let deleteMessage = "재료를 삭제했어요."
        static func deleted(_ removed: KitchenInventory.RemovedItem) -> SheetToast {
            SheetToast(message: deleteMessage, glyph: .ds(.trash), removed: removed)
        }

        /// 토스트 아이콘: 디자인 시스템 그림(`Icon/illust/*`) 또는 앱 에셋 (예: 장보기 탭 그림).
        enum Glyph: Equatable {
            case ds(DSIcon)
            case asset(String)
        }

        /// 장보기 토스트 그림 — Figma `Icon/tab/cart_on` = 앱 `tab_shopping_on` (Toast `1116:50514`).
        static let shoppingIconAsset = "tab_shopping_on"

        var icon: ItemIcon? {
            switch glyph {
            case .ds(let icon): .icon(icon)
            case .asset(let name): .image(Image(name))
            case nil: nil
            }
        }

        static func duration(hasAction: Bool, voiceOver: Bool) -> Duration {
            Toast.displayDuration(hasAction: hasAction, voiceOver: voiceOver)
        }
    }

    init(initialSpace: SpaceKey, guide: SheetGuide? = nil, initialSelectionKey: String? = nil,
         showUsedUpDialog: Bool = false,
         openAddIngredient: Bool = false, browseSpace: SpaceKey? = nil, openCompartment: String? = nil) {
        var initialPath: [Route] = []
        if let openCompartment { initialPath.append(.compartment(openCompartment)) }
        if openAddIngredient { initialPath.append(.add(browsing: browseSpace)) }
        _path = State(initialValue: initialPath)
        _paging = State(initialValue: SpacePageSync(space: initialSpace))
        _pageProgress = State(initialValue: SpacePageProgress(space: initialSpace))
        self.initialSelectionKey = initialSelectionKey
        self.showUsedUpDialogOnAppear = showUsedUpDialog
        self.guide = guide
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
        NavigationStack(path: $path) {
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
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .compartment(let key):
                    CompartmentDetailView(space: space, compartmentKey: key,
                                          title: compartmentName(key, in: space),
                                          selectedID: $selectedID,
                                          onBack: { if !path.isEmpty { path.removeLast() } },
                                          onAdd: { selectedID = nil; path.append(.add(browsing: nil)) })
                case .add(let browsing):
                    AddIngredientView(space: space, browsing: browsing)
                }
            }
        }
        .environment(elsewhereToast)
        // 시트 · 칸 상세 어디서든 같은 정보 바 · 토스트 · 확인 창 (재료 추가 화면에서는 숨김 — 그 화면의 아래 버튼 줄)
        // 요정 카드와 같은 자리라, 정보 바 · 토스트가 뜨면 카드를 숨겨요.
        .overlay(alignment: .bottom) { if !isAdding { bottomOverlay } }
        .overlay(alignment: .topLeading) {
            // 5 → 6번 바뀜(카드 → 툴팁)만 움직여요. 툴팁이 누름으로 사라질 때는 바로.
            ZStack(alignment: .topLeading) { addTooltip }
                .animation(.easeInOut(duration: SheetGuide.tooltipFadeIn).delay(SheetGuide.cardFadeOut),
                           value: guide?.firstVisitStep)
        }
        // 툴팁은 시간으로 사라지지 않고, 사용자가 무언가 하면 (그 동작은 그대로 하면서) 사라져요 (4-14).
        .simultaneousGesture(TapGesture().onEnded { guide?.userActed() })
        // 끌기 감지는 툴팁이 떠 있을 때만 켜요: 늘 켜 두면 머리 · 탭 · 손잡이 자리에서 아래로 당겨도
        // 시트가 안 내려가요 (2026-12-11 당겨 닫기 조사). 툴팁이 떠 있으면 첫 끌기는 툴팁만 지워요.
        .simultaneousGesture(DragGesture(minimumDistance: DSSpacing.s2).onChanged { _ in guide?.userActed() },
                             including: guide?.tooltipVisible == true ? .all : .subviews)
        // 요정 카드는 위 제스처 밖에 둬요: 5번 카드를 누르면 바로 6번 툴팁이 뜨는데, 같은 누름이 툴팁을 지우면 안 돼요.
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) { fairyCard }
                .animation(.easeInOut(duration: SheetGuide.cardFadeOut), value: guide?.firstVisitStep)
                // 8번 카드가 3초 뒤 (또는 누르면 바로) 사라질 때도 페이드 아웃 0.25.
                .animation(.easeInOut(duration: SheetGuide.cardFadeOut), value: guide?.doneCardVisible)
        }
        // 화면 전체(시트 위 띠 · 상태 막대까지)를 어둡게 덮어요 (Figma, 디자인 QA 2026-12-09). 닫으면 아무 일도 없어요.
        .dsDialog(item: $usedUpItemID, onDismiss: { usedUpItemID = nil }) { id in usedUpDialog(id) }
        .onChange(of: space) {
            selectedID = nil
            guide?.userActed()
        }
        .onChange(of: path) {
            selectedID = nil // 화면이 바뀌면 선택을 풀어요
            guide?.userActed()
            if path.isEmpty { guide?.listShown() } else { guide?.listHidden() }
        }
        .onChange(of: items.isEmpty) { wasEmpty, isEmpty in
            // 첫 방문 중 재료가 처음 생겼어요: 재료 추가 화면에서 넣었으면 사용자, 아니면 iCloud 동기화 (명세 10-3).
            if wasEmpty, !isEmpty { guide?.itemsAppeared(byUser: isAdding) }
        }
        .onAppear {
            applyInitialSelection()
            announceFirstVisitGuide()
        }
        // 재료 추가 화면이 맡긴 문구 · 8번 카드가 사라짐 → 다른 공간 토스트를 띄워요.
        .onChange(of: elsewhereToast.pending?.id) { showElsewhereToast() }
        .onChange(of: guide?.holdsToasts ?? false) { showElsewhereToast() }
        .onChange(of: guide?.tooltipVisible == true) { _, visible in
            if visible { announceTooltip() }
        }
        .task(id: toast?.id) {
            guard let current = toast?.id else { return }
            try? await Task.sleep(for: SheetToast.duration(hasAction: toast?.removed != nil,
                                                           voiceOver: UIAccessibility.isVoiceOverRunning))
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
                    Button { selectedID = nil; path.append(.add(browsing: nil)) } label: { IconPairLabel(.plus) }
                        .buttonStyle(PressDimStyle())
                        .accessibilityLabel("재료 추가")
                        // 툴팁이 떠 있는 동안 VoiceOver 힌트로 같은 말을 읽어요 (4-14).
                        .accessibilityHint(guide?.tooltipVisible == true ? FairyLines.addTooltip : "")
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                            addButtonFrame = $0
                        }
                        .offset(x: -Self.headerIconNudge)
                } trailing: {
                    Button { dismiss() } label: { IconPairLabel(.close) }
                        .buttonStyle(PressDimStyle())
                        .accessibilityLabel("닫기")
                        .offset(x: Self.headerIconNudge)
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
                            // 실온 · 양념: 칸 영역 전체(바깥 여백 포함)에 벽지, 스크롤과 같이 움직여요 (명세 4-4-1, Figma `Wallpaper`).
                            .background { if pageSpace.usesPlankShelves { SpaceWallpaper() } }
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

    /// 머리 + · × 아이콘을 알약 바깥쪽으로 옮기는 거리. Figma 시트 머리는 아이콘 가운데가 알약 끝에서 14
    /// (+ x 323 · × x 368, 알약 309~382)인데, `IconPair` 칸(36)은 가운데가 18이라 4씩 바깥으로 (2026-12-08 사용자 결정).
    static let headerIconNudge: CGFloat = DSSpacing.s1

    // MARK: 요정 카드 · 툴팁

    /// 툴팁 위 끝과 + 버튼(누르는 틀) 아래 끝 사이. 누르는 틀이 보이는 알약보다 커서, Figma 툴팁 위 끝(시트 위에서 76,
    /// 보이는 알약 아래 끝에서 약 5)에 맞추려고 4 올려요.
    static let tooltipGap: CGFloat = -DSSpacing.s1

    /// 탭 바가 없는 화면의 안내 카드 아래 끝 ~ 화면 아래 끝.
    static let cardBottomInset: CGFloat = DSSpacing.s5

    /// 요정 카드 — 탭 바가 없는 화면이라 아래 끝을 화면 아래에서 20에 둬요 (`kitchen-main.md` 3-4, 2026-12-08 사용자 결정).
    /// 시트 목록에서만, 정보 바 · 토스트가 떠 있지 않을 때만 보여요 (같은 자리라 겹쳐요).
    /// 첫 방문 5 · 8번에서만 나와요 — 첫 방문이 끝난 뒤 빈 공간엔 빈 칸 뱃지만 (2026-12-11, 4-13).
    @ViewBuilder
    private var fairyCard: some View {
        if let guide, path.isEmpty, selectedItem == nil, toast == nil, guide.showsCard {
            FairyGuideCard(speech: guide.speech, onTap: { guide.cardTapped() })
                .accessibilityFocused($cardFocused)
                .padding(.horizontal, DSSpacing.s5)
                .padding(.bottom, Self.cardBottomInset)
                .ignoresSafeArea(.container, edges: .bottom)
                // 5 → 6번: 카드 페이드 아웃 0.25 (동작 줄이기도 같음, 사용자 결정).
                .transition(.opacity.animation(.easeInOut(duration: SheetGuide.cardFadeOut)))
        }
    }

    /// + 버튼 아래 툴팁 (DS `Tooltip`, 꼬리 위 · 오른쪽). 꼬리 끝이 + 버튼 가운데예요.
    @ViewBuilder
    private var addTooltip: some View {
        if let guide, guide.tooltipVisible, path.isEmpty, addButtonFrame != .zero {
            // + 버튼은 NavigationStack 안이라 이름 붙인 좌표를 못 써요. 둘 다 화면 좌표로 재서 빼요.
            GeometryReader { geo in
                let origin = geo.frame(in: .global).origin
                Tooltip(FairyLines.addTooltip, icon: Image("fairy_icon"), arrowEdge: .top, arrowPosition: .trailing)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { tooltipSize = $0 }
                    .offset(x: addButtonFrame.midX - origin.x
                                - Tooltip.arrowTipX(position: .trailing, bubbleWidth: tooltipSize.width),
                            y: addButtonFrame.maxY - origin.y + Self.tooltipGap)
                    .opacity(tooltipSize == .zero ? 0 : 1)
            }
            .allowsHitTesting(false)
                // VoiceOver는 툴팁이 뜰 때 한 번 읽고, + 버튼 힌트로도 읽어요.
                .accessibilityHidden(true)
                // 5 → 6번: 카드가 사라진 뒤 툴팁 페이드 인 0.2. 사라질 때는 바로 (누른 동작을 가리지 않게).
                .transition(.asymmetric(
                    insertion: .opacity.animation(.easeInOut(duration: SheetGuide.tooltipFadeIn).delay(SheetGuide.cardFadeOut)),
                    removal: .opacity))
        }
    }

    /// VoiceOver: 첫 방문 시트가 열리면 카드 문장에 초점을 줘 한 번 읽어요 (명세 10-3 표). 툴팁은 뜰 때 따로 읽어요.
    private func announceFirstVisitGuide() {
        guard let guide, guide.mode == .firstVisit, UIAccessibility.isVoiceOverRunning else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.6))
            cardFocused = true
        }
    }

    /// VoiceOver: 6번 툴팁이 뜨면 그 문구를 한 번 읽어요 (읽던 카드 문장은 끊지 않아요).
    private func announceTooltip() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        var tooltip = AttributedString(FairyLines.addTooltip)
        tooltip.accessibilitySpeechAnnouncementPriority = .default
        AccessibilityNotification.Announcement(tooltip).post()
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
                        ForEach(row, id: \.self) { key in card(key, in: space, isHalfWidth: row.count > 1) }
                    }
                    .frame(height: rowHeight)
                }
            }
        }
    }

    private func card(_ compartmentKey: String, in space: SpaceKey, isHalfWidth: Bool = false) -> some View {
        let inCompartment = items.filter { $0.spaceKey == space.rawValue && $0.compartmentKey == compartmentKey }
        let limit = CompartmentArrangement.visibleLimit(space: space, compartment: compartmentKey)
        let visible = Array(inCompartment.prefix(limit))
        return CompartmentCard(title: compartmentName(compartmentKey, in: space), count: inCompartment.count,
                               // 실온 · 양념 = 판, 냉동 = 하늘색 + 무늬(반 폭 / 전체 폭 에셋, Figma 648:4481 · 648:4662), 냉장 = 기본 카드
                               style: space.usesPlankShelves ? .plank
                                   : space == .freezer
                                       ? .texturedCard(fill: DSColor.Primitive.cyan100,
                                                       texture: Image(isHalfWidth ? "space_freezer_card_texture_half"
                                                                                  : "space_freezer_card_texture_wide"))
                                       : .card,
                               onBadgeTap: { selectedID = nil; path.append(.compartment(compartmentKey)) }) {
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

    private var isAdding: Bool {
        if case .add = path.last { return true }
        return false
    }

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
                        Toast(message: toast.message, icon: toast.icon,
                              actionTitle: "실행취소") { undo(toast) }
                    } else {
                        Toast(message: toast.message, icon: toast.icon)
                    }
                }
                .padding(.horizontal, DSSpacing.s5 - FloatingSheetMotion.sideInset) // 토스트는 화면 좌우 20 그대로
                .transition(.move(edge: .bottom).combined(with: .opacity))
                // 내려가는 정보 바보다 위에 둬서, 휴지통 바로 뒤 같은 자리를 눌러도 실행취소가 받아요 (QA B1).
                .zIndex(1)
            }
            if let item = selectedItem {
                infoBar(for: item)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, FloatingSheetMotion.sideInset) // 정보 바는 떠 있는 시트들과 같은 12 (결정 2026-12-28)
        // 아래 안전 영역(34pt) 대신 직접 띄워요: 토스트만 있으면 Figma "삭제 토스트"처럼 아래에서 40
        // (2026-12-09 사용자 결정 — 삭제 · 실행취소 · 다른 공간 · 이미 추가 · 장보기 토스트 모두 이 한 자리).
        // 정보 바가 있으면 정보 바가 아래에서 20, 토스트는 그 위 8.
        .padding(.bottom, Self.bottomInset(hasToast: toast != nil, hasInfoBar: selectedItem != nil))
        .ignoresSafeArea(.container, edges: .bottom)
        .animation(.snappy(duration: 0.25), value: selectedID)
        .animation(.snappy(duration: 0.25), value: toast)
    }

    /// 아래 띄움 (토스트 · 정보 바 묶음 아래 끝 ~ 화면 아래 끝). 토스트만 40 (Figma "삭제 토스트"),
    /// 정보 바가 있으면 20 (Figma `Floating Sheet`).
    static let toastBottomInset: CGFloat = Toast.bottomInset(tabBarHeight: nil) // 앱 공통 규칙: 탭 바 없음 → 아래에서 40
    static let infoBarBottomInset: CGFloat = FloatingSheetMotion.bottomInset
    static func bottomInset(hasToast: Bool, hasInfoBar: Bool) -> CGFloat {
        hasToast && !hasInfoBar ? toastBottomInset : infoBarBottomInset
    }

    /// 정보 바 버튼이 눌렸을 때 아직 그 재료가 선택돼 있는지 (QA B1, 2026-12-11).
    /// 휴지통 · 닫기 뒤 내려가는 정보 바는 지난 재료를 들고 있어서, 그 버튼은 아무 일도 하지 않아야 해요.
    static func isInfoBarActive(for itemID: UUID, selectedID: UUID?) -> Bool {
        selectedID == itemID
    }

    private func infoBar(for item: OwnedItem) -> some View {
        let quantity: Binding<Int>? = (item.space?.tracksAmount ?? false)
            ? Binding(
                get: { item.amountPercent ?? Amount.defaultPercent },
                set: { try? inventory.setAmount(percent: $0, for: item) }
            )
            : nil
        return InfoBar(
            title: item.displayName,
            subtitle: compartmentName(item.compartmentKey, in: space), // (임시) 칸 이름 A
            quantity: quantity,
            onDelete: {
                guard Self.isInfoBarActive(for: item.id, selectedID: selectedID) else { return }
                remove(item)
            },
            onClose: { selectedID = nil },
            onUsedUp: {
                guard Self.isInfoBarActive(for: item.id, selectedID: selectedID) else { return }
                usedUpItemID = item.id
            }
        ) {
            // (임시) 칸 옮기기 A: 시스템 메뉴, 같은 공간 칸만, 지금 칸 체크
            Menu {
                ForEach(spaceCompartments) { compartment in
                    Button {
                        try? inventory.move(item, to: compartment.key)
                    } label: {
                        if compartment.key == item.compartmentKey {
                            // Figma `Icon/stroke/check` (시스템 메뉴가 메뉴 글자색으로 칠해요)
                            Label { Text(compartment.displayName) } icon: { DSIcon.check.image }
                        } else {
                            Text(compartment.displayName)
                        }
                    }
                }
            } label: {
                IconPairLabel(.move)
            }
            .accessibilityLabel("칸 옮기기")
        }
    }

    private func remove(_ item: OwnedItem) {
        guard let removed = try? inventory.remove(item) else { return }
        selectedID = nil
        toast = .deleted(removed)
    }

    /// "다른 공간에 넣었어요" (4초, 글자만). 같은 토스트 자리라 앞 토스트를 바로 바꿔 끼우고, 앞이 삭제였으면 그 삭제는 확정이에요 (4-11).
    /// 8번 카드가 떠 있으면 카드가 사라질 때까지 기다려요.
    private func showElsewhereToast() {
        guard let message = elsewhereToast.take(holding: guide?.holdsToasts ?? false) else { return }
        toast = SheetToast(message: message)
        Toast.announce(message)
    }

    private func undo(_ current: SheetToast) {
        if let removed = current.removed { try? inventory.restore(removed) }
        toast = nil
    }

    // MARK: 다 썼어요 확인 창 (Figma `743:55582`, 결정 2026-12-04)

    /// 문구는 재료와 상관없어서, 사라지는 페이드 동안 재료가 이미 지워졌어도 창이 그대로 보여요.
    private func usedUpDialog(_ id: UUID) -> some View {
        Dialog(
            message: "재료를 다 쓰셨군요!\n이 재료를 장보기 목록에 추가할까요?",
            primaryTitle: "장보기 목록에 추가하고 삭제",
            primaryIcon: .arrowCurl,
            secondaryTitle: "재료만 삭제할게요",
            onPrimary: {
                usedUpItemID = nil
                guard let item = items.first(where: { $0.id == id }),
                      (try? inventory.moveToShoppingList(item)) != nil else { return }
                selectedID = nil
                // (임시) `보러가기`는 장보기 화면이 생기면, 실행취소는 없음
                toast = SheetToast(message: "장보기 목록에 추가했어요.", glyph: .asset(SheetToast.shoppingIconAsset))
            },
            onSecondary: {
                usedUpItemID = nil
                guard let item = items.first(where: { $0.id == id }) else { return }
                remove(item) // 휴지통과 같은 삭제 토스트 + 실행취소
            }
        )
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
