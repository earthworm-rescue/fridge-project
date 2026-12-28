import SwiftUI
import UIKit
import DesignSystem

// 요일 종이 떼어 내기 (명세 "떼어 내기", 시안 1881:46946 `삭제` · 1923:53052 `완료` · 1882:49054 `요일 미정`).
// 접힌 모서리를 끌면 종이는 제자리에 있고 모서리만 크게 접혀 내려와요. 나머지 화면은 탭 바까지 어두워지고 버튼 3개가 떠요.
// 접힌 모양 · 어느 버튼이 켜지는지 · 움직임 값은 모두 이 파일에만 있어요.

/// 어느 버튼이 켜지는지 정하는 값 — 폰에서 끌어 보고 여기서만 고쳐요 (결정 2026-12-28).
/// 접힌 모서리 끝의 가로 자리(종이 너비에 대한 비율)로 세 자리를 나눠요. 시안 끝 자리: 삭제 0.20 · 완료 0.46 · 요일 미정 0.70.
enum MealPeelTuning {
    /// `삭제` | `완료`가 갈리는 곳 (시안 둘의 가운데).
    static let deleteEnd: CGFloat = 0.33
    /// `완료` | `요일 미정`이 갈리는 곳 (시안 둘의 가운데).
    static let doneEnd: CGFloat = 0.58
    /// `완료` · `요일 미정`은 접힌 모서리에서 이만큼 아래로 끌어야 켜져요 — 왼쪽으로 곧게 끌 때 `완료`가 스치지 않고,
    /// 살짝 건드린 걸로 실행되지 않게.
    static let pullDown: CGFloat = 96
    /// `요일 미정`은 접힌 모서리에서 손가락까지가 이 각도(가로에서 잰 도)보다 가팔라야 켜져요 — 대각선으로 `완료`에 가는 길에
    /// 스치지 않게. 시안: 요일 미정 72 · 완료 55.
    static let unsetAngle: CGFloat = 63
    /// 켜진 `요일 미정`은 이만큼 더 누워야 꺼져요 (도).
    static let angleHysteresis: CGFloat = 3
    /// 켜진 버튼은 경계를 이만큼 더 넘어야 바뀌어요 (경계에서 깜빡이지 않게).
    static let hysteresis: CGFloat = 8
    /// 아래로 멀리 끌면 종이가 팽팽해지며 모서리 끝이 왼쪽으로 밀려요. 손가락이 이 자리보다 오른쪽이면 끝도 여기서 멈춰요
    /// (시안 `요일 미정` 끝 자리) — 곧게 아래로 끌 때 `완료`로 넘어가지 않게.
    static let unsetRest: CGFloat = 0.7
}

/// 떼는 중에 켜지는 버튼.
enum MealPeelChoice: Hashable, Sendable {
    /// 그날 요리 모두 삭제 (왼쪽).
    case delete
    /// 그날 요리 모두 완료 (가운데). 이미 모두 완료한 날은 되돌리기.
    case done(MealDoneToggle)
    /// 그날 요리 모두 요일 미정으로 (오른쪽).
    case unset

    /// 접힌 모서리 끝(`tip`, 종이 왼쪽 위 기준)이 가리키는 버튼 (순수 계산).
    /// - Parameters:
    ///   - finger: 손가락 자리 — 끈 방향은 이걸로 봐요 (짧은 종이에선 끝이 먼저 멈춰서). 없으면 `tip`.
    ///   - toggle: 가운데 버튼이 `완료`인지 `되돌리기`인지.
    ///   - current: 지금 켜진 버튼 — 경계를 `hysteresis`만큼 더 넘어야 바뀌어요.
    static func at(_ tip: CGPoint, finger: CGPoint? = nil, paper: CGSize, toggle: MealDoneToggle = .complete,
                   current: MealPeelChoice? = nil) -> MealPeelChoice? {
        typealias T = MealPeelTuning
        let slack = T.hysteresis
        let deleteEnd = paper.width * T.deleteEnd + (current == .delete ? slack : current == nil ? 0 : -slack)
        if tip.x < deleteEnd { return .delete }
        let isLow = current != nil && current != .delete
        guard tip.y >= MealFoldedPaper.foldSize + T.pullDown - (isLow ? slack : 0) else { return nil }
        let rest = MealPeelFold.restTip(paper: paper), end = finger ?? tip
        let angle = atan2(end.y - rest.y, max(rest.x - end.x, 0)) * 180 / .pi
        let isSteep = angle >= T.unsetAngle - (current == .unset ? T.angleHysteresis : 0)
        let doneEnd = paper.width * T.doneEnd + (current == .done(toggle) ? slack : current == .unset && isSteep ? -slack : 0)
        if tip.x < doneEnd { return .done(toggle) }
        return isSteep ? .unset : nil
    }
}

/// 접힌 모양 하나 (순수 계산, 종이 왼쪽 위 기준): 접는 선 `top`–`side`, 접혀 내려온 모서리 끝 `tip`.
///
/// 규칙: 모서리를 `tip`으로 옮긴 진짜 접기(접는 선 = 모서리와 `tip`의 수직이등분선)에서 시작하되, 시안 두 장에 맞춰
/// - 접는 선 위 끝은 x 72보다 왼쪽으로 못 가요 (시안 둘 다 72),
/// - 많이 접을수록 접는 선 오른쪽 끝이 진짜 접기보다 위에 있어요 (0.767배).
/// 처음 모습(끝 = 모서리에서 32 · 32)은 평소 접힌 모서리와 똑같고, 시안 세 장과는 2pt 안에서 맞아요.
struct MealPeelFold: Equatable, Sendable {
    let top: CGPoint
    let side: CGPoint
    let tip: CGPoint

    /// 접는 선 위 끝이 갈 수 있는 가장 왼쪽 (시안).
    static let pinX: CGFloat = 72
    /// 시안 값: 다 접었을 때 진짜 접기에 곱하는 비율 (위 끝 · 오른쪽 끝), 다 접힌 걸로 치는 거리.
    private static let topScale: CGFloat = 1.15
    private static let sideScale: CGFloat = 0.767
    private static let fullPull: CGFloat = 240
    /// 오른쪽 끝 비율에 더하는 값 — 시안 `완료`(모서리에서 가로 191)만 접는 선이 11 낮아요. 양옆 `midSpread`에서 0이 돼요.
    private static let midScale: CGFloat = 0.056
    private static let midPull: CGFloat = 191
    private static let midSpread: CGFloat = 85
    /// 고정된 위 끝에서 모서리 끝까지 늘어나는 한계 (시안 오른쪽 316 / 282). 넘게 끌면 종이가 팽팽해져 더 안 가요.
    private static let stretch: CGFloat = 1.13

    static func restTip(paper: CGSize) -> CGPoint {
        CGPoint(x: paper.width - MealFoldedPaper.foldSize, y: MealFoldedPaper.foldSize)
    }

    /// 손가락 자리를 종이 안에서 접힐 수 있는 자리로.
    static func clamped(_ finger: CGPoint, paper: CGSize) -> CGPoint {
        let rest = restTip(paper: paper)
        var tip = CGPoint(x: min(max(finger.x, 0), rest.x), y: max(finger.y, rest.y))
        let reach = (paper.width - pinX) * stretch
        let distance = hypot(tip.x - pinX, tip.y)
        if distance > reach {
            // 손가락 쪽으로 팽팽하게 당긴 자리. 손가락보다 왼쪽으로 밀리는 건 시안 `요일 미정` 자리까지만 — 거기서부턴 손가락을 따라가요.
            let pulled = pinX + (tip.x - pinX) * reach / distance
            let x = max(pulled, min(tip.x, paper.width * MealPeelTuning.unsetRest))
            tip = CGPoint(x: x, y: (reach * reach - (x - pinX) * (x - pinX)).squareRoot())
        }
        // 짧은 종이에서도 종이 아래 끝을 넘지 않아요 (아래 버튼을 가리지 않게).
        tip.y = max(min(tip.y, paper.height - DSSpacing.s1), rest.y)
        return tip
    }

    init(tip finger: CGPoint, paper: CGSize) {
        let tip = Self.clamped(finger, paper: paper)
        let dx = paper.width - tip.x, dy = tip.y
        let distance = hypot(dx, dy)
        let start = hypot(MealFoldedPaper.foldSize, MealFoldedPaper.foldSize)
        let pull = min(max((distance - start) / (Self.fullPull - start), 0), 1)
        // 진짜 접기의 접는 선이 위 변 · 오른쪽 변과 만나는 곳 (모서리에서 잰 길이).
        let trueTop = distance * distance / (2 * dx), trueSide = distance * distance / (2 * dy)
        let a = min(trueTop * (1 + (Self.topScale - 1) * pull), paper.width - Self.pinX)
        let offCenter = (dx - Self.midPull) / Self.midSpread
        let sideScale = Self.sideScale + Self.midScale * max(1 - offCenter * offCenter, 0)
        let b = min(trueSide * (1 + (sideScale - 1) * pull), paper.height - DSRadius.s3)
        self.tip = tip
        top = CGPoint(x: paper.width - a, y: 0)
        side = CGPoint(x: paper.width, y: b)
    }
}

/// 떼는 동안 남은 종이: 둥근 네모에서 접는 선 바깥(오른쪽 위)을 잘라요.
struct MealPeelPaperShape: Shape {
    var tip: CGPoint

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(tip.x, tip.y) }
        set { tip = CGPoint(x: newValue.first, y: newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let fold = MealPeelFold(tip: tip, paper: rect.size)
        var corner = Path()
        corner.move(to: fold.top)
        corner.addLine(to: fold.side)
        corner.addLine(to: CGPoint(x: rect.width, y: 0))
        corner.closeSubpath()
        return Path(roundedRect: CGRect(origin: .zero, size: rect.size), cornerRadius: DSRadius.s3, style: .circular)
            .subtracting(corner)
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// 접혀 내려온 조각 (종이 뒷면 색): 모서리 끝만 12로 둥글어요.
struct MealPeelFlapShape: Shape {
    var tip: CGPoint

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(tip.x, tip.y) }
        set { tip = CGPoint(x: newValue.first, y: newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let fold = MealPeelFold(tip: tip, paper: rect.size)
        var path = Path()
        path.move(to: fold.top)
        path.addArc(tangent1End: fold.tip, tangent2End: fold.side, radius: DSRadius.s3)
        path.addLine(to: fold.side)
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

// MARK: 상태

/// 지금 떼는 종이 하나. 끄는 동안 `tip`만 바뀌고, 그건 맨 위 층(`MealPeelLayer`)만 읽어요.
@MainActor @Observable
final class MealPeelModel {
    enum Phase {
        case dragging
        /// 실행하지 않고 제자리로 돌아가는 중.
        case returning
        /// 실행했어요 — 그 자리에서 사라지기만 해요.
        case committed
    }

    /// 떼는 종이 (끝나고 사라지는 동안에도 남아요). 요리는 저장소와 끊긴 사본이라 지운 뒤에도 그릴 수 있어요.
    private(set) var day: MealPlannerDay?
    /// 플래너에서 가려 둘 요일 — 맨 위 층이 대신 그려요.
    private(set) var hiddenWeekday: Int?
    private(set) var phase: Phase?
    private(set) var finger: CGPoint = .zero
    /// 그 종이의 화면 자리 (`.global`). 크기는 떼기 시작할 때 그대로예요 (`day`가 그때 사본이라 내용 높이도 그대로).
    private(set) var frame: CGRect = .zero
    /// 위 바 아래 끝 (`.global` y) — 스크롤로 위 바 밑에 들어간 부분은 떼는 동안에도 안 보여요.
    private(set) var clipTop: CGFloat = 0
    /// 어두운 바탕 · 버튼 / 종이의 진하기.
    private(set) var dim = 0.0
    private(set) var paperOpacity = 1.0

    /// 켜진 버튼.
    private(set) var choice: MealPeelChoice?
    /// 가운데 버튼 — 떼기 시작할 때 정해요 (모두 완료한 날이면 되돌리기).
    private(set) var toggle = MealDoneToggle.complete

    /// 사본의 원래 요리들 — `완료` · `되돌리기`를 한 뒤 선을 사본에도 옮겨요.
    @ObservationIgnored private var source: [MealPlanEntry] = []
    @ObservationIgnored private var frames: [Int: CGRect] = [:]
    @ObservationIgnored private var reduceMotion = false
    /// 돌아가기 · 사라지기를 움직이는 방법. 테스트가 끝나는 때를 붙잡아 중간을 봐요.
    @ObservationIgnored var animate: (Animation, @escaping () -> Void, @escaping () -> Void) -> Void = { animation, changes, completion in
        withAnimation(animation, completionCriteria: .logicallyComplete, changes, completion: completion)
    }

    /// (임시) 어두워지기 · 제자리로 돌아가기 · 끝나고 사라지기 — 줄 지우기와 같은 0.2초 easeOut.
    static let duration = 0.2
    private var animation: Animation? { reduceMotion ? nil : .easeOut(duration: Self.duration) }

    var isActive: Bool { day != nil }
    var tip: CGPoint { MealPeelFold.clamped(finger, paper: frame.size) }

    func setFrame(_ rect: CGRect, for weekday: Int) {
        frames[weekday] = rect
        // 화면이 밀리면 자리만 따라가요. 실행한 뒤엔 뒤에서 종이가 빈 요일로 줄어도 움직이지 않아요.
        if hiddenWeekday == weekday, phase != .committed { frame.origin = rect.origin }
    }

    /// 떼기 시작. 빈 요일이거나 다른 종이를 떼는 중이면 `false`.
    @discardableResult
    func begin(_ day: MealPlannerDay, clipTop: CGFloat = 0, reduceMotion: Bool = false) -> Bool {
        guard !isActive, !day.entries.isEmpty, let rect = frames[day.weekday], rect.width > 0 else { return false }
        self.reduceMotion = reduceMotion
        self.clipTop = clipTop
        self.day = day.detached()
        source = day.entries
        toggle = MealDoneToggle(isDone: day.entries.allSatisfy(\.isDone))
        choice = nil
        hiddenWeekday = day.weekday
        frame = rect
        finger = MealPeelFold.restTip(paper: rect.size)
        paperOpacity = 1
        phase = .dragging
        withAnimation(animation) { dim = 1 }
        return true
    }

    /// 끌기 시작한 곳에서 움직인 만큼.
    func drag(_ translation: CGSize, of weekday: Int) {
        guard phase == .dragging, day?.weekday == weekday else { return }
        let rest = MealPeelFold.restTip(paper: frame.size)
        finger = CGPoint(x: rest.x + translation.width, y: rest.y + translation.height)
        let next = MealPeelChoice.at(tip, finger: finger, paper: frame.size, toggle: toggle, current: choice)
        if next != choice { choice = next }
    }

    /// 손을 뗐어요. 켜진 버튼이 있으면 `perform`으로 바로 실행하고, 없으면 제자리로.
    func release(_ weekday: Int, perform: (MealPeelChoice, _ weekday: Int) -> Void) {
        guard phase == .dragging, day?.weekday == weekday else { return }
        guard let choice else { cancel(); return }
        if case .done = choice {
            // 종이는 떨어지지 않아요: 제자리로 돌아가면서 선이 그어지거나 지워져요.
            phase = .returning
            perform(choice, weekday)
            settle {
                self.finger = MealPeelFold.restTip(paper: self.frame.size)
                self.copyMarks()
            }
            return
        }
        // 먼저 바꿔요: 요리를 지우는 도중에도 화면이 다시 그려져서 줄어든 종이 자리가 `setFrame`으로 와요.
        phase = .committed
        perform(choice, weekday)
        // 접힌 종이가 옅어지는 동안 그 자리에 빈 요일 종이가 나타나요.
        settle {
            self.hiddenWeekday = nil
            self.paperOpacity = 0
        }
    }

    /// 실행하지 않고 제자리로 (어느 쪽도 안 켜짐 · 시스템이 끊음 · 앱이 뒤로 감).
    /// - Parameter weekday: 그 종이를 떼는 중일 때만. nil이면 어느 종이든.
    func cancel(_ weekday: Int? = nil) {
        guard phase == .dragging, weekday == nil || day?.weekday == weekday else { return }
        phase = .returning
        choice = nil
        settle { self.finger = MealPeelFold.restTip(paper: self.frame.size) }
    }

    /// 원래 요리의 긋기 선을 떼는 종이의 사본에도.
    private func copyMarks() {
        for (copy, entry) in zip(day?.entries ?? [], source) where copy.id == entry.id {
            copy.strokeSeed = entry.strokeSeed
            copy.isDone = entry.isDone
        }
    }

    private func settle(_ changes: @escaping () -> Void) {
        guard let animation else {
            changes()
            clear()
            return
        }
        animate(animation, {
            changes()
            self.dim = 0
        }, { self.clear() })
    }

    private func clear() {
        day = nil
        hiddenWeekday = nil
        phase = nil
        choice = nil
        source = []
        dim = 0
    }
}

extension MealPlannerDay {
    /// 저장소와 끊긴 사본 — 원래 요리를 지운 뒤에도 그릴 수 있어요.
    func detached() -> MealPlannerDay {
        MealPlannerDay(weekday: weekday, date: date, entries: entries.map { entry in
            let copy = MealPlanEntry(weekKey: entry.weekKey, weekStart: entry.weekStart, name: entry.name,
                                     dishKey: entry.dishKey, weekday: entry.weekday, order: entry.order,
                                     createdAt: entry.createdAt)
            copy.id = entry.id
            copy.isDone = entry.isDone
            copy.strokeSeed = entry.strokeSeed
            return copy
        })
    }
}

// MARK: 맨 위 층 (탭 바까지 덮어요)

private struct MealPeelKey: PreferenceKey {
    static var defaultValue: MealPeelItem? { nil }
    static func reduce(value: inout MealPeelItem?, nextValue: () -> MealPeelItem?) { value = value ?? nextValue() }
}

/// 떼는 중인 상태 상자 (같은 상자면 같은 값).
private struct MealPeelItem: Equatable, @unchecked Sendable {
    let model: MealPeelModel
    static func == (a: Self, b: Self) -> Bool { a.model === b.model }
}

extension View {
    /// 떼는 중이면 앱 틀의 맨 위 층에 올려요.
    func mealPeel(_ model: MealPeelModel) -> some View {
        preference(key: MealPeelKey.self, value: model.isActive ? MealPeelItem(model: model) : nil)
    }

    /// 안쪽 화면이 떼는 종이를 이 뷰 맨 위(탭 바 · 토스트 위)에 그려요. 앱 틀에서 한 번만 써요.
    func mealPeelLayer() -> some View {
        // SwiftUI가 그리기 전용 스레드에서 부르기도 해요 — 뷰만 만들어요 (`hostedToastLayer`와 같아요).
        overlayPreferenceValue(MealPeelKey.self) { @Sendable item in
            if let item { MealPeelLayer(model: item.model) }
        }
    }
}

/// 어두운 바탕 → 떼는 종이 → 버튼 3개.
private nonisolated struct MealPeelLayer: View {
    let model: MealPeelModel

    @MainActor var body: some View {
        GeometryReader { proxy in
            let screen = proxy.frame(in: .global)
            let paper = model.frame.offsetBy(dx: -screen.minX, dy: -screen.minY)
            ZStack(alignment: .topLeading) {
                DSColor.Background.dim
                    .opacity(model.dim)
                if let day = model.day, paper.width > 0 {
                    MealPeelPaper(day: day, tip: model.tip)
                        .frame(width: paper.width, height: paper.height)
                        .offset(x: paper.minX, y: paper.minY)
                        .opacity(model.paperOpacity)
                        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
                        .mask { Rectangle().padding(.top, max(model.clipTop - screen.minY, 0)) }
                    MealPeelButtons(choice: model.choice, toggle: model.toggle,
                                    hasShadow: MealPeelButtons.overlaps(paper: paper, screenHeight: screen.height))
                        .frame(width: paper.width)
                        .offset(x: paper.minX, y: MealPeelButtons.top(paperBottom: paper.maxY, screenHeight: screen.height))
                        .opacity(model.dim)
                }
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        // 떼는 동안 두 번째 손가락이 아래 화면을 누르지 못하게 다 받아요 (끌던 손가락은 이미 모서리가 잡고 있어요).
        .contentShape(Rectangle())
        .sensoryFeedback(trigger: model.choice) { _, new in new == nil ? nil : .selection }
        .accessibilityHidden(true)
    }
}

private struct MealPeelPaper: View {
    let day: MealPlannerDay
    let tip: CGPoint

    var body: some View {
        let style = MealDayStyle.weekday(day.weekday)
        MealDayPaper(day: day, showsFold: false) { entry in
            MealRow(entry.name, strikeSeed: entry.isDone ? (entry.strokeSeed ?? 0) : nil,
                    linePitch: MealPlannerView.Layout.lineSpacing, ink: style.ink)
        }
        .clipShape(MealPeelPaperShape(tip: tip))
        .overlay { MealPeelFlapShape(tip: tip).fill(style.fold) }
    }
}

/// `삭제` · `완료`(모두 완료한 날은 `되돌리기`) · `요일 미정` (Figma `Button/Text` Medium · Full):
/// 꺼짐 = 흰 알약, 켜짐 = Tinted · Filled · Info + 아래 테 4. 보여 주기만 해요 — 손을 떼면 켜진 쪽이 실행돼요.
struct MealPeelButtons: View {
    let choice: MealPeelChoice?
    let toggle: MealDoneToggle
    /// 버튼 줄이 종이에 겹쳤을 때만 (시안처럼 종이 아래에 있으면 그림자 없음, 사용자 결정 2026-12-28).
    var hasShadow = false

    /// 글자가 커서 자리가 모자라도 버튼 사이는 이만큼 (그땐 종이 양옆으로 똑같이 넘쳐요).
    static let minGap: CGFloat = DSSpacing.s2

    /// 종이 아래 끝에서 10 (시안). 화면 아래로 나가면 화면 아래 끝에서 24 위로 올려요 (임시 — 종이 위에 겹쳐요).
    static func top(paperBottom: CGFloat, screenHeight: CGFloat) -> CGFloat {
        min(paperBottom + 10, screenHeight - DSSpacing.s6 - height)
    }

    /// 버튼 줄의 높이 (켜진 버튼의 아래 테까지).
    private static let height = DSSize.s10 + DSSpacing.s1

    /// 버튼 줄이 종이에 겹치는지 — 세 버튼이 늘 같게 줄 전체로 봐요. 접어도 종이 왼쪽은 아래 끝까지 남고 접힌 조각은 종이 안에
    /// 있어서, 접힌 모양과 상관없이 종이 자리만 봐요 (끄는 동안 그림자가 깜빡이지 않아요).
    static func overlaps(paper: CGRect, screenHeight: CGFloat) -> Bool {
        let top = top(paperBottom: paper.maxY, screenHeight: screenHeight)
        return top < paper.maxY && top + height > paper.minY
    }

    var body: some View {
        // 시안: 양 끝은 종이 끝에, 가운데는 두 버튼에서 같은 거리 (꺼짐 145 · 켜짐 147).
        HStack(spacing: 0) {
            pill(.delete)
            Spacer(minLength: Self.minGap)
            pill(.done(toggle))
            Spacer(minLength: Self.minGap)
            pill(.unset)
        }
        .allowsHitTesting(false)
    }

    private func title(_ kind: MealPeelChoice) -> String {
        switch kind {
        case .delete: "삭제"
        case .done(let toggle): toggle.title
        case .unset: "요일 미정"
        }
    }

    private func icon(_ kind: MealPeelChoice) -> DSIcon {
        switch kind {
        case .delete: .trash
        case .done(let toggle): toggle.icon
        case .unset: .memo
        }
    }

    private func style(_ kind: MealPeelChoice) -> TextButtonStyle.Kind {
        switch kind {
        case .delete: .tinted
        case .done: .filled
        case .unset: .info
        }
    }

    private func pill(_ kind: MealPeelChoice) -> some View {
        let isOn = choice == kind
        return Button {} label: {
            HStack(spacing: DSSpacing.s1) {
                // 시안: 휴지통은 늘 20, 연필 · 쪽지는 꺼짐 24 · 켜짐 20.
                icon(kind).view(side: kind == .delete || isOn ? DSSize.s5 : DSSize.s6)
                Text(title(kind))
            }
            .fixedSize()
        }
        .buttonStyle(TextButtonStyle(isOn ? style(kind) : .plain, size: .medium, radius: .full))
        .background {
            if !isOn {
                Capsule().fill(DSColor.Background.default)
            } else if kind == .unset {
                // DS Info에는 아래 테가 없어서 여기서 그려요 (시안 `primitive/cyan/500`).
                Capsule().fill(DSColor.Primitive.cyan500).offset(y: DSSpacing.s1)
            }
        }
        .modifier(MealPeelButtonShadow(isOn: hasShadow))
    }
}

/// 버튼(아래 테까지) 모양 하나에 그림자 하나 — 안쪽 층마다 겹쳐 생기지 않게 먼저 한 장으로 합쳐요.
private struct MealPeelButtonShadow: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.compositingGroup().dsShadow(DSShadow.float)
        } else {
            content
        }
    }
}

// MARK: 접힌 모서리 잡기

/// 접힌 모서리 위의 투명한 손잡이. SwiftUI 끌기는 스크롤에 자주 빼앗겨서 UIKit 끌기를 써요:
/// 여기서 시작한 끌기는 스크롤보다 먼저고, 위로 미는 건 스크롤에 넘겨요. 한 손가락만 받아요.
struct MealPeelHandle: UIViewRepresentable {
    enum Event: Equatable {
        case began, moved(CGSize), ended, cancelled
    }

    /// 누르는 곳: 접힌 모서리 32를 덮는 44 + 종이 밖 오른쪽 8.
    static let size = CGSize(width: DSSize.s11 + DSSpacing.s2, height: DSSize.s11)

    var isEnabled = true
    let onEvent: (Event) -> Void

    func makeUIView(context: Context) -> HandleView { HandleView() }

    func updateUIView(_ view: HandleView, context: Context) {
        view.onEvent = onEvent
        // 이미 떼는 중인 끌기는 끊지 않아요 (끊는 건 `cancel`).
        view.isUserInteractionEnabled = isEnabled || view.isDragging
    }

    final class HandleView: UIView, UIGestureRecognizerDelegate, LongPressExcluded {
        var onEvent: (Event) -> Void = { _ in }
        private(set) var isDragging = false
        private lazy var pan = UIPanGestureRecognizer(target: self, action: #selector(panned))

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isAccessibilityElement = false
            pan.maximumNumberOfTouches = 1
            pan.delegate = self
            addGestureRecognizer(pan)
        }

        required init?(coder: NSCoder) { nil }

        @objc private func panned() {
            let move = pan.translation(in: window)
            switch pan.state {
            case .began:
                isDragging = true
                onEvent(.began)
                onEvent(.moved(CGSize(width: move.x, height: move.y)))
            case .changed:
                onEvent(.moved(CGSize(width: move.x, height: move.y)))
            case .ended:
                isDragging = false
                onEvent(.ended)
            case .cancelled, .failed:
                isDragging = false
                onEvent(.cancelled)
            default: break
            }
        }

        override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard recognizer === pan else { return super.gestureRecognizerShouldBegin(recognizer) }
            return Self.starts(velocity: pan.velocity(in: self))
        }

        /// 위로 미는 끌기는 떼기가 아니라 스크롤이에요 (순수 계산).
        static func starts(velocity: CGPoint) -> Bool { !(velocity.y < 0 && abs(velocity.y) > abs(velocity.x)) }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            recognizer === pan && other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}
