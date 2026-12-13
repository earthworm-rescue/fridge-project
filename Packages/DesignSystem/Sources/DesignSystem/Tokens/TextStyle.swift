import SwiftUI
import UIKit
import CoreText

/// Figma 텍스트 스타일 하나 (글꼴 · 크기 · 줄 높이 · 자간). 값은 생성 파일 `DSFont`에 있어요.
/// 글자에는 `.font(...)` 대신 `.dsFont(DSFont.body)`를 써요 — 글꼴 · 자간 · 줄 간격을 한 번에 맞춰요.
public struct DSTextStyle: Hashable, Sendable {
    /// Figma 스타일 이름 (예: `Round/Body`)
    public let figmaName: String
    /// 글꼴 파일의 PostScript 이름 (예: `mr_round-Medium`)
    public let fontName: String
    public let size: CGFloat
    /// Figma 줄 높이 (px)
    public let lineHeight: CGFloat
    /// 자간 (pt). Figma 자간 %를 크기에 곱한 값.
    public let tracking: CGFloat
    /// Dynamic Type을 따라 커질 때 기준이 되는 iOS 텍스트 스타일 (docs/decisions.md)
    public let relativeTo: Font.TextStyle

    public init(figmaName: String, fontName: String, size: CGFloat, lineHeight: CGFloat,
                tracking: CGFloat, relativeTo: Font.TextStyle) {
        self.figmaName = figmaName
        self.fontName = fontName
        self.size = size
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.relativeTo = relativeTo
    }

    /// SwiftUI 글꼴. 글자 크기 설정(Dynamic Type)을 따라 커져요 — 상한은 앱 루트에서 정해요.
    public var font: Font {
        DSFontRegistration.ensure()
        return .custom(fontName, size: size, relativeTo: relativeTo)
    }

    /// UIKit 글꼴. 글꼴이 등록되지 않았으면 `nil`.
    public var uiFont: UIFont? {
        DSFontRegistration.ensure()
        return UIFont(name: fontName, size: size)
    }

    /// SwiftUI `lineSpacing`은 줄 사이에 더하는 값이라, Figma 줄 높이에서 글꼴 기본 줄 높이를 빼요.
    /// 기본 글자 크기 기준이에요 — 글자 크기 설정을 따른 값은 `lineMetrics(for:)`.
    public var lineSpacing: CGFloat {
        max(0, lineHeight - (uiFont?.lineHeight ?? lineHeight))
    }

    /// 글자 크기 설정(Dynamic Type)에 맞춘 줄 높이 · 줄 간격.
    /// 기본 크기(`.large`)에서는 Figma 줄 높이 그대로이고, 커지면 글꼴과 같은 비율로 커져요
    /// (`.custom(_:size:relativeTo:)`와 같은 기준 텍스트 스타일).
    public func lineMetrics(for dynamicTypeSize: DynamicTypeSize) -> (lineHeight: CGFloat, spacing: CGFloat) {
        guard dynamicTypeSize != .large, let base = uiFont else { return (lineHeight, lineSpacing) }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let metrics = UIFontMetrics(forTextStyle: relativeTo.uiTextStyle)
        let scaledLineHeight = metrics.scaledValue(for: lineHeight, compatibleWith: traits)
        let natural = metrics.scaledFont(for: base, compatibleWith: traits).lineHeight
        return (scaledLineHeight, max(0, scaledLineHeight - natural))
    }
}

extension Font.TextStyle {
    /// 같은 이름의 UIKit 텍스트 스타일 (Dynamic Type 비율 계산용).
    var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

public extension View {
    /// Figma 텍스트 스타일을 적용해요: 글꼴 · 자간 · 줄 간격 · **줄 높이 칸**.
    ///
    /// SwiftUI `lineSpacing`은 줄 사이에만 들어가서 첫 줄 위 · 마지막 줄 아래 반 간격이 빠져요.
    /// 그래서 글자를 `DSLineBox`로 감싸 위아래에 (Figma 줄 높이 − 글꼴 기본 줄 높이) ÷ 2씩 더해요 →
    /// 1줄 = Figma 줄 높이, n줄 = n × 줄 높이 (사용자 결정 2026-12-13 "1번으로 앱 전체 맞춰줘").
    /// 글자는 칸 세로 가운데에 놓여 Figma와 같은 기준선에 와요.
    /// 부품에서 글자 높이를 줄 높이로 따로 고정하거나 반 간격을 더하지 않아요 (두 번 붙어요).
    func dsFont(_ style: DSTextStyle) -> some View {
        modifier(DSFontModifier(style: style))
    }
}

private struct DSFontModifier: ViewModifier {
    let style: DSTextStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let metrics = style.lineMetrics(for: dynamicTypeSize)
        DSLineBox(lineHeight: metrics.lineHeight, spacing: metrics.spacing) {
            content
                .font(style.font)
                .tracking(style.tracking)
                .lineSpacing(metrics.spacing)
        }
    }
}

/// 글자를 Figma 줄 높이 칸(줄 수 × `lineHeight`)에 맞춰요 — `dsFont`가 붙여요.
///
/// SwiftUI 글자 높이 = 줄 수 × 글꼴 줄 높이 + (줄 수 − 1) × `spacing`이라 반 간격 둘(= `spacing` 하나)을 더해요.
/// 그냥 `padding`을 쓰면 글자 높이가 화면 픽셀로 올림돼 52.33처럼 어긋나서(토스트 f1988d5),
/// 더한 값이 줄 높이 배수에 0.5 안으로 가까우면 그 배수로 딱 맞춰요.
/// 글자가 아닌 묶음(예: 글자보다 큰 아이콘이 든 버튼 라벨)은 배수에 맞지 않으니 높이를 그대로 둬요.
struct DSLineBox: Layout {
    let lineHeight: CGFloat
    let spacing: CGFloat

    /// 배수로 맞출 때 봐 주는 차이 — 픽셀 올림(3배 화면 1/3pt)보다 크고 반 줄 간격보다 작게.
    static let snapTolerance: CGFloat = 0.5

    /// 감싼 내용 높이 → 칸 높이.
    static func boxHeight(content height: CGFloat, lineHeight: CGFloat, spacing: CGFloat) -> CGFloat {
        guard lineHeight > 0 else { return height }
        let padded = height + spacing
        let lines = (padded / lineHeight).rounded()
        guard lines >= 1, abs(padded - lines * lineHeight) < snapTolerance else { return height }
        return lines * lineHeight
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(proposal)
        return CGSize(width: size.width,
                      height: Self.boxHeight(content: size.height, lineHeight: lineHeight, spacing: spacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                    proposal: ProposedViewSize(width: bounds.width, height: proposal.height))
    }
}

/// 글꼴 등록.
/// - 앱: `project.yml`의 `UIAppFonts`로 `App/Resources/Fonts/*.ttf`를 등록해요 (여기서는 할 일 없음).
/// - DesignSystem 패키지만 돌리는 `#Preview`·테스트: 앱 번들이 없으니, DEBUG 빌드에서만
///   저장소의 `App/Resources/Fonts`를 소스 경로(`#filePath`) 기준으로 찾아 프로세스에 등록해요.
///   글꼴 파일을 패키지에 한 벌 더 넣지 않으려는 방법이에요. Release 빌드에는 들어가지 않아요.
enum DSFontRegistration {
    private static let registered: Void = {
        #if DEBUG
        guard DSFont.all.contains(where: { UIFont(name: $0.fontName, size: $0.size) == nil }) else { return }
        var dir = URL(fileURLWithPath: #filePath)  // …/Packages/DesignSystem/Sources/DesignSystem/Tokens/DSTextStyle.swift
        for _ in 0..<6 { dir.deleteLastPathComponent() }
        dir.append(path: "App/Resources/Fonts")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for url in files where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        #endif
    }()

    static func ensure() { _ = registered }
}
