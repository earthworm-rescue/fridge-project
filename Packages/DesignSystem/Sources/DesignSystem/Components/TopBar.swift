import SwiftUI

/// `Top Bar` (Figma `814:1326`) — 화면 위 바. 흰 바탕 `bg/default`, 안쪽 좌우 24 · 위아래 8, 높이 56 (내용 40).
/// 왼쪽 · 오른쪽 자리는 Slot이에요. 오른쪽 묶음 안 간격은 8 (`Progress`).
/// - `Screen=Meal Plan` `814:1284`: 왼쪽 `DateField`, 오른쪽 `ProgressCounter`(적은 요리가 있을 때) + `IconButton(.plus, style: .accent)`.
/// - `Screen=Dish Picker` `1573:22727` (요리 카드 고르기): 왼쪽 비움, 오른쪽 `ProgressCounter(count:fraction:)` + 체크 버튼
///   (`IconButton(.check, style: .accent)` — Figma `Done Button` `bg/accent` 40 + 흰 체크 24). 오른쪽만 넣는 `init(trailing:)`을 써요.
public struct TopBar<Leading: View, Trailing: View>: View {
    /// Figma 높이 56 (위아래 8 + 내용 40).
    public static var height: CGFloat { DSSize.s10 + DSSpacing.s2 * 2 }

    let leading: Leading
    let trailing: Trailing

    public init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s2) {
            leading
            Spacer(minLength: 0)
            HStack(spacing: DSSpacing.s2) { trailing }
        }
        .padding(.horizontal, DSSpacing.s6)
        .padding(.vertical, DSSpacing.s2)
        .frame(height: Self.height)
        .background(DSColor.Background.default)
    }
}

public extension TopBar where Leading == EmptyView {
    /// 왼쪽이 빈 위 바 (`Screen=Dish Picker`, 오른쪽 맞춤).
    init(@ViewBuilder trailing: () -> Trailing) {
        self.init(leading: { EmptyView() }, trailing: trailing)
    }
}

/// `Date Field` (Figma `814:1281`, `Top Bar` 안) — 얇은 `border/info` 1pt 상자, 안쪽 위아래 4 · 왼쪽 8 · 오른쪽 16, 간격 8.
/// 작은 글씨 `Date.`(`Mono/Caption`, `text/info`) + 값(`Round/Headline`, `text/primary`). 위로 맞춰요.
/// 누르는 동작은 없어요 (명세 10-3). VoiceOver는 `accessibilityLabel`을 읽어요.
/// - `Tone.info` (식단표 `Screen=Meal Plan`): 테 `border/info` · `Date.` `text/info`.
/// - `Tone.strong` (장보기 `Screen=Shopping` `814:1306`): 테 `border/strong` · `Date.` `text/primary` (영수증 검정).
public struct DateField: View {
    public enum Tone: Sendable { case info, strong }

    let value: String
    let accessibilityText: String?
    let tone: Tone

    public init(_ value: String, accessibilityLabel: String? = nil, tone: Tone = .info) {
        self.value = value
        self.accessibilityText = accessibilityLabel
        self.tone = tone
    }

    static func border(_ tone: Tone) -> Color { tone == .info ? DSColor.Border.info : DSColor.Border.strong }
    static func caption(_ tone: Tone) -> Color { tone == .info ? DSColor.Text.info : DSColor.Text.primary }

    public var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.s2) {
            Text("Date.")
                .dsFont(DSFont.monoCaption)
                .foregroundStyle(Self.caption(tone))
            Text(value)
                .dsFont(DSFont.headline)
                .foregroundStyle(DSColor.Text.primary)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.vertical, DSSpacing.s1)
        .padding(.leading, DSSpacing.s2)
        .padding(.trailing, DSSpacing.s4)
        .overlay(Rectangle().strokeBorder(Self.border(tone), lineWidth: DSBorderWidth.s1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? value)
    }
}

#Preview("Top Bar / Meal Plan") {
    VStack(spacing: DSSpacing.s6) {
        TopBar {
            DateField("26.10 / 2주차", accessibilityLabel: "2026년 10월 2주차")
        } trailing: {
            ProgressCounter(done: 0, total: 20)
            IconButton(.plus, label: "요리 카드 고르기", style: .accent) {}
        }
        // 빈 장: 카운터 없이 + 만
        TopBar {
            DateField("26.10 / 2주차")
        } trailing: {
            IconButton(.plus, label: "요리 카드 고르기", style: .accent) {}
        }
    }
    .frame(width: 402)
    .background(DSColor.Background.subtle)
}

#Preview("Top Bar / Shopping") {
    // 검정 테 날짜 + `정리・n`(Inverse) + `+` (Figma `814:1306`).
    TopBar {
        DateField("26.10 / 2주차", tone: .strong)
    } trailing: {
        Button("정리・4") {}.buttonStyle(TextButtonStyle(.inverse, size: .medium))
        IconButton(.plus, label: "재료 보기", style: .accent) {}
    }
    .frame(width: 402)
}

#Preview("Top Bar / Dish Picker") {
    // 왼쪽 비움 + Count Only 카운터 + 체크 버튼 (Figma 1573:22727).
    TopBar {
        ProgressCounter(count: 2, fraction: 0.4)
        IconButton(.check, label: "다 골랐어요", style: .accent) {}
    }
    .frame(width: 402)
}
