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
    /// 요정 멘트 · 첫 방문 안내 (기능 명세 10-2 · 10-3).
    @State private var guide = KitchenGuide.makeForLaunch()
    /// 백그라운드에 갔었는지. 잠깐 비활성(제어 센터 등)은 새로 들어온 게 아니에요.
    @State private var wasInBackground = false
    /// 탭 바 유리 배경 위 끝의 화면 y (안내 카드를 탭 바 위 20pt에 띄우려고 부엌 화면에 넘겨요).
    @State private var tabBarMinY: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .bottom) {
            switch tab {
            case .kitchen:
                KitchenMainView(showHitAreas: showsHitAreas, speech: guide.speech, firstVisit: guide.overlay,
                                isNight: isNight, tabBarMinY: tabBarMinY,
                                onCardTap: { guide.cardTapped() }, onSelect: open)
            case .mealPlan:
                ComingSoonView(icon: "tab_mealplan_off")
            case .shopping:
                ComingSoonView(icon: "tab_shopping_off")
            }

            TabBar(items: AppTab.allCases.map {
                TabBarItem(id: $0, title: $0.title, onImage: Image($0.onIcon), offImage: Image($0.offIcon))
            }, selection: $tab, style: isNight ? .night : .standard)
            // 유리 배경은 알약보다 사방 4pt 커요 (`TabBar`).
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY - DSSpacing.s1 } action: { tabBarMinY = $0 }
            .padding(.top, DSSpacing.s4)
            // Figma: 알약 아래 끝이 화면 아래 끝에서 25pt 위 (4단위로 24)
            .padding(.bottom, DSSpacing.s6)
            .ignoresSafeArea(edges: .bottom)
        }
        .background(KitchenMainView.background(isNight: isNight))
        // 밤엔 상태 바 글자를 희게 하려고 이 화면만 다크로 둬요 (색은 모두 고정 토큰이라 모습은 같아요).
        // 시트가 열려 있으면 라이트 (결정 2026-12-07, 앱 설정 `UIUserInterfaceStyle: Light`는 그대로).
        .preferredColorScheme(isNight && openSpace == nil ? .dark : nil)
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
        .onAppear {
            guide.onOpenSpace = { openSpace = $0 }
            applyLaunchOptions()
        }
        .onChange(of: tab) { old, new in
            if new == .kitchen, old != .kitchen { enterKitchen(.returnFromOtherTab) }
            if old == .kitchen, new != .kitchen { guide.leave() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                wasInBackground = true
                guide.leave()
            case .active:
                guard wasInBackground else { return }
                wasInBackground = false
                if tab == .kitchen { enterKitchen(.returnFromBackground) }
            default: break
            }
        }
        .onChange(of: openSpace) { old, new in
            if new != nil { guide.spaceSheetOpened() }
            if old != nil, new == nil { enterKitchen(.sheetClosed) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
            .receive(on: RunLoop.main)) { _ in
            // 동기화로 같은 재료 · 칸이 두 벌 생기면 하나만 남겨요.
            try? KitchenSeeder.removeDuplicates(in: context)
        }
    }

    private func open(_ destination: KitchenDestination, tap: KitchenTap?) {
        // 첫 방문 중이면 반짝임 · 말풍선 뒤에 열어요. 동작 줄이기 · VoiceOver(누른 자리 없음)면 바로.
        let instant = reduceMotion || tap == nil || UIAccessibility.isVoiceOverRunning
        if guide.tap(destination, at: tap, instant: instant) { return }
        switch destination {
        case .space(let space): openSpace = space
        case .shopping: tab = .shopping
        case .light: toggleLight()
        }
    }

    /// 밤은 부엌 탭에서만이에요. 다른 탭으로 가면 그 사이 낮으로 보여요 (돌아오면 새로 들어온 것이라 낮).
    private var isNight: Bool { guide.isNight && tab == .kitchen }

    private func toggleLight() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: KitchenMotionUIView.nightFade)) {
            guide.toggleLight(animated: !reduceMotion)
        }
        AccessibilityNotification.Announcement(guide.isNight ? "불을 껐어요" : "불을 켰어요").post()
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
        if tab == .kitchen { enterKitchen(.appLaunch) }
        #if DEBUG
        if let space = DebugLaunchOptions.firstVisitBubble { guide.debugHoldOpening(space) }
        if DebugLaunchOptions.arguments.contains("-startNight") { guide.toggleLight(animated: !reduceMotion) }
        if let line = DebugLaunchOptions.fairyLine { guide.speech.say(line, animated: false, hop: false) }
        #endif
    }

    private func enterKitchen(_ entry: KitchenEntry) {
        guide.enter(entry, animated: !reduceMotion)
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
