import SwiftUI

/// `Check Box` (Figma `1733:33246`, 불리언 `Checked`, 29 × 28) — 영수증 체크 칸 `[  ]` / `[●]`.
/// 목록에서 여러 개를 고르는 네모 체크(Figma `Checkbox` `1896:58693`)는 이름만 비슷한 다른 컴포넌트예요 → `SelectionCheckbox`.
/// `List Row/Shopping`의 모든 상태와 `List Header`(`1696:33818`)가 같이 써요 (결정 2f6bd16).
/// - 글자 `[  ]`: `Mono/Body` 12/20, `text/primary`, 칸 29 × 28 왼쪽 맞춤 (큰 글자에서도 `[…`로 줄지 않아요).
/// - 점: 글자 `●` 대신 지름 9 동그라미(`text/primary`), 칸 왼쪽 위에서 (10, 10) (사용자 결정 cc241d4).
/// - 누르기(선택): 보이지 않는 44 × 44 자리(칸 가운데) — 그림은 그대로. VoiceOver 이름이 없으면 누르는 자리만 있고 VoiceOver에는 안 보여요.
public struct CheckBox: View {
    /// 칸 크기 29 × 28.
    public static var size: CGSize { CGSize(width: ReceiptColumns.checkWidth, height: ReceiptColumns.rowHeight) }
    /// `[●]` 점 지름 9.
    public static var dotDiameter: CGFloat { 9 }
    /// 점 왼쪽 위 = 칸 왼쪽 위에서 (10, 10) → 가운데 (14.5, 14.5): 칸 29의 가운데 · 줄 28의 가운데에서 0.5 아래
    /// (Figma `장보기/메인` 4줄 그음 화면 `1680:32492`: 줄 위 302 · 점 잉크 x 30~39 · y 312~321, 영수증 안쪽 20).
    public static var dotOrigin: CGPoint { CGPoint(x: 10, y: 10) }

    /// 체크 칸 누르기.
    public struct Action {
        /// VoiceOver 버튼 이름. `nil`이면 누르는 자리만 있고(탭을 흡수) VoiceOver에는 안 보여요 (줄은 줄의 동작으로 읽어요).
        public var accessibilityLabel: String?
        public var perform: () -> Void

        public init(accessibilityLabel: String? = nil, perform: @escaping () -> Void) {
            self.accessibilityLabel = accessibilityLabel
            self.perform = perform
        }
    }

    let isChecked: Bool
    let bracket: String
    let action: Action?

    /// - Parameters:
    ///   - isChecked: Figma `Checked` — 점을 그려요.
    ///   - bracket: 칸 글자 (기본 `[  ]`).
    ///   - action: 누르기 (누르는 자리 `ReceiptColumns.checkHitSize` 44 × 44). `nil`이면 누르는 자리가 없어요.
    public init(isChecked: Bool = false, bracket: String = ReceiptColumns.bracket, action: Action? = nil) {
        self.isChecked = isChecked
        self.bracket = bracket
        self.action = action
    }

    public var body: some View {
        Text(bracket)
            .dsFont(DSFont.monoBody)
            .foregroundStyle(DSColor.Text.primary)
            .lineLimit(1)
            .fixedSize() // 큰 글자에서도 `[  ]`가 `[…`로 줄지 않게 (QA B1)
            .frame(width: Self.size.width, alignment: .leading)
            .frame(height: Self.size.height)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { dot }
            .overlay { hitArea }
    }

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

    /// 보이지 않는 44 × 44 (칸 29 × 28 가운데). 줄 밖(줄 사이 16의 반)까지 나가도 눌려요.
    @ViewBuilder
    private var hitArea: some View {
        if let action {
            let hit = Color.clear
                .frame(width: ReceiptColumns.checkHitSize, height: ReceiptColumns.checkHitSize)
                .contentShape(Rectangle())
                .onTapGesture(perform: action.perform)
            if let name = action.accessibilityLabel {
                hit
                    .accessibilityElement()
                    .accessibilityLabel(name)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { action.perform() }
            } else {
                hit.accessibilityHidden(true)
            }
        }
    }
}

#Preview("Check Box") {
    HStack(spacing: DSSpacing.s4) {
        CheckBox()
        CheckBox(isChecked: true)
        CheckBox(isChecked: true, action: .init(accessibilityLabel: "모두 안 산 걸로") {})
    }
    .padding()
}
