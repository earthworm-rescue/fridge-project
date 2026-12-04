import SwiftUI

/// `Category Nav Item` — 재료 추가 화면 왼쪽 공간 목록 항목 (87×34, 모서리 8).
/// 선택: 바탕 `Background.selected` + 글자 `Text.inverse`. (임시) `Dot`은 1차에 안 보여요.
public struct CategoryNavItem: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    public init(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.s1) {
                Image(systemName: systemImage)
                    .font(.system(size: 16))
                    .frame(width: DSSize.s5, height: DSSize.s5)
                Text(title)
                    .font(.system(size: 18, weight: .medium))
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

#Preview("Category Nav Item") {
    VStack(alignment: .leading, spacing: 0) {
        CategoryNavItem(title: "냉장", systemImage: "carrot.fill", isSelected: true) {}
        CategoryNavItem(title: "냉동", systemImage: "snowflake", isSelected: false) {}
        CategoryNavItem(title: "조미료", systemImage: "flask.fill", isSelected: false) {}
    }
    .padding()
}
