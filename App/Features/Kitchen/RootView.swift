import SwiftUI
import SwiftData
import CoreData
import DesignSystem

/// 앱 첫 화면 — 아래 탭 바(부엌 · 식단표 · 장보기)가 있는 앱 틀.
/// 부엌 탭은 주방 메인(`599:20030`), 식단표 · 장보기는 1차엔 "곧 만들어요" 자리 화면 (임시).
/// 그림을 누르면 공간 시트가 그 공간 탭으로 크게 열리고, 시트가 탭 바를 덮어요.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var tab: AppTab = .kitchen
    @State private var openSpace: SpaceKey?
    @State private var appliedLaunchOptions = false

    var body: some View {
        ZStack(alignment: .bottom) {
            switch tab {
            case .kitchen:
                KitchenMainView(showHitAreas: showsHitAreas, onSelect: open)
            case .mealPlan:
                ComingSoonView(icon: "tab_mealplan_off")
            case .shopping:
                ComingSoonView(icon: "tab_shopping_off")
            }

            TabBar(items: AppTab.allCases.map {
                TabBarItem(id: $0, title: $0.title, onImage: Image($0.onIcon), offImage: Image($0.offIcon))
            }, selection: $tab)
            .padding(.top, DSSpacing.s4)
            // Figma: 알약 아래 끝이 화면 아래 끝에서 25pt 위 (4단위로 24)
            .padding(.bottom, DSSpacing.s6)
            .ignoresSafeArea(edges: .bottom)
        }
        .background(DSColor.Primitive.orange100)
        .sheet(item: $openSpace) { space in
            SpaceSheetView(initialSpace: space, initialSelectionKey: launchSelectionKey,
                           showUsedUpDialog: launchShowsUsedUpDialog,
                           openAddIngredient: launchOpensAdd, browseSpace: launchBrowseSpace,
                           openCompartment: launchCompartment)
                .appTextSizeLimit()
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

    private func open(_ destination: KitchenDestination) {
        switch destination {
        case .space(let space): openSpace = space
        case .shopping: tab = .shopping
        }
    }

    private var showsHitAreas: Bool {
        #if DEBUG
        DebugLaunchOptions.showsKitchenHitAreas
        #else
        false
        #endif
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

    private var launchCompartment: String? {
        #if DEBUG
        DebugLaunchOptions.openCompartment
        #else
        nil
        #endif
    }

    private func applyLaunchOptions() {
        guard !appliedLaunchOptions else { return }
        appliedLaunchOptions = true
        #if DEBUG
        if let space = DebugLaunchOptions.openSpace { openSpace = space }
        if let launchTab = DebugLaunchOptions.openTab { tab = launchTab }
        #endif
    }
}

/// 앱 아래 탭 (Figma `Tab Bar` `814:1131`).
enum AppTab: String, CaseIterable, Hashable {
    case kitchen, mealPlan, shopping

    var title: String {
        switch self {
        case .kitchen: "부엌"
        case .mealPlan: "식단표"
        case .shopping: "장보기"
        }
    }

    private var iconBase: String {
        switch self {
        case .kitchen: "tab_kitchen"
        case .mealPlan: "tab_mealplan"
        case .shopping: "tab_shopping"
        }
    }

    var onIcon: String { iconBase + "_on" }
    var offIcon: String { iconBase + "_off" }
}

#Preview {
    RootView().modelContainer(Persistence.memoryContainer())
}
