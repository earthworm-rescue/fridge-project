import SwiftUI

/// 영수증 종이 (장보기 `Shopping Sheet`, Figma `1680:32492`) — 흰 바탕에 구역을 세로로 쌓아요.
/// 안쪽 위 12 · 좌우 20 · 아래 40, 구역 사이 16 (결정 2026-12-14 "16.44"). 구역 사이 점선은 쓰는 쪽이 `ReceiptDivider`로 넣어요
/// (어느 구역 사이에 선이 들어가는지가 화면마다 달라서).
public struct ReceiptPaper<Content: View>: View {
    /// 구역 사이 (Figma `Spacing/4` 16).
    public static var sectionSpacing: CGFloat { DSSpacing.s4 }
    public static var insets: EdgeInsets {
        EdgeInsets(top: DSSpacing.s3, leading: DSSpacing.s5, bottom: DSSpacing.s10, trailing: DSSpacing.s5)
    }

    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing) { content }
            .padding(Self.insets)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(DSColor.Background.default)
    }
}

/// 영수증 점선 (`Divider` in `Shopping Sheet`): 점 2 · 사이 4 · 두께 1 · 둥근 끝 · `semantic/border/strong` (결정 2026-12-13).
/// 폭은 놓인 자리를 채워요, 레이아웃 높이 0(선 두께 1은 자리 위아래로). 꾸밈이라 VoiceOver에서 숨겨요.
public struct ReceiptDivider: View {
    public static let dash: [CGFloat] = [2, 4]
    public static var lineWidth: CGFloat { DSBorderWidth.s1 }

    public init() {}

    public var body: some View {
        // 레이아웃 높이 0: 높이 0 자리 위에 두께 1 선을 겹쳐 그려요(자리 위아래로 0.5씩) — 점선마다 1pt씩 밀리지 않게 (디자인 QA D3).
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 0)
            .overlay {
                DividerLine()
                    .stroke(DSColor.Border.strong,
                            style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, dash: Self.dash))
                    .frame(height: Self.lineWidth)
            }
            .accessibilityHidden(true)
    }

    private struct DividerLine: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// 영수증 수량 줄 (`QTY`, Figma `1680:32492`): `** QTY : NEED 7 ITEM, BUY 4 ITEM.` — `Mono/Body` 12/20, `text/primary`, 한 줄.
/// VoiceOver는 쓰는 쪽이 준 문장으로 읽어요 (예: "재료 7개 중 4개 샀어요").
public struct QuantityLine: View {
    let need: Int
    let buy: Int
    let spokenLabel: String

    public init(need: Int, buy: Int, accessibilityLabel: String) {
        self.need = need
        self.buy = buy
        self.spokenLabel = accessibilityLabel
    }

    /// 보이는 글자.
    public static func text(need: Int, buy: Int) -> String {
        "** QTY : NEED \(need) ITEM, BUY \(buy) ITEM."
    }

    public var body: some View {
        Text(Self.text(need: need, buy: buy))
            .dsFont(DSFont.monoBody)
            .foregroundStyle(DSColor.Text.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
    }
}

#Preview("Receipt") {
    ReceiptPaper {
        ReceiptDivider()
        QuantityLine(need: 7, buy: 4, accessibilityLabel: "재료 7개 중 4개 샀어요")
        ReceiptDivider()
        ListHeader("ITEM", trailing: "CATEGORY") {
            IconButton(.sort, label: "정렬", style: .plain) {}
                .padding(-ListHeader<EmptyView>.accessoryOutset)
        }
        ReceiptDivider()
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ShoppingRow("당근", category: "냉장")
            ShoppingRow("토마토", category: "냉장", state: .checked(strikeSeed: 1))
            ShoppingRow("사과", category: "냉장", state: .stored(strikeSeed: 2))
            ShoppingRow("밀가루 (박력분)", category: "실온")
            ShoppingRow("무언가", category: nil)
        }
        ReceiptDivider()
    }
}
