import SwiftUI

/// `Category Nav Item` — 재료 추가 화면 왼쪽 공간 목록 항목 (87×34, 모서리 8).
/// 선택: 바탕 `Background.selected` + 글자 `Text.inverse`. (임시) `Dot`은 1차에 안 보여요.
public struct CategoryNavItem: View {
    let title: String
    let icon: ItemIcon
    let isSelected: Bool
    let action: () -> Void

    public init(title: String, icon: ItemIcon, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.action = action
    }

    /// SF Symbol 아이콘 (미리보기·임시용).
    public init(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) {
        self.init(title: title, icon: .system(systemImage), isSelected: isSelected, action: action)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.s1) {
                // Figma `Category Nav Item` 1031:1476 — 20×20, 선택·미선택 모두 원래 색
                icon.view(symbolSize: 16)
                Text(title)
                    .dsFont(DSFont.bodyLarge)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? DSColor.Text.inverse : DSColor.Text.primary)
            .padding(.horizontal, DSSpacing.s1)
            .frame(width: 87, height: 34)
            .background(RoundedRectangle(cornerRadius: DSRadius.s2)
                .fill(isSelected ? DSColor.Background.selected : .clear))
            .frame(minHeight: DSSize.s11)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Category Nav Item · Image") {
    // 패키지에는 앱 그림이 없어 대신 SF Symbol 이미지를 그림 자리에 넣어 봐요.
    VStack(alignment: .leading, spacing: 0) {
        CategoryNavItem(title: "냉장", icon: .image(Image(systemName: "leaf.fill")), isSelected: true) {}
        CategoryNavItem(title: "냉동", icon: .image(Image(systemName: "snowflake")), isSelected: false) {}
        CategoryNavItem(title: "조미료", icon: .image(Image(systemName: "takeoutbag.and.cup.and.straw.fill")), isSelected: false) {}
    }
    .padding()
}

#Preview("Category Nav Item · Symbol") {
    VStack(alignment: .leading, spacing: 0) {
        CategoryNavItem(title: "냉장", systemImage: "carrot.fill", isSelected: true) {}
        CategoryNavItem(title: "냉동", systemImage: "snowflake", isSelected: false) {}
        CategoryNavItem(title: "조미료", systemImage: "flask.fill", isSelected: false) {}
    }
    .padding()
}
