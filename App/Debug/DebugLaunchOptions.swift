#if DEBUG
import Foundation
import SwiftData

/// 개발·QA용 실행 인자 (Debug 빌드에서만).
/// - `-seedSampleItems`: 냉장 · 양념 재료를 지우고 샘플 재료를 넣어요 (냉장 유제품·계란 7개 → 장면 6개 · 뱃지 7,
///   양 20 / 50 / 85가 고루, 양념 장류·소스 6개).
/// - `-removeItem <재료 키>`: `-seedSampleItems` 뒤 그 재료를 냉장에서 빼요 (예: `milk` → 유제품·계란 6개).
/// - `-openSpace <fridge|freezer|pantry|seasoning>`: 켜자마자 그 공간 시트를 열어요.
/// - `-selectItem <재료 키>`: 공간 시트를 열 때 그 재료를 선택해 정보 바를 띄워요.
/// - `-showUsedUpDialog`: `-selectItem`과 같이 쓰면 그 재료의 `다 썼어요` 확인 창을 바로 띄워요.
/// - `-openAddIngredient`: 공간 시트를 열고 바로 재료 추가 화면으로 가요. `-browseSpace <공간>`으로 왼쪽 목록을 골라요.
/// - `-pickIngredients <키,키,...>`: 재료 추가 화면을 열 때 그 재료들을 이 순서로 골라 둬요 (예: `sliced_cheese,egg`).
/// - `-showAddedToast`: 재료 추가 화면에 "이미 추가한 재료예요." 토스트를 띄워 둬요 (사라지지 않음, 스크린샷용).
/// - `-openCompartment <칸 키>`: `-openSpace`와 같이 쓰면 그 공간의 칸 상세를 바로 열어요 (예: `-openSpace fridge -openCompartment dairyEgg`).
///   `-selectItem`과 같이 쓰면 칸 상세에서 그 재료를 선택해 정보 바를 띄워요.
/// - `-inMemoryStore`: 저장하지 않는 메모리 저장소로 켜요.
/// - `-showKitchenHitAreas`: 주방 메인 그림 위에 누르는 영역 테두리 · 이름을 그려요.
/// - `-openTab <kitchen|mealPlan|shopping>`: 켜자마자 그 앱 탭을 골라요.
/// - `-resetKitchenGuide`: 첫 방문 기록 · 요정 멘트 순서를 지워요 (켤 때 한 번, 저장돼요 — 다음엔 인자 없이 켜도 첫 방문).
/// - `-forceFirstVisit`: 멘트 순서는 두고 첫 방문을 처음(1번)부터 다시 보게 저장하고 켜요.
/// - `-firstVisitFromSheet`: 첫 방문을 "5번부터" 상태로 저장하고 켜요 (부엌 메인은 평소, 시트를 열면 5 · 6번).
/// - `-skipFirstVisit`: 첫 방문을 마친 것으로 저장하고 켜요 (돌려 쓰는 멘트부터 봐요).
/// - `-firstVisitStep <nudge|opening|door|play>`: 첫 방문 1번 대신 2번(재촉) · 3번(냉장고를 누른 모습) · 4번 장면(문 열림)에서
///   멈춰요. 시트는 안 열려요 (화면 캡처용). `opening`은 3번(누른 뒤 0.8초 동안의 모습, 글자는 끝까지)에서 멈추고, `door`는 3번 0.8초를 건너뛰어 4번 장면(카메라가 다가가기)을 `-firstVisitDoorAt <초>`(다가가기 시작 뒤 시각 — 0.15 · 0.3 다가가기 중 · 0.6 클로즈업으로 바꿔 끼운 순간 · 0.9 문 열림 중간 · 1.2 다 열림 · 1.5 머무르기 끝)에 멈춰 그려요. 시각이 없으면 장면이 한 번 흘러 Figma 4번 모습에서 멈춰요.
///   `play`는 켜고 2초 뒤 냉장고를 누른 것처럼 3 → 4 → 5를 실제 시간으로 끝까지 보여요 (시트까지 — 화면 녹화로 시트가 덮는 순간을 볼 때).
///   `tooltip`은 시트 6번(툴팁만, 카드 없음)으로 바로 가요 — `-forceFirstVisit -openSpace fridge -firstVisitStep tooltip`.
///   (5번 카드만인 모습은 `-forceFirstVisit -openSpace fridge`, 3초 뒤 6번으로 넘어가요.)
/// - `-kitchenScrollEnd`: 부엌 그림을 오른쪽 끝(전등 · 오븐 쪽)까지 민 채로 켜요.
/// - `-freezeSway <초>`: 전등 갓 · 흔들리는 불빛 · 바닥 불빛을 그 경과 시간(2.0초 반복)에 멈춰요 (예: 0.32 = 갓 6°, 0.59 = −8°).
/// - `-kitchenNoiseHold <초>`: 부엌 노이즈 두 장이 번갈아 보이는 시간을 바꿔요 (기본 0.4).
/// - `-kitchenNoiseFreeze <초>`: 부엌 노이즈를 그 시각에 멈춰요 (기본 0.4초씩이면 0 = A, 0.4 = B).
/// - `-startNight`: 켜자마자 조명을 꺼 밤 장면으로 시작해요 (요정이 "쉿, 불 껐어요"). 고른 낮 · 밤으로 저장하지 않아요.
/// - `-mealSeed <list|lastWeek|lastWeekSix|lastWeekLong|full|fullDone|blanks|long|planner|plannerEmptyTue|plannerMix|plannerEmpty|unsetWrap|unsetLong|wrap>`: 식단표 이번 주 장을 지우고 샘플을 넣어요. `list` = Figma 목록 화면 13줄(첫 줄 월요일),
///   `lastWeek` = 이번 주는 비우고 지난주에 안 그은 줄 3개(가져오기 카드), `lastWeekSix` = 시안과 같은 6개, `lastWeekLong` = 30개, `full` = 99줄(`maxDishesPerWeek`), `fullDone` = 99줄 중 앞 88줄은 그은 줄(카운터 두 자리 수 확인용), `blanks` = 요리 90개 + 사이사이 빈 줄 7개(99개 상한 확인용), `long` = 30자 이름 한 줄,
///   `planner` = 플래너 시안(Figma `1864:38057`)과 같은 한 주 (화요일은 빈 날, 목요일 첫 요리는 그은 줄 — 시안엔 없지만 선 확인용, 요일 미정 3개는 `1870:38571`),
///   `unsetWrap` = 요일 미정 종이 확인 (긴 이름 · 그은 긴 이름 · 보통 이름 2개, 요일은 모두 빔),
///   `unsetLong` = 화면보다 긴 요일 미정 종이 (30개, 5개마다 두 줄 이름 — 요일 고르기가 가리는 줄 확인용),
///   `wrap` = 이름 줄바꿈 확인 (한 줄 + 월요일 · 두 줄 + 토요일 · 두 줄 그은 줄 · 태그 없는 두 줄 · 한 줄들 · 꽉 찬 한 줄 + 수요일).
/// - `-resetMealTips`: 식단표 첫 툴팁 · 가져오기 카드 기록(× · 가져오기 · 요리 저장) · 다이얼로그 기록 · 귀퉁이 종이를 누른 기록(들썩임)을 지워요.
/// - `-mealScreen <list|planner>`: 식단표를 그 화면으로 열어요 (`-openTab mealPlan`과 같이).
/// - `-mealUnsetExpanded`: 플래너의 요일 미정 종이를 펼친 채로 열어요.
/// - `-mealPlannerEnd`: 플래너를 맨 아래까지 내린 채로 열어요.
/// - `-mealSwitchFreeze <0–1>`: 리스트 ↔ 플래너 전환을 그만큼 커진 순간에 멈춰 그려요 (화면 캡처용).
/// - `-mealPeelFreeze <요일 1–7>:<x>,<y>`: 플래너에서 그 요일 종이를 떼는 모습에 멈춰요 (x · y = 접힌 모서리 끝, 종이 왼쪽 위 기준).
///   시안: `3:72,245` (삭제) · `3:163,256` (완료 — 모두 완료한 날이면 되돌리기) · `3:247.5,262.5` (요일 미정).
/// - `-mealDayDone <요일 1–7>`: 식단표를 열 때 그 요일 요리를 모두 완료해 둬요 (떼면 가운데가 `되돌리기`).
/// - `-mealMenuOpen <줄 번호>`: 식단표를 열면 그 요리(적은 순서, 0부터)의 꾹 누르기 메뉴를 열어요 (다 만든 요리면 `되돌리기`, 아니면 `완료`가 보여요). 플래너는 `-mealScreen planner`와 같이,
///   요일 미정 요리는 `-mealUnsetExpanded`, 아래쪽 요일은 `-mealPlannerEnd`도 같이.
/// - 가져오기 카드 보기: `-openTab mealPlan -mealSeed lastWeek -mealScreen list` (포스트잇 뷰는 `planner`).
/// - `-mealImportSheet [줄 번호,…]`: 지난주 요리 가져오기 시트를 열고 그 줄들(0부터)을 골라 둬요 (예: `-mealSeed lastWeekSix -mealImportSheet 0,1,4`).
/// - `-mealImportRun`: 그 시트에서 고른 요리를 1초 뒤에 가져와요 — 시트 → (처음이면) 다이얼로그 → 토스트가 이어져요.
///   다이얼로그 없이 보려면 `-mealPlan.importAsked YES`도 같이.
/// - `-mealImportAsk`: "앞으로도 월요일마다 …여쭤볼까요?" 다이얼로그를 띄워요 (기록과 상관없이).
/// - `-mealMoveSheet <요일 1–7>[:<개수>]`: 플래너에서 그 요일 `+`의 옮기기 시트를 열고, 앞에서부터 그만큼 골라 둬요
///   (예: `-mealSeed plannerEmptyTue -mealScreen planner -mealMoveSheet 2:2`, 긴 목록은 `-mealSeed unsetLong`).
/// - `-openDishPicker`: 식단표 탭을 열면 바로 요리 카드 고르기 화면을 띄워요 (`-openTab mealPlan`과 같이).
/// - `-dishPickerSeed <수>`: 요리 카드 고르기의 섞는 순서를 그 씨앗으로 고정해요 (화면 캡처용).
/// - `-dishPickerPreadd <수>`: 요리 추천을 열 때 앞에서부터 그 수만큼 미리 담아 둬요 (선택한 메뉴 보기 · 줄 상한 확인용).
/// - `-mealSwipeOpen <줄 번호>:<leading|trailing>`: 식단표를 열면 그 줄(0부터)의 밀기 버튼을 열어 둬요 (화면 캡처용, 예: `4:trailing`). 다 만든 줄의 `leading`은 `되돌리기` (예: `-mealSeed plannerMix -mealSwipeOpen 0:leading`).
/// - `-dishPickerCounter <수>`: 요리 추천 위 숫자(Count Only)와 링을 그 수로 보여요 — 카탈로그가 30개라 담기로는 못 닿는
///   두 자리 수(예: 88 · 99)가 원 안에 들어가는지 확인하는 화면 캡처용. 담기 · 누르기 동작은 그대로예요.
/// - `-dishPickerAutoAdd <수>`: 요리 추천을 열고 2초 뒤 가운데 카드를 그 수만큼 당겨 담아요 (들썩임 화면 녹화용).
///   `-dishPickerAutoAddGap <초>`로 담는 사이 간격을 정해요 (없으면 0.25초 — 빠르게 연달아 담기).
/// - `-resetMealTips`는 "설치 후 처음엔 요리 추천부터" 기록도 지워요 — 다음에 식단표 탭을 열면 다시 요리 추천부터.
/// - 장보기 QA 인자(`-shoppingSeed` · `-resetShoppingTips` · `-shoppingSort` · `-shoppingSwipeOpen` · `-openShoppingSheet` ·
///   `-shoppingEdit` · `-shoppingDraft`)는 `DebugShoppingOptions.swift`에 적어 뒀어요.
/// - `-fairyLine <문구>`: 켜자마자 안내 카드 문구를 그 글자로 바꿔요 (`\n`은 줄바꿈). 8초 뒤엔 돌려 쓰는 멘트로 넘어가요 (화면 캡처용).
enum DebugLaunchOptions {
    static var arguments: [String] { ProcessInfo.processInfo.arguments }

    static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var openSpace: SpaceKey? { value(after: "-openSpace").flatMap(SpaceKey.init(rawValue:)) }
    static var selectItemKey: String? { value(after: "-selectItem") }
    static var openCompartment: String? { value(after: "-openCompartment") }
    static var kitchenNoiseFreeze: TimeInterval? { kitchenNoiseFreeze(from: value(after: "-kitchenNoiseFreeze")) }
    static var kitchenNoiseHold: TimeInterval? { kitchenNoiseHold(from: value(after: "-kitchenNoiseHold")) }
    static func kitchenNoiseHold(from text: String?) -> TimeInterval? {
        text.flatMap(TimeInterval.init).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }
    static func kitchenNoiseFreeze(from text: String?) -> TimeInterval? {
        text.flatMap(TimeInterval.init).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }
    static var startsNight: Bool { arguments.contains("-startNight") }
    static var opensAddIngredient: Bool { arguments.contains("-openAddIngredient") }
    static var browseSpace: SpaceKey? { value(after: "-browseSpace").flatMap(SpaceKey.init(rawValue:)) }
    static var pickIngredientKeys: [String] {
        (value(after: "-pickIngredients") ?? "").split(separator: ",").map(String.init)
    }
    static var showsAddedToast: Bool { arguments.contains("-showAddedToast") }
    static var showsKitchenHitAreas: Bool { arguments.contains("-showKitchenHitAreas") }
    static var firstVisitStep: String? { value(after: "-firstVisitStep") }
    static var fairyLine: String? { value(after: "-fairyLine")?.replacingOccurrences(of: "\\n", with: "\n") }
    static var openTab: AppTab? { value(after: "-openTab").flatMap(AppTab.init(rawValue:)) }
    static var opensDishPicker: Bool { arguments.contains("-openDishPicker") }
    static var dishPickerSeed: UInt64? { value(after: "-dishPickerSeed").flatMap(UInt64.init) }
    static var dishPickerPreadd: Int { value(after: "-dishPickerPreadd").flatMap(Int.init) ?? 0 }
    static var mealSwipeOpen: (index: Int, leading: Bool)? {
        guard let parts = value(after: "-mealSwipeOpen")?.split(separator: ":"), parts.count == 2,
              let index = Int(parts[0]) else { return nil }
        return (index, parts[1] == "leading")
    }
    static var mealMoveSheet: (weekday: Int, selected: Int)? {
        let parts = (value(after: "-mealMoveSheet") ?? "").split(separator: ":").compactMap { Int($0) }
        guard let weekday = parts.first, (1...7).contains(weekday) else { return nil }
        return (weekday, parts.dropFirst().first ?? 0)
    }
    /// 고를 줄 번호들 (0부터). 인자가 없으면 nil.
    static var mealImportSheet: [Int]? {
        guard arguments.contains("-mealImportSheet") else { return nil }
        return (value(after: "-mealImportSheet") ?? "").split(separator: ",").compactMap { Int($0) }
    }
    static var runsMealImport: Bool { arguments.contains("-mealImportRun") }
    static var opensMealImportAsk: Bool { arguments.contains("-mealImportAsk") }
    static var mealScreen: MealPlanScreen? { value(after: "-mealScreen").flatMap(MealPlanScreen.init(rawValue:)) }
    static var mealMenuOpen: Int? { value(after: "-mealMenuOpen").flatMap(Int.init) }
    static var mealUnsetExpanded: Bool { arguments.contains("-mealUnsetExpanded") }
    static var mealPlannerEnd: Bool { arguments.contains("-mealPlannerEnd") }
    static var mealSwitchFreeze: CGFloat? { value(after: "-mealSwitchFreeze").flatMap(Double.init).map { CGFloat($0) } }
    static var mealDayDone: Int? { value(after: "-mealDayDone").flatMap(Int.init) }
    static var mealPeelFreeze: (weekday: Int, tip: CGPoint)? { value(after: "-mealPeelFreeze").flatMap(peelFreeze) }
    static func peelFreeze(_ text: String) -> (weekday: Int, tip: CGPoint)? {
        let parts = text.split(separator: ":")
        let point = parts.last?.split(separator: ",").compactMap { Double($0) } ?? []
        guard parts.count == 2, let weekday = Int(parts[0]), (1...7).contains(weekday), point.count == 2 else { return nil }
        return (weekday, CGPoint(x: point[0], y: point[1]))
    }
    static var dishPickerCounter: Int? { value(after: "-dishPickerCounter").flatMap(Int.init) }
    static var dishPickerAutoAdd: Int { value(after: "-dishPickerAutoAdd").flatMap(Int.init) ?? 0 }
    static var dishPickerAutoAddGap: Double { value(after: "-dishPickerAutoAddGap").flatMap(Double.init) ?? 0.25 }

    /// 앱 실행마다 한 번만 적용해요 (`RootView`가 다시 만들어져도 지우지 않게).
    @MainActor private static var appliedKitchenGuide = false

    @MainActor
    static func applyKitchenGuide(to store: FairyGuideStore) {
        guard !appliedKitchenGuide else { return }
        appliedKitchenGuide = true
        if arguments.contains("-resetKitchenGuide") { store.reset() }
        if arguments.contains("-forceFirstVisit") { store.firstVisitProgress = .start }
        if arguments.contains("-firstVisitFromSheet") { store.firstVisitProgress = .fromSheet }
        if arguments.contains("-skipFirstVisit") { store.firstVisitProgress = .done }
    }

    /// (재료 키, 양 0–100) — 앞쪽이 최근에 넣은 것. 조금 20 · 보통 50 · 넉넉 85가 고루 보이게.
    static let sampleFridgeItems: [(String, Int)] = [
        ("milk", 50), ("unsalted_butter", 85), ("egg", 20), ("sliced_cheese", 50),
        ("yogurt_cup", 85), ("cream_cheese", 20), ("pizza_cheese", 50),
        ("water", 85), ("cola", 50), ("orange_juice", 20),
        ("beef", 50), ("pork", 20), ("sausage", 85),
        ("tofu", 50), ("kimchi", 85),
        ("green_onion", 50), ("carrot", 20), ("tomato", 85), ("broccoli", 50),
    ]

    /// 양념 장류·소스 샘플 (양 없음) — 칸 상세 양념 화면 확인용. 앞쪽이 최근.
    static let sampleSeasoningItems = ["gochujang", "doenjang", "ketchup", "mayonnaise",
                                       "tomato_pasta_sauce", "wholegrain_mustard"]

    /// Figma 목록 화면(`175:9366`)의 13줄.
    static let sampleMealNames = ["치킨샌드위치", "김치치즈밥", "고사리나물", "미역국", "제육볶음", "두부젓국", "애호박 두부찌개",
                                  "토마토 파스타", "당근라페", "양배추쌈", "양배추 채소볶음", "배추 겉절이", "길거리 토스트"]

    /// `-mealSeed wrap` — 요리 이름 줄바꿈 확인 (결정 2026-12-22, Figma 시안 `1842:36356`). 이름은 모두 30자(`maxNameLength`) 안.
    static let sampleWrapRows: [(name: String, weekday: Int?, done: Bool)] = [
        ("치킨샌드위치", 1, false),
        ("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", 6, false), // 두 줄 + 태그
        ("김치치즈밥", nil, false),
        ("할머니가 알려 주신 김치찌개와 계란말이 정식", 7, true), // 두 줄 그은 줄 + 태그
        ("토마토 파스타 with 리코타 치즈와 바질 페스토 소스", nil, false), // 두 줄, 태그 없음
        ("고사리나물", nil, false),
        // 한 줄을 꽉 채운 이름 + 태그 — iPhone 17 기본 글자에선 태그가 같은 줄, 375pt 화면에선 다음 공책 줄로 내려가요.
        ("매콤달콤한양념치킨과바삭한감자튀김그리고", 3, false),
        // 태그 없이 행 끝(iPhone 17에서 346)까지 거의 꽉 찬 이름 — 줄 밀기에서 끝 글자가 잘리는지 봐요.
        ("매콤달콤한양념치킨과바삭한감자튀김그리고시원한콜라", nil, false),
    ]

    /// `-mealSeed planner` — Figma 플래너 시안(펼친 화면 1881:44269)의 요리 (요일 순, 맨 뒤는 요일 미정).
    /// `-mealSeed plannerEmptyTue` — 접힌 화면(1880:40561)처럼 화요일만 비어요.
    static let samplePlannerRows: [(name: String, weekday: Int?, done: Bool)] = [
        ("치킨샌드위치", 1, false), ("제육덮밥", 1, false),
        ("치킨샌드위치", 2, false), ("제육덮밥", 2, false),
        ("김치치즈밥", 3, false), ("고사리나물", 3, false), ("된장찌개", 3, false), ("계란말이", 3, false), ("미역국", 3, false),
        ("치킨샌드위치", 4, false), ("제육덮밥", 4, false),
        ("카레라이스", 5, false), ("카레라이스", 5, false),
        ("김치치즈밥", 6, false), ("고사리나물", 6, false), ("된장찌개", 6, false), ("계란말이", 6, false), ("미역국", 6, false),
        ("치킨샌드위치", 7, false), ("제육덮밥", 7, false),
        ("김치볶음밥", nil, false), ("된장찌개", nil, false), ("감자전", nil, false),
    ]

    /// `-mealSeed plannerMix` — 시안에 없는 모습: 다 만든 줄 · 줄바꿈 · 긴 종이 · 화요일 긴 이름.
    static let samplePlannerMixRows: [(name: String, weekday: Int?, done: Bool)] = [
        ("치킨샌드위치", 1, true), ("제육덮밥", 1, false), ("고사리나물", 1, false), ("된장찌개", 1, false), ("미역국", 1, false),
        ("소불고기 버섯 전골과 부드러운 계란찜", 2, false),
        ("닭갈비", 4, true),
        ("카레라이스", 5, false), ("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", 5, false), ("잡채", 5, false), ("떡볶이", 5, false), ("감자조림", 5, false),
        ("소불고기 버섯 전골과 부드러운 계란찜 한 상 차림", 6, true), ("감자조림", 6, false),
        ("잡채", 7, true), ("떡볶이", 7, false), ("토마토 파스타", 7, true),
        ("김치볶음밥", nil, false), ("된장찌개", nil, true),
    ]

    /// `-mealSeed plannerEmpty` — 월요일에만 요리가 있고 나머지는 모두 빈 요일.
    static let samplePlannerEmptyRows: [(name: String, weekday: Int?, done: Bool)] = [("제육덮밥", 1, false)]

    /// `-mealSeed unsetWrap` — 요일 미정 종이의 줄바꿈 · 그은 줄.
    static let sampleUnsetWrapRows: [(name: String, weekday: Int?, done: Bool)] = [
        ("할머니가 알려 주신 아주 특별한 김치찌개와 계란말이 정식", nil, false), ("김치볶음밥", nil, false),
        ("아주 매콤하고 달콤한 양념치킨과 바삭한 감자튀김", nil, true), ("감자전", nil, false),
    ]

    /// `-mealSeed unsetLong` — 화면보다 긴 요일 미정 종이 (30개, 5개마다 두 줄 이름).
    static let sampleUnsetLongRows: [(name: String, weekday: Int?, done: Bool)] = (1...30).map {
        ($0.isMultiple(of: 5) ? "소불고기 버섯 전골과 부드러운 계란찜 \($0)" : "요리 \($0)", nil, false)
    }

    @MainActor
    static func applyMealPlan(to context: ModelContext) {
        if arguments.contains("-resetMealTips") {
            let defaults = UserDefaults.standard
            defaults.removeObject(forKey: MealPlanTooltipRecord.key)
            defaults.removeObject(forKey: DishPickerIntroRecord.key)
            defaults.removeObject(forKey: MealSwitchHintRecord.key)
            MealImportCardRecord(defaults: defaults).removeAll()
            MealImportAskRecord(defaults: defaults).removeAll()
        }
        guard let seed = value(after: "-mealSeed") else { return }
        // 시드로 장을 새로 만들면 가져오기 카드 기록(× · 가져오기 · 요리 저장)도 처음으로 돌려요 (QA 재현용).
        // 시드가 이번 주에 요리를 넣으면 공책이 열릴 때 다시 "요리 저장"으로 기록돼요.
        MealImportCardRecord().removeAll()
        MealImportAskRecord().removeAll()
        let store = MealPlanStore(context: context)
        let now = Date.now
        let lastWeek = MealWeek.previousStart(of: now).addingTimeInterval(3600)
        for entry in store.entries(inWeekOf: now) + store.entries(inWeekOf: lastWeek) { context.delete(entry) }
        try? context.save()
        switch seed {
        case "list":
            for (index, name) in sampleMealNames.enumerated() {
                _ = try? store.add(name: name, weekday: index == 0 ? 1 : nil, at: now.addingTimeInterval(Double(index)))
            }
        case "lastWeek", "lastWeekSix", "lastWeekLong":
            let names = switch seed {
            case "lastWeekSix": ["제육볶음", "어묵탕", "편백찜", "오므라이스", "두바이 쫀득쿠키", "갈비찜"]
            case "lastWeekLong": sampleUnsetLongRows.map(\.name)
            default: ["카레", "김치찌개", "미역국"]
            }
            for (index, name) in names.enumerated() {
                _ = try? store.add(name: name, weekday: index == 0 ? 3 : nil, at: lastWeek.addingTimeInterval(Double(index)))
            }
        case "full":
            for index in 0..<MealPlanStore.maxDishesPerWeek {
                _ = try? store.add(name: "요리 \(index + 1)", at: now.addingTimeInterval(Double(index)))
            }
        case "fullDone":
            for index in 0..<MealPlanStore.maxDishesPerWeek {
                let entry = try? store.add(name: "요리 \(index + 1)", at: now.addingTimeInterval(Double(index)))
                if index < 88, let entry { try? store.setDone(entry, true) }
            }
        case "blanks":
            // 휴대폰 버그 재현 (2026-12-12): 요리 90개 사이에 빈 줄 7개 — 예전엔 92개에서 멈췄어요. 이제 99개까지 써져요.
            var named = 0
            for index in 0..<97 {
                let blank = index % 13 == 6 && index < 97
                if !blank { named += 1 }
                _ = try? store.add(name: blank ? "" : "요리 \(named)", at: now.addingTimeInterval(Double(index)))
            }
        case "long":
            _ = try? store.add(name: "할머니가 알려 주신 아주 특별한 김치찌개와 계란말이 정식", weekday: 7, at: now)
        case "planner", "plannerEmptyTue", "plannerMix", "plannerEmpty", "unsetWrap", "unsetLong":
            let rows = switch seed {
            case "planner": samplePlannerRows
            case "plannerEmptyTue": samplePlannerRows.filter { $0.weekday != 2 }
            case "plannerMix": samplePlannerMixRows
            case "plannerEmpty": samplePlannerEmptyRows
            case "unsetLong": sampleUnsetLongRows
            default: sampleUnsetWrapRows
            }
            for (index, row) in rows.enumerated() {
                let entry = try? store.add(name: row.name, weekday: row.weekday, at: now.addingTimeInterval(Double(index)))
                if row.done, let entry { try? store.setDone(entry, true) }
            }
        case "wrap":
            for (index, row) in sampleWrapRows.enumerated() {
                let entry = try? store.add(name: row.name, weekday: row.weekday, at: now.addingTimeInterval(Double(index)))
                if row.done, let entry { try? store.setDone(entry, true) }
            }
        default: break
        }
    }

    @MainActor
    static func apply(to context: ModelContext) {
        applyMealPlan(to: context)
        applyShopping(to: context)
        guard arguments.contains("-seedSampleItems") else { return }
        let inventory = KitchenInventory(context: context)
        for item in inventory.items(in: .fridge) { context.delete(item) }
        let now = Date.now
        for (index, sample) in sampleFridgeItems.enumerated() {
            let date = now.addingTimeInterval(-Double(index) * 60)
            if let item = try? inventory.add(ingredientKey: sample.0, to: .fridge, at: date) {
                item.setAmountPercent(sample.1)
            }
        }
        for item in inventory.items(in: .seasoning) { context.delete(item) }
        for (index, key) in sampleSeasoningItems.enumerated() {
            _ = try? inventory.add(ingredientKey: key, to: .seasoning, at: now.addingTimeInterval(-Double(index) * 60))
        }
        if let key = value(after: "-removeItem") {
            for item in inventory.items(in: .fridge) where item.ingredientKey == key { context.delete(item) }
        }
        try? context.save()
    }
}
#endif
