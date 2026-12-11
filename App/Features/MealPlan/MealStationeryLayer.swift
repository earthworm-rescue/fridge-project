import SwiftUI
import DesignSystem

/// 공책 위 연필 · 지우개 (명세 3-6, 2단계). 화면 아래 끝 기준 오른쪽에 떠 있고 목록과 같이 스크롤되지 않아요.
///
/// - 연필을 끌면 연필 끝이 지나간 자리에 낙서 선(`HandDrawnStroke` Doodle)이 그려져요 (Figma `657:25540`).
///   선은 연필 끝이 요리 줄 글자 위를 거의 가로로 지나가기 시작한 점부터예요 — 쉼 자리에서 줄까지 끌어가는 길, 가는 길에 비스듬히
///   가로지른 다른 줄은 그리지 않아요 (`pencilStart`, 사용자 결정 2026-12-11 · B1 "가로로 그은 줄만").
///   손을 떼면 `onPencilEnd`가 그은 줄이 있는지 알려 줘요 — 있으면 낙서는 바로 사라지고(줄에 긋기 선이 생겨요),
///   없으면 낙서가 스르르 사라져요 (`736:37985`). 연필은 제자리로 돌아가요 (사용자 결정 10-10).
/// - 지우개를 끌면 닿는 점을 `onEraserMove`로 계속 알려요 (문지르기 판정은 화면이). 손을 떼면 제자리로.
/// - 연필 · 지우개만 끌 수 있어요. 줄 위 손가락 밀기는 아무 일도 안 해요 (사용자 결정 10-10).
/// - 누르는 곳은 그려진 몸통뿐이라, 쉬고 있을 때 옆 빈 곳 · 가져오기 카드 터치를 가로채지 않아요.
/// - 꾸밈이라 VoiceOver에서 숨겨요 — 줄마다 사용자 지정 동작으로 대신해요 (명세 6장).
struct MealStationeryLayer<Card: View>: View {
    /// 화면 아래 끝에서 연필 · 지우개 틀 아래 끝까지.
    let pencilBottom: CGFloat
    let eraserBottom: CGFloat
    /// 연필 · 지우개를 끌기 시작했어요.
    var onToolStart: () -> Void = {}
    /// 이번 끌기에서 연필 끝이 지나간 길(`.global`)을 받아, 선을 시작했으면 그릴 점들(시작 점 ~ 지금)을 돌려줘요.
    /// nil이면 아직 그리지 않아요. 한 번 시작하면 손을 뗄 때까지 계속 그려요.
    var pencilStart: (_ path: [CGPoint]) -> [CGPoint]? = { $0 }
    /// 손을 뗀 연필 선 (연필 끝 점들, `.global` — 줄에 닿은 뒤부터). 그은 줄이 하나라도 있으면 `true`.
    var onPencilEnd: ([CGPoint]) -> Bool
    /// 지우개가 닿는 점 (`.global`).
    var onEraserMove: (CGPoint) -> Void
    var onEraserEnd: () -> Void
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
    /// 이번 연필 끌기에서 선을 그리기 시작했는지 · 연필 끝의 앞 점 (줄에 닿기 전까지 판정용).
    @State private var pencilDrawing = false
    /// 선을 시작하기 전까지 연필 끝이 지나간 길.
    @State private var pencilPath: [CGPoint] = []
    /// 이번 끌기 선 점들 (판정용).
    @State private var pencilStroke: [CGPoint] = []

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
            tool(.eraser, offset: $eraserOffset, rest: $eraserRest)
                .padding(.trailing, DSSpacing.s6)
                .padding(.bottom, eraserBottom)
                .zIndex(dragging == .eraser ? 3 : 1)
            card()
                .zIndex(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }

    private func tool(_ kind: StationeryTool.Kind, offset: Binding<CGSize>, rest: Binding<CGRect>) -> some View {
        StationeryTool(kind)
            .contentShape(StationeryTool.hitShape(kind))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rest.wrappedValue = $0 }
            .offset(offset.wrappedValue)
            .gesture(
                DragGesture(minimumDistance: DSSpacing.s0_5, coordinateSpace: .global)
                    .onChanged { value in
                        if dragging == nil {
                            dragging = kind
                            dragStart = (rest.wrappedValue, offset.wrappedValue)
                            onToolStart()
                        }
                        guard dragging == kind, let start = dragStart else { return }
                        offset.wrappedValue = CGSize(width: start.offset.width + value.translation.width,
                                                     height: start.offset.height + value.translation.height)
                        let point = contactPoint(kind, rest: start.frame, translation: value.translation)
                        switch kind {
                        case .pencil: movePencil(to: point)
                        case .eraser: onEraserMove(point)
                        }
                    }
                    .onEnded { _ in
                        guard dragging == kind else { return }
                        switch kind {
                        case .pencil: endPencil()
                        case .eraser: onEraserEnd()
                        }
                        dragging = nil
                        dragStart = nil
                        // 제자리로 (손 움직임 줄이기면 튕기지 않고 바로).
                        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
                            offset.wrappedValue = .zero
                        }
                    }
            )
    }

    /// 연필 끝 / 지우개 닿는 점 (`.global`).
    private func contactPoint(_ kind: StationeryTool.Kind, rest: CGRect, translation: CGSize) -> CGPoint {
        let local = kind == .pencil ? StationeryTool.pencilTip : StationeryTool.eraserContact
        return CGPoint(x: rest.minX + local.x + translation.width, y: rest.minY + local.y + translation.height)
    }

    /// 줄에 닿기 전엔 선을 그리지 않고 닿는 순간을 기다려요. 닿으면 그 점부터 그려요.
    private func movePencil(to point: CGPoint) {
        if !pencilDrawing {
            pencilPath.append(point)
            guard let start = pencilStart(pencilPath) else { return }
            pencilDrawing = true
            pencilPath = []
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
        pencilStroke.append(point)
    }

    private func endPencil() {
        pencilDrawing = false
        pencilPath = []
        let stroke = pencilStroke
        pencilStroke = []
        let struck = onPencilEnd(stroke)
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
