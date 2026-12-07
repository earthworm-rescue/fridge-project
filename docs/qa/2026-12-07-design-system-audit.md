# 디자인 시스템 점검 — 컴포넌트 · 토큰 (2026-12-07)

- 질문: "디자인 내가 컴포넌트로 지정해놓은 것들 컴포넌트로 잘 하고있지? 디자인 토큰도"
- 범위: Figma `0s8y4JNETDm7n1e9FcVXyF` Component 페이지 `44:2378` (UI `814:1011`, Illustration `1091:5267`) · 변수 · 텍스트/효과 스타일 ↔ `main`(470785d) 작업 트리의 `Packages/DesignSystem`, `App/**`
- 읽기만 했어요. Figma · 코드 · 기존 문서는 고치지 않았어요. 빌드 · 시뮬레이터는 쓰지 않았어요.
- 표시: **일치** / **차이(높음·중간·낮음)** / **확인 못 함**. 추천은 **코드 고침** 또는 **디자인 고침**.
- Chip · Ingredient Item · Status Tag는 다른 브랜치에서 만드는 중이라 **진행 중**으로 표시해요.

## 한눈에

| 항목 | 결과 |
|---|---|
| UI 컴포넌트 (33개, 하위 `_Element` 포함) | 코드에 있는 것 13개 · 진행 중 3개 · 아직 없음 17개 (대부분 식단표·장보기 화면이 아직 없어서) |
| 컴포넌트를 쓰지 않고 화면에서 다시 만든 곳 | **Sheet Header 3곳**, Button Group 1곳, Category Nav 1곳 |
| 변수 → `tokens.json` → `DS*.swift` | 색 159 · Radius 10 · Spacing 11 · Size 20 · Border Width 2 **모두 이름·값 일치** |
| 텍스트 스타일 ↔ `DSFont` | 8개 모두 일치 |
| 효과 스타일 (그림자 · 흐림) | Figma에 **효과 스타일이 0개**. 그림자는 컴포넌트마다 날값이라 토큰으로 못 옴 → 코드도 제각각 |
| Figma 컴포넌트 안 날값 | 글자 스타일 없는 텍스트 4곳, 변수 없는 색 6곳, 4단위가 아닌 간격 2곳 |

---

## 1. 컴포넌트

### 1-1. UI 섹션 ↔ `DesignSystem/Components`

열: 이름 매핑 · variant→`enum` · 눌림/비활성→`ButtonStyle` · Slot→`@ViewBuilder` · `#Preview`

#### Navigation

| Figma | 코드 | 이름 | variant → enum | 눌림·비활성 | Slot | Preview | 결과 | 추천 |
|---|---|---|---|---|---|---|---|---|
| Tab Bar `814:1131` (Tab=Kitchen/Meal Plan/Shopping) | `TabBar.swift` `TabBar<ID>` | 일치 | 탭은 제네릭 `ID`로 받음 (enum 대신, 괜찮음) | `TabPressStyle` | — | 2개 | **일치** | — |
| Tab Bar/_Element/Tab Item `1031:1156` (State On/Off) | `TabBarItem` + private `TabIcon` | 일치 | On/Off = 선택 알약 위치 | `TabPressStyle` | — | (Tab Bar에 포함) | **일치** | — |
| Top Bar `814:1326` (Screen=Meal Plan/Shopping) | 없음 | — | — | — | — | — | **아직 없음** (화면 미구현) | 식단표·장보기 때 코드 고침 |
| Segment Tabs `1036:1419` + Underline Tab Item `1031:1366` | `SpaceTabBar.swift` `SpaceTabBar` · `SegmentTabItem` | **다름** (`SpaceTabBar` ↔ `Segment Tabs`) | State → `Bool` (2값이라 괜찮음) | `.plain` | Icon swap → `ItemIcon` | 4개 | **차이 낮음** (이름) | 코드 고침: `SegmentTabs`로 이름 맞추기 (진행 중 파일이라 나중에) |
| Category Nav Item `1031:1476` (State, Dot, Icon) | `CategoryNavItem.swift` | 일치 | State → `isSelected` | `PressDimStyle` | Icon → `ItemIcon` | 3개 | **차이 낮음** — `Dot` 속성 없음(문서상 1차 제외) | 진행 중 파일. 나중에 `showsDot` 추가 |
| Category Nav `1087:3709` | 없음 — `AddIngredientView.swift:80-96`에서 다시 만듦 | — | — | — | — | — | **차이 중간** | 코드 고침: `CategoryNav` 컴포넌트로 빼기 (AddIngredientView가 다른 브랜치라 새 파일만 먼저) |

#### Buttons & Controls

| Figma | 코드 | 이름 | variant → enum | 눌림·비활성 | Slot | Preview | 결과 | 추천 |
|---|---|---|---|---|---|---|---|---|
| Button/Text `1045:1590` — Style Tinted/Plain/**Filled** × Size Large/**Medium/Small** × State | `TextButtonStyle.swift` `Kind { tinted, plain }` | 비슷 (`TextButtonStyle`) | **Filled 없음, Size 없음** (Large만) | `ButtonStyle` 맞음 | Leading/Trailing icon → `Label` (뒤 아이콘은 `AddIngredientView.swift:207` private `TrailingIconLabelStyle`) | 1개 | **차이 높음** — 아래 1-3 값 차이 | 코드 고침: `Kind`에 `.filled`, `Size` enum 추가, 뒤 아이콘 스타일을 DS로 |
| Button/Icon `1032:1331` — Style Subtle/**Accent**/Plain × State | `IconButton.swift` `Style { subtle, plain }` | 비슷 | **Accent 없음** | **눌림을 흐림(`PressDimStyle` 0.6)으로 그림** — Figma는 바탕 `bg/subtle-pressed`, 비활성은 아이콘 40% | Icon swap → `systemName`만 | 1개 | **차이 높음** | 코드 고침: `IconButtonStyle`(눌림 바탕색 · 비활성 40%) + `.accent` |
| Button/Icon Pair `1032:1332` | `IconPair` + `IconPairLabel` | 일치 | — | `PressDimStyle` | Button A/B → `@ViewBuilder leading/trailing` | 1개 | **일치** (폭 36+1+36=73 맞음) | — |
| Button/Link `1063:1847` — Label, Count, Show count, State | `CompartmentBadge.swift` | **다름** (`CompartmentBadge` ↔ `Button/Link`) | State Disabled 없음 | private `BadgeStyle` (colorMultiply — 글자까지 어두워짐) | Count가 문자열 `"이름 · 개수"`로 합쳐짐 (Figma는 Label · Dot 2×2 · Count 따로) | 1개 | **차이 중간** | 코드 고침: 이름 `LinkButton`(또는 별칭), 눌림 바탕만 `bg/subtle-pressed`, 비활성 추가 |
| Chip `1065:1803` | — | — | — | — | — | — | **진행 중** | — |
| Quantity Bar `1059:1808` + `_Element/Fill` `1088:3769` | `QuantityBar.swift` + `QuantityLevel` enum | 일치 | Level → `QuantityLevel` | 끌기 제스처 | Fill Slot → 안에서 그림 (괜찮음) | 1개 | **차이 중간** — 안쪽 그림자 없음 (1-3) | 진행 중 파일. 나중에 코드 고침 |
| Radio `1130:16357` (Off/On/Disabled) | 없음 | — | — | — | — | — | **아직 없음** (칸 옮기기가 지금은 시스템 `Menu`) | 칸 옮기기 시트 때 코드 고침 |

#### Sheet

| Figma | 코드 | 결과 | 추천 |
|---|---|---|---|
| Sheet Header `814:1230` (Title, Show back, Show extra action, Actions, Show title row) | **컴포넌트 없음.** `SheetHandle.swift`가 Grabber만 맡고, 제목 줄은 3곳에서 다시 만듦: `SpaceSheetView.swift:83-106`, `AddIngredientView.swift:37-48`, `InfoBar.swift:29-53` | **차이 높음** — 3벌이 이미 다름: AddIngredient는 좌우 여백 `DSSpacing.s3`(12)·간격 `s1`(4), Figma Title Row는 좌우 20·간격 8 (`SpaceSheetView`·`InfoBar`는 20·8로 맞음) | 코드 고침: `SheetHeader` 새 파일 (`showsBack`, `title`, `@ViewBuilder actions`) — 붙이는 건 다른 브랜치 머지 뒤 |
| Button Group `1065:1809` (Show secondary) | 없음 — `AddIngredientView.swift:147-162`에서 다시 만듦 (보조 폭 115 하드코딩) | **차이 중간** | 코드 고침: `ButtonGroup` 새 파일 |
| Ingredient Sheet `1065:2123` | `InfoBar.swift` `InfoBar` | **차이 중간** — 이름 다름, 그림자 다름 (1-3). 여백(위 12·좌우 20·아래 24·간격 20)·모서리 32는 일치 | 진행 중 파일. 나중에 그림자만 코드 고침 |

#### Feedback

| Figma | 코드 | 결과 | 추천 |
|---|---|---|---|
| Toast `814:1173` (Message, Icon, Show action) | `Toast.swift` | **차이 높음** — 모양·여백·동작 버튼·그림자 모두 다름 (1-3) | 진행 중 파일 → 머지 뒤 코드 고침 |
| Tooltip `1041:1297` (Arrow Side × Position) | 없음 | **아직 없음** | 쓰는 화면 생길 때 코드 고침 |
| Dialog `1065:1928` (Title, Show secondary) | `Dialog.swift` `Dialog` + `DialogOverlay` | **차이 중간** — 여백·간격·그림자 다름 (1-3). `Show secondary`가 코드에선 필수 인자 | 코드 고침 (다른 브랜치 안 건드림) |

#### Data Display

| Figma | 코드 | 결과 | 추천 |
|---|---|---|---|
| Tag `1058:1835` (Style Neutral/Accent) | 없음 | **아직 없음** — List Row/Option의 `Current Tag`, List Row/Meal이 씀 | Status Tag와 같이 `Tag` 만들기 (코드 고침) |
| Status Tag `1058:2054` | — | **진행 중** | — |
| Progress Counter `814:1158` | 없음 | **아직 없음** (Top Bar 안) | 식단표 때 |

#### Lists

| Figma | 코드 | 결과 | 추천 |
|---|---|---|---|
| List Row/Meal `1059:1888`, List Row/Shopping `1059:1923` | 없음 | **아직 없음** (화면 미구현) | — |
| Ingredient Item `1059:1887` | — | **진행 중** | — |
| Selectable Card `1091:5303` (State Default/Selected/Added, Illustration Slot) | `IngredientSelectCard.swift` `State` enum | **차이 높음** — 이름 다름, Illustration Slot이 `@ViewBuilder`가 아니라 `assetName`·`cell` 인자, 선택 테두리 위치·굵기·모서리 다름 (1-3) | 진행 중 파일 → 머지 뒤 코드 고침 |
| List Row/Option `1130:16576`, List Row/Group Header `1130:16391` | 없음 | **아직 없음** (칸 옮기기 시트용) | — |

#### Stationery

| Figma | 코드 | 결과 | 추천 |
|---|---|---|---|
| Stationery/Pencil `1262:18380`, Eraser `1262:18548`, Correction Tape `1262:18690` | 없음 (코드·에셋 검색 결과 없음) | **확인 못 함** — 어디에 쓰는지 기획 문서에 없음 | PM 확인 |

### 1-2. 코드에만 있고 Figma 컴포넌트가 아닌 것

| 코드 | Figma 쪽 | 결과 | 추천 |
|---|---|---|---|
| `CompartmentCard.swift` (주석: `Category Card`) | `Category Card` `1177:23335` 등 — Screen 페이지의 **그냥 프레임** | **차이 중간** — 화면마다 복사본 | 디자인 고침: `Category Card`를 컴포넌트로 (Shelf = Slot) |
| `SelectionCorners.swift` (주석: `Selected Item`) | `Selected Item` `1177:23341` — 그냥 프레임 | **차이 낮음** | 디자인 고침: 컴포넌트로 |
| `SheetHandle.swift` | Sheet Header 안 `Grabber` | **일치** (부분 컴포넌트) | — |
| `ShelfLayout.swift`, `IngredientIllustration.swift`, `ItemIcon.swift`, `PressDimStyle`, `DialogOverlay` | 레이아웃·도우미 | **일치** (컴포넌트 아님이 맞음) | — |
| `KitchenMainView.swift:82-104` `GuideCard` | `Sheet` `599:20736` — 그냥 프레임 | **차이 낮음** | 디자인 고침: 다시 쓸 거면 컴포넌트로 |

### 1-3. 같은 컴포넌트인데 값이 다른 곳

| # | 컴포넌트 | Figma | 코드 (file:line) | 결과 | 추천 |
|---|---|---|---|---|---|
| C1 | Button/Text 모서리 | Large·Medium **12** (`Radius/3`), Small 8 | `TextButtonStyle.swift:23,26` `DSRadius.s4` = **16** | **차이 중간** (+4pt) | 코드 고침 → `DSRadius.s3` |
| C2 | Button/Text Plain 글자색 | Default `text/primary`, Disabled `text/on-disabled`, Pressed 바탕 `bg/subtle-pressed` | `TextButtonStyle.swift:36-37` Plain = `Text.secondary` / `Text.disabled`, 눌림 바탕 없음 | **차이 중간** | 코드 고침 |
| C3 | Button/Text Tinted 비활성 그림자 | 비활성도 아래 테 y4 있음 | `TextButtonStyle.swift:24` 비활성 테 = `Background.disabled` | **확인 못 함** — 비활성 그림자 색 변수를 못 읽음 | 디자인 확인 |
| C4 | Button/Icon 크기 | 28×28 (`Size/7`), 안쪽 4, 아이콘 20 | `IconButton.swift:24` 원 32 (`DSSize.s8`), `:22` 심볼 16pt | **차이 중간** (+4pt) | 코드 고침 → `DSSize.s7`, 아이콘 `DSSize.s5` |
| C5 | Button/Link 셰브런 | 원 24, 아이콘 16 (`Icon` 프레임) | `CompartmentBadge.swift:24` 심볼 `.system(size: 11, weight: .semibold)` | **차이 낮음** — 참고: 이 줄은 **글자가 아니라 SF Symbol** 크기예요. 글자는 `DSFont.label`로 맞음 | 코드 고침: 아이콘 에셋 16pt 또는 `DSSize.s4` 상수 |
| C6 | Toast 모양 | 모서리 **16** (`Radius/4`) 사각 | `Toast.swift:39` `Capsule()` | **차이 높음** | 코드 고침 |
| C7 | Toast 여백·간격 | 사방 12, 간격 8, 아이콘–글 4, 아이콘 20 | `Toast.swift:18,36-38` 간격 12 · 왼 20 · 오 12 · 최소 높이 48, `:21` 심볼 16pt | **차이 높음** | 코드 고침 |
| C8 | Toast 동작 버튼 | `Button/Text` Tinted **Small** (바탕 `bg/tinted`, 글 `text/on-tinted` Round/Label, 아래 테 y2, 모서리 8, 높이 28) | `Toast.swift:28-33` 글자만 `Text.accent` | **차이 높음** | 코드 고침 (C14의 Size 추가 후) |
| C9 | Toast 아이콘 색 | (아이콘 원래 색) | `Toast.swift:22` `Background.accent`를 글자색으로 씀 | **차이 낮음** — 배경 토큰을 전경에 씀 | 코드 고침 |
| C10 | Toast 그림자 | 검정 8% · y8 · 흐림 14 | 없음 | **차이 중간** | 코드 고침 (+ 디자인: 효과 스타일, T5) |
| C11 | Dialog 여백 | 사방 **24**, 제목–버튼 **16** | `Dialog.swift:25,43-45` 위 32 · 옆 24 · 아래 12 · 간격 24 | **차이 중간** (위 +8 · 아래 −12 · 간격 +8) | 코드 고침 (또는 시안이 맞으면 디자인 고침 — 2026-12-04 결정 확인) |
| C12 | Dialog 그림자 | 검정 8% · y0 · 흐림 16 | 없음 | **차이 낮음** (뒤가 어두워서 잘 안 보임) | 코드 고침 |
| C13 | Ingredient Sheet 그림자 | 검정 **8%** · y**0** · 흐림 16 | `InfoBar.swift:71` `Shadow.neutral`(#cecece **100%**) · radius 16(≈흐림 32) · y4 | **차이 중간** | 진행 중 파일 → 머지 뒤 코드 고침 |
| C14 | Button/Text 크기 | Large 44 / Medium 40 / Small 28 | Large만 (`TextButtonStyle.swift:20`) | **차이 중간** | 코드 고침 |
| C15 | Quantity Bar 안쪽 그림자 | Track: `#eaeaea` y2 / Fill: 단계색 y2 (색 변수 연결됨) | `QuantityBar.swift:54,67` 없음 | **차이 중간** | 진행 중 파일 → 머지 뒤 |
| C16 | Selectable Card 테두리 | 카드 전체(60×90)에 **1pt**(`Border Width/1`), 모서리 **8** (`Radius/2`), 선택 바탕 없음, 오른쪽 위 12pt `Check` 점 | `IngredientSelectCard.swift:28-29` 그림 영역(60×60)에만 **2pt**, 모서리 **12**, 바탕 `accentSubtle`/`Primitive.cyan100` | **차이 높음** | 진행 중 파일 → 머지 뒤 코드 고침 (또는 지금 화면이 맞으면 디자인 고침 — PM 판단) |
| C17 | Selectable Card 간격 | 그림–이름 **2** (`Spacing/0_5`), 위아래 4 | `IngredientSelectCard.swift:25` `DSSpacing.s1` = 4 | **차이 낮음** | 위와 같이 |
| C18 | Button/Icon 눌림 | `bg/subtle-pressed` | `IconButton.swift:29`, `IconPair` 쓰는 곳 모두 `PressDimStyle` 60% 흐림 | **차이 중간** | 코드 고침 |
| C19 | Tab Bar 아래 여백 | 25 (4단위 아님) | `RootView.swift:31` `DSSpacing.s6` = 24 | **차이 낮음** | 디자인 고침: Figma를 24로 |

---

## 2. 토큰

### 2-1. Figma 변수 ↔ `docs/tokens.json` ↔ `Tokens/DS*.swift`

| 컬렉션 (모드) | Figma | tokens.json | Swift | 결과 |
|---|---|---|---|---|
| Colors (Mode 1) | 159 (primitive 101 + semantic 58) | 159 | `DSColor.swift` 159 | **일치** — 값 · alias 모두 같음 |
| Radius (Mode 1) | 10 | 10 | `DSRadius` 10 | **일치** |
| Spacing (Mode 1) | 11 | 11 | `DSSpacing` 11 | **일치** |
| Size (Mode 1) | 20 (Shelf/Unit 4 포함) | 20 | `DSSize` 16 + `Shelf` 4 | **일치** |
| Border Width (Mode 1) | 2 | 2 | `DSBorderWidth` 2 | **일치** |
| `Collection` | **변수 0개 빈 컬렉션** | — | — | **차이 낮음** → 디자인 고침: 지우기 (사용처 없음 확인 후 PM에게) |

- tokens.json에 빠진 변수: **없음**. 남는(낡은) 토큰: **없음**. 값 불일치: **없음**.
- 모드는 모두 `Mode 1` 하나 (라이트 전용 규칙과 맞음).

### 2-2. 변수 설계에서 볼 점

| # | 내용 | 위치 | 결과 | 추천 |
|---|---|---|---|---|
| T1 | primitive 색 101개 scope가 **ALL_SCOPES** → 컴포넌트에 primitive가 바로 붙음 | Quantity Bar Track `primitive/gray/100`, Tag Accent `primitive/rose/100`·`rose/500`, Button/Link Dot `primitive/brown/500`, Icon Pair Line `primitive/gray/300` | **차이 낮음** — 코드도 `DSColor.Primitive.*`를 그대로 따라감 (`IconButton.swift:48`, `SelectionCorners.swift:10`, `IngredientSelectCard.swift:67`) | 디자인 고침: primitive scope 비우기 + 의미 색 추가 (`bg/added`, `border/divider`, `icon/selection` 등) |
| T2 | `0_5`(2pt)가 Spacing·Radius·Size에 있음 — "4단위만" 규칙의 예외 | Tag/Status Tag/Chip 간격 2, Selectable Card 간격 2, Link Dot 2×2, 손잡이 높이 2 | **확인 못 함** — 규칙이 `0_5`를 허용하는지 문서에 없음 | PM 결정 → `docs/decisions.md` |
| T3 | 토큰 없는 색이 Figma에 날값으로 있음 | `Sheet Header > Rectangle 636` `#d9d9d9`; Segment Tabs 글자 `#1f1f1f`·`#8b8b8b`, 경계선 `#efefef`; Tab Bar `Fill + Shadow` 흰 50%·`#dddddd`·`#f7f7f7`; Stationery `#d9d9d9`·`#000000` | **차이 중간** — 코드는 가까운 토큰으로 바꿔 둠 (`SheetHandle.swift:4,10` gray300, `SpaceTabBar.swift:22-23`) → 실제 색이 조금 다름 | 디자인 고침: 변수 연결 (`#d9d9d9`→`gray/300`, `#1f1f1f`→`text/primary`, `#8b8b8b`→`text/tertiary`, `#efefef`→`border/default`) |
| T4 | 4단위가 아닌 날값 간격 | Tab Bar 안쪽 여백 **25** (`814:1131`), Top Bar 간격 **59** (`814:1326`), Tab Item 막대 모서리 0.5 | **차이 낮음** | 디자인 고침 |
| T5 | **효과 스타일 0개** · 그림자 색 변수는 `shadow/tinted·neutral·filled`(테 그림자용)뿐 | 검정 8% y0 흐림16 (Ingredient Sheet · Dialog · Tooltip), 검정 8% y8 흐림14 (Toast), 검정 12% y8 흐림40 (Tab Bar) — 모두 날값 | **차이 중간** — 토큰으로 못 옴. 코드가 제각각: `InfoBar.swift:71`, `KitchenMainView.swift:101`(`Shadow.neutral` 50% · r12 · y4), `TabBar.swift:144`(일치) | 디자인 고침: 효과 스타일 `Shadow/Float`(8% 0/16), `Shadow/Toast`(8% 8/14), `Shadow/Bar`(12% 8/40) + `shadow/ambient` 색 변수(검정 알파) → 그 뒤 `tokens.json`에 `Effects` 추가, `gen_tokens.py`에 `DSShadow` |
| T6 | 흐림(유리) | Tab Bar `Glass Effect` (radius 변수 연결됨, 나머지 날값) | **일치** (iOS 26 시스템 유리로 대체 — 문서화됨) | — |
| T7 | Dim(뒤 어둡게) 색 토큰 없음 | Dialog 뒤 · `Dialog.swift:66` `inverseStrong.opacity(0.4)` 날값 | **차이 낮음** | 디자인 고침: `bg/dim` 변수 (검정 40%) |

### 2-3. 텍스트 스타일 ↔ `DSFont`

| Figma | DSFont | 결과 |
|---|---|---|
| Round/Title mr_round Medium 24/32 | `title` 24/32 | **일치** |
| Round/Headline 20/32 | `headline` 20/32 | **일치** |
| Round/Body Large 18/28 | `bodyLarge` 18/28 | **일치** |
| Round/Body 16/20 | `body` 16/20 | **일치** |
| Round/Label 14/20 | `label` 14/20 | **일치** |
| Round/Caption 12/16 | `caption` 12/16 | **일치** |
| Mono/Label IBM Plex Mono Medium 14/24 | `monoLabel` | **일치** |
| Mono/Body IBM Plex Mono Regular 12/20 | `monoBody` | **일치** |

Figma 컴포넌트 안에서 **텍스트 스타일 없이 날값**인 글자 (코드로 못 감):

| Figma 노드 | 날값 | 코드 | 결과 | 추천 |
|---|---|---|---|---|
| Category Nav Item `1031:1476` · Category Nav `1087:3709` › Label | mr_round 18, 줄 높이 26 | `CategoryNavItem.swift:32` `bodyLarge`(18/28) | **차이 낮음** (줄 높이 2pt) | 디자인 고침: `Round/Body Large` 적용 |
| Chip `1065:1803` › Label | mr_round 16 | 진행 중 | **차이 낮음** | 디자인 고침: `Round/Body` |
| Selectable Card `1091:5303` › Name | mr_round 16 | `IngredientSelectCard.swift:33` `body` | **차이 낮음** | 디자인 고침: `Round/Body` |
| Top Bar `814:1326` › Date. | **SF Mono 10** (토큰에 없는 글꼴·크기) | 없음 | **차이 낮음** | 디자인 고침: `Mono/Body` 등으로 |

### 2-4. 코드 하드코딩 (`App/**`, `Packages/DesignSystem/Sources/**`)

움직임 상수(`KitchenMotion.swift`의 각도·주기), 부엌 그림 좌표(`KitchenHitMap`, `doorFrame`), `#Preview` 안 값은 뺐어요.

**글꼴 (`.font(.system(size:))`)**

| file:line | 값 | 글자인가 | 결과 | 추천 |
|---|---|---|---|---|
| `IconButton.swift:22` | 16 medium | SF Symbol | **차이 중간** — Figma 아이콘 20 (C4) | 코드 고침: `DSSize.s5`에 맞춘 심볼 크기 |
| `IconButton.swift:64` | 15 medium | SF Symbol | **차이 낮음** — Figma 20 | 코드 고침 |
| `Toast.swift:21` | 16 medium | SF Symbol | **차이 낮음** — Figma 20 | 진행 중 파일 |
| `CompartmentBadge.swift:24` | 11 semibold | SF Symbol (셰브런) | **차이 낮음** — Figma 16 (C5) | 코드 고침 |
| `ItemIcon.swift:18` | 인자(14·16) | SF Symbol (미리보기·임시용) | **일치** — 실제 앱은 `.image` 20×20 | — |
| `IngredientIllustration.swift:41` | 칸 × 0.45 | **글자** (그림 없을 때 첫 글자) | **차이 낮음** — 대체 화면 | 코드 고침(선택): `DSFont` 쓰기 |

→ **글자에 `.font(.system)`을 쓴 곳은 대체 화면 1곳뿐.** 나머지는 모두 `.dsFont(DSFont.*)`.

**크기 · 간격 · 모서리 날값**

| file:line | 값 | 결과 | 추천 |
|---|---|---|---|
| `AddIngredientView.swift:129` | `.padding(.bottom, 102)` 아래 버튼 줄 높이를 손으로 계산 | **차이 중간** | 코드 고침: `safeAreaInset(edge: .bottom)`으로 버튼 줄을 붙이면 숫자 필요 없음 (다른 브랜치 파일) |
| `AddIngredientView.swift:114` | `GridItem(.fixed(60))` | **차이 낮음** | 코드 고침: `IngredientSelectCard.width` 상수 |
| `AddIngredientView.swift:91` | 폭 120 (Category Nav) | **차이 낮음** — Size 토큰에 120 없음 | `CategoryNav` 컴포넌트 상수로 |
| `AddIngredientView.swift:151` | 폭 115 (Button Group 보조) | **차이 낮음** | `ButtonGroup` 상수로 |
| `AddIngredientView.swift:39,47` | 간격 `s1`(4) · 좌우 `s3`(12) | **차이 중간** — Figma Title Row 8 · 20 | Sheet Header로 바꾸면 해결 |
| `IngredientSelectCard.swift:26,27,41,44,45` | 52 · 60 · 60 · 60 · 90 | **차이 낮음** — Figma 고정 크기 (토큰 없음) | 상수로 한 곳에 (`static let`) |
| `CategoryNavItem.swift:24,40` | 높이 34 · 폭 87 | **차이 낮음** — Figma 고정 크기 | 상수 (이미 `height`는 상수) |
| `SpaceTabBar.swift:34` | 높이 39 | **일치** (Figma 39, 상수로 둠) | — |
| `TabBar.swift:55` | 항목 높이 52 | **일치** (Figma 52, 토큰 없음) | — |
| `Dialog.swift:46` | 폭 320 | **차이 낮음** — 토큰 없음 | 상수로 |
| `SheetHandle.swift:11` | 폭 45 | **차이 낮음** — Figma도 45 날값 | 디자인 고침: 손잡이 폭을 4단위(44 = `Size/11` 또는 48)로 |
| `SpaceSheetView.swift:114` | `max(120, …)` 칸 최소 높이 | **차이 낮음** | 이름 붙은 상수로 |
| `SpaceSheetView.swift:120` | `115 / 354` 문칸 비율 | **차이 낮음** — Figma 239:115 비율 | 상수로 (주석 있음) |
| `KitchenMainView.swift:10` | 안내 카드 높이 184 | **차이 낮음** | 상수로 둠 — 괜찮음 |

**색 · 투명도 날값**

| file:line | 값 | 결과 | 추천 |
|---|---|---|---|
| `Dialog.swift:66` | `inverseStrong.opacity(0.4)` | **차이 낮음** | T7 뒤 `Background.dim` |
| `IconButton.swift:75` `PressDimStyle` | `opacity 0.6` | **차이 중간** — Figma 눌림은 색 토큰 (C18) | 코드 고침 |
| `TabBar.swift:134-137,144,162,196-197` | 그라데이션 0.55·0.28·0.8, 그림자 검정 0.12, 테두리 흰 0.7, 눌림 1.08·0.6 | **일치** — Figma 유리 날값을 옮긴 것 (주석 있음). T5 뒤 그림자만 토큰으로 | — |
| `InfoBar.swift:71`, `KitchenMainView.swift:101` | `Shadow.neutral` (+ 50%) | **차이 중간** (C13) | T5 뒤 `DSShadow` |
| `IngredientSelectCard.swift:43` | `opacity 0.4` (Added) | **일치** — Figma Name 40% | — |
| `IngredientSelectCard.swift:67` | `Primitive.cyan100` | **차이 낮음** — 의미 색 없음 (T1) | 디자인: `bg/added` 추가 |
| `IconButton.swift:48`, `SheetHandle.swift:10` | `Primitive.gray300` | **차이 낮음** (T1·T3) | 디자인: 의미 색 추가 |
| `RootView.swift:15`, `KitchenMainView.swift:23,102`, `TabBar.swift:226,239` | `Primitive.orange100` 화면 바탕 | **차이 낮음** — 같은 값의 `bg/card`가 있지만 뜻이 다름 | 디자인: `bg/kitchen` 같은 의미 색 정하기 |
| `KitchenMotionView.swift:73` | `UIColor.black` 눌림 어둡게 | **차이 낮음** — 움직임 전용 | 그대로 |
| `KitchenIllustration.swift:221` | 0.12 | 디버그 전용 | 그대로 |

### 2-5. Figma 컴포넌트의 변수 연결 비율 (변수 연결 / 전체)

| 컴포넌트 | 채움 | 간격 | 모서리 | 글자 스타일 | 효과 | 날값 요약 |
|---|---|---|---|---|---|---|
| Button/Text | 51/51 | 모두 | 모두 | 27/27 | 12/12 | 없음 |
| Button/Icon · Icon Pair · Link | 모두 | 모두 | 모두 | 모두 | — | 없음 |
| Quantity Bar · Tag · Status Tag · List Row 들 · Dialog · Button Group | 모두 | 모두 | 모두 | 모두 | 색만 연결 | 그림자 수치 날값 (T5) |
| Tab Bar | 41/50 | 일부 | 일부 | — | 3/6 | 유리 채움 3개, 여백 25 |
| Top Bar | 17/18 | 일부 | — | 5/6 | — | 흰 바탕 1, 간격 59, Date SF Mono 10 |
| Segment Tabs · Underline Tab Item | 3/7 | — | — | 모두 | — | 글자 `#1f1f1f`·`#8b8b8b`, 선 `#efefef` |
| Category Nav Item · Category Nav | 모두 | 모두 | 모두 | **0/2** | — | 글자 스타일 없음 |
| Chip | 3/3 | 모두 | 모두 | **0/1** | — | 글자 스타일 없음 |
| Selectable Card | 모두 | 모두 | 일부 | **0/1** | — | Name 글자 스타일 없음, Check 모서리 9999 날값, 체크 선 0.75 |
| Sheet Header · Ingredient Sheet | 15/16 · 21/22 | 모두 | 모두 | 모두 | 일부 | 손잡이 `#d9d9d9` |
| Toast · Tooltip | 모두 | 모두 | 모두 | 모두 | 1/4 · 0/24 | 그림자 날값 |
| Stationery 3종 | 7/9 · 6/11 · 7/9 | — | — | — | — | `#d9d9d9`·`#000000`·`#eaeaea` 날값 |

### 2-6. Illustration 섹션 `1091:5267` (요약)

| 항목 | 값 | 결과 |
|---|---|---|
| 컴포넌트 수 | 227 (Fridge 113 · Frozen 26 · Pantry 88) | — |
| 이름 규칙 `Illust/Ingredient/<Fridge\|Frozen\|Pantry>/<Category>/<Name>` | 지킴 | **일치** |
| 코드 쪽 | `IngredientIllustration` + `Data/ingredients.json`(`asset`) + `ShelfLayout` 24pt 칸 (`DSSize.Shelf`) | **일치** (재료별 에셋이라 개별 대조는 안 했어요) |

---

## 3. 고칠 순서 (다른 브랜치 파일을 건드리지 않게 묶음)

다른 브랜치가 고치는 파일: `AddIngredientView`, `IngredientSelectCard`, `CategoryNavItem`, `Chip`, `Toast`, `SpaceSheetView`, `SpaceTabBar`, `QuantityBar`, `InfoBar`, 칸 상세 새 파일들.

### 묶음 A — 지금 바로 (코드, 겹치는 파일 없음)

1. **`TextButtonStyle.swift`** — 모서리 16→12 (C1), Plain 글자색 `text/primary`·`text/on-disabled`·눌림 바탕 (C2), `.filled` + `Size` Large/Medium/Small (C14). ⚠ 화면 모습이 바뀌어요 (InfoBar · Dialog · 재료 추가 버튼). 다른 브랜치 머지 뒤 스크린샷 재확인.
2. **`IconButton.swift`** — 28pt · 아이콘 20 (C4), `IconButtonStyle`로 눌림 `bg/subtle-pressed` · 비활성 40% (C18), `.accent` 추가.
3. **`Dialog.swift`** — 여백 24 · 간격 16 (C11), 그림자 (C12), 보조 버튼 선택 사항으로.
4. **`CompartmentBadge.swift`** — 셰브런 16 (C5), 눌림 바탕만 바꾸기, 비활성 추가. 이름 `LinkButton` 별칭.
5. **새 파일** `SheetHeader.swift`, `ButtonGroup.swift`, `CategoryNav.swift`, `Tag.swift` + `#Preview` — 만들기만 하고 화면에는 아직 안 붙여요.

### 묶음 B — 디자인 (Figma, 코드와 무관)

6. 효과 스타일 3개 + `shadow/ambient`·`bg/dim` 변수 (T5, T7) → `tokens.json` `Effects` 내보내기.
7. 날값 색에 변수 연결: 손잡이 `#d9d9d9`, Segment Tabs 3색, Stationery (T3).
8. 텍스트 스타일 연결: Category Nav Item · Chip · Selectable Card · Top Bar Date (2-3).
9. 4단위 정리: Tab Bar 25→24, Top Bar 59, 손잡이 폭 45 (T4, C19).
10. primitive scope 비우기 + 의미 색 `bg/added` 등 (T1), 빈 `Collection` 컬렉션 정리 (PM 확인 후).
11. `Category Card` · `Selected Item`을 컴포넌트로 (1-2).
12. PM 결정: `0_5`(2pt) 허용 여부 (T2), Stationery 쓰임새.

### 묶음 C — 개발 도구 (B-6 끝난 뒤)

13. `tools/gen_tokens.py`에 `Effects` → `DSShadow.swift` 생성. 그다음 `TabBar.swift:144`, `KitchenMainView.swift:101`을 `DSShadow`로.

### 묶음 D — 다른 브랜치 머지 뒤

14. `SpaceSheetView` · `AddIngredientView` · `InfoBar`의 제목 줄을 `SheetHeader`로 (AddIngredient 여백 12→20 · 간격 4→8 해결).
15. `AddIngredientView` 아래 버튼 줄 → `ButtonGroup` + `safeAreaInset` (`padding(.bottom, 102)` 없애기), 왼쪽 목록 → `CategoryNav`.
16. `Toast` 다시 맞추기 (C6–C10): 모서리 16 사각, 여백 12, 동작 = `Button/Text` Tinted Small, 그림자.
17. `InfoBar` 그림자 (C13), `QuantityBar` 안쪽 그림자 (C15).
18. `IngredientSelectCard` 테두리·모서리·간격 (C16–C17) — 먼저 PM이 Figma와 지금 화면 중 무엇이 맞는지 정하기. Illustration을 `@ViewBuilder` Slot으로.
19. 이름 맞추기: `SpaceTabBar`→`SegmentTabs`, `IngredientSelectCard`→`SelectableCard`, `InfoBar`→`IngredientSheet` (별칭부터).
