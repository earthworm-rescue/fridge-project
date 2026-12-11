import SwiftUI
import UIKit
import DesignSystem

/// 요리 카드 고르기 (Figma `식단표/재료추가` `241:11788`, 명세 4장 · 10-14 · 10-15, 3단계).
/// 공책 화면 위를 전체로 덮어요. 탭 바는 앱 틀(`RootView`)이 그 위에 그려서 그대로 보여요.
/// - 가운데 카드를 누르거나 아래로 끌어 내리면 그 요리가 이번 주 장 맨 아래에 요일 없이 들어가고, 위 카운터가 +1.
/// - 좌우로 밀거나 양옆 카드를 누르면 이전 · 다음 카드. 끝에서 처음으로 돌아가요.
/// - 체크 버튼 = 닫고 공책으로. `직접 추가할래요 →` = 닫고 공책 새 줄에 쓰기.
/// 넣기 · 닫기 · 토스트는 공책 화면(`MealPlanView`)이 맡아요 (`onAdd`가 넣었으면 true).
struct DishPickerView: View {
    @State var deck: DishPickerDeck
    /// 이 화면을 연 뒤 넣은 요리 수 (10-15 "위 숫자 = 이 화면에서 넣은 수").
    let addedCount: Int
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
        /// 양옆 카드: 가운데 카드 중심에서 옮긴 거리 · 기울기 (Figma 왼쪽 bbox 중심 (−39, 510) · 15°, 오른쪽 · −14°: 화면 그림에서 왼쪽 끝 x 318 → 중심에서 +242 (메타데이터 bbox 372와 54 달라요 — 그림을 따름).
        /// Figma 회전은 반시계가 +라서 SwiftUI(시계가 +)에선 부호를 바꿔요.
        static let leftCard = (offset: CGSize(width: -240, height: 89), degrees: -15.0)
        static let rightCard = (offset: CGSize(width: 242, height: 38), degrees: 14.0)
        /// 이만큼 밀면 넘기기 · 끌어 내리면 넣기.
        static let swipeDistance: CGFloat = 60
        static let pullDistance: CGFloat = 80
        static let guideText = "마음에 드는 음식을 밑으로 당겨서\n이번주 요리로 추가해보세요!"
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                ProgressCounter(count: addedCount)
                    .accessibilityLabel("이번에 넣은 요리 \(addedCount)개")
                IconButton(.check, label: "다 골랐어요", style: .accent, action: onDone)
                    .accessibilityHint("공책으로 돌아가요")
            }
            ZStack(alignment: .top) {
                bottomDecor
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
                    // Figma 화살표(20 칸 안 12×8.4)는 DS 아이콘에 없어 SF Symbol로 대신해요 (디자인에 알림).
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .bold))
                        .frame(width: DSSize.s5, height: DSSize.s5)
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
                    .contentShape(Rectangle())
                    .onTapGesture { add(dish) }
                    .gesture(dragGesture(dish))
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

    private func dragGesture(_ dish: DishCatalog.Dish) -> some Gesture {
        DragGesture(minimumDistance: DSSpacing.s2)
            .onChanged { value in
                // 위로는 안 올라가요 (아래로 당기기 · 좌우 넘기기만).
                drag = CGSize(width: value.translation.width, height: max(0, value.translation.height))
            }
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                if abs(dx) > abs(dy), abs(dx) > Layout.swipeDistance {
                    move(dx < 0 ? 1 : -1)
                } else if dy > Layout.pullDistance {
                    add(dish)
                }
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
        // 화살표 낙서 · 오른쪽 분홍 모눈 종이 · 연필 낙서 줄은 DS에 그림이 없어 넣지 않았어요 (그림을 그리거나 내보내지 않는다는 결정).
        GeometryReader { proxy in
            let bottom = proxy.size.height
            NotebookPaper(.binder)
                .rotationEffect(.degrees(-15))
                .position(x: 128, y: bottom + 38)      // Figma 종이 중심 (128, 912)
            StationeryTool(.pencil)
                .rotationEffect(.degrees(180))
                .position(x: 92, y: bottom - 160)      // Figma 연필 (55–125, 655–760)
            StationeryTool(.eraser)
                .rotationEffect(.degrees(-60))         // Figma 지우개는 45° 반시계 (DS 그림은 이미 15° 시계)
                .position(x: 311, y: bottom - 159)     // Figma 지우개 틀 중심 (311, 715)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
    DishPickerView(deck: DishPickerDeck(seed: 1), addedCount: 2, onAdd: { _ in true }, onDone: {}, onTypeInstead: {})
}
