import SwiftUI

/// `Segment Tabs` 한 항목.
public struct SegmentTabItem<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: String
    public let icon: ItemIcon?

    public init(id: ID, title: String, icon: ItemIcon? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
    }

    /// SF Symbol 아이콘 (미리보기·임시용).
    public init(id: ID, title: String, systemImage: String?) {
        self.init(id: id, title: title, icon: systemImage.map(ItemIcon.system))
    }
}

/// `Segment Tabs` + `Underline Tab Item` — 같은 폭 탭, 선택된 탭만 아이콘(20×20)과 밑줄.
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
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.height)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                // Figma `Underline Tab Item` 1031:1366 — 탭 높이 38의 아래 2pt(36–38)가 밑줄이고,
                                // `Segment Tabs` 1036:1419 경계선 1pt(38–39)는 그 아래에 따로 있어요.
                                // 경계선만큼 올려 그려야 밑줄 2pt가 다 보여요 (디자인 QA D4).
                                Rectangle().fill(DSColor.Text.primary)
                                    .frame(height: DSBorderWidth.s2)
                                    .padding(.bottom, DSBorderWidth.s1)
                            }
                        }
                        // 그리는 높이는 39pt(Figma), 터치 영역은 위아래로 넓혀 44pt
                        .contentShape(Rectangle().inset(by: -(DSSize.s11 - Self.height) / 2))
                }
                .buttonStyle(.plain)
                // 아이콘 + 레이블은 버튼 밖에 얹어 탭을 바꿀 때 바로 바뀌게 해요 (2026-12-07 결정).
                // 버튼 안에 두면 `.plain` 눌림 흐림이 풀리는 애니메이션에 실려 아이콘이 흐려졌다 나타나고
                // 레이블이 옆으로 미끄러졌어요. 밑줄은 버튼 안에 그대로 둬서 지금처럼 움직여요.
                .overlay(alignment: .top) {
                    HStack(spacing: DSSpacing.s1) {
                        if isSelected, let icon = item.icon {
                            // Figma `Underline Tab Item` 1031:1366 — 20×20, 선택된 탭에만
                            icon.view(symbolSize: 14, symbolWeight: .medium)
                                .foregroundStyle(DSColor.Icon.primary)
                        }
                        Text(item.title)
                            .dsFont(DSFont.body)
                            .foregroundStyle(isSelected ? DSColor.Text.primary : DSColor.Text.tertiary)
                    }
                    // Figma `Underline Tab Item` 1031:1366 — 위 8 + 내용 20(Round/Body 줄 높이) + 아래 8 + 밑줄 2,
                    // 그 아래 경계선 1 = 39. 내용을 위에서 8pt에 놓아 중심을 18pt에 맞춰요.
                    // (가운데 정렬하면 글꼴 기본 줄 높이·경계선 때문에 1.7pt 내려가요 — 디자인 QA D3)
                    .frame(height: DSSize.s5)
                    .padding(.top, DSSpacing.s2)
                    .padding(.horizontal, DSSpacing.s3)
                    // 부르는 쪽이 `withAnimation`으로 바꿔도 아이콘·레이블은 움직이지 않아요.
                    .transaction { $0.animation = nil }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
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

#Preview("Space Tab Bar · Image") {
    @Previewable @State var selection = "fridge"
    // 패키지에는 앱 그림이 없어 대신 SF Symbol을 컬러 그림처럼 넣어 봐요.
    SpaceTabBar(items: [
        SegmentTabItem(id: "fridge", title: "냉장", icon: .image(Image(systemName: "leaf.fill"))),
        SegmentTabItem(id: "freezer", title: "냉동", icon: .image(Image(systemName: "snowflake"))),
        SegmentTabItem(id: "pantry", title: "실온", icon: .image(Image(systemName: "birthday.cake.fill"))),
        SegmentTabItem(id: "seasoning", title: "조미료", icon: .image(Image(systemName: "takeoutbag.and.cup.and.straw.fill"))),
    ], selection: $selection)
}

#Preview("Space Tab Bar · Symbol") {
    @Previewable @State var selection = "fridge"
    SpaceTabBar(items: [
        SegmentTabItem(id: "fridge", title: "냉장", systemImage: "carrot.fill"),
        SegmentTabItem(id: "freezer", title: "냉동", systemImage: "snowflake"),
        SegmentTabItem(id: "pantry", title: "실온", systemImage: "basket.fill"),
        SegmentTabItem(id: "seasoning", title: "조미료", systemImage: "flask.fill"),
    ], selection: $selection)
}

#Preview("Space Tab Bar · 밑줄 2pt · 바로 바뀜") {
    // 밑줄 2pt가 경계선 위(탭 위에서 36–38pt)에 다 보이는지, 천천히 `withAnimation`으로 바꿔도
    // 아이콘·레이블이 흐려지거나 미끄러지지 않고 바로 바뀌는지 확인해요 (2026-12-07).
    @Previewable @State var selection = "fridge"
    let ids = ["fridge", "freezer", "pantry", "seasoning"]
    VStack(spacing: DSSpacing.s4) {
        SpaceTabBar(items: [
            SegmentTabItem(id: "fridge", title: "냉장", icon: .image(Image(systemName: "leaf.fill"))),
            SegmentTabItem(id: "freezer", title: "냉동", icon: .image(Image(systemName: "snowflake"))),
            SegmentTabItem(id: "pantry", title: "실온", icon: .image(Image(systemName: "birthday.cake.fill"))),
            SegmentTabItem(id: "seasoning", title: "조미료", icon: .image(Image(systemName: "takeoutbag.and.cup.and.straw.fill"))),
        ], selection: $selection)
        Button("다음 탭 (2초 애니메이션)") {
            let next = ids[((ids.firstIndex(of: selection) ?? 0) + 1) % ids.count]
            withAnimation(.linear(duration: 2)) { selection = next }
        }
    }
}

#Preview("Space Tab Bar · 조미료 선택") {
    // 내용이 위 8pt에 놓이는지(중심 18pt, Figma 1031:1366) 받침 있는 글자로도 확인해요.
    @Previewable @State var selection = "seasoning"
    SpaceTabBar(items: [
        SegmentTabItem(id: "fridge", title: "냉장", icon: .image(Image(systemName: "leaf.fill"))),
        SegmentTabItem(id: "freezer", title: "냉동", icon: .image(Image(systemName: "snowflake"))),
        SegmentTabItem(id: "pantry", title: "실온", icon: .image(Image(systemName: "birthday.cake.fill"))),
        SegmentTabItem(id: "seasoning", title: "조미료", icon: .image(Image(systemName: "takeoutbag.and.cup.and.straw.fill"))),
    ], selection: $selection)
}
