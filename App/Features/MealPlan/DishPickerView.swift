import SwiftUI
import UIKit
import DesignSystem

/// 요리 추천 → 선택한 메뉴 보기 (사용자 결정 2026-12-12, 명세 4장 · 10-14 · 10-15).
/// Figma: 추천 `식단표/재료추가` `241:11788` → `식단표/재료추가/선택한 메뉴 보기` `1598:27304`.
/// 공책 화면 위를 전체로 덮어요. 추천 화면에선 탭 바가 위에 보이고, 선택한 메뉴 보기에선 탭 바를 숨겨요(Figma에 없음).
///
/// 추천 화면
/// - 좌우로 밀면 카드가 한 장씩 스냅이 걸려 가운데로 와요. 양옆 카드를 눌러도 넘어가요. 끝에서 처음으로 돌아가요.
/// - 가운데 카드를 **밑으로 당기면** 이번 주에 담아요 (누르기로는 담지 않아요). 담은 카드는 목록에서 빠지고
///   아래 공책 · 연필 · 지우개 그림 **뒤로** 떨어지며, 그림들이 들썩여요. 위 숫자 · 링이 늘어요.
/// - 위 '담은 요리' 버튼 (사용자 결정 2026-12-13, 전 숫자 Progress Counter · 링 ÷ 99): Figma `Picked Dishes Button` = `Button/Text`
///   Info · Flat · Full · Medium (`식단표/재료추가` `1659:24706` 꺼짐 · `/1개 이상` `1659:24642` 켜짐). 1개 이상이면 "담은요리・n" + memo 그림,
///   누르면 "선택한 메뉴 보기"로. 0개면 "담은요리" + memo_mono, 꺼짐. 담을 때마다 숫자가 늘며 살짝 통 튀어요 (`DishPickerJiggle.button`).
///   설치 후 처음 담으면 버튼 아래에 툴팁 "담은 요리는 여기서 볼 수 있어요!"가 한 번 떠요 (사용자 동작으로만 사라져요).
/// - 오른쪽 위 체크(`Icon/stroke/check`, 식단표 메인 체크와 같은 아이콘 — 사용자 결정 2026-12-13, 전 `arrow_curl`)는 언제나 켜져 있어요:
///   담은 요리를 `onCommit`으로 공책에 옮기고 바로 공책으로. 하나도 안 담았으면 그냥 공책으로 (사용자 결정 2026-12-12 "공책에 옮기고 이동").
///   도착하면 공책이 새 줄 강조 · "요리 n개를 담았어요." 실행취소 토스트를 맡아요 (`MealPlanView.arrive`, 사용자 결정 2026-12-13 A안).
/// - 아래로 당기라는 화살표 낙서는 위아래로 계속 튀어요(임시). 손 움직임 줄이기면 멈춰 있어요.
/// - `직접 써서 추가할래요 →`: 담은 요리를 체크와 같은 규칙으로 공책에 옮기고, 공책 새 줄에 바로 써요 (사용자 결정 2026-12-12).
///
/// 선택한 메뉴 보기 (사용자 결정 2026-12-12, Figma `1598:27304`)
/// - 담은 카드를 담은 순서대로 흩어 놓아요 (Figma 자리 6개를 되풀이).
/// - 빼기: 왼쪽 열 카드는 왼쪽으로, 오른쪽 열 카드는 오른쪽으로 밀어요 (`SelectedDishSwipe`). 빠진 요리는 추천 목록으로 돌아가요.
///   반대로 밀거나 짧게 밀면 제자리로 튕겨 와요. 누르기로는 빼지 않아요. VoiceOver는 카드마다 "빼기" 동작. 다 빼면 추천 화면으로.
/// - 위 바 (사용자 결정 2026-12-12 "결정 고침", Figma와 달라요): 왼쪽 위 뒤로 = 추천 화면으로 (담은 요리는 그대로, VoiceOver도 이 버튼).
///   오른쪽 위 '담은 요리' 버튼을 눌러도 추천 화면으로 돌아가요. 체크는 추천 화면 체크와 같은 버튼 · 같은 길(`onCommit`).
///   화면 왼쪽 끝 밀어 돌아가기는 없어요 (왼쪽 열 카드 밀기와 겹쳐서).
/// - 요정 카드: 세 문구를 부엌 탭처럼 5초마다 돌려 한 글자씩 (`FairyLineCycle`).
struct DishPickerView: View {
    @State var deck: DishPickerDeck
    /// 담은 요리(담은 순서, 비어 있을 수도 있어요)를 공책에 옮기고 공책으로 — 추천 화면 · 선택한 메뉴 보기의 체크가 같이 써요.
    let onCommit: ([DishCatalog.Dish]) -> Void
    /// `직접 써서 추가할래요 →` — 담은 요리(담은 순서)를 넘겨요. 비어 있을 수도 있어요.
    let onTypeInstead: ([DishCatalog.Dish]) -> Void

    enum Page: Equatable { case recommend, selected }

    @State private var page: Page = .recommend
    /// 끄는 거리 (가로 끌기면 `width`만, 세로면 `height`만).
    @State private var drag: CGSize = .zero
    @State private var axis: DishPickerGesture.Axis?
    /// 밑으로 당겨 담아 떨어지는 중인 카드들 (덱에서는 이미 담았어요). 떨어지는 동안에도 다음 끌기를 받아요.
    @State private var flights = DishPickerFlights()
    /// 담을 때마다(카드가 떨어지는 중간쯤) 아래 공책 · 연필 · 지우개 · 모눈 종이를 툭 치는 물리 스프링 (`DishPickerJiggle`).
    @State private var jiggle = DishPickerJiggle()
    /// 출렁이는 동안만 화면을 매 프레임 다시 그려요. 다 멈추면 false.
    @State private var jiggleRunning = false
    /// 지금 끌기의 기록 — 시작할 때 가운데 카드를 정해 둬요 (QA 버그 1).
    @State private var dragSession = DishPickerDragSession()
    /// 처음 담았을 때 '담은 요리' 버튼 아래 툴팁 (설치 후 한 번, `DishPickerAddTooltipRecord`).
    @State private var showsAddTooltip = false
    /// 처음 담은 카드가 내려앉을 때 툴팁을 띄우려고 기억해 둔 떨어지는 카드 번호.
    @State private var tooltipFlight: Int?
    /// 손가락이 화면에 있는 동안 true (끌기가 취소돼 `onEnded`가 안 오면 정리하려고).
    @GestureState private var dragActive = false
    /// 선택한 메뉴 보기에서 밀고 있는 카드 (한 번에 한 장).
    @State private var cardDrag: SelectedCardDrag?
    /// 바깥으로 날아가는 중인 카드 (빼기 확정 뒤 잠깐).
    @State private var flyingOut: Set<String> = []
    /// 선택한 메뉴 보기 요정 카드 — 세 문구 돌려 쓰기.
    @State private var fairy = FairyLineCycle(lines: Layout.selectedLines)
    /// '다 담음' 상태 (`DishPickerAllAdded`) — 들어간 · 나온 때와 들썩임 차례.
    @State private var allAdded = DishPickerAllAdded()
    /// 종이비행기가 끝 자리에 와 있어요 (날아오기 스프링의 목표). 한 번 오면 선택한 메뉴 보기에 갔다 와도 그대로예요.
    @State private var planeArrived = false
    @State private var planeVisible = false
    @State private var trailVisible = false
    /// 둥실을 시작하는 시각 (자리 잡은 때). nil이면 둥실 없음.
    @State private var floatStart: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Figma 값 (화면 402×874, 위 바 아래 끝 y 118 기준).
    enum Layout {
        /// 위 바 아래 ~ 안내 위 16 (안내 y 134).
        static let guideTop: CGFloat = DSSpacing.s4
        /// Figma 260이었지만 새 문구 첫 줄("…아래로 쓱 당겨서")이 260에서 두 줄로 꺾여 320으로 넓혀요 (임시, 디자인 확인 필요).
        static let guideWidth: CGFloat = 320
        /// 안내 글 ~ 버튼 사이 20.
        static let guideSpacing: CGFloat = DSSpacing.s5
        /// 위 바 아래 ~ 가운데 카드 위 186 (카드 y 304).
        static let cardTop: CGFloat = 186
        /// 양옆 카드: 가운데 카드 중심(201, 421)에서 옮긴 거리 · 기울기 (Figma `1620:33760` 왼쪽 · `1620:33552` 오른쪽 감싸개 중심).
        /// 왼쪽 (−240, +37) 반시계 15° · 오른쪽 (+239, +38) 시계 14° — 한 장 넘김 = 240.
        static let cardStep: CGFloat = 240
        static let sideDrop: CGFloat = 37.5
        static let leftDegrees: Double = 15
        static let rightDegrees: Double = 14
        /// 화살표 낙서 `254:14352`: 그림 왼쪽 위 (186, 556) 30.4×107.1 → 위 바 아래(118)에서 438.
        static let arrowDoodleTop: CGFloat = 438
        static let arrowDoodleSize = CGSize(width: 30.395, height: 107.116)
        /// Figma `244:12851` 자리 — 문구는 사용자 결정 2026-12-12 휴대폰 피드백 (당겨서 담는다는 걸 알게).
        static let guideText = "먹고 싶은 요리를 아래로 쓱 당겨서\n이번 주 식단에 담아 보세요!"
        /// 연두색 버튼 (사용자 결정 2026-12-12 휴대폰 피드백).
        static let typeInsteadTitle = "직접 써서 추가할래요"
        /// 첫 담기 툴팁: 위 끝은 버튼 아래 끝에서 4 (Figma `1637:37918` y 114 = 위 바 62 + 8 + 40 + 4).
        static let addTooltipTop: CGFloat = DSSpacing.s2 + DSSize.s10 + DSSpacing.s1
        /// 첫 담기 툴팁 오른쪽 끝 ~ 화면 오른쪽 72 = 위 바 안쪽 24 + 체크 40 + 간격 8 — 말풍선 오른쪽 끝이 '담은 요리' 버튼 오른쪽 끝과 맞아요
        /// (Figma `1637:37918` x 76 + 254 = 330 → 402 − 330). 꼬리는 버튼 오른쪽 끝에서 32 안쪽.
        static let addTooltipTrailing: CGFloat = DSSpacing.s6 + DSSize.s10 + DSSpacing.s2
        /// '담은 요리' 버튼 문구 (Figma 그대로 — 띄어쓰기 없음, 가운뎃점 U+30FB). 0개면 숫자 없이.
        static func pickedTitle(count: Int) -> String { count > 0 ? "담은요리・\(count)" : "담은요리" }
        /// 선택한 메뉴 보기 요정 카드 문구 — 5초마다 차례로 (사용자 결정 2026-12-12 "세 문구 돌리기", ①은 Figma `1598:27304`).
        static let selectedLines = [
            "와, 맛있겠는데요!\n이 메뉴를 이제 식단표에 옮길게요.",
            "빼고 싶은 요리는\n바깥쪽으로 쓱 밀어 주세요!",
            // ③은 버튼이 체크로 바뀌어 "화살표" → "체크" (사용자 결정 2026-12-13).
            "다 골랐으면\n오른쪽 위 체크를 눌러 주세요!",
        ]
        /// 요정 카드: 화면 좌우 · 아래 20.
        static let fairyInset: CGFloat = DSSpacing.s5
    }

    /// 카드 무늬: 보이는 자리 순서대로 7가지를 돌려 써요 (사용자 결정 2026-12-12, "옆 카드는 다른 무늬").
    /// 추천 목록 = `DishPickerDeck.styleIndices` (섞은 자리 순서, 옆 카드 · 끝 넘기 이웃과 겹치면 다음 무늬). 선택한 메뉴 = 담을 때 놓인 자리로 정한 무늬를 계속 가져가요(`DishPickerDeck.selectedStyles`, 빼서 당겨져도 그대로).
    static func style(at position: Int) -> DishCardStyle { DishCardStyle.cycling(position) }

    /// '담은 요리' 버튼을 누르면 "선택한 메뉴 보기"로 가요 — 1개 이상 담았을 때만 (0개면 꺼짐).
    static func counterOpensSelected(added: Int) -> Bool { added > 0 }

    /// '담은 요리' 버튼을 눌렀을 때 갈 화면 — 추천 화면: 1개 이상이면 선택한 메뉴 보기(0개면 nil, 반응 없음).
    /// 선택한 메뉴 보기: 추천 화면(카드 고르기)으로 돌아가요, 담은 건 그대로 (사용자 결정 2026-12-12 "결정 고침").
    static func counterTarget(from page: Page, added: Int) -> Page? {
        switch page {
        case .recommend: counterOpensSelected(added: added) ? .selected : nil
        case .selected: .recommend
        }
    }

    /// 위 바에 놓는 것 (Figma `241:11788` · `1598:27304`, 선택한 메뉴 보기 뒤로 버튼은 사용자 결정 2026-12-12 "결정 고침" — Figma와 달라요).
    /// 추천: 왼쪽 비고, 오른쪽 숫자 + 체크. 선택한 메뉴 보기: 왼쪽 뒤로(추천 화면으로), 오른쪽 숫자 + 체크.
    /// 체크는 두 화면이 같은 버튼 · 같은 길(`onCommit`)이에요. '담은 요리' 버튼은 두 화면 모두 눌러요(`counterTarget`).
    enum TopBarItem: Hashable { case back, picked, commitCheck }

    static func topBarLeading(_ page: Page) -> [TopBarItem] { page == .selected ? [.back] : [] }
    static func topBarTrailing(_ page: Page) -> [TopBarItem] { [.picked, .commitCheck] }

    /// 선택한 메뉴 보기에서 하나를 뺀 뒤 있을 화면 — 다 빼면 추천 화면으로.
    static func pageAfterRemoval(remaining: Int) -> Page { remaining == 0 ? .recommend : .selected }

    var body: some View {
        Group {
            switch page {
            case .recommend: recommend
            case .selected: selected
            }
        }
        .background(DSColor.Background.default.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityElement(children: .contain)
        .preference(key: AppTabBarHiddenKey.self, value: page == .selected)
        // 마지막 카드가 내려앉아 숫자가 다 찬 뒤 '다 담음'으로 (결정 ①). 처음 열 때 이미 다 담았으면 새 화면이라 날아와요.
        .onChange(of: DishPickerAllAdded.isAllAdded(remaining: deck.remaining.count, flying: flights.flights.count),
                  initial: true) { _, isAll in
            allAddedChanged(isAll)
        }
        // 아래 그림 가끔 들썩임: 추천 화면에 '다 담음'이 보이고 앱이 앞에 있을 때만. 떠나면(선택한 메뉴 보기 · 공책 · 백그라운드) 멈춰요.
        .task(id: AllAddedKickLoop(running: allAdded.isShowing && page == .recommend && scenePhase == .active && !reduceMotion,
                                   entry: allAdded.entries)) {
            await runAllAddedKicks()
        }
    }

    /// 들썩임 되풀이를 다시 시작할 신호.
    private struct AllAddedKickLoop: Equatable {
        let running: Bool
        let entry: Int
    }

    private func runAllAddedKicks() async {
        guard allAdded.isShowing, page == .recommend, scenePhase == .active, !reduceMotion else { return }
        while !Task.isCancelled {
            let next = allAdded.nextKick()
            try? await Task.sleep(for: .seconds(next.delay))
            guard !Task.isCancelled else { return }
            kickDecor(lead: 0, strength: next.strength, button: false)
            allAdded.didKick()
        }
    }

    private func allAddedChanged(_ isAll: Bool) {
        switch allAdded.update(allAdded: isAll) {
        case .enter:
            let entry = allAdded.entries
                AccessibilityNotification.Announcement(DishPickerAllAdded.announcement).post()
            guard !reduceMotion else {
                // 동작 줄이기: 처음부터 제자리, 둥실 · 들썩임 없음.
                planeArrived = true
                planeVisible = true
                trailVisible = true
                floatStart = nil
                return
            }
            planeArrived = false
            planeVisible = false
            trailVisible = false
            floatStart = .now.addingTimeInterval(DishPickerAllAdded.flyInDelay + DishPickerAllAdded.settleTime)
            DispatchQueue.main.asyncAfter(deadline: .now() + DishPickerAllAdded.flyInDelay) {
                guard allAdded.isShowing, allAdded.entries == entry else { return }
                withAnimation(.spring(response: DishPickerAllAdded.flyInResponse,
                                      dampingFraction: DishPickerAllAdded.flyInDamping)) { planeArrived = true }
                withAnimation(.easeOut(duration: DishPickerAllAdded.flyInFade)) { planeVisible = true }
                withAnimation(.easeOut(duration: DishPickerAllAdded.trailFade).delay(DishPickerAllAdded.trailDelay)) {
                    trailVisible = true
                }
            }
        case .leave:
            withAnimation(reduceMotion ? nil : .easeOut(duration: DishPickerAllAdded.leaveFade)) {
                planeVisible = false
                trailVisible = false
            }
            planeArrived = false
            floatStart = nil
        case .none:
            break
        }
    }

    // MARK: 위 바

    private func topBar(_ page: Page) -> some View {
        TopBar {
            ForEach(Self.topBarLeading(page), id: \.self) { topBarItem($0) }
        } trailing: {
            ForEach(Self.topBarTrailing(page), id: \.self) { topBarItem($0) }
        }
    }

    @ViewBuilder
    private func topBarItem(_ item: TopBarItem) -> some View {
        switch item {
        case .back: backButton
        case .picked: pickedButton
        case .commitCheck: commitCheck
        }
    }

    /// 선택한 메뉴 보기 왼쪽 위 뒤로 — 회색 `Button/Icon` Muted + Figma `Icon/stroke/arrow_curl_left` (`1598:32187`, 둥글게 도는 왼쪽 화살표).
    /// 사용자 결정 2026-12-12 "회색 + 둥글게 도는 화살표" (`docs/decisions.md`). 분홍은 오른쪽 '다음으로 가기'에만 둬요.
    /// VoiceOver로 돌아가는 길도 이 버튼이에요.
    private var backButton: some View {
        IconButton(.arrowCurlLeft, label: "뒤로", style: .muted) { show(.recommend) }
            .accessibilityHint("추천 화면으로 돌아가요. 담은 요리는 그대로예요")
    }

    /// Figma `Done Button`(카드 고르기 세 화면) = `Button/Icon` Accent + `Icon/stroke/check` (`962:4249`) — `Top Bar` Dish Picker variant 기본과 같아요.
    /// 식단표 메인 체크 버튼과 같은 아이콘 (사용자 결정 2026-12-13 "화살표가 아니라 체크로", 전 `arrow_curl`).
    /// 언제나 켜져 있어요 — 담은 요리를 공책에 옮기고 바로 공책으로 (사용자 결정 2026-12-12 휴대폰 피드백).
    private var commitCheck: some View {
        IconButton(.check, label: Self.commitLabel, style: .accent) {
            showsAddTooltip = false
            onCommit(deck.added)
        }
        .accessibilityHint(Self.commitHint(added: deck.added.count))
    }

    /// 체크 버튼 VoiceOver 이름.
    static let commitLabel = "담기 완료"

    /// 체크 버튼 VoiceOver 힌트 — 담은 게 있으면 옮긴다고, 없으면 돌아간다고.
    static func commitHint(added: Int) -> String {
        added == 0 ? "식단표로 돌아가요" : "담은 요리 \(added)개를 식단표에 옮겨요"
    }

    /// '담은 요리' 버튼 (Figma `Picked Dishes Button`, DS `TextButtonStyle(.info, size: .medium)` = Flat · Full · 높이 40 · 안쪽 8/16,
    /// 아이콘 24 + 간격 0). 숫자는 카드가 내려앉을 때 늘고(떨어지는 중인 카드는 아직 안 세요), 그때 살짝 통 튀어요 (`jiggle.button`).
    /// 두 자리면 폭이 늘어요. 추천 화면: 눌러서 "선택한 메뉴 보기"로 (1개 이상). 선택한 메뉴 보기: 눌러서 추천 화면으로 (`counterTarget`).
    /// 누르는 영역은 그리는 높이(40) 위아래 2씩 넓혀 44.
    private var pickedButton: some View {
        let landed = shownCount(deck.added.count - flights.flights.count)
        let target = Self.counterTarget(from: page, added: landed)
        return TimelineView(.animation(paused: !jiggleRunning)) { context in
            let pose = jiggleRunning ? jiggle.button.pose(at: context.date.timeIntervalSinceReferenceDate) : DecorPose()
            Button { if let target { show(target) } } label: {
                HStack(spacing: 0) {
                    (landed > 0 ? DSIcon.memo : DSIcon.memoMono).view(side: DSSize.s6)
                    Text(Layout.pickedTitle(count: landed))
                }
            }
            .buttonStyle(TextButtonStyle(.info, size: .medium))
            .contentShape(Rectangle().inset(by: -IconButtonStyle.accentHitOutset))
            .disabled(target == nil)
            .decorPose(pose)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.pickedLabel(count: landed))
        .accessibilityHint(Self.counterHint(target))
    }

    /// '담은 요리' 버튼 VoiceOver 이름.
    static func pickedLabel(count: Int) -> String { "담은 요리 \(count)개" }

    /// 위 숫자로 보일 수 — 화면 캡처용 `-dishPickerCounter`가 있으면 그 수 (DEBUG만).
    private func shownCount(_ landed: Int) -> Int {
        #if DEBUG
        if let shown = DebugLaunchOptions.dishPickerCounter { return shown }
        #endif
        return landed
    }

    static func counterHint(_ target: Page?) -> String {
        switch target {
        case .selected: "담은 요리를 보고 뺄 수 있어요"
        case .recommend: "눌러서 요리 고르기로 돌아가요. 담은 요리는 그대로예요"
        case nil: ""
        }
    }

    // MARK: 추천

    private var recommend: some View {
        VStack(spacing: 0) {
            topBar(.recommend)
            // 겹침 순서(아래 → 위): 화살표 낙서 · 안내 · 카드 · 아래 그림. 당긴 · 떨어지는 카드는 공책 · 연필 · 지우개 뒤로 들어가요
            // (사용자 결정 2026-12-12). 쉴 때 카드와 아래 그림은 겹치지 않아요.
            // '다 담음'(`DishPickerAllAdded`, Figma `1628:37120`): 화살표 낙서 · 연두 버튼 · 카드 대신 종이비행기 · 비행 자국, 안내 글만 바뀌어요.
            ZStack(alignment: .top) {
                if !allAdded.isShowing {
                    Image("meal_picker_arrow_doodle")
                        .resizable()
                        .frame(width: Layout.arrowDoodleSize.width, height: Layout.arrowDoodleSize.height)
                        .doodleBounce(enabled: !reduceMotion)
                        .padding(.top, Layout.arrowDoodleTop)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                if allAdded.isShowing {
                    allAddedArt
                }
                guide
                    .padding(.top, Layout.guideTop)
                if !allAdded.isShowing {
                    cards
                        .padding(.top, Layout.cardTop)
                        .transition(.opacity)
                }
                bottomDecor
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: DishPickerAllAdded.guideCrossfade), value: allAdded.isShowing)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .overlay(alignment: .topTrailing) { addTooltip }
        #if DEBUG
        .task {
            let count = DebugLaunchOptions.dishPickerAutoAdd
            guard count > 0 else { return }
            try? await Task.sleep(for: .seconds(2))
            for _ in 0..<count {
                pullAdd()
                try? await Task.sleep(for: .seconds(DebugLaunchOptions.dishPickerAutoAddGap))
            }
        }
        #endif
    }

    /// 처음 담았을 때 '담은 요리' 버튼 아래 툴팁 (Figma `1637:37918`, 그림 Icon/illust/memo) — 공통 규칙: 시간으로 안 사라지고 사용자 동작(누르기 · 끌기 · 화면 바꾸기)으로만.
    @ViewBuilder
    private var addTooltip: some View {
        if showsAddTooltip {
            Tooltip(DishPickerAddTooltipRecord.message, icon: DSIcon.memo.image,
                    arrowEdge: .top, arrowPosition: .trailing)
                .fixedSize()
                .padding(.top, Layout.addTooltipTop)
                .padding(.trailing, Layout.addTooltipTrailing)
                .onTapGesture { showsAddTooltip = false }
                .transition(.opacity)
        }
    }

    private var guide: some View {
        VStack(spacing: Layout.guideSpacing) {
            // '다 담음'이면 글이 0.25초 겹치며 바뀌고 연두 버튼이 빠져요 (Figma `1628:37245`, 결정 ① · ②). 글은 눌러도 이동 없음(④).
            ZStack {
                if allAdded.isShowing {
                    guideText(DishPickerAllAdded.guideText).transition(.opacity)
                } else {
                    guideText(Layout.guideText).transition(.opacity)
                }
            }
            if !allAdded.isShowing {
                typeInsteadButton.transition(.opacity)
            }
        }
    }

    private func guideText(_ text: String) -> some View {
        Text(text)
            .dsFont(DSFont.title)
            .foregroundStyle(DSColor.Primitive.blue900)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: Layout.guideWidth)
    }

    private var typeInsteadButton: some View {
        Button {
            showsAddTooltip = false
            onTypeInstead(deck.added)
        } label: {
            HStack(spacing: DSSpacing.s1) {
                Text(Layout.typeInsteadTitle)
                // Figma `Icon` `657:22981` (20 칸, 손그림 →). 화면 그림이라 벡터 PDF로 받았어요(틴트: 글자색).
                Image("meal_picker_arrow_right")
                    .resizable()
                    .renderingMode(.template)
                    .frame(width: DSSize.s5, height: DSSize.s5)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TextButtonStyle(.filled, size: .medium))
        .accessibilityLabel(Layout.typeInsteadTitle)
        .accessibilityHint("담은 요리를 공책에 옮기고, 새 줄에 적어요")
    }

    /// '다 담음' 종이비행기 `1638:40078` + 비행 자국 `1639:40410` — 장식이라 VoiceOver에서 숨겨요.
    /// 비행기는 자국 방향(왼쪽 아래 → 오른쪽 위)으로 한 번 날아와 자리 잡고 둥실 떠요. 자국은 페이드로 나타나 고정.
    private var allAddedArt: some View {
        ZStack(alignment: .top) {
            Image("meal_picker_plane_trail")
                .resizable()
                .frame(width: DishPickerAllAdded.trailSize.width, height: DishPickerAllAdded.trailSize.height)
                .opacity(trailVisible ? 1 : 0)
                .offset(x: DishPickerAllAdded.trailCenterXFromMiddle)
                .padding(.top, DishPickerAllAdded.trailCenterY - DishPickerAllAdded.trailSize.height / 2)
            TimelineView(.animation(paused: floatStart == nil || reduceMotion || scenePhase != .active)) { context in
                let pose = floatStart.map { DishPickerAllAdded.floatPose(elapsed: context.date.timeIntervalSince($0)) } ?? DecorPose()
                Image("meal_picker_paper_plane")
                    .resizable()
                    .frame(width: DishPickerAllAdded.planeSize.width, height: DishPickerAllAdded.planeSize.height)
                    .scaleEffect(planeArrived ? 1 : DishPickerAllAdded.flyInStartScale)
                    .rotationEffect(.degrees((planeArrived ? 0 : DishPickerAllAdded.flyInStartDegrees) + pose.degrees))
                    .offset(planeArrived ? .zero : DishPickerAllAdded.flyInStartOffset)
                    .offset(y: pose.y)
                    .opacity(planeVisible ? 1 : 0)
            }
            .padding(.top, DishPickerAllAdded.planeTop)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity)
    }

    // MARK: 추천 카드 (좌우 스냅 · 밑으로 당겨 담기)

    /// 넘기는 목록에서 보이는 카드: 가운데 0, 양옆 ±1, 그 바깥 ±2(화면 밖, 넘길 때 들어와요). 같은 요리는 한 번만.
    private var visibleCards: [(offset: Int, dish: DishCatalog.Dish)] {
        var seen = Set<String>()
        var result: [(offset: Int, dish: DishCatalog.Dish)] = []
        for offset in [0, 1, -1, 2, -2] {
            guard let dish = deck.dish(at: offset), !seen.contains(dish.key) else { continue }
            seen.insert(dish.key)
            result.append((offset, dish))
        }
        return result
    }

    /// 넘기는 자리 `position`(가운데 0, 오른쪽 +1 …, 끄는 동안 소수)의 카드 모습 — 순수 계산.
    struct CarouselSlot: Equatable {
        var x: CGFloat
        var y: CGFloat
        var degrees: Double
        var opacity: Double
    }

    static func carouselSlot(_ position: CGFloat) -> CarouselSlot {
        let p = max(-2.5, min(2.5, position))
        let distance = abs(p)
        return CarouselSlot(
            x: p * Layout.cardStep,
            y: distance * Layout.sideDrop,
            degrees: p < 0 ? Double(p) * Layout.leftDegrees : Double(p) * Layout.rightDegrees,
            opacity: distance <= 1 ? 1 : max(0, 2 - Double(distance)))
    }

    private var cards: some View {
        let dragShift = axis == .horizontal ? drag.width / Layout.cardStep : 0
        let styles = deck.styleIndices
        return ZStack {
            // 가운데 카드가 맨 위에 오게 먼 카드부터 그려요.
            ForEach(visibleCards.sorted { abs($0.offset) > abs($1.offset) }, id: \.dish.key) { item in
                let slot = Self.carouselSlot(CGFloat(item.offset) + dragShift)
                let isCenter = item.offset == 0
                let pull = isCenter && axis == .vertical ? drag.height : 0
                Self.card(item.dish, style: Self.style(at: styles[item.dish.key] ?? 0))
                    .scaleEffect(1 - min(pull, 300) / 3000)
                    .rotationEffect(.degrees(slot.degrees))
                    .offset(x: slot.x, y: slot.y)
                    // 당기기는 따로 — 가운데로 오는 중(스프링)에 시작한 끌기도 그 자리에서 이어 움직여요.
                    .offset(y: pull)
                    .opacity(slot.opacity)
                    .zIndex(isCenter ? 1 : 0)
                    // 담은 카드는 목록에서 바로 빠지고(떨어지는 모습은 아래 `FlyingCard`), 바깥에서 들어오는 카드는 투명 자리(±2)라 바로 그려요.
                    .transition(.identity)
                    .onTapGesture { if !isCenter { move(item.offset) } }
                    .accessibilityHidden(!isCenter)
            }
            // 떨어지는 카드들 — 가운데 카드 위에, 먼저 담은 카드가 아래.
            ForEach(flights.flights) { flight in
                FlyingCard(flight: flight, center: Self.carouselSlot(0))
                    .zIndex(2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: DishCard<EmptyView>.size.width, height: DishCard<EmptyView>.size.height)
        // 끌기는 카드 줄 전체(화면 폭)에서 받아요. 양옆 카드 누르기와 같이 받으려고 simultaneous.
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .simultaneousGesture(dragGesture)
        .onChange(of: dragActive) { _, active in
            guard !active else { return }
            // 취소된 끌기(`onEnded` 없음)만 정리해요. 보통 끝난 끌기는 `onEnded`가 이미 비웠어요.
            let token = dragSession.token
            DispatchQueue.main.async {
                guard dragSession.started, dragSession.token == token else { return }
                _ = dragSession.end()
                settle()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(deck.current.map { "\($0.name) 카드" } ?? "추천할 요리를 다 담았어요")
        .accessibilityHint("위아래로 쓸어 넘기고, 두 번 눌러 이번 주에 담아요")
        .accessibilityAction(named: "이번 주에 담기") { pullAdd() }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(1)
            case .decrement: move(-1)
            @unknown default: break
            }
        }
        .accessibilityAction { pullAdd() }
    }

    /// 카드 하나: 이름 · 무늬, 그림 자리(142×142)는 요리 키와 같은 이름의 에셋이 있을 때만 채워요 (사용자 결정 B: 그림 없이 이름 · 무늬).
    static func card(_ dish: DishCatalog.Dish, style: DishCardStyle) -> some View {
        DishCard(dish.name, style: style) {
            if let image = illustration(for: dish) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            }
        }
    }

    /// 요리 그림: 카탈로그에 적힌 에셋 → 없으면 요리 키와 같은 이름의 에셋. 둘 다 없으면 nil(빈 자리).
    static func illustration(for dish: DishCatalog.Dish) -> UIImage? {
        if let asset = dish.illustrationAsset, let image = UIImage(named: asset) { return image }
        return UIImage(named: dish.key)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: DishPickerGesture.tapSlop, coordinateSpace: .global)
            .updating($dragActive) { _, active, _ in active = true }
            .onChanged { value in
                // 첫 움직임에서 가운데 카드를 정해요. 앞 카드가 떨어지는 중이면 가운데로 오고 있는 카드예요 (덱에서는 이미 가운데).
                dragSession.begin(current: deck.current?.key)
                if showsAddTooltip { withAnimation(tooltipFade) { showsAddTooltip = false } }
                if axis == nil { axis = DishPickerGesture.axis(for: value.translation) }
                switch axis {
                case .horizontal: drag = CGSize(width: value.translation.width, height: 0)
                // 위로는 안 올라가요.
                case .vertical: drag = CGSize(width: 0, height: max(0, value.translation.height))
                case nil: break
                }
            }
            .onEnded { value in
                let session = dragSession.end()
                guard session.started else { return }
                let outcome = DishPickerGesture.outcome(translation: value.translation,
                                                        predicted: value.predictedEndTranslation, axis: axis)
                switch outcome {
                case .add: pullAdd(session.target)
                case .next: move(1)
                case .previous: move(-1)
                case .none: settle()
                }
            }
    }

    /// (임시) 스냅 느낌 — 살짝 튕기며 멈춰요.
    private var snap: Animation? {
        reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82)
    }

    private func settle() {
        withAnimation(snap) {
            drag = .zero
            axis = nil
        }
    }

    private func move(_ step: Int) {
        showsAddTooltip = false
        withAnimation(snap) {
            deck.move(by: step)
            drag = .zero
            axis = nil
        }
        if let dish = deck.current {
            AccessibilityNotification.Announcement(dish.name).post()
        }
    }

    /// 가운데 카드를 담아요: 덱에서는 손을 뗄 때 바로 담고(오른쪽 카드가 가운데로 와요), 담은 카드는 아래(공책 쪽)로
    /// 떨어지며 사라져요. 떨어지는 중간쯤 노트 · 연필 · 지우개가 들썩이고, 내려앉으면 위 숫자가 늘어요.
    /// 떨어지는 중에도 다음 당기기를 받아요 — 당길 때마다 한 개씩, 덱 순서대로 (사용자 결정 2026-12-12 "오는 중에도 담기").
    /// - Parameter key: 끌기를 시작할 때 가운데였던 카드 (없으면 지금 가운데 카드). 이미 담았거나 한도(99)를 채웠으면 담지 않아요.
    private func pullAdd(_ key: String? = nil) {
        let startPull = axis == .vertical ? max(drag.height, 0) : 0
        let styles = deck.styleIndices
        var next = deck
        guard let dish = next.pull(lockedKey: key) else {
            settle()
            return
        }
        // 설치 후 처음 담으면 숫자 아래 툴팁 (한 번만 — 기록은 지금, 보이는 건 카드가 내려앉아 숫자가 늘 때).
        let firstAdd = DishPickerAddTooltipRecord().consume()
        let tip = firstAdd ? " \(DishPickerAddTooltipRecord.message)" : ""
        AccessibilityNotification.Announcement("\(dish.name) 담았어요. 담은 요리 \(next.added.count)개.\(tip)").post()
        guard !reduceMotion else {
            deck = next
            drag = .zero
            axis = nil
            if firstAdd { showsAddTooltip = true }
            return
        }
        withAnimation(snap) {
            deck = next
            drag = .zero
            axis = nil
        }
        let id = flights.launch(dish, style: styles[dish.key] ?? 0, startPull: startPull)
        if firstAdd { tooltipFlight = id }
        // 들썩임은 손을 뗄 때 쳐서 카드가 떨어지는 중간쯤 시작해요 (`DishPickerJiggle.lead`).
        kickDecor()
        DispatchQueue.main.asyncAfter(deadline: .now() + FlyingCard.duration) {
            guard flights.land(id) else { return }
            if tooltipFlight == id {
                tooltipFlight = nil
                // 그 사이 다른 동작(넘기기 · 화면 바꾸기)을 했어도 한 번은 보여 줘요 — 다음 동작에 사라져요.
                if page == .recommend { withAnimation(tooltipFade) { showsAddTooltip = true } }
            }
        }
    }

    /// 아래 그림을 툭 쳐요 — 지금 위치 · 속도에서 이어 출렁여요. 손 움직임 줄이기면 안 움직여요.
    /// - Parameter lead: 담을 때는 `DishPickerJiggle.lead`(카드가 떨어지는 중간), '다 담음' 들썩임은 0.
    /// - Parameter button: '담은 요리' 버튼도 같이 통 튀길지 (담을 때만, '다 담음' 들썩임은 안 튀어요).
    private func kickDecor(lead: TimeInterval = DishPickerJiggle.lead, strength: Double = 1, button: Bool = true) {
        guard jiggle.kick(at: Date.now.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion, lead: lead,
                          strength: strength, button: button) else { return }
        jiggleRunning = true
    }

    private var tooltipFade: Animation? { reduceMotion ? nil : .easeOut(duration: 0.2) }

    private func show(_ next: Page) {
        showsAddTooltip = false
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { page = next }
    }

    // MARK: 아래 장식 (Figma 4-4: 종이 · 연필 · 지우개. 누르는 동작 없음, 담으면 들썩여요)

    private var bottomDecor: some View {
        // 화면 아래 끝 기준 자리 (Figma 화면 874 기준, 아래 끝에서 잰 값). 탭 바가 위에 덮어요.
        // 값은 `get_design_context`의 돌린 감싸개(bbox) 중심 — 메타데이터 x · y는 돌린 꼭짓점이라 쓰지 않아요. 겹침 순서도 Figma대로.
        // 출렁이는 동안만 매 프레임 스프링 값을 읽어요 (`DishPickerJiggle`). 멈추면 정확히 제자리.
        TimelineView(.animation(paused: !jiggleRunning)) { context in
            let now = context.date.timeIntervalSinceReferenceDate
            let running = jiggleRunning
            GeometryReader { proxy in
                let bottom = proxy.size.height
                // 오른쪽 분홍 모눈 종이 `241:12242` (시계 9°): 종이 전체(돌린 감싸개 286.25×299.55)를 벡터 PDF로 받음.
                let paper = DishPickerDecor.gridPaperFrame(width: proxy.size.width, bottom: bottom)
                Image("meal_picker_paper_grid")
                    .resizable()
                    .frame(width: paper.width, height: paper.height)
                    .decorPose(running ? jiggle.paper.pose(at: now) : DecorPose())
                    .position(x: paper.midX, y: paper.midY)
                // 왼쪽 종이 `241:12196` = `NotebookPaper` Binder, 반시계 15°.
                NotebookPaper(.binder)
                    .rotationEffect(.degrees(-15))
                    .decorPose(running ? jiggle.notebook.pose(at: now) : DecorPose())
                    .position(x: 127.94, y: bottom - 26.40)
                // 연필 + 낙서 줄 `241:12091` (시계 150°).
                Image("meal_picker_pencil_doodle")
                    .resizable()
                    .frame(width: 117.856, height: 156.997)
                    .decorPose(running ? jiggle.pencil.pose(at: now) : DecorPose())
                    .position(x: 81.93, y: bottom - 151.50)
                // 지우개 `241:12101` (반시계 45°).
                StationeryTool(.eraser)
                    .rotationEffect(.degrees(-60))
                    .decorPose(running ? jiggle.eraser.pose(at: now) : DecorPose())
                    .position(x: 313.04, y: bottom - 201.87)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // 마지막으로 친 뒤 다 멈추는 시각에 다시 그리기를 멈춰요 (다시 치면 이 작업은 취소되고 새로 잡아요).
        .task(id: jiggle.kicks) {
            guard jiggleRunning else { return }
            let wait = jiggle.restTime - Date.now.timeIntervalSinceReferenceDate
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            jiggleRunning = false
        }
    }

    // MARK: 선택한 메뉴 보기

    private var selected: some View {
        VStack(spacing: 0) {
            topBar(.selected)
                .zIndex(1)
            GeometryReader { proxy in
                ScrollView {
                    scattered(width: proxy.size.width)
                }
                .scrollIndicators(.hidden)
            }
        }
        .overlay(alignment: .bottom) {
            FairyGuideCard(speech: fairy.speech, onTap: { fairy.cardTapped() })
                .padding(.horizontal, Layout.fairyInset)
                .padding(.bottom, Layout.fairyInset)
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .onAppear { fairy.start(animated: !reduceMotion) }
        .onDisappear {
            fairy.stop()
            cardDrag = nil
            flyingOut = []
        }
    }

    private func scattered(width: CGFloat) -> some View {
        let added = deck.added
        return ZStack {
            ForEach(Array(added.enumerated()), id: \.element.key) { index, dish in
                let spot = DishPickerScatter.spot(index)
                let column = SelectedDishSwipe.column(for: spot)
                let dx = cardOffset(dish.key, column: column, width: width)
                // 무늬는 요리를 따라가요(처음 받은 무늬), 열 · 빼는 방향은 지금 자리를 따라요.
                Self.card(dish, style: Self.style(at: deck.selectedStyle(for: dish.key) ?? index))
                    .rotationEffect(.degrees(spot.degrees + SelectedDishSwipe.tilt(offset: dx)))
                    .offset(x: dx)
                    // Figma 402폭 가운데 기준으로 잰 자리라 화면 가운데에서 옮겨요.
                    .position(x: width / 2 + spot.centerXFromMiddle, y: spot.centerY)
                    .zIndex(cardDrag?.key == dish.key || flyingOut.contains(dish.key) ? 1 : 0)
                    // 세로 스크롤은 ScrollView가 받고, 가로로 시작한 밀기만 카드를 밀어요.
                    .onHorizontalSwipe { cardSwiped($0, dish: dish, column: column, width: width) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dish.name)
                    .accessibilityHint(column == .left ? "왼쪽으로 밀어서 빼요" : "오른쪽으로 밀어서 빼요")
                    .accessibilityAction(named: "빼기") { removeSelected(dish) }
            }
        }
        .frame(width: width, height: DishPickerScatter.contentHeight(count: added.count))
    }

    /// 카드가 옆으로 옮겨진 거리 — 날아가는 중이면 화면 밖, 밀고 있으면 손가락(안쪽으로는 덜 따라와요), 아니면 0.
    private func cardOffset(_ key: String, column: SelectedDishSwipe.Column, width: CGFloat) -> CGFloat {
        if flyingOut.contains(key) { return column.outward * width }
        guard let drag = cardDrag, drag.key == key, drag.axis == .horizontal else { return 0 }
        return SelectedDishSwipe.visualOffset(column: column, dx: drag.dx)
    }

    private func cardSwiped(_ swipe: HorizontalSwipe, dish: DishCatalog.Dish, column: SelectedDishSwipe.Column, width: CGFloat) {
        switch swipe.phase {
        case .changed:
            // 한 번에 한 장만 밀어요. 날아가는 카드는 다시 안 잡아요.
            guard !flyingOut.contains(dish.key) else { return }
            if cardDrag == nil {
                cardDrag = SelectedCardDrag(key: dish.key, axis: DishPickerGesture.axis(for: swipe.translation))
            }
            guard var drag = cardDrag, drag.key == dish.key else { return }
            if drag.axis == nil { drag.axis = DishPickerGesture.axis(for: swipe.translation) }
            drag.dx = swipe.translation.width
            cardDrag = drag
        case .ended, .cancelled:
            guard let drag = cardDrag, drag.key == dish.key else { return }
            let outcome = swipe.phase == .ended && drag.axis == .horizontal
                ? SelectedDishSwipe.outcome(column: column, translation: swipe.translation, predicted: swipe.predicted)
                : .springBack
            switch outcome {
            case .remove: flyOut(dish, column: column, from: drag.dx, velocity: swipe.velocity.width, width: width)
            case .springBack: withAnimation(snap) { cardDrag = nil }
            }
        }
    }

    /// 밀어서 빼기 확정: 손을 뗀 빠르기를 이어받아 바깥쪽으로 날아간 뒤 빼요 (사용자 결정 2026-12-12). 동작 줄이기면 바로 빼요.
    private func flyOut(_ dish: DishCatalog.Dish, column: SelectedDishSwipe.Column, from dx: CGFloat, velocity: CGFloat, width: CGFloat) {
        guard !reduceMotion else {
            cardDrag = nil
            removeSelected(dish)
            return
        }
        let initial = SelectedDishSwipe.flyOutInitialVelocity(
            column: column, from: SelectedDishSwipe.visualOffset(column: column, dx: dx), velocity: velocity, width: width)
        withAnimation(SelectedDishSwipe.flyOutAnimation(initialVelocity: initial)) {
            flyingOut.insert(dish.key)
            cardDrag = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + SelectedDishSwipe.flyOutDuration) {
            guard flyingOut.contains(dish.key) else { return }
            removeSelected(dish)
        }
    }

    /// 담은 요리를 빼서 추천 목록으로 돌려보내요. 다 빼면 추천 화면으로.
    private func removeSelected(_ dish: DishCatalog.Dish) {
        var transaction = Transaction(animation: snap)
        transaction.disablesAnimations = reduceMotion
        withTransaction(transaction) {
            flyingOut.remove(dish.key)
            deck.remove(dish)
            if Self.pageAfterRemoval(remaining: deck.added.count) == .recommend {
                page = .recommend
            }
        }
        AccessibilityNotification.Announcement("\(dish.name) 뺐어요").post()
    }
}

/// 선택한 메뉴 보기에서 밀고 있는 카드.
struct SelectedCardDrag: Equatable {
    let key: String
    /// 처음 `tapSlop`을 넘을 때 정한 방향 (세로면 스크롤이라 카드는 안 움직여요).
    var axis: DishPickerGesture.Axis?
    var dx: CGFloat = 0
}

/// 선택한 메뉴 보기 카드 빼기 규칙 (사용자 결정 2026-12-12, 순수 계산 — 테스트로 확인해요).
/// 왼쪽 열은 왼쪽으로, 오른쪽 열은 오른쪽으로(바깥쪽) 밀면 빠져요. 반대쪽 · 짧은 밀기는 제자리로.
/// 값은 모두 임시예요 (`docs/decisions.md` 미정 — 휴대폰에서 맞춰요).
enum SelectedDishSwipe {
    enum Column: Equatable {
        case left, right
        /// 바깥쪽 방향 (왼쪽 −1, 오른쪽 +1).
        var outward: CGFloat { self == .left ? -1 : 1 }
    }

    enum Outcome: Equatable { case remove, springBack }

    /// (임시) 바깥쪽으로 이만큼 밀고 놓으면 빠져요 — 카드 폭(200)의 반이 조금 안 돼요.
    static let removeDistance: CGFloat = 88
    /// (임시) 빠르게 튕기면(손을 뗀 빠르기로 예상한 바깥쪽 거리) 짧게 밀어도 빠져요.
    static let flingDistance: CGFloat = 220
    /// (임시) 튕기기로 빼려면 적어도 이만큼은 바깥쪽으로 밀어야 해요 (살짝 건드린 튕김 막기).
    static let flingMinimum: CGFloat = 24
    /// (임시) 안쪽(반대쪽)으로 밀면 손가락의 이만큼만 따라와요 (고무줄).
    static let inwardResistance: CGFloat = 0.2
    /// (임시) 미는 거리 1pt마다 더 기우는 각도 · 최대.
    static let tiltPerPoint: Double = 0.05
    static let maxTilt: Double = 10
    /// (임시) 빼기 확정 뒤 바깥으로 날아가는 시간.
    static let flyOutDuration: Double = 0.22

    /// 날아가기 시작 빠르기 — 스프링 `initialVelocity` 단위(남은 거리 1 = 지금 자리 → 화면 밖 자리, 초당).
    /// 바깥쪽 빠르기 ÷ 남은 거리. 안쪽으로 움직이던 중이면 0 (멈춘 데서 출발).
    /// - Parameters:
    ///   - from: 손을 뗄 때 카드가 옮겨진 거리 (`visualOffset`).
    ///   - velocity: 손을 뗄 때 가로 빠르기 (pt/s).
    ///   - width: 날아갈 끝 거리 (화면 폭 — 끝 자리 = `outward × width`).
    static func flyOutInitialVelocity(column: Column, from: CGFloat, velocity: CGFloat, width: CGFloat) -> Double {
        let remaining = width - from * column.outward
        guard remaining > 1 else { return 0 }
        return Double(max(0, velocity * column.outward) / remaining)
    }

    /// 날아가기 — 출렁임 없는 스프링이 손을 뗀 빠르기에서 이어 가요 (끝은 화면 밖이라 살짝 넘쳐도 안 보여요).
    static func flyOutAnimation(initialVelocity: Double) -> Animation {
        .interpolatingSpring(duration: flyOutDuration, bounce: 0, initialVelocity: initialVelocity)
    }

    /// 카드 열 — Figma 자리에서 화면 가운데보다 왼쪽이면 왼쪽 열.
    static func column(for spot: DishPickerScatter.Spot) -> Column {
        spot.centerXFromMiddle < 0 ? .left : .right
    }

    static func column(at index: Int) -> Column { column(for: DishPickerScatter.spot(index)) }

    /// 손을 뗐을 때 (가로로 정한 끌기).
    static func outcome(column: Column, translation: CGSize, predicted: CGSize? = nil) -> Outcome {
        let outward = translation.width * column.outward
        let predictedOutward = (predicted ?? translation).width * column.outward
        if outward >= removeDistance { return .remove }
        if outward >= flingMinimum, predictedOutward >= flingDistance { return .remove }
        return .springBack
    }

    /// 끄는 동안 카드가 옮겨지는 거리 — 바깥쪽은 손가락 그대로, 안쪽은 `inwardResistance`만큼.
    static func visualOffset(column: Column, dx: CGFloat) -> CGFloat {
        dx * column.outward >= 0 ? dx : dx * inwardResistance
    }

    /// 끄는 동안 더 기우는 각도 (바깥쪽으로 밀수록 그쪽으로).
    static func tilt(offset: CGFloat) -> Double {
        max(-maxTilt, min(maxTilt, Double(offset) * tiltPerPoint))
    }
}


/// "선택한 메뉴 보기"의 흩어 놓은 카드 자리 (Figma `1598:27304`, 순수 계산).
/// Figma 6장 자리(돌린 감싸개 중심, 화면 가운데 x 201 · 위 바 아래 y 118 기준)를 담은 순서대로 쓰고,
/// 7번째부터는 같은 모양을 718pt(세 줄) 아래에 되풀이해요.
enum DishPickerScatter {
    struct Spot: Equatable {
        /// 화면 가운데에서 카드 중심까지 가로 거리.
        let centerXFromMiddle: CGFloat
        /// 스크롤 내용 위 끝(위 바 아래)에서 카드 중심까지.
        let centerY: CGFloat
        let degrees: Double
    }

    /// Figma 자리: 새우볶음밥(분홍) · 카레(노랑) · 오무라이스(하늘) · 형광 모눈 · 오선 · 원고지.
    static let spots: [Spot] = [
        Spot(centerXFromMiddle: -118.18, centerY: 150.27, degrees: -3),
        Spot(centerXFromMiddle: 90.99, centerY: 168.07, degrees: 3),
        Spot(centerXFromMiddle: -95.01, centerY: 385.07, degrees: 3),
        Spot(centerXFromMiddle: 89.99, centerY: 409.07, degrees: -3),
        Spot(centerXFromMiddle: -92.01, centerY: 629.07, degrees: -3),
        Spot(centerXFromMiddle: 102.99, centerY: 645.07, degrees: 3),
    ]
    /// 6장(세 줄)마다 내려가는 거리 — 줄 간격 약 239.4 × 3.
    static let groupHeight: CGFloat = 718

    static func spot(_ index: Int) -> Spot {
        let base = spots[index % spots.count]
        return Spot(centerXFromMiddle: base.centerXFromMiddle,
                    centerY: base.centerY + CGFloat(index / spots.count) * groupHeight,
                    degrees: base.degrees)
    }

    /// 스크롤 내용 높이: 마지막 카드 아래 끝 + 요정 카드(100) + 위아래 20씩 + 여유 20.
    static func contentHeight(count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let lowest = (0..<count).map { spot($0).centerY }.max() ?? 0
        return lowest + DishCard<EmptyView>.size.height / 2 + 160
    }
}

/// 카드 고르기 아래 장식 자리 · 들썩임 값 (미리보기 · 테스트에서 확인해요).
enum DishPickerDecor {
    /// 모눈 종이 그림 크기 = Figma `241:12242` 돌린 감싸개.
    static let gridPaperSize = CGSize(width: 286.246, height: 299.545)
    /// 402폭 Figma 화면에서 보이는 폭 (왼쪽 끝 141.88 → 화면 오른쪽 끝). 이만큼만 화면 안에 들어와요.
    static let gridPaperVisibleWidth: CGFloat = 260.123
    /// Figma 화면(874)에서 종이 위 끝 y.
    static let gridPaperTop: CGFloat = 726.23

    /// 종이 프레임 — 오른쪽 끝 기준. 폭 402에서는 예전 자리(왼쪽 위 141.88, 726.23)와 같아요.
    static func gridPaperFrame(width: CGFloat, bottom: CGFloat) -> CGRect {
        CGRect(
            x: width - gridPaperVisibleWidth,
            y: bottom - 874 + gridPaperTop,
            width: gridPaperSize.width,
            height: gridPaperSize.height
        )
    }

    /// (임시) "말랑하게 출렁" — 물건마다 시간차 · 높이 · 기울기 · 무게(주기 · 감쇠). 사용자 결정 2026-12-12 "하단 그림 들썩이는거 너무 딱딱해."
    /// 담은 카드가 떨어지는 쪽부터: 공책(무거움: 작게 · 느리게 · 덜 출렁) → 연필 · 지우개(가벼움: 크게 · 통통) → 오른쪽 종이.
    /// 값은 휴대폰에서 정해요 (`docs/decisions.md` 미정). 물리는 `DecorJiggle`.
    static let notebookFeel = DecorJiggle.Feel(delay: 0, lift: 12, tilt: -3, response: 0.74, dampingFraction: 0.5)
    static let pencilFeel = DecorJiggle.Feel(delay: 0.02, lift: 30, tilt: 12, response: 0.5, dampingFraction: 0.3)
    static let eraserFeel = DecorJiggle.Feel(delay: 0.04, lift: 26, tilt: -16, response: 0.46, dampingFraction: 0.28)
    static let paperFeel = DecorJiggle.Feel(delay: 0.03, lift: 10, tilt: 2.5, response: 0.67, dampingFraction: 0.45)
    /// (임시) 위 '담은 요리' 버튼의 작은 통 — 숫자가 느는 때(카드가 내려앉는 0.2초 = `lead` 0.1 + 0.1)에 위로 3 · 3° (사용자 결정 2026-12-13 "살짝").
    static let pickedButtonFeel = DecorJiggle.Feel(delay: 0.1, lift: 3, tilt: 3, response: 0.35, dampingFraction: 0.4)

    /// (임시) 아래로 당기라는 화살표 낙서의 위아래 튀기 — 계속 되풀이 (사용자 결정 2026-12-12). 손 움직임 줄이기면 멈춤.
    enum DoodleBounce {
        /// 위로 올라가는 높이.
        static let height: CGFloat = DSSpacing.s2
        /// 내려갔다 올라오는 한 번의 반(한쪽 방향) 시간.
        static let halfPeriod: Double = 0.55
    }
}

private extension View {
    /// 화살표 낙서: 위아래로 계속 튀어요 (`DishPickerDecor.DoodleBounce`). 손 움직임 줄이기면 그대로 멈춰 있어요.
    @ViewBuilder
    func doodleBounce(enabled: Bool) -> some View {
        if enabled {
            phaseAnimator([CGFloat(0), -DishPickerDecor.DoodleBounce.height]) { content, y in
                content.offset(y: y)
            } animation: { _ in
                .easeInOut(duration: DishPickerDecor.DoodleBounce.halfPeriod)
            }
        } else {
            self
        }
    }

    /// 아래 그림 출렁임 모양 (`DecorJiggle.pose`) — 기울인 뒤 위아래로 옮겨요.
    func decorPose(_ pose: DecorPose) -> some View {
        rotationEffect(.degrees(pose.degrees)).offset(y: pose.y)
    }
}

#Preview("Dish Picker") {
    DishPickerView(deck: DishPickerDeck(seed: 1), onCommit: { _ in }, onTypeInstead: { _ in })
}

/// 담은 카드가 아래(공책 쪽)로 떨어지며 사라지는 모습. 손을 뗀 자리(당긴 거리)에서 시작해 `duration` 동안 떨어져요.
/// 여러 장이 겹쳐도 각자 따로 움직여요 (`DishPickerFlights`).
private struct FlyingCard: View {
    static let duration: TimeInterval = 0.2
    /// 떨어지는 거리 · 끝 크기.
    static let fall: CGFloat = 260
    static let endScale: CGFloat = 0.6

    let flight: DishPickerFlights.Flight
    let center: DishPickerView.CarouselSlot
    @State private var fallen = false

    var body: some View {
        let start = flight.startPull
        DishPickerView.card(flight.dish, style: DishPickerView.style(at: flight.style))
            .scaleEffect(fallen ? Self.endScale : 1 - min(start, 300) / 3000)
            .rotationEffect(.degrees(center.degrees))
            .offset(x: center.x, y: center.y + start + (fallen ? Self.fall : 0))
            .opacity(fallen ? 0 : center.opacity)
            .onAppear {
                withAnimation(.easeIn(duration: Self.duration)) { fallen = true }
            }
    }
}
