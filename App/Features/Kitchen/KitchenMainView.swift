import SwiftUI
import DesignSystem

/// 주방 메인 (`599:20030`) — 옆으로 미는 부엌 그림 + 안내 카드. 탭 바는 바깥(`RootView`)이 얹어요.
struct KitchenMainView: View {
    var showHitAreas = false
    /// 안내 카드의 사과요정이 하는 말 (기능 명세 10-1).
    let speech: FairySpeech
    /// 첫 방문 안내 (기능 명세 10-3). 첫 방문이 아니면 `nil`.
    var firstVisit: FirstVisitOverlayState?
    /// 조명을 꺼 밤 장면인지 (기능 명세 10-4).
    var isNight = false
    /// 탭 바(유리 알약 배경) 위 끝의 화면 y. 바깥(`RootView`)이 실제 탭 바 자리를 재서 넘겨요.
    /// `nil`이면 Figma 자리(화면 아래 끝에서 `tabBarClearance`)로 셈해요.
    var tabBarMinY: CGFloat?
    /// 갈 곳과 누른 자리 (VoiceOver 버튼이면 `nil`).
    let onSelect: (KitchenDestination, KitchenTap?) -> Void

    /// 안내 카드 (`599:20736`) 크기 · 위치. 화면 아래 끝에서 20pt 위, 높이 184 (멘트가 길면 위로 커져요).
    static let cardHeight: CGFloat = 184
    static let cardBottomInset: CGFloat = DSSpacing.s5
    /// Figma 탭 바 자리: 알약(52) 아래 끝이 화면 아래 끝에서 24 위, 유리 배경은 알약보다 사방 4 커요 → 위 끝 80.
    static let tabBarClearance: CGFloat = DSSpacing.s6 + 52 + DSSpacing.s1
    /// 멘트 아래 끝과 탭 바 위 끝 사이 최소 여백.
    static let textToTabBarGap: CGFloat = DSSpacing.s2

    /// 카드 아래쪽에서 탭 바가 덮는 높이 + 여백. 멘트는 이 위에서 끝나야 해요 (카드가 탭 바에 가려지지 않게).
    static func cardBottomClearance(tabBarHeightFromBottom: CGFloat) -> CGFloat {
        max(tabBarHeightFromBottom - cardBottomInset, 0) + textToTabBarGap
    }
    /// 그림 아래 끝과 안내 카드 사이.
    private static let illustrationGap: CGFloat = DSSpacing.s5

    var body: some View {
        GeometryReader { geo in
            let screenHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let tabBarHeight = tabBarMinY.map { max(screenHeight - $0, 0) } ?? Self.tabBarClearance
            let cardTop = screenHeight - Self.cardBottomInset - Self.cardHeight
            // 그림 아래 끝을 안내 카드 위 20pt에 맞춰요. 낮은 기기에서는 그림 위쪽이 화면 밖으로 나가요 (임시).
            let illustrationTop = cardTop - Self.illustrationGap - KitchenHitMap.illustrationSize.height

            ZStack(alignment: .topLeading) {
                Self.background(isNight: isNight)

                ScrollView(.horizontal) {
                    KitchenIllustration(showHitAreas: showHitAreas, firstVisit: firstVisit,
                                        screenWidth: geo.size.width, isNight: isNight) { area, tap in
                        onSelect(area.destination, tap)
                    }
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(Self.initialScrollAnchor)
                .frame(height: KitchenHitMap.illustrationSize.height)
                .offset(y: illustrationTop)
                .accessibilityHidden(true)

                accessibilityButtons
                    .frame(width: geo.size.width, height: KitchenHitMap.illustrationSize.height)
                    .offset(y: illustrationTop)

                // 카드는 아래 끝(화면 아래 20)에 붙이고, 멘트가 탭 바 위에서 끝나도록 필요하면 위로 커져요.
                GuideCard(speech: speech, isNight: isNight,
                          bottomClearance: Self.cardBottomClearance(
                            tabBarHeightFromBottom: tabBarHeight))
                    .padding(.horizontal, DSSpacing.s5)
                    .frame(width: geo.size.width, height: screenHeight - Self.cardBottomInset, alignment: .bottom)
            }
            .frame(width: geo.size.width, height: screenHeight, alignment: .topLeading)
        }
        .ignoresSafeArea()
    }

    /// 처음 그림 위치 — 왼쪽 끝. Debug `-kitchenScrollEnd`면 오른쪽 끝 (전등 · 불빛 화면 캡처용).
    private static var initialScrollAnchor: UnitPoint {
        #if DEBUG
        DebugLaunchOptions.arguments.contains("-kitchenScrollEnd") ? .trailing : .leading
        #else
        .leading
        #endif
    }

    /// 그림 뒤 바탕. 밤은 `primitive/black` (Figma `주방/메인_night`).
    static func background(isNight: Bool) -> Color {
        isNight ? DSColor.Background.inverseStrong : DSColor.Primitive.orange100
    }

    /// VoiceOver 전용 버튼 6개 (기능 명세 4-2 + 장바구니 결정). 그림을 밀어도 항상 다 있어요.
    /// 화면에는 안 보이고 손가락 터치도 받지 않아요 — 실제 누르기는 그림 위 버튼이 해요.
    private var accessibilityButtons: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement(children: .contain)
            .accessibilityChildren {
                VStack(spacing: 0) {
                    ForEach(KitchenAccessibilityItem.all, id: \.label) { item in
                        Button(item.label) { onSelect(item.destination, nil) }
                            .accessibilityHint(item.hint)
                            .accessibilityValue(item.destination == .light ? (isNight ? "꺼짐" : "켜짐") : "")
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
        // 기능 명세 10-4.
        .init(label: "조명", hint: "두 번 탭하면 불을 끄거나 켜요", destination: .light),
    ]
}

/// 안내 카드 (`Sheet` `599:20736`, 사과요정 시안 `1346:22760`). 1차는 흰 배경 + 옅은 그림자 (임시 — Glass 효과 대신).
/// 위에 사과요정(80×76, 카드 위 끝에서 8), 그 아래 2pt 띄워 멘트 (기능 명세 10-1).
/// 멘트는 한 글자씩 나오지만 카드 높이 · 줄바꿈은 처음부터 다 쓴 문장 기준이에요 (남은 글자는 투명하게 그려 자리만 차지).
/// 카드를 누르면 남은 글자가 한 번에 나와요. VoiceOver는 문장 전체를 한 번만 읽어요.
struct GuideCard: View {
    let speech: FairySpeech
    /// 밤: 카드 `gray/800` + 흰 글자 (Figma `주방/메인_night`, 대비 9.1:1).
    var isNight = false
    /// 카드 아래에서 비워 둘 높이 (탭 바가 카드 아래쪽을 덮어요). 멘트가 길어도 이 위에서 끝나고, 카드가 위로 커져요.
    var bottomClearance: CGFloat = 0

    var body: some View {
        VStack(spacing: DSSpacing.s0_5) {
            FairyView(mouth: speech.mouth, hopCount: speech.hopCount,
                      isHopping: speech.isTyping && speech.revealed == 0)
            Text(Self.typedText(speech.message, revealed: speech.revealed,
                                color: isNight ? DSColor.Text.inverse : DSColor.Text.primary))
                .dsFont(DSFont.bodyLarge)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, DSSpacing.s2)
        .padding(.horizontal, DSSpacing.s5)
        .padding(.bottom, bottomClearance)
        .frame(maxWidth: .infinity, minHeight: KitchenMainView.cardHeight, alignment: .top)
        .background {
            if isNight {
                // Figma 밤 카드: 채움 gray/800, 그림자 0/0/16 검정 8%.
                RoundedRectangle(cornerRadius: DSRadius.s8)
                    .fill(DSColor.Background.inverseMuted)
                    .shadow(color: DSColor.Primitive.black.opacity(0.08), radius: DSSpacing.s2)
            } else {
                RoundedRectangle(cornerRadius: DSRadius.s8)
                    .fill(DSColor.Background.default)
                    .shadow(color: DSColor.Shadow.neutral.opacity(0.5), radius: DSSpacing.s3, y: DSSpacing.s1)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: DSRadius.s8))
        .onTapGesture { speech.skip() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(speech.message)
        .accessibilityAddTraits(.isStaticText)
    }

    /// 보이는 글자 + 아직 안 나온 글자(투명). 줄바꿈 자리가 다 쓴 문장과 같아 글자가 늘어도 들썩이지 않아요.
    static func typedText(_ message: String, revealed: Int, color: Color = DSColor.Text.primary) -> AttributedString {
        let split = message.index(message.startIndex, offsetBy: min(max(revealed, 0), message.count))
        var shown = AttributedString(message[..<split])
        shown.foregroundColor = color
        var hidden = AttributedString(message[split...])
        hidden.foregroundColor = .clear
        return shown + hidden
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
    KitchenMainView(speech: FairySpeech(message: FairyLines.firstVisit),
                    firstVisit: FirstVisitOverlayState(showsLabels: true, showsArrow: true)) { _, _ in }
}

#Preview("Guide Card") {
    @Previewable @State var speech = FairySpeech(message: "옆으로 밀면 부엌이 더 있어요")
    GuideCard(speech: speech)
        .frame(width: 362, height: 184)
        .padding()
        .background(DSColor.Primitive.orange100)
        .onAppear { speech.say("재료가 있는 곳을 눌러 무엇이 있는지 볼까요?", animated: true) }
}

#Preview("Coming Soon") {
    ComingSoonView(icon: "tab_shopping_off")
}
