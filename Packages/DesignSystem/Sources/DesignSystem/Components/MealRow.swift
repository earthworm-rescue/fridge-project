import SwiftUI

/// `List Row/Meal` (Figma `1059:1888`) — 식단표 한 줄.
/// 요리 이름(`Round/Body Large` 18/28, `text/primary`) + 간격 8 + 태그 Slot(`Show tag`, 보통 `Tag` Neutral 요일).
/// 높이 28. 이름이 한 줄에 안 들어가면 끝을 …로 줄여요 (태그는 줄이지 않아요).
/// 다 만든 줄은 이름 위에 `HandDrawnStroke` Strike를 이름 글자 폭만큼 얹어요 (Figma `657:22242` `Pencil Strike`:
/// 이름 왼쪽 끝에서 시작, 줄 위에서 10 → 선 가운데가 줄 가운데보다 2 위).
public struct MealRow<TagContent: View>: View {
    /// Figma 줄 높이 28.
    public static var height: CGFloat { DSFont.bodyLarge.lineHeight }
    /// 긋기 선 위 끝 = 줄 위에서 10 (Figma `Pencil Strike` y 148, 줄 y 138).
    public static var strikeTop: CGFloat { (height - HandDrawnStroke.strikeSize.height) / 2 - DSSpacing.s0_5 }

    let name: String
    let strikeSeed: Int?
    let onNameFrame: ((CGRect) -> Void)?
    let tag: TagContent

    /// - Parameters:
    ///   - strikeSeed: 다 만든 줄이면 선 모양 값(`strokeSeed`), 아니면 `nil`.
    ///   - onNameFrame: 이름 글자가 화면(`.global`)에서 차지하는 자리를 알려 줘요 (연필 · 지우개 판정용).
    public init(_ name: String, strikeSeed: Int? = nil, onNameFrame: ((CGRect) -> Void)? = nil,
                @ViewBuilder tag: () -> TagContent) {
        self.name = name
        self.strikeSeed = strikeSeed
        self.onNameFrame = onNameFrame
        self.tag = tag()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(name)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: Self.height)
                .overlay(alignment: .topLeading) {
                    if let strikeSeed {
                        HandDrawnStroke(.strike(seed: strikeSeed))
                            .padding(.top, Self.strikeTop)
                            .transition(.opacity)
                    }
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onNameFrame?($0) }
            tag
        }
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
    }
}

public extension MealRow where TagContent == EmptyView {
    /// 태그 없는 줄 (`Show tag` 끔).
    init(_ name: String, strikeSeed: Int? = nil, onNameFrame: ((CGRect) -> Void)? = nil) {
        self.init(name, strikeSeed: strikeSeed, onNameFrame: onNameFrame) { EmptyView() }
    }
}

#Preview("List Row / Meal") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        MealRow("치킨샌드위치", strikeSeed: 0) { Tag("월요일") } // Figma 657:22242
        MealRow("김치치즈밥")
        MealRow("고사리나물", strikeSeed: 3)
        MealRow("아주 긴 요리 이름을 서른 글자까지 쓰면 이렇게 줄어요 끝") { Tag("일요일") }
    }
    .frame(width: 346)
    .padding()
}
