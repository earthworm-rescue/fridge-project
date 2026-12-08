import SwiftUI

/// `Chip` (Figma `1065:1803`) — 고른 항목 칩. 재료 추가 화면 아래에서 고른 재료를 보여 주고 ✕로 빼요.
/// 바탕 `Background.chip`, 글자 `Text.onChip` 16pt, 좌우 8 · 위아래 4, 글자와 ✕ 사이 2, 완전히 둥글게 (높이 28).
/// `Show remove` → `onRemove`가 있을 때만 ✕를 보여요.
public struct Chip: View {
    let label: String
    let removeAccessibilityLabel: String?
    let onRemove: (() -> Void)?

    /// - Parameters:
    ///   - removeAccessibilityLabel: ✕의 VoiceOver 이름. 없으면 "<label> 빼기".
    public init(_ label: String, removeAccessibilityLabel: String? = nil, onRemove: (() -> Void)? = nil) {
        self.label = label
        self.removeAccessibilityLabel = removeAccessibilityLabel
        self.onRemove = onRemove
    }

    /// 칩 높이 28 (글자 줄 20 + 위아래 4).
    public static var rowHeight: CGFloat { DSSize.s7 }

    public var body: some View {
        HStack(spacing: DSSpacing.s0_5) {
            Text(label)
                .dsFont(DSFont.body)
                .foregroundStyle(DSColor.Text.onChip)
                .lineLimit(1)
                .fixedSize()
            if let onRemove {
                Button(action: onRemove) {
                    // (임시) Figma `Icon/stroke/close`(손그림 ✕)는 앱에 아직 없어 SF Symbol로 대신해요.
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DSColor.Text.onChip)
                        .frame(width: DSSize.s4, height: DSSize.s4)
                        // 그리는 크기는 16pt, 누르는 영역은 44pt
                        .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s4) / 2))
                }
                .buttonStyle(PressDimStyle())
                .accessibilityLabel(removeAccessibilityLabel ?? "\(label) 빼기")
            }
        }
        .padding(.horizontal, DSSpacing.s2)
        .padding(.vertical, DSSpacing.s1)
        .background(Capsule().fill(DSColor.Background.chip))
        .accessibilityElement(children: .contain)
    }
}

#Preview("Chip") {
    VStack(alignment: .leading, spacing: DSSpacing.s4) {
        HStack(spacing: DSSpacing.s1) {
            Chip("슬라이스치즈") {}
            Chip("계란") {}
        }
        Chip("Label") // Show remove 끔
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DSSpacing.s1) {
                ForEach(["슬라이스치즈", "계란", "딸기우유", "새송이버섯", "양파", "대파"], id: \.self) { name in
                    Chip(name) {}
                }
            }
        }
        .contentMargins(.horizontal, DSSpacing.s5, for: .scrollContent)
    }
    .padding(.vertical)
}
