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
/// - 위 숫자(Progress Counter): 1개 이상 담았으면 누르면 "선택한 메뉴 보기"로, 0개면 반응 없음 (사용자 결정 2026-12-12 휴대폰 피드백).
///   설치 후 처음 담으면 숫자 아래에 툴팁 "담은 요리는 여기서 볼 수 있어요!"가 한 번 떠요 (사용자 동작으로만 사라져요).
/// - 오른쪽 위 화살표(`arrow_curl`)는 언제나 켜져 있어요: 담은 요리를 체크와 같은 길(`onCommit`)로 공책에 옮기고 바로 공책으로.
///   하나도 안 담았으면 그냥 공책으로 (사용자 결정 2026-12-12 "공책에 옮기고 이동").
/// - 아래로 당기라는 화살표 낙서는 위아래로 계속 튀어요(임시). 손 움직임 줄이기면 멈춰 있어요.
/// - `직접 써서 추가할래요 →`: 담은 요리를 체크와 같은 규칙으로 공책에 옮기고, 공책 새 줄에 바로 써요 (사용자 결정 2026-12-12).
///
/// 선택한 메뉴 보기
/// - 담은 카드를 담은 순서대로 흩어 놓아요 (Figma 자리 6개를 되풀이). 카드를 누르면 빠지고 추천 목록으로 돌아가요(임시).
/// - 왼쪽 위 뒤로: 추천 화면으로 (담은 요리는 그대로). 다 빼면 추천 화면으로 돌아가요(임시).
/// - 오른쪽 위 체크: 담은 요리를 공책에 옮기고 공책으로 (`onCommit`).
struct DishPickerView: View {
    @State var deck: DishPickerDeck
    /// 담은 요리(담은 순서, 비어 있을 수도 있어요)를 공책에 옮기고 공책으로 — 선택한 메뉴 보기 체크 · 추천 화면 화살표가 같이 써요.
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
    /// 담을 때마다 1씩 (카드가 내려앉을 때) — 아래 노트 · 연필 · 지우개 들썩임 신호.
    @State private var bounce = 0
    /// 지금 끌기의 기록 — 시작할 때 가운데 카드를 정해 둬요 (QA 버그 1).
    @State private var dragSession = DishPickerDragSession()
    /// 처음 담았을 때 숫자 아래 툴팁 (설치 후 한 번, `DishPickerAddTooltipRecord`).
    @State private var showsAddTooltip = false
    /// 처음 담은 카드가 내려앉을 때 툴팁을 띄우려고 기억해 둔 떨어지는 카드 번호.
    @State private var tooltipFlight: Int?
    /// 손가락이 화면에 있는 동안 true (끌기가 취소돼 `onEnded`가 안 오면 정리하려고).
    @GestureState private var dragActive = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        /// 첫 담기 툴팁: 위 끝은 숫자 아래 끝에서 4 (식단표 `+` 툴팁과 같은 틈).
        static let addTooltipTop: CGFloat = DSSpacing.s2 + DSSize.s10 + DSSpacing.s1
        /// 첫 담기 툴팁 오른쪽 끝 ~ 화면 오른쪽: 꼬리 끝(오른쪽 꼬리)이 숫자 가운데를 가리키게 —
        /// 화면 오른쪽 ~ 숫자 가운데(위 바 안쪽 24 + 화살표 40 + 간격 8 + 숫자 반 20 = 92) − 말풍선 오른쪽 ~ 꼬리 끝(24 + 8) = 60.
        @MainActor static var addTooltipTrailing: CGFloat { DSSpacing.s6 + DSSize.s10 + DSSpacing.s2 + DSSize.s10 / 2
            - Tooltip.arrowInset - Tooltip.arrowSize.width / 2 }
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

    /// 위 숫자를 누르면 "선택한 메뉴 보기"로 가요 — 1개 이상 담았을 때만 (0개면 반응 없음).
    static func counterOpensSelected(added: Int) -> Bool { added > 0 }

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
    /// 추천 화면에선 눌러서 "선택한 메뉴 보기"로 (1개 이상일 때). 누르는 영역은 그리는 원(40) 사방 2씩 넓혀 44.
    @ViewBuilder
    private func counter(tappable: Bool) -> some View {
        let landed = deck.added.count - flights.flights.count
        let display = ProgressCounter(count: landed, fraction: Self.ringFraction(added: landed))
        let label = "담은 요리 \(deck.added.count)개"
        if tappable {
            let enabled = Self.counterOpensSelected(added: deck.added.count)
            Button { show(.selected) } label: { display }
                .buttonStyle(PressDimStyle())
                .contentShape(Rectangle().inset(by: -IconButtonStyle.accentHitOutset))
                .disabled(!enabled)
                .accessibilityLabel(label)
                .accessibilityHint(enabled ? "눌러서 담은 요리를 모아 봐요" : "")
        } else {
            display.accessibilityLabel(label)
        }
    }

    // MARK: 추천

    private var recommend: some View {
        VStack(spacing: 0) {
            TopBar {
                counter(tappable: true)
                // Figma `Done Button` = `Button/Icon` Accent + `Icon/stroke/arrow_curl` (사용자 결정 8641953).
                // 언제나 켜져 있어요 — 체크와 같은 길로 담은 요리를 옮기고 바로 공책으로 (사용자 결정 2026-12-12 휴대폰 피드백).
                IconButton(.arrowCurl, label: "식단표로 가기", style: .accent) {
                    showsAddTooltip = false
                    onCommit(deck.added)
                }
                .accessibilityHint(deck.added.isEmpty ? "식단표 공책으로 가요" : "담은 요리를 공책에 옮기고 식단표로 가요")
            }
            // 겹침 순서(아래 → 위): 화살표 낙서 · 안내 · 카드 · 아래 그림. 당긴 · 떨어지는 카드는 공책 · 연필 · 지우개 뒤로 들어가요
            // (사용자 결정 2026-12-12). 쉴 때 카드와 아래 그림은 겹치지 않아요.
            ZStack(alignment: .top) {
                Image("meal_picker_arrow_doodle")
                    .resizable()
                    .frame(width: Layout.arrowDoodleSize.width, height: Layout.arrowDoodleSize.height)
                    .doodleBounce(enabled: !reduceMotion)
                    .padding(.top, Layout.arrowDoodleTop)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                guide
                    .padding(.top, Layout.guideTop)
                cards
                    .padding(.top, Layout.cardTop)
                bottomDecor
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .overlay(alignment: .topTrailing) { addTooltip }
    }

    /// 처음 담았을 때 숫자 아래 툴팁 — 공통 규칙: 시간으로 안 사라지고 사용자 동작(누르기 · 끌기 · 화면 바꾸기)으로만.
    @ViewBuilder
    private var addTooltip: some View {
        if showsAddTooltip {
            Tooltip(DishPickerAddTooltipRecord.message, icon: DSIcon.kitchenGloves.image,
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
            Text(Layout.guideText)
                .dsFont(DSFont.title)
                .foregroundStyle(DSColor.Primitive.blue900)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: Layout.guideWidth)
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
        // 설치 후 처음 담으면 숫자 아래 툴팁 (한 번만 — 기록은 지금, 보이는 건 카드가 내려앉아 숫자가 늘 때).
        let firstAdd = DishPickerAddTooltipRecord().consume()
        let tip = firstAdd ? " \(DishPickerAddTooltipRecord.message)" : ""
        AccessibilityNotification.Announcement("\(dish.name) 담았어요. 담은 요리 \(next.added.count)개.\(tip)").post()
        guard !reduceMotion else {
            deck = next
            drag = .zero
            axis = nil
            bounce += 1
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
        DispatchQueue.main.asyncAfter(deadline: .now() + FlyingCard.duration) {
            guard flights.land(id) else { return }
            bounce += 1
            if tooltipFlight == id {
                tooltipFlight = nil
                // 그 사이 다른 동작(넘기기 · 화면 바꾸기)을 했어도 한 번은 보여 줘요 — 다음 동작에 사라져요.
                if page == .recommend { withAnimation(tooltipFade) { showsAddTooltip = true } }
            }
        }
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
                counter(tappable: false)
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

    /// (임시) 들썩임 한 번: `delay` 뒤 `height`만큼 위로 튀었다가(빠르게 올라가 꼭대기에서 느려짐), 떨어지고(점점 빨라짐),
    /// `reboundScale` · `secondReboundScale`만큼 두 번 더 작게 튀고 멈춰요. 기울기도 같이 흔들려요.
    /// 사용자 결정 2026-12-12 "더 세게, 바운싱 + 이징" — 값은 휴대폰에서 정해요 (`docs/decisions.md` 미정).
    struct Bounce: Equatable {
        let delay: Double
        let height: CGFloat
        let degrees: Double
        /// 한 번 들썩이는 전체 시간 (예전 0.5).
        static let duration: Double = 0.7
        /// 첫 번째 · 두 번째 되튐 높이 (첫 높이에 곱해요).
        static let reboundScale: CGFloat = 0.35
        static let secondReboundScale: CGFloat = 0.1
        /// 구간 시간 비율 (합 1): 올라감 · 떨어짐 · 되튐 위 · 되튐 아래 · 두 번째 되튐 위 · 멈춤.
        static let phases: [Double] = [0.22, 0.18, 0.16, 0.14, 0.14, 0.16]
    }

    /// 담은 카드가 떨어지는 쪽부터: 노트 → 연필 → 지우개 → 오른쪽 종이. (예전 14 · −2° / 18 · 6° / 16 · −8° / 10 · 1.5°)
    static let notebookBounce = Bounce(delay: 0, height: 24, degrees: -4)
    static let pencilBounce = Bounce(delay: 0.05, height: 32, degrees: 10)
    static let eraserBounce = Bounce(delay: 0.1, height: 28, degrees: -14)
    static let paperBounce = Bounce(delay: 0.08, height: 16, degrees: 3)

    /// (임시) 아래로 당기라는 화살표 낙서의 위아래 튀기 — 계속 되풀이 (사용자 결정 2026-12-12). 손 움직임 줄이기면 멈춤.
    enum DoodleBounce {
        /// 위로 올라가는 높이.
        static let height: CGFloat = DSSpacing.s2
        /// 내려갔다 올라오는 한 번의 반(한쪽 방향) 시간.
        static let halfPeriod: Double = 0.55
    }

    /// 들썩임 키프레임. 높이는 `CubicKeyframe`으로 꼭대기에서 속도 0 — 빠르게 올라가 꼭대기에서 느려지고, 떨어질 땐 점점 빨라져요
    /// (중력 느낌). 스프링 키프레임은 짧은 구간 안에 꼭대기까지 다 못 가서 쓰지 않아요. 마지막 칸은 정해진 시간 끝에 **정확히 0**에 닿는 `CubicKeyframe`이에요
    /// (예전 `SpringKeyframe(.smooth)`는 시간 안에 다 못 가서 1–3pt 위에 멈췄어요 — QA 버그 2).
    @KeyframesBuilder<BounceValue>
    static func keyframes(_ bounce: Bounce) -> some Keyframes<BounceValue> {
        let d = Bounce.duration
        let p = Bounce.phases
        let h = bounce.height
        // 0초짜리 키프레임은 값이 NaN이 되어 그림이 사라져요 — 기다림은 아주 짧아도 0보다 크게.
        KeyframeTrack(\.y) {
            LinearKeyframe(0, duration: max(bounce.delay, 0.01))
            // 꼭대기는 속도 0(올라가며 느려지고, 떨어질 땐 0에서 빨라져요). 바닥 속도는 곡선이 정해요(튕기는 느낌).
            CubicKeyframe(-h, duration: d * p[0], endVelocity: 0)
            CubicKeyframe(0, duration: d * p[1], startVelocity: 0)
            CubicKeyframe(-h * Bounce.reboundScale, duration: d * p[2], endVelocity: 0)
            CubicKeyframe(0, duration: d * p[3], startVelocity: 0)
            CubicKeyframe(-h * Bounce.secondReboundScale, duration: d * p[4], endVelocity: 0)
            CubicKeyframe(0, duration: d * p[5], startVelocity: 0, endVelocity: 0)
        }
        KeyframeTrack(\.degrees) {
            LinearKeyframe(0, duration: max(bounce.delay, 0.01))
            SpringKeyframe(bounce.degrees, duration: d * (p[0] + p[1]), spring: .snappy)
            SpringKeyframe(-bounce.degrees * Double(Bounce.reboundScale), duration: d * (p[2] + p[3]), spring: .bouncy)
            CubicKeyframe(0, duration: d * (p[4] + p[5]))
        }
    }
}

struct BounceValue: Equatable {
    var y: CGFloat = 0
    var degrees: Double = 0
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
