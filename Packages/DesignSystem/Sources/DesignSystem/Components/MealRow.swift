import SwiftUI

/// `List Row/Meal` (Figma `1059:1888`) — 식단표 한 줄.
/// 요리 이름(`Round/Body Large` 18/28, `text/primary`) + 간격 8 + 태그 Slot(`Show tag`, 보통 `Tag` Neutral 요일).
/// 높이 28. 이름이 한 줄에 안 들어가면 끝을 …로 줄여요 (태그는 줄이지 않아요).
/// 완료 표시(연필 선)는 이 줄 위에 화면이 따로 얹어요 (2단계 `HandDrawnStroke`).
public struct MealRow<TagContent: View>: View {
    /// Figma 줄 높이 28.
    public static var height: CGFloat { DSFont.bodyLarge.lineHeight }

    let name: String
    let tag: TagContent

    public init(_ name: String, @ViewBuilder tag: () -> TagContent) {
        self.name = name
        self.tag = tag()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(name)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            tag
        }
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
    }
}

public extension MealRow where TagContent == EmptyView {
    /// 태그 없는 줄 (`Show tag` 끔).
    init(_ name: String) { self.init(name) { EmptyView() } }
}

#Preview("List Row / Meal") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        MealRow("치킨샌드위치") { Tag("월요일") }
        MealRow("김치치즈밥")
        MealRow("아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄어요 끝") { Tag("일요일") }
    }
    .frame(width: 346)
    .padding()
}
