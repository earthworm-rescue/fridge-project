import SwiftUI

/// `Category Card` — 칸 카드. 위에 칸 뱃지, 아래 선반(Slot).
/// 선반은 카드 밖으로 넘치지 않게 잘라요. 칸이 비어 있으면(개수 0) 뱃지의 점 · 개수를 빼요 (Figma `Show count` 끔, `1456:32166`).
public struct CompartmentCard<Shelf: View>: View {
    /// 칸 그리는 방식 (명세 4-4-1).
    public enum Style: Sendable {
        /// 냉장: 배경 `Background.card`, 모서리 20, 안쪽 여백 8, 세로 간격 8.
        case card
        /// `.card`와 같은 모양에 바탕만 바꿔요 — 채움 색 위에 무늬 그림을 카드 크기로 늘려 깔고 모서리 20으로 잘라요.
        /// 냉동 (Figma `648:4481` · `648:4662`): 채움 `primitive/cyan/100`, 무늬 `Texture`(카드와 같은 크기, 반복 없음).
        case texturedCard(fill: Color, texture: Image)
        /// 실온 · 양념 (Figma `648:7817` · `648:12471`): 채움 · 모서리 · 안쪽 여백 없음, 세로 간격 8,
        /// 칸 폭을 꽉 채운 아래 테두리(선반 판) 8pt 안쪽 `primitive/brown/600`. 재료는 판 위에 서요.
        case plank
    }

    let title: String
    let count: Int
    let style: Style
    let onBadgeTap: (() -> Void)?
    let shelf: Shelf

    public init(title: String, count: Int, style: Style = .card, onBadgeTap: (() -> Void)? = nil,
                @ViewBuilder shelf: () -> Shelf) {
        self.title = title
        self.count = count
        self.style = style
        self.onBadgeTap = onBadgeTap
        self.shelf = shelf()
    }

    /// 선반 판 두께 — Figma 아래 테두리 8 (변수 없는 값이라 같은 값의 `Size/2`).
    public static var plankThickness: CGFloat { DSSize.s2 }

    /// 뱃지에 점 · 개수를 보일지 — 재료가 없는 칸은 빼요 (Figma `Show count` 끔).
    static func showsCount(_ count: Int) -> Bool { count > 0 }

    public var body: some View {
        switch style {
        case .card:
            content
                .padding(DSSpacing.s2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: DSRadius.s5).fill(DSColor.Background.card))
                .clipShape(RoundedRectangle(cornerRadius: DSRadius.s5))
        case let .texturedCard(fill, texture):
            content
                .padding(DSSpacing.s2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background {
                    ZStack {
                        fill
                        // Figma Texture = 카드 크기 그대로 (늘려 씀). 그림 모서리의 흰 부분은 아래 clipShape로 잘려요.
                        texture.resizable()
                    }
                    .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: DSRadius.s5))
        case .plank:
            content
                .padding(.bottom, Self.plankThickness)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(DSColor.Primitive.brown600)
                        .frame(height: Self.plankThickness)
                        .accessibilityHidden(true)
                }
                .clipped()
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            CompartmentBadge(title: title, count: count, showsCount: Self.showsCount(count), action: onBadgeTap)
                .frame(height: DSSize.s8)
            shelf
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

#Preview("Compartment Card") {
    VStack(spacing: DSSpacing.s2) {
        CompartmentCard(title: "유제품, 계란", count: 3) {
            ShelfLayout {
                IngredientIllustration(name: "우유", cell: .init(width: 1, height: 2)).shelfCell(1, 2)
                IngredientIllustration(name: "무염버터", cell: .init(width: 2, height: 1)).shelfCell(2, 1)
                IngredientIllustration(name: "계란", cell: .init(width: 2, height: 1)).shelfCell(2, 1)
            }
        }
        .frame(width: 239, height: 157)
        CompartmentCard(title: "음료", count: 0) { EmptyView() }
            .frame(width: 239, height: 157)
    }
    .padding()
}

#Preview("Compartment Card — Textured") {
    // 앱에서는 냉동 무늬 에셋(`space_freezer_card_texture_half` / `_wide`)을 넘겨요. 미리보기는 패키지 안이라 그라데이션으로 대신해요.
    let texture = Image(systemName: "circle.fill")
    HStack(spacing: DSSpacing.s2) {
        CompartmentCard(title: "간식, 얼음", count: 1,
                        style: .texturedCard(fill: DSColor.Primitive.cyan100, texture: texture)) {
            ShelfLayout {
                IngredientIllustration(name: "아이스크림", cell: .init(width: 2, height: 2)).shelfCell(2, 2)
            }
        }
        CompartmentCard(title: "밥, 빵", count: 0,
                        style: .texturedCard(fill: DSColor.Primitive.cyan100, texture: texture)) { EmptyView() }
    }
    .frame(width: 362, height: 153)
    .padding()
}

#Preview("Compartment Card — Plank") {
    VStack(spacing: DSSpacing.s2) {
        CompartmentCard(title: "간식, 차", count: 2, style: .plank) {
            ShelfLayout {
                IngredientIllustration(name: "과자", cell: .init(width: 2, height: 2)).shelfCell(2, 2)
                IngredientIllustration(name: "초콜릿", cell: .init(width: 1, height: 2)).shelfCell(1, 2)
            }
        }
        .frame(width: 362, height: 153)
        CompartmentCard(title: "단맛, 시럽", count: 0, style: .plank) { EmptyView() }
            .frame(width: 362, height: 153)
    }
    .padding()
    .background(DSColor.Primitive.amber100)
}
