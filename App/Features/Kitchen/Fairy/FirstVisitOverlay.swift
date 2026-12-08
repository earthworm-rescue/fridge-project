import SwiftUI
import DesignSystem

/// 첫 방문 E안 1~4번이 그림 위에 그리는 것 (기능 명세 10-3, Figma `최초 플로우`).
struct FirstVisitOverlayState: Equatable {
    /// 1 · 2번: 냉장고 위 화살표 (그렸다 지웠다 되풀이).
    var showsArrow: Bool
    /// 3 · 4번: 냉장고 위 반짝임.
    var showsSparkle: Bool = false
}

/// 화살표 한 바퀴 (4.25초 되풀이, Figma `motion_curve_arrow` `1499:28678` — 2026-12-08 사용자 결정).
/// 줄마다 끝(trim end)이 0 → 1로 그려졌다가, 머문 뒤 1 → 0으로 시작점 쪽으로 거둬져요. 곡선은 모두 cubic-bezier(0.5, 0, 0.5, 1).
/// - 몸통 `Vector 2369`: 그리기 0~0.80초, 거두기 2.72~3.47초 (Figma는 step-end로 툭 나타나지만, 사용자 결정으로 부드럽게).
/// - 화살촉 `2370`: 0.60~0.90초, 거두기 2.84~3.14초.
/// - 화살촉 `2371`: 0.75~1.00초, 거두기 3.00~3.25초.
/// - 3.47~4.25초는 빈 채로.
enum FirstVisitArrowLoop {
    static let duration: Double = 4.25

    /// 한 줄의 (그리기 시작, 그리기 끝, 거두기 시작, 거두기 끝) 초.
    struct Stroke: Equatable, Sendable {
        let drawStart: Double
        let drawEnd: Double
        let eraseStart: Double
        let eraseEnd: Double
    }

    /// 몸통 · 화살촉 두 줄 (`FirstVisitArrowShape.paths`와 같은 순서).
    static let strokes: [Stroke] = [
        Stroke(drawStart: 0, drawEnd: 0.80, eraseStart: 2.72, eraseEnd: 3.47),
        Stroke(drawStart: 0.60, drawEnd: 0.90, eraseStart: 2.84, eraseEnd: 3.14),
        Stroke(drawStart: 0.75, drawEnd: 1.00, eraseStart: 3.00, eraseEnd: 3.25),
    ]

    struct Frame: Equatable {
        /// 줄마다 그려진 만큼 (trim end, 0~1).
        var trims: [CGFloat]
    }

    /// 이만큼 이하로 그려진 줄은 숨겨요 — 길이가 거의 0이면 둥근 끝(round cap)만 2pt 점으로 남아 보여서
    /// (Figma는 길이 0이면 안 보여요, 디자인 QA 2026-12-08).
    static let hiddenTrim: CGFloat = 0.001

    static func isStrokeVisible(trim: CGFloat) -> Bool { trim > hiddenTrim }

    /// 동작 줄이기: 다 그린 채 멈춰 있어요.
    static let still = Frame(trims: strokes.map { _ in 1 })

    /// 한 바퀴 안 `time`초의 모습.
    static func frame(at time: Double) -> Frame {
        let t = time.truncatingRemainder(dividingBy: duration)
        return Frame(trims: strokes.map { stroke in
            let drawn = ease(progress(t, from: stroke.drawStart, to: stroke.drawEnd))
            let erased = ease(progress(t, from: stroke.eraseStart, to: stroke.eraseEnd))
            return CGFloat(drawn - erased)
        })
    }

    private static func progress(_ t: Double, from start: Double, to end: Double) -> Double {
        min(1, max(0, (t - start) / (end - start)))
    }

    /// cubic-bezier(0.5, 0, 0.5, 1) — x로 t를 찾고 (이분법) y를 돌려줘요.
    static func ease(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        func bezier(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
            let u = 1 - t
            return 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t
        }
        var lo = 0.0, hi = 1.0
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            if bezier(mid, 0.5, 0.5) < x { lo = mid } else { hi = mid }
        }
        return bezier((lo + hi) / 2, 0, 1)
    }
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
            ForEach(Array(zip(paths, frame.trims).enumerated()), id: \.offset) { _, pair in
                pair.0.trimmedPath(from: 0, to: pair.1)
                    .stroke(DSColor.Primitive.brown600, style: Self.strokeStyle(lineWidth: Self.lineWidth))
                    .opacity(FirstVisitArrowLoop.isStrokeVisible(trim: pair.1) ? 1 : 0)
            }
        }
    }

    private static func strokeStyle(lineWidth: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
    }
}
