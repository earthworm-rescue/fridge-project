import SwiftUI
import UIKit
import DesignSystem

/// 요리 카드 고르기 (Figma `식단표/재료추가` `241:11788`, 명세 4장 · 10-14 · 10-15, 3단계).
/// 공책 화면 위를 전체로 덮어요. 탭 바는 앱 틀(`RootView`)이 그 위에 그려서 그대로 보여요.
/// - 가운데 카드를 누르거나 아래로 끌어 내리면 그 요리가 이번 주 장 맨 아래에 요일 없이 들어가고, 위 카운터가 +1.
/// - 카운터 링 = 메인 카운터와 같은 이번 주 진행률(다 만든 ÷ 적은, 빈 줄 뺌). 넣으면 적은 수가 늘어 링이 줄어요.
/// - 좌우로 밀거나 양옆 카드를 누르면 이전 · 다음 카드. 끝에서 처음으로 돌아가요.
/// - 체크 버튼 = 닫고 공책으로. `직접 추가할래요 →` = 닫고 공책 새 줄에 쓰기.
/// 넣기 · 닫기 · 토스트는 공책 화면(`MealPlanView`)이 맡아요 (`onAdd`가 넣었으면 true).
struct DishPickerView: View {
    @State var deck: DishPickerDeck
    /// 이 화면을 연 뒤 넣은 요리 수 (10-15 "위 숫자 = 이 화면에서 넣은 수").
    let addedCount: Int
    /// 이번 주 카운터 (메인 `Filled` 카운터와 같은 값) — 링 진행률에 써요. 넣을 때마다 바깥에서 새 값이 와요.
    let weekCounter: MealPlanStore.Counter
    let onAdd: (DishCatalog.Dish) -> Bool
    let onDone: () -> Void
    let onTypeInstead: () -> Void

    @State private var drag: CGSize = .zero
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
        /// 양옆 카드: 가운데 카드 중심(201, 421)에서 옮긴 거리 · 기울기.
        /// Figma `get_design_context`의 돌린 카드 감싸개(bbox): 왼쪽 `254:13893` (−165.87, 319.10) 253.75×277.79 → 중심 (−39.0, 458.0),
        /// 오른쪽 `254:13853` (315.42, 320.31) 251.15×277.37 → 중심 (441.0, 459.0). 메타데이터 x · y(372.5, 320.3 / −165.9, 370.9)는
        /// 돌린 카드의 왼쪽 위 꼭짓점이라 달라 보였어요 — 회전 때문(그림이 맞음).
        /// 기울기: 왼쪽 반시계 15° · 오른쪽 시계 14° (SwiftUI는 시계가 +).
        static let leftCard = (offset: CGSize(width: -240, height: 37), degrees: -15.0)
        static let rightCard = (offset: CGSize(width: 240, height: 38), degrees: 14.0)
        /// 화살표 낙서 `254:14352`: 그림 왼쪽 위 (186, 556) 30.4×107.1 → 위 바 아래(118)에서 438.
        static let arrowDoodleTop: CGFloat = 438
        static let arrowDoodleSize = CGSize(width: 30.395, height: 107.116)
        static let guideText = "마음에 드는 음식을 밑으로 당겨서\n이번주 요리로 추가해보세요!"
    }

    /// 카운터 링 진행률 — 메인 카운터와 같은 계산(다 만든 ÷ 적은, 적은 게 0이면 0 = 숨김).
    static func ringFraction(_ counter: MealPlanStore.Counter) -> Double {
        ProgressCounter.fraction(done: counter.done, total: counter.total)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                ProgressCounter(count: addedCount, fraction: Self.ringFraction(weekCounter))
                    .accessibilityLabel("이번에 넣은 요리 \(addedCount)개")
                // Figma `Done Button` `1575:25033` = `Button/Icon` Style=Accent 인스턴스(안쪽 `1035:1466` = Accent 변형) + 흰 체크.
                IconButton(.check, label: "다 골랐어요", style: .accent, action: onDone)
                    .accessibilityHint("공책으로 돌아가요")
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
        .background(DSColor.Background.default.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityElement(children: .contain)
    }

    // MARK: 안내

    private var guide: some View {
        VStack(spacing: Layout.guideSpacing) {
            Text(Layout.guideText)
                .dsFont(DSFont.title)
                .foregroundStyle(DSColor.Primitive.blue900)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: Layout.guideWidth)
            Button(action: onTypeInstead) {
                HStack(spacing: DSSpacing.s1) {
                    Text("직접 추가할래요")
                    // Figma `Icon` `657:22981` (20 칸, 손그림 →). Icon/stroke 컴포넌트가 아니라 화면 그림이라 벡터 PDF로 받았어요(틴트: 글자색).
                    Image("meal_picker_arrow_right")
                        .resizable()
                        .renderingMode(.template)
                        .frame(width: DSSize.s5, height: DSSize.s5)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(TextButtonStyle(.filled, size: .medium))
            .accessibilityLabel("직접 추가할래요")
            .accessibilityHint("공책으로 돌아가 새 줄에 적어요")
        }
    }

    // MARK: 카드

    private var cards: some View {
        ZStack {
            sideCard(offset: -1, layout: Layout.leftCard)
            sideCard(offset: 1, layout: Layout.rightCard)
            if let dish = deck.current {
                card(dish)
                    .offset(drag)
                    .rotationEffect(.degrees(Double(drag.width) / 20))
                    // 누르기 · 끌기를 손가락마다 받아요 (손 뗄 때마다 한 번 판정 — 아주 빠른 연속 누르기도 하나도 안 빠져요).
                    .overlay {
                        DishCardTouchSurface(onChange: dragChanged, onEnd: { touchEnded($0, dish: dish) })
                            .accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(dish.name) 추가")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { add(dish) }
                    // 좌우 넘김은 조정 가능 요소로 (명세 6장): 위로 쓸기 = 다음, 아래로 = 이전.
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: move(1)
                        case .decrement: move(-1)
                        @unknown default: break
                        }
                    }
                    .id(deck.index)
            }
        }
        .frame(width: DishCard<EmptyView>.size.width, height: DishCard<EmptyView>.size.height)
    }

    private func sideCard(offset: Int, layout: (offset: CGSize, degrees: Double)) -> some View {
        Group {
            if let dish = deck.dish(at: offset) {
                card(dish)
                    .rotationEffect(.degrees(layout.degrees))
                    .offset(layout.offset)
                    .onTapGesture { move(offset) }
                    .accessibilityHidden(true)
            }
        }
    }

    /// 카드 하나: 이름 · 색, 그림 자리(121×142)는 요리 키와 같은 이름의 에셋이 있을 때만 채워요 (사용자 결정 B: 그림 없이 이름 · 색).
    private func card(_ dish: DishCatalog.Dish) -> some View {
        DishCard(dish.name, color: dish.cardColor.dishCardColor) {
            if let image = Self.illustration(for: dish) {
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

    /// 끄는 손가락을 따라 카드가 움직여요. 누르기 범위 안 작은 떨림은 그대로 두고, 위로는 안 올라가요.
    private func dragChanged(_ t: CGSize) {
        guard abs(t.width) > DishPickerGesture.tapSlop || abs(t.height) > DishPickerGesture.tapSlop else {
            if drag != .zero { drag = .zero }
            return
        }
        drag = CGSize(width: t.width, height: max(0, t.height))
    }

    /// 손가락 하나를 뗐어요 — 기다림 · 잠금 없이 바로 판정해요.
    private func touchEnded(_ translation: CGSize, dish: DishCatalog.Dish) {
        switch DishPickerGesture.outcome(translation: translation) {
        case .add: add(deck.current ?? dish)
        case .next: move(1)
        case .previous: move(-1)
        case .none: break
        }
        if drag != .zero {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { drag = .zero }
        }
    }

    private func move(_ step: Int) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            deck.move(by: step)
            drag = .zero
        }
        if let dish = deck.current {
            AccessibilityNotification.Announcement(dish.name).post()
        }
    }

    private func add(_ dish: DishCatalog.Dish) {
        guard onAdd(dish) else { return }
        // 카운터가 바뀌었음을 알려요 (넣은 뒤 수 = 지금 수 + 1).
        AccessibilityNotification.Announcement("\(dish.name) 추가했어요. 이번에 넣은 요리 \(addedCount + 1)개").post()
    }

    // MARK: 아래 장식 (Figma 4-4: 종이 · 연필 · 지우개. 누르는 동작 없음)

    private var bottomDecor: some View {
        // 화면 아래 끝 기준 자리 (Figma 화면 874 기준, 아래 끝에서 잰 값). 탭 바가 위에 덮어요.
        // 값은 `get_design_context`의 돌린 감싸개(bbox) 중심 — 메타데이터 x · y는 돌린 꼭짓점이라 쓰지 않아요. 겹침 순서도 Figma대로.
        GeometryReader { proxy in
            let bottom = proxy.size.height
            // 오른쪽 분홍 모눈 종이 `241:12242` (시계 9°): 종이 전체(돌린 감싸개 286.25×299.55)를 벡터 PDF로 받음.
            // 화면 오른쪽 끝 기준 — 오른쪽 26pt · 아래쪽은 화면 밖으로 나가요. 폭이 넓은 폰에서도 오른쪽 틈이 없어요.
            let paper = DishPickerDecor.gridPaperFrame(width: proxy.size.width, bottom: bottom)
            Image("meal_picker_paper_grid")
                .resizable()
                .frame(width: paper.width, height: paper.height)
                .position(x: paper.midX, y: paper.midY)
            // 왼쪽 종이 `241:12196` = `NotebookPaper` Binder, 반시계 15°: 감싸개 (−26, 688) 307.88×319.19 → 중심 (127.94, 847.60).
            NotebookPaper(.binder)
                .rotationEffect(.degrees(-15))
                .position(x: 127.94, y: bottom - 26.40)
            // 연필 + 낙서 줄 `241:12091` (시계 150°): 연필과 낙서 줄이 한 그림이라 노드째 벡터 PDF로 받음 —
            // 117.86×157.00, 왼쪽 위 (23, 644) (Figma 화면 그림과 맞춰 찾은 자리) → 중심 (81.93, 722.50).
            Image("meal_picker_pencil_doodle")
                .resizable()
                .frame(width: 117.856, height: 156.997)
                .position(x: 81.93, y: bottom - 151.50)
            // 지우개 `241:12101`: 60.5×33 그림을 반시계 45° — 감싸개 (278.39, 639.36) 66.11 → 그림 중심 (311.45, 672.42).
            // DS 그림은 틀 안에서 이미 시계 15° · 중심이 틀 가운데에서 (−1.05, −1.23)이라, 틀을 −60° 돌리고 틀 중심을 (313.04, 672.13)에 둬요.
            StationeryTool(.eraser)
                .rotationEffect(.degrees(-60))
                .position(x: 313.04, y: bottom - 201.87)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 카드 고르기 아래 장식 자리 계산 (미리보기 · 테스트에서 프레임을 확인해요).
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
}

extension DishCatalog.CardColor {
    /// 카탈로그 색 → DS `DishCard` 색 (분홍 · 노랑 · 하늘).
    var dishCardColor: DishCardColor {
        switch self {
        case .pink: .pink
        case .yellow: .yellow
        case .cyan: .sky
        }
    }
}

#Preview("Dish Picker") {
    DishPickerView(deck: DishPickerDeck(seed: 1), addedCount: 2, weekCounter: .init(done: 2, total: 5), onAdd: { _ in true }, onDone: {}, onTypeInstead: {})
}
