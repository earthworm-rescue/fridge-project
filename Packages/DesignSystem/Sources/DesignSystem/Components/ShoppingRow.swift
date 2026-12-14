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
public struct ShoppingRow<Item: View>: View {
    /// 줄 높이 28 (줄 사이 16을 더하면 한 칸 44 — 결정 2026-12-14).
    public static var height: CGFloat { ReceiptColumns.rowHeight }
    /// `[●]` 점: 지름 9 동그라미 (사용자 결정 cc241d4 "점은 지금 디자인대로" — Figma에 보이는 점 9×9).
    public static var dotDiameter: CGFloat { 9 }
    /// 점 왼쪽 위 = 줄 왼쪽 위에서 (10, 10) → 가운데 (14.5, 14.5): 체크 칸 29의 가운데 · 줄 28의 가운데에서 0.5 아래
    /// (Figma `장보기/메인` 4줄 그음 화면 `1680:32492`: 줄 위 302 · 점 잉크 x 30~39 · y 312~321, 영수증 안쪽 20).
    public static var dotOrigin: CGPoint { CGPoint(x: 10, y: 10) }

    let category: String?
    let isChecked: Bool
    let onCheckTap: (() -> Void)?
    let item: Item

    /// - Parameters:
    ///   - isChecked: 체크 칸 `[●]`.
    ///   - onCheckTap: 체크 칸을 눌렀을 때 (누르는 자리 `ReceiptColumns.checkHitSize` 44 × 44). `nil`이면 체크 칸은 누르는 자리가 없어요
    ///     (탭은 줄로 가요).
    ///   - item: 재료 칸 내용 (남는 폭을 다 받아요).
    public init(category: String?, isChecked: Bool = false, onCheckTap: (() -> Void)? = nil,
                @ViewBuilder item: () -> Item) {
        self.category = category
        self.isChecked = isChecked
        self.onCheckTap = onCheckTap
        self.item = item()
    }

    public var body: some View {
        HStack(spacing: 0) {
            check
                .frame(width: ReceiptColumns.checkWidth, alignment: .leading)
                .frame(height: Self.height)
                .overlay(alignment: .topLeading) { dot }
                .overlay { checkHitArea }
                .padding(.trailing, ReceiptColumns.checkToName)
            item
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(category ?? "")
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .frame(width: ReceiptColumns.categoryWidth, alignment: .trailing)
                .padding(.leading, ReceiptColumns.nameToCategory)
                .accessibilityHidden(category == nil)
        }
        // 높이 28 — 안내 글자(Headline 32)를 넣으면 그만큼 커져요.
        .frame(maxWidth: .infinity, minHeight: Self.height)
    }

    private var check: some View {
        Text(ReceiptColumns.bracket)
            .dsFont(DSFont.monoBody)
            .foregroundStyle(DSColor.Text.primary)
            .fixedSize()
            .accessibilityHidden(true)
    }

    /// 체크 칸 누르는 자리 — 보이지 않는 44 × 44 (칸 29 × 28 가운데). 줄 밖(줄 사이 16의 반)까지 나가도 눌려요.
    @ViewBuilder
    private var checkHitArea: some View {
        if let onCheckTap {
            Color.clear
                .frame(width: ReceiptColumns.checkHitSize, height: ReceiptColumns.checkHitSize)
                .contentShape(Rectangle())
                .onTapGesture(perform: onCheckTap)
                .accessibilityHidden(true)
        }
    }

    /// 체크 칸(29 × 줄 높이 28) 위에 겹쳐 그리는 점 — 글자 `●` 대신 동그라미(`text/primary`).
    @ViewBuilder
    private var dot: some View {
        if isChecked {
            Circle()
                .fill(DSColor.Text.primary)
                .frame(width: Self.dotDiameter, height: Self.dotDiameter)
                .offset(x: Self.dotOrigin.x, y: Self.dotOrigin.y)
                .transition(.opacity)
                .accessibilityHidden(true)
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
/// (`HandDrawnStroke` Strike — `MealRow`와 같은 자리) + 넣은 줄이면 이름 뒤 8에 작은 회색 `넣음`(`Round/Caption` 12/16, `text/tertiary`).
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
                Text(label)
                    .dsFont(DSFont.caption)
                    .foregroundStyle(DSColor.Text.tertiary)
                    .lineLimit(1)
                    .fixedSize()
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
            label(leading)
                .fixedSize() // 큰 글자에서도 `[  ]`가 `[…`로 줄지 않게 (QA B1)
                .frame(width: ReceiptColumns.checkWidth, alignment: .leading)
                .frame(height: ReceiptColumns.rowHeight)
                .accessibilityHidden(true)
                .overlay(alignment: .topLeading) { dot }
                .overlay { checkHitArea }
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

    /// 줄 `[●]`와 같은 점 (지름 9, 칸 왼쪽 위에서 (10, 10)).
    @ViewBuilder
    private var dot: some View {
        if isChecked {
            Circle()
                .fill(DSColor.Text.primary)
                .frame(width: ShoppingRow<EmptyView>.dotDiameter, height: ShoppingRow<EmptyView>.dotDiameter)
                .offset(x: ShoppingRow<EmptyView>.dotOrigin.x, y: ShoppingRow<EmptyView>.dotOrigin.y)
                .transition(.opacity)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var checkHitArea: some View {
        if let checkAction {
            let hit = Color.clear
                .frame(width: ReceiptColumns.checkHitSize, height: ReceiptColumns.checkHitSize)
                .contentShape(Rectangle())
                .onTapGesture(perform: checkAction.action)
            if let name = checkAction.accessibilityLabel {
                hit
                    .accessibilityElement()
                    .accessibilityLabel(name)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { checkAction.action() }
            } else {
                hit.accessibilityHidden(true)
            }
        }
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
