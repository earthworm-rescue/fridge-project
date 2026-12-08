# 디자인 시스템 수치 점검 — 컴포넌트별 변수 · 코드 대조 (2026-12-07)

첫 보고서 `2026-12-07-design-system-audit.md`의 후속이에요. 그 파일은 고치지 않았어요.

- 질문: "모든 컴포넌트들 내가 지정한 변수들에 맞게 들어갔는지 수치들 확인해봐" + 식단표 · 장보기 화면 포함
- Figma: `use_figma`로 컴포넌트마다 **모든 variant · 모든 하위 레이어**의 `boundVariables`를 읽었어요 (아이콘·그림 인스턴스 속은 제외).
- 코드: `main`(0cdc4e1) 기준. 다른 브랜치에서 고치는 중인 파일은 "브랜치" 열에 그 브랜치 값을 함께 적었어요.
- 읽기만 했어요. Figma · 코드는 고치지 않았고, 빌드 · 시뮬레이터 · 커밋은 하지 않았어요.

## 읽는 법

| 표기 | 뜻 |
|---|---|
| `{2}` | Figma 변수에 연결됨 (컬렉션 안 이름. Spacing/Radius/Size는 키, 색은 `semantic/...` 생략 가능) |
| **날값** | Figma에서 변수 없이 숫자·색을 직접 넣음 → 토큰으로 못 와요 |
| `DS*.sN = 값` | 코드가 쓰는 토큰과 그 값 |
| **날숫자** | 코드에 숫자를 직접 씀 |
| 결과 | 일치 / 차이·높음 / 차이·중간 / 차이·낮음 / 확인 못 함 / 코드 없음 |
| 그림자 | Figma `blur` ↔ SwiftUI `radius` ≈ blur ÷ 2 (`TabBar.swift:143` 주석과 같은 기준) |
| 경로 | `DS/` = `Packages/DesignSystem/Sources/DesignSystem/Components/` |

- **`0_5`(2pt)는 결정된 토큰**이에요 (사용자 답변). 문제로 세지 않아요.
- 자주 나오는 토큰 값: Spacing `s1`4 · `s2`8 · `s3`12 · `s4`16 · `s5`20 · `s6`24 · `s8`32 / Size `s5`20 · `s6`24 · `s7`28 · `s8`32 · `s9`36 · `s11`44 · `s12`48 · `s20`80 / Radius `s2`8 · `s3`12 · `s4`16 · `s8`32
- 자주 나오는 색: `text/primary` #000000 · `text/secondary` #7d7d7d · `text/tertiary` #989898 · `text/disabled` #eaeaea · `text/on-disabled` #989898 · `bg/subtle` #f5f5f5 · `bg/subtle-pressed` #eaeaea · `bg/disabled` #eaeaea · `shadow/neutral` #cecece · `border/default` #eaeaea

---

## 1. Navigation

### 1-1. Tab Bar `814:1131` ↔ `DS/TabBar.swift`

| 속성 | Figma 값 | Figma 변수 | 코드 (file:line) | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 전체 크기 | 402×93 | — | 쓰는 쪽(`RootView`)이 배치 | — | 일치 |
| 위 여백 | 16 | `{4}` | `RootView.swift:29` | `DSSpacing.s4` = 16 | 일치 |
| 아래 여백 | **25** | **날값** | `RootView.swift:31` | `DSSpacing.s6` = 24 | 차이·낮음 (−1pt, Figma가 4단위 아님) |
| 좌우 여백 | **25 / 25** | **날값** | 가운데 정렬 | — | 일치 (402 = 25+352+25, 결과 위치 같음) |
| 버튼 묶음 좌우 안쪽 | 2 / 2 | `{0_5}` | `TabBar.swift:59,101` | `DSSpacing.s0_5` = 2 | 일치 |
| 항목 사이 겹침 | **−8** | **날값** | `TabBar.swift:57,86` | `DSSpacing.s2` = 8 (음수로) | 일치 (값) |
| 항목 크기 | 80×52 | 폭 `{20}`, 높이 **날값** | `TabBar.swift:54-55` | `DSSize.s20` = 80 · **날숫자** 52 | 일치 (52는 양쪽 다 날값) |
| 항목 안쪽 | 8 사방 | `{2}` | 아이콘 가운데 정렬 | — | 일치 |
| 선택 알약 | 84×52, `bg/default`, 모서리 9999 | `{full}` | `TabBar.swift:104-106` | `Background.default`, `Capsule` | 일치 |
| 탭 아이콘 | 36×36 | `{9}` | `TabBar.swift:186` | `DSSize.s9` = 36 | 일치 |
| 배경 알약 | 236×60 (묶음 + 사방 4) | Liquid Glass 인스턴스 | `TabBar.swift:119` | `-DSSpacing.s1` = 4 | 일치 |
| 배경 채움 | 흰 50% · #dddddd · #f7f7f7 | **날값** 3개 | `TabBar.swift:134-137` | gray200 · white 투명도 (날숫자 0.55/0.28/0.8) | 일치 (유리 흉내, 주석 있음) |
| 그림자 | #000 12% · y8 · blur 40 | **날값** | `TabBar.swift:144` | `Primitive.black` 0.12 · radius `s5`=20 · y `s2`=8 | 일치 (토큰 없음) |
| 유리 효과 | Glass, radius 7 | radius만 변수 | `TabBar.swift:153` | iOS 26 `glassEffect` | 일치 (대체) |

### 1-2. Tab Bar/_Element/Tab Item `1031:1156` ↔ `TabBarItem` · `TabIcon`

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 크기 | 80×52 | 폭 `{20}` | `TabBar.swift:93` | `itemWidth`·`itemHeight` | 일치 |
| 안쪽 여백 | 8 사방 | `{2}` | — | 가운데 정렬 | 일치 |
| Selection 채움 · 모서리 | `bg/default`, 9999 | 변수 · `{full}` | `TabBar.swift:105` | `Background.default` | 일치 |
| 아이콘 | 36×36, On/Off 그림 6개 | `{9}` | `TabBar.swift:183-186` | `DSSize.s9` | 일치 |

### 1-3. Top Bar `814:1326` (식단표 · 장보기) — **코드 없음**

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 크기 | 402×56 | — | 코드 없음 |
| 채움 (Meal Plan) | #ffffff | **날값** | 디자인 고침 (Shopping variant는 `bg/default` 연결) |
| 채움 (Shopping) | #ffffff | `bg/default` | — |
| 안쪽 여백 | 8 / 24 / 8 / 24 | `{2}` `{6}` | — |
| 항목 간격 | **59** | **날값** (4단위 아님) | 디자인 고침 |
| Date Field 테두리 | `border/info` 1 | 색 · `{1}` | — |
| Date Field 여백 · 간격 | 4 / 16 / 4 / 8, 간격 8 | `{1}` `{4}` `{2}` | — |
| `Date.` 글자 | **SF Mono Medium 10 / auto** | **글자 스타일 없음**, 색 `text/info` | 디자인 고침 (토큰에 없는 글꼴·크기) |
| `Date` 글자 | Round/Headline 20/32 | 스타일 · `text/primary` | — |
| Progress 간격 | **8** | **날값** | 디자인 고침 → `{2}` |
| Add Button | Button/Icon Accent 40×40 | 인스턴스 | — |
| Shopping 제목 그림 | 162.5×25.5 벡터, `text/primary` | 색만 변수 | — |

### 1-4. Segment Tabs `1036:1419` + Underline Tab Item `1031:1366` ↔ `DS/SpaceTabBar.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 전체 높이 | 39 | — | `SpaceTabBar.swift:34` | **날숫자** 39 | 일치 (양쪽 다 날값) |
| 바탕 | `bg/default` | 변수 | 부모 바탕 | — | 일치 |
| 아래 경계선 색 | **#efefef** | **날값** | `SpaceTabBar.swift:88` | `Border.default` = #eaeaea | 차이·낮음 (5/255) — 디자인 고침 |
| 아래 경계선 굵기 | 1 | `{1}` | `SpaceTabBar.swift:88` | `DSBorderWidth.s1` = 1 | 일치 |
| 탭 폭 | 100.5 (4등분) | — | `.frame(maxWidth: .infinity)` | — | 일치 |
| 탭 여백 | 8 / 12 / 8 / 12 | `{2}` `{3}` | `SpaceTabBar.swift:76-77` | `s2` = 8 · `s3` = 12 | 일치 |
| 아이콘–글 간격 | 4 | `{1}` | `SpaceTabBar.swift:62` | `s1` = 4 | 일치 |
| 아이콘 | 20×20, 선택 탭만 (Unselected는 숨김) | `{5}` | `SpaceTabBar.swift:63-65` · `ItemIcon.swift:25` | `DSSize.s5` = 20 | 일치 |
| 글자 | Round/Body 16/20 | 스타일 | `SpaceTabBar.swift:69` | `DSFont.body` | 일치 |
| 선택 글자색 | **#1f1f1f** | **날값** | `SpaceTabBar.swift:70` | `Text.primary` = #000000 | 차이·낮음 (31/255) — 디자인 고침 |
| 미선택 글자색 | **#8b8b8b** | **날값** | `SpaceTabBar.swift:70` | `Text.tertiary` = #989898 | 차이·낮음 (13/255) — 디자인 고침 |
| 밑줄 색 | **#1f1f1f** | **날값** | `SpaceTabBar.swift:49` | `Text.primary` = #000000 (글자색 토큰을 선에 씀) | 차이·낮음 — 디자인: `border/strong` 연결 / 코드: `Border.strong` |
| 밑줄 굵기 | 2 (안쪽, 아래만) | `{2}` | `SpaceTabBar.swift:50-51` | `DSBorderWidth.s2` = 2 | 일치 |

### 1-5. Category Nav Item `1031:1476` ↔ `DS/CategoryNavItem.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 크기 | 87×34 | — (날값) | `CategoryNavItem.swift:24,40` | **날숫자** 87 · 34 | 일치 (양쪽 다 날값) |
| 선택 바탕 | `bg/selected` | 변수 | `CategoryNavItem.swift:42` | `Background.selected` | 일치 |
| 모서리 | 8 | `{2}` | `CategoryNavItem.swift:41` | `DSRadius.s2` = 8 | 일치 |
| 좌우 여백 | 8 | `{2}` | `CategoryNavItem.swift:39` | `s2` = 8 | 일치 |
| 위아래 여백 | 4 | `{1}` | 높이 34 고정 + 가운데 | — | 일치 |
| 간격 | 4 | `{1}` | `CategoryNavItem.swift:28` | `s1` = 4 | 일치 |
| 아이콘 | 20×20 | `{5}` | `CategoryNavItem.swift:30` | `DSSize.s5` (ItemIcon) | 일치 |
| 글자 | mr_round Medium **18 / 26** | **글자 스타일 없음** | `CategoryNavItem.swift:32` | `DSFont.bodyLarge` 18/28 | 차이·낮음 (줄 높이 +2) — 디자인 고침: Round/Body Large 연결 |
| 글자색 | `text/inverse` / `text/primary` | 변수 | `CategoryNavItem.swift:37` | 같음 | 일치 |
| Dot | 4×4, `bg/indicator`, 숨김 | `{1}` · 변수 | 없음 | — | 일치 (1차 제외 결정) |

### 1-6. Category Nav `1087:3709` ↔ `AddIngredientView.swift:80-96` (컴포넌트 없음, 다른 브랜치 파일)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 폭 | 120 | 날값 | `AddIngredientView.swift:91` | **날숫자** 120 | 일치 (양쪽 다 날값) |
| 오른쪽 선 색 | `border/default` | 변수 | `AddIngredientView.swift:94` | `Border.default` | 일치 |
| 오른쪽 선 굵기 | 1 | **날값** | `AddIngredientView.swift:94` | `DSBorderWidth.s1` = 1 | 일치 (Figma만 날값 → 디자인 고침 `{1}`) |
| 여백 | 12 / 12 / 12 / 20 | `{3}` `{5}` | `AddIngredientView.swift:88-90` | `s3` · `s3` · `s5` | 일치 |
| 항목 간격 | 8 | `{2}` | `AddIngredientView.swift:81` | `s2` = 8 | 일치 |

---

## 2. Buttons & Controls

### 2-1. Button/Text `1045:1590` (27 variant) ↔ `DS/TextButtonStyle.swift`

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 높이 Large | 44 | `{11}` | `TextButtonStyle.swift:20` | `DSSize.s11` = 44 | 일치 |
| 높이 Medium / Small | 40 / 28 | `{10}` / `{7}` | 없음 | — | 차이·중간 (Size 없음) |
| 여백 Large·Medium | 8 / 16 / 8 / 16 | `{2}` `{4}` | 없음 (폭 꽉 채움) | — | 차이·낮음 (내용 폭 버튼일 때만 보임) |
| 여백 Small | 4 / 8 / 4 / 8 | `{1}` `{2}` | 없음 | — | 차이·중간 |
| 아이콘–글 간격 | 4 | `{1}` | 시스템 `Label` 기본 간격 (`InfoBar.swift:60`), 호출부 `HStack(s1)` (`Dialog.swift:33`) | 일부만 `s1` | 확인 못 함 (시스템 Label 간격) |
| 모서리 Large·Medium | **12** | `{3}` | `TextButtonStyle.swift:23,26` | `DSRadius.s4` = **16** | **차이·중간 (+4)** |
| 모서리 Small | 8 | `{2}` | 없음 | — | 차이·중간 |
| 글자 Large / Medium / Small | Body Large 18/28 / Body 16/20 / Label 14/20 | 스타일 | `TextButtonStyle.swift:18` | `DSFont.bodyLarge`만 | Large 일치, 나머지 없음 |
| 아이콘 | 20×20 (Small 16) | `{5}` / `{4}` | SF Symbol (글자 크기 따라감) | — | 확인 못 함 |
| Tinted 바탕 · 눌림 · 비활성 | `bg/tinted` · `bg/tinted-pressed` · `bg/disabled` | 변수 | `TextButtonStyle.swift:27-28` | 같음 | 일치 |
| Tinted 글자 · 비활성 글자 | `text/on-tinted` · `text/on-disabled` | 변수 | `TextButtonStyle.swift:36-37` | 같음 | 일치 |
| Tinted 아래 테 | `shadow/tinted` 100% · y4 · blur 0 (Small y2) | 색 변수, **y·blur 날값** | `TextButtonStyle.swift:23-25` | `Shadow.tinted` · y `s1`=4 | 일치 (Large) |
| Tinted 눌림 테 | 없음 | — | `TextButtonStyle.swift:25,31` | 테 offset 0 + 전체 y `s0_5`=2 | 확인 못 함 (Figma에 눌림 움직임 표시 없음) |
| **Tinted 비활성 테** | **`shadow/neutral` #cecece** · y4 | 변수 | `TextButtonStyle.swift:24` | `Background.disabled` = **#eaeaea** | **차이·낮음 (색 다름)** |
| **Plain 글자** | **`text/primary` #000000** | 변수 | `TextButtonStyle.swift:37` | `Text.secondary` = **#7d7d7d** | **차이·중간** |
| **Plain 비활성 글자** | **`text/on-disabled` #989898** | 변수 | `TextButtonStyle.swift:36` | `Text.disabled` = **#eaeaea** | **차이·중간 (거의 안 보임)** |
| **Plain 눌림 바탕** | `bg/subtle-pressed` #eaeaea, 모서리 12 | 변수 | 없음 | — | **차이·중간** |
| Filled (바탕 `bg/filled` · 눌림 `bg/filled-pressed` · 테 `shadow/filled` y4 · 글 `text/primary`) | — | 변수 | 없음 | — | 차이·중간 (Style 없음) |

### 2-2. Button/Icon `1032:1331` (9 variant) ↔ `DS/IconButton.swift`

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 크기 Subtle·Plain | **28×28** | 날값 (Pair·Header 안 인스턴스 높이는 `{7}`) | `IconButton.swift:24` | `DSSize.s8` = **32** | **차이·중간 (+4)** |
| 안쪽 여백 | 4 사방 | `{1}` | — (원 크기로 대신) | — | 위와 같이 |
| 아이콘 | **20×20** | `{5}` | `IconButton.swift:22` | **날숫자** `.system(size: 16)` | **차이·중간 (−4)** |
| 아이콘 색 | `icon/secondary` | 변수 | `IconButton.swift:23` | `Icon.secondary` | 일치 |
| Subtle 바탕 | `bg/subtle` | 변수 | `IconButton.swift:25` | `Background.subtle` | 일치 |
| 모서리 | 9999 | `{full}` | `Circle()` | — | 일치 |
| **눌림** | 바탕 `bg/subtle-pressed` #eaeaea | 변수 | `IconButton.swift:29,75` | `PressDimStyle` 투명도 **0.6** (날숫자) | **차이·중간** |
| **비활성** | 아이콘 투명도 **40%** | **날값** | 없음 | — | 차이·낮음 (Figma도 날값 → 디자인: 투명도 토큰 or `icon/disabled` 색) |
| Plain 바탕 · 눌림 | 없음 · `bg/subtle-pressed` | 변수 | `IconButton.swift:25` | `.clear` · 흐림 | 바탕 일치, 눌림 차이·중간 |
| Accent (40×40, 여백 12, 아이콘 16, `bg/accent` · `bg/accent-pressed` · `bg/disabled`) | — | `{3}` `{4}` 변수 | 없음 | — | 차이·낮음 (지금 쓰는 곳은 Top Bar뿐 → 식단표·장보기 때) |
| 터치 영역 | — | — | `IconButton.swift:26` | `DSSize.s11` = 44 | 일치 (접근성) |

### 2-3. Button/Icon Pair `1032:1332` ↔ `IconPair` · `IconPairLabel` (`DS/IconButton.swift`)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 크기 | 73×28 | 높이 `{7}` | `IconButton.swift:52,66` | 높이 `DSSize.s7` = 28, 폭 36+1+36 = 73 | 일치 |
| 바탕 · 모서리 | `bg/subtle`, 9999 | 변수 · `{full}` | `IconButton.swift:52` | `Background.subtle`, `Capsule` | 일치 |
| 버튼 칸 | 28 + 구분 17(여백 8+선 1+8) + 28 | `{1}` `{2}` | `IconButton.swift:66` | 칸 `DSSize.s9` = **36** | 차이·낮음 — 폭 합은 같지만 아이콘 중심이 바깥쪽으로 **4pt** 밀림 (Figma 14 → 코드 18) |
| 구분선 | 1×12, `primitive/gray/300` | 높이 `{3}`, 색 primitive | `IconButton.swift:48` | `Primitive.gray300`, `DSBorderWidth.s1`, `DSSize.s3` | 일치 (둘 다 primitive) |
| 아이콘 | 20×20 | `{5}` | `IconButton.swift:64` | **날숫자** `.system(size: 15)` | 차이·낮음 (−5) |
| 눌림 | 버튼 A/B = Button/Icon Plain → `bg/subtle-pressed` | 변수 | `PressDimStyle` | 0.6 흐림 | 차이·중간 |

### 2-4. Button/Link `1063:1847` ↔ `DS/CompartmentBadge.swift`

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 높이 | 32 | — | `CompartmentBadge.swift:31` | `DSSize.s8` = 32 | 일치 |
| 바탕 · 모서리 | `bg/default`, 9999 | 변수 · `{full}` | `CompartmentBadge.swift:32` | `Background.default`, `Capsule` | 일치 |
| 여백 | 4 / 4 / 4 / 12 | `{1}` `{3}` | `CompartmentBadge.swift:29-30` | `s3` · `s1` | 일치 |
| 간격 | 4 | `{1}` | `CompartmentBadge.swift:18` | `s1` = 4 | 일치 |
| Label · Count 글자 | Round/Label 14/20, `text/category` | 스타일 · 변수 | `CompartmentBadge.swift:20-21` | `DSFont.label`, `Text.category` | 일치 |
| 개수 앞 점 | 원 2×2 `primitive/brown/500`, 간격 4 | `{0_5}` · primitive | `CompartmentBadge.swift:19` | 글자 `" · "` | 차이·낮음 (글자 가운뎃점으로 대신) |
| 셰브런 원 | 24×24, `bg/card-chip`, 여백 4 | 변수 · `{1}` | `CompartmentBadge.swift:26-27` | `DSSize.s6` = 24, `Background.cardChip` | 일치 |
| 셰브런 아이콘 | **16×16** | `{4}` | `CompartmentBadge.swift:24` | **날숫자** `.system(size: 11)` (SF Symbol) | 차이·낮음 (−5) |
| 눌림 | 바탕만 `bg/subtle-pressed` | 변수 | `CompartmentBadge.swift:43` | 전체에 `colorMultiply(subtlePressed)` → 글자·셰브런도 어두워짐 | 차이·낮음 |
| 비활성 | 글자 `text/disabled`, 점·셰브런 투명도 40% | 변수 / **40% 날값** | 없음 | — | 차이·낮음 (지금은 비활성 쓰임 없음) |

### 2-5. Chip `1065:1803` — **진행 중** (`add-ingredient-picks`)

| 속성 | Figma 값 | Figma 변수 | 브랜치 코드 | 결과 |
|---|---|---|---|---|
| 바탕 · 모서리 | `bg/chip`, 9999 | 변수 · `{full}` | `Background.chip`, `Capsule` | 일치 |
| 여백 · 간격 | 4 / 8 / 4 / 8, 간격 2 | `{1}` `{2}` `{0_5}` | `s1` · `s2` · `s0_5` | 일치 |
| 글자 | mr_round Medium 16/20, `text/on-chip` | **글자 스타일 없음** · 색 변수 | `DSFont.body`, `Text.onChip` | 일치 (값) — 디자인 고침: Round/Body 연결 |
| ✕ 아이콘 | 16×16 | `{4}` | 틀 `DSSize.s4`, 심볼 **11pt** | 차이·낮음 (임시 SF Symbol) |

### 2-6. Quantity Bar `1059:1808` + `_Element/Fill` `1088:3769` ↔ `DS/QuantityBar.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | main 코드 | 코드 토큰 = 값 | 브랜치 `compartment-detail` | 결과 |
|---|---|---|---|---|---|---|
| 높이 | 32 | `{8}` | `QuantityBar.swift:81` | `DSSize.s8` = 32 | 같음 | 일치 |
| Track 채움 | `primitive/gray/100` | **primitive** | `QuantityBar.swift:54` | `Background.subtle` (= gray100) | 같음 | 일치 (값) — 디자인 고침: `bg/subtle` 연결 |
| Track 안쪽 그림자 | `primitive/gray/200` 100% · y2 · blur 0 | 색 primitive, **y 날값** | 없음 | — | 없음 | **차이·중간** |
| Fill 색 | `bg/success` · `bg/warning` · `bg/danger` | 변수 | `QuantityBar.swift:18-20` | 같음 | 같음 | 일치 |
| Fill 안쪽 그림자 | green/600 · yellow/600 · red/700, y2 | 색 primitive, **y 날값** | 없음 | — | 없음 | **차이·중간** |
| Fill 폭 | 264 / 170 / 82 (÷322 = 0.82 / 0.528 / 0.255) | 날값 | `QuantityBar.swift:27-29` | 0.82 / 0.53 / 0.25 | 0–100% 값으로 바뀜 | 일치 (±0.6pt) |
| Fill 최소 폭 | — | — | `QuantityBar.swift:52` | `DSSize.s8` = 32 | 같음 | 일치 |
| Fill 여백 | 4 / 4 / 4 / **8** | `{1}` `{2}` | `QuantityBar.swift:65` | 오른쪽 `s1`만, 왼쪽 없음 | 왼쪽 `s2` 추가 | main 차이·낮음 / 브랜치 일치 |
| 글–손잡이 간격 | **4** | `{1}` | `QuantityBar.swift:55` | `s2` = **8** | `s1` = 4 | main 차이·낮음 (+4) / 브랜치 일치 |
| 글자 | Round/Label 14/20, `text/inverse` | 스타일 · 변수 | `QuantityBar.swift:58-59` | 같음 | 같음 | 일치 |
| 손잡이 | 24×24, `primitive/white`, 9999 | `{6}` · primitive · `{full}` | `QuantityBar.swift:61-63` | `DSSize.s6`, `Background.default` (= white) | 같음 | 일치 |

### 2-7. Radio `1130:16357` — **코드 없음**

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 크기 | 20×20 | `{5}` | — |
| Off 테두리 | `border/default`, **1** | 색 변수, **굵기 날값** | 디자인 고침 → `{1}` |
| On 테두리 | `border/selected`, **7** | 색 변수, **굵기 날값** (토큰에 7 없음) | 디자인 고침: 굵기 대신 안쪽 원(6pt)으로 그리기 or 토큰 |
| Disabled 테두리 | `border/default`, **7** | 같음 | 디자인 고침 |
| 모서리 | 9999 | `{full}` | — |

---

## 3. Sheet

### 3-1. Sheet Header `814:1230` ↔ 컴포넌트 없음 — 3곳에서 다시 만듦

| 속성 | Figma 값 | Figma 변수 | `SpaceSheetView` | `AddIngredientView` | `InfoBar` | 결과 |
|---|---|---|---|---|---|---|
| 바탕 | `bg/default` | 변수 | `:64` `Background.default` | `:55` 같음 | `:70` 같음 | 일치 |
| Grabber 높이 · 여백 | 34, 위아래 16 | `{4}` | `SheetHandle.swift:12` `s4` | 같음 | 같음 | 일치 |
| 손잡이 크기 | **45**×2 | 폭 **날값**, 높이 `{0_5}` | `SheetHandle.swift:11` **날숫자** 45 · `DSSize.s0_5` | 같음 | 같음 | 일치 (45는 양쪽 다 날값) |
| 손잡이 색 | **#d9d9d9** | **날값** | `SheetHandle.swift:10` `Primitive.gray300` = #cecece | 같음 | 같음 | 차이·낮음 (11/255 어두움) — 디자인 고침 |
| 손잡이 모서리 | 9999 | `{full}` | `Capsule` | 같음 | 같음 | 일치 |
| Title Row 높이 | 48 | — | `:104` `DSSize.s12` | `:48` 같음 | `:53` 같음 | 일치 |
| Title Row 좌우 여백 | **20** | `{5}` | `:103` `s5` = 20 | `:47` `s3` = **12** | `:52` `s5` | **AddIngredient 차이·중간 (−8)** |
| Title Row 간격 | **8** | `{2}` | `:86` `s2` = 8 | `:39` `s1` = **4** | `:30` `s2` | **AddIngredient 차이·중간 (−4)** |
| 제목 | Round/Title 24/32, `text/primary` | 스타일 · 변수 | `:89-90` | `:42-43` | `:33-34` | 일치 |
| Back / Extra Action | Button/Icon Subtle 28 | 인스턴스 | — | `:40` IconButton **32** | `:43` IconButton **32** | 차이·중간 (2-2와 같은 원인) |
| Actions | Button/Icon Pair 73×28 | `{7}` | `:93` IconPair | — | `:44` IconPair | 일치 |

### 3-2. Button Group `1065:1809` ↔ `AddIngredientView.swift:147-162` (컴포넌트 없음, 다른 브랜치 파일)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 폭 · 높이 | 362×44 | — | 화면 폭 − 좌우 `s5` | — | 일치 |
| 간격 | 8 | `{2}` | `:148` | `s2` = 8 | 일치 |
| Secondary | Button/Text Plain Large, 폭 **115** | 높이 `{11}`, 폭 날값 | `:149-151` | `TextButtonStyle(.plain)`, **날숫자** 115 | 일치 (폭) / 글자색은 2-1 Plain 차이 그대로 |
| Primary | Button/Text Tinted Large, 239 | `{11}` | `:152-156` | `TextButtonStyle(.tinted)` | 일치 / 모서리는 2-1 차이 그대로 |
| 뒤 아이콘 간격 | 4 | `{1}` | `:209` private `TrailingIconLabelStyle` | `s1` = 4 | 일치 |

### 3-3. Ingredient Sheet `1065:2123` ↔ `DS/InfoBar.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 폭 | 362 | — | `SpaceSheetView.swift:193` 좌우 `s5` | 402 − 40 | 일치 |
| 바탕 · 모서리 | `bg/default`, 32 | 변수 · `{8}` | `InfoBar.swift:69-70` | `Background.default`, `DSRadius.s8` = 32 | 일치 |
| 아래 여백 | 24 | `{6}` | `InfoBar.swift:66` | `s6` = 24 | 일치 |
| Content 위 · 좌우 | 12 · 20 | `{3}` · `{5}` | `InfoBar.swift:64-65` | `s3` · `s5` | 일치 |
| Content 간격 | 20 | `{5}` | `InfoBar.swift:55` | `s5` = 20 | 일치 |
| Quantity Bar · 버튼 | 322×32 · 322×44 | — | `InfoBar.swift:57,59-62` | — | 일치 |
| **그림자 색** | **#000000 8%** | **날값** | `InfoBar.swift:71` | `Shadow.neutral` = #cecece **100%** | **차이·중간** |
| **그림자 y** | **0** | **날값** | `InfoBar.swift:71` | `DSSpacing.s1` = **4** | **차이·중간 (+4)** |
| **그림자 흐림** | **16** (→ radius 8) | **날값** | `InfoBar.swift:71` | `DSSpacing.s4` = **16** (→ blur 32) | **차이·중간 (2배)** |
| 부제목(칸 이름) | 없음 | — | `InfoBar.swift:36-40` Round/Label `text/secondary`, 간격 `s0_5` | — | 확인 못 함 ("(임시) 칸 이름 A" 결정 — Figma에 반영 필요) |

---

## 4. Feedback

### 4-1. Toast `814:1173` ↔ `DS/Toast.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | main 코드 | 브랜치 `add-ingredient-picks` | 결과 |
|---|---|---|---|---|---|
| 바탕 | `bg/inverse` | 변수 | `:39` `Background.inverse` | 같음 | 일치 |
| 테두리 | `border/strong` 1 (안쪽) | 색 · `{1}` | **없음** | `Border.strong` · `DSBorderWidth.s1` | main 차이·낮음 / 브랜치 일치 |
| 모서리 | **16** | `{4}` | `:39` **`Capsule`** | `DSRadius.s4` | main **차이·높음** / 브랜치 일치 |
| 여백 | **12 사방** | `{3}` | `:36-38` 왼 `s5`=20 · 오 `s3` · 최소 높이 `s12`=48 | `s3` 사방 | main **차이·높음** (+8 왼쪽) / 브랜치 일치 |
| 간격 (내용–동작) | **8** | `{2}` | `:18` `s3` = **12** | `s2` | main 차이·중간 / 브랜치 일치 |
| 간격 (아이콘–글) | **4** | `{1}` | `:18` `s3` = **12** | `s1` | main 차이·중간 / 브랜치 일치 |
| 아이콘 | **20×20** (`Icon/illust/*` 컬러 그림) | `{5}` | `:21` **날숫자** 16pt 심볼, 색 `Background.accent` | 틀 `DSSize.s5`, 심볼 **17pt** | 차이·낮음 (임시 SF Symbol) |
| 글자 | Round/Body Large 18/28, `text/inverse` | 스타일 · 변수 | `:25-26` | 같음 | 일치 |
| 동작 버튼 | Button/Text Tinted **Small** 49×28, 모서리 8, 테 y2 | `{7}` `{2}` 변수 | `:28-33` 글자만 `Text.accent` 14pt | private `ToastActionStyle` (값 일치) | main **차이·높음** / 브랜치 일치 (단, `TextButtonStyle` 복제) |
| 그림자 | **#000 8% · y8 · blur 14** (→ radius 7) | **날값** | 없음 | `Primitive.black` 0.08 · **radius 3.5** · y `s2` | main 차이·중간 / 브랜치 **차이·낮음 (흐림 절반)** |

### 4-2. Tooltip `1041:1297` (6 variant) — **코드 없음** (식단표 `175:9366`, `657:23199`에서 씀)

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 그림자 | #000 8% · y0 · blur 16 | **날값** | 디자인 고침 (효과 스타일) |
| Arrow 여백 | 좌우 24 | `{6}` | — |
| Arrow 모양 | 16×8, `primitive/gray/900` | **primitive** (`bg/inverse`와 같은 값) | 디자인 고침 → `bg/inverse` |
| Bubble | `bg/inverse`, 모서리 16, 여백 16, 간격 4 | 변수 · `{4}` · `{4}` · `{1}` | — |
| 아이콘 | 24×24 | `{6}` | — |
| 글자 | Round/Body Large 18/28, `text/inverse-subtle` | 스타일 · 변수 | — |

### 4-3. Dialog `1065:1928` ↔ `DS/Dialog.swift`

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 폭 | 320 | 날값 | `Dialog.swift:46` | **날숫자** 320 | 일치 (양쪽 다 날값) |
| 바탕 · 모서리 | `bg/default`, 32 | 변수 · `{8}` | `Dialog.swift:47` | `Background.default`, `DSRadius.s8` | 일치 |
| **위 여백** | **24** | `{6}` | `Dialog.swift:43` | `s8` = **32** | **차이·중간 (+8)** |
| 좌우 여백 | 24 | `{6}` | `Dialog.swift:44` | `s6` = 24 | 일치 |
| **아래 여백** | **24** | `{6}` | `Dialog.swift:45` | `s3` = **12** | **차이·중간 (−12)** |
| **제목–버튼 간격** | **16** | `{4}` | `Dialog.swift:25` | `s6` = **24** | **차이·중간 (+8)** |
| 버튼 간격 | 8 | `{2}` | `Dialog.swift:31` | `s2` = 8 | 일치 |
| 제목 | Round/Headline 20/32, `text/primary` | 스타일 · 변수 | `Dialog.swift:27-28` | 같음 | 일치 |
| Primary / Secondary | Button/Text Tinted / Plain Large | 인스턴스 | `Dialog.swift:38,40` | `TextButtonStyle` | 일치 (모서리·Plain 글자색은 2-1 차이 그대로) |
| 그림자 | #000 8% · y0 · blur 16 | **날값** | 없음 | — | 차이·낮음 |
| 뒤 어둡게 | (컴포넌트 밖) | — | `Dialog.swift:66` | `inverseStrong` **0.4 날숫자** | 확인 못 함 (Figma 토큰 없음) |

---

## 5. Data Display

### 5-1. Tag `1058:1835` — **코드 없음** (List Row/Meal, List Row/Option 안에서 씀)

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 크기 | 58×24 | — | — |
| 여백 · 간격 | 4 / 8 / 4 / 8, 2 | `{1}` `{2}` `{0_5}` | — |
| 모서리 | 9999 | `{full}` | — |
| Neutral 바탕 · 글 | `bg/subtle` · `text/secondary` | 변수 | — |
| **Accent 바탕 · 글** | **`primitive/rose/100` · `primitive/rose/500`** | **primitive** (의미 색 없음) | 디자인 고침: `bg/accent-tint` · `text/accent-rose` 같은 의미 색 |
| 아이콘 | 12×12 | `{3}` | — |
| 글자 | Round/Caption 12/16 | 스타일 | — |

### 5-2. Status Tag `1058:2054` — **진행 중**

| 속성 | Figma 값 | Figma 변수 |
|---|---|---|
| 여백 · 간격 · 모서리 | 4/8/4/8 · 2 · 9999 | `{1}` `{2}` `{0_5}` `{full}` |
| Success / Warning / Danger | `bg/success-subtle`+`text/success` / `bg/warning-subtle`+`text/warning` / `bg/danger-subtle`+`text/danger` | 모두 변수 |
| 아이콘 · 글자 | 12×12 · Round/Caption 12/16 | `{3}` · 스타일 |

→ Figma 쪽은 날값 없음.

### 5-3. Progress Counter `814:1158` — **코드 없음** (Top Bar 안)

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 크기 | 74×40 | 높이 `{10}` | — |
| Track | Filled `primitive/cyan/400` / Ring `primitive/cyan/300`, 9999 | **primitive** | 디자인 고침: `bg/info-strong` · `bg/info` 연결 (같은 값 있음) |
| Knob | 36×36, Filled `primitive/cyan/300` / Ring `bg/default` | `{9}` · primitive/변수 | Filled → `bg/info` |
| Progress Ring | 40×40, `primitive/cyan/500`, 모서리 **9999** | `{10}` · primitive · **모서리 날값** | 디자인 고침 |
| 숫자 | Mono/Label 14/24, `text/inverse` / `text/info` | 스타일 · 변수 | — |

---

## 6. Lists

### 6-1. List Row/Meal `1059:1888` — **코드 없음** (식단표)

| 속성 | Figma 값 | Figma 변수 |
|---|---|---|
| 크기 · 간격 | 346×28, 간격 8 | `{2}` |
| Name | Round/Body Large 18/28, `text/primary` | 스타일 · 변수 |
| Tag | Tag Neutral | 인스턴스 |

→ 날값 없음.

### 6-2. List Row/Shopping `1059:1923` — **코드 없음** (장보기)

| 속성 | Figma 값 | Figma 변수 |
|---|---|---|
| 크기 · 간격 | 362×28, 간격 24 | `{6}` |
| Check `[  ]` / `●` | Mono/Body 12/20, `text/primary` | 스타일 · 변수 |
| Checked 여백 | 위아래 4 | `{1}` |
| Item · Category | Round/Body Large 18/28, `text/primary` | 스타일 · 변수 |

→ 날값 없음.

### 6-3. Ingredient Item `1059:1887` — **진행 중**. 선택 꺾쇠만 `DS/SelectionCorners.swift`와 대조

| 속성 | Figma 값 | Figma 변수 | 코드 | 코드 토큰 = 값 | 결과 |
|---|---|---|---|---|---|
| 카드 여백 · 간격 | 위아래 8, 간격 4 | `{2}` `{1}` | (진행 중) | — | — |
| 그림 칸 | 69×69, 그림 52×52 | 날값 | (진행 중) | — | — |
| Name | Round/Body 16/20, `text/primary` | 스타일 · 변수 | (진행 중) | — | — |
| 꺾쇠 한 변 | **12** | `{3}` | `SelectionCorners.swift:9` | `DSSize.s2` = **8** | **차이·중간 (−4)** |
| 꺾쇠 선 (Selected) | 1, `primitive/rose/400` | `{1}` · primitive | `SelectionCorners.swift:10-11` | `DSBorderWidth.s1`, `Primitive.rose400` | 일치 (둘 다 primitive) |
| 꺾쇠 모서리 (Selected) | 4 | 날값 (mixed) | `SelectionCorners.swift:9` | `DSRadius.s1` = 4 | 일치 |
| 꺾쇠 위치 | 그림 칸(69×69) 모서리 안쪽 | — | `SelectionCorners.swift:12` | 셀 바깥 `-s1` = 4 | 확인 못 함 (셀 크기가 재료마다 달라 기준이 다름 — `513:189` 스펙 확인 필요) |
| 숨김 상태 값 | 선 2 · 모서리 8 (Default에서 숨김) | `{2}` | — | — | 참고 (안 보이는 값) |

### 6-4. Selectable Card `1091:5303` ↔ `DS/IngredientSelectCard.swift` (다른 브랜치 수정 중)

| 속성 | Figma 값 | Figma 변수 | main 코드 | 브랜치 `add-ingredient-picks` | 결과 |
|---|---|---|---|---|---|
| 크기 | 60×90 | 날값 | `:44-45` 날숫자 60 · 90 | 같음 | 일치 (양쪽 다 날값) |
| 위아래 여백 | 4 | `{1}` | 없음 | `s1` | main 차이·낮음 / 브랜치 일치 |
| 그림–이름 간격 | **2** | `{0_5}` | `:25` `s1` = **4** | `s0_5` | main 차이·낮음 / 브랜치 일치 |
| 모서리 | **8** (카드 전체) | `{2}` | `:28-29` `DSRadius.s3` = **12** (그림 칸만) | `DSRadius.s2` (카드 전체) | main **차이·높음** / 브랜치 일치 |
| 테두리 굵기 | **1** | `{1}` | `:29` `DSBorderWidth.s2` = **2** | `s1` | main **차이·높음** / 브랜치 일치 |
| 테두리 색 | `border/selected` · `border/added` | 변수 | `:74-75` 같음 | 같음 | 일치 |
| 선택 바탕 | **없음** | — | `:66-67` `accentSubtle` · `Primitive.cyan100` | 없음 | main **차이·높음** / 브랜치 일치 |
| 그림 칸 | 60×60, 여백 4 → 그림 52 (선택 시 58 → 50) | `{1}` | `:26-27` 날숫자 52 · 60 | 같음 | 일치 (선택 시 2pt 줄어듦은 미반영 — 차이·낮음) |
| 이름 | mr_round Medium 16/20, `text/primary` | **글자 스타일 없음** · 변수 | `:33-34` `DSFont.body` | 같음 | 일치 (값) — 디자인 고침: Round/Body 연결 |
| Added 이름 투명도 | 40% | **날값** | `:43` 0.4 (그림+이름 전체) | 같음 | 일치 (값) |
| Check 점 | 12×12, `border/selected`/`added`, 모서리 **9999 날값**, 체크선 `icon/inverse` **0.75 날값** | 일부 날값 | 없음 | `CheckBadge` 12 | main 차이·중간 / 브랜치 일치 |

### 6-5. List Row/Option `1130:16576` — **코드 없음** (칸 옮기기 시트용)

| 속성 | Figma 값 | Figma 변수 | 결과 |
|---|---|---|---|
| 크기 · 여백 · 간격 | 322×40, 좌우 4, 간격 8 | `{10}` `{none}` `{1}` `{2}` | — |
| Branch 선 | `primitive/gray/200`, **1** | **primitive · 굵기 날값** | 디자인 고침 → `border/default` · `{1}` |
| Compartment | Round/Body Large 18/28 | 스타일 | — |
| Current Tag · Radio | 인스턴스 | — | — |

### 6-6. List Row/Group Header `1130:16391` — **코드 없음**

| 속성 | Figma 값 | Figma 변수 |
|---|---|---|
| 크기 · 여백 · 간격 | 322×44, 위아래 8, 간격 8 | `{2}` `{none}` |
| 아이콘 | 24×24 | 날값 (인스턴스 크기) |
| Category | Round/Body Large 18/28, `text/primary` | 스타일 · 변수 |
| Chevron | Button/Icon Plain 28 | 인스턴스 |

---

## 7. Stationery — **코드 없음** (식단표 · 장보기 미구현)

| 컴포넌트 | 크기 | 쓰는 곳 | 변수 연결 | 날값 |
|---|---|---|---|---|
| Stationery/Pencil `1262:18380` | 80×100, 안 그림 −150° 회전 | 식단표 10화면 + 장보기 4화면 (총 14) | 채움 7/9 (primitive red/200 · blue/900 · gray/300 · green/600 · black) | `Vector 101`·`Rectangle 171` **#d9d9d9** (`1262:18378`, `1262:18379`) |
| Stationery/Eraser `1262:18548` | 80×48, −15° | 식단표 10화면 | 채움 6/11 (gray/200 · rose/300 · red/500 · brown/500) | 점 무늬 Vector 4개 + Union **#000000** (`1262:18542`–`18546`), 모서리 **5.5** |
| Stationery/Correction Tape `1262:18690` | 100×64, 106° | 장보기 5화면 | 채움 7/9 (green/600 · blue/900 · rose/300 · white) | **#eaeaea** (숨김), **#eaeaea 50% + 배경 흐림 2** (`1262:18689`) |

- 그림(일러스트) 성격이라 primitive를 쓴 건 괜찮아요. 날값 색만 연결하면 돼요 (#d9d9d9 → `gray/300` 또는 `gray/200`, #000000 → `primitive/black`, #eaeaea → `gray/200`).
- 코드: `App/Features/Kitchen/RootView.swift:20-23`에서 식단표·장보기 탭이 `ComingSoonView`(`KitchenMainView.swift:107`)라 Stationery를 쓰는 화면이 아직 없어요. 다른 브랜치에도 없어요. → **확인 못 함 (미구현)**. 구현할 때 에셋(PDF) 내보내기 + 각도는 Figma 회전값 그대로.

---

## 8. 식단표 · 장보기 화면 (Screen 페이지 `0:1`)

### 8-1. 화면 목록과 쓰는 컴포넌트

| 화면 | 노드 | Top Bar | Tab Bar | List Row | Stationery | 기타 |
|---|---|---|---|---|---|---|
| 식단표/메인/식단추가 | `175:9366` | Meal Plan | Meal Plan | Meal ×13 | Pencil · Eraser | Tooltip |
| 식단표/메인/식단추가 | `663:25902` | ✓ | ✓ | Meal ×12 | Pencil · Eraser | Toast |
| 식단표/메인/식단추가_완료 | `657:22242` | ✓ | ✓ | Meal ×13 | Pencil · Eraser | — |
| 식단표/메인/식단추가_모두완료 | `657:22603` | ✓ | ✓ | Meal ×13 | Pencil · Eraser | 줄긋기 벡터 13개 |
| 식단표/메인/빈화면_툴팁 | `657:23199` | ✓ | ✓ | — | Pencil · Eraser | Tooltip, Keyboard |
| 식단표/메인/빈화면_키보드 | `657:24662` | ✓ | ✓ | — | Pencil · Eraser | Keyboard |
| 식단표/메인/빈화면 | `657:25264` | ✓ | ✓ | — | Pencil · Eraser | — |
| 식단표/메인/빈화면_연필 | `657:25540` | ✓ | ✓ | — | Pencil · Eraser | — |
| 식단표/메인/빈화면_연필_손뗌 | `736:37985` | ✓ | ✓ | — | Pencil · Eraser | **Toast가 인스턴스가 아닌 프레임** (`736:38185`) |
| 식단표/메인/식단입력중 | `657:24954` | ✓ | ✓ | — | Pencil · Eraser | Keyboard, Liquid Glass |
| 식단표/재료추가 | `241:11788` | — | ✓ | — | — | 종이 장식·접시 카드 등 **모두 날 프레임** |
| 장보기/메인/항목추가 | `175:9463`, `736:37515` | Shopping | Shopping | Shopping ×7 | Correction Tape · Pencil | — |
| 장보기/메인/항목추가 | `736:37752` | ✓ | ✓ | Shopping ×6 | Correction Tape | Toast |
| 장보기/메인/빈화면 | `285:16126`, `736:37244` | ✓ | ✓ | — | Correction Tape · Pencil | Keyboard (`285:16126`) |

코드: 두 탭 모두 `ComingSoonView` (`RootView.swift:20-23`). 데이터 모델 `ShoppingItem`(`App/Model/KitchenModels.swift:96`)과 `moveToShoppingList`만 있어요. → 화면 단위 대조는 **확인 못 함 (미구현)**.

### 8-2. 화면 안 날값 (컴포넌트가 아닌 레이어) — 구현 전에 정리하면 좋은 것

| 화면 · 노드 | 속성 | Figma 값 | 변수 | 결과 · 추천 |
|---|---|---|---|---|
| 모든 식단표·장보기 화면 프레임 | 바탕 | `primitive/white` | primitive | 디자인 고침 → `bg/default` |
| 식단표 `657:22603` › Background › Column | 줄 간격 | **44** | **날값** | 디자인 고침 → `Size/11` 또는 새 `Spacing` (공책 줄 간격 상수) |
| 〃 › Vector 104–127 (공책 줄 24개) | 선 | `primitive/cyan/200`, 굵기 첫 줄 **2**·나머지 **1** | 색 primitive, **굵기 날값** | 디자인 고침 → `border/info`(= cyan/200) · `{1}` `{2}` |
| 〃 › Vector 150 (왼쪽 여백선) | 선 | `primitive/cyan/200` 1 | 〃 | 〃 |
| 〃 › Meal List | 여백 · 간격 | 20 / 24 / 20 / 32, 16 | `{5}` `{6}` `{8}` `{4}` | 일치 (변수 연결 잘 됨) |
| 〃 › Pencil Strike (줄긋기 13개) | 선 | **#000000** 2 (12개) / `primitive/black` 3 (1개) | **날값** 12개 | 디자인 고침 → `border/strong` · 굵기 통일 |
| 장보기 `175:9463` › Shopping Sheet | 여백 · 간격 | 12 / 20 / 40 / 20, 12 | `{3}` `{5}` `{10}` `{3}` | 일치 |
| 〃 › Divider ×6 | 선 | `primitive/black` 1 | primitive · **굵기 날값** | 디자인 고침 → `border/strong` · `{1}` |
| 〃 › `WEEK : …` | 글자 | Mono/Body, `text/primary` | 스타일 · 변수 | 일치 |
| 〃 › List Header / Row / Shopping List / Weekly Note / Row | 간격 | **24 / 4 / 4 / 16 / 8** | **날값 5곳** | 디자인 고침 → `{6}` `{1}` `{1}` `{4}` `{2}` |
| 〃 › `-----` 점선 글자 ×2 | 글자 | **SF Mono 12** | **글자 스타일 없음** | 디자인 고침 → Mono/Body (IBM Plex Mono) 또는 선으로 |
| 〃 › ASCII Art ×2 | 글자 · 색 | **IBM Plex Mono 6 / SF Mono 6**, `primitive/black` / **#000000** | **날값** | 그림 성격 → 에셋으로 내보내기 추천 |
| 〃 › Doodle (벡터 35개) | 선 | **#000000 0.5** | **날값** | 그림 성격 → 에셋 |
| 식단표/재료추가 `241:11788` › Paper Deco ×3 | 채움 · 모서리 | `primitive/amber/100` · `bg/subtle`, 12 | primitive/변수 · `{3}` | 그림 성격 |
| 〃 › 줄 간격 | 간격 | **18 / 24 / 36** | **날값** (18은 4단위 아님) | 그림 성격 → 에셋 추천 |
| 〃 › 선 | 선 | `primitive/red/500` · `cyan/300`, **0.5 / 1** | 굵기 날값 | 〃 |
| 〃 › Union (깃발) | 효과 · 선 | 그림자 **#000 16% y1 blur0**, 선 **#ffffff 3** | **날값** | 〃 |
| 〃 › Dish Card `254:13972` | 채움 · 모서리 | `bg/accent`, 16 | 변수 · `{4}` | 일치 |
| 식단표 `736:37985` › Toast `736:38185` | 컴포넌트 | **인스턴스 아님 (떼어 낸 프레임)** | — | 디자인 고침: Toast 인스턴스로 바꾸기 |

---

## 9. 집계

### 9-1. 컴포넌트별 개수 (코드 대조 = main 기준)

| 컴포넌트 | 대조한 속성 | 일치 | 코드 차이 (높음/중간/낮음) | Figma 날값 | 코드 날숫자 (값은 맞음) | 비고 |
|---|---|---|---|---|---|---|
| Tab Bar + Tab Item | 18 | 17 | 0/0/1 | 5 (여백 25×3, 겹침 −8, 유리 채움 3) | 1 (52) | |
| Top Bar | — | — | — | 4 (채움, 간격 59, 간격 8, Date 글자) | — | 코드 없음 |
| Segment Tabs | 13 | 9 | 0/0/4 | 4 (#1f1f1f×2, #8b8b8b, #efefef) | 1 (39) | 다른 브랜치 |
| Category Nav Item | 10 | 9 | 0/0/1 | 1 (글자 스타일) | 2 (87, 34) | 다른 브랜치 |
| Category Nav | 5 | 5 | 0/0/0 | 1 (선 굵기) | 1 (120) | 다른 브랜치 파일 |
| Button/Text | 18 | 5 | 0/8/2 (+확인 못 함 3) | 0 (테 y는 효과값) | 0 | |
| Button/Icon | 11 | 4 | 0/5/2 | 1 (비활성 40%) | 2 (16pt, 0.6) | |
| Button/Icon Pair | 6 | 3 | 0/1/2 | 0 | 1 (15pt) | |
| Button/Link | 10 | 6 | 0/0/4 | 1 (40%) | 1 (11pt) | |
| Chip | 4 | 3 | 0/0/1 | 1 (글자 스타일) | 1 (11pt) | 진행 중 |
| Quantity Bar | 11 | 7 | 0/2/2 | 2 (안쪽 그림자 y) | 0 | 다른 브랜치 (브랜치에서 2개 해결) |
| Radio | — | — | — | 3 (선 굵기 1·7·7) | — | 코드 없음 |
| Sheet Header (3벌) | 11 | 7 | 0/3/1 | 2 (#d9d9d9, 폭 45) | 1 (45) | AddIngredient 2개 |
| Button Group | 5 | 5 | 0/0/0 | 1 (폭 115) | 1 (115) | 다른 브랜치 파일 |
| Ingredient Sheet | 10 | 6 | 0/3/0 (+확인 못 함 1) | 1 (그림자) | 0 | 다른 브랜치 |
| Toast | 10 | 2 | 3/3/2 (브랜치: 0/0/2) | 1 (그림자) | 1 (16pt) | 다른 브랜치 |
| Tooltip | — | — | — | 2 (그림자, Arrow primitive) | — | 코드 없음 |
| Dialog | 11 | 6 | 0/3/1 (+확인 못 함 1) | 2 (폭, 그림자) | 2 (320, 0.4) | |
| Tag | — | — | — | 2 (Accent primitive) | — | 코드 없음 |
| Status Tag | — | — | — | 0 | — | 진행 중 |
| Progress Counter | — | — | — | 4 (primitive 3, 모서리) | — | 코드 없음 |
| List Row/Meal · Shopping · Group Header | — | — | — | 0 | — | 코드 없음 |
| List Row/Option | — | — | — | 2 (선 primitive · 굵기) | — | 코드 없음 |
| Ingredient Item (꺾쇠) | 4 | 2 | 0/1/0 (+확인 못 함 1) | 1 (모서리 mixed) | 0 | 진행 중 |
| Selectable Card | 11 | 4 | 3/1/3 (브랜치: 0/0/1) | 4 (글자 스타일, 40%, Check 모서리·선) | 2 (60, 90) | 다른 브랜치 |
| Stationery ×3 | — | — | — | 10 (#d9d9d9×2, #000×5, #eaeaea×2, 모서리 5.5) | — | 코드 없음 |

### 9-2. 합계

| 항목 | 개수 |
|---|---|
| 코드와 대조한 속성 | 168 |
| 일치 | 100 |
| 코드 차이 — 높음 | 6 (Toast 3 · Selectable Card 3, **둘 다 브랜치에서 해결됨**) |
| 코드 차이 — 중간 | 30 |
| 코드 차이 — 낮음 | 26 |
| 확인 못 함 | 6 |
| Figma 날값 (컴포넌트 안) | 55 (그중 Stationery 10) |
| Figma 날값 (식단표·장보기 화면 레이어) | 18줄 (8-2 표) |
| 코드 날숫자 | 17 (값이 Figma와 같은 고정 크기 87·34·39·45·52·60·90·115·120·320 + 심볼 크기·투명도) |

- **토큰 값 자체(tokens.json ↔ DS*.swift)는 0 차이**예요. 차이는 모두 "코드가 다른 토큰을 고름" 또는 "Figma가 변수를 안 씀"이에요.
- 가장 큰 원인 세 가지: ① `TextButtonStyle` · `IconButton` 하나씩이 여러 화면에 퍼짐 (모서리 16, Plain 글자색, 32pt, 흐림 눌림), ② 효과 스타일이 없어 그림자가 제각각, ③ Figma 글자 스타일·색 변수가 빠진 레이어.

---

## 10. 고칠 목록 (파일별)

### A. 지금 고쳐도 되는 파일 (다른 브랜치와 안 겹침)

| 순서 | 파일 | 고칠 것 | 근거 |
|---|---|---|---|
| 1 | `DS/TextButtonStyle.swift` | `:23,26` `DSRadius.s4`→`s3` (16→12) · `:37` Plain `Text.secondary`→`Text.primary` · `:36` Plain 비활성 `Text.disabled`→`Text.onDisabled` · Plain 눌림 바탕 `Background.subtlePressed` · `:24` Tinted 비활성 테 `Background.disabled`→`Shadow.neutral` · `Kind.filled` + `Size` (Medium 40/`body`/여백 8·16, Small 28/`label`/여백 4·8/모서리 8/테 y2) | 2-1 |
| 2 | `DS/IconButton.swift` | `:24` `DSSize.s8`→`s7` (32→28) · `:22` 아이콘 20pt (`DSSize.s5`) · `:64` Pair 아이콘 20pt · `:66` Pair 칸을 28 + 구분선 여백 8로 (아이콘 위치 4pt) · `IconButtonStyle`로 눌림 `Background.subtlePressed`, 비활성 아이콘 40% · `Style.accent` (40, 여백 12, 아이콘 16) | 2-2, 2-3 |
| 3 | `DS/Dialog.swift` | `:43` 위 `s8`→`s6` · `:45` 아래 `s3`→`s6` · `:25` 간격 `s6`→`s4` · 그림자 (검정 8%, radius 8, y0) | 4-3 |
| 4 | `DS/CompartmentBadge.swift` | `:24` 셰브런 16pt (`DSSize.s4`) · `:43` 눌림을 바탕만 (`Background.subtlePressed`) · 비활성 상태 · 개수 앞 점을 2×2 원 (`DSSize.s0_5`) | 2-4 |
| 5 | `DS/SelectionCorners.swift` | `:9` 꺾쇠 한 변 `DSSize.s2`→`s3` (8→12) — 위치 기준은 PM 확인 후 | 6-3 |
| 6 | `DS/SheetHandle.swift` | Figma에서 #d9d9d9가 변수로 정해진 뒤 그 토큰으로 (지금 `gray300`) | 3-1 |
| 7 | 새 파일 `DS/SheetHeader.swift`, `DS/ButtonGroup.swift`, `DS/CategoryNav.swift`, `DS/Tag.swift`, `DS/Tooltip.swift` | 위 표 값 그대로 + `#Preview`. 화면에는 아직 붙이지 않기 | 3-1, 3-2, 1-6, 5-1, 4-2 |
| 8 | `tools/gen_tokens.py` (+ 새 `DS/../Tokens/DSShadow.swift` 생성) | B-1 효과 스타일이 생긴 뒤 `Effects` → `DSShadow`. 그다음 `TabBar.swift:144`, `KitchenMainView.swift:101`, `Dialog.swift` 그림자를 토큰으로 | 9-2 ② |

⚠ 1·2번은 InfoBar · Dialog · 재료 추가 · 공간 시트 화면 모습이 함께 바뀌어요. 다른 브랜치 머지 후 디자인 QA 스크린샷을 다시 찍어요.

### B. Figma (디자인 고침, 코드 파일과 무관)

| 순서 | 노드 | 고칠 것 |
|---|---|---|
| 1 | 효과 스타일 새로 | `Shadow/Float` (#000 8%, y0, blur 16: Ingredient Sheet · Dialog · Tooltip) · `Shadow/Toast` (#000 8%, y8, blur 14) · `Shadow/Bar` (#000 12%, y8, blur 40) + 색 변수 `shadow/ambient`(검정 알파) · `bg/dim`(검정 40%) |
| 2 | Segment Tabs `1036:1419` · `1031:1366` | #1f1f1f→`text/primary` · #8b8b8b→`text/tertiary` · 밑줄 #1f1f1f→`border/strong` · #efefef→`border/default` |
| 3 | Sheet Header `814:1230` › Rectangle 636 | #d9d9d9→`primitive/gray/300` (또는 새 `border/handle`) |
| 4 | 글자 스타일 연결 | Category Nav Item Label (18/26→Body Large 18/28), Chip Label, Selectable Card Name (→Round/Body), Top Bar `Date.` (SF Mono 10 → 정할 것) |
| 5 | 4단위 · 날값 정리 | Tab Bar 여백 25→24 · Top Bar 간격 59 · Progress 간격 8→`{2}` · Category Nav 선 굵기 `{1}` · Radio 선 1/7 · List Row/Option 선 `{1}` |
| 6 | primitive → 의미 색 | Quantity Bar Track `gray/100`→`bg/subtle` · Tag Accent `rose/100`·`rose/500` · Progress Counter cyan 3개 → `bg/info*` · Tooltip Arrow `gray/900`→`bg/inverse` · List Row/Option 선 `gray/200`→`border/default` |
| 7 | Stationery 3종 | #d9d9d9 ×2, #000000 ×5, #eaeaea ×2 변수 연결, 모서리 5.5 |
| 8 | 식단표 · 장보기 화면 | 화면 바탕 `bg/default` · 공책 줄 `border/info` + 굵기 변수 · 줄긋기 #000 12개 → `border/strong` · 장보기 간격 날값 5곳 · `-----` 글자 스타일 · `736:38185` Toast 프레임 → 인스턴스 |
| 9 | Ingredient Sheet | 부제목(칸 이름) 줄 반영 여부 — 코드에 이미 있음 (`InfoBar.swift:36-40`) |

### C. 다른 브랜치 머지 뒤 (지금 손대지 않기)

| 파일 | 고칠 것 | 근거 |
|---|---|---|
| `DS/Toast.swift` | 브랜치에서 대부분 해결됨. 남은 것: 그림자 radius 3.5→**7** (Figma blur 14 ÷ 2), private `ToastActionStyle`을 `TextButtonStyle(.tinted, size: .small)`로 (A-1 뒤) | 4-1 |
| `DS/IngredientSelectCard.swift` | 브랜치에서 해결됨. 남은 것: 선택 시 그림 칸 58/그림 50 (−2pt, 낮음) | 6-4 |
| `DS/QuantityBar.swift` | 안쪽 그림자 2개 (Track `gray200` y2, Fill 단계색 green600·yellow600·red700 y2) | 2-6 |
| `DS/InfoBar.swift` | 그림자 → `Shadow/Float` (검정 8%, radius 8, y0) · 제목 줄 → `SheetHeader` | 3-3 |
| `DS/SpaceTabBar.swift` | 밑줄 `Text.primary`→`Border.strong` (B-2 뒤) | 1-4 |
| `DS/CategoryNavItem.swift` | 코드 수정 없음 (Figma 글자 스타일만) | 1-5 |
| `DS/Chip.swift` | ✕ 아이콘 16pt 에셋 (임시 SF Symbol 11pt) | 2-5 |
| `App/Features/AddIngredient/AddIngredientView.swift` | 제목 줄 → `SheetHeader` (좌우 12→20, 간격 4→8 해결) · 아래 → `ButtonGroup` · 왼쪽 → `CategoryNav` · `:129` `padding(.bottom, 102)` 없애기 | 3-1, 3-2, 1-6 |
| `App/Features/Space/SpaceSheetView.swift` | 제목 줄 → `SheetHeader` (값은 이미 일치) | 3-1 |
| 칸 상세 새 파일들 (`compartment-detail`) | 이 표 값 기준으로 디자인 QA 때 다시 확인 | — |

### D. 식단표 · 장보기 구현 때

- 먼저 필요한 컴포넌트: Top Bar · Progress Counter · List Row/Meal · List Row/Shopping · Tag · Tooltip · Button/Icon Accent · Stationery 3종 (에셋).
- B-7 · B-8을 먼저 끝내면 날값 없이 토큰만으로 만들 수 있어요.
