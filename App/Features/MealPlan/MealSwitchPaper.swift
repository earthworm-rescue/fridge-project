import SwiftUI
import DesignSystem

// 귀퉁이 종이 `Switch Paper` — 식단표 리스트 ↔ 플래너 전환 (명세 "귀퉁이 종이 탭으로 구체화", 사용자 결정 2026-12-23).
// Figma 섹션 `식단표 Switch Paper 시안` (1864:38003): 리스트 화면의 종이 1864:38046 · 플래너 화면의 종이 1864:38425.
// 모양 · 크기 · 누르는 곳 · 들썩임 · 전환 움직임을 이 파일에만 둬요 — 모양이 정해지면 Figma `Switch Paper` 컴포넌트에 맞춰 여기만 고쳐요.

/// 식단표의 두 화면. 같은 주의 같은 줄(`MealPlanEntry`)을 보여 줘요.
enum MealPlanScreen: String, CaseIterable, Sendable {
    case list, planner

    /// 귀퉁이 종이를 누르면 가는 화면.
    var other: MealPlanScreen { self == .list ? .planner : .list }
}

/// 화면 왼쪽 아래에 걸친 종이 두 장. 누르면 다른 화면으로 바꿔요.
struct MealSwitchPaper: View {
    /// Figma에서 만들 속성 `View` (`Variant`) List / Planner — 지금 보고 있는 화면이에요. 종이 그림은 **바꿔 갈 화면**의 종이:
    /// List면 플래너(포스트잇), Planner면 공책 종이.
    let view: MealPlanScreen
    /// 식단표 화면 폭 (누르는 곳에서 탭 바 자리를 빼요).
    var pageWidth: CGFloat = 0
    /// 화면에 보이고 누를 수 있는지 (글을 쓰는 중 · 요리 추천이 덮은 동안 · 전환 중엔 `false`). 들썩임은 `true`가 된 뒤 시작해요.
    var isActive = true
    /// 눌렀어요. `wait`: 출렁임이 끝날 때까지 남은 시간 — 그만큼 기다렸다가 바꿔요 (바로 바꿀 땐 0).
    let action: (_ wait: Duration) -> Void

    /// Figma 틀: x −70, 162×152, 아래 끝 = 화면 아래 끝.
    static let artSize = CGSize(width: 162, height: 152)
    static let artX: CGFloat = -70
    /// 화면에 보이는 자리의 틀 92×152. 누르는 곳은 이 안에서 종이 모양 그대로예요 (`MealSwitchHitShape`).
    static let hitSize = CGSize(width: artSize.width + artX, height: artSize.height)
    /// 앞 종이 124×124 (틀 안 y 14) · 뒤 종이는 같은 크기를 15° 돌린 것 (Figma x 42, 왼쪽 위 모서리 기준).
    static let paperSide: CGFloat = 124
    static let frontY: CGFloat = 14
    static let backOrigin = CGPoint(x: 42.0036, y: 0)
    static let backAngle: Double = 15

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    /// 이번에 들어와서 이미 들썩였는지 — 한 번 들어올 때 한 번만.
    @State private var hinted = false
    /// 지금 시킨 들썩임 — 바뀔 때마다 지금 모습에서 이어서 들썩여요.
    @State private var bounce = MealSwitchBounce()
    /// 손가락이 닿은 순간 (출렁임이 시작된 때).
    @State private var pressedAt: ContinuousClock.Instant?

    var body: some View {
        // 숨길 땐 아예 빼요 — 바깥 화면의 `accessibilityHidden(false)`가 이겨서, 안 보여도 VoiceOver에 남았어요.
        ZStack {
            if isActive { button }
        }
        // 메뉴가 닫히는 때(바깥이 다시 읽히기 시작)에 나타나면 버튼 자리가 화면 전체로 잡혀요 — 종이 자리에 묶어 둬요.
        .accessibilityElement(children: .contain)
        .task(id: isActive) { await hint() }
    }

    private var button: some View {
        Button {
            // 한 번이라도 누르면 다음부터 안 들썩여요.
            MealSwitchHintRecord().markTapped()
            // 손가락 없이 눌렀으면(음성 명령 · 키보드) 출렁임도 여기서 시작해요.
            if pressedAt == nil { pressed() }
            action(MealSwitchPress.wait(since: pressedAt))
            pressedAt = nil
        } label: {
            art
                .frame(width: Self.hitSize.width, height: Self.hitSize.height, alignment: .topLeading)
                .contentShape(MealSwitchHitShape(pageWidth: pageWidth))
        }
        .buttonStyle(MealSwitchPaperStyle(onPress: pressed))
        .accessibilityLabel(Self.accessibilityLabel(from: view))
    }

    /// VoiceOver: 어느 화면으로 바꾸는지.
    static func accessibilityLabel(from view: MealPlanScreen) -> String {
        switch view.other {
        case .planner: "포스트잇 뷰로 바꾸기"
        case .list: "리스트 뷰로 바꾸기"
        }
    }

    private func hint() async {
        guard isActive, !hinted, MealSwitchHintRecord().shouldHint(reduceMotion: reduceMotion) else { return }
        try? await Task.sleep(for: .seconds(MealSwitchHint.delay))
        guard !Task.isCancelled, MealSwitchHintRecord().shouldHint(reduceMotion: reduceMotion) else { return }
        hinted = true
        bounce = bounce.next(isHint: true)
    }

    /// 손가락이 닿는 순간 한 번 출렁이고, 다 출렁인 다음에 화면이 바뀌어요 (사용자 결정 2026-12-28).
    /// 동작 줄이기 · VoiceOver는 출렁임 없이 바로 바뀌어요.
    private func pressed() {
        guard MealSwitchPress.bounces(reduceMotion: reduceMotion, voiceOver: voiceOverEnabled) else { return }
        pressedAt = .now
        bounce = bounce.next(isHint: false)
    }

    private var art: some View {
        ZStack(alignment: .topLeading) {
            Self.backPaper(for: view.other)
                .frame(width: Self.paperSide, height: Self.paperSide)
                .rotationEffect(.degrees(Self.backAngle), anchor: .topLeading)
                .offset(x: Self.backOrigin.x, y: Self.backOrigin.y)
                .modifier(MealSwitchBounceEffect(bounce: bounce, isBack: true))
            MealSwitchFrontPaper(screen: view.other)
                .frame(width: Self.paperSide, height: Self.paperSide)
                .offset(y: Self.frontY)
                .modifier(MealSwitchBounceEffect(bounce: bounce, isBack: false))
        }
        .frame(width: Self.artSize.width, height: Self.artSize.height, alignment: .topLeading)
        .offset(x: Self.artX)
    }

    @ViewBuilder
    private static func backPaper(for screen: MealPlanScreen) -> some View {
        switch screen {
        case .planner:
            RoundedRectangle(cornerRadius: DSRadius.s3).fill(DSColor.Primitive.cyan200)
        case .list:
            MealSwitchNotebook(color: DSColor.Primitive.gray200)
        }
    }

    /// 앞 종이가 화면 영역(`size`, 아래 끝 = 화면 아래 끝)에서 차지하는 자리 — 전환 때 여기서부터 커져요.
    static func frontRect(in size: CGSize) -> CGRect {
        CGRect(x: artX, y: size.height - artSize.height + frontY, width: paperSide, height: paperSide)
    }
}

/// 귀퉁이 종이를 누르는 곳: 보이는 종이 두 장 모양 그대로(뒤 종이는 돌아간 모양), 탭 바 자리는 빼요.
/// 놓인 틀(92×152)의 왼쪽 아래 = 화면 왼쪽 아래.
struct MealSwitchHitShape: Shape {
    let pageWidth: CGFloat

    /// 탭 바 알약 (`TabBar` 3칸 228×52 + 유리 테두리 사방 4, 알약 아래 끝 = 화면 아래 끝 24 위). 화면 가운데라 좁은 화면일수록 종이 쪽으로 와요.
    static func tabBar(pageWidth: CGFloat, height: CGFloat) -> CGRect {
        let size = CGSize(width: 236, height: 60)
        return CGRect(x: (pageWidth - size.width) / 2, y: height - DSSpacing.s6 + DSSpacing.s1 - size.height,
                      width: size.width, height: size.height)
    }

    func path(in rect: CGRect) -> Path {
        typealias P = MealSwitchPaper
        let paper = CGRect(x: 0, y: 0, width: P.paperSide, height: P.paperSide)
        let sheet = Path(roundedRect: paper, cornerRadius: DSRadius.s3)
        let front = sheet.offsetBy(dx: P.artX, dy: P.frontY)
        let back = sheet.applying(CGAffineTransform(rotationAngle: P.backAngle * .pi / 180))
            .offsetBy(dx: P.artX + P.backOrigin.x, dy: P.backOrigin.y)
        var path = front.union(back).intersection(Path(CGRect(origin: .zero, size: rect.size)))
        if pageWidth > 0 {
            path = path.subtracting(Path(roundedRect: Self.tabBar(pageWidth: pageWidth, height: rect.height),
                                         cornerRadius: 30))
        }
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// 색 같은 눌림 모습은 시안에 없어서 그대로 두고, 눌리는 순간만 알려요.
private struct MealSwitchPaperStyle: ButtonStyle {
    let onPress: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { onPress() }
            }
    }
}

/// 앞 종이: 플래너 = 오른쪽 위가 접힌 노란 포스트잇, 리스트 = 회색 공책 종이. 전환 때는 이 종이가 커져요.
/// (공책 종이의 링 구멍 · 빨간 여백선은 Figma에서도 화면 왼쪽 밖이라 그리지 않아요.)
private struct MealSwitchFrontPaper: View {
    let screen: MealPlanScreen

    var body: some View {
        switch screen {
        case .planner:
            MealFoldedPaper(color: DSColor.Primitive.yellow200, fold: DSColor.Primitive.yellow300)
        case .list:
            MealSwitchNotebook(color: DSColor.Primitive.gray100)
        }
    }
}

/// 귀퉁이 공책 종이: 모서리 12, 가로 줄 y 12부터 16 간격 0.5pt `cyan/300` (Figma `Paper 1` · `Paper 2`).
private struct MealSwitchNotebook: View {
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: DSRadius.s3)
            .fill(color)
            .overlay {
                Canvas { context, size in
                    var y = DSSpacing.s3
                    while y < size.height {
                        context.fill(Path(CGRect(x: 0, y: y - 0.25, width: size.width, height: 0.5)),
                                     with: .color(DSColor.Primitive.cyan300))
                        y += DSSpacing.s4
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.s3))
    }
}

// MARK: 접힌 모서리 (요일 종이와 같이 써요)

/// 모서리 12에 오른쪽 위 32가 접힌 종이. 접혀서 없는 자리는 비어 있어요 (Figma는 흰 삼각형 — 바탕이 흰색이라 같아요).
struct MealFoldedPaper: View {
    let color: Color
    let fold: Color

    /// 접힌 크기 32 (Figma `Union` 32×32).
    nonisolated static let foldSize: CGFloat = DSSize.s8

    var body: some View {
        MealFoldedPaperShape(fold: Self.foldSize)
            .fill(color)
            .overlay(alignment: .topTrailing) {
                MealFoldShape().fill(fold).frame(width: Self.foldSize, height: Self.foldSize)
            }
    }
}

/// 종이 바깥 모양: 둥근 네모에서 오른쪽 위를 `fold`만큼 비스듬히 잘라요. 0이면 그냥 둥근 네모.
struct MealFoldedPaperShape: Shape {
    var fold: CGFloat
    var radius: CGFloat = DSRadius.s3

    func path(in rect: CGRect) -> Path {
        let rounded = Path(roundedRect: rect, cornerRadius: radius, style: .circular)
        guard fold > 0 else { return rounded }
        var corner = Path()
        corner.move(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
        corner.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
        corner.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        corner.closeSubpath()
        return rounded.subtracting(corner)
    }
}

/// 접힌 조각: 왼쪽 아래만 둥근(12) 삼각형.
struct MealFoldShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY),
                    radius: DSRadius.s3)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: 들썩임 (처음 들어왔을 때 힌트 · 누를 때마다 한 번)

/// (임시) 누를 때의 출렁임 값 — 휴대폰에서 보고 여기만 고쳐요. 처음 힌트(`MealSwitchHint`)보다 세요.
enum MealSwitchPress {
    /// 가장 높이 올라갔을 때: 위로 18, 오른쪽으로 9° (`MealSwitchHint.degreesPerPoint`).
    static let lift: CGFloat = 18
    /// 종이 한 장이 올라갔다 내려오는 시간 · 뒤 종이가 늦는 시간.
    static let duration = 0.31
    static let backDelay = 0.07
    /// 두 장 모두 멈춘 뒤 바뀌게 두는 틈 — 누른 뒤 움직임이 그려지기 시작할 때까지 조금 걸려요 (시뮬레이터에서 60ms쯤, 2026-12-28).
    static let rest = 0.07
    /// 누른 순간부터 화면이 바뀌기 시작할 때까지 (0.45초를 넘지 않게).
    static let total = duration + backDelay + rest

    /// 출렁일지 (순수 규칙). 동작 줄이기 · VoiceOver는 출렁이지 않고 바로 바뀌어요.
    static func bounces(reduceMotion: Bool, voiceOver: Bool) -> Bool { !reduceMotion && !voiceOver }

    /// 누른 순간부터 센, 바뀌기까지 남은 시간 (순수 계산). 오래 누르고 있다 뗐거나 출렁이지 않았으면 0.
    static func wait(since pressedAt: ContinuousClock.Instant?, now: ContinuousClock.Instant = .now) -> Duration {
        guard let pressedAt else { return .zero }
        return max(.zero, .seconds(total) - (now - pressedAt))
    }
}

/// (임시) 처음 들어왔을 때의 들썩임 값 — 명세엔 "2~3번 살짝"만 있어요. 휴대폰에서 보고 정해요.
enum MealSwitchHint {
    /// 한 번 들썩이는 데 걸리는 시간.
    static let duration = 0.35
    /// 가장 높이 올라갔을 때: 위로 6, 오른쪽으로 3° (왼쪽 아래 기준).
    static let lift: CGFloat = 6
    static let degreesPerPoint = 0.5

    /// `lift`: 지금 올라간 높이 (0 = 제자리). 힌트와 누를 때가 같은 값을 써서, 힌트 도중에 눌러도 안 튀어요.
    static func pose(lift: Double) -> (y: CGFloat, degrees: Double) { (-lift, lift * degreesPerPoint) }

    /// 올라가고 내려오는 곡선 (사인 반쪽씩).
    static let rise = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.329, y: 0.5173), endControlPoint: UnitPoint(x: 0.6397, y: 1))
    static let fall = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3603, y: 0), endControlPoint: UnitPoint(x: 0.671, y: 0.4827))

    /// 뒤 종이는 앞 종이보다 이만큼 늦게 따라와요 — 두 장이 따로 들썩여요 (사용자 결정 2026-12-28).
    static let backDelay = 0.1

    /// 화면에 들어온 뒤 들썩이기까지.
    static let delay = 0.6
}

/// 들썩임 한 묶음: 처음 힌트면 3번, 누를 때는 1번. `id`가 달라서 또 시켜도 다시 움직여요.
struct MealSwitchBounce: Equatable {
    private(set) var id = 0
    private(set) var isHint = false

    func next(isHint: Bool) -> MealSwitchBounce { MealSwitchBounce(id: id + 1, isHint: isHint) }
}

/// 종이 한 장의 들썩임. 두 장 모두 화면 왼쪽 아래 끝을 축으로 돌아요.
private struct MealSwitchBounceEffect: ViewModifier {
    let bounce: MealSwitchBounce
    /// 뒤 종이는 조금 늦어요.
    let isBack: Bool

    /// 그림 틀은 화면 왼쪽 밖 70에서 시작해서, 화면 왼쪽 끝이 틀 안에서는 70 / 162예요.
    static let anchor = UnitPoint(x: -MealSwitchPaper.artX / MealSwitchPaper.artSize.width, y: 1)

    func body(content: Content) -> some View {
        content
            .frame(width: MealSwitchPaper.artSize.width, height: MealSwitchPaper.artSize.height, alignment: .topLeading)
            // 두 클로저는 `@Sendable` — SwiftUI가 메인 밖에서 불러도 멈추지 않아요 (토스트 층 크래시와 같은 까닭).
            .keyframeAnimator(initialValue: 0.0, trigger: bounce) { @Sendable content, lift in
                let pose = MealSwitchHint.pose(lift: lift)
                content
                    .rotationEffect(.degrees(pose.degrees), anchor: Self.anchor)
                    .offset(y: pose.y)
            } keyframes: { @Sendable [bounce, isBack] now in
                MealSwitchBounceTrack(isHint: bounce.isHint, isBack: isBack, now: now)
            }
    }
}

/// 종이 한 장의 움직임 전체: (늦으면) 지금 모습으로 기다렸다가, 힌트면 3번 · 누를 때는 1번.
struct MealSwitchBounceTrack: KeyframeTrackContent {
    let isHint: Bool
    let isBack: Bool
    let now: Double

    private var delay: Double { !isBack ? 0 : isHint ? MealSwitchHint.backDelay : MealSwitchPress.backDelay }

    var body: some KeyframeTrackContent<Double> {
        // 0초짜리 키프레임은 시작 값이 숫자가 아니게 돼서 종이가 한 순간 사라져요 — 늦을 때만 넣어요.
        if delay > 0 {
            LinearKeyframe(now, duration: delay)
            MealSwitchBounces(isHint: isHint)
        } else {
            MealSwitchBounces(isHint: isHint)
        }
    }
}

private struct MealSwitchBounces: KeyframeTrackContent {
    let isHint: Bool

    var body: some KeyframeTrackContent<Double> {
        // 되풀이 문(`for`)은 여기서 타입을 못 정해서 펼쳐 써요.
        if isHint {
            MealSwitchBounceOnce(lift: MealSwitchHint.lift, duration: MealSwitchHint.duration)
            MealSwitchBounceOnce(lift: MealSwitchHint.lift, duration: MealSwitchHint.duration)
            MealSwitchBounceOnce(lift: MealSwitchHint.lift, duration: MealSwitchHint.duration)
        } else {
            MealSwitchBounceOnce(lift: MealSwitchPress.lift, duration: MealSwitchPress.duration)
        }
    }
}

/// 한 번 올라갔다 내려오기. 끝나면 정확히 제자리.
private struct MealSwitchBounceOnce: KeyframeTrackContent {
    let lift: Double
    let duration: Double

    var body: some KeyframeTrackContent<Double> {
        LinearKeyframe(lift, duration: duration / 2, timingCurve: MealSwitchHint.rise)
        LinearKeyframe(0, duration: duration / 2, timingCurve: MealSwitchHint.fall)
    }
}

/// 귀퉁이 종이를 한 번이라도 눌렀는지 — 누르기 전엔 들어올 때마다 들썩이고, 누른 뒤엔 다시 안 해요.
/// (임시) 다른 식단표 팁처럼 기기 `UserDefaults`에만 저장해요.
struct MealSwitchHintRecord {
    var defaults: UserDefaults = .standard

    static let key = "mealPlan.switchPaperTapped"

    func markTapped() { defaults.set(true, forKey: Self.key) }

    /// 들썩일지. 손 움직임 줄이기면 안 해요.
    func shouldHint(reduceMotion: Bool) -> Bool {
        !reduceMotion && !defaults.bool(forKey: Self.key)
    }
}

// MARK: 전환 움직임

/// (임시) 전환 값 — 명세에 시간 · 곡선이 없어서 앱의 판 올라오기(`FloatingSheetMotion` 0.3초 easeOut)를 그대로 써요.
enum MealSwitchMotion {
    static let duration = FloatingSheetMotion.duration

    /// 손 움직임 줄이기면 nil (바로 바뀌어요).
    static func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: duration)
    }

    /// 커지는 종이 자리: 앞 종이 자리(0) → 화면 영역 전체(1).
    static func rect(progress: CGFloat, in size: CGSize) -> CGRect {
        let from = MealSwitchPaper.frontRect(in: size)
        let p = min(max(progress, 0), 1)
        let minX = from.minX * (1 - p), minY = from.minY * (1 - p)
        let maxX = from.maxX + (size.width - from.maxX) * p
        let maxY = from.maxY + (size.height - from.maxY) * p
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// 종이 그림이 옅어지며 새 화면이 드러나는 정도 (1 = 종이만): 반쯤 커진 뒤부터 사라져요.
    static func paperOpacity(progress: CGFloat) -> Double {
        Double(min(max((1 - progress) / 0.5, 0), 1))
    }
}

/// 새 화면을 귀퉁이 종이 모양으로 잘라 키워요. `progress` 1이면 아무것도 안 가려요.
struct MealSwitchReveal: ViewModifier, Animatable {
    /// 새로 나타나는 화면.
    let screen: MealPlanScreen
    var progress: CGFloat

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if progress < 1 {
                    GeometryReader { proxy in
                        let rect = MealSwitchMotion.rect(progress: progress, in: proxy.size)
                        MealSwitchFrontPaper(screen: screen)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                            .opacity(MealSwitchMotion.paperOpacity(progress: progress))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .clipShape(MealSwitchRevealShape(screen: screen, progress: progress))
    }
}

/// 커지는 종이의 바깥 모양 — 접힌 모서리와 둥근 모서리는 다 커지면 0이 돼요.
private struct MealSwitchRevealShape: Shape {
    let screen: MealPlanScreen
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // 다 바뀐 화면은 아래쪽을 자르지 않아요 — 포스트잇에 쓰는 동안 종이가 키보드 뒤로 이어져요.
        guard progress < 1 else { return MealOpenBottomShape().path(in: rect) }
        let left = CGFloat(MealSwitchMotion.paperOpacity(progress: progress))
        let grown = MealSwitchMotion.rect(progress: progress, in: rect.size).offsetBy(dx: rect.minX, dy: rect.minY)
        return MealFoldedPaperShape(fold: screen == .planner ? MealFoldedPaper.foldSize * left : 0,
                                    radius: DSRadius.s3 * left)
            .path(in: grown)
    }
}

#Preview("Switch Paper") {
    HStack(spacing: DSSpacing.s6) {
        ForEach(MealPlanScreen.allCases, id: \.self) { view in
            Color.clear
                .frame(width: 190, height: 190)
                .overlay(alignment: .bottomLeading) { MealSwitchPaper(view: view) { _ in } }
                .background(DSColor.Background.default)
                .clipped()
        }
    }
    .padding()
    .background(DSColor.Background.inverse)
}
