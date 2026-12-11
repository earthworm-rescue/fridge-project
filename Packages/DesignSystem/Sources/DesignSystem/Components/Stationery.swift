import SwiftUI

/// `Stationery/*` (Figma `1263:18678`) — 식단표 필기 도구 그림.
/// - `.pencil` `1262:18380`: 80×100 틀, 연필 그림(34.4×106.07)을 150° 돌리고 위아래 뒤집어 틀 안에 놓아요(잘림).
/// - `.eraser` `1262:18548`: 80×48 틀, 지우개 그림(60.5×33)을 15° 돌려 가운데에서 (−1.05, −1.23) 옮겨 놓아요.
/// 그림은 `Resources/Icons.xcassets`의 `stationery_pencil` · `stationery_eraser` (Figma SVG → 벡터 PDF).
/// 1단계는 그림만이에요 — 끌어서 긋기 · 지우기는 2단계. 꾸밈이라 VoiceOver에서 숨겨요.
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
