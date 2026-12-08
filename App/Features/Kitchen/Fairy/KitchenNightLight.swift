import SwiftUI
import DesignSystem

/// 밤 장면의 흔들리는 불빛 (Figma `Illust_v2_dark` 안 `Swaying light · above floor` + `Floor light · fixed`).
///
/// Figma 구조 그대로: 불빛 모양 마스크 안에 [밝은 바닥색 · 불빛 받은 가구(멈춤) · 노란 삼각형(곱하기)].
/// 마스크 · 바닥색 · 삼각형은 전등 갓 꼭지(`pivot`)를 축으로 전등과 같이 흔들려요.
/// 불빛 받은 가구는 그 자리에 있고, 흔들리는 불빛 안에 들어온 부분만 보여요. 전체는 흔들림 틀
/// (그림 (387, 0, 767, 639.454))로 잘라요. 바닥 불빛은 돌지 않고, 원뿔 끝을 따라 옆으로만 밀려요
/// (Figma `Floor light · fixed` TRANSLATION_X, 사용자 결정 2026-12-08).
struct KitchenNightLight: View {
    /// 전등 Lottie와 같은 순간부터 흔들려요.
    let epoch: Date
    var isPlaying: Bool
    /// 값이 있으면 이 경과 시간(초)에 멈춰 그려요 (Debug `-freezeSway`, 화면 캡처용).
    var frozenElapsed: Double?

    /// 밤 그림의 전등 · 불빛 묶음(전등 `1346:29374` · 원뿔 · 바닥 불빛)을 그림 좌표로 옮기는 x 값.
    /// 전등은 낮과 같은 자리예요 (2026-12-08 사용자 결정): 낮 `Motion_pendant` 안 `Pendant lamp`의 그림 x
    /// (`KitchenMotion.pendant.frame.minX` + 23 = 725)에 밤 Figma `Pendant lamp` x 718.002를 맞춰요.
    /// 밤 가구(바탕 · 불빛 받은 가구 · 흔들림 틀)는 그대로 밤 Figma x − 2예요. 둘이 다른 까닭: 밤 Figma 전등을
    /// x 718로 옮겼는데, 낮 `Illust_v2` 기준으로는 전등이 밤 Figma x 727 자리라 −2 규칙으로는 9pt 왼쪽이 돼요.
    /// 전등에 묶어 옮기면 Figma 안 전등 · 원뿔 · 바닥 불빛 사이 거리는 그대로이고 낮 ↔ 밤에 전등이 움직이지 않아요.
    static let lampGroupDX: CGFloat = KitchenMotion.pendant.frame.minX + 23 - 718.0017
    /// 흔들림 축 = 원뿔 꼭지 (밤 Figma (755.828, 176.373), 갓 위 끝 가운데에서 0.34pt 오른쪽 — Figma 그대로).
    static let pivot = CGPoint(x: 755.828 + lampGroupDX, y: 176.373)
    /// 흔들림 틀 (`Swaying light` 프레임, 밤 Figma x − 2). 가구와 함께 멈춰 있어요.
    static let clip = CGRect(x: 387, y: 0, width: 767, height: 639.454)
    /// 마스크 · 바닥색 자리. Figma `Swaying light` (389, 0) 안 마스크 `1346:28818` (114.393, 176.388) ·
    /// 바닥색 `1346:28819` (113.530, 176.377). 원뿔 아래 끝은 바닥 선(`clip` 아래 끝) 밑으로 늘려 놓아
    /// 흔들려도 바닥까지 빛이 닿고, 바닥 선에서 잘려요.
    static let maskOrigin = CGPoint(x: 389 + 114.3927 + lampGroupDX, y: 176.38794)
    static let beamOrigin = CGPoint(x: 389 + 113.52985 + lampGroupDX, y: 176.37708)
    /// 노란 삼각형 (`Polygon 3` `1346:29094`, 곱하기, 543.80×551.40 at (94.737, 176.8)). 꼭짓점 · 밑변.
    static let triangle = [CGPoint(x: 389 + 94.73711 + lampGroupDX + 543.79962 / 2, y: 176.8),
                           CGPoint(x: 389 + 94.73711 + lampGroupDX + 543.79962, y: 176.8 + 551.40002),
                           CGPoint(x: 389 + 94.73711 + lampGroupDX, y: 176.8 + 551.40002)]
    static let litFurniture = KitchenPiece(asset: "kitchen_night_lit_furniture",
                                           frame: CGRect(x: 387.00, y: 269.85, width: 763.44, height: 369.60),
                                           pressArea: nil)
    /// 바닥 불빛 (`Floor light · fixed` `1346:29095`, 밤 Figma (537.334, 639.454)). 안 그림이 원뿔과 같이 옮겨져
    /// 있어서 틀도 전등 묶음과 같이 옮겨요 (`lampGroupDX`).
    static let floorLight = KitchenPiece(asset: "kitchen_night_floor_light",
                                         frame: CGRect(x: 537.334 + lampGroupDX, y: 639.454,
                                                       width: 455.38, height: 10.55),
                                         pressArea: nil)

    /// 전등 흔들림 (`Motion_pendant` `Union` 회전 키프레임, 초 · 도, 2.0초 반복, 곡선 (0.42, 0, 0.58, 1)).
    static let cycle: Double = 2.0
    static let keyframes: [(time: Double, angle: Double)] = [
        (0, 0), (0.1, 0), (0.32, 6), (0.39, 6), (0.59, -8), (0.8, 4.8),
        (1.02, -2.6), (1.24, 1.2), (1.45, -0.4), (1.67, 0), (2.0, 0),
    ].map { ($0.0 / 2.0, $0.1) }
    static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0),
                                        endControlPoint: UnitPoint(x: 0.58, y: 1))

    /// 전등 Lottie(`Motion_pendant`, 120프레임 @60fps = `cycle`)의 진행값 (0–1).
    /// 갓(Lottie)과 불빛(이 뷰)이 같은 시계(`epoch`)에서 이 값 · `angle(at:)`을 읽어 늘 같이 기울어요 (Figma처럼 한 타임라인).
    static func pendantProgress(at elapsed: Double) -> CGFloat {
        let t = elapsed.truncatingRemainder(dividingBy: cycle)
        return CGFloat((t < 0 ? t + cycle : t) / cycle)
    }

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
            let angle = isPlaying ? Self.angle(at: frozenElapsed ?? context.date.timeIntervalSince(epoch)) : 0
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
            .overlay(alignment: .topLeading) {
                // 같은 각도에서 x만 밀어요 (돌리거나 키우지 않음). 그림 1pt = 화면 1pt.
                piece(Self.floorLight).offset(x: Self.floorLightOffset(angle: angle))
            }
        }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 꼭지에서 바닥까지 원뿔 높이 (Figma 그림 좌표, 639.454 − 176.373 ≈ 478.19). 바닥 불빛이 밀리는 거리의 기준이에요.
    static let coneHeight: CGFloat = 478.19

    /// 원뿔이 `degrees`만큼 (이 코드 기준: 시계 방향 +) 기울 때 바닥 불빛을 옆으로 미는 거리 (그림 pt).
    /// Figma는 반시계 방향이 +라 Figma 각도 θ = −`degrees`, 밀림 = 478.19 × sin θ
    /// (예: Figma −6° → −49.98, +8° → +66.55).
    static func floorLightOffset(angle degrees: Double) -> CGFloat {
        -coneHeight * CGFloat(sin(degrees * .pi / 180))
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
