import SwiftUI

/// `Tab Bar/_Element/Tab Item` 한 항목. 그림 아이콘만 보이고 글자는 VoiceOver용이에요.
public struct TabBarItem<ID: Hashable>: Identifiable {
    public let id: ID
    /// VoiceOver 라벨 (화면에는 안 보여요).
    public let title: String
    /// 켜짐 아이콘 (`Icon/tab/*_on`, 36pt)
    public let onImage: Image
    /// 꺼짐 아이콘 (`Icon/tab/*_off`, 36pt)
    public let offImage: Image

    public init(id: ID, title: String, onImage: Image, offImage: Image) {
        self.id = id
        self.title = title
        self.onImage = onImage
        self.offImage = offImage
    }
}

/// 탭 바 모양. `night`는 부엌 밤 장면 전용이에요 (Figma `주방/메인_night` `1375:18775`):
/// 배경 `gray/900` 채움, 선택 알약 `gray/700`. 아이콘은 같아요.
public enum TabBarStyle: Sendable {
    case standard
    case night

    /// 선택 알약 색.
    public var selectionColor: Color {
        switch self {
        case .standard: DSColor.Background.default
        case .night: DSColor.Primitive.gray700
        }
    }
}

/// `Tab Bar` (`814:1131`) — 화면 아래 가운데에 떠 있는 알약 모양 앱 탭 바. 아이콘만 있어요.
///
/// Figma 규격: 항목 80×52가 8pt씩 겹쳐 놓이고(묶음 폭 = 항목 수 × 72 + 12), 선택 항목은 흰 알약(좌우 2pt 더 넓게).
/// 뒤 배경 `BG`(`814:1014`)는 묶음보다 사방 4pt 큰 알약(radius 296 = 완전한 알약)이고
/// Figma `Glass Effect` = Liquid Glass (Refraction 100 · Depth 16 · Frost 7 · Splay 6 · Dispersion 0 · Light −45°)
/// + 채움(흰 50% · `#ddd` color burn · `#f7f7f7` darken) + 그림자 0/8/40 0 검정 12%.
/// - iOS 26+: 시스템 Liquid Glass (`glassEffect(.regular, in: Capsule())`) 그대로, 덧칠 없음 (2026-12-28 사용자 결정).
/// - iOS 17–25: `.ultraThinMaterial` + 같은 깊이 음영 그레이디언트 + 흰 1pt 테두리.
///
/// 움직임 (iOS 시스템 탭 바처럼): 흰 선택 알약 **하나**가 새 탭으로 미끄러져 가요(spring 0.35 / 0.8).
/// 켜짐 아이콘은 알약을 따라가요 — 알약이 아이콘을 다 덮을 때 켜지고, 떠날 때 꺼져요(겹쳐 흐려지지 않음).
/// 누르는 동안 항목이 살짝 커지고(1.08배), 바뀌면 선택 햅틱이 나요. 동작 줄이기가 켜지면 미끄러짐 · 커짐 없이 바로 바뀌어요.
/// 바깥 여백(위 16 · 아래 24, Figma 전체 높이 92)은 쓰는 쪽에서 정해요. (Figma 아래 여백 25→24, 2026-12-07)
public struct TabBar<ID: Hashable>: View {
    let items: [TabBarItem<ID>]
    @Binding var selection: ID
    let style: TabBarStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 선택 알약 위치 (항목 순서 단위, 움직이는 중엔 소수). 아이콘 켜짐도 이 값을 따라가요.
    @State private var pillPosition: CGFloat
    /// 알약이 가는 곳 · 떠난 곳 — 지나가는 사이 항목은 켜지지 않게.
    @State private var pillTarget: Int
    @State private var pillOrigin: Int

    public init(items: [TabBarItem<ID>], selection: Binding<ID>, style: TabBarStyle = .standard) {
        self.items = items
        self._selection = selection
        self.style = style
        let index = items.firstIndex { $0.id == selection.wrappedValue } ?? 0
        self._pillPosition = State(initialValue: CGFloat(index))
        self._pillTarget = State(initialValue: index)
        self._pillOrigin = State(initialValue: index)
    }

    /// 항목 하나 크기 (Figma 80×52, `DSSize.s20` × 52).
    static var itemWidth: CGFloat { DSSize.s20 }
    static var itemHeight: CGFloat { 52 }
    /// 항목끼리 겹치는 폭.
    static var overlap: CGFloat { DSSpacing.s2 }
    /// 선택 알약이 항목보다 좌우로 넓은 폭 (Figma `Selection` inset 0 −2).
    static var selectionOutset: CGFloat { DSSpacing.s0_5 }
    /// 선택 알약이 미끄러지는 움직임 (iOS 시스템 탭 바 느낌).
    static var selectionAnimation: Animation { .spring(response: 0.35, dampingFraction: 0.8) }

    /// `index`번째 항목의 선택 알약 왼쪽 끝 x (묶음 왼쪽 기준).
    /// 묶음 좌우 안쪽 여백(2)과 알약 바깥 폭(2)이 서로 상쇄돼 `index × (80 − 8)`이에요.
    static func selectionOffset(index: Int) -> CGFloat {
        selectionOffset(position: CGFloat(index))
    }

    static func selectionOffset(position: CGFloat) -> CGFloat {
        position * (itemWidth - overlap)
    }

    /// 알약이 아이콘(36pt)을 다 덮는 범위 = 항목 위치 ± 1/3 (알약 84 − 아이콘 36 = 48 → 24pt / 72pt).
    static var iconOnReach: CGFloat { 1.0 / 3.0 }

    /// 알약이 `position`에 있을 때 `index`번째 아이콘이 켜짐인지.
    static func isIconOn(index: Int, pillPosition: CGFloat, lit: Bool) -> Bool {
        lit && abs(pillPosition - CGFloat(index)) <= iconOnReach + 0.001
    }

    private var selectedIndex: Int {
        items.firstIndex { $0.id == selection } ?? 0
    }

    public var body: some View {
        HStack(spacing: -Self.overlap) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isSelected = item.id == selection
                Button { selection = item.id } label: {
                    TabIcon(index: index, pillPosition: pillPosition,
                            lit: index == pillTarget || index == pillOrigin,
                            onImage: item.onImage, offImage: item.offImage)
                        .frame(width: Self.itemWidth, height: Self.itemHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TabPressStyle(reduceMotion: reduceMotion))
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, Self.selectionOutset)
        // 선택 알약은 항목마다 따로 켜고 끄지 않고, 한 장을 옮겨요 (깜빡임 없이 미끄러짐).
        .background(alignment: .leading) {
            Capsule()
                .fill(style.selectionColor)
                .frame(width: Self.itemWidth + Self.selectionOutset * 2, height: Self.itemHeight)
                .offset(x: Self.selectionOffset(position: pillPosition))
                .accessibilityHidden(true)
        }
        .onChange(of: selectedIndex) { _, newIndex in
            pillOrigin = pillTarget
            pillTarget = newIndex
            withAnimation(reduceMotion ? nil : Self.selectionAnimation) {
                pillPosition = CGFloat(newIndex)
            }
        }
        .background {
            TabBarBackground(style: style)
                .padding(-DSSpacing.s1)
        }
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// Figma `BG` — Liquid Glass 알약 + 그림자 0/8/40 검정 12%.
private struct TabBarBackground: View {
    let style: TabBarStyle

    /// Figma 유리 깊이 음영 (Depth 16, iOS 17–25 대체 모양에만): 위 안쪽 `#f3`에서 12pt 동안 `#f8`로 밝아지고, 가운데 `#f8`,
    /// 아래 12pt 동안 `#fe`까지 밝아져요 (높이 60 → 12pt = 20%).
    /// `#f3` · `#f8` · `#fe`는 토큰이 아니라 `gray200`(`#eaeaea`)과 `white`의 투명도로 만들어요.
    static var depthShading: LinearGradient {
        LinearGradient(stops: [
            .init(color: DSColor.Primitive.gray200.opacity(0.55), location: 0),
            .init(color: DSColor.Primitive.gray200.opacity(0.28), location: 0.2),
            .init(color: DSColor.Primitive.gray200.opacity(0.28), location: 0.8),
            .init(color: DSColor.Primitive.white.opacity(0.8), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        glass
            // Figma 효과 스타일 `Shadow/Bar` (0/8/40 검정 12% → SwiftUI radius 20)
            .dsShadow(DSShadow.bar)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var glass: some View {
        if style == .night {
            // 밤: Figma `BG` 채움 `gray/900`이 불투명이라 유리 아래가 비치지 않아요.
            Capsule().fill(DSColor.Background.inverse)
        } else if #available(iOS 26.0, *) {
            Capsule()
                // 음영을 덧칠하지 않은 iOS 기본 유리 (2026-12-28 사용자 "음영 뺀 iOS 기본 유리").
                .fill(.clear)
                .glassEffect(.regular, in: Capsule())
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().fill(Self.depthShading)
                }
                .overlay {
                    // 유리 가장자리 반사광 대신
                    Capsule().strokeBorder(DSColor.Primitive.white.opacity(0.7), lineWidth: DSBorderWidth.s1)
                }
        }
    }
}

/// 탭 아이콘 — 알약 위치(`pillPosition`)가 움직이는 동안 매 장면 다시 그려,
/// 알약이 아이콘을 다 덮을 때만 켜짐 그림을 보여요. 그림은 겹쳐 흐려지지 않고 바로 바뀌어요.
private struct TabIcon: View, Animatable {
    let index: Int
    var pillPosition: CGFloat
    let lit: Bool
    let onImage: Image
    let offImage: Image

    nonisolated var animatableData: CGFloat {
        get { pillPosition }
        set { pillPosition = newValue }
    }

    var body: some View {
        (TabBar<Int>.isIconOn(index: index, pillPosition: pillPosition, lit: lit) ? onImage : offImage)
            .resizable()
            .scaledToFit()
            .frame(width: DSSize.s9, height: DSSize.s9)
    }
}

/// 탭 누름 표시 — iOS 시스템 탭 바처럼 누르는 동안 살짝 커져요 (동작 줄이기면 살짝 흐려지기만).
private struct TabPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 1.08 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.6 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

// MARK: - Preview

private enum PreviewTab: String, CaseIterable, Hashable {
    case kitchen, mealPlan, shopping
}

@MainActor private let previewItems: [TabBarItem<PreviewTab>] = [
    TabBarItem(id: .kitchen, title: "부엌",
               onImage: Image(systemName: "refrigerator.fill"), offImage: Image(systemName: "refrigerator")),
    TabBarItem(id: .mealPlan, title: "식단표",
               onImage: Image(systemName: "book.closed.fill"), offImage: Image(systemName: "book.closed")),
    TabBarItem(id: .shopping, title: "장보기",
               onImage: Image(systemName: "basket.fill"), offImage: Image(systemName: "basket")),
]

#Preview("Tab Bar / States") {
    VStack(spacing: DSSpacing.s8) {
        ForEach(PreviewTab.allCases, id: \.self) { tab in
            TabBar(items: previewItems, selection: .constant(tab))
        }
    }
    .padding(DSSpacing.s10)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(DSColor.Primitive.orange100)
}

#Preview("Tab Bar / Night") {
    VStack(spacing: DSSpacing.s8) {
        ForEach(PreviewTab.allCases, id: \.self) { tab in
            TabBar(items: previewItems, selection: .constant(tab), style: .night)
        }
    }
    .padding(DSSpacing.s10)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(DSColor.Primitive.black)
}

#Preview("Tab Bar / Interactive") {
    @Previewable @State var selection = PreviewTab.kitchen
    VStack {
        Text(selection.rawValue)
        Spacer()
        TabBar(items: previewItems, selection: $selection)
            .padding(.top, DSSpacing.s4)
            .padding(.bottom, DSSpacing.s6)
    }
    .frame(maxWidth: .infinity)
    .background(DSColor.Primitive.orange100)
}
