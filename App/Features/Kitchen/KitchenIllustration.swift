import SwiftUI
import DesignSystem

/// 부엌 그림 조각 하나 (`docs/assets-kitchen.md` 2장 표). 좌표는 그림 왼쪽 위 기준 pt, 크기는 PDF 그대로.
struct KitchenPiece: Identifiable, Equatable {
    let asset: String
    let frame: CGRect
    /// 이 영역을 누르는 동안 이 조각이 어두워져요.
    let pressArea: KitchenArea?
    /// 밤 장면에서 대신 그리는 조각 (기능 명세 10-4, `docs/assets-kitchen.md` 8장). `nil`이면 밤에도 같아요.
    var night: NightPiece?

    var id: String { asset }

    struct NightPiece: Equatable {
        let asset: String
        let frame: CGRect
    }
}

/// 부엌 그림의 한 겹: PDF 조각 또는 Lottie 움직임.
enum KitchenLayer: Identifiable {
    case piece(KitchenPiece)
    case motion(KitchenMotion)
    /// 냉장고 오른쪽 위 문 흔들림 (`KitchenDoorWobble`). Lottie 안 같은 문은 숨겨져 있어요.
    case fridgeDoor
    /// 냉동 서랍 (`KitchenDrawerSlide`). Lottie 안 같은 서랍은 숨겨져 있어요.
    case freezerDrawer
    /// 밤에만: 흔들리는 불빛 + 바닥 불빛 (`KitchenNightLight`).
    case nightLight

    var id: String {
        switch self {
        case .piece(let piece): piece.id
        case .motion(let motion): motion.rawValue
        case .fridgeDoor: KitchenDoorWobble.doorAsset
        case .freezerDrawer: KitchenDrawerSlide.drawerAsset
        case .nightLight: "kitchen_night_light"
        }
    }

    /// 그리는 순서 (아래 → 위). Figma `Illust_v2` 자식 순서 그대로
    /// (Wallpaper, Cabinet, Motion_fridge, Cabinet, [Sink · 주전자 · 팬 · 냄비], Motion_basket, Motion_toaster, [Bread, Oven], Group 521, Motion_pepper, Motion_pendant).
    /// 냉장고 몸통 · 왼쪽 문 · 서랍 PDF는 `Motion_fridge`가 대신 그려요. 오른쪽 문은 바로 위에 흔들며 그려요 (결정 2026-12-06).
    static let drawingOrder: [KitchenLayer] = [
        .piece(.init(asset: "kitchen_background", frame: CGRect(x: 0, y: 0, width: 1150, height: 650), pressArea: nil,
                     night: .init(asset: "kitchen_night_background", frame: CGRect(x: 0, y: 0, width: 1150, height: 650)))),
        .piece(.init(asset: "kitchen_cabinet_lower", frame: CGRect(x: 255.53, y: 393.36, width: 382.03, height: 246.05), pressArea: .pantryLower,
                     night: .init(asset: "kitchen_night_cabinet_lower", frame: CGRect(x: 255.53, y: 393.36, width: 382.03, height: 246.05)))),
        .motion(.fridge),
        .fridgeDoor,
        // 서랍은 앞으로 나오니 위 문 둘보다 위에 그려요 (문과 서랍은 번갈아 움직여 겹칠 때가 거의 없어요).
        .freezerDrawer,
        // 밤 위 찬장은 낮 그림보다 사방 4pt 작게 내보내져요 (그림자 · 테두리 차이, 자리는 같음).
        .piece(.init(asset: "kitchen_cabinet_upper", frame: CGRect(x: 887.37, y: 34.08, width: 264.13, height: 240.33), pressArea: .pantryUpper,
                     night: .init(asset: "kitchen_night_cabinet_upper", frame: CGRect(x: 891.37, y: 38.08, width: 256.13, height: 232.33)))),
        // 앞 배경에는 토스터 · 전등이 없어요 (2026-12-06 다시 내보냄, Lottie가 그려요).
        .piece(.init(asset: "kitchen_background_front", frame: CGRect(x: 0, y: 0, width: 1150, height: 650), pressArea: nil,
                     night: .init(asset: "kitchen_night_background_front", frame: CGRect(x: 0, y: 0, width: 1150, height: 650)))),
        // 장바구니 (2026-12-07): Lottie `Motion_basket`. 파일이 없거나 손 움직임 줄이기면 멈춘 그림 `kitchen_basket` (`stillFallback`).
        .motion(.basket),
        .motion(.toaster),
        // 식빵 · 오븐은 앞 배경 안이라 토스터 아래에 그려져요. 서로 겹치지 않아서 보이는 모습은 같아요.
        // 양념 선반 새 그림 `1322:92940` (Group 521 `1334:19585`, 2026-12-07). 후추통은 빼고 Lottie가 그려요.
        .piece(.init(asset: "kitchen_seasoning_shelf", frame: CGRect(x: 259, y: 188, width: 375.37, height: 83.39), pressArea: .seasoning,
                     night: .init(asset: "kitchen_night_seasoning_shelf", frame: CGRect(x: 259, y: 188, width: 375.37, height: 83.39)))),
        .motion(.pepper),
        // 밤 그림 `Illust_v2_dark`에서 불빛(`Group 329`)은 전등 바로 아래 겹이에요.
        .nightLight,
        .motion(.pendant),
    ]

    static var pieces: [KitchenPiece] {
        drawingOrder.compactMap { if case .piece(let piece) = $0 { piece } else { nil } }
    }

    /// 실제로 그리는 그림 조각 + Lottie 이름 (아래 → 위, 낮). Lottie 자리는 `presentation`에 따라 Lottie / 멈춘 그림 / 없음.
    static func drawnIDs(reduceMotion: Bool, isBundled: (KitchenMotion) -> Bool) -> [String] {
        drawingOrder.compactMap { layer in
            if case .nightLight = layer { return nil }
            guard case .motion(let motion) = layer else { return layer.id }
            switch motion.presentation(isBundled: isBundled(motion), reduceMotion: reduceMotion) {
            case .lottie: return motion.rawValue
            case .still(let piece): return piece.asset
            case .hidden: return nil
            }
        }
    }
}

/// 부엌 그림 (1150×650, 1pt = 1pt) + 누르는 영역 버튼. 옆 스크롤은 바깥에서 해요.
struct KitchenIllustration: View {
    var showHitAreas = false
    /// 첫 방문 안내 (이름표 · 화살표 · 반짝임 · 말풍선). `nil`이면 안 그려요.
    var firstVisit: FirstVisitOverlayState?
    /// 화면 너비 (말풍선 꼬리 자리를 고를 때).
    var screenWidth: CGFloat = 0
    /// 조명을 꺼 밤 장면인지 (기능 명세 10-4).
    var isNight = false
    /// 누른 영역과 누른 자리 (자리를 못 잡았으면 `nil`).
    let onSelect: (KitchenArea, KitchenTap?) -> Void

    @State private var pressedArea: KitchenArea?
    /// 마지막으로 누른 자리 (그림 좌표). 버튼은 자리를 알려 주지 않아서 따로 잡아요.
    @State private var lastTapPoint: CGPoint?
    /// 그림 왼쪽 끝의 화면 x (옆으로 밀린 만큼 음수).
    @State private var sceneMinX: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// 움직임을 처음부터 시작한 순간. Lottie와 SwiftUI 문 흔들림이 같이 써요.
    @State private var motionEpoch = Date()

    /// Debug `-freezeSway <초>`: 전등 · 불빛을 그 순간에 멈춰요 (화면 캡처용). 출시 빌드는 늘 `nil`.
    private var frozenSway: Double? {
        #if DEBUG
        DebugLaunchOptions.value(after: "-freezeSway").flatMap(Double.init)
        #else
        nil
        #endif
    }

    /// 눌린 조각을 어둡게 하는 정도 (기존 `PressDimStyle`처럼 살짝).
    private static let pressedBrightness: Double = -0.12

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(KitchenLayer.drawingOrder) { layer in
                switch layer {
                case .piece(let piece): pieceView(piece)
                case .motion(let motion):
                    // Lottie 파일이 번들에 없으면 건너뛰거나, 멈춘 그림이 있으면 (장바구니) 그걸 그려요.
                    switch motion.presentation(isBundled: motion.isBundled(), reduceMotion: reduceMotion) {
                    case .lottie: motionView(motion)
                    case .still(let piece): pieceView(piece)
                    case .hidden: EmptyView()
                    }
                case .fridgeDoor: fridgeDoorView
                case .freezerDrawer: freezerDrawerView
                case .nightLight:
                    if isNight {
                        KitchenNightLight(epoch: motionEpoch, isPlaying: !reduceMotion, frozenElapsed: frozenSway)
                            .transition(.opacity)
                    }
                }
            }
            if let firstVisit {
                FirstVisitOverlay(state: firstVisit, screenWidth: screenWidth)
            }
            // 누르는 영역: 우선순위가 낮은 것부터 깔아서 장바구니가 맨 위에 와요.
            ForEach(KitchenHitMap.priority.reversed(), id: \.self) { area in
                Button {
                    // 누른 자리(아래 SpatialTapGesture)가 먼저 들어오도록 한 박자 뒤에 알려요.
                    DispatchQueue.main.async { onSelect(area, tap(in: area)) }
                } label: {
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: area.rect.width, height: area.rect.height)
                        .contentShape(Rectangle())
                        .overlay {
                            if showHitAreas { hitAreaOutline(area) }
                        }
                }
                .buttonStyle(KitchenAreaButtonStyle { pressed in
                    if pressed { pressedArea = area } else if pressedArea == area { pressedArea = nil }
                })
                .offset(x: area.rect.minX, y: area.rect.minY)
            }
        }
        .frame(width: KitchenHitMap.illustrationSize.width, height: KitchenHitMap.illustrationSize.height,
               alignment: .topLeading)
        // 낮 ↔ 밤: 그림 조각 · 불빛이 겹쳐 바뀌어요 (Lottie는 `KitchenMotionUIView`가 같은 시간으로 바꿔요).
        .animation(reduceMotion ? nil : .easeInOut(duration: KitchenMotionUIView.nightFade), value: isNight)
        .simultaneousGesture(SpatialTapGesture().onEnded { lastTapPoint = $0.location })
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { sceneMinX = $0 }
        .onAppear { motionEpoch = Date() }
        // 백그라운드에서 돌아오면 Lottie(멈췄다 이어 재생)와 문 흔들림(시계 기준)이 어긋나지 않게 둘 다 처음부터.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { motionEpoch = Date() }
        }
    }

    /// 버튼을 누른 자리. 잡은 자리가 그 영역 밖이면 (빠르게 두 번 누름 등) 못 잡은 것으로 쳐요.
    private func tap(in area: KitchenArea) -> KitchenTap? {
        guard let point = lastTapPoint, area.rect.contains(point) else { return nil }
        return KitchenTap(point: point, screenX: point.x + sceneMinX)
    }

    @ViewBuilder
    private func pieceView(_ piece: KitchenPiece) -> some View {
        if isNight, let night = piece.night {
            pieceImage(night.asset, frame: night.frame, pressArea: piece.pressArea)
                .transition(.opacity)
        } else {
            pieceImage(piece.asset, frame: piece.frame, pressArea: piece.pressArea)
                .transition(.opacity)
        }
    }

    private func pieceImage(_ asset: String, frame: CGRect, pressArea: KitchenArea?) -> some View {
        Image(asset)
            .resizable()
            .frame(width: frame.width, height: frame.height)
            .brightness(pressArea != nil && pressArea == pressedArea ? Self.pressedBrightness : 0)
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func motionView(_ motion: KitchenMotion) -> some View {
        if motion == .pendant {
            // 전등은 Lottie가 스스로 재생하지 않고, 흔들리는 불빛(`KitchenNightLight`)과 같은 시계로 그려요.
            // 따로 재생하면 부하 · 늦은 시작으로 갓과 불빛 기울기가 어긋나요 (디자인 QA 2026-12-08 2c).
            TimelineView(.animation(paused: reduceMotion)) { context in
                let progress = reduceMotion
                    ? KitchenMotion.reducedMotionProgress
                    : KitchenNightLight.pendantProgress(at: frozenSway ?? context.date.timeIntervalSince(motionEpoch))
                placedMotionView(motion, drivenProgress: progress)
            }
        } else {
            placedMotionView(motion, drivenProgress: nil)
        }
    }

    private func placedMotionView(_ motion: KitchenMotion, drivenProgress: CGFloat?) -> some View {
        KitchenMotionView(motion: motion,
                          isPlaying: !reduceMotion,
                          pressedRegion: pressedArea.flatMap { motion.pressRegions[$0] },
                          epoch: motionEpoch,
                          isNight: isNight,
                          animatesNight: !reduceMotion,
                          drivenProgress: drivenProgress)
            .frame(width: motion.frame.width, height: motion.frame.height)
            .offset(x: (isNight ? motion.nightFrame : motion.frame).minX,
                    y: (isNight ? motion.nightFrame : motion.frame).minY)
            // 밤 ↔ 낮에 전등 자리가 바뀌는 것은 미끄러지지 않고 바로 (불빛은 겹쳐 바뀌어요).
            .animation(nil, value: isNight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// 경첩(오른쪽 끝)을 축으로 Y축 회전. 손 움직임 줄이기가 켜져 있으면 닫힌 채로 있어요.
    private var fridgeDoorView: some View {
        let frame = KitchenDoorWobble.doorFrame
        return TimelineView(.animation(paused: reduceMotion)) { context in
            let angle = reduceMotion ? 0 : KitchenDoorWobble.angle(at: context.date.timeIntervalSince(motionEpoch))
            ZStack {
                Image(KitchenDoorWobble.doorAsset).resizable().opacity(isNight ? 0 : 1)
                Image(KitchenDoorWobble.nightDoorAsset).resizable().opacity(isNight ? 1 : 0)
            }
                .frame(width: frame.width, height: frame.height)
                // 옆 왼쪽 문(Lottie, 검은색 12% 덮기)과 같은 밝기가 되게 곱하기로 어둡게 해요.
                .colorMultiply(pressedArea == .fridge
                               ? Color(white: 1 - KitchenMotionUIView.pressedDimOpacity) : .white)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), anchor: .trailing, perspective: 0.5)
        }
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 아래로 조금 내려오며 작아지고(Figma), 아래 끝을 축으로 위가 앞으로 기울어요. 손 움직임 줄이기면 멈춰 있어요.
    /// 나와 있는 동안은 서랍 둘레에 몸통과 같은 노란 테두리를 붙여 함께 움직여요 (몸통 테두리는 뒤에 그대로 보여요).
    private var freezerDrawerView: some View {
        let frame = KitchenDrawerSlide.drawerFrame
        return TimelineView(.animation(paused: reduceMotion)) { context in
            let p = reduceMotion ? 0 : KitchenDrawerSlide.progress(at: context.date.timeIntervalSince(motionEpoch))
            let outline = KitchenDrawerSlide.outlineWidth(at: p)
            ZStack {
                // 멈춰 있을 땐 그리지 않아요 → 멈춘 모습은 예전과 한 점도 다르지 않아요.
                if outline > 0 { drawerOutline(width: outline, size: frame.size) }
                ZStack {
                    Image(KitchenDrawerSlide.drawerAsset).resizable().opacity(isNight ? 0 : 1)
                    Image(KitchenDrawerSlide.nightDrawerAsset).resizable().opacity(isNight ? 1 : 0)
                }
                .frame(width: frame.width, height: frame.height)
            }
            .colorMultiply(pressedArea == .freezer
                           ? Color(white: 1 - KitchenMotionUIView.pressedDimOpacity) : .white)
            // 음수 = 위 끝이 보는 사람 쪽으로 와요.
            .rotation3DEffect(.degrees(-KitchenDrawerSlide.maxTilt * p), axis: (x: 1, y: 0, z: 0),
                              anchor: .bottom, perspective: KitchenDrawerSlide.perspective)
            .scaleEffect(1 - (1 - KitchenDrawerSlide.minScale) * p)
            .offset(y: KitchenDrawerSlide.maxDrop * p)
        }
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 서랍 그림 모양을 `width`만큼 사방으로 넓힌 몸통 색 판 (= 손그림 모양 그대로의 테두리, 밤엔 밤 몸통 색).
    private func drawerOutline(width: CGFloat, size: CGSize) -> some View {
        ZStack {
            ForEach(0..<KitchenDrawerSlide.outlineSteps, id: \.self) { step in
                let angle = Double(step) / Double(KitchenDrawerSlide.outlineSteps) * 2 * .pi
                Image(KitchenDrawerSlide.drawerAsset)
                    .resizable()
                    .renderingMode(.template)
                    .foregroundStyle(KitchenDrawerSlide.outlineColor(isNight: isNight))
                    .frame(width: size.width, height: size.height)
                    .offset(x: cos(angle) * width, y: sin(angle) * width)
            }
        }
    }

    @ViewBuilder
    private func hitAreaOutline(_ area: KitchenArea) -> some View {
        let color: Color = switch area.destination {
        case .space(.fridge): DSColor.Primitive.blue600
        case .space(.freezer): DSColor.Primitive.cyan700
        case .space(.pantry): DSColor.Primitive.green700
        case .space(.seasoning): DSColor.Primitive.orange600
        case .shopping: DSColor.Primitive.rose600
        case .light: DSColor.Primitive.gray700
        }
        Rectangle()
            .strokeBorder(color, style: StrokeStyle(lineWidth: DSBorderWidth.s2, dash: [DSSpacing.s2, DSSpacing.s1]))
            .background(color.opacity(0.12))
            .overlay(alignment: .topLeading) {
                Text(area.rawValue)
                    .dsFont(DSFont.monoBody)
                    .foregroundStyle(DSColor.Text.inverse)
                    .padding(.horizontal, DSSpacing.s1)
                    .background(color)
            }
    }
}

/// 누르는 동안의 상태를 바깥(그림 조각)에 알려요. 버튼 자체는 투명해요.
/// 버튼이라 스크롤(끌기)하면 눌림이 취소되고 시트도 열리지 않아요.
private struct KitchenAreaButtonStyle: ButtonStyle {
    let onPressChange: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in onPressChange(pressed) }
    }
}

#Preview("Kitchen Illustration") {
    ScrollView(.horizontal) {
        KitchenIllustration(showHitAreas: true) { _, _ in }
    }
    .background(DSColor.Primitive.orange100)
}
