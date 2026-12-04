import SwiftUI
import SwiftData
import CoreData
import DesignSystem

/// (임시) 첫 화면. 주방 그림(`599:20030`)은 1차 범위 밖이라 공간 4개 버튼으로 대신해요.
/// 버튼을 누르면 공간 시트가 그 공간 탭으로 열려요.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \KitchenSpace.sortIndex) private var spaces: [KitchenSpace]
    @State private var openSpace: SpaceKey?
    @State private var appliedLaunchOptions = false

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s5) {
            Text("냉장고")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(DSColor.Text.primary)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: DSSpacing.s2),
                                GridItem(.flexible(), spacing: DSSpacing.s2)],
                      spacing: DSSpacing.s2) {
                ForEach(SpaceKey.allCases) { space in
                    Button { openSpace = space } label: {
                        VStack(spacing: DSSpacing.s2) {
                            Image(systemName: space.iconSystemName)
                                .font(.system(size: 28))
                                .foregroundStyle(DSColor.Icon.primary)
                            Text(name(of: space))
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(DSColor.Text.primary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .background(RoundedRectangle(cornerRadius: DSRadius.s5).fill(DSColor.Background.card))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressDimStyle())
                    .accessibilityLabel(name(of: space))
                }
            }
            Spacer()
        }
        .padding(DSSpacing.s5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DSColor.Background.default)
        .sheet(item: $openSpace) { space in
            SpaceSheetView(initialSpace: space, initialSelectionKey: launchSelectionKey,
                           showUsedUpDialog: launchShowsUsedUpDialog,
                           openAddIngredient: launchOpensAdd, browseSpace: launchBrowseSpace)
                .presentationDetents([.large])
                .presentationCornerRadius(DSRadius.s8)
                .presentationDragIndicator(.hidden)
        }
        .onAppear(perform: applyLaunchOptions)
        .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
            .receive(on: RunLoop.main)) { _ in
            // 동기화로 같은 재료 · 칸이 두 벌 생기면 하나만 남겨요.
            try? KitchenSeeder.removeDuplicates(in: context)
        }
    }

    private func name(of space: SpaceKey) -> String {
        spaces.first { $0.key == space.rawValue }?.displayName ?? space.defaultName
    }

    private var launchSelectionKey: String? {
        #if DEBUG
        DebugLaunchOptions.selectItemKey
        #else
        nil
        #endif
    }

    private var launchShowsUsedUpDialog: Bool {
        #if DEBUG
        DebugLaunchOptions.arguments.contains("-showUsedUpDialog")
        #else
        false
        #endif
    }

    private var launchOpensAdd: Bool {
        #if DEBUG
        DebugLaunchOptions.opensAddIngredient
        #else
        false
        #endif
    }

    private var launchBrowseSpace: SpaceKey? {
        #if DEBUG
        DebugLaunchOptions.browseSpace
        #else
        nil
        #endif
    }

    private func applyLaunchOptions() {
        guard !appliedLaunchOptions else { return }
        appliedLaunchOptions = true
        #if DEBUG
        if let space = DebugLaunchOptions.openSpace { openSpace = space }
        #endif
    }
}

#Preview {
    RootView().modelContainer(Persistence.memoryContainer())
}
