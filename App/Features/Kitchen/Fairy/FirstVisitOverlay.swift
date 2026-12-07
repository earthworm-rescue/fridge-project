import SwiftUI
import DesignSystem

/// 부엌 그림 위에서 누른 자리 (그림 좌표 + 화면 x). 반짝임 · 말풍선을 놓을 때 써요.
struct KitchenTap: Equatable, Sendable {
    let point: CGPoint
    /// 누른 곳의 화면 x. 말풍선 꼬리를 왼쪽 · 가운데 · 오른쪽 중 어디에 둘지 정해요.
    let screenX: CGFloat
}

/// 첫 방문 안내가 그림 위에 그리는 것 (기능 명세 10-3, Figma `1346:18630` · `1346:20806` · `1346:22758`).
struct FirstVisitOverlayState: Equatable {
    var showsLabels: Bool
    var showsArrow: Bool
    /// 공간을 눌러 시트를 기다리는 중이면 그 공간과 누른 자리.
    var opening: Opening?

    struct Opening: Equatable {
        let space: SpaceKey
        let tap: KitchenTap
    }
}

/// 이름표 4개 자리 (그림 좌표). Figma D안 프레임에서 냉장고가 0, 앱 그림에서는 −9라 x를 9 빼요.
enum FirstVisitLabel: CaseIterable {
    case fridge, freezer, seasoning, pantry

    static let size = CGSize(width: 74.902, height: 58.033)

    var asset: String {
        switch self {
        case .fridge: "first_visit_label_fridge"
        case .freezer: "first_visit_label_freezer"
        case .seasoning: "first_visit_label_seasoning"
        case .pantry: "first_visit_label_pantry"
        }
    }

    init(space: SpaceKey) {
        switch space {
        case .fridge: self = .fridge
        case .freezer: self = .freezer
        case .seasoning: self = .seasoning
        case .pantry: self = .pantry
        }
    }

    /// 이름표 가운데 (그림이 밀리지 않았다고 보고 화면 x도 같게).
    var centerTap: KitchenTap {
        let point = CGPoint(x: origin.x + Self.size.width / 2, y: origin.y + Self.size.height / 2)
        return KitchenTap(point: point, screenX: point.x)
    }

    var origin: CGPoint {
        switch self {
        case .fridge: CGPoint(x: 83, y: 112)
        case .freezer: CGPoint(x: 19, y: 530)
        case .seasoning: CGPoint(x: 263, y: 262)
        case .pantry: CGPoint(x: 281, y: 432)
        }
    }
}

/// 말풍선 문구 (결정 2026-12-07, 아이콘은 네 공간 모두 사과요정).
extension SpaceKey {
    var firstVisitBubble: String {
        switch self {
        case .fridge: "냉장고를 열게요!"
        case .freezer: "냉동실을 열게요!"
        case .pantry: "바구니를 볼게요!"
        case .seasoning: "양념 선반을 볼게요!"
        }
    }
}

/// 그림 좌표로 그리는 첫 방문 안내 (그림과 함께 옆으로 밀려요). 누르기는 받지 않고, VoiceOver도 읽지 않아요.
struct FirstVisitOverlay: View {
    let state: FirstVisitOverlayState
    /// 화면 너비 (말풍선 꼬리 자리를 고를 때).
    let screenWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrowProgress: CGFloat = 0
    @State private var bubbleSize: CGSize = .zero

    /// 화살표 자리 (Figma D안 (142.507, 146.233) − 9).
    static let arrowOrigin = CGPoint(x: 133.507, y: 146.233)
    /// 이름표가 나타나고 사라지는 시간 · 화살표를 그리는 시간 (임시 — Figma에 움직임 값이 없어요).
    static let labelFade: Double = 0.3
    static let arrowDraw: Double = 0.8
    /// 반짝임 가운데 → 말풍선 꼬리 끝 (Figma: 반짝임 (200.78, 221.81), 말풍선 꼬리 끝 y 250).
    static let bubbleGap: CGFloat = 28
    /// 말풍선 높이 어림 (여백 16 + 글자 28 + 여백 16 + 꼬리 8). 아래로 넘치면 위로 올려요.
    static let bubbleHeight: CGFloat = 68

    var body: some View {
        ZStack(alignment: .topLeading) {
            if state.showsLabels {
                ForEach(FirstVisitLabel.allCases, id: \.self) { label in
                    Image(label.asset)
                        .resizable()
                        .frame(width: FirstVisitLabel.size.width, height: FirstVisitLabel.size.height)
                        .offset(x: label.origin.x, y: label.origin.y)
                }
                .transition(.opacity)
            }
            if state.showsArrow {
                FirstVisitArrow(progress: reduceMotion ? 1 : arrowProgress)
                    .stroke(DSColor.Primitive.brown600,
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .frame(width: FirstVisitArrowShape.size.width, height: FirstVisitArrowShape.size.height)
                    .offset(x: Self.arrowOrigin.x, y: Self.arrowOrigin.y)
                    .onAppear {
                        guard !reduceMotion else { return }
                        arrowProgress = 0
                        withAnimation(.easeInOut(duration: Self.arrowDraw)) { arrowProgress = 1 }
                    }
            }
            if let opening = state.opening {
                sparkleAndBubble(opening)
            }
        }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
        .animation(reduceMotion ? nil : .easeInOut(duration: Self.labelFade), value: state.showsLabels)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func sparkleAndBubble(_ opening: FirstVisitOverlayState.Opening) -> some View {
        let tip = opening.tap.point
        let height = bubbleSize == .zero ? Self.bubbleHeight : bubbleSize.height
        let below = tip.y + Self.bubbleGap + height <= KitchenHitMap.illustrationSize.height
        let position = Self.arrowPosition(screenX: opening.tap.screenX, screenWidth: screenWidth)
        return ZStack(alignment: .topLeading) {
            // 반짝임 좌표는 가운데가 (0, 0)이라 틀 가운데로 옮겨 그리고, 틀을 누른 곳에 놓아요.
            let box = FirstVisitSparkleShape.boxSize
            FirstVisitSparkleShape.path
                .offsetBy(dx: box / 2, dy: box / 2)
                .stroke(DSColor.Primitive.brown600,
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .frame(width: box, height: box)
                .offset(x: tip.x - box / 2, y: tip.y - box / 2)
            Tooltip(opening.space.firstVisitBubble, icon: Image("fairy_icon"),
                    arrowEdge: below ? .top : .bottom, arrowPosition: position)
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { bubbleSize = $0 }
                .offset(x: tip.x - Tooltip.arrowTipX(position: position, bubbleWidth: bubbleSize.width),
                        y: below ? tip.y + Self.bubbleGap : tip.y - Self.bubbleGap - height)
                .opacity(bubbleSize == .zero ? 0 : 1)
        }
    }

    /// 누른 곳이 화면 왼쪽 1/3이면 꼬리 왼쪽, 오른쪽 1/3이면 오른쪽, 아니면 가운데 (말풍선이 화면 밖으로 안 나가게).
    static func arrowPosition(screenX: CGFloat, screenWidth: CGFloat) -> Tooltip.ArrowPosition {
        guard screenWidth > 0 else { return .leading }
        switch screenX / screenWidth {
        case ..<(1.0 / 3): return .leading
        case (2.0 / 3)...: return .trailing
        default: return .center
        }
    }
}

/// 화살표를 순서대로 그려요: 몸통(앞 75%) → 화살촉 두 줄(뒤 25%를 함께).
struct FirstVisitArrow: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    static let bodyShare: CGFloat = 0.75

    func path(in rect: CGRect) -> Path {
        let paths = FirstVisitArrowShape.paths
        guard let body = paths.first else { return Path() }
        var result = body.trimmedPath(from: 0, to: min(1, progress / Self.bodyShare))
        let headProgress = max(0, (progress - Self.bodyShare) / (1 - Self.bodyShare))
        if headProgress > 0 {
            for head in paths.dropFirst() {
                result.addPath(head.trimmedPath(from: 0, to: headProgress))
            }
        }
        return result
    }
}
