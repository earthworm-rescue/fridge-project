import SwiftUI
import DesignSystem

/// 주방 메인 (`599:20030`) — 옆으로 미는 부엌 그림 + 안내 카드. 탭 바는 바깥(`RootView`)이 얹어요.
struct KitchenMainView: View {
    var showHitAreas = false
    let onSelect: (KitchenDestination) -> Void

    /// 안내 카드 (`599:20736`) 크기 · 위치. 화면 아래 끝에서 20pt 위, 높이 184.
    private static let cardHeight: CGFloat = 184
    private static let cardBottomInset: CGFloat = DSSpacing.s5
    /// 그림 아래 끝과 안내 카드 사이.
    private static let illustrationGap: CGFloat = DSSpacing.s5

    var body: some View {
        GeometryReader { geo in
            let screenHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let cardTop = screenHeight - Self.cardBottomInset - Self.cardHeight
            // 그림 아래 끝을 안내 카드 위 20pt에 맞춰요. 낮은 기기에서는 그림 위쪽이 화면 밖으로 나가요 (임시).
            let illustrationTop = cardTop - Self.illustrationGap - KitchenHitMap.illustrationSize.height

            ZStack(alignment: .topLeading) {
                DSColor.Primitive.orange100

                ScrollView(.horizontal) {
                    KitchenIllustration(showHitAreas: showHitAreas) { area in
                        onSelect(area.destination)
                    }
                }
                .scrollIndicators(.hidden)
                .frame(height: KitchenHitMap.illustrationSize.height)
                .offset(y: illustrationTop)
                .accessibilityHidden(true)

                accessibilityButtons
                    .frame(width: geo.size.width, height: KitchenHitMap.illustrationSize.height)
                    .offset(y: illustrationTop)

                GuideCard()
                    .padding(.horizontal, DSSpacing.s5)
                    .frame(width: geo.size.width, height: Self.cardHeight, alignment: .top)
                    .offset(y: cardTop)
            }
            .frame(width: geo.size.width, height: screenHeight, alignment: .topLeading)
        }
        .ignoresSafeArea()
    }

    /// VoiceOver 전용 버튼 5개 (기능 명세 4-2 + 장바구니 결정). 그림을 밀어도 항상 다 있어요.
    /// 화면에는 안 보이고 손가락 터치도 받지 않아요 — 실제 누르기는 그림 위 버튼이 해요.
    private var accessibilityButtons: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement(children: .contain)
            .accessibilityChildren {
                VStack(spacing: 0) {
                    ForEach(KitchenAccessibilityItem.all, id: \.label) { item in
                        Button(item.label) { onSelect(item.destination) }
                            .accessibilityHint(item.hint)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
    }
}

/// VoiceOver 버튼 순서 · 라벨 (임시 라벨 — 기능 명세 4-2).
struct KitchenAccessibilityItem {
    let label: String
    let hint: String
    let destination: KitchenDestination

    static let all: [KitchenAccessibilityItem] = [
        .init(label: "냉장고 냉장칸", hint: "재료를 보려면 두 번 탭하세요", destination: .space(.fridge)),
        .init(label: "냉장고 냉동칸", hint: "재료를 보려면 두 번 탭하세요", destination: .space(.freezer)),
        .init(label: "실온 찬장", hint: "재료를 보려면 두 번 탭하세요", destination: .space(.pantry)),
        .init(label: "양념 선반", hint: "재료를 보려면 두 번 탭하세요", destination: .space(.seasoning)),
        .init(label: "장바구니", hint: "장보기 탭으로 가려면 두 번 탭하세요", destination: .shopping),
    ]
}

/// 안내 카드 (`Sheet` `599:20736`). 1차는 흰 배경 + 옅은 그림자 (임시 — Glass 효과 대신).
private struct GuideCard: View {
    var body: some View {
        VStack(spacing: DSSpacing.s2) {
            Image("guide_card_icon")
                .resizable()
                .frame(width: DSSize.s9, height: DSSize.s9)
                .accessibilityHidden(true)
            Text("재료가 있는 곳을 눌러 무엇이 있는지 볼까요?")
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(DSSpacing.s5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(DSColor.Background.default)
                .shadow(color: DSColor.Shadow.neutral.opacity(0.5), radius: DSSpacing.s3, y: DSSpacing.s1)
        }
    }
}

/// 식단표 · 장보기 자리 화면 (임시 — 기능 명세 3-6).
struct ComingSoonView: View {
    let icon: String

    var body: some View {
        VStack(spacing: DSSpacing.s4) {
            Image(icon)
                .resizable()
                .frame(width: DSSize.s16, height: DSSize.s16)
                .accessibilityHidden(true)
            Text("곧 만들어요")
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DSColor.Primitive.orange100)
    }
}

#Preview("Kitchen Main") {
    KitchenMainView { _ in }
}

#Preview("Coming Soon") {
    ComingSoonView(icon: "tab_shopping_off")
}
