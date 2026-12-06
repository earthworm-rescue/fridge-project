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

/// `Tab Bar` (`814:1131`) — 화면 아래 가운데에 떠 있는 알약 모양 앱 탭 바. 아이콘만 있어요.
///
/// Figma 규격: 항목 80×52가 8pt씩 겹쳐 놓이고(묶음 폭 = 항목 수 × 72 + 12), 선택 항목은 흰 알약(좌우 2pt 더 넓게).
/// 뒤 배경 `BG`(`814:1014`)는 묶음보다 사방 4pt 큰 알약(radius 296 = 완전한 알약)이고
/// Figma `Glass Effect` = Liquid Glass (Refraction 100 · Depth 16 · Frost 7 · Splay 6 · Dispersion 0 · Light −45°)
/// + 채움(흰 50% · `#ddd` color burn · `#f7f7f7` darken) + 그림자 0/8/40 0 검정 12%.
/// - iOS 26+: 시스템 Liquid Glass (`glassEffect(.regular, in: Capsule())`).
/// - iOS 17–25: `.ultraThinMaterial` + `gray100`(Figma `#f7f7f7`에 가장 가까운 토큰) 반투명 + 흰 1pt 테두리.
///
/// 움직임 (iOS 시스템 탭 바처럼): 흰 선택 알약 **하나**가 새 탭으로 미끄러져 가요(spring 0.35 / 0.8),
/// 누르는 동안 항목이 살짝 작아지고, 바뀌면 선택 햅틱이 나요. 동작 줄이기가 켜지면 미끄러짐 · 작아짐 없이 바로 바뀌어요.
/// 바깥 여백(위 16 · 아래 25)은 쓰는 쪽에서 정해요.
public struct TabBar<ID: Hashable>: View {
    let items: [TabBarItem<ID>]
    @Binding var selection: ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(items: [TabBarItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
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
        CGFloat(index) * (itemWidth - overlap)
    }

    private var selectedIndex: Int {
        items.firstIndex { $0.id == selection } ?? 0
    }

    public var body: some View {
        HStack(spacing: -Self.overlap) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                Button { selection = item.id } label: {
                    (isSelected ? item.onImage : item.offImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: DSSize.s9, height: DSSize.s9)
                        // 켜짐 ↔ 꺼짐 아이콘은 겹쳐 흐려지지 않고 바로 바뀌어요 (누름 spring에 딸려 crossfade 되지 않게).
                        .transaction { $0.animation = nil }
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
                .fill(DSColor.Background.default)
                .frame(width: Self.itemWidth + Self.selectionOutset * 2, height: Self.itemHeight)
                .offset(x: Self.selectionOffset(index: selectedIndex))
                .animation(reduceMotion ? nil : Self.selectionAnimation, value: selectedIndex)
                .accessibilityHidden(true)
        }
        .background {
            TabBarBackground()
                .padding(-DSSpacing.s1)
        }
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// Figma `BG` — Liquid Glass 알약 + 그림자 0/8/40 검정 12%.
private struct TabBarBackground: View {
    var body: some View {
        glass
            // Figma blur 40 → SwiftUI radius 20 (radius ≈ blur / 2)
            .shadow(color: DSColor.Primitive.black.opacity(0.12), radius: DSSpacing.s5, y: DSSpacing.s2)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var glass: some View {
        if #available(iOS 26.0, *) {
            Capsule()
                // Figma 채움의 `#f7f7f7` darken 대신 — 흰 배경 위에서도 흰 선택 알약과 구분되게
                // 유리 위에 gray100 80%를 깔아요 (`tint`는 유리를 하얗게 띄워 알약이 묻혀서 안 씀).
                .fill(DSColor.Primitive.gray100.opacity(0.8))
                .glassEffect(.regular, in: Capsule())
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().fill(DSColor.Primitive.gray100.opacity(0.6))
                }
                .overlay {
                    // 유리 가장자리 반사광 대신
                    Capsule().strokeBorder(DSColor.Primitive.white.opacity(0.7), lineWidth: DSBorderWidth.s1)
                }
        }
    }
}

/// 탭 누름 표시 — 누르는 동안 살짝 작아져요 (동작 줄이기면 살짝 흐려지기만).
private struct TabPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.9 : 1)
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
