# 아이콘 그림 (Icons)

Figma 파일 `0s8y4JNETDm7n1e9FcVXyF`의 아이콘 그림 대응표예요.
공간 아이콘은 앱 `App/Assets.xcassets/Icons/`, UI 아이콘은 DesignSystem 패키지(`DSIcon`, 아래)에 있어요. 모두 24×24 PDF, Preserve Vector Data 켬.

## 공간 아이콘

`SpaceKey.iconAsset` (`icon_space_<공간 키>`) → 내 재료 보기 탭(`SpaceTabBar`) · 재료 추가 왼쪽 목록(`CategoryNavItem`).

| 공간 | Figma 컴포넌트 | 노드 | 에셋 | 예전 SF Symbol |
|---|---|---|---|---|
| fridge (냉장) | Icon/illust/broccoli | 962:4217 | icon_space_fridge | carrot.fill |
| freezer (냉동) | Icon/illust/snowflake | 962:4218 | icon_space_freezer | snowflake |
| pantry (실온) | Icon/illust/bread | 962:4219 | icon_space_pantry | basket.fill |
| seasoning (양념) | Icon/illust/jar | 962:4220 | icon_space_seasoning | flask.fill |

## 그리는 규칙

- 크기 20×20 (`DSSize.s5`) — Figma `Underline Tab Item` 1031:1366, `Category Nav Item` 1031:1476.
- `Underline Tab Item`: 선택된 탭에만 아이콘.
- `Category Nav Item`: 선택·미선택 모두 아이콘, 원래 색 그대로 (검은 선택 바탕 위에서도 틴트 없음).
- 코드: `ItemIcon.image(Image(asset))` → `.renderingMode(.original)`, `foregroundStyle` 틴트 없음.
  SF Symbol은 `ItemIcon.system(name)` (미리보기·임시용).

## UI 아이콘 — `DSIcon` (2026-12-11)

앱 화면에서 SF Symbol을 모두 Figma 아이콘으로 바꿨어요 (사용자 결정 2026-12-11).
그림은 **DesignSystem 패키지** `Packages/DesignSystem/Sources/DesignSystem/Resources/Icons.xcassets`에 있고,
코드는 `DSIcon` 열거형으로 써요 (`Image(name, bundle: .module)`). 24×24 벡터 PDF, Preserve Vector Data.

- `Icon/stroke/*` (한 색 검은 선) → `template-rendering-intent: template`. 놓인 곳의 색 토큰으로 칠해요.
- `Icon/illust/*` (여러 색 그림) → `original`. 틴트하지 않아요.

| `DSIcon` | 에셋 | Figma 컴포넌트 | 노드 | 렌더링 | 쓰는 곳 (크기 · 색) | 예전 SF Symbol |
|---|---|---|---|---|---|---|
| `.plus` | icon_plus | Icon/stroke/plus | 962:4252 | template | 공간 시트 머리 · 칸 상세 머리 (20, `Icon.secondary`), 빈 칸 `재료 추가` 버튼 (20, `Text.onTinted`) | plus |
| `.close` | icon_close | Icon/stroke/close | 962:4248 | template | 공간 시트 머리 · 정보 바 닫기 (20, `Icon.secondary`), `Chip` ✕ (16, `Text.onChip`) | xmark |
| `.back` | icon_back | Icon/stroke/back | 1095:8809 | template | 칸 상세 · 재료 추가 뒤로 (20, `Icon.secondary`) | arrow.left |
| `.arrow` | icon_arrow | Icon/stroke/arrow | 962:4250 | template | 장보기 정리 얼럿 카드 원래 칸 → 바꾼 칸 (16, `Icon.inverse`, 뒤 검정 동그라미 24는 카드가 그림) — 2026-12-22 MCP `download_assets` PDF | — |
| `.arrowCurl` | icon_arrow_curl | Icon/stroke/arrow_curl | 962:4251 | template | `N개 추가하기` · 다 썼어요 확인 창 주 버튼 (20, 버튼 글자색 `Text.onTinted` / `onDisabled`) | arrow.turn.down.right |
| `.arrowCurlLeft` | icon_arrow_curl_left | Icon/stroke/arrow_curl_left | 1598:32187 | template | 선택한 메뉴 보기 왼쪽 위 뒤로 (`IconButton` Muted, 24, `Icon.secondary`) — Figma 그림 그대로, 뒤집지 않아요 | — |
| `.caretRight` | icon_caret_right | Icon/stroke/caret_right | 962:4254 | template | 칸 이름 배지 (16, `Text.category`) | chevron.right |
| `.check` | icon_check | Icon/stroke/check | 962:4249 | template | 칸 옮기기 메뉴의 지금 칸 (시스템 메뉴 글자색) | checkmark |
| `.dash` | icon_dash | Icon/stroke/dash | 1896:58699 | template | `Checkbox` On_multiple · Disabled_multiple (16, `Icon.inverse`) — 2026-12-27 MCP로 PDF 내보냄, 인스턴스 크기 16×16 | — |
| `.trash` | icon_trash | Icon/illust/trash | 962:4225 | original | 정보 바 삭제 (20), 삭제 토스트 (20) | trash |
| `.move` | icon_move | Icon/illust/arrow | 962:4226 | original | 정보 바 칸 옮기기 (20) | arrow.left.arrow.right |
| `.energy` | icon_energy | Icon/illust/energy | 962:4223 | original | 정보 바 `다 썼어요!` (20) | bolt.fill |
| `.checkCircle` | icon_check_circle | Icon/illust/check_circle | 962:4222 | original | "이미 추가한 재료예요." 토스트 (20) | checkmark.circle.fill |
| `.statusPositive` | icon_status_positive | Icon/illust/positive | 1071:1954 | original | 양 태그 넉넉 (`StatusTag` success, 12) | checkmark.square.fill |
| `.statusCaution` | icon_status_caution | Icon/illust/caution | 1071:1974 | original | 양 태그 보통 (warning, 12) | exclamationmark.circle.fill |
| `.statusWarning` | icon_status_warning | Icon/illust/warning | 1071:1994 | original | 양 태그 조금 (danger, 12) | exclamationmark.triangle.fill |
| `.pencil` | icon_pencil | Icon/illust/pencil | 962:4224 | original | 식단표 연필 안내 토스트 (20), 줄 밀기 `완료` 버튼 (16) | — |
| `.eraser` | icon_eraser | Icon/illust/eraser | 1648:41754 | original | 식단표 줄 밀기 `삭제` 버튼 (16) — 2026-12-12 사용자가 새로 그린 그림, MCP로 PDF 내보냄. 색(같은 날 사용자 수정 뒤 다시 내보냄): 몸통 primitive/white · 띠 primitive/rose/300 · 끝 primitive/red/500 | — |
| `.change` | icon_change | Icon/illust/change | 1896:58637 | original | 식단표 `되돌리기`: 줄 밀기 버튼 (16) · 꾹 누르기 메뉴 (20) · 되돌린 토스트 (20) — 2026-12-27 MCP로 PDF 내보냄. 색: primitive/blue/900 · primitive/green/600 | — |
| `.changeUpper` | icon_change_upper | Icon/illust/change의 위 화살표 | 1896:58637 | template | 되돌린 토스트 (20)에서만 `.change` 위에 `icon/inverse`로 덮어요 (`ItemIcon.changeOnInverse`, 결정 2026-12-28) — `icon_change.pdf`에서 위 화살표 길만 뽑은 것 | — |
| `.memo` | icon_memo | Icon/illust/memo | 1637:38207 | original | 추천 요리 담기 '담은 요리' 버튼 (`TextButtonStyle(.info)`, 24) · 첫 담기 툴팁 (24) — 2026-12-13 MCP로 PDF 내보냄 | — |
| `.memoMono` | icon_memo_mono | Icon/illust/memo_mono | 1653:42804 | original | '담은 요리' 버튼 꺼짐(담은 게 0개, 24) — 2026-12-13 MCP로 PDF 내보냄 | — |

장보기 토스트 그림은 Figma `Icon/tab/cart_on`(962:4215) = 앱 에셋 `tab_shopping_on` (36×36 판을 20으로 줄여 그려요, 원래 색).

### 부품 API

- `IconButton(_ icon: DSIcon, label:style:action:)` · `IconPairLabel(_ icon: DSIcon)` — 아이콘 자리 20, 선 아이콘은 `Icon.secondary`.
- `Dialog(..., primaryIcon: DSIcon?)` — 주 버튼 글자 뒤 아이콘 20.
- `Toast(message:icon:...)` — `icon: ItemIcon?`. DS 그림은 `.icon(.trash)`, 앱 에셋은 `.image(Image("tab_shopping_on"))`.
- 버튼 라벨 아이콘: `Label { Text(...) } icon: { DSIcon.energy.view(side: DSSize.s5) }`.
- `DSIcon.view(side:)` — 정사각 자리에 맞춰 그리고 VoiceOver에서 숨겨요 (이름은 버튼의 `accessibilityLabel`).
- SF Symbol(`ItemIcon.system`, `SegmentTabItem/CategoryNavItem(systemImage:)`)은 미리보기 전용으로만 남았어요.

### 다시 받는 방법

노드마다 MCP `download_assets` (`defaultFormat: "pdf"`) → `<에셋>.imageset/<에셋>.pdf`. PDF는 고치지 않아요. Figma는 바꾸지 않아요.

### 식단표 1단계 (2026-12-11)

- `icon_kitchen_gloves` (`DSIcon.kitchenGloves`, Figma `962:4258`, 원래 색) — 첫 툴팁 아이콘.
- `stationery_pencil` · `stationery_eraser` (`StationeryTool`) — 공책 화면 연필 · 지우개 그림.
- 세 개 모두 Figma SVG를 벡터 PDF로 바꿨어요 (`download_assets` 대신 — 데스크톱 MCP가 안 돼서). 모양 · 색은 그대로.

### 식단표 요일 태그 (2026-12-11)

Figma 요일 Badge 7개(`806:127297` 묶음)의 12×12 아이콘. MCP `download_assets` 벡터 PDF, `preserves-vector`, `original`(틴트 안 함). `DSIcon.weekday(1...7)`로 꺼내요(1 = 월). `Tag`에 12로 그려요. 요일 고르기 띠에는 안 써요(Figma에 없음).

| 요일 | DSIcon | 에셋 | Figma 노드 | 그림 |
|---|---|---|---|---|
| 월 | `.weekdayMon` | icon_weekday_mon | 806:127307 | 달 |
| 화 | `.weekdayTue` | icon_weekday_tue | 806:127312 | 불 |
| 수 | `.weekdayWed` | icon_weekday_wed | 806:127318 | 물 |
| 목 | `.weekdayThu` | icon_weekday_thu | 806:127323 | 나무 |
| 금 | `.weekdayFri` | icon_weekday_fri | 806:127331 | 금 |
| 토 | `.weekdaySat` | icon_weekday_sat | 806:127337 | 흙 |
| 일 | `.weekdaySun` | icon_weekday_sun | 806:127348 | 해 |

### 식단표 3단계 카드 고르기 (2026-12-11)

MCP `download_assets` (`defaultFormat: "pdf"`)로 노드째 받은 벡터 PDF, `preserves-vector`. PDF는 고치지 않아요. Figma는 바꾸지 않아요.

| 에셋 | 자리 | Figma 노드 | 렌더링 | 크기 · 쓰는 곳 |
|---|---|---|---|---|
| `dish_card_pattern_yellow` | DS `Icons.xcassets` | Dish Card Yellow `Pattern` 1573:22509 | original | 200×142, `DishCard` Yellow 무늬 (y 20) — "you got this!" · 웃는 얼굴 |
| `meal_picker_arrow_doodle` | 앱 `Assets.xcassets/MealPicker` | Arrow Doodle 254:14352 | original | 30.4×107.1, 카드 고르기 화면 |
| `meal_picker_paper_plane` | 앱 `Assets.xcassets/MealPicker` | Paper plane 1638:40078 | original | 233.3×177.55, '다 담음' 화면 (Figma `download_assets` PDF, 색은 모두 primitive gray · cyan · red) |
| `meal_picker_plane_trail` | 앱 `Assets.xcassets/MealPicker` | Arrow Doodle 1639:40410 | original | 78.16×104.39 (31.06° 돌린 감싸개 그대로), '다 담음' 비행 자국 — 화살촉 없는 다른 그림 |
| `meal_picker_paper_grid` | 앱 `MealPicker` | Paper Deco 241:12242 (오른쪽 분홍 모눈, 시계 9°) | original | 286.25×299.55 — 종이 전체(화면 틀에 안 잘림), 회전이 그림에 들어 있어요. 화면 틀이 잘라 `download_assets`로는 보이는 부분만 나와서, 읽기 전용 `use_figma` `exportAsync({format: "PDF", useAbsoluteBounds: true})`로 받았어요. 화면 오른쪽 끝 기준(`DishPickerDecor.gridPaperFrame`), 오른쪽 26pt · 아래는 화면 밖 |
| `meal_picker_pencil_doodle` | 앱 `MealPicker` | Pencil 241:12091 (연필 + 낙서 줄 한 그림, 시계 150°) | original | 117.86×157.00 — 낙서 줄이 따로 된 노드가 없어 노드째 받았어요 |
| `meal_picker_arrow_right` | 앱 `MealPicker` | `직접 추가할래요` 안 Icon 657:22981 | template | 20×20, 버튼 글자색. 파일에 `Icon/stroke` 화살표 컴포넌트가 없어(라이브러리 검색) `DSIcon`에 넣지 않았어요 |

### 장보기 1차 (2026-12-14)

MCP `download_assets` 벡터 PDF (`preserves-vector`). Figma는 바꾸지 않았어요.

| 에셋 | 쓰는 곳 | Figma 노드 | 칠 |
|---|---|---|---|
| `icon_sort` (`DSIcon.sort`, DS) | 목록 머리 `ITEM` 옆 정렬 바꾸기 (`Icon/fill/sort`) | `1678:27258` | 템플릿 |
| `stationery_correction_tape` (`StationeryTool(.correctionTape)`, DS) | 장보기 수정테이프 100×64 (`Stationery/Correction Tape`) | `1262:18690` | 원래 색 |
| `icon_cart_mono` (앱 `Assets.xcassets/Icons`) | 위 바 `정리` 꺼짐 아이콘 (`Icon/illust/cart_mono`) | `1678:27709` | 원래 색 |

켜진 `정리・n` 아이콘은 이미 있는 `tab_shopping_on`(`Icon/tab/cart_on` `962:4215`)을 써요.

### 칸 고르기 시트 (2026-12-15)

Figma 화면 `1756:34571` 안 인스턴스 SVG를 그대로 에셋 카탈로그 **SVG**(벡터 보존, 템플릿)로 넣었어요. 색은 놓인 곳 토큰으로 칠해요. Figma는 바꾸지 않았어요.

| 에셋 | 쓰는 곳 | 크기 | 칠 |
|---|---|---|---|
| `icon_caret_down` (`DSIcon.caretDown`, DS) | `ListGroupHeader` 접힘 꺾쇠 (`Icon/stroke/caret-down`) | 20×20 | 템플릿 `icon/secondary` |
| `icon_caret_up` (`DSIcon.caretUp`, DS) | `ListGroupHeader` 펼침 꺾쇠 (`Icon/stroke/caret-up`) | 20×20 | 템플릿 `icon/secondary` |
| `list_branch_middle` · `list_branch_last` (DS) | `ListOptionRow` 가지 선 (`List Row/Option` `Branch` Middle `1130:16416` · Last `1130:16508`) | 16×40 | 템플릿 `border/default` |
