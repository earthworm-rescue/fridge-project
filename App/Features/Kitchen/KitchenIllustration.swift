import SwiftUI
import DesignSystem

/// 부엌 그림 조각 하나 (`docs/assets-kitchen.md` 2장 표). 좌표는 그림 왼쪽 위 기준 pt, 크기는 PDF 그대로.
struct KitchenPiece: Identifiable {
    let asset: String
    let frame: CGRect
    /// 이 영역을 누르는 동안 이 조각이 어두워져요.
    let pressArea: KitchenArea?

    var id: String { asset }

    /// 그리는 순서 (아래 → 위). Figma 순서 그대로.
    static let drawingOrder: [KitchenPiece] = [
        .init(asset: "kitchen_background", frame: CGRect(x: 0, y: 0, width: 1150, height: 650), pressArea: nil),
        .init(asset: "kitchen_cabinet_lower", frame: CGRect(x: 255.53, y: 393.36, width: 382.03, height: 246.05), pressArea: .pantryLower),
        .init(asset: "kitchen_fridge_body", frame: CGRect(x: 0, y: 175.45, width: 256.90, height: 464.18), pressArea: nil),
        .init(asset: "kitchen_freezer_drawer", frame: CGRect(x: 1.99, y: 483.93, width: 252.07, height: 154.04), pressArea: .freezer),
        .init(asset: "kitchen_fridge_left_door", frame: CGRect(x: 3.59, y: 179.18, width: 124.27, height: 303.98), pressArea: .fridge),
        .init(asset: "kitchen_fridge_right_door", frame: CGRect(x: 127.62, y: 178.80, width: 128.00, height: 305.69), pressArea: .fridge),
        .init(asset: "kitchen_cabinet_upper", frame: CGRect(x: 887.37, y: 34.08, width: 264.13, height: 240.33), pressArea: .pantryUpper),
        .init(asset: "kitchen_background_front", frame: CGRect(x: 0, y: 0, width: 1150, height: 650), pressArea: nil),
        .init(asset: "kitchen_basket", frame: CGRect(x: 232.00, y: 495.53, width: 157.76, height: 152.06), pressArea: .basket),
        .init(asset: "kitchen_seasoning_shelf", frame: CGRect(x: 258.97, y: 187.75, width: 375.37, height: 82.88), pressArea: .seasoning),
    ]
}

/// 부엌 그림 (1150×650, 1pt = 1pt) + 누르는 영역 버튼. 옆 스크롤은 바깥에서 해요.
struct KitchenIllustration: View {
    var showHitAreas = false
    let onSelect: (KitchenArea) -> Void

    @State private var pressedArea: KitchenArea?

    /// 눌린 조각을 어둡게 하는 정도 (기존 `PressDimStyle`처럼 살짝).
    private static let pressedBrightness: Double = -0.12

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(KitchenPiece.drawingOrder) { piece in
                Image(piece.asset)
                    .resizable()
                    .frame(width: piece.frame.width, height: piece.frame.height)
                    .brightness(piece.pressArea != nil && piece.pressArea == pressedArea ? Self.pressedBrightness : 0)
                    .offset(x: piece.frame.minX, y: piece.frame.minY)
                    .allowsHitTesting(false)
            }
            // 누르는 영역: 우선순위가 낮은 것부터 깔아서 장바구니가 맨 위에 와요.
            ForEach(KitchenHitMap.priority.reversed(), id: \.self) { area in
                Button { onSelect(area) } label: {
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: area.rect.width, height: area.rect.height)
                        .contentShape(Rectangle())
                        .overlay {
                            if showHitAreas { hitAreaOutline(area) }
                        }
                }
                .buttonStyle(KitchenAreaButtonStyle { pressed in
                    if pressed { pressedArea = area } else if pressedArea == area { pressedArea = nil }
                })
                .offset(x: area.rect.minX, y: area.rect.minY)
            }
        }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
    }

    @ViewBuilder
    private func hitAreaOutline(_ area: KitchenArea) -> some View {
        let color: Color = switch area.destination {
        case .space(.fridge): DSColor.Primitive.blue600
        case .space(.freezer): DSColor.Primitive.cyan700
        case .space(.pantry): DSColor.Primitive.green700
        case .space(.seasoning): DSColor.Primitive.orange600
        case .shopping: DSColor.Primitive.rose600
        }
        Rectangle()
            .strokeBorder(color, style: StrokeStyle(lineWidth: DSBorderWidth.s2, dash: [DSSpacing.s2, DSSpacing.s1]))
            .background(color.opacity(0.12))
            .overlay(alignment: .topLeading) {
                Text(area.rawValue)
                    .dsFont(DSFont.monoBody)
                    .foregroundStyle(DSColor.Text.inverse)
                    .padding(.horizontal, DSSpacing.s1)
                    .background(color)
            }
    }
}

/// 누르는 동안의 상태를 바깥(그림 조각)에 알려요. 버튼 자체는 투명해요.
/// 버튼이라 스크롤(끌기)하면 눌림이 취소되고 시트도 열리지 않아요.
private struct KitchenAreaButtonStyle: ButtonStyle {
    let onPressChange: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in onPressChange(pressed) }
    }
}

#Preview("Kitchen Illustration") {
    ScrollView(.horizontal) {
        KitchenIllustration(showHitAreas: true) { _ in }
    }
    .background(DSColor.Primitive.orange100)
}
