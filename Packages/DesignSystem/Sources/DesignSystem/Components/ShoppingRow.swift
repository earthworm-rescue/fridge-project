import SwiftUI

/// 영수증 표의 칸 (장보기 `List Header` · `List Row/Shopping`이 같이 써요, Figma `1696:33818` · `1059:1909`):
/// 체크 29 · 사이 32 · 이름(남는 폭) · 사이 8 · 분류 70. 줄 높이 28.
public enum ReceiptColumns {
    public static let checkWidth: CGFloat = 29
    public static var checkToName: CGFloat { DSSpacing.s8 }
    public static var nameToCategory: CGFloat { DSSpacing.s2 }
    public static let categoryWidth: CGFloat = 70
    public static var rowHeight: CGFloat { DSSize.s7 }
    /// 체크 칸 글자 `[  ]` (IBM Plex Mono 12 — 괄호 사이 빈칸 둘).
    public static let bracket = "[  ]"
}

/// `List Row/Shopping` (Figma `1059:1907` 세트) — 장보기 영수증 한 줄.
/// - Default `1059:1909`: `[  ]` · 이름 · 분류.
/// - Checked `1059:1916`: `[●]` + 이름 위 손그림 긋기 선(`HandDrawnStroke` Strike — `MealRow`와 같은 자리).
/// - Stored `1690:32709`: Checked + 이름 뒤 작은 회색 `넣음` (`Round/Caption` 12/16, `text/tertiary`, 사이 4).
/// - Placeholder `1678:38727`: 이름 칸에 안내 글자 (쓰는 쪽이 이름 슬롯에 넣어요).
/// 이름: `Round/Body Large` 18/28 한 줄, 넘치면 …. 분류: 같은 글자, 오른쪽 맞춤, 모르면 비움. 분류 칸에는 선이 없어요.
/// 이름 자리는 슬롯이라 쓰는 줄은 입력 칸을 넣어요. VoiceOver 이름 · 동작은 쓰는 쪽이 붙여요.
public struct ShoppingRow<Name: View>: View {
    public enum State: Equatable, Sendable {
        case `default`
        case checked(strikeSeed: Int)
        /// 넣은 줄 — `label`은 이름 뒤 작은 글자 (`넣음`).
        case stored(strikeSeed: Int, label: String = "넣음")

        var strikeSeed: Int? {
            switch self {
            case .default: nil
            case .checked(let seed), .stored(let seed, _): seed
            }
        }

        var isChecked: Bool { self != .default }
    }

    /// 줄 높이 28 (줄 사이 16을 더하면 한 칸 44 — 결정 2026-12-14).
    public static var height: CGFloat { ReceiptColumns.rowHeight }
    /// 긋기 선 위 끝 — `MealRow`와 같아요 (줄 위에서 10).
    public static var strikeTop: CGFloat { (height - HandDrawnStroke.strikeSize.height) / 2 - DSSpacing.s0_5 }
    /// `[●]` 점의 x (Figma `Dot` x 9).
    static var dotX: CGFloat { 9 }

    let category: String?
    let state: State
    let onNameFrame: ((CGRect) -> Void)?
    let name: Name

    public init(category: String?, state: State = .default, onNameFrame: ((CGRect) -> Void)? = nil,
                @ViewBuilder name: () -> Name) {
        self.category = category
        self.state = state
        self.onNameFrame = onNameFrame
        self.name = name()
    }

    public var body: some View {
        HStack(spacing: 0) {
            check
                .frame(width: ReceiptColumns.checkWidth, alignment: .leading)
                .padding(.trailing, ReceiptColumns.checkToName)
            HStack(spacing: DSSpacing.s1) {
                name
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
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(category ?? "")
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .frame(width: ReceiptColumns.categoryWidth, alignment: .trailing)
                .padding(.leading, ReceiptColumns.nameToCategory)
        }
        // 높이 28 — 안내 글자(Headline 32)를 넣으면 그만큼 커져요.
        .frame(maxWidth: .infinity, minHeight: Self.height)
    }

    private var check: some View {
        Text(ReceiptColumns.bracket)
            .dsFont(DSFont.monoBody)
            .foregroundStyle(DSColor.Text.primary)
            .overlay(alignment: .leading) {
                if state.isChecked {
                    Text("●")
                        .dsFont(DSFont.monoBody)
                        .foregroundStyle(DSColor.Text.primary)
                        .offset(x: Self.dotX)
                        .transition(.opacity)
                }
            }
            .fixedSize()
            .accessibilityHidden(true)
    }
}

public extension ShoppingRow where Name == ShoppingRowName {
    /// 글자 이름 줄.
    init(_ name: String, category: String?, state: State = .default, onNameFrame: ((CGRect) -> Void)? = nil) {
        self.init(category: category, state: state, onNameFrame: onNameFrame) { ShoppingRowName(name) }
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
/// 글자는 `Mono/Body` 12/20, `text/primary`. 칸은 `ReceiptColumns`와 같아요. 높이 28.
public struct ListHeader<Accessory: View>: View {
    /// `IconButton` Plain(그리는 원 28, 누르는 자리 44)을 Figma 자리(28)에 맞추려고 당기는 값 — 누르는 자리는 44 그대로.
    public static var accessoryOutset: CGFloat { (DSSize.s11 - DSSize.s7) / 2 }

    let title: String
    let trailing: String
    let leading: String
    let accessory: Accessory

    public init(_ title: String, trailing: String, leading: String = ReceiptColumns.bracket,
                @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.trailing = trailing
        self.leading = leading
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(spacing: 0) {
            label(leading)
                .frame(width: ReceiptColumns.checkWidth, alignment: .leading)
                .padding(.trailing, ReceiptColumns.checkToName)
                .accessibilityHidden(true)
            HStack(spacing: DSSpacing.s1) {
                label(title)
                accessory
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
    init(_ title: String, trailing: String, leading: String = ReceiptColumns.bracket) {
        self.init(title, trailing: trailing, leading: leading) { EmptyView() }
    }
}

#Preview("List Row / Shopping") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        ListHeader("ITEM", trailing: "CATEGORY") {
            IconButton(.sort, label: "정렬", style: .plain) {}
                .padding(-ListHeader<EmptyView>.accessoryOutset)
        }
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
