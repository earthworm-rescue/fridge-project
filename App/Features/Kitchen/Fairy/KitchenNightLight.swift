import SwiftUI
import DesignSystem

/// 밤 장면의 흔들리는 불빛 (Figma `Illust_v2_dark` 안 `Swaying light · above floor` + `Floor light · fixed`).
///
/// Figma 구조 그대로: 불빛 모양 마스크 안에 [밝은 바닥색 · 불빛 받은 가구(멈춤) · 노란 삼각형(곱하기)].
/// 마스크 · 바닥색 · 삼각형은 전등 꼭지(그림 (763.048, 156.373))를 축으로 전등과 같이 흔들려요.
/// 불빛 받은 가구는 그 자리에 있고, 흔들리는 불빛 안에 들어온 부분만 보여요. 전체는 흔들림 틀
/// (그림 (387, 0, 767, 639.454))로 잘라요. 바닥 불빛은 멈춰 있어요.
struct KitchenNightLight: View {
    /// 전등 Lottie와 같은 순간부터 흔들려요.
    let epoch: Date
    var isPlaying: Bool

    /// 흔들림 축 (Figma 밤 그림 (765.048, 156.373) − 2).
    static let pivot = CGPoint(x: 763.048, y: 156.373)
    /// 흔들림 틀 (`Swaying light` 프레임).
    static let clip = CGRect(x: 387, y: 0, width: 767, height: 639.454)
    /// 마스크 · 바닥색 자리 (밤 그림 좌표 − 2).
    static let maskOrigin = CGPoint(x: 535.668, y: 156.388)
    static let beamOrigin = CGPoint(x: 534.977, y: 156.377)
    /// 노란 삼각형 (`Polygon 3`, 곱하기). 꼭짓점 · 밑변 (밤 그림 좌표 − 2).
    static let triangle = [CGPoint(x: 762.876, y: 156.8), CGPoint(x: 1007.676, y: 653.2), CGPoint(x: 518.076, y: 653.2)]
    static let litFurniture = KitchenPiece(asset: "kitchen_night_lit_furniture",
                                           frame: CGRect(x: 387.00, y: 269.85, width: 763.44, height: 369.60),
                                           pressArea: nil)
    static let floorLight = KitchenPiece(asset: "kitchen_night_floor_light",
                                         frame: CGRect(x: 535.33, y: 639.45, width: 455.38, height: 10.55),
                                         pressArea: nil)

    /// 전등 흔들림 (`Motion_pendant` `Union` 회전 키프레임, 초 · 도, 2.0초 반복, 곡선 (0.42, 0, 0.58, 1)).
    static let cycle: Double = 2.0
    static let keyframes: [(time: Double, angle: Double)] = [
        (0, 0), (0.1, 0), (0.32, 6), (0.39, 6), (0.59, -8), (0.8, 4.8),
        (1.02, -2.6), (1.24, 1.2), (1.45, -0.4), (1.67, 0), (2.0, 0),
    ].map { ($0.0 / 2.0, $0.1) }
    static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0),
                                        endControlPoint: UnitPoint(x: 0.58, y: 1))

    static func angle(at elapsed: Double) -> Double {
        KitchenMotionKeyframes.value(keyframes, at: elapsed, cycle: cycle, curve: curve)
    }

    static let maskPath = SVGPath.path(KitchenNightLightPaths.mask, offset: maskOrigin)
    static let beamPath = SVGPath.path(KitchenNightLightPaths.beam, offset: beamOrigin)
    static let trianglePath: Path = {
        var path = Path()
        path.addLines(triangle)
        path.closeSubpath()
        return path
    }()

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            let angle = isPlaying ? Self.angle(at: context.date.timeIntervalSince(epoch)) : 0
            let swing = Self.rotation(angle)
            ZStack(alignment: .topLeading) {
                Self.beamPath.applying(swing).fill(DSColor.Primitive.amber100)
                piece(Self.litFurniture)
                Self.trianglePath.applying(swing).fill(DSColor.Primitive.yellow400)
                    .blendMode(.multiply)
            }
            .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
                   alignment: .topLeading)
            .compositingGroup()
            .mask {
                Self.maskPath.applying(swing).fill(Color.black)
                    .frame(width: KitchenHitMap.illustrationSize.width,
                           height: KitchenHitMap.illustrationSize.height, alignment: .topLeading)
            }
            .clipShape(Rectangle().path(in: Self.clip))
        }
        .overlay(alignment: .topLeading) { piece(Self.floorLight) }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 축을 중심으로 `degrees`만큼 (시계 방향 +, Lottie와 같음) 돌리는 변환.
    static func rotation(_ degrees: Double) -> CGAffineTransform {
        CGAffineTransform(translationX: pivot.x, y: pivot.y)
            .rotated(by: degrees * .pi / 180)
            .translatedBy(x: -pivot.x, y: -pivot.y)
    }

    private func piece(_ piece: KitchenPiece) -> some View {
        Image(piece.asset)
            .resizable()
            .frame(width: piece.frame.width, height: piece.frame.height)
            .offset(x: piece.frame.minX, y: piece.frame.minY)
    }
}
