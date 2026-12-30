import SwiftUI
import SwiftData
import CoreData
import DesignSystem

/// 앱 첫 화면 — 아래 탭 바(부엌 · 식단표 · 장보기)가 있는 앱 틀.
/// 부엌 탭은 주방 메인(`599:20030`), 식단표는 공책 화면(`MealPlanTab`), 장보기는 1차엔 "곧 만들어요" 자리 화면 (임시).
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
    /// 탭 화면이 탭 바를 숨겨 달라고 했는지 (`AppTabBarHiddenKey`, 식단표 선택한 메뉴 보기).
    @State private var tabBarHidden = false
    /// 꾹 누르면 뜨는 메뉴 (`LiftedMenu.swift`) — 탭 바 · 토스트까지 흐리게 덮어요.
    @State private var liftedMenus = LiftedMenuPresenter()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // 첫 방문 4번 장면(다가가기 → 클로즈업 · 문 열림)의 시계. 장면이 없으면 멈춰 있고 평소 모습(`Frame.rest`)이에요.
        TimelineView(.animation(paused: guide.doorSceneStart == nil || launchDoorElapsed != nil)) { timeline in
            let scene = FirstVisitDoorTimeline.frame(at: doorSceneElapsed(at: timeline.date), reduceMotion: reduceMotion)
            ZStack(alignment: .bottom) {
                Group {
                    switch tab {
                    case .kitchen:
                        KitchenMainView(showHitAreas: showsHitAreas, speech: guide.speech,
                                        firstVisit: firstVisitOverlay(sparkleOpacity: scene.chromeOpacity),
                                        isNight: isNight, tabBarMinY: tabBarMinY,
                                        onCardTap: { guide.cardTapped() },
                                        pushIn: scene.pushIn, chromeOpacity: scene.chromeOpacity,
                                        nightBlend: scene.nightBlend(isNight: isNight),
                                        noise: noise(chromeOpacity: scene.chromeOpacity), onSelect: open)
                        #if DEBUG
                        .environment(\.debugReplayFirstVisit, {
                            openSpace = nil
                            let ids = ((try? context.fetch(FetchDescriptor<OwnedItem>())) ?? []).map(\.id)
                            guide.debugReplayFirstVisit(hiding: ids, animated: !reduceMotion)
                        })
                        #endif
                    case .mealPlan:
                        MealPlanTab()
                            .onPreferenceChange(AppTabBarHiddenKey.self) { tabBarHidden = $0 }
                    case .shopping:
                        ShoppingTab()
                    }
                }
                .tabSlide(index: AppTab.allCases.firstIndex(of: tab) ?? 0)

                // 키보드가 올라와도 탭 바는 화면 아래에 그대로 둬요 (키보드 뒤에 가려져요) — 식단표 입력 때 요일 고르기 띠를
                // 가리지 않게 (2026-12-11 사용자 실기기 결정). 화면 내용은 키보드를 피하고, 탭 바 층만 키보드를 무시해요.
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    TabBar(items: AppTab.allCases.map {
                        TabBarItem(id: $0, title: $0.title, onImage: Image($0.onIcon), offImage: Image($0.offIcon))
                    }, selection: tabSelection, style: isNight ? .night : .standard)
                    // 유리 배경은 알약보다 사방 4pt 커요 (`TabBar`).
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY - DSSpacing.s1 } action: { tabBarMinY = $0 }
                    .padding(.top, DSSpacing.s4)
                    // Figma: 알약 아래 끝이 화면 아래 끝에서 25pt 위 (4단위로 24)
                    .padding(.bottom, DSSpacing.s6)
                    // 4번 다가가기 동안 사라져요 (Figma 4번엔 없음).
                    .opacity(scene.chromeOpacity)
                    .opacity(tab == .mealPlan && tabBarHidden ? 0 : 1)
                    // 다시 나올 땐 식단표의 연필 · 지우개 · 귀퉁이 종이와 함께 스르르 (숨을 땐 바로).
                    .animation(tab == .mealPlan && tabBarHidden ? nil : MealToolsGate.fade, value: tab == .mealPlan && tabBarHidden)
                    .accessibilityHidden(liftedMenus.isActive || (tab == .mealPlan && tabBarHidden))
                    // 첫 방문 3 · 4번(냉장고를 누르고 시트를 기다림)엔 탭이 바뀌지 않아요. 탭 바 자리를 누르면 두 번째 누르기로 쳐서
                    // 바로 냉장 시트를 열어요 (명세 10-3). 4번엔 장면이 탭 바까지 덮어 같은 일을 해요.
                    .allowsHitTesting(!guide.isOpeningFridge && !(tab == .mealPlan && tabBarHidden))
                    .overlay {
                        if guide.isOpeningFridge {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { _ = guide.tabBarTapped() }
                                .accessibilityHidden(true)
                        }
                    }
                }
                // 화면을 꽉 채우는 이 층에서 아래 안전 영역(홈 막대 · 키보드)을 통째로 무시해요. 크기가 정해진 안쪽 `TabBar`에 붙이면
                // iOS 26에서 안 먹어 탭 바가 34 높았어요 (2026-12-28 사용자 폰, 27에서는 멀쩡).
                .pinnedToScreenBottom(ignoring: .all)

                // 4번 클로즈업 — 다가가기가 끝난 순간에만 뷰 트리에 들어와요 (냉장고를 누르기 전엔 한 순간도 없음).
                // 페이드 · 암시적 움직임 없이 한 프레임에 바꿔 끼워요. 탭 바 · 카드까지 덮고, 누르면 남은 움직임을 건너뛰고 바로 시트.
                if scene.showsCloseup {
                    FirstVisitDoorScene(frame: scene) {
                        _ = guide.tap(nil, instant: false)
                    }
                    .transition(.identity)
                    .transaction { $0.animation = nil }
                }
            }
            // 탭 화면이 올린 토스트(식단표)는 탭 바 위 층에 (`HostedToast`).
            // 자리는 앱 공통 규칙: 탭 바가 보이면 탭 바 영역(알약 위 12) 위 8, 숨겼으면(선택한 메뉴 보기) 아래에서 40 (사용자 결정 2026-12-12).
            .hostedToastLayer(tabBarTop: tabBarMinY, tabBarHidden: tab == .mealPlan && tabBarHidden)
            // 떼는 요일 종이 (식단표 플래너): 탭 바 · 토스트까지 어둡게 덮어요.
            .mealPeelLayer()
            .liftedMenuLayer(liftedMenus)
            // 밤엔 상태 바 글자를 희게 하려고 이 화면만 다크로 둬요 (색은 모두 고정 토큰이라 모습은 같아요).
            // 시트가 열려 있으면 라이트 (결정 2026-12-07, 앱 설정 `UIUserInterfaceStyle: Light`는 그대로).
            // 첫 방문 밤 다가가기에선 밝아지는 가운데(0.3초)에 낮 글자색으로 (2026-12-09 사용자 결정).
            .preferredColorScheme(scene.darkStatusBar(isNight: isNight) && openSpace == nil ? .dark : nil)
        }
        // 새 탭이 밀려 들어오는 동안 드러나는 가장자리가 그 화면의 바탕색이게 해요 (`TabSlide`).
        .background(tab == .kitchen ? KitchenMainView.background(isNight: isNight) : DSColor.Background.default)
        .sheet(item: $openSpace) { space in
            SpaceSheetView(initialSpace: space, guide: guide.sheet, initialSelectionKey: launchSelectionKey,
                           showUsedUpDialog: launchShowsUsedUpDialog,
                           openAddIngredient: launchOpensAdd, browseSpace: launchBrowseSpace,
                           openCompartment: launchCompartment)
            #if DEBUG
                .environment(\.debugReplayItemFilter, guide.debugReplayFilter)
            #endif
                .appTextSizeLimit()
                // 시트가 올라오기 시작했어요 → 다 덮은 뒤 4번 장면을 거둬요 (시트를 그리느라 늦게 올라와도 그 전엔 안 거둬요).
                .onAppear { guide.spaceSheetAppeared() }
                .presentationDetents([.large])
                .presentationCornerRadius(DSRadius.s8)
                // 시트 뒤 어둡게: iOS 기본(약 20%) 대신 `bg/dim-sheet` 50% (2026-12-11 사용자 결정).
                .dsSheetDim()
                .presentationDragIndicator(.hidden)
        }
        .onAppear {
            guide.onOpenSpace = { openSpace = $0 }
            // 재료가 이미 있으면 (iCloud로 받은 새 기기 · 다시 설치) 첫 방문을 끝난 것으로 (명세 10-3).
            if hasAnyItem { guide.itemsExistAtLaunch() }
            applyLaunchOptions()
        }
        .onChange(of: tab) { old, new in
            // 탭 바를 숨긴 화면이 사라졌으면 다시 보여요.
            tabBarHidden = false
            if new == .kitchen, old != .kitchen { enterKitchen(.returnFromOtherTab) }
            if old == .kitchen, new != .kitchen { guide.leave() }
        }
        // 진짜로 떠남(홈 · 다른 앱). 이 UIKit 알림은 `sceneDidEnterBackground` 안에서 바로 오고, iOS는 그 뒤에 앱 전환기
        // 사진을 찍어요. `scenePhase`의 `.background`는 이보다 0.03~0.1초 늦어요 (시뮬레이터 로그) — 지난번(59f56c8)
        // `.background`에서만 되돌렸을 땐 사진에 3번이 남았다고 해서, 가장 이른 이 순간에 1번으로 되돌리고 바로 그려요.
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { note in
            resetForBackground(scene: note.object as? UIWindowScene)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                wasInBackground = true
                resetForBackground(scene: nil)
                guide.leave()
                // 다음에 앱을 새로 켤 때 iOS가 지난번 화면 사진(이 순간 · 앱 전환기에서 찍힌 것)을 시작 화면 대신 띄우고
                // 첫 화면으로 겹쳐 바꾸지 않게 해요 — 첫 방문 4번 클로즈업 · "냉장고 문을 열게요!"가 1번 위에 반투명으로
                // 비쳐 보인 실기기 제보(2026-12-08)의 유력한 원인이에요. 앱 전환기 사진은 그대로 찍혀요.
                UIApplication.shared.ignoreSnapshotOnNextApplicationLaunch()
            case .inactive:
                // 제어 센터 · 알림 센터 · 앱 전환기 · 홈으로 나가는 중. 화면은 하던 그대로 둬요 (2026-12-09 사용자 결정) —
                // 1번으로 되돌리는 건 진짜로 떠났을 때(위 `didEnterBackgroundNotification`)만.
                guide.becameInactive()
            case .active:
                if wasInBackground {
                    wasInBackground = false
                    // 돌아오기는 움직임 없이 — 이미 그려진 앱 전환기 사진과 같은 모습에서 시작해요 (밤 유지, 2026-12-11).
                    if tab == .kitchen {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { enterKitchen(.returnFromBackground) }
                    }
                }
                guide.becameActive()
            default: break
            }
        }
        .onChange(of: openSpace) { old, new in
            // 늦게 온 iCloud 동기화도 여기서 확인해요 (재료가 있으면 5~8번을 건너뛰어요).
            if new != nil { guide.spaceSheetOpened(hasItems: hasAnyItem) }
            if old != nil, new == nil { enterKitchen(.sheetClosed) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
            .receive(on: RunLoop.main)) { _ in
            // 동기화로 같은 재료 · 칸이 두 벌 생기면 하나만 남겨요.
            try? KitchenSeeder.removeDuplicates(in: context)
        }
    }

    /// 그림 · VoiceOver 버튼을 눌렀어요. `nil`이면 누르는 영역 밖 (첫 방문 1~4번만 받아요).
    private func open(_ destination: KitchenDestination?) {
        // 첫 방문 1~4번이면 안내가 먼저 받아요. VoiceOver면 4번 장면 없이 바로 열어요
        // (동작 줄이기는 3번 0.8초 뒤 장면 없이 시트가 바로 올라와요, 명세 10-3 표).
        let instant = UIAccessibility.isVoiceOverRunning
        if guide.tap(destination, instant: instant) { return }
        guard let destination else { return }
        switch destination {
        case .space(let space): openSpace = space
        case .shopping: tab = .shopping
        case .light: toggleLight()
        }
    }

    /// 탭을 바꾸기 전에 쓰던 칸부터 놓아요 — 칸이 화면과 함께 먼저 사라지면 키보드가 움직임 없이 툭 없어져요.
    private var tabSelection: Binding<AppTab> {
        Binding(get: { tab }, set: { new in
            if new != tab { MealLineField.Field.focused?.resignFirstResponder() }
            tab = new
        })
    }

    /// 밤은 부엌 탭에서만이에요. 식단표 · 장보기와 그 탭 바는 늘 밝고, 돌아오면 다시 밤이에요 (명세 10-4).
    private var isNight: Bool { guide.isNight && tab == .kitchen }

    /// 부엌 위 노이즈의 모습 (`KitchenNoiseState`). 다른 탭에서는 부엌 화면이 없어 노이즈도 없어요.
    /// 첫 방문 다가가기에서는 안내 카드 · 탭 바와 같은 `chromeOpacity`로 같이 옅어져요 (2026-12-30 기획 결정).
    private func noise(chromeOpacity: Double) -> KitchenNoiseState {
        var state = KitchenNoiseState(isNight: isNight, reduceMotion: reduceMotion,
                                      chromeOpacity: chromeOpacity,
                                      isCovered: openSpace != nil, isInBackground: scenePhase == .background,
                                      hold: KitchenNoiseTimeline.hold)
        #if DEBUG
        state.frozenAt = DebugLaunchOptions.kitchenNoiseFreeze
        #endif
        return state
    }

    /// 재료가 하나라도 있는지 (어느 공간이든).
    private var hasAnyItem: Bool {
        #if DEBUG
        // 첫 방문 다시 보기 중이면 숨긴 재료는 없는 것으로 (명세 10-3 "재료가 있으면 5~8번 건너뜀"도 같은 눈으로).
        if guide.debugReplayFilter.isActive {
            return !guide.debugReplayFilter.visible((try? context.fetch(FetchDescriptor<OwnedItem>())) ?? []).isEmpty
        }
        #endif
        return ((try? context.fetchCount(FetchDescriptor<OwnedItem>())) ?? 0) > 0
    }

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

    /// 그림 위 첫 방문 안내. 반짝임은 4번 다가가기 동안 카드 · 탭 바와 같이 사라져요.
    private func firstVisitOverlay(sparkleOpacity: Double) -> FirstVisitOverlayState? {
        guard var overlay = guide.overlay else { return nil }
        overlay.sparkleOpacity = sparkleOpacity
        return overlay
    }

    /// 앱이 백그라운드로 갔어요. 부엌 1~4번이면 움직임 없이 1번으로 되돌리고, iOS가 앱 전환기 사진을 찍기 전에
    /// 바로 그려 둬요 (`scene`의 창을 지금 배치). 두 번 불려도 같아요 (알림 · `scenePhase`).
    private func resetForBackground(scene: UIWindowScene?) {
        guard tab == .kitchen else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { guide.prepareForSnapshot() }
        guard let scene else { return }
        for window in scene.windows { window.layoutIfNeeded() }
        CATransaction.flush()
    }

    /// 4번 장면이 시작한 뒤 흐른 시간. 장면이 없으면 `nil`. Debug `-firstVisitDoorAt`이면 그 시각에 멈춰요.
    private func doorSceneElapsed(at date: Date) -> Double? {
        guard let start = guide.doorSceneStart else { return nil }
        return launchDoorElapsed ?? date.timeIntervalSince(start)
    }

    private var launchDoorElapsed: Double? {
        #if DEBUG
        DebugLaunchOptions.value(after: "-firstVisitDoorAt").flatMap(Double.init)
        #else
        nil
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
        if let step = DebugLaunchOptions.firstVisitStep { guide.debugHoldFirstVisit(step: step) }
        if DebugLaunchOptions.startsNight { guide.debugStartNight(animated: !reduceMotion) }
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
