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
/// 뒤 배경 `BG`는 묶음보다 사방 4pt 큰 알약 + 그림자 0/8/40 12%.
/// Figma 배경은 Glass 효과(흰 50% + 회색 혼합)라 (임시) `gray100` 단색으로 대신해요 (`docs/decisions.md`).
/// 바깥 여백(위 16 · 아래 25)은 쓰는 쪽에서 정해요.
public struct TabBar<ID: Hashable>: View {
    let items: [TabBarItem<ID>]
    @Binding var selection: ID

    public init(items: [TabBarItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
    }

    /// 항목 하나 크기 (Figma 80×52, `DSSize.s20` × 52).
    static var itemWidth: CGFloat { DSSize.s20 }
    static var itemHeight: CGFloat { 52 }
    /// 항목끼리 겹치는 폭.
    static var overlap: CGFloat { DSSpacing.s2 }

    public var body: some View {
        HStack(spacing: -Self.overlap) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                Button { selection = item.id } label: {
                    (isSelected ? item.onImage : item.offImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: DSSize.s9, height: DSSize.s9)
                        .frame(width: Self.itemWidth, height: Self.itemHeight)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(DSColor.Background.default)
                                    .padding(.horizontal, -DSSpacing.s0_5)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressDimStyle())
                .zIndex(isSelected ? 1 : 0)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, DSSpacing.s0_5)
        .background {
            Capsule()
                .fill(DSColor.Primitive.gray100)
                .padding(-DSSpacing.s1)
                .shadow(color: DSColor.Primitive.black.opacity(0.12), radius: DSSpacing.s5, y: DSSpacing.s2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

#Preview("Tab Bar") {
    @Previewable @State var selection = "kitchen"
    VStack {
        Spacer()
        TabBar(items: [
            TabBarItem(id: "kitchen", title: "부엌",
                       onImage: Image(systemName: "refrigerator.fill"), offImage: Image(systemName: "refrigerator")),
            TabBarItem(id: "mealPlan", title: "식단표",
                       onImage: Image(systemName: "book.closed.fill"), offImage: Image(systemName: "book.closed")),
            TabBarItem(id: "shopping", title: "장보기",
                       onImage: Image(systemName: "basket.fill"), offImage: Image(systemName: "basket")),
        ], selection: $selection)
        .padding(.top, DSSpacing.s4)
        .padding(.bottom, DSSpacing.s6)
    }
    .frame(maxWidth: .infinity)
    .background(DSColor.Primitive.orange100)
}
