import SwiftUI
import DesignSystem

/// 정리 얼럿 회색 카드 (시안 `장보기/메인/재료입력완료_정리_칸확인` 1775:34266, `장보기 indicator` 1791:36614 `Credit`).
/// DS 컴포넌트가 아니에요 — 시안 단계라 이 화면 안에만 그려요. Figma `Dialog`에 Content `Slot`이 들어오면 그 자리에 넣어요
/// (그 전엔 화면에 안 붙여요, 2026-12-22 사용자).
///
/// 값: 바탕 `bg/subtle` · 모서리 12 · 여백 위아래 12 · 좌우 16 · 줄 사이 16.
/// 재료 줄: 그림(긴 변 32) + 8 + 이름 `Round/Headline` `text/primary`.
/// 칸 줄: 원래 칸 | 화살표 동그라미 24 | 바꾼 칸 — 양쪽 폭 같음, 라벨 `Round/Label` `text/tertiary`, 4 아래 값 `Round/Body Large`
/// `text/primary` 가운데 정렬(길면 두 줄로), 화살표는 세로 가운데.
/// 점 줄(`TidyPageDotsView`): 재료가 하나면 없음.
struct TidyMoveCard<Illustration: View>: View {
    let name: String
    let from: String
    let to: String
    let dots: [TidyPageDots.Dot]
    @ViewBuilder let illustration: () -> Illustration

    /// 재료 그림 긴 변 — Figma 16×32 / 32×16 (`Size/8`).
    static var illustrationSide: CGFloat { DSSize.s8 }
    /// 화살표 동그라미 24 = 아이콘 16 + 사방 4 (`Size/4` + `Spacing/1`), 모서리 12.
    static var arrowIconSide: CGFloat { DSSize.s4 }
    /// 화살표 동그라미 지름 24 (`Size/6`) = 아이콘 16 + 사방 4.
    static var arrowSide: CGFloat { DSSize.s6 }
    /// 원래 칸 · 바꾼 칸 세로 맞춤.
    static var columnAlignment: VerticalAlignment { .top }

    var body: some View {
        VStack(spacing: DSSpacing.s4) {
            HStack(spacing: DSSpacing.s2) {
                illustration()
                Text(name)
                    .dsFont(DSFont.headline)
                    .foregroundStyle(DSColor.Text.primary)
                    .lineLimit(1)
                    .fixedSize()
            }
            // 두 칸은 위쪽 맞춤 (사용자 2026-12-22 "두 칸 위쪽 맞춤") — 한쪽 이름만 두 줄이어도 라벨 높이가 같아요.
            // 화살표는 지금처럼 줄 높이의 세로 가운데.
            // 칸 사이 24 = 화살표 동그라미 자리, 화살표는 겹쳐서 가운데.
            HStack(alignment: Self.columnAlignment, spacing: Self.arrowSide) {
                place(label: ShoppingView.tidyFromLabel, value: from)
                place(label: ShoppingView.tidyToLabel, value: to)
            }
            .overlay {
                DSIcon.arrow.view(side: Self.arrowIconSide)
                    .foregroundStyle(DSColor.Icon.inverse)
                    .padding(DSSpacing.s1)
                    .background(Circle().fill(DSColor.Background.inverseStrong))
            }
            if !dots.isEmpty {
                TidyPageDotsView(dots: dots)
            }
        }
        .padding(.horizontal, DSSpacing.s4)
        .padding(.vertical, DSSpacing.s3)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: DSRadius.s3).fill(DSColor.Background.subtle))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(ShoppingView.tidyFromLabel) \(from), \(ShoppingView.tidyToLabel) \(to)")
    }

    private func place(label: String, value: String) -> some View {
        VStack(spacing: DSSpacing.s1) {
            Text(label)
                .dsFont(DSFont.label)
                .foregroundStyle(DSColor.Text.tertiary)
                .lineLimit(1)
            Text(value)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("정리 카드") {
    VStack(spacing: DSSpacing.s4) {
        TidyMoveCard(name: "오렌지주스", from: "냉장>음료", to: "냉장>기타", dots: []) {
            IngredientIllustration(name: "오렌지주스", assetName: "orange_juice", cell: .init(width: 1, height: 2),
                                   fitSide: DSSize.s8)
        }
        TidyMoveCard(name: "우유", from: "냉장>유제품, 계란", to: "냉장>김치, 장류, 기타",
                     dots: TidyPageDots.dots(count: 20, current: 4, windowStart: 2)) {
            IngredientIllustration(name: "우유", assetName: "milk", cell: .init(width: 1, height: 2), fitSide: DSSize.s8)
        }
    }
    .frame(width: 272)
    .padding()
}
