import SwiftUI

/// 영수증 표의 칸 (장보기 `List Header` · `List Row/Shopping`이 같이 써요, Figma `1696:33818` · `1059:1909`):
/// 체크 29 · 사이 32 · 이름(남는 폭, 402 화면에서 229) · 사이 8 · 분류 64 (디자인 QA D4). 줄 높이 28.
public enum ReceiptColumns {
    public static let checkWidth: CGFloat = 29
    public static var checkToName: CGFloat { DSSpacing.s8 }
    public static var nameToCategory: CGFloat { DSSpacing.s2 }
    public static let categoryWidth: CGFloat = 64
    public static var rowHeight: CGFloat { DSSize.s7 }
    /// 체크 칸 글자 `[  ]` (IBM Plex Mono 12 — 괄호 사이 빈칸 둘).
    public static let bracket = "[  ]"
    /// 체크 칸을 누르는 자리 44 × 44 (보이는 칸 29 × 28 가운데에 맞춰 넓혀요 — 그림은 그대로).
    /// 가로: 칸 양옆 7.5씩 → 오른쪽 끝이 이름 칸 시작(29 + 8)보다 0.5 앞. 세로: 위아래 8씩 → 줄 사이 16의 반.
    public static var checkHitSize: CGFloat { DSSize.s11 }
}

/// `List Row/Shopping` (Figma `1059:1907` 세트) — 장보기 영수증 한 줄: 체크 `[  ]` / `[●]` · 재료 칸(슬롯) · 분류.
/// - Default `1059:1909` · Checked `1059:1916` · Stored `1690:32709`: 재료 칸에 `ShoppingRowItem`(이름 · 긋기 선 · `넣음`)을 넣어요
///   — `ShoppingRow(_:category:state:)`.
/// - Placeholder `1678:38727` · 쓰는 줄: 재료 칸에 안내 글자 · 입력 칸을 넣어요.
/// - 줄 밀기는 재료 칸만 움직여요 (Figma `1680:30813` · `1680:31759`: 체크 · 분류는 제자리) — 쓰는 쪽이 재료 칸을 `SwipeActionsRow`로 감싸요.
/// 분류: `Round/Body Large` 18/28, 오른쪽 맞춤, 모르면 비움, 선 없음. VoiceOver 이름 · 동작은 쓰는 쪽이 붙여요.
/// 분류가 없을 때 흐린 안내 글자(`categoryPlaceholder`, `text/placeholder` — 장보기 `분류`, Figma `1756:33998`)를 보일 수 있고,
/// `onCategoryTap`을 주면 분류 칸이 눌려요 (누르는 자리 64 × 44, 칸 고르기 시트).
public struct ShoppingRow<Item: View>: View {
    /// 줄 높이 28 (줄 사이 16을 더하면 한 칸 44 — 결정 2026-12-14).
    public static var height: CGFloat { ReceiptColumns.rowHeight }
    /// `[●]` 점: 지름 9 동그라미 — 공용 `CheckBox`와 같아요.
    public static var dotDiameter: CGFloat { CheckBox.dotDiameter }
    /// 점 왼쪽 위 = 줄 왼쪽 위에서 (10, 10) — 공용 `CheckBox`와 같아요.
    public static var dotOrigin: CGPoint { CheckBox.dotOrigin }

    let category: String?
    let categoryPlaceholder: String?
    let isChecked: Bool
    let onCheckTap: (() -> Void)?
    let onCategoryTap: (() -> Void)?
    let item: Item

    /// - Parameters:
    ///   - isChecked: 체크 칸 `[●]`.
    ///   - onCheckTap: 체크 칸을 눌렀을 때 (누르는 자리 `ReceiptColumns.checkHitSize` 44 × 44). `nil`이면 체크 칸은 누르는 자리가 없어요
    ///     (탭은 줄로 가요).
    ///   - categoryPlaceholder: 분류가 없을 때 흐린 안내 글자 (`text/placeholder`). nil이면 비움.
    ///   - onCategoryTap: 분류 칸을 눌렀을 때 (누르는 자리 분류 칸 64 × 44). nil이면 탭은 줄로 가요.
    ///   - item: 재료 칸 내용 (남는 폭을 다 받아요).
    public init(category: String?, categoryPlaceholder: String? = nil, isChecked: Bool = false,
                onCheckTap: (() -> Void)? = nil, onCategoryTap: (() -> Void)? = nil,
                @ViewBuilder item: () -> Item) {
        self.category = category
        self.categoryPlaceholder = categoryPlaceholder
        self.isChecked = isChecked
        self.onCheckTap = onCheckTap
        self.onCategoryTap = onCategoryTap
        self.item = item()
    }

    /// 분류 칸 누르는 자리를 위아래로 넓히는 값 8 (28 → 44).
    public static var categoryHitOutset: CGFloat { (ReceiptColumns.checkHitSize - ReceiptColumns.rowHeight) / 2 }

    /// 분류 칸 글자 색 — 분류가 있으면 `text/primary`, 안내 글자면 `text/placeholder`.
    public static func categoryColor(hasCategory: Bool) -> Color {
        hasCategory ? DSColor.Text.primary : DSColor.Text.placeholder
    }

    public var body: some View {
        HStack(spacing: 0) {
            // 공용 `Check Box` (Figma `1733:33246`) — 머리(`ListHeader`)와 같은 뷰. 줄의 체크 칸은 VoiceOver에 안 보여요(줄 동작으로).
            CheckBox(isChecked: isChecked, action: onCheckTap.map { CheckBox.Action(perform: $0) })
                .padding(.trailing, ReceiptColumns.checkToName)
            item
                .frame(maxWidth: .infinity, alignment: .leading)
            categoryCell
                .padding(.leading, ReceiptColumns.nameToCategory)
        }
        // 높이 28 — 안내 글자(Headline 32)를 넣으면 그만큼 커져요.
        .frame(maxWidth: .infinity, minHeight: Self.height)
    }

    @ViewBuilder
    private var categoryCell: some View {
        let text = Text(category ?? categoryPlaceholder ?? "")
            .dsFont(DSFont.bodyLarge)
            .foregroundStyle(Self.categoryColor(hasCategory: category != nil))
            .lineLimit(1)
            .frame(width: ReceiptColumns.categoryWidth, alignment: .trailing)
        if let onCategoryTap {
            Button(action: onCategoryTap) {
                // 칸 64 × 28에서 위아래 8씩 넓혀 44 (줄 사이 16의 반 — 체크 칸과 같은 방식). 그림 · 자리는 그대로.
                text.padding(.vertical, Self.categoryHitOutset)
                    .contentShape(Rectangle())
                    .padding(.vertical, -Self.categoryHitOutset)
            }
            .buttonStyle(.plain)
                .accessibilityHidden(true) // VoiceOver는 줄의 사용자 지정 동작으로 ("분류 고르기")
        } else {
            text.accessibilityHidden(category == nil)
        }
    }
}

public extension ShoppingRow where Item == ShoppingRowItem {
    /// 글자 이름 줄 (Default · Checked · Stored).
    init(_ name: String, category: String?, state: ShoppingRowItem.State = .default,
         onNameFrame: ((CGRect) -> Void)? = nil, onCheckTap: (() -> Void)? = nil) {
        self.init(category: category, isChecked: state.isChecked, onCheckTap: onCheckTap) {
            ShoppingRowItem(name, state: state, onNameFrame: onNameFrame)
        }
    }
}

/// 재료 칸 기본 내용 (Figma `Item Group`): 이름(`Round/Body Large` 18/28 한 줄 …) + 그은 줄이면 이름 위 손그림 긋기 선
/// (`HandDrawnStroke` Strike — `MealRow`와 같은 자리) + 넣은 줄이면 이름 뒤 8에 `Tag`(Neutral, 분홍 체크 아이콘 + `넣음`, 높이 24).
public struct ShoppingRowItem: View {
    /// 줄 상태 (재료 칸 그림 · 체크 점은 `state.isChecked`).
    public enum State: Equatable, Sendable {
        case `default`
        case checked(strikeSeed: Int)
        /// 넣은 줄 — `label`은 이름 뒤 작은 글자 (`넣음`).
        case stored(strikeSeed: Int, label: String = "넣음")

        public var strikeSeed: Int? {
            switch self {
            case .default: nil
            case .checked(let seed), .stored(let seed, _): seed
            }
        }

        public var isChecked: Bool { self != .default }
    }


    /// 긋기 선 위 끝 — `MealRow`와 같아요 (줄 위에서 10).
    public static var strikeTop: CGFloat {
        (ReceiptColumns.rowHeight - HandDrawnStroke.strikeSize.height) / 2 - DSSpacing.s0_5
    }

    /// 이름과 `넣음` 사이 8 (Figma `1690:32709`, 디자인 QA D5).
    public static var storedLabelSpacing: CGFloat { DSSpacing.s2 }

    let name: String
    let state: State
    let onNameFrame: ((CGRect) -> Void)?

    /// - Parameter onNameFrame: 이름 글자가 화면(`.global`)에서 차지하는 자리 (연필 · 수정테이프 판정용).
    public init(_ name: String, state: State = .default, onNameFrame: ((CGRect) -> Void)? = nil) {
        self.name = name
        self.state = state
        self.onNameFrame = onNameFrame
    }

    public var body: some View {
        HStack(spacing: Self.storedLabelSpacing) {
            ShoppingRowName(name)
                .overlay(alignment: .topLeading) {
                    if let seed = state.strikeSeed {
                        HandDrawnStroke(.strike(seed: seed))
                            .padding(.top, Self.strikeTop)
                            .transition(.opacity)
                    }
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onNameFrame?($0) }
            if case .stored(_, let label) = state {
                // Figma `State=Stored` `1690:32709` 안 `Tag` `1690:32716` (Style=Neutral, 아이콘 `Icon/illust/check_circle` `962:4222`,
                // 높이 24 → 줄 28 가운데 y 2) — 결정 ed4fad1. 이름이 길면 이름이 먼저 줄어요(`Tag`는 제 크기).
                Tag(label, icon: DSIcon.checkCircle.image)
            }
        }
        .frame(minHeight: ReceiptColumns.rowHeight)
    }
}

/// 줄 이름 글자 (`Round/Body Large` 18/28, `text/primary`, 한 줄 …). 비어 있으면 높이만 차지해요.
public struct ShoppingRowName: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .dsFont(DSFont.bodyLarge)
            .foregroundStyle(DSColor.Text.primary)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

/// `List Header` (Figma `1696:33818`) — 표 머리: `[  ]` · 제목(`ITEM`) + 4 + 붙는 버튼(슬롯, 장보기는 정렬) · 오른쪽 `CATEGORY`.
/// 체크 칸 `[●]` · 누르기는 선택 (`isChecked` · `checkAction`, 장보기 "모두 샀어요" — 사용자 결정 2026-12-14).
/// 글자는 `Mono/Body` 12/20, `text/primary`. 칸은 `ReceiptColumns`와 같아요. 높이 28.
public struct ListHeader<Accessory: View>: View {
    /// `IconButton` Plain(그리는 원 28, 누르는 자리 44)을 Figma 자리(28)에 맞추려고 당기는 값 — 누르는 자리는 44 그대로.
    public static var accessoryOutset: CGFloat { (DSSize.s11 - DSSize.s7) / 2 }
    /// 머리 안 아이콘 버튼 색 (Figma `List Header` Sort Button 아이콘 `icon/primary`).
    static var accessoryIconColor: Color { DSColor.Icon.primary }

    /// 머리 체크 칸 누르기 (선택) — 장보기 "모두 샀어요".
    public struct CheckAction {
        /// VoiceOver 버튼 이름. `nil`이면 누르는 자리만 있고(탭을 흡수) VoiceOver에는 안 보여요.
        public var accessibilityLabel: String?
        public var action: () -> Void

        public init(accessibilityLabel: String?, action: @escaping () -> Void) {
            self.accessibilityLabel = accessibilityLabel
            self.action = action
        }
    }

    let title: String
    let trailing: String
    let leading: String
    let isChecked: Bool
    let checkAction: CheckAction?
    let accessory: Accessory

    /// - Parameters:
    ///   - isChecked: 머리 체크 칸 `[●]` — 점은 `ShoppingRow`와 같은 지름 9 동그라미 · 같은 자리.
    ///   - checkAction: 체크 칸 누르기 (누르는 자리 `ReceiptColumns.checkHitSize` 44 × 44, 보이는 칸 가운데). `nil`이면 없음.
    public init(_ title: String, trailing: String, leading: String = ReceiptColumns.bracket,
                isChecked: Bool = false, checkAction: CheckAction? = nil,
                @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.trailing = trailing
        self.leading = leading
        self.isChecked = isChecked
        self.checkAction = checkAction
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(spacing: 0) {
            // 공용 `Check Box` (Figma `1733:33246`) — 줄(`ShoppingRow`)과 같은 뷰.
            CheckBox(isChecked: isChecked, bracket: leading,
                     action: checkAction.map { CheckBox.Action(accessibilityLabel: $0.accessibilityLabel, perform: $0.action) })
                .padding(.trailing, ReceiptColumns.checkToName)
            HStack(spacing: DSSpacing.s1) {
                label(title)
                accessory
                    // Figma `List Header` 정렬 아이콘 = `semantic/icon/primary` (DS Plain 기본 secondary는 그대로)
                    .environment(\.iconButtonIconColor, Self.accessoryIconColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            label(trailing)
                .fixedSize()
                .padding(.leading, ReceiptColumns.nameToCategory)
        }
        .frame(maxWidth: .infinity, minHeight: ReceiptColumns.rowHeight, maxHeight: ReceiptColumns.rowHeight)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .dsFont(DSFont.monoBody)
            .foregroundStyle(DSColor.Text.primary)
            .lineLimit(1)
    }
}

public extension ListHeader where Accessory == EmptyView {
    init(_ title: String, trailing: String, leading: String = ReceiptColumns.bracket,
         isChecked: Bool = false, checkAction: CheckAction? = nil) {
        self.init(title, trailing: trailing, leading: leading, isChecked: isChecked, checkAction: checkAction) { EmptyView() }
    }
}

#Preview("List Row / Shopping") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        ListHeader("ITEM", trailing: "CATEGORY") {
            IconButton(.sort, label: "정렬", style: .plain) {}
                .padding(-ListHeader<EmptyView>.accessoryOutset)
        }
        ListHeader("ITEM", trailing: "CATEGORY", isChecked: true,
                   checkAction: .init(accessibilityLabel: "모두 안 산 걸로") {})
        ShoppingRow("당근", category: "냉장")
        ShoppingRow("토마토", category: "냉장", state: .checked(strikeSeed: 1))
        ShoppingRow("사과", category: "냉장", state: .stored(strikeSeed: 4))
        ShoppingRow("아주 긴 재료 이름을 서른 글자까지 쓰면 이렇게", category: "양념")
        ShoppingRow("", category: nil)
        ShoppingRow(category: nil) {
            Text("이번주에 필요한 재료는?")
                .dsFont(DSFont.headline)
                .foregroundStyle(DSColor.Text.placeholder)
        }
    }
    .frame(width: 362)
    .padding()
}
