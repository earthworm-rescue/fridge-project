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
    case arrow = "icon_arrow"            // 962:4250 (Icon/stroke/arrow, 정리 얼럿 카드 원래 칸 → 바꾼 칸)
    case arrowCurlLeft = "icon_arrow_curl_left" // 1598:32187 (선택한 메뉴 보기 뒤로)
    case caretRight = "icon_caret_right" // 962:4254
    case check = "icon_check"            // 962:4249
    case dash = "icon_dash"              // 1896:58699 (`Checkbox` 여러 개 중 일부, 화면 인스턴스 그대로 16×16)
    case caretDown = "icon_caret_down"   // List Row/Group Header 접힘 (칸 고르기 `1756:34571`, 20×20 SVG)
    case caretUp = "icon_caret_up"       // List Row/Group Header 펼침 (칸 고르기 `1756:34571`, 20×20 SVG)
    // Icon/fill/* — 템플릿 (한 색 채운 아이콘)
    case sort = "icon_sort"              // 1678:27258 (장보기 목록 머리 정렬 바꾸기)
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
    case eraser = "icon_eraser"                    // 1648:41754 (식단표 줄 밀기 `삭제` 버튼)
    case change = "icon_change"                    // 1896:58637 (식단표 `되돌리기` 버튼 · 메뉴 · 토스트)
    case changeUpper = "icon_change_upper"         // 위 `change`의 위 화살표만 (템플릿) — 어두운 토스트에서 덮어 칠해요 (`ItemIcon.changeOnInverse`)
    case memo = "icon_memo"                        // 1637:38207 (추천 요리 담기 '담은 요리' 버튼 · 첫 담기 툴팁)
    case memoMono = "icon_memo_mono"               // 1653:42804 ('담은 요리' 버튼 꺼짐)
    // 식단표 요일 태그 Badge (Figma `806:127297`, 12×12 그림) — 월 달 · 화 불 · 수 물 · 목 나무 · 금 금 · 토 흙 · 일 해
    case weekdayMon = "icon_weekday_mon"           // 806:127307
    case weekdayTue = "icon_weekday_tue"           // 806:127312
    case weekdayWed = "icon_weekday_wed"           // 806:127318
    case weekdayThu = "icon_weekday_thu"           // 806:127323
    case weekdayFri = "icon_weekday_fri"           // 806:127331
    case weekdaySat = "icon_weekday_sat"           // 806:127337
    case weekdaySun = "icon_weekday_sun"           // 806:127348

    /// 요일 1(월)–7(일)의 태그 그림. 그 밖이면 nil.
    public static func weekday(_ weekday: Int) -> DSIcon? {
        let all: [DSIcon] = [.weekdayMon, .weekdayTue, .weekdayWed, .weekdayThu, .weekdayFri, .weekdaySat, .weekdaySun]
        guard (1...7).contains(weekday) else { return nil }
        return all[weekday - 1]
    }

    /// Figma 원본 그림 크기 (PDF 판 크기). 요일 Badge 그림은 12, 꺾쇠(caret)는 화면 인스턴스 그대로 받은 20, 가로줄(dash)도 그렇게 받은 16, 나머지는 24.
    public var nativeSide: CGFloat {
        switch self {
        case .caretDown, .caretUp: DSSize.s5
        case .dash: DSSize.s4
        case .weekdayMon, .weekdayTue, .weekdayWed, .weekdayThu, .weekdayFri, .weekdaySat, .weekdaySun: DSSize.s3
        default: DSSize.s6
        }
    }

    /// 에셋 이름 (`Resources/Icons.xcassets`).
    public var assetName: String { rawValue }

    /// 한 색 선 아이콘이라 색 토큰으로 칠하는지 (`Icon/stroke/*`).
    public var isTemplate: Bool {
        switch self {
        case .plus, .close, .back, .arrow, .arrowCurl, .arrowCurlLeft, .caretRight, .caretDown, .caretUp, .check, .dash, .sort, .changeUpper: true
        default: false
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

    /// 어두운 바탕(토스트)의 `Icon/illust/change`: 남색이라 안 보이는 위 화살표만 흰색(`icon/inverse`) — 결정 2026-12-28.
    /// Figma 아이콘과 메뉴 · 줄 밀기 버튼은 원래 색 그대로예요.
    static var changeOnInverse: ItemIcon {
        .recolored(DSIcon.change.image, part: DSIcon.changeUpper.image, color: DSColor.Icon.inverse)
    }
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
