import SwiftUI

/// `Segment Tabs` 한 항목.
public struct SegmentTabItem<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: String
    public let systemImage: String?

    public init(id: ID, title: String, systemImage: String? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }
}

/// `Segment Tabs` + `Underline Tab Item` — 같은 폭 탭, 선택된 탭만 아이콘과 밑줄.
/// Figma 탭 글자색 `#1f1f1f` / `#8b8b8b`, 경계선 `#efefef`는 토큰이 없어
/// `Text.primary` / `Text.tertiary` / `Border.default`를 써요.
public struct SpaceTabBar<ID: Hashable>: View {
    let items: [SegmentTabItem<ID>]
    @Binding var selection: ID

    public init(items: [SegmentTabItem<ID>], selection: Binding<ID>) {
        self.items = items
        self._selection = selection
    }

    /// Figma `Segment Tabs` 높이.
    public static var height: CGFloat { 39 }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let isSelected = item.id == selection
                Button { selection = item.id } label: {
                    HStack(spacing: DSSpacing.s1) {
                        if isSelected, let systemImage = item.systemImage {
                            Image(systemName: systemImage)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(DSColor.Icon.primary)
                        }
                        Text(item.title)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(isSelected ? DSColor.Text.primary : DSColor.Text.tertiary)
                    }
                    .padding(.vertical, DSSpacing.s2)
                    .padding(.horizontal, DSSpacing.s3)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.height)
                    .overlay(alignment: .bottom) {
                        if isSelected {
                            Rectangle().fill(DSColor.Text.primary).frame(height: DSBorderWidth.s2)
                        }
                    }
                    // 그리는 높이는 39pt(Figma), 터치 영역은 위아래로 넓혀 44pt
                    .contentShape(Rectangle().inset(by: -(DSSize.s11 - Self.height) / 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DSColor.Border.default).frame(height: DSBorderWidth.s1)
        }
        .zIndex(1)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

#Preview("Space Tab Bar") {
    @Previewable @State var selection = "fridge"
    SpaceTabBar(items: [
        SegmentTabItem(id: "fridge", title: "냉장", systemImage: "carrot.fill"),
        SegmentTabItem(id: "freezer", title: "냉동", systemImage: "snowflake"),
        SegmentTabItem(id: "pantry", title: "실온", systemImage: "basket.fill"),
        SegmentTabItem(id: "seasoning", title: "조미료", systemImage: "flask.fill"),
    ], selection: $selection)
}
