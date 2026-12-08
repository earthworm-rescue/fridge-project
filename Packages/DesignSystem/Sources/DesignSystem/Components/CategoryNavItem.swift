import SwiftUI

/// `Category Nav Item` — 재료 추가 화면 왼쪽 공간 목록 항목 (87×34, 모서리 8).
/// 선택: 바탕 `Background.selected` + 글자 `Text.inverse`.
/// `Dot`(주황 점 4pt, `Background.indicator`, 글자 뒤 4): 이 공간에서 지금 고른 재료가 있음 (결정 2026-12-07).
public struct CategoryNavItem: View {
    let title: String
    let icon: ItemIcon
    let isSelected: Bool
    let showsDot: Bool
    let action: () -> Void

    public init(title: String, icon: ItemIcon, isSelected: Bool, showsDot: Bool = false,
                action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.showsDot = showsDot
        self.action = action
    }

    /// SF Symbol 아이콘 (미리보기·임시용).
    public init(title: String, systemImage: String, isSelected: Bool, showsDot: Bool = false,
                action: @escaping () -> Void) {
        self.init(title: title, icon: .system(systemImage), isSelected: isSelected, showsDot: showsDot, action: action)
    }

    /// Figma `Category Nav Item` 높이 (그리는 높이). 터치 영역은 `DSSize.s11`.
    public static var height: CGFloat { 34 }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.s1) {
                // Figma `Category Nav Item` 1031:1476 — 20×20, 선택·미선택 모두 원래 색
                icon.view(symbolSize: 16)
                Text(title)
                    .dsFont(DSFont.bodyLarge)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if showsDot {
                    // Figma `Dot` 1031:1426 — 4×4, `#FF4E00`
                    Circle()
                        .fill(DSColor.Background.indicator)
                        .frame(width: DSSize.s1, height: DSSize.s1)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? DSColor.Text.inverse : DSColor.Text.primary)
            // Figma `Category Nav Item` 1031:1476 — px 8 (Spacing 2)
            .padding(.horizontal, DSSpacing.s2)
            .frame(width: 87, height: Self.height)
            .background(RoundedRectangle(cornerRadius: DSRadius.s2)
                .fill(isSelected ? DSColor.Background.selected : .clear))
            // 그리는 높이는 34pt(Figma), 터치 영역만 위아래로 5pt씩 넓혀 44pt.
            // 목록 간격 8pt(Figma `Category Nav` 1087:3709)라 이웃 줄과 2pt 겹치고, 겹친 곳은 아래 줄이 받아요.
            .contentShape(Rectangle().inset(by: -(DSSize.s11 - Self.height) / 2))
        }
        .buttonStyle(PressDimStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(showsDot ? "고른 재료 있음" : "")
    }
}

#Preview("Category Nav Item · Image") {
    // 패키지에는 앱 그림이 없어 대신 SF Symbol 이미지를 그림 자리에 넣어 봐요.
    // 앱과 같은 목록 간격 8pt (Figma `Category Nav` 1087:3709)
    VStack(alignment: .leading, spacing: DSSpacing.s2) {
        CategoryNavItem(title: "냉장", icon: .image(Image(systemName: "leaf.fill")), isSelected: true) {}
        CategoryNavItem(title: "냉동", icon: .image(Image(systemName: "snowflake")), isSelected: false) {}
        CategoryNavItem(title: "양념", icon: .image(Image(systemName: "takeoutbag.and.cup.and.straw.fill")), isSelected: false) {}
    }
    .padding()
}

#Preview("Category Nav Item · Symbol") {
    VStack(alignment: .leading, spacing: DSSpacing.s2) {
        CategoryNavItem(title: "냉장", systemImage: "carrot.fill", isSelected: true, showsDot: true) {}
        CategoryNavItem(title: "냉동", systemImage: "snowflake", isSelected: false, showsDot: true) {}
        CategoryNavItem(title: "양념", systemImage: "flask.fill", isSelected: false) {}
    }
    .padding()
}

#Preview("Category Nav · 양념 선택") {
    // Figma `Category Nav` 1087:3709 — 폭 120, 위 12 · 왼쪽 20 · 오른쪽 12, 줄 34 + 간격 8.
    // 여백 8에서도 "양념"이 줄어들지 않는지 보는 미리보기예요.
    @Previewable @State var selected = "seasoning"
    let rows: [(String, String, String)] = [
        ("fridge", "냉장", "leaf.fill"), ("freezer", "냉동", "snowflake"),
        ("pantry", "실온", "birthday.cake.fill"), ("seasoning", "양념", "takeoutbag.and.cup.and.straw.fill"),
    ]
    VStack(alignment: .leading, spacing: DSSpacing.s2) {
        ForEach(rows, id: \.0) { row in
            CategoryNavItem(title: row.1, icon: .image(Image(systemName: row.2)),
                            isSelected: row.0 == selected) { selected = row.0 }
        }
    }
    .padding(.top, DSSpacing.s3)
    .padding(.leading, DSSpacing.s5)
    .padding(.trailing, DSSpacing.s3)
    .frame(width: 120, alignment: .leading)
}
