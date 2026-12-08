import SwiftUI
import DesignSystem

/// 첫 방문 E안 1~4번이 그림 위에 그리는 것 (기능 명세 10-3, Figma `최초 플로우`).
struct FirstVisitOverlayState: Equatable {
    /// 1 · 2번: 냉장고 위 화살표 (그렸다 지웠다 되풀이).
    var showsArrow: Bool
    /// 3 · 4번: 냉장고 위 반짝임.
    var showsSparkle: Bool = false
}

/// 화살표 한 바퀴 (3.2초, 사용자 결정 2026-12-08). 몸통을 그리고 → 화살촉 → 잠깐 둔 뒤 → 앞에서부터 지우고 → 빈 채로 잠깐.
/// Figma 숨긴 화살표의 키프레임(`step-end` 등)은 따르지 않아요 (사용자 결정 (나)).
enum FirstVisitArrowLoop {
    static let duration: Double = 3.2

    struct Frame: Equatable {
        /// 몸통 그리는 구간 (trimStart ~ trimEnd, 0~1).
        var bodyFrom: CGFloat
        var bodyTo: CGFloat
        /// 화살촉 그린 만큼 (trimEnd).
        var headTo: CGFloat
        var headOpacity: Double
    }

    /// 동작 줄이기: 다 그린 채 멈춰 있어요.
    static let still = Frame(bodyFrom: 0, bodyTo: 1, headTo: 1, headOpacity: 1)

    /// 한 바퀴 안 `t`초의 모습.
    static func frame(at time: Double) -> Frame {
        let t = time.truncatingRemainder(dividingBy: duration)
        let bodyTo = easeOut(progress(t, from: 0, to: 0.7))
        let bodyFrom = easeInOut(progress(t, from: 2.4, to: 2.9))
        let headTo = easeOut(progress(t, from: 0.65, to: 0.85))
        let headOpacity = 1 - progress(t, from: 2.4, to: 2.6)
        return Frame(bodyFrom: CGFloat(bodyFrom), bodyTo: CGFloat(bodyTo), headTo: CGFloat(headTo),
                     headOpacity: headOpacity)
    }

    private static func progress(_ t: Double, from start: Double, to end: Double) -> Double {
        min(1, max(0, (t - start) / (end - start)))
    }

    private static func easeOut(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
    private static func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
}

/// 그림 좌표로 그리는 첫 방문 안내 (그림과 함께 그려져요 — 1~4번은 가로 스크롤이 막혀 있어요).
/// 누르기는 받지 않고, VoiceOver도 읽지 않아요.
struct FirstVisitOverlay: View {
    let state: FirstVisitOverlayState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrowStart = Date()

    /// 화살표 내보내기 틀 자리: Figma 화면 (149, 131) − 냉장고 차이 9 (x만) → 그림 (140, 131).
    /// 화살표 틀 자체는 그림 (141, 132) — Figma (150, 132).
    static let arrowOrigin = CGPoint(x: 140, y: 131)
    /// 반짝임 가운데 (Figma E안 3번, 그림 좌표 — 디자인 QA 2026-12-08).
    static let sparkleCenter = CGPoint(x: 191.78, y: 215.8)
    static let lineWidth: CGFloat = 2

    var body: some View {
        ZStack(alignment: .topLeading) {
            if state.showsArrow {
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let frame = reduceMotion
                        ? FirstVisitArrowLoop.still
                        : FirstVisitArrowLoop.frame(at: context.date.timeIntervalSince(arrowStart))
                    arrow(frame)
                }
                .frame(width: FirstVisitArrowShape.size.width, height: FirstVisitArrowShape.size.height)
                .offset(x: Self.arrowOrigin.x, y: Self.arrowOrigin.y)
                .onAppear { arrowStart = Date() }
            }
            // 동작 줄이기면 반짝임 없이 카드 문구만 바뀌어요 (명세 10-3 표).
            if state.showsSparkle, !reduceMotion {
                let box = FirstVisitSparkleShape.boxSize
                FirstVisitSparkleShape.path
                    .offsetBy(dx: box / 2, dy: box / 2)
                    .stroke(DSColor.Primitive.brown600, style: Self.strokeStyle(lineWidth: Self.lineWidth))
                    .frame(width: box, height: box)
                    .offset(x: Self.sparkleCenter.x - box / 2, y: Self.sparkleCenter.y - box / 2)
                    .transition(.opacity)
            }
        }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func arrow(_ frame: FirstVisitArrowLoop.Frame) -> some View {
        let paths = FirstVisitArrowShape.paths
        return ZStack {
            if let body = paths.first {
                body.trimmedPath(from: min(frame.bodyFrom, frame.bodyTo), to: frame.bodyTo)
                    .stroke(DSColor.Primitive.brown600, style: Self.strokeStyle(lineWidth: Self.lineWidth))
            }
            ForEach(Array(paths.dropFirst().enumerated()), id: \.offset) { _, head in
                head.trimmedPath(from: 0, to: frame.headTo)
                    .stroke(DSColor.Primitive.brown600, style: Self.strokeStyle(lineWidth: Self.lineWidth))
                    .opacity(frame.headOpacity)
            }
        }
    }

    private static func strokeStyle(lineWidth: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
    }
}
