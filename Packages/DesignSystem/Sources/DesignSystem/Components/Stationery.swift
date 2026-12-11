import SwiftUI

/// `Stationery/*` (Figma `1263:18678`) — 식단표 필기 도구 그림.
/// - `.pencil` `1262:18380`: 80×100 틀, 연필 그림(34.4×106.07)을 150° 돌리고 위아래 뒤집어 틀 안에 놓아요(잘림).
/// - `.eraser` `1262:18548`: 80×48 틀, 지우개 그림(60.5×33)을 15° 돌려 가운데에서 (−1.05, −1.23) 옮겨 놓아요.
/// 그림은 `Resources/Icons.xcassets`의 `stationery_pencil` · `stationery_eraser` (Figma SVG → 벡터 PDF).
/// 끌기(긋기 · 지우기)는 화면이 맡아요. 이 뷰는 그림 · 연필 끝 자리 · 누르는 모양만 알려 줘요.
/// 꾸밈이라 VoiceOver에서 숨겨요 (VoiceOver는 줄마다 사용자 지정 동작으로 대신해요).
public struct StationeryTool: View {
    public enum Kind: CaseIterable, Sendable { case pencil, eraser }

    let kind: Kind

    public init(_ kind: Kind) { self.kind = kind }

    public static func size(_ kind: Kind) -> CGSize {
        switch kind {
        case .pencil: CGSize(width: DSSize.s20, height: 100)
        case .eraser: CGSize(width: DSSize.s20, height: DSSize.s12)
        }
    }

    /// 연필 끝(검은 심 꼭짓점)이 80×100 틀 안에서 있는 자리 — 그린 그림(iPhone 17, 3x)에서 잰 값.
    public static let pencilTip = CGPoint(x: 9.3, y: 6.7)

    /// 지우개가 줄에 닿는 자리 — 틀 가운데 (Figma `663:25902`: 지우개 틀 가운데가 지우는 줄 가운데와 같은 높이).
    public static let eraserContact = CGPoint(x: DSSize.s20 / 2, y: DSSize.s12 / 2)

    /// 누르는 모양: 틀 전체가 아니라 그려진 연필 · 지우개 몸통만 (빈 곳 터치는 아래 공책 · 카드로 가요).
    public static func hitShape(_ kind: Kind) -> Path {
        switch kind {
        case .pencil:
            rotatedRect(center: CGPoint(x: 38.4155, y: 48.532), size: CGSize(width: 40, height: 110), degrees: 150)
        case .eraser:
            rotatedRect(center: CGPoint(x: DSSize.s20 / 2 - 1.05, y: DSSize.s12 / 2 - 1.23),
                        size: CGSize(width: 64, height: 38), degrees: 15)
        }
    }

    private static func rotatedRect(center: CGPoint, size: CGSize, degrees: Double) -> Path {
        let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        let transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: degrees * .pi / 180)
        return Path(rect).applying(transform)
    }

    public var body: some View {
        let frame = Self.size(kind)
        ZStack {
            switch kind {
            case .pencil:
                // Figma: 돌린 묶음(82.831×109.064)의 왼쪽 위가 (−3, −6).
                Image("stationery_pencil", bundle: .module)
                    .resizable()
                    .frame(width: 34.402, height: 106.074)
                    .scaleEffect(x: 1, y: -1)
                    .rotationEffect(.degrees(150))
                    .frame(width: 82.831, height: 109.064)
                    .position(x: -3 + 82.831 / 2, y: -6 + 109.064 / 2)
            case .eraser:
                Image("stationery_eraser", bundle: .module)
                    .resizable()
                    .frame(width: 60.5, height: 33)
                    .rotationEffect(.degrees(15))
                    .position(x: frame.width / 2 - 1.05, y: frame.height / 2 - 1.23)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .clipped()
        .accessibilityHidden(true)
    }
}

#Preview("Stationery") {
    VStack(spacing: DSSpacing.s2) {
        StationeryTool(.eraser)
        StationeryTool(.pencil)
    }
    .padding()
}
