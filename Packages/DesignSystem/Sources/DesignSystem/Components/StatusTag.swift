import SwiftUI

/// `Status Tag` (Figma `1058:2054`) — 상태 알약. Tone이 색과 아이콘을 정하고, 글자는 Label.
/// 안쪽 여백 위아래 4 · 좌우 8, 아이콘 12pt와 글자 간격 2, 글자 `Round/Caption`.
/// (임시) 아이콘은 Figma `Icon/illust/positive · caution · warning` 그림이 앱에 없어 SF Symbol로 대신해요
/// (`docs/decisions.md` "공간 탭 · 공간 목록 아이콘"과 같은 방식, 그림이 들어오면 바꿔요).
public struct StatusTag: View {
    /// Figma variant `Tone`.
    public enum Tone: Sendable, CaseIterable {
        /// 초록, 체크
        case success
        /// 노랑, !
        case warning
        /// 빨강, 경고
        case danger

        var background: Color {
            switch self {
            case .success: DSColor.Background.successSubtle
            case .warning: DSColor.Background.warningSubtle
            case .danger: DSColor.Background.dangerSubtle
            }
        }

        var foreground: Color {
            switch self {
            case .success: DSColor.Text.success
            case .warning: DSColor.Text.warning
            case .danger: DSColor.Text.danger
            }
        }

        var systemImage: String {
            switch self {
            case .success: "checkmark.square.fill"
            case .warning: "exclamationmark.circle.fill"
            case .danger: "exclamationmark.triangle.fill"
            }
        }
    }

    let tone: Tone
    let label: String

    public init(tone: Tone, label: String) {
        self.tone = tone
        self.label = label
    }

    /// 양 단계 → 태그: 넉넉 = success, 보통 = warning, 조금 = danger.
    /// 글자는 앱 다른 곳과 같은 `조금 / 보통 / 넉넉` (Figma 칸 상세의 `부족` 대신 — `docs/decisions.md` 2026-12-07).
    public init(level: QuantityLevel) {
        self.init(tone: Self.tone(for: level), label: level.label)
    }

    static func tone(for level: QuantityLevel) -> Tone {
        switch level {
        case .low: .danger
        case .normal: .warning
        case .plenty: .success
        }
    }

    public var body: some View {
        HStack(spacing: DSSpacing.s0_5) {
            Image(systemName: tone.systemImage)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(tone.foreground)
                .frame(width: DSSize.s3, height: DSSize.s3)
            Text(label)
                .dsFont(DSFont.caption)
                .foregroundStyle(tone.foreground)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, DSSpacing.s2)
        .padding(.vertical, DSSpacing.s1)
        .background(Capsule().fill(tone.background))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

#Preview("Status Tag") {
    VStack(spacing: DSSpacing.s4) {
        HStack(spacing: DSSpacing.s2) {
            StatusTag(tone: .success, label: "Label")
            StatusTag(tone: .warning, label: "Label")
            StatusTag(tone: .danger, label: "Label")
        }
        HStack(spacing: DSSpacing.s2) {
            ForEach(QuantityLevel.allCases.reversed(), id: \.self) { StatusTag(level: $0) }
        }
    }
    .padding()
}
