import SwiftUI

/// `Day Picker/_Element/Day Pill` (Figma `1573:22441`) — 요일 알약 하나.
/// 48×40 (안쪽 위아래 8 · 좌우 12, 글자 칸 24×24), 둥근 끝, 글자 `Round/Body`.
/// - Selected `1573:22437`: 바탕 `bg/inverse-strong`, 글자 `text/inverse`.
/// - Default `1573:22440`: 바탕 없음, 글자 `text/tertiary`.
///   (Figma 설명란엔 "gray/100"이라고 적혀 있지만 컴포넌트 채움 · 화면 그림은 바탕이 없어서 그림을 따라요.)
public struct DayPill: View {
    public enum State: CaseIterable, Sendable { case `default`, selected }

    /// Figma 알약 크기 48×40.
    public static let size = CGSize(width: DSSize.s12, height: DSSize.s10)

    let day: String
    let state: State

    public init(_ day: String, state: State = .default) {
        self.day = day
        self.state = state
    }

    public var body: some View {
        Text(day)
            .dsFont(DSFont.body)
            .foregroundStyle(state == .selected ? DSColor.Text.inverse : DSColor.Text.tertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: DSSize.s6, height: DSSize.s6)
            .padding(.horizontal, DSSpacing.s3)
            .padding(.vertical, DSSpacing.s2)
            .background(Capsule().fill(state == .selected ? DSColor.Background.inverseStrong : .clear))
    }
}

/// `Day Picker` (Figma `1573:22472`) — 키보드 위 요일 고르기 (월~일).
/// 386×48, 둥근 끝, 안쪽 4, 알약 간격 7 (Figma 그대로), 바탕 `rose/300` 20% + 유리 효과 (앱: `.ultraThinMaterial` 위에 얹어요).
///
/// 하나만 고르고, 안 골라도 돼요. 고른 요일을 다시 누르면 풀려요 (명세 10-6).
/// `selection`은 1(월)–7(일), 안 골랐으면 `nil`. 알약마다 터치 영역은 48×48(바깥 안쪽 4까지)이에요.
public struct DayPicker: View {
    /// Figma 알약 사이 7 (4단위 예외 — 사용자 결정 "Figma 값 그대로").
    public static let pillSpacing: CGFloat = 7
    /// 바깥 높이 48 (알약 40 + 위아래 4).
    public static let height: CGFloat = DSSize.s12
    /// 요일 글자 (월요일부터).
    public static let defaultDays = ["월", "화", "수", "목", "금", "토", "일"]

    @Binding var selection: Int?
    let days: [String]
    let accessibilityNames: [String]

    /// - Parameters:
    ///   - days: 알약 글자. 기본은 월~일.
    ///   - accessibilityNames: VoiceOver 이름 (기본 "월요일"…). `days`와 개수가 같아야 해요.
    public init(selection: Binding<Int?>,
                days: [String] = DayPicker.defaultDays,
                accessibilityNames: [String]? = nil) {
        self._selection = selection
        self.days = days
        self.accessibilityNames = accessibilityNames ?? days.map { $0 + "요일" }
    }

    public var body: some View {
        HStack(spacing: Self.pillSpacing) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let value = index + 1
                let isSelected = selection == value
                Button {
                    selection = isSelected ? nil : value
                } label: {
                    DayPill(day, state: isSelected ? .selected : .default)
                        .contentShape(Rectangle().inset(by: -DSSpacing.s1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityNames[index])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(DSSpacing.s1)
        .background {
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(DSColor.Background.accent.opacity(0.2))
        }
        .clipShape(Capsule())
    }
}

#Preview("Day Pill / Day Picker") {
    @Previewable @State var selection: Int? = 1
    VStack(spacing: DSSpacing.s6) {
        HStack {
            DayPill("월", state: .selected)
            DayPill("화")
        }
        DayPicker(selection: $selection)
        DayPicker(selection: .constant(nil))
    }
    .padding(DSSpacing.s2)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(DSColor.Background.default)
}
