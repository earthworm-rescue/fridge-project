import SwiftUI
import DesignSystem

/// CSS `cubic-bezier(x1, y1, x2, y2)` 곡선 — x(시간 진행 0~1)로 곡선 위 t를 찾고 (이분법) y를 돌려줘요.
enum CubicBezierEasing {
    static func value(at x: Double, x1: Double, y1: Double, x2: Double, y2: Double) -> Double {
        guard x > 0 else { return 0 }
        guard x < 1 else { return 1 }
        func bezier(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
            let u = 1 - t
            return 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t
        }
        var lo = 0.0, hi = 1.0
        for _ in 0..<40 {
            let mid = (lo + hi) / 2
            if bezier(mid, x1, x2) < x { lo = mid } else { hi = mid }
        }
        return bezier((lo + hi) / 2, y1, y2)
    }

    /// ease-in-out — cubic-bezier(0.42, 0, 0.58, 1).
    static func easeInOut(_ x: Double) -> Double {
        value(at: x, x1: 0.42, y1: 0, x2: 0.58, y2: 1)
    }
}

/// 첫 방문 E안 4 → 5 시간표 (기능 명세 10-3 "4 → 5 움직임", 2026-12-08 사용자 "더 천천히 · 부드럽게" → 디자인이 다시 정함).
/// 3번 0.8초(`FirstVisitFlow.openingHold`)가 끝난 순간이 0초: 3 → 4 페이드 인 0.4 → 오른쪽 문 열림 0.6 → 머무르기 0.4
/// → 4 → 5 페이드 아웃 0.5. 모든 단계 ease-in-out.
enum FirstVisitDoorTimeline {
    static let fadeIn: Double = 0.4
    static let open: Double = 0.6
    static let hold: Double = 0.4
    static let fadeOut: Double = 0.5
    /// 4번 장면 모두 1.9초 (누른 뒤로는 0.8 + 1.9 = 약 2.7초).
    static var total: Double { fadeIn + open + hold + fadeOut }
    /// 냉장 시트를 여는 때 = 페이드 아웃 시작 (장면 1.4초). 시트가 올라오는 동안 4번 장면이 흐려져요.
    static var sheetAt: Double { fadeIn + open + hold }

    struct Frame: Equatable {
        /// 4번 장면 전체 불투명도.
        var sceneOpacity: Double
        /// 문 열림 진행 (ease-in-out을 거친 0~1). 1이면 Figma 4번 모습.
        var doorProgress: Double
        /// 닫힌 문(돌아가는 문) 불투명도. 문 열림 끝 무렵 Figma 4번의 열린 문으로 겹쳐 바뀌어요.
        var closedDoorOpacity: Double
    }

    /// 돌아가는 문이 Figma 열린 문으로 바뀌기 시작하는 문 열림 진행 (시간 기준). 두 문이 거의 겹치는 마지막 15%만 겹쳐
    /// 손잡이 · 메모지가 두 벌로 보이지 않게 해요 (디자인 QA 2026-12-08).
    static let crossfadeStart: Double = 0.85

    /// 장면 시작 뒤 `time`초의 모습. 동작 줄이기면 문은 움직이지 않고 Figma 4번 모습으로 페이드만 해요 (같은 시간).
    static func frame(at time: Double, reduceMotion: Bool = false) -> Frame {
        let ease = CubicBezierEasing.easeInOut
        let sceneOpacity: Double
        if time < fadeIn {
            sceneOpacity = ease(max(0, time / fadeIn))
        } else if time < sheetAt {
            sceneOpacity = 1
        } else if time < total {
            sceneOpacity = 1 - ease((time - sheetAt) / fadeOut)
        } else {
            sceneOpacity = 0
        }
        guard !reduceMotion else {
            return Frame(sceneOpacity: sceneOpacity, doorProgress: 1, closedDoorOpacity: 0)
        }
        let raw = min(1, max(0, (time - fadeIn) / open))
        let crossfade = min(1, max(0, (raw - crossfadeStart) / (1 - crossfadeStart)))
        return Frame(sceneOpacity: sceneOpacity, doorProgress: ease(raw), closedDoorOpacity: 1 - crossfade)
    }
}

/// 4번 클로즈업 (Figma `주방/메인_최초_4`). 화면 전체를 덮고 (탭 바 · 카드 위), 누르면 남은 움직임을 건너뛰어요.
/// 그리기: Figma 4번 장면(열린 문 포함, `first_visit_door_scene`) 위에 부엌 오른쪽 문을 약 ×2.035로 키운 닫힌 문을
/// 경첩(오른쪽 끝)으로 돌려 열고, 끝 무렵 Figma 열린 문으로 겹쳐 바꿔요 → 끝 모습은 Figma 그대로.
/// 닫힌 문 바깥으로 삐져나온 열린 문 위 · 아래 끝은 냉장고 몸통 · 서랍 그림으로 덮어 둬요.
struct FirstVisitDoorScene: View {
    /// 4번 장면이 시작한 순간 (누른 뒤 0.8초).
    let start: Date
    /// Debug 화면 캡처용: 그 시각(초)에 멈춰요.
    var frozenElapsed: Double?
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Figma 화면 크기 (그 좌표로 그리고 화면 폭에 맞춰 늘려요).
    static let canvas = CGSize(width: 402, height: 874)
    /// Figma 내보내기 자리 (화면 틀로 잘린 모양).
    static let sceneFrame = CGRect(x: 0, y: 68, width: 402, height: 806.249)
    static let shapeFrame = CGRect(x: 0, y: 82, width: 402, height: 792)
    static let drawerFrame = CGRect(x: 0, y: 711.621, width: 402, height: 162.379)
    /// 닫힌 오른쪽 문: 부엌 문(Figma (127.62, 178.80) 128×305.69)을 왼쪽 문 두 자리(부엌 (3.59, 179.18) 124.27 →
    /// 4번 (−70.69, 89.59) 252.95)에서 구한 ×2.0355로 옮긴 자리 (181.77, 88.82, 260.55×622.24). 오른쪽 끝(x ≈ 442)이 경첩.
    static let closedDoorFrame = CGRect(x: 181.77, y: 88.82, width: 260.55, height: 622.24)
    /// 닫혀 있을 때 두 문 사이 틈 — 손그림 문 가장자리 사이로 안쪽 그림이 비치지 않게 몸통 색으로 덮어요.
    /// 문이 열리기 시작하면 바로 걷어요.
    static let closedSeam = CGRect(x: 176, y: 88.82, width: 14, height: 622.24)
    /// 다 열렸을 때 각도 · 원근. 바깥 끝(왼쪽)이 보는 쪽으로 다가오며 길어져, 다 열리면 Figma 열린 문과 겹쳐요
    /// (바깥 끝 x ≈ 262 · 위 끝 y ≈ 68~70, 손잡이 자리 1pt 안 — 2026-12-08 디자인 QA로 맞춤).
    static let openAngle: Double = 50
    static let perspective: CGFloat = 0.18
    /// 열린 문이 닫힌 문 바깥으로 삐져나오는 위 · 아래 띠 (Figma `Door-right` y 68~725).
    static let slivers = [CGRect(x: 250, y: 60, width: 152, height: 28.82),
                          CGRect(x: 250, y: 711.06, width: 152, height: 20)]

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / Self.canvas.width
            TimelineView(.animation(paused: frozenElapsed != nil)) { context in
                let elapsed = frozenElapsed ?? context.date.timeIntervalSince(start)
                let frame = FirstVisitDoorTimeline.frame(at: elapsed, reduceMotion: reduceMotion)
                scene(frame)
                    .frame(width: Self.canvas.width, height: Self.canvas.height, alignment: .topLeading)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                    .background(KitchenMainView.background(isNight: false))
                    // 한 장으로 합친 뒤 흐리게 — 반투명일 때 닫힌 문 뒤 안쪽 그림 · 열린 문이 비치지 않게.
                    .compositingGroup()
                    .opacity(frame.sceneOpacity)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityHidden(true)
    }

    private func scene(_ frame: FirstVisitDoorTimeline.Frame) -> some View {
        ZStack(alignment: .topLeading) {
            placed("first_visit_door_scene", Self.sceneFrame)
            if frame.closedDoorOpacity > 0 {
                // 열린 문이 삐져나온 띠를 바탕 · 몸통 · 서랍으로 덮어요. 겹쳐 바뀌기 시작하면 (돌아가는 문이 Figma 열린 문과
                // 거의 겹쳐) 필요 없어서 바로 걷어요 — 흐려지는 동안 네모 띠가 계단처럼 비치지 않게 (디자인 QA 2026-12-08).
                if frame.closedDoorOpacity >= 1 {
                ZStack(alignment: .topLeading) {
                    KitchenMainView.background(isNight: false)
                    placed("first_visit_door_fridge_shape", Self.shapeFrame)
                    placed("first_visit_door_drawer", Self.drawerFrame)
                }
                .frame(width: Self.canvas.width, height: Self.canvas.height, alignment: .topLeading)
                .mask(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        ForEach(Self.slivers, id: \.minY) { rect in
                            Rectangle().frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY)
                        }
                    }
                }
                }
                placed("first_visit_door_fridge_shape", Self.shapeFrame)
                    .mask(alignment: .topLeading) {
                        Rectangle()
                            .frame(width: Self.closedSeam.width, height: Self.closedSeam.height)
                            .offset(x: Self.closedSeam.minX, y: Self.closedSeam.minY)
                    }
                    .opacity(max(0, 1 - frame.doorProgress * 10))
                Image(KitchenDoorWobble.doorAsset)
                    .resizable()
                    .frame(width: Self.closedDoorFrame.width, height: Self.closedDoorFrame.height)
                    .rotation3DEffect(.degrees(Self.openAngle * frame.doorProgress), axis: (x: 0, y: 1, z: 0),
                                      anchor: .trailing, perspective: Self.perspective)
                    .offset(x: Self.closedDoorFrame.minX, y: Self.closedDoorFrame.minY)
                    .opacity(frame.closedDoorOpacity)
            }
        }
    }

    private func placed(_ asset: String, _ rect: CGRect) -> some View {
        Image(asset)
            .resizable()
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
    }
}

