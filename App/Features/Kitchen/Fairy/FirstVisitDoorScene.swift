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

/// 첫 방문 E안 3 → 4 → 5 시간표 — "카메라가 다가가기" (기능 명세 10-3 "4 → 5 움직임", 2026-12-08 사용자 결정).
/// 3번 0.8초(`FirstVisitFlow.openingHold`)가 끝난 순간이 0초: 다가가기 0.6(부엌 그림이 냉장고 쪽으로 약 ×2.035, 같은 0.6초 중
/// 앞 0.3초에 카드 · 탭 바 · 요정 버튼 · 반짝임이 사라짐) → 0.6초에 클로즈업 그림으로 한 프레임에 바꿔 끼움(투명도 겹침 없음)
/// → 오른쪽 문 열림 0.6 → 머무르기 0.3 → 시트가 올라와 클로즈업을 덮음(클로즈업은 페이드 없이 그대로) → 시트가 다 올라온 뒤
/// (`sheetCover`) 시트 뒤에서 부엌을 원래대로. 모든 단계 ease-in-out.
enum FirstVisitDoorTimeline {
    static let pushIn: Double = 0.6
    /// 카드 · 탭 바 · 요정 버튼 · 반짝임이 사라지는 시간 (다가가기 0.6초 중 앞부분).
    static let chromeFade: Double = 0.3
    static let open: Double = 0.6
    static let hold: Double = 0.3
    /// 시트가 올라오기 시작해 다 덮기까지 넉넉히. 시트는 약 0.5초에 올라오지만 iOS 26 시트는 끝에 아래 귀퉁이까지 펴지며
    /// 0.5초 무렵엔 귀퉁이로 뒤가 살짝 비쳐요 (시뮬레이터 녹화) → 0.7초 뒤 거둬요 (`KitchenGuide.spaceSheetAppeared`).
    static let sheetCover: Double = 0.7
    /// 냉장 시트를 여는 때 (장면 1.5초 → 누른 뒤 0.8 + 1.5 = 2.3초).
    static var sheetAt: Double { pushIn + open + hold }
    /// 장면을 거두고 부엌을 원래대로 (장면 2.2초 → 누른 뒤 3.0초, 시트가 제때 올라오면). 시트가 덮고 있어 보이지 않아요.
    /// 눈에 보이는 흐름은 시트가 다 올라온 누른 뒤 약 2.8초에 끝나요.
    static var total: Double { sheetAt + sheetCover }

    struct Frame: Equatable {
        /// 다가가기 진행 (ease-in-out을 거친 0~1). 1이면 부엌 오른쪽 문이 클로즈업의 닫힌 문 자리에 와요.
        var pushIn: Double
        /// 카드 · 탭 바 · 요정 버튼 · 반짝임 불투명도.
        var chromeOpacity: Double
        /// 클로즈업 그림을 그릴지. 다가가기가 끝난 순간부터 — 그 전엔 뷰 트리에도 없어요.
        var showsCloseup: Bool
        /// 문 열림 진행 (ease-in-out을 거친 0~1). 1이면 Figma 4번 모습.
        var doorProgress: Double
        /// 닫힌 문(돌아가는 문) 불투명도. 문 열림 끝 무렵 Figma 4번의 열린 문으로 겹쳐 바뀌어요 (같은 클로즈업 안의 문 두 장).
        var closedDoorOpacity: Double
        /// 4번 장면 중인지 (`rest`가 아님).
        var isInScene = true
        /// 밤이어도 상태 바를 낮 글자색으로 바꿨는지 — 다가가기 가운데(0.3초)부터 (2026-12-09 사용자 결정).
        var daylightStatusBar = false

        /// 장면이 없을 때 (평소 부엌).
        static let rest = Frame(pushIn: 0, chromeOpacity: 1, showsCloseup: false, doorProgress: 0, closedDoorOpacity: 1,
                                isInScene: false)

        /// 밤 부엌 그림 정도 (0 낮 ~ 1 밤). 밤에 다가가는 동안 밤 → 낮으로 밝아져 0.6초에 낮 — 낮 클로즈업으로 바꿔 끼워도
        /// 튀지 않아요 (명세 10-3, 2026-12-09 사용자 결정). 장면이 없거나 낮이면 `nil` — 부엌이 `isNight`대로 (시트 뒤에서
        /// 장면을 거두면 그대로 밤으로 돌아와요).
        func nightBlend(isNight: Bool) -> Double? {
            guard isNight, isInScene else { return nil }
            return 1 - pushIn
        }

        /// 상태 바 글자를 밤(흰 글자)으로 둘지.
        func darkStatusBar(isNight: Bool) -> Bool {
            isNight && !daylightStatusBar
        }
    }

    /// 돌아가는 문이 Figma 열린 문으로 바뀌기 시작하는 문 열림 진행 (시간 기준). 두 문이 거의 겹치는 마지막 15%만 겹쳐
    /// 손잡이 · 메모지가 두 벌로 보이지 않게 해요 (디자인 QA 2026-12-08).
    static let crossfadeStart: Double = 0.85

    /// 장면 시작 뒤 `time`초의 모습. `nil`(장면 없음)이나 동작 줄이기면 평소 부엌 — 동작 줄이기는 장면 없이 3번 뒤 시트가 바로 올라와요.
    static func frame(at time: Double?, reduceMotion: Bool = false) -> Frame {
        guard let time, !reduceMotion else { return .rest }
        let ease = CubicBezierEasing.easeInOut
        func progress(_ from: Double, _ length: Double) -> Double { min(1, max(0, (time - from) / length)) }
        let raw = progress(pushIn, open)
        let crossfade = min(1, max(0, (raw - crossfadeStart) / (1 - crossfadeStart)))
        return Frame(pushIn: ease(progress(0, pushIn)),
                     chromeOpacity: 1 - ease(progress(0, chromeFade)),
                     showsCloseup: time >= pushIn,
                     doorProgress: ease(raw),
                     closedDoorOpacity: 1 - crossfade,
                     daylightStatusBar: time >= pushIn / 2)
    }
}

/// 다가가기 기하 — 부엌 그림을 고정점(`anchor`) 기준으로 키워, 끝(진행 1)에서 부엌 오른쪽 문(`kitchenDoor`, 화면 좌표)이
/// 클로즈업의 닫힌 문(`closeupDoor`, 화면 좌표)과 정확히 겹치게 해요. 같은 그림을 같은 배율로 그린 클로즈업이라
/// 그 순간 바꿔 끼워도 튀지 않아요.
struct FirstVisitPushIn: Equatable {
    /// 끝 배율 (약 ×2.035 — 화면 폭이 402가 아니면 클로즈업을 늘린 만큼 더).
    let scale: CGFloat
    /// 키워도 움직이지 않는 화면 점.
    let anchor: CGPoint

    init(kitchenDoor: CGRect, closeupDoor: CGRect) {
        scale = closeupDoor.width / kitchenDoor.width
        // 끝 모습 p → scale·p + t, t = closeupDoor.origin − scale·kitchenDoor.origin. 고정점 A = t / (1 − scale).
        let tx = closeupDoor.minX - scale * kitchenDoor.minX
        let ty = closeupDoor.minY - scale * kitchenDoor.minY
        anchor = CGPoint(x: tx / (1 - scale), y: ty / (1 - scale))
    }

    /// 진행 `progress`(0~1)의 배율.
    func scale(at progress: Double) -> CGFloat {
        1 + (scale - 1) * CGFloat(progress)
    }

    /// 진행 `progress`에서 화면 점 `point`가 가는 자리.
    func apply(_ point: CGPoint, progress: Double) -> CGPoint {
        let s = scale(at: progress)
        return CGPoint(x: anchor.x + s * (point.x - anchor.x), y: anchor.y + s * (point.y - anchor.y))
    }

    /// 화면 폭 `screenWidth`에서 클로즈업 닫힌 문의 화면 자리 (클로즈업은 402 캔버스를 폭에 맞춰 늘려 위 끝에 붙여요).
    static func closeupDoor(screenWidth: CGFloat) -> CGRect {
        let k = screenWidth / FirstVisitDoorScene.canvas.width
        let r = FirstVisitDoorScene.closedDoorFrame
        return CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)
    }
}

/// 4번 클로즈업 (Figma `주방/메인_최초_4`). 화면 전체를 덮고 (탭 바 · 카드 위), 누르면 남은 움직임을 건너뛰어요.
/// 다가가기가 끝난 순간(`FirstVisitDoorTimeline.Frame.showsCloseup`)에만 뷰 트리에 들어오고, 불투명도 변화 없이 한 프레임에 나타나요.
/// 그리기: Figma 4번 장면(열린 문 포함, `first_visit_door_scene`) 위에 부엌 오른쪽 문을 약 ×2.035로 키운 닫힌 문을
/// 경첩(오른쪽 끝)으로 돌려 열고, 끝 무렵 Figma 열린 문으로 겹쳐 바꿔요 → 끝 모습은 Figma 그대로.
/// 닫힌 문 바깥으로 삐져나온 열린 문 위 · 아래 끝은 냉장고 몸통 · 서랍 그림으로 덮어 둬요.
struct FirstVisitDoorScene: View {
    /// 지금 모습 (바깥 `RootView`의 시계가 정해요).
    let frame: FirstVisitDoorTimeline.Frame
    let onTap: () -> Void

    /// Figma 화면 크기 (그 좌표로 그리고 화면 폭에 맞춰 늘려요).
    static let canvas = CGSize(width: 402, height: 874)
    /// Figma 내보내기 자리 (화면 틀로 잘린 모양).
    static let sceneFrame = CGRect(x: 0, y: 68, width: 402, height: 806.249)
    static let shapeFrame = CGRect(x: 0, y: 82, width: 402, height: 792)
    static let drawerFrame = CGRect(x: 0, y: 711.621, width: 402, height: 162.379)
    /// 닫힌 오른쪽 문: 부엌 문(Figma (127.62, 178.80) 128×305.69)을 왼쪽 문 두 자리(부엌 (3.59, 179.18) 124.27 →
    /// 4번 (−70.69, 89.59) 252.95)에서 구한 ×2.0355로 옮긴 자리 (181.77, 88.82, 260.55×622.24). 오른쪽 끝(x ≈ 442)이 경첩.
    /// 다가가기도 부엌 문을 이 자리로 옮겨요 (`FirstVisitPushIn`).
    static let closedDoorFrame = CGRect(x: 181.77, y: 88.82, width: 260.55, height: 622.24)
    /// 닫혀 있을 때 두 문 사이 틈 — 손그림 문 가장자리 사이로 안쪽 그림이 비치지 않게 몸통 색으로 덮어요.
    /// 문이 열리기 시작하면 바로 걷어요. 왼쪽 끝 179 — 다가가기 끝의 부엌 그림(×2.035)에서 두 문 사이 몸통 띠가 179~186이라
    /// 바꿔 끼우는 순간 틈 굵기가 같아요 (예전 176이면 3pt 굵어져 튀어 보였어요).
    static let closedSeam = CGRect(x: 179, y: 88.82, width: 11, height: 622.24)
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
            scene(frame)
                .frame(width: Self.canvas.width, height: Self.canvas.height, alignment: .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .background(KitchenMainView.background(isNight: false))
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

