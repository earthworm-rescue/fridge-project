import SwiftUI

/// `Dropdown` (Figma `1704:33017`) + `Dropdown Item` (`1704:33012`) — 무언가에 붙어 떠 있는 고르기 목록 (결정 2026-12-13 · 12-14).
/// 장보기 쓰는 줄 아래 재료 추천이 처음 쓰는 곳이고, 식단표 2차 요리 이름 자동완성도 같이 쓸 수 있게 범용으로 만들었어요.
/// - 항목 내용은 슬롯(`content`) — 쓰는 쪽이 그림 · 글자를 넘겨요. 검색 · 순서 규칙도 쓰는 쪽이 정해 `items`로 넘겨요.
/// - 설정(`Dropdown.Configuration`): 최대 개수(기본 5), 칸 높이(기본 44, 44 미만은 44), 띄우는 방향(자동 · 아래 · 위).
/// - 고르기 · VoiceOver(항목 읽기 · 몇 개 떴는지 알림)는 컴포넌트가 맡아요.
/// - 틀: 세로, 간격 0, 폭은 가장 긴 칸에 맞춤(칸은 폭 채움), 바탕 `semantic/bg/subtle` 20% + 유리 (Figma `Dropdown` `1704:33017` Glass)(탭 바와 같은 방식), 모서리 24, 넘침 자름.
///   칸 Default는 바탕을 칠하지 않아 유리가 보여요 (`DropdownItemStyle`).
public struct Dropdown<Item: Identifiable, Content: View>: View {
    /// 코드 설정 (Figma 속성이 아니에요).
    public struct Configuration: Equatable, Sendable {
        public enum Placement: Equatable, Sendable {
            /// 아래가 기본, 아래 자리가 모자라면 위로.
            case automatic
            case below
            case above
        }

        public var maxCount: Int
        /// 칸 최소 높이. 44 미만이면 44 (터치 최소 크기).
        public var rowHeight: CGFloat
        public var placement: Placement

        public init(maxCount: Int = 5, rowHeight: CGFloat = DSSize.s11, placement: Placement = .automatic) {
            self.maxCount = max(0, maxCount)
            self.rowHeight = max(DSSize.s11, rowHeight)
            self.placement = placement
        }
    }

    /// 모서리 (Figma `radius/6` 24).
    public static var cornerRadius: CGFloat { DSRadius.s6 }

    let items: [Item]
    let configuration: Configuration
    let itemLabel: (Item) -> String
    let onSelect: (Item) -> Void
    let content: (Item) -> Content

    /// - Parameters:
    ///   - itemLabel: VoiceOver가 읽을 항목 이름 (예: "토마토, 냉장, 추천").
    ///   - onSelect: 항목을 눌렀어요. 닫기는 쓰는 쪽이 `items`를 비워서 해요.
    public init(_ items: [Item], configuration: Configuration = Configuration(),
                itemLabel: @escaping (Item) -> String,
                onSelect: @escaping (Item) -> Void,
                @ViewBuilder content: @escaping (Item) -> Content) {
        self.items = items
        self.configuration = configuration
        self.itemLabel = itemLabel
        self.onSelect = onSelect
        self.content = content
    }

    /// 보이는 항목 (최대 개수까지).
    var shown: [Item] { Array(items.prefix(configuration.maxCount)) }

    /// 목록 높이 — 칸 높이 × 개수 (칸 내용이 더 크면 그만큼 커져요).
    public static func height(count: Int, configuration: Configuration = Configuration()) -> CGFloat {
        CGFloat(min(count, configuration.maxCount)) * configuration.rowHeight
    }

    /// 띄울 방향 (순수 계산). 자동이면 아래 자리(`spaceBelow`)가 목록 높이보다 작고 위 자리가 더 넓을 때만 위로.
    public static func resolvedPlacementIsAbove(_ placement: Configuration.Placement, height: CGFloat,
                                                spaceBelow: CGFloat, spaceAbove: CGFloat) -> Bool {
        switch placement {
        case .below: false
        case .above: true
        case .automatic: spaceBelow < height && spaceAbove > spaceBelow
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(shown) { item in
                Button { onSelect(item) } label: {
                    DropdownItem(minHeight: configuration.rowHeight) { content(item) }
                }
                .buttonStyle(DropdownItemStyle())
                .accessibilityLabel(itemLabel(item))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
        .modifier(DropdownGlass())
        .accessibilityElement(children: .contain)
    }
}

/// `Dropdown Item` 한 칸 — 가로, 최소 높이 44, 위아래 8 · 좌우 16, 간격 8, 세로 가운데. 내용은 슬롯.
/// 바탕(Default · Pressed)은 `DropdownItemStyle`이 칠해요.
public struct DropdownItem<Content: View>: View {
    let minHeight: CGFloat
    let content: Content

    public init(minHeight: CGFloat = DSSize.s11, @ViewBuilder content: () -> Content) {
        self.minHeight = max(DSSize.s11, minHeight)
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) { content }
            .padding(.vertical, DSSpacing.s2)
            .padding(.horizontal, DSSpacing.s4)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// `Dropdown Item` 상태: Default 바탕 없음(틀의 유리가 보여요), Pressed 바탕 `semantic/bg/subtle-pressed` (Button/Link 눌림과 같은 토큰).
///
/// Figma `Dropdown Item` Default(`1704:32992`)는 바탕 `semantic/bg/default`(흰색 100%)라, 폭을 꽉 채운 칸들이 틀의 유리 ·
/// `bg/subtle` 20%를 다 덮어 휴대폰에서 유리가 하나도 안 보였어요 (2026-12-14 휴대폰 피드백 "드롭다운 glass effect 없음").
/// 그래서 Default는 바탕을 칠하지 않아요 — Figma 칸 바탕을 없앨지는 디자인 세션 확인 필요.
public struct DropdownItemStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Self.background(pressed: configuration.isPressed))
    }

    static func background(pressed: Bool) -> Color {
        pressed ? DSColor.Background.subtlePressed : .clear
    }
}

/// 틀 바탕: `semantic/bg/subtle` 20% + 유리 (Figma `Dropdown` `1704:33017`: 채움 `bg/subtle` 20%, 효과 Glass — 굴절 0.8 · 깊이 20 ·
/// 흐림 4 · 빛 −45° 0.8 · 분산 0.5) (iOS 26+ Liquid Glass `.regular`, 그 전은 `.ultraThinMaterial`) — 탭 바와 같은 방식.
/// 유리는 목록 내용 전체에 붙여 내용 뒤에 깔아요(바탕 안에 따로 두고 자르지 않아요).
struct DropdownGlass: ViewModifier {
    static var tint: Color { DSColor.Background.subtle.opacity(0.2) }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.s6)
        if #available(iOS 26.0, *) {
            content
                .background(Self.tint, in: shape)
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background { shape.fill(.ultraThinMaterial).overlay { shape.fill(Self.tint) } }
        }
    }
}

public extension View {
    /// 이 뷰(기준 자리)에 드롭다운을 붙여요 — 기준 뷰의 왼쪽 끝에 맞춰 아래(자리가 모자라면 위)로 떠요.
    /// `items`가 비면 안 보여요. 떠 있는 동안 기준 뷰를 담은 목록에서 이 줄을 `zIndex`로 올려 두세요 (아랫줄이 위에 그려지지 않게).
    /// - Parameters:
    ///   - visibleBottom: 보이는 영역 아래 끝(`.global` y, 예: 키보드 위 끝). 자동 방향을 정할 때 써요. nil이면 화면 아래 끝.
    ///   - visibleTop: 보이는 영역 위 끝(`.global` y).
    ///   - announcement: 목록이 뜨거나 개수가 바뀔 때 VoiceOver로 알릴 말 (예: "추천 3개"). nil이면 안 알려요.
    func dropdownAnchor<Item: Identifiable, Content: View>(
        _ items: [Item], configuration: Dropdown<Item, Content>.Configuration = .init(),
        visibleTop: CGFloat = 0, visibleBottom: CGFloat? = nil,
        announcement: ((Int) -> String)? = nil,
        itemLabel: @escaping (Item) -> String,
        onSelect: @escaping (Item) -> Void,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(DropdownAnchor(items: items, configuration: configuration, visibleTop: visibleTop,
                                visibleBottom: visibleBottom, announcement: announcement,
                                itemLabel: itemLabel, onSelect: onSelect, content: content))
    }
}

struct DropdownAnchor<Item: Identifiable, ItemContent: View>: ViewModifier {
    let items: [Item]
    let configuration: Dropdown<Item, ItemContent>.Configuration
    let visibleTop: CGFloat
    let visibleBottom: CGFloat?
    let announcement: ((Int) -> String)?
    let itemLabel: (Item) -> String
    let onSelect: (Item) -> Void
    let content: (Item) -> ItemContent

    @State private var anchor: CGRect = .zero
    @State private var listHeight: CGFloat = 0

    private var count: Int { min(items.count, configuration.maxCount) }

    private var resolvedListHeight: CGFloat {
        listHeight > 0 ? listHeight : Dropdown<Item, ItemContent>.height(count: count, configuration: configuration)
    }

    private var isAbove: Bool {
        let bottom = visibleBottom ?? (anchor.maxY + .greatestFiniteMagnitude)
        let height = listHeight > 0 ? listHeight : Dropdown<Item, ItemContent>.height(count: count, configuration: configuration)
        return Dropdown<Item, ItemContent>.resolvedPlacementIsAbove(configuration.placement, height: height,
                                                               spaceBelow: bottom - anchor.maxY,
                                                               spaceAbove: anchor.minY - visibleTop)
    }

    func body(content anchorView: Content) -> some View {
        anchorView
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { anchor = $0 }
            // 기준 뷰 왼쪽 위에 놓고, 아래면 기준 뷰 높이만큼 · 위면 목록 높이만큼 옮겨요 (둘 다 잰 값).
            .overlay(alignment: .topLeading) {
                if !items.isEmpty {
                    Dropdown(items, configuration: configuration, itemLabel: itemLabel, onSelect: onSelect, content: content)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                        .offset(y: isAbove ? -resolvedListHeight : anchor.height)
                        .transition(.opacity)
                }
            }
            .onChange(of: count) { _, new in
                guard new > 0, let announcement else { return }
                AccessibilityNotification.Announcement(announcement(new)).post()
            }
    }
}

private struct DropdownPreviewItem: Identifiable {
    let id: String
    let detail: String
}

#Preview("Dropdown") {
    let items = [DropdownPreviewItem(id: "양배추", detail: "냉장"), .init(id: "양파", detail: "냉장"),
                 .init(id: "양파 ", detail: "실온"), .init(id: "양송이 버섯", detail: "냉장"), .init(id: "양조간장", detail: "양념")]
    VStack(alignment: .leading, spacing: DSSpacing.s8) {
        Dropdown(items, itemLabel: { "\($0.id), \($0.detail), 추천" }, onSelect: { _ in }) { item in
            RoundedRectangle(cornerRadius: DSRadius.s1).fill(DSColor.Background.muted).frame(width: DSSize.s4, height: DSSize.s4)
            HStack(spacing: DSSpacing.s0_5) {
                Text(item.id.trimmingCharacters(in: .whitespaces))
                Text("・")
                Text(item.detail)
            }
            .dsFont(DSFont.bodyLarge)
            .foregroundStyle(DSColor.Text.primary)
        }
        Text("양").dsFont(DSFont.bodyLarge)
            .dropdownAnchor(Array(items.prefix(2)), itemLabel: { $0.id }, onSelect: { _ in }) { item in
                Text(item.id).dsFont(DSFont.bodyLarge)
            }
        Spacer()
    }
    .padding()
    .background(DSColor.Background.subtle)
}
