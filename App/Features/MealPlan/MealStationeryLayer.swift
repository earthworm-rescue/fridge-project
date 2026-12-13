import SwiftUI
import DesignSystem

/// 공책 위 연필 · 지우개 (명세 3-6, 2단계). 화면 아래 끝 기준 오른쪽에 떠 있고 목록과 같이 스크롤되지 않아요.
///
/// - 연필을 끌면 연필 끝이 지나간 자리에 낙서 선(`HandDrawnStroke` Doodle)이 그려져요 (Figma `657:25540`).
///   선은 연필 끝이 요리 줄 글자 위를 왼쪽 → 오른쪽으로 거의 가로로 긋기 시작한 점부터예요 — 쉼 자리에서 줄까지 끌어가는 길
///   (오른쪽 → 왼쪽 · 비스듬히 · 가파르게)은 그리지 않아요 (`pencilStart`, 사용자 결정 2026-12-11 실기기 c43b0b6).
///   한 번 나타난 선은 손을 뗄 때까지 연필 끝을 따라가요(지그재그의 되돌아가는 길도 보여요 — 판정엔 안 세요).
///   손을 떼면 `onPencilEnd`가 그은 줄이 있는지 알려 줘요 — 있으면 낙서는 바로 사라지고(줄에 긋기 선이 생겨요),
///   없으면 낙서가 스르르 사라져요 (`736:37985`). 연필은 제자리로 돌아가요 (사용자 결정 10-10).
/// - 지우개를 끌면 닿는 점을 `onEraserMove`로 계속 알려요 (문지르기 판정은 화면이). 손을 떼면 제자리로.
/// - 제자리로 돌아가는 동안(약 0.4초)에도 보이는 자리에서 다시 잡을 수 있어요 — 돌아가는 움직임을 SwiftUI 애니메이션 대신
///   프레임마다 `offset`을 바꿔 그려서, 누르는 자리가 보이는 자리와 같아요. 그래서 그 터치가 뒤 공책 누르기(새 줄 · 키보드)로
///   빠지지 않아요 (QA 2026-12-11: 돌아가는 연필을 다시 잡으면 빈 공책 누르기가 됐어요 — 애니메이션은 끝 자리에서 눌림을 받아요).
/// - 연필 · 지우개만 끌 수 있어요. 줄 위 손가락 밀기는 아무 일도 안 해요 (사용자 결정 10-10).
/// - 누르는 곳은 그려진 몸통뿐이라, 쉬고 있을 때 옆 빈 곳 · 가져오기 카드 터치를 가로채지 않아요.
/// - 꾸밈이라 VoiceOver에서 숨겨요 — 줄마다 사용자 지정 동작으로 대신해요 (명세 6장).
struct MealStationeryLayer<Card: View>: View {
    /// 화면 아래 끝에서 연필 · 지우개 틀 아래 끝까지.
    let pencilBottom: CGFloat
    let eraserBottom: CGFloat
    /// 연필 위의 두 번째 도구 — 식단표 지우개(기본) · 장보기 수정테이프. 둘 다 닿는 점을 `onEraserMove`로 알려요.
    var secondTool: StationeryTool.Kind = .eraser
    /// 연필 · 지우개를 끌기 시작했어요.
    var onToolStart: () -> Void = {}
    /// 이번 끌기에서 연필 끝이 지나간 길(`.global`)을 받아, 선을 시작했으면 그릴 점들(시작 점 ~ 지금)을 돌려줘요.
    /// nil이면 아직 그리지 않아요. 한 번 시작하면 손을 뗄 때까지 계속 그려요.
    var pencilStart: (_ path: [CGPoint]) -> [CGPoint]? = { $0 }
    /// 손을 뗀 연필 길 (이번 끌기에서 연필 끝이 지나간 점 전부, `.global` — 판정은 오른쪽 구간만 세요). 그은 줄이 하나라도 있으면 `true`.
    var onPencilEnd: ([CGPoint]) -> Bool
    /// 지우개가 닿는 점 (`.global`).
    var onEraserMove: (CGPoint) -> Void
    var onEraserEnd: () -> Void
    /// 연필 · 지우개를 들고 있는지 바뀌었어요 (잡음 `true` · 놓음 · 끌기가 끊김 `false`). 줄 밀기를 막는 데 써요.
    var onToolHeldChange: (Bool) -> Void = { _ in }
    /// 가져오기 카드 자리 (연필보다 위, 끄는 도구보다는 아래).
    @ViewBuilder var card: () -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pencilOffset: CGSize = .zero
    @State private var eraserOffset: CGSize = .zero
    /// 지금 틀 자리 (`.global`). `offset`도 들어가요 (끄는 동안 바뀌어요).
    @State private var pencilRest: CGRect = .zero
    @State private var eraserRest: CGRect = .zero
    /// 끌기를 시작한 순간의 틀 자리 · 옮김 — 끄는 동안의 점은 이 값 + 손가락 이동으로 계산해요.
    @State private var dragStart: (frame: CGRect, offset: CGSize)?
    /// 이 층의 왼쪽 위 (`.global`) — 낙서 점을 이 층 좌표로 바꿀 때 써요.
    @State private var origin: CGPoint = .zero
    @State private var doodle: [CGPoint] = []
    @State private var doodleFading = false
    @State private var dragging: StationeryTool.Kind?
    /// 손가락이 연필 · 지우개를 끌고 있는지 — 끌기가 끊겨도(`onEnded` 없이) 저절로 `false`로 돌아와요.
    @GestureState private var toolHeld = false
    /// 이번 연필 끌기에서 선을 그리기 시작했는지.
    @State private var pencilDrawing = false
    /// 이번 끌기에서 연필 끝이 지나간 길 전부 (선 시작 · 판정용).
    @State private var pencilPath: [CGPoint] = []
    /// 제자리로 돌아가는 움직임 (다시 잡으면 멈추고 그 자리부터 끌어요).
    @State private var returning: [StationeryTool.Kind: Task<Void, Never>] = [:]

    /// 낙서가 사라지는 시간 (임시).
    static var doodleFade: Duration { .milliseconds(350) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            HandDrawnStroke(.doodle(points: doodle.map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }))
                .opacity(doodleFading ? 0 : 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
            tool(.pencil, offset: $pencilOffset, rest: $pencilRest)
                .padding(.trailing, DSSpacing.s6)
                .padding(.bottom, pencilBottom)
                .zIndex(dragging == .pencil ? 3 : 0)
            tool(secondTool, offset: $eraserOffset, rest: $eraserRest)
                .padding(.trailing, DSSpacing.s6)
                .padding(.bottom, eraserBottom)
                .zIndex(dragging == secondTool ? 3 : 1)
            card()
                .zIndex(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
        .onChange(of: toolHeld) { _, held in onToolHeldChange(held) }
    }

    private func tool(_ kind: StationeryTool.Kind, offset: Binding<CGSize>, rest: Binding<CGRect>) -> some View {
        StationeryTool(kind)
            .contentShape(StationeryTool.hitShape(kind))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rest.wrappedValue = $0 }
            .offset(offset.wrappedValue)
            .gesture(
                DragGesture(minimumDistance: DSSpacing.s0_5, coordinateSpace: .global)
                    .updating($toolHeld) { _, held, _ in held = true }
                    .onChanged { value in
                        if dragging == nil {
                            // 돌아가는 중이면 멈춰요 — 지금 보이는 자리(offset)부터 끌어요.
                            returning[kind]?.cancel()
                            returning[kind] = nil
                            dragging = kind
                            dragStart = (rest.wrappedValue, offset.wrappedValue)
                            onToolStart()
                        }
                        guard dragging == kind, let start = dragStart else { return }
                        offset.wrappedValue = CGSize(width: start.offset.width + value.translation.width,
                                                     height: start.offset.height + value.translation.height)
                        let point = contactPoint(kind, rest: start.frame,
                                                 translation: CGSize(width: start.offset.width + value.translation.width,
                                                                     height: start.offset.height + value.translation.height))
                        switch kind {
                        case .pencil: movePencil(to: point)
                        case .eraser, .correctionTape: onEraserMove(point)
                        }
                    }
                    .onEnded { _ in
                        guard dragging == kind else { return }
                        switch kind {
                        case .pencil: endPencil()
                        case .eraser, .correctionTape: onEraserEnd()
                        }
                        dragging = nil
                        dragStart = nil
                        returnHome(kind, offset: offset)
                    }
            )
    }

    /// 제자리로 돌아가는 움직임 (옛 `.spring(response: 0.4, dampingFraction: 0.85)`와 같은 곡선).
    static var returnResponse: Double { 0.4 }
    static var returnDamping: Double { 0.85 }
    /// 이 시간이 지나면 제자리에 딱 놓아요 (곡선은 이때 거의 0).
    static var returnDuration: Double { 0.6 }

    /// 처음 옮김 중 `t`초 뒤에 남은 비율 (1 → 0, 감쇠 스프링 · 처음 속도 0).
    static func returnRemaining(at t: Double) -> Double {
        let omega = 2 * Double.pi / returnResponse
        let zeta = returnDamping
        let damped = omega * (1 - zeta * zeta).squareRoot()
        return exp(-zeta * omega * t) * (cos(damped * t) + zeta * omega / damped * sin(damped * t))
    }

    /// 손을 뗀 도구를 제자리로 (손 움직임 줄이기면 튕기지 않고 바로). 프레임마다 `offset`을 바꿔서 누르는 자리가 보이는 자리를 따라가요.
    private func returnHome(_ kind: StationeryTool.Kind, offset: Binding<CGSize>) {
        returning[kind]?.cancel()
        returning[kind] = nil
        let from = offset.wrappedValue
        guard !reduceMotion, from != .zero else {
            offset.wrappedValue = .zero
            return
        }
        returning[kind] = Task { @MainActor in
            let clock = ContinuousClock()
            let start = clock.now
            while !Task.isCancelled {
                let elapsed = clock.now - start
                let t = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
                guard t < Self.returnDuration else {
                    offset.wrappedValue = .zero
                    returning[kind] = nil
                    return
                }
                let k = Self.returnRemaining(at: t)
                offset.wrappedValue = CGSize(width: from.width * k, height: from.height * k)
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    /// 연필 끝 / 지우개 닿는 점 (`.global`).
    private func contactPoint(_ kind: StationeryTool.Kind, rest: CGRect, translation: CGSize) -> CGPoint {
        let local = StationeryTool.contact(kind)
        return CGPoint(x: rest.minX + local.x + translation.width, y: rest.minY + local.y + translation.height)
    }

    /// 왼쪽 → 오른쪽 긋기가 시작되기 전엔 선을 그리지 않고 기다려요. 시작되면 그 긋기가 시작된 점부터 그려요.
    private func movePencil(to point: CGPoint) {
        pencilPath.append(point)
        if !pencilDrawing {
            guard let start = pencilStart(pencilPath) else { return }
            pencilDrawing = true
            start.forEach(addDoodlePoint)
            return
        }
        addDoodlePoint(point)
    }

    private func addDoodlePoint(_ point: CGPoint) {
        if doodleFading {
            // 앞 낙서가 사라지는 중에 다시 그리면 앞 낙서는 바로 지워요.
            doodle = []
            doodleFading = false
        }
        if let last = doodle.last, hypot(point.x - last.x, point.y - last.y) < 1 { return }
        doodle.append(point)
    }

    private func endPencil() {
        pencilDrawing = false
        let path = pencilPath
        pencilPath = []
        let struck = onPencilEnd(path)
        if struck || reduceMotion {
            doodle = []
            return
        }
        withAnimation(.easeOut(duration: 0.35)) { doodleFading = true }
        Task { @MainActor in
            try? await Task.sleep(for: Self.doodleFade)
            guard doodleFading else { return }
            doodle = []
            doodleFading = false
        }
    }
}
