import SwiftUI
import DesignSystem

/// 실온 · 양념 시트 칸 영역의 벽지 (Figma `Shelves` › `Wallpaper`, 실온 `1426:20004` · 양념 `709:26301` — 둘 다 같은 무늬).
///
/// Figma: 칸 영역(`Shelves`) 바탕 `primitive/orange/100` 위에 벽지 묶음을 투명도 50%로 얹어요.
/// 벽지 묶음은 바탕 `primitive/amber/100` 위에 같은 조각 `Layer_1`(460×241)을 x −14, y 0 · 160 · 320 …으로 겹쳐 놓은 것이에요.
/// 조각 하나 = 세로 줄무늬(0.75pt `primitive/blue/300`, 끝 둥글게) + 튤립 기둥(바탕 얼룩 `amber/100` · 잎 `blue/300` · 꽃 `red/400`).
/// 그림 파일 대신 그 조각을 Figma 좌표 그대로 그려요 (메모리 · 앱 크기 작음, 색은 토큰). 조각 순서도 Figma와 같아요:
/// 위 조각부터, 조각마다 줄무늬 → 꽃.
struct SpaceWallpaper: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(DSColor.Primitive.amber100))
            var top: CGFloat = 0
            while top < size.height {
                Self.drawTile(in: &context, origin: CGPoint(x: Self.tileOffsetX, y: top), width: size.width)
                top += Self.tileStep
            }
        }
        // 묶음 전체를 한 장으로 50% (겹친 무늬끼리 비치지 않게 — Canvas는 한 층이라 Figma 묶음 투명도와 같아요).
        .opacity(Self.wallpaperOpacity)
        .background(DSColor.Primitive.orange100)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// Figma `Wallpaper` 투명도 50% (변수 없는 값이라 토큰이 없어요).
    static let wallpaperOpacity: Double = 0.5

    // MARK: Figma 좌표 (`Layer_1` 안)

    static let tileOffsetX: CGFloat = -14
    /// 조각이 내려가는 간격 (Figma 조각 y 0 · 160 · 320 · 480).
    static let tileStep: CGFloat = 160
    static let tileHeight: CGFloat = 241
    /// 줄무늬 묶음 · 꽃 기둥이 옆으로 반복되는 간격 (묶음 x 0.468 · 33.501 · 66.534 …).
    static let columnStep: CGFloat = 33.033
    static let stripeStartX: CGFloat = 0.468
    /// 묶음 안 줄 10개의 간격.
    static let stripeStep: CGFloat = 3.2929
    static let stripesPerColumn = 10
    static let stripeTop: CGFloat = 0.468
    static let stripeLength: CGFloat = 240.065
    static let stripeWidth: CGFloat = 0.75
    /// 꽃 기둥 x (첫 기둥), 짝수 기둥 첫 꽃 y 25.135 · 홀수 기둥 0.033, 꽃 4개 간격 53.179.
    static let flowerStartX: CGFloat = 3.053
    static let flowerTopEven: CGFloat = 25.135
    static let flowerTopOdd: CGFloat = 0.033
    static let flowerStep: CGFloat = 53.179
    static let flowersPerColumn = 4

    private static func drawTile(in context: inout GraphicsContext, origin: CGPoint, width: CGFloat) {
        let columns = Int(((width - origin.x) / columnStep).rounded(.up)) + 1
        // 줄무늬
        var stripes = Path()
        for column in 0..<columns {
            for index in 0..<stripesPerColumn {
                let x = origin.x + stripeStartX + CGFloat(column) * columnStep + CGFloat(index) * stripeStep
                stripes.move(to: CGPoint(x: x, y: origin.y + stripeTop))
                stripes.addLine(to: CGPoint(x: x, y: origin.y + stripeTop + stripeLength))
            }
        }
        context.stroke(stripes, with: .color(DSColor.Primitive.blue300),
                       style: StrokeStyle(lineWidth: stripeWidth, lineCap: .round))
        // 꽃
        for column in 0..<columns {
            let x = origin.x + flowerStartX + CGFloat(column) * columnStep
            let firstY = column.isMultiple(of: 2) ? flowerTopEven : flowerTopOdd
            for row in 0..<flowersPerColumn {
                let flowerOrigin = CGPoint(x: x, y: origin.y + firstY + CGFloat(row) * flowerStep)
                drawFlower(in: &context, at: flowerOrigin)
            }
        }
    }

    private static func drawFlower(in context: inout GraphicsContext, at origin: CGPoint) {
        let move = CGAffineTransform(translationX: origin.x, y: origin.y)
        context.fill(TulipPaths.blob.applying(move), with: .color(DSColor.Primitive.amber100))
        context.fill(TulipPaths.leaves.applying(move.translatedBy(x: TulipPaths.leavesOffset.x, y: TulipPaths.leavesOffset.y)),
                     with: .color(DSColor.Primitive.blue300))
        context.fill(TulipPaths.bud.applying(move.translatedBy(x: TulipPaths.budOffset.x, y: TulipPaths.budOffset.y)),
                     with: .color(DSColor.Primitive.red400))
    }
}

/// Figma 튤립 한 송이의 벡터 3개 (`1426:20029` 바탕 · `1426:20030` 잎 · `1426:20031` 꽃). 바탕 얼룩 왼쪽 위가 (0, 0).
private enum TulipPaths {
    static let leavesOffset = CGPoint(x: 7.343 - 3.053, y: 35.771 - 25.135)
    static let budOffset = CGPoint(x: 11.626 - 3.053, y: 26.834 - 25.135)

    static let blob: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 12.2323, y: 0))
        p.addCurve(to: CGPoint(x: 24.4645, y: 15.0888), control1: CGPoint(x: 20.5531, y: 0), control2: CGPoint(x: 24.4645, y: 5.7667))
        p.addCurve(to: CGPoint(x: 12.2323, y: 30.1776), control1: CGPoint(x: 24.4645, y: 24.4109), control2: CGPoint(x: 20.9529, y: 30.1776))
        p.addCurve(to: CGPoint(x: 0, y: 15.0888), control1: CGPoint(x: 3.5116, y: 30.1776), control2: CGPoint(x: 0, y: 24.1748))
        p.addCurve(to: CGPoint(x: 12.2323, y: 0), control1: CGPoint(x: 0, y: 6.0028), control2: CGPoint(x: 3.9114, y: 0))
        p.closeSubpath()
        return p
    }()

    static let leaves: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 12.2206, y: 5.2828))
        p.addCurve(to: CGPoint(x: 15.6387, y: 1.5474), control1: CGPoint(x: 13.6000, y: 4.1561), control2: CGPoint(x: 17.3455, y: 1.8233))
        p.addCurve(to: CGPoint(x: 10.6752, y: 3.1604), control1: CGPoint(x: 13.9320, y: 1.2740), control2: CGPoint(x: 12.1061, y: 1.9729))
        p.addCurve(to: CGPoint(x: 8.4121, y: 6.2833), control1: CGPoint(x: 9.6676, y: 3.9972), control2: CGPoint(x: 8.8236, y: 5.4792))
        p.addLine(to: CGPoint(x: 8.4121, y: 0.4675))
        p.addCurve(to: CGPoint(x: 7.9445, y: 0), control1: CGPoint(x: 8.4121, y: 0.2104), control2: CGPoint(x: 8.2017, y: 0))
        p.addCurve(to: CGPoint(x: 7.4769, y: 0.4675), control1: CGPoint(x: 7.6873, y: 0), control2: CGPoint(x: 7.4769, y: 0.2104))
        p.addLine(to: CGPoint(x: 7.4769, y: 6.1103))
        p.addCurve(to: CGPoint(x: 5.4008, y: 3.3427), control1: CGPoint(x: 7.0233, y: 5.2758), control2: CGPoint(x: 6.2728, y: 4.0673))
        p.addCurve(to: CGPoint(x: 0.4373, y: 1.7298), control1: CGPoint(x: 3.9699, y: 2.1552), control2: CGPoint(x: 2.1417, y: 1.4539))
        p.addCurve(to: CGPoint(x: 3.8554, y: 5.4652), control1: CGPoint(x: -1.2694, y: 2.0033), control2: CGPoint(x: 2.4760, y: 4.3385))
        p.addCurve(to: CGPoint(x: 7.4792, y: 8.8149), control1: CGPoint(x: 5.0361, y: 6.4282), control2: CGPoint(x: 6.2050, y: 7.5105))
        p.addLine(to: CGPoint(x: 7.4792, y: 12.7676))
        p.addCurve(to: CGPoint(x: 4.7765, y: 9.8948), control1: CGPoint(x: 6.9929, y: 12.0664), control2: CGPoint(x: 5.9455, y: 10.6732))
        p.addCurve(to: CGPoint(x: 0.2456, y: 9.2824), control1: CGPoint(x: 3.4182, y: 8.9902), control2: CGPoint(x: 1.3795, y: 8.9528))
        p.addCurve(to: CGPoint(x: 0.2549, y: 9.5979), control1: CGPoint(x: 0.0866, y: 9.3291), control2: CGPoint(x: 0.0936, y: 9.5558))
        p.addCurve(to: CGPoint(x: 2.1230, y: 10.9654), control1: CGPoint(x: 0.8324, y: 9.7522), control2: CGPoint(x: 1.4894, y: 10.2828))
        p.addCurve(to: CGPoint(x: 4.8794, y: 13.1416), control1: CGPoint(x: 3.1540, y: 12.0827), control2: CGPoint(x: 3.8156, y: 12.8611))
        p.addCurve(to: CGPoint(x: 7.4816, y: 14.1561), control1: CGPoint(x: 5.9034, y: 13.4104), control2: CGPoint(x: 6.7732, y: 13.5180))
        p.addLine(to: CGPoint(x: 7.4816, y: 16.3791))
        p.addCurve(to: CGPoint(x: 7.9492, y: 16.8466), control1: CGPoint(x: 7.4816, y: 16.6362), control2: CGPoint(x: 7.6920, y: 16.8466))
        p.addCurve(to: CGPoint(x: 8.4168, y: 16.3791), control1: CGPoint(x: 8.2063, y: 16.8466), control2: CGPoint(x: 8.4168, y: 16.6362))
        p.addLine(to: CGPoint(x: 8.4168, y: 15.0444))
        p.addCurve(to: CGPoint(x: 13.3242, y: 11.8957), control1: CGPoint(x: 9.7985, y: 13.2515), control2: CGPoint(x: 11.6899, y: 13.3403))
        p.addCurve(to: CGPoint(x: 15.1267, y: 8.4549), control1: CGPoint(x: 15.1080, y: 10.3179), control2: CGPoint(x: 15.7182, y: 8.6559))
        p.addCurve(to: CGPoint(x: 11.3275, y: 9.9953), control1: CGPoint(x: 14.4394, y: 8.2235), control2: CGPoint(x: 13.0483, y: 8.7517))
        p.addCurve(to: CGPoint(x: 8.4168, y: 13.2772), control1: CGPoint(x: 10.1632, y: 10.8368), control2: CGPoint(x: 9.0293, y: 12.3726))
        p.addLine(to: CGPoint(x: 8.4168, y: 8.8242))
        p.addCurve(to: CGPoint(x: 12.2277, y: 5.2805), control1: CGPoint(x: 9.7634, y: 7.4310), control2: CGPoint(x: 10.9885, y: 6.2926))
        p.addLine(to: CGPoint(x: 12.2206, y: 5.2828))
        p.closeSubpath()
        return p
    }()

    static let bud: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 7.2922, y: 3.0372))
        p.addCurve(to: CGPoint(x: 6.7638, y: 1.8848), control1: CGPoint(x: 7.2431, y: 2.6141), control2: CGPoint(x: 7.1004, y: 2.1699))
        p.addCurve(to: CGPoint(x: 5.5667, y: 1.8380), control1: CGPoint(x: 6.4154, y: 1.5902), control2: CGPoint(x: 5.9385, y: 1.5785))
        p.addCurve(to: CGPoint(x: 4.7368, y: 2.9086), control1: CGPoint(x: 5.1997, y: 2.0928), control2: CGPoint(x: 4.9402, y: 2.5135))
        p.addCurve(to: CGPoint(x: 4.7555, y: 1.5528), control1: CGPoint(x: 4.7601, y: 2.4598), control2: CGPoint(x: 4.7952, y: 1.9993))
        p.addCurve(to: CGPoint(x: 3.2171, y: 0.0147), control1: CGPoint(x: 4.6806, y: 0.7627), control2: CGPoint(x: 4.1336, y: -0.1255))
        p.addCurve(to: CGPoint(x: 2.1042, y: 2.0110), control1: CGPoint(x: 2.3006, y: 0.1550), control2: CGPoint(x: 2.2047, y: 1.2840))
        p.addCurve(to: CGPoint(x: 2.0761, y: 2.2658), control1: CGPoint(x: 2.0925, y: 2.0951), control2: CGPoint(x: 2.0855, y: 2.1816))
        p.addCurve(to: CGPoint(x: 0.3461, y: 1.6440), control1: CGPoint(x: 1.7839, y: 1.6159), control2: CGPoint(x: 0.9750, y: 0.9474))
        p.addCurve(to: CGPoint(x: 0.0117, y: 2.6865), control1: CGPoint(x: 0.0936, y: 1.9245), control2: CGPoint(x: 0.0304, y: 2.3242))
        p.addCurve(to: CGPoint(x: 0.0632, y: 4.1755), control1: CGPoint(x: -0.0140, y: 3.1821), control2: CGPoint(x: 0.0024, y: 3.6823))
        p.addCurve(to: CGPoint(x: 0.9703, y: 6.7258), control1: CGPoint(x: 0.1730, y: 5.0802), control2: CGPoint(x: 0.4396, y: 5.9754))
        p.addCurve(to: CGPoint(x: 2.9809, y: 8.2195), control1: CGPoint(x: 1.4636, y: 7.4224), control2: CGPoint(x: 2.1486, y: 7.9857))
        p.addCurve(to: CGPoint(x: 5.4007, y: 7.8992), control1: CGPoint(x: 3.7805, y: 8.4439), control2: CGPoint(x: 4.6993, y: 8.3644))
        p.addCurve(to: CGPoint(x: 6.8175, y: 5.8469), control1: CGPoint(x: 6.1232, y: 7.4200), control2: CGPoint(x: 6.5393, y: 6.6463))
        p.addCurve(to: CGPoint(x: 7.2898, y: 3.0348), control1: CGPoint(x: 7.1262, y: 4.9656), control2: CGPoint(x: 7.3997, y: 3.9768))
        p.addLine(to: CGPoint(x: 7.2922, y: 3.0372))
        p.closeSubpath()
        return p
    }()
}

#Preview {
    SpaceWallpaper().frame(width: 402, height: 691)
}
