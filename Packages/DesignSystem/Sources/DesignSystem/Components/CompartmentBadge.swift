import SwiftUI

/// `Button/Link` — 칸 이름 뱃지 `이름 · 개수 ›` (높이 32, 알약 모양).
/// 1차에는 칸 바텀시트가 없어서 `action`을 안 주면 눌러도 반응이 없어요 (모양은 Default).
public struct CompartmentBadge: View {
    let title: String
    let count: Int
    let action: (() -> Void)?

    public init(title: String, count: Int, action: (() -> Void)? = nil) {
        self.title = title
        self.count = count
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: {
            HStack(spacing: DSSpacing.s1) {
                Text("\(title) · \(count)")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DSColor.Text.category)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DSColor.Text.category)
                    .frame(width: DSSize.s6, height: DSSize.s6)
                    .background(Circle().fill(DSColor.Background.cardChip))
            }
            .padding(.leading, DSSpacing.s3)
            .padding([.top, .bottom, .trailing], DSSpacing.s1)
            .frame(height: DSSize.s8)
            .background(Capsule().fill(DSColor.Background.default))
            // 그리는 높이는 32pt, 터치 영역은 위아래로 6pt씩 넓혀 44pt
            .contentShape(Rectangle().inset(by: -(DSSize.s11 - DSSize.s8) / 2))
        }
        .buttonStyle(BadgeStyle())
        .accessibilityLabel("\(title), \(count)개")
    }

    private struct BadgeStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .colorMultiply(configuration.isPressed ? DSColor.Background.subtlePressed : DSColor.Primitive.white)
        }
    }
}

#Preview("Compartment Badge") {
    VStack(alignment: .leading) {
        CompartmentBadge(title: "유제품·계란", count: 11)
        CompartmentBadge(title: "기타", count: 0)
    }
    .padding()
    .background(DSColor.Background.card)
}
