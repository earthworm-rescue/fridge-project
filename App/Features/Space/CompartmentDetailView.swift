import SwiftUI
import SwiftData
import DesignSystem

/// 칸 상세에 보일 재료와 양 태그 (테스트할 수 있게 화면과 나눠 둬요).
enum CompartmentDetail {
    /// 그 공간 · 그 칸의 재료 전부, 최근 담은 순 (선반 장면과 같은 순서 — 장면은 일부만, 상세는 전부).
    static func items(_ items: [OwnedItem], space: SpaceKey, compartment: String) -> [OwnedItem] {
        items
            .filter { $0.spaceKey == space.rawValue && $0.compartmentKey == compartment }
            .sorted { $0.addedAt > $1.addedAt }
    }

    /// 양 태그 단계. 양념(양 없는 공간)은 nil → 태그 없음 (Figma `Ingredient Item` `Show status` 끔).
    /// 값은 `amountPercent`, 아직 옮기지 않은 옛 기록이면 옮길 값(20 / 50 / 85)으로 계산해요.
    static func statusLevel(for item: OwnedItem) -> QuantityLevel? {
        guard item.space?.tracksAmount ?? false else { return nil }
        let percent = item.amountPercent ?? item.amountLevel?.migratedPercent ?? Amount.defaultPercent
        return QuantityLevel(percent: percent)
    }
}

/// 칸 상세 (Figma `675:26224` · 재료 선택 + 정보 바 `752:66999`). 내 재료 보기 시트의 칸 뱃지를 누르면
/// 같은 시트 안으로 넘어와요 (`NavigationStack` push, 재료 추가와 같은 방식).
/// 머리: 뒤로 · 칸 이름 · `+`(그 공간 재료 추가). 아래 5열 격자에 그 칸 재료 전부, 재료마다 양 태그.
/// 재료를 누르면 시트와 같은 정보 바가 떠요 — 정보 바 · 토스트 · 확인 창은 `SpaceSheetView`가 그려요.
struct CompartmentDetailView: View {
    let space: SpaceKey
    let compartmentKey: String
    let title: String
    @Binding var selectedID: UUID?
    let onBack: () -> Void
    let onAdd: () -> Void

    @Query(sort: \OwnedItem.addedAt, order: .reverse) private var queriedItems: [OwnedItem]
    #if DEBUG
    @Environment(\.debugReplayItemFilter) private var replayFilter
    #endif
    /// 보이는 재료. Debug 첫 방문 다시 보기 중이면 그 전 재료는 빼요 (`DebugReplayItemFilter`).
    private var allItems: [OwnedItem] {
        #if DEBUG
        replayFilter?.visible(queriedItems) ?? queriedItems
        #else
        queriedItems
        #endif
    }

    /// Figma `Ingredient Grid`: 5열, 가로 · 세로 간격 4, 좌우 여백 20 · 위아래 2.
    static let columnCount = 5

    var body: some View {
        let items = CompartmentDetail.items(allItems, space: space, compartment: compartmentKey)
        VStack(spacing: 0) {
            header
            if items.isEmpty {
                emptyState
            } else {
                ScrollView {
                    grid(items)
                        .padding(.horizontal, DSSpacing.s5)
                        .padding(.vertical, DSSpacing.s0_5)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .contentShape(Rectangle())
                .onTapGesture { selectedID = nil } // 빈 곳을 누르면 정보 바를 닫아요 (시트와 같음)
            }
        }
        .background(DSColor.Background.default)
        .toolbar(.hidden, for: .navigationBar)
        // 내비 바를 숨겨도 왼쪽 끝 쓸어 뒤로 가기가 되게 (보통 push와 같게)
        .background(InteractivePopEnabler().frame(width: 0, height: 0))
    }

    /// 한 줄 안 아이템은 같은 높이로 늘리고, 태그는 아이템 아래에 붙여요 — 이름이 두 줄인 재료가 있어도
    /// 그 줄 태그가 한 줄로 맞아요 (디자인 QA 1-7). 이름이 모두 한 줄이면 Figma 133pt 그대로.
    private func grid(_ items: [OwnedItem]) -> some View {
        let rows = stride(from: 0, to: items.count, by: Self.columnCount).map {
            Array(items[$0..<min($0 + Self.columnCount, items.count)])
        }
        return Grid(alignment: .top, horizontalSpacing: DSSpacing.s1, verticalSpacing: DSSpacing.s1) {
            ForEach(rows, id: \.first?.id) { row in
                GridRow {
                    ForEach(0..<Self.columnCount, id: \.self) { column in
                        if column < row.count {
                            cell(row[column])
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        } else {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        }
                    }
                }
            }
        }
    }

    private func cell(_ item: OwnedItem) -> some View {
        IngredientItem(name: item.displayName, status: CompartmentDetail.statusLevel(for: item),
                       isSelected: item.id == selectedID) {
            withAnimation(.snappy(duration: 0.2)) { selectedID = item.id }
        } illustration: {
            // 앱에 없는 재료는 Etc 그림 — 다른 재료처럼 긴 변 52 → 52×26 (결정 2026-12-22).
            IngredientIllustration(
                name: item.displayName,
                assetName: item.ingredient == nil ? IngredientCatalog.Unknown.assetName : item.ingredientKey,
                cell: ShelfCellSize(width: item.ingredient?.cellWidth ?? IngredientCatalog.Unknown.cellWidth,
                                    height: item.ingredient?.cellHeight ?? IngredientCatalog.Unknown.cellHeight),
                fitSide: IngredientItem<EmptyView>.illustrationSide)
        }
    }

    /// 빈 칸 (Figma 없음, 디자인 QA 의견): 가운데 안내 한 줄 + `재료 추가`(머리 `+`와 같은 동작).
    /// 문구 "아직 재료가 없어요"는 임시 — 기획 확인 (`docs/decisions.md` 미정).
    private var emptyState: some View {
        VStack(spacing: DSSpacing.s4) {
            Text("아직 재료가 없어요")
                .dsFont(DSFont.body)
                .foregroundStyle(DSColor.Text.tertiary)
            Button(action: onAdd) {
                Label { Text("재료 추가") } icon: { DSIcon.plus.view(side: DSSize.s5) }
            }
            .buttonStyle(TextButtonStyle(.tinted))
            .fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        VStack(spacing: 0) {
            SheetHandle()
            // Figma `Sheet Header`: 버튼 28 · 아이콘 20, 좌우 여백 20, 버튼–제목 8.
            // `IconButton`은 터치 44pt 틀 안에 원을 그려서, 틀 안쪽 여백만큼 덜어 둬요:
            // 바깥 12 + 틀 안쪽 8 = 20, 간격 0 + 틀 안쪽 8 = 8.
            // (`IconButton` 원 28pt → 44pt 틀 안쪽 8. `ds-audit-fixes`를 합쳐 Figma대로 20 · 8이에요.)
            HStack(spacing: 0) {
                IconButton(.back, label: "뒤로", action: onBack)
                // 제목만 쉼표 뒤 붙여써요(`유제품,계란`). VoiceOver는 다른 곳처럼 `유제품, 계란` (결정 2026-12-15).
                Text(CompartmentName.compact(title))
                    .dsFont(DSFont.title)
                    .foregroundStyle(DSColor.Text.primary)
                    .lineLimit(1)
                    .accessibilityLabel(title)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                IconButton(.plus, label: "재료 추가", action: onAdd)
            }
            .padding(.horizontal, DSSpacing.s3)
            .frame(minHeight: DSSize.s12)
            .accessibilityElement(children: .contain)
        }
    }
}
