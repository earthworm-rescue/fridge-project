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
    /// 안내 카드를 눌렀어요 (돌려 쓰기 5초를 다시 세요).
    var onCardTap: (() -> Void)?
    /// 첫 방문 다가가기 진행 (ease-in-out을 거친 0~1, `FirstVisitDoorTimeline`). 0이면 평소 크기.
    /// 부엌 그림이 냉장고 쪽으로 커져, 1이면 부엌 오른쪽 문이 4번 클로즈업의 닫힌 문 자리에 와요 (`FirstVisitPushIn`).
    var pushIn: Double = 0
    /// 안내 카드 · 요정 버튼 불투명도 (다가가기 동안 사라져요 — Figma 4번엔 없음).
    var chromeOpacity: Double = 1
    /// 밤 그림 정도 (0 낮 ~ 1 밤)를 바깥 시계가 정해요 — 첫 방문 밤 다가가기에서 밤 → 낮으로 밝아질 때.
    /// `nil`이면 `isNight`대로.
    var nightBlend: Double?
    /// 부엌 그림 위, 안내 카드 아래에 얹는 노이즈 (`KitchenNoiseOverlay`). `nil`이면 없어요.
    var noise: KitchenNoiseState?
    /// 갈 곳. `nil`이면 누르는 영역 밖을 눌렀어요 (첫 방문 1~4번에만 알려요).
    let onSelect: (KitchenDestination?) -> Void

    /// 부엌 그림을 옆으로 민 거리 (다가가기 기준점을 실제 냉장고 자리로 잡으려고 재요).
    @State private var scrollX: CGFloat = 0

    /// Figma 탭 바 자리: 알약(52) 아래 끝이 화면 아래 끝에서 24 위, 유리 배경은 알약보다 사방 4 커요 → 위 끝 80.
    static let tabBarClearance: CGFloat = DSSpacing.s6 + 52 + DSSpacing.s1
    /// 안내 카드 아래 끝과 탭 바 위 끝 사이 (Figma 카드 아래 774, 탭 바 794).
    static let cardToTabBarGap: CGFloat = DSSpacing.s5
    /// 그림 아래 끝과 안내 카드 위 끝 사이 (Figma 그림 650, 카드 674).
    static let illustrationGap: CGFloat = DSSpacing.s6

    /// 안내 카드 아래 끝의 화면 y. 카드는 탭 바 위 20pt에 떠 있어 멘트가 탭 바에 가려지지 않아요.
    static func cardBottom(screenHeight: CGFloat, tabBarMinY: CGFloat?) -> CGFloat {
        (tabBarMinY ?? screenHeight - tabBarClearance) - cardToTabBarGap
    }

    /// 그림 위 끝의 화면 y. 카드 기본 높이(100) 기준이라 카드가 세 줄 이상으로 커져도 그림은 그 자리예요
    /// (커진 카드가 그림 아래쪽을 조금 덮어요). 낮은 기기에서는 그림 위쪽이 화면 밖으로 나가요 (임시).
    static func illustrationTop(cardBottom: CGFloat) -> CGFloat {
        cardBottom - FairyGuideCard.height - illustrationGap - KitchenHitMap.illustrationSize.height
    }

    var body: some View {
        GeometryReader { geo in
            let screenHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let cardBottom = Self.cardBottom(screenHeight: screenHeight, tabBarMinY: tabBarMinY)
            let illustrationTop = Self.illustrationTop(cardBottom: cardBottom)

            let pushGeometry = Self.pushIn(screenWidth: geo.size.width, illustrationTop: illustrationTop, scrollX: scrollX)

            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    Self.background(isNight: isNight, nightBlend: nightBlend)

                    ScrollView(.horizontal) {
                        KitchenIllustration(showHitAreas: showHitAreas, firstVisit: firstVisit, isNight: isNight,
                                            nightBlend: nightBlend,
                                            onEmptyTap: locksKitchen ? { onSelect(nil) } : nil) { area in
                            onSelect(area.destination)
                        }
                        // 그림은 늘 라이트로 풀어요 (그림 · 안내는 모두 고정 색이라 모습은 같아요). 밤엔 상태 바 때문에 화면이
                        // 다크인데, 첫 방문 밤 다가가기 0.3초에 상태 바를 낮 글자로 바꾸면 그 바뀜이 그림까지 내려와 큰 PDF 조각을
                        // 메인 스레드에서 다시 그려 0.17초 멈췄어요 (QA 2026-12-09).
                        .environment(\.colorScheme, .light)
                        // 민 거리 — 키우기 전 좌표(`kitchen`)로 재서 다가가기 중에도 흔들리지 않아요.
                        .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .named(Self.kitchenSpace)).minX } action: {
                            scrollX = $0
                        }
                    }
                    .scrollIndicators(.hidden)
                    // 첫 방문 1~4번엔 가로로 밀리지 않아요 (명세 10-3).
                    .scrollDisabled(locksKitchen)
                    .defaultScrollAnchor(Self.initialScrollAnchor)
                    .frame(height: KitchenHitMap.illustrationSize.height)
                    // 탭 전환 때 화면이 옆에서 밀려 들어오는 만큼(`TabSlide`)은 화면 밖 그림도 그려요 — 안 그러면 가장자리에 바탕색 띠가 보여요.
                    .scrollClipDisabled()
                    .scrollEdgeBlurHidden()
                    .clipShape(SideBleed(width: TabSlideTuning.distance))
                    .offset(y: illustrationTop)
                    .accessibilityHidden(true)

                    accessibilityButtons
                        .frame(width: geo.size.width, height: KitchenHitMap.illustrationSize.height)
                        .offset(y: illustrationTop)
                }
                .frame(width: geo.size.width, height: screenHeight, alignment: .topLeading)
                .coordinateSpace(.named(Self.kitchenSpace))
                // 첫 방문 다가가기: 고정점 기준으로 키워요 (평소엔 1배).
                .scaleEffect(pushGeometry.scale(at: pushIn),
                             anchor: UnitPoint(x: pushGeometry.anchor.x / max(geo.size.width, 1),
                                               y: pushGeometry.anchor.y / max(screenHeight, 1)))

                // 노이즈는 부엌 그림 위, 안내 카드(와 그림자) 아래예요 (사용자 결정 2026-12-31).
                if let noise {
                    KitchenNoiseOverlay(state: noise)
                        .frame(width: geo.size.width, height: screenHeight)
                }

                // 카드 아래 끝을 탭 바 위 20에 붙여요. 세 줄 이상(큰 글자)이면 위로 커져요.
                FairyGuideCard(speech: speech, mode: isNight ? .night : .day, onTap: onCardTap)
                    .padding(.horizontal, DSSpacing.s5)
                    .frame(width: geo.size.width, height: cardBottom, alignment: .bottom)
                    .opacity(chromeOpacity)
            }
            .frame(width: geo.size.width, height: screenHeight, alignment: .topLeading)
        }
        .ignoresSafeArea()
        #if DEBUG
        // 위 바는 안전 영역 바로 아래 — 이 겹침은 안전 영역을 지켜요.
        .overlay(alignment: .topTrailing) {
            DebugReplayFirstVisitButton()
                .padding(.top, DebugReplayFirstVisitButton.topInBar - DebugReplayFirstVisitButton.hitInset)
                .padding(.trailing, DebugReplayFirstVisitButton.trailingInset - DebugReplayFirstVisitButton.hitInset)
                .opacity(chromeOpacity)
        }
        #endif
    }

    private static let kitchenSpace = "kitchen"

    /// 첫 방문 다가가기 기하: 화면 위 부엌 오른쪽 문(그림 자리 − 민 거리, 그림 위 끝만큼 아래) → 클로즈업 닫힌 문.
    static func pushIn(screenWidth: CGFloat, illustrationTop: CGFloat, scrollX: CGFloat) -> FirstVisitPushIn {
        let door = KitchenDoorWobble.doorFrame.offsetBy(dx: -scrollX, dy: illustrationTop)
        return FirstVisitPushIn(kitchenDoor: door, closeupDoor: FirstVisitPushIn.closeupDoor(screenWidth: screenWidth))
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

    /// 바탕 — 낮 바탕 위에 밤 바탕을 밤 정도(`nightBlend`, 없으면 `isNight`대로 0 · 1)의 불투명도로 덮어요.
    /// 늘 같은 두 겹이라 밤 정도가 바뀔 때 (첫 방문 밤 다가가기 · 시트 뒤에서 밤으로 돌아올 때) 매끄럽게 섞여요.
    static func background(isNight: Bool, nightBlend: Double?) -> some View {
        ZStack {
            background(isNight: false)
            background(isNight: true).opacity(nightBlend ?? (isNight ? 1 : 0))
        }
    }

    /// 첫 방문 1~4번 (그림 위에 안내가 있으면) — 스크롤을 막고 냉장고만 열려요.
    private var locksKitchen: Bool { firstVisit != nil }

    /// VoiceOver 버튼. 첫 방문 1~4번엔 냉장고 하나만 (힌트도 바꿔요, 명세 10-3 표).
    private var accessibilityItems: [KitchenAccessibilityItem] {
        locksKitchen ? [KitchenAccessibilityItem.firstVisitFridge] : KitchenAccessibilityItem.all
    }

    /// VoiceOver 전용 버튼 6개 (기능 명세 4-2 + 장바구니 결정). 그림을 밀어도 항상 다 있어요.
    /// 화면에는 안 보이고 손가락 터치도 받지 않아요 — 실제 누르기는 그림 위 버튼이 해요.
    private var accessibilityButtons: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement(children: .contain)
            .accessibilityChildren {
                VStack(spacing: 0) {
                    ForEach(accessibilityItems, id: \.label) { item in
                        Button(item.label) { onSelect(item.destination) }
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

    /// 첫 방문 1~4번 — 냉장고만 읽고 열어요 (명세 10-3 VoiceOver 표).
    static let firstVisitFridge = KitchenAccessibilityItem(label: "냉장고 냉장칸", hint: "두 번 탭하면 냉장고를 열어요",
                                                           destination: .space(.fridge))
}

/// 사과요정 안내 카드 — DesignSystem `GuideCard`(Figma `Guide Card` `1481:21768`)에 요정과 한 글자씩 나오는 멘트를 넣어요.
/// 부엌 메인 · 첫 방문 · 공간 시트 위 카드가 모두 이걸 써요. 아래 끝은 탭 바가 있으면 탭 바 위 20, 없으면 (공간 시트) 화면 아래에서 20 (기능 명세 3-4 · 10-1).
/// 멘트는 한 글자씩 나오지만 줄바꿈 · 높이는 처음부터 다 쓴 문장 기준이에요 (남은 글자는 투명하게 그려 자리만 차지).
/// 카드를 누르면 남은 글자가 한 번에 나와요. VoiceOver는 문장 전체를 한 번만 읽어요.
struct FairyGuideCard: View {
    let speech: FairySpeech
    var mode: GuideCardMode = .day
    /// 카드를 눌렀어요 (남은 글자를 다 보여 준 뒤). 돌려 쓰기 5초를 다시 세요.
    var onTap: (() -> Void)?

    /// 카드 기본 높이 (두 줄 멘트까지).
    static var height: CGFloat { GuideCard<EmptyView, EmptyView, EmptyView>.minHeight }

    var body: some View {
        GuideCard(mode: mode) {
            FairyView(mouth: speech.mouth, hopCount: speech.hopCount, isHopping: speech.isHopping)
        } message: {
            Text(Self.typedText(speech.message, revealed: speech.revealed, color: mode.textColor))
        }
        .onTapGesture {
            speech.skip()
            onTap?()
        }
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
                    firstVisit: FirstVisitOverlayState(showsArrow: true)) { _ in }
}

#Preview("Fairy Guide Card") {
    @Previewable @State var speech = FairySpeech(message: "옆으로 밀면 부엌이 더 있어요")
    VStack(spacing: DSSpacing.s6) {
        FairyGuideCard(speech: speech)
        FairyGuideCard(speech: FairySpeech(message: FairyLines.lightsOff), mode: .night)
    }
    .frame(width: 362)
    .padding()
    .background(DSColor.Primitive.orange100)
    .onAppear { speech.say(FairyLines.rotation[6], animated: true, hop: false) }
}

#Preview("Coming Soon") {
    ComingSoonView(icon: "tab_shopping_off")
}

#if DEBUG
/// (Debug 전용, 임시) "첫 방문 다시 보기" — 바깥(`RootView`)이 넘겨요. 없으면 버튼도 안 보여요.
struct DebugReplayFirstVisitKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable () -> Void)? = nil
}

extension EnvironmentValues {
    var debugReplayFirstVisit: (@MainActor @Sendable () -> Void)? {
        get { self[DebugReplayFirstVisitKey.self] }
        set { self[DebugReplayFirstVisitKey.self] = newValue }
    }
}

/// (Debug 전용) 위 바의 요정 버튼 — Figma `주방/메인_최초_2` 'Custom Top Bar'의 `Button/Icon`(Accent, `1500:30182`)
/// 요정 아이콘 + 채움 primitive/yellow/400. 동그라미 40 + 아이콘 24. 누르면 첫 방문을 처음부터 다시 봐요.
/// 앱에 설정 버튼이 아직 없어서 요정 버튼을 설정 버튼 자리(오른쪽에서 24, Figma x 338)에 놓아요 (2026-12-08 사용자 결정).
/// 설정 화면이 생기면 Figma대로 (요정 x 290 · 설정 x 338) 되돌려요.
/// (임시) DS `IconButton`에 Accent 스타일 · 그림 아이콘 · 채움 바꾸기가 아직 없어 여기서 같은 모양으로 그려요.
struct DebugReplayFirstVisitButton: View {
    @Environment(\.debugReplayFirstVisit) private var replay

    /// 동그라미 지름 (Figma 40).
    static let size: CGFloat = DSSize.s10
    /// 아이콘 (Figma 24).
    static let iconSize: CGFloat = DSSize.s6
    /// 누르는 영역 44 — 동그라미보다 사방 2 커요.
    static let hitInset: CGFloat = (DSSize.s11 - DSSize.s10) / 2
    /// 위 바(안전 영역 바로 아래, 높이 56) 안 y (Figma 8).
    static let topInBar: CGFloat = DSSpacing.s2
    /// 오른쪽 끝 여백 24 (설정 버튼 자리, Figma x 338 · 너비 402).
    static let trailingInset: CGFloat = DSSpacing.s6

    /// 동그라미 왼쪽 끝의 화면 x (402 너비에서 338).
    static func minX(screenWidth: CGFloat) -> CGFloat {
        screenWidth - trailingInset - size
    }

    var body: some View {
        if let replay {
            Button(action: replay) {
                Image("fairy_icon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.iconSize, height: Self.iconSize)
                    .frame(width: Self.size, height: Self.size)
                    .background(DSColor.Primitive.yellow400, in: RoundedRectangle(cornerRadius: DSRadius.full))
                    .padding(Self.hitInset)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("첫 방문 다시 보기")
        }
    }
}
#endif

/// 위아래는 그대로 자르고 좌우로만 `width`만큼 더 보여 주는 자르기.
private struct SideBleed: Shape {
    let width: CGFloat
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -width, dy: 0)) }
}

private extension View {
    /// iOS 26부터 스크롤 화면 가장자리를 저절로 흐리게 하는 효과를 꺼요 — 부엌 그림 맨 위(찬장 · 전등 줄)가 흐려 보였어요. 시안에 없는 효과.
    @ViewBuilder
    func scrollEdgeBlurHidden() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(true, for: .all)
        } else {
            self
        }
    }
}
