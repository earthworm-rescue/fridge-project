import SwiftUI
import UIKit
import DesignSystem

/// 요리 추천 → 선택한 메뉴 보기 (사용자 결정 2026-12-12, 명세 4장 · 10-14 · 10-15).
/// Figma: 추천 `식단표/재료추가` `241:11788` → `식단표/재료추가/선택한 메뉴 보기` `1598:27304`.
/// 공책 화면 위를 전체로 덮어요. 추천 화면에선 탭 바가 위에 보이고, 선택한 메뉴 보기에선 탭 바를 숨겨요(Figma에 없음).
///
/// 추천 화면
/// - 좌우로 밀면 카드가 한 장씩 스냅이 걸려 가운데로 와요. 양옆 카드를 눌러도 넘어가요. 끝에서 처음으로 돌아가요.
/// - 가운데 카드를 **밑으로 당기면** 이번 주에 담아요 (누르기로는 담지 않아요). 담은 카드는 목록에서 빠지고,
///   아래 노트 · 연필 · 지우개가 들썩여요. 위 숫자 · 링이 늘어요.
/// - 오른쪽 위 화살표(`arrow_curl`)는 담은 게 없으면 비활성, 하나라도 담으면 "선택한 메뉴 보기"로.
/// - `직접 추가할래요 →`: 담은 요리를 체크와 같은 규칙으로 공책에 옮기고, 공책 새 줄에 바로 써요 (사용자 결정 2026-12-12).
///
/// 선택한 메뉴 보기
/// - 담은 카드를 담은 순서대로 흩어 놓아요 (Figma 자리 6개를 되풀이). 카드를 누르면 빠지고 추천 목록으로 돌아가요(임시).
/// - 왼쪽 위 뒤로: 추천 화면으로 (담은 요리는 그대로). 다 빼면 추천 화면으로 돌아가요(임시).
/// - 오른쪽 위 체크: 담은 요리를 공책에 옮기고 공책으로 (`onCommit`).
struct DishPickerView: View {
    @State var deck: DishPickerDeck
    let onCommit: ([DishCatalog.Dish]) -> Void
    /// `직접 추가할래요 →` — 담은 요리(담은 순서)를 넘겨요. 비어 있을 수도 있어요.
    let onTypeInstead: ([DishCatalog.Dish]) -> Void

    enum Page: Equatable { case recommend, selected }

    @State private var page: Page = .recommend
    /// 끄는 거리 (가로 끌기면 `width`만, 세로면 `height`만).
    @State private var drag: CGSize = .zero
    @State private var axis: DishPickerGesture.Axis?
    /// 밑으로 당겨 담아 떨어지는 중인 카드들 (덱에서는 이미 담았어요). 떨어지는 동안에도 다음 끌기를 받아요.
    @State private var flights = DishPickerFlights()
    /// 담을 때마다 1씩 (카드가 내려앉을 때) — 아래 노트 · 연필 · 지우개 들썩임 신호.
    @State private var bounce = 0
    /// 지금 끌기의 기록 — 시작할 때 가운데 카드를 정해 둬요 (QA 버그 1).
    @State private var dragSession = DishPickerDragSession()
    /// 손가락이 화면에 있는 동안 true (끌기가 취소돼 `onEnded`가 안 오면 정리하려고).
    @GestureState private var dragActive = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Figma 값 (화면 402×874, 위 바 아래 끝 y 118 기준).
    enum Layout {
        /// 위 바 아래 ~ 안내 위 16 (안내 y 134).
        static let guideTop: CGFloat = DSSpacing.s4
        static let guideWidth: CGFloat = 260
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
        /// Figma `244:12851` (2026-12-12 사용자 문구).
        static let guideText = "추천하는 요리들이에요.\n마음에 드는 요리를 담아보세요!"
        /// 선택한 메뉴 보기 요정 카드 (Figma `1598:27304`).
        static let selectedMessage = "와, 맛있겠는데요!\n이 메뉴를 이제 식단표에 옮길게요."
        /// 요정 카드: 화면 좌우 · 아래 20.
        static let fairyInset: CGFloat = DSSpacing.s5
    }

    /// (임시) 위 링 — 담은 수 ÷ 한 장 50줄. 담을수록 늘어요 (Figma 선택한 메뉴 보기 "12" 링과 비슷한 양).
    static func ringFraction(added: Int) -> Double {
        Double(added) / Double(MealPlanStore.maxRowsPerWeek)
    }

    /// 카드 무늬: 보이는 자리 순서대로 7가지를 돌려 써요 (사용자 결정 2026-12-12, "옆 카드는 다른 무늬").
    /// 추천 목록 = `DishPickerDeck.styleIndices` (섞은 자리 순서, 옆 카드 · 끝 넘기 이웃과 겹치면 다음 무늬). 선택한 메뉴 = 담은 순서의 자리.
    static func style(at position: Int) -> DishCardStyle { DishCardStyle.cycling(position) }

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
    }

    // MARK: 위 바

    /// 위 숫자 · 링은 카드가 내려앉을 때 늘어요 (떨어지는 중인 카드는 아직 안 세요).
    private var counter: some View {
        let landed = deck.added.count - flights.flights.count
        return ProgressCounter(count: landed, fraction: Self.ringFraction(added: landed))
            .accessibilityLabel("담은 요리 \(deck.added.count)개")
    }

    // MARK: 추천

    private var recommend: some View {
        VStack(spacing: 0) {
            TopBar {
                counter
                // Figma `Done Button` = `Button/Icon` Accent + `Icon/stroke/arrow_curl` (사용자 결정 8641953).
                // 비활성 모양은 Figma 화면에 없어서 `Button/Icon` Accent 비활성(`1032:1327`, `bg/disabled`)을 써요.
                IconButton(.arrowCurl, label: "담은 요리 보기", style: .accent) { show(.selected) }
                    .disabled(deck.added.isEmpty)
                    .accessibilityHint("담은 요리를 모아 봐요")
            }
            ZStack(alignment: .top) {
                bottomDecor
                Image("meal_picker_arrow_doodle")
                    .resizable()
                    .frame(width: Layout.arrowDoodleSize.width, height: Layout.arrowDoodleSize.height)
                    .padding(.top, Layout.arrowDoodleTop)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                guide
                    .padding(.top, Layout.guideTop)
                cards
                    .padding(.top, Layout.cardTop)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var guide: some View {
        VStack(spacing: Layout.guideSpacing) {
            Text(Layout.guideText)
                .dsFont(DSFont.title)
                .foregroundStyle(DSColor.Primitive.blue900)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: Layout.guideWidth)
            Button { onTypeInstead(deck.added) } label: {
                HStack(spacing: DSSpacing.s1) {
                    Text("직접 추가할래요")
                    // Figma `Icon` `657:22981` (20 칸, 손그림 →). 화면 그림이라 벡터 PDF로 받았어요(틴트: 글자색).
                    Image("meal_picker_arrow_right")
                        .resizable()
                        .renderingMode(.template)
                        .frame(width: DSSize.s5, height: DSSize.s5)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(TextButtonStyle(.filled, size: .medium))
            .accessibilityLabel("직접 추가할래요")
            .accessibilityHint("담은 요리를 공책에 옮기고, 새 줄에 적어요")
        }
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
            if deck.isEmpty {
                Text("추천할 요리를 다 담았어요")
                    .dsFont(DSFont.body)
                    .foregroundStyle(DSColor.Text.secondary)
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
    /// 떨어지며 사라져요. 내려앉으면 노트 · 연필 · 지우개가 들썩이고 위 숫자가 늘어요.
    /// 떨어지는 중에도 다음 당기기를 받아요 — 당길 때마다 한 개씩, 덱 순서대로 (사용자 결정 2026-12-12 "오는 중에도 담기").
    /// - Parameter key: 끌기를 시작할 때 가운데였던 카드 (없으면 지금 가운데 카드). 이미 담았거나 50개를 채웠으면 담지 않아요.
    private func pullAdd(_ key: String? = nil) {
        let startPull = axis == .vertical ? max(drag.height, 0) : 0
        let styles = deck.styleIndices
        var next = deck
        guard let dish = next.pull(lockedKey: key) else {
            settle()
            return
        }
        AccessibilityNotification.Announcement("\(dish.name) 담았어요. 담은 요리 \(next.added.count)개").post()
        guard !reduceMotion else {
            deck = next
            drag = .zero
            axis = nil
            bounce += 1
            return
        }
        withAnimation(snap) {
            deck = next
            drag = .zero
            axis = nil
        }
        let id = flights.launch(dish, style: styles[dish.key] ?? 0, startPull: startPull)
        DispatchQueue.main.asyncAfter(deadline: .now() + FlyingCard.duration) {
            if flights.land(id) { bounce += 1 }
        }
    }

    private func show(_ next: Page) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { page = next }
    }

    // MARK: 아래 장식 (Figma 4-4: 종이 · 연필 · 지우개. 누르는 동작 없음, 담으면 들썩여요)

    private var bottomDecor: some View {
        // 화면 아래 끝 기준 자리 (Figma 화면 874 기준, 아래 끝에서 잰 값). 탭 바가 위에 덮어요.
        // 값은 `get_design_context`의 돌린 감싸개(bbox) 중심 — 메타데이터 x · y는 돌린 꼭짓점이라 쓰지 않아요. 겹침 순서도 Figma대로.
        GeometryReader { proxy in
            let bottom = proxy.size.height
            // 오른쪽 분홍 모눈 종이 `241:12242` (시계 9°): 종이 전체(돌린 감싸개 286.25×299.55)를 벡터 PDF로 받음.
            let paper = DishPickerDecor.gridPaperFrame(width: proxy.size.width, bottom: bottom)
            Image("meal_picker_paper_grid")
                .resizable()
                .frame(width: paper.width, height: paper.height)
                .bounce(bounce, DishPickerDecor.paperBounce, enabled: !reduceMotion)
                .position(x: paper.midX, y: paper.midY)
            // 왼쪽 종이 `241:12196` = `NotebookPaper` Binder, 반시계 15°.
            NotebookPaper(.binder)
                .rotationEffect(.degrees(-15))
                .bounce(bounce, DishPickerDecor.notebookBounce, enabled: !reduceMotion)
                .position(x: 127.94, y: bottom - 26.40)
            // 연필 + 낙서 줄 `241:12091` (시계 150°).
            Image("meal_picker_pencil_doodle")
                .resizable()
                .frame(width: 117.856, height: 156.997)
                .bounce(bounce, DishPickerDecor.pencilBounce, enabled: !reduceMotion)
                .position(x: 81.93, y: bottom - 151.50)
            // 지우개 `241:12101` (반시계 45°).
            StationeryTool(.eraser)
                .rotationEffect(.degrees(-60))
                .bounce(bounce, DishPickerDecor.eraserBounce, enabled: !reduceMotion)
                .position(x: 313.04, y: bottom - 201.87)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 선택한 메뉴 보기

    private var selected: some View {
        VStack(spacing: 0) {
            TopBar {
                // Figma `1598:30619`: `Button/Icon` Style=Muted(`1629:23463`) + `Icon/stroke/arrow_curl_left` 24.
                // DS에 `arrow_curl_left` 그림이 없어 `arrow_curl`을 좌우로 뒤집어 써요 (모양 같음).
                IconButton(.arrowCurl, label: "뒤로", style: .muted, mirrored: true) { show(.recommend) }
                .accessibilityHint("추천 화면으로 돌아가요. 담은 요리는 그대로예요")
            } trailing: {
                counter
                // Figma `Add Button` `1598:27576` = `bg/accent` 40 + 흰 체크.
                IconButton(.check, label: "식단표에 옮기기", style: .accent) { onCommit(deck.added) }
                    .accessibilityHint("담은 요리를 공책에 적어요")
            }
            .zIndex(1)
            GeometryReader { proxy in
                ScrollView {
                    scattered(width: proxy.size.width)
                }
                .scrollIndicators(.hidden)
            }
        }
        .overlay(alignment: .bottom) {
            GuideCard(Layout.selectedMessage) {
                FairyView(mouth: .closed, hopCount: 0)
            }
            .padding(.horizontal, Layout.fairyInset)
            .padding(.bottom, Layout.fairyInset)
            .ignoresSafeArea(.container, edges: .bottom)
        }
    }

    private func scattered(width: CGFloat) -> some View {
        let added = deck.added
        return ZStack {
            ForEach(Array(added.enumerated()), id: \.element.key) { index, dish in
                let spot = DishPickerScatter.spot(index)
                Button {
                    withAnimation(snap) {
                        deck.remove(dish)
                        if deck.added.isEmpty { page = .recommend }
                    }
                    AccessibilityNotification.Announcement("\(dish.name) 뺐어요").post()
                } label: {
                    Self.card(dish, style: Self.style(at: index))
                }
                .buttonStyle(PressDimStyle())
                .rotationEffect(.degrees(spot.degrees))
                // Figma 402폭 가운데 기준으로 잰 자리라 화면 가운데에서 옮겨요.
                .position(x: width / 2 + spot.centerXFromMiddle, y: spot.centerY)
                .accessibilityLabel(dish.name)
                .accessibilityHint("눌러서 빼요")
            }
        }
        .frame(width: width, height: DishPickerScatter.contentHeight(count: added.count))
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

    /// (임시) 들썩임 한 번: `delay` 뒤 `height`만큼 위로 튀었다가, 그 1/3만큼 한 번 더 튀고 멈춰요. 기울기도 살짝.
    struct Bounce: Equatable {
        let delay: Double
        let height: CGFloat
        let degrees: Double
        /// 한 번 들썩이는 전체 시간.
        static let duration: Double = 0.5
    }

    /// 담은 카드가 떨어지는 쪽부터: 노트 → 연필 → 지우개 → 오른쪽 종이.
    static let notebookBounce = Bounce(delay: 0, height: 14, degrees: -2)
    static let pencilBounce = Bounce(delay: 0.05, height: 18, degrees: 6)
    static let eraserBounce = Bounce(delay: 0.1, height: 16, degrees: -8)
    static let paperBounce = Bounce(delay: 0.08, height: 10, degrees: 1.5)

    /// 들썩임 키프레임. 마지막 칸은 정해진 시간 끝에 **정확히 0**에 닿는 `CubicKeyframe`이에요
    /// (예전 `SpringKeyframe(.smooth)`는 시간 안에 다 못 가서 1–3pt 위에 멈췄어요 — QA 버그 2).
    @KeyframesBuilder<BounceValue>
    static func keyframes(_ bounce: Bounce) -> some Keyframes<BounceValue> {
        let d = Bounce.duration
        // 0초짜리 키프레임은 값이 NaN이 되어 그림이 사라져요 — 기다림은 아주 짧아도 0보다 크게.
        KeyframeTrack(\.y) {
            LinearKeyframe(0, duration: max(bounce.delay, 0.01))
            SpringKeyframe(-bounce.height, duration: d * 0.3, spring: .snappy)
            SpringKeyframe(0, duration: d * 0.25, spring: .bouncy)
            SpringKeyframe(-bounce.height / 3, duration: d * 0.2, spring: .snappy)
            CubicKeyframe(0, duration: d * 0.25)
        }
        KeyframeTrack(\.degrees) {
            LinearKeyframe(0, duration: max(bounce.delay, 0.01))
            SpringKeyframe(bounce.degrees, duration: d * 0.3, spring: .snappy)
            SpringKeyframe(-bounce.degrees / 2, duration: d * 0.35, spring: .bouncy)
            CubicKeyframe(0, duration: d * 0.35)
        }
    }
}

struct BounceValue: Equatable {
    var y: CGFloat = 0
    var degrees: Double = 0
}

private extension View {
    /// 담을 때(`trigger`가 바뀔 때)마다 한 번 들썩여요. 손 움직임 줄이기면 안 움직여요.
    @ViewBuilder
    func bounce(_ trigger: Int, _ bounce: DishPickerDecor.Bounce, enabled: Bool) -> some View {
        if enabled {
            keyframeAnimator(initialValue: BounceValue(), trigger: trigger) { content, value in
                content
                    .rotationEffect(.degrees(value.degrees))
                    .offset(y: value.y)
            } keyframes: { _ in
                DishPickerDecor.keyframes(bounce)
            }
        } else {
            self
        }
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
