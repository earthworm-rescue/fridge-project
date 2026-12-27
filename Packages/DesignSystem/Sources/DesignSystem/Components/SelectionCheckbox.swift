import SwiftUI

/// `Checkbox` (Figma `1896:58693`) — 목록에서 여러 개를 고르는 네모 체크. 20×20(`Size/5`), 모서리 4(`Radius/1`).
/// 영수증의 `[●]` 칸(Figma `Check Box` `1733:33246`)은 이름만 비슷한 다른 컴포넌트예요 → `CheckBox`.
/// 하나만 고르는 동그라미는 `Radio`예요.
/// - Off `1896:58690`: 테 1 `border/default`.
/// - On `1896:58691`: `bg/accent` + 흰 체크 16. Disabled `1896:58692`: 바탕만 `bg/disabled`.
/// - On_multiple `1896:58698` · Disabled_multiple `1896:58736`: 체크 대신 가로줄 (여러 개 중 일부만 고름).
///
/// 그림만 있어요 — 누르기 · VoiceOver는 이걸 담은 줄이 맡아요.
public struct SelectionCheckbox: View {
    public enum State: CaseIterable, Sendable { case off, on, disabled, onMultiple, disabledMultiple }

    /// 한 변 20 (`Size/5`).
    public static var side: CGFloat { DSSize.s5 }
    /// 안쪽 그림 16 (`Size/4`).
    public static var iconSide: CGFloat { DSSize.s4 }

    let state: State

    public init(_ state: State) { self.state = state }

    public init(isOn: Bool) { self.init(isOn ? .on : .off) }

    /// 바탕 색 (Off는 없음).
    static func fill(_ state: State) -> Color? {
        switch state {
        case .off: nil
        case .on, .onMultiple: DSColor.Background.accent
        case .disabled, .disabledMultiple: DSColor.Background.disabled
        }
    }

    static func icon(_ state: State) -> DSIcon? {
        switch state {
        case .off: nil
        case .on, .disabled: .check
        case .onMultiple, .disabledMultiple: .dash
        }
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.s1, style: .circular)
        ZStack {
            if let fill = Self.fill(state) {
                shape.fill(fill)
            } else {
                shape.strokeBorder(DSColor.Border.default, lineWidth: DSBorderWidth.s1)
            }
            if let icon = Self.icon(state) {
                icon.view(side: Self.iconSide).foregroundStyle(DSColor.Icon.inverse)
            }
        }
        .frame(width: Self.side, height: Self.side)
        .accessibilityHidden(true)
    }
}

#Preview("Checkbox") {
    HStack(spacing: DSSpacing.s4) {
        ForEach(SelectionCheckbox.State.allCases, id: \.self) { SelectionCheckbox($0) }
    }
    .padding()
}
