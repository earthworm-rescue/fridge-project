import SwiftUI

/// Figma 아이콘 컴포넌트(`Icon/stroke/*` · `Icon/illust/*`)를 담은 그림 목록.
/// 그림은 이 패키지의 `Resources/Icons.xcassets`에 있어요 (24×24 벡터 PDF, Preserve Vector Data).
/// - `stroke`: 한 색 선 아이콘. 템플릿이라 놓인 곳의 글자 · 아이콘 색 토큰으로 칠해요.
/// - `illust`: 여러 색 그림. 원래 색 그대로, 틴트하지 않아요.
/// 대응표: `docs/assets-icons.md`.
public enum DSIcon: String, CaseIterable, Sendable {
    // Icon/stroke/* — 템플릿
    case plus = "icon_plus"              // 962:4252
    case close = "icon_close"            // 962:4248
    case back = "icon_back"              // 1095:8809
    case arrowCurl = "icon_arrow_curl"   // 962:4251
    case caretRight = "icon_caret_right" // 962:4254
    case check = "icon_check"            // 962:4249
    // Icon/illust/* — 원래 색
    case trash = "icon_trash"            // 962:4225
    case move = "icon_move"              // 962:4226 (Icon/illust/arrow)
    case energy = "icon_energy"          // 962:4223
    case checkCircle = "icon_check_circle"         // 962:4222
    case statusPositive = "icon_status_positive"   // 1071:1954
    case statusCaution = "icon_status_caution"     // 1071:1974
    case statusWarning = "icon_status_warning"     // 1071:1994
    case kitchenGloves = "icon_kitchen_gloves"     // 962:4258 (식단표 `+` 툴팁)
    case pencil = "icon_pencil"                    // 962:4224 (식단표 연필 안내 토스트)

    /// 에셋 이름 (`Resources/Icons.xcassets`).
    public var assetName: String { rawValue }

    /// 한 색 선 아이콘이라 색 토큰으로 칠하는지 (`Icon/stroke/*`).
    public var isTemplate: Bool {
        switch self {
        case .plus, .close, .back, .arrowCurl, .caretRight, .check: true
        case .trash, .move, .energy, .checkCircle, .statusPositive, .statusCaution, .statusWarning, .kitchenGloves, .pencil: false
        }
    }

    /// 크기를 바꿀 수 있는 그림. 선 아이콘은 `.template`(부모 `foregroundStyle`을 따라요), 그림은 `.original`.
    public var image: Image {
        Image(rawValue, bundle: .module)
            .renderingMode(isTemplate ? .template : .original)
            .resizable()
    }

    /// 정사각 `side` 자리에 맞춰 그린 아이콘. 꾸밈 그림이라 VoiceOver에서 숨겨요 (이름은 버튼이 가져요).
    public func view(side: CGFloat) -> some View {
        image
            .scaledToFit()
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

public extension ItemIcon {
    /// 디자인 시스템 그림으로 만든 아이콘 (예: 토스트 `.icon(.trash)`).
    static func icon(_ icon: DSIcon) -> ItemIcon { .image(icon.image) }
}

#Preview("DS Icon") {
    let columns = [GridItem(.adaptive(minimum: 88))]
    LazyVGrid(columns: columns, spacing: DSSpacing.s4) {
        ForEach(DSIcon.allCases, id: \.self) { icon in
            VStack(spacing: DSSpacing.s1) {
                icon.view(side: DSSize.s6).foregroundStyle(DSColor.Icon.secondary)
                Text(icon.rawValue).dsFont(DSFont.caption).foregroundStyle(DSColor.Text.secondary)
            }
        }
    }
    .padding()
}
