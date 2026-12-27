import SwiftUI

/// `Radio` (Figma `1130:16357`) — 하나 고르기 표시. 지름 20(`Size/5`), 테를 안쪽으로 그려요.
/// - Off `1130:16351`: 테 1(`Border Width/1`) `border/default` — 고를 수 있음.
/// - On `1130:16353`: 테 7 `border/selected` — 고름 (가운데 흰 6).
/// - Disabled `1130:16355`: 테 7 `border/default` — 흐림 (지금 자리라 고를 수 없음).
public struct Radio: View {
    public enum State: CaseIterable, Sendable { case off, on, disabled }

    /// 지름 20 (`Size/5`).
    public static var diameter: CGFloat { DSSize.s5 }
    /// On · Disabled 테 두께 7 — Figma도 변수 없는 값이라 토큰이 없어요 (`Border Width`는 1 · 2뿐).
    public static let filledRingWidth: CGFloat = 7

    let state: State

    public init(_ state: State) { self.state = state }

    /// 테 색.
    public static func ringColor(_ state: State) -> Color {
        state == .on ? DSColor.Border.selected : DSColor.Border.default
    }

    /// 테 두께.
    public static func ringWidth(_ state: State) -> CGFloat {
        state == .off ? DSBorderWidth.s1 : filledRingWidth
    }

    public var body: some View {
        Circle()
            .strokeBorder(Self.ringColor(state), lineWidth: Self.ringWidth(state))
            .frame(width: Self.diameter, height: Self.diameter)
            .accessibilityHidden(true)
    }
}

/// `List Row/Option` (Figma `1130:16576`) — 무리 머리(`ListGroupHeader`) 아래 고르는 줄 (칸 고르기 · 칸 옮기기의 칸).
/// 높이 40(`Size/10`), 좌우 4 · 위아래 0, 사이 8: [가지 선 16×40 `border/default`(Figma `Show branch`, `Branch` Middle · Last)]
/// · 이름 `Round/Body Large` `text/primary` + [8 + `현재칸` 태그(`Tag` Neutral, 분홍 체크 아이콘, Figma `Show tag`)] (남는 폭, 넘치면 자름)
/// · [오른쪽 `Action` 슬롯 — 기본은 `Radio`(Figma `Show action`), 여러 개 고르기는 `SelectionCheckbox`].
/// 줄 상태: 고름 = `Radio(.on)`, 지금 칸 = 태그 + (고를 수 없으면) `Radio(.disabled)` 흐림.
public struct ListOptionRow<Action: View>: View {
    /// Figma `Branch` — 가운데(선이 아래로 이어짐) / 마지막(선이 여기서 끝남).
    public enum Branch: CaseIterable, Sendable {
        case middle, last

        var assetName: String {
            switch self {
            case .middle: "list_branch_middle"
            case .last: "list_branch_last"
            }
        }
    }

    /// 줄 높이 40 (`Size/10`).
    public static var height: CGFloat { DSSize.s10 }
    /// 가지 선 그림 16×40 (Figma `Branch` 벡터 그대로).
    public static var branchSize: CGSize { CGSize(width: DSSize.s4, height: DSSize.s10) }

    let title: String
    let branch: Branch?
    let tag: String?
    let strikeSeed: Int?
    let maxLines: Int
    let action: Action
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale

    /// - Parameters:
    ///   - branch: 가지 선 (nil = Figma `Show branch` 끔).
    ///   - tag: 이름 뒤 태그 글자 (예: `현재칸`). nil이면 없음.
    ///   - strikeSeed: 이름에 긋기 선을 얹어요 (다 만든 요리의 선 모양, `MealRow`와 같은 자리). nil이면 없음.
    ///   - maxLines: 이름을 몇 줄까지 보일지. 기본 1 = Figma 그대로(높이 40, 넘치면 자름). 2면 긴 이름이 둘째 줄로 내려가고
    ///     줄 높이만큼 행이 커져요. 그래도 넘치면 끝을 '…'로 줄여요 (결정 2026-12-28, 식단표 옮기기 시트).
    ///   - action: 오른쪽 슬롯 (보통 `Radio`). `EmptyView`면 Figma `Show action` 끔.
    public init(_ title: String, branch: Branch? = .middle, tag: String? = nil, strikeSeed: Int? = nil,
                maxLines: Int = 1, @ViewBuilder action: () -> Action) {
        self.title = title
        self.branch = branch
        self.tag = tag
        self.strikeSeed = strikeSeed
        self.maxLines = maxLines
        self.action = action()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) {
            if let branch {
                Image(branch.assetName, bundle: .module)
                    .renderingMode(.template)
                    .resizable()
                    .foregroundStyle(DSColor.Border.default)
                    .frame(width: Self.branchSize.width, height: Self.branchSize.height)
                    .accessibilityHidden(true)
            }
            if maxLines > 1 { wrappedName } else { singleLineName }
            action
        }
        .padding(.horizontal, DSSpacing.s1)
        .frame(minHeight: Self.height, maxHeight: maxLines > 1 ? nil : Self.height)
    }

    private var singleLineName: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(title)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(1)
                .fixedSize()
                .overlay {
                    if let strikeSeed {
                        HandDrawnStroke(.strike(seed: strikeSeed), color: DSColor.Text.primary).offset(y: -DSSpacing.s0_5)
                    }
                }
            if let tag {
                Tag(tag, icon: DSIcon.checkCircle.image)
            }
        }
        // 최소 폭 0: 긴 이름이 줄을 넓혀 오른쪽 슬롯을 밀어내지 않고, 남는 폭에서 잘려요.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
    }

    /// 한 줄이면 높이가 40 그대로, 둘째 줄은 글자 줄 높이만큼만 더해요. 긋기 선은 `MealRow`처럼 줄마다 그 줄 글자 폭으로.
    private var wrappedName: some View {
        let lineHeight = DSFont.bodyLarge.lineMetrics(for: dynamicTypeSize).lineHeight
        return HStack(alignment: .top, spacing: DSSpacing.s2) {
            Text(title)
                .dsFont(DSFont.bodyLarge)
                .foregroundStyle(DSColor.Text.primary)
                .lineLimit(maxLines)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .overlay {
                    if let strikeSeed {
                        GeometryReader { proxy in
                            let widths = Self.strikeWidths(title, width: proxy.size.width, maxLines: maxLines, dynamicTypeSize: dynamicTypeSize, scale: displayScale)
                            ForEach(widths.indices, id: \.self) { index in
                                HandDrawnStroke(.strike(seed: strikeSeed), color: DSColor.Text.primary)
                                    .frame(width: widths[index], height: lineHeight)
                                    .offset(y: CGFloat(index) * lineHeight - DSSpacing.s0_5)
                            }
                        }
                    }
                }
                .clipped() // 한 줄 모양과 같게 (선이 왼쪽 · 체크박스 쪽으로 안 삐져나와요)
            if let tag {
                Tag(tag, icon: DSIcon.checkCircle.image)
            }
        }
        .padding(.vertical, max((Self.height - lineHeight) / 2, 0))
    }

    /// 보이는 줄마다 긋기 선 폭 = 그 줄 글자 폭 (SwiftUI 글자 칸처럼 픽셀로 올림). 마지막 줄이 '…'로 줄면 줄 폭 전체예요.
    static func strikeWidths(_ title: String, width: CGFloat, maxLines: Int, dynamicTypeSize: DynamicTypeSize, scale: CGFloat = 3) -> [CGFloat] {
        let lines = MealNameLines.lines(title, dynamicTypeSize: dynamicTypeSize, width: width)
        return lines.prefix(maxLines).enumerated().map { index, line in
            index == maxLines - 1 && lines.count > maxLines
                ? width : min((MealNameLines.width(line, dynamicTypeSize: dynamicTypeSize) * scale).rounded(.up) / scale, width)
        }
    }
}

extension ListOptionRow where Action == Radio {
    /// 기본 슬롯 `Radio`.
    public init(_ title: String, branch: Branch? = .middle, tag: String? = nil, radio: Radio.State) {
        self.init(title, branch: branch, tag: tag) { Radio(radio) }
    }
}

#Preview("List Row/Option") {
    VStack(spacing: 0) {
        ListOptionRow("유제품, 계란", tag: "현재칸", radio: .disabled)
        ListOptionRow("음료", radio: .on)
        ListOptionRow("고기, 생선", radio: .off)
        ListOptionRow("채소, 과일", branch: .last, radio: .off)
    }
    .padding(.horizontal, DSSpacing.s5)
}
