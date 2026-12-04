import SwiftUI

/// `Ingredient Sheet` — 재료를 눌렀을 때 공간 시트 안 아래쪽에 뜨는 정보 바.
/// 손잡이 · 제목 줄(이름, 휴지통, [칸 옮기기 | 닫기]) · 칸 이름 · 양 막대(없을 수 있음) · `다 썼어요!`.
/// 칸 옮기기는 앱이 `Menu`를 넣는 Slot이에요.
public struct InfoBar<MoveControl: View>: View {
    let title: String
    let subtitle: String?
    let quantity: Binding<QuantityLevel>?
    let onDelete: () -> Void
    let onClose: () -> Void
    let onUsedUp: () -> Void
    let moveControl: MoveControl

    public init(title: String, subtitle: String?, quantity: Binding<QuantityLevel>?,
                onDelete: @escaping () -> Void, onClose: @escaping () -> Void, onUsedUp: @escaping () -> Void,
                @ViewBuilder moveControl: () -> MoveControl) {
        self.title = title
        self.subtitle = subtitle
        self.quantity = quantity
        self.onDelete = onDelete
        self.onClose = onClose
        self.onUsedUp = onUsedUp
        self.moveControl = moveControl()
    }

    public var body: some View {
        VStack(spacing: 0) {
            SheetHandle()
            HStack(spacing: DSSpacing.s2) {
                VStack(alignment: .leading, spacing: DSSpacing.s0_5) {
                    Text(title)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(DSColor.Text.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DSColor.Text.secondary)
                    }
                }
                Spacer(minLength: 0)
                IconButton(systemName: "trash", label: "삭제", action: onDelete)
                IconPair {
                    moveControl
                } trailing: {
                    Button(action: onClose) { IconPairLabel(systemName: "xmark") }
                        .buttonStyle(PressDimStyle())
                        .accessibilityLabel("닫기")
                }
            }
            .padding(.horizontal, DSSpacing.s5)
            .frame(minHeight: DSSize.s12)

            VStack(spacing: DSSpacing.s5) {
                if let quantity {
                    QuantityBar(level: quantity)
                }
                Button(action: onUsedUp) {
                    Label("다 썼어요!", systemImage: "bolt.fill")
                }
                .buttonStyle(TextButtonStyle(.tinted))
            }
            .padding(.horizontal, DSSpacing.s5)
            .padding(.top, DSSpacing.s3)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(
            RoundedRectangle(cornerRadius: DSRadius.s8)
                .fill(DSColor.Background.default)
                .shadow(color: DSColor.Shadow.neutral, radius: DSSpacing.s4, y: DSSpacing.s1)
        )
    }
}

#Preview("Info Bar") {
    @Previewable @State var level = QuantityLevel.normal
    VStack(spacing: DSSpacing.s4) {
        InfoBar(title: "버터", subtitle: "유제품·계란", quantity: $level,
                onDelete: {}, onClose: {}, onUsedUp: {}) {
            Menu { Button("기타") {} } label: { IconPairLabel(systemName: "arrow.left.arrow.right") }
        }
        InfoBar(title: "고추장", subtitle: "장류·소스", quantity: nil,
                onDelete: {}, onClose: {}, onUsedUp: {}) {
            Menu { Button("기타") {} } label: { IconPairLabel(systemName: "arrow.left.arrow.right") }
        }
    }
    .padding(DSSpacing.s5)
    .background(DSColor.Background.card)
}
