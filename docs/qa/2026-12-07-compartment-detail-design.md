# 디자인 QA — 칸 상세 · 양 막대 0–100 (2026-12-07)

- 브랜치 `compartment-detail` (10645d3), 워크트리에서 xcodegen → `xcodebuild build` 성공 (`-derivedDataPath /tmp/fridge-design-detail-dd`)
- 시뮬레이터: **iPhone 17e만** (390×844pt, @3x). Figma 화면은 402×874라 **폭이 12pt 좁아요**. 비율로 바뀌는 값(격자 칸 폭, 막대 폭)은 390 기준 기대값으로 계산해 비교했어요.
- 실행 인자: `-inMemoryStore -seedSampleItems -openSpace fridge -openCompartment dairyEgg` (+ `-selectItem unsalted_butter`), `-openSpace seasoning -openCompartment pastesSauces` (+ `-selectItem ketchup`)
- Figma: `675:26224`(재료 선택), `752:66999`(정보 바), `Ingredient Item` `1059:1887`, `Status Tag` `1058:2054`, `Quantity Bar` `1059:1808`. `use_figma`로 **읽기만** 했어요 (boundVariables · 크기 · 여백). 백업 페이지 `1057:1007`은 열지 않았어요.
- 측정: 스크린샷 픽셀을 읽어 ÷3 (안티앨리어싱으로 ±0.3pt).
- 방법 · 토큰 표기는 `main`의 `docs/qa/2026-12-07-design-system-audit-values.md`와 같아요 (`{2}` = Figma 변수, `DS*.sN` = 코드 토큰).
- Figma · 코드 · 기존 문서는 고치지 않았고 커밋하지 않았어요.

## 스크린샷

| 파일 (`docs/qa/screenshots/`) | 내용 |
|---|---|
| `2026-12-07-compartment-detail-design-figma-675-26224.png` | Figma 재료 선택 (1x) |
| `2026-12-07-compartment-detail-design-figma-752-66999.png` | Figma 정보 바 (1x) |
| `2026-12-07-compartment-detail-design-fridge-dairyEgg.png` | 냉장 유제품·계란 칸 상세 |
| `2026-12-07-compartment-detail-design-fridge-dairyEgg-selected.png` | 무염버터 선택 + 정보 바 (85%) |
| `2026-12-07-compartment-detail-design-quantity-47.png` | 막대를 47%로 끌어 놓은 뒤 (닫고 다시 골라도 47%) |
| `2026-12-07-compartment-detail-design-quantity-5.png` · `-quantity-5-crop.png` | 막대 5% — 글자 · 손잡이 잘림 |
| `2026-12-07-compartment-detail-design-seasoning-pastesSauces.png` · `-selected.png` | 양념 장류·소스 (태그 없음, 정보 바에 막대 없음) |

## 요약

| 심각도 | 개수 | 항목 |
|---|---|---|
| 높음 | 1 | 2-8 양 막대 0–18%에서 글자 · 손잡이가 잘림 |
| 중간 | 6 | 1-1 머리 버튼 32 (Figma 28), 1-2 머리 좌우 여백 · 간격, 1-9 태그 아이콘 색이 뒤집힘(보통 · 조금), 2-4 · 2-4b 막대 안쪽 그림자 없음 (Track · Fill), 1-13 정보 바 그림자 (기존, audit 3-3) |
| 낮음 | 6 | 1-3 제목 글자 `·` vs `,`, 1-6 그림 크기 기준, 1-7 이름 2줄 시 태그 줄 어긋남, 1-11 꺾쇠 선 위치 0.5pt, 1-12b 정보 바 아래 34 vs 20, 1-14 이름 줄바꿈 위치 |

---

## 1. 칸 상세 화면 ↔ `675:26224` · `752:66999`

### 머리 (`Sheet Header` 인스턴스 `1095:9002`)

| # | 속성 | Figma | 코드 (`CompartmentDetailView.swift`) | 앱 측정 | 결과 · 추천 |
|---|---|---|---|---|---|
| 1-0 | 손잡이 · Grabber | 45×2, 위아래 16 `{4}` | `SheetHandle()` | 시트와 같음 | 일치 (색 #d9d9d9 vs `gray300` #cecece는 audit 3-1 그대로) |
| 1-1 | 뒤로 · `+` 버튼 크기 | **28×28** (`Button/Icon` Subtle, 여백 4 `{1}`), 아이콘 **20** `{5}`, 바탕 `bg/subtle` | `IconButton` → 원 `DSSize.s8` = **32**, SF Symbol **16pt**, 터치 44 | 원 54–149px = **32.0pt**, `+` 원 340.0–371.7pt = 31.7pt, 화살표 글리프 폭 ≈ 15pt | **차이·중간** (+4pt 원, −4pt 아이콘). audit 2-2와 같은 원인 → **코드**: `IconButton` 원 `DSSize.s7`(28) · 아이콘 `DSSize.s5`(20), 터치 44는 유지 |
| 1-1b | 아이콘 모양 | `Icon/stroke/back` · `Icon/stroke/plus` (선 아이콘) | `arrow.left` · `plus` (SF Symbol) | 색 #7d7d7d = `icon/secondary` | 일치 (임시 SF Symbol, 색 토큰 맞음) |
| 1-2 | Title Row 좌우 여백 | **20** `{5}` → 버튼 왼쪽 끝 x 20, `+` 오른쪽 끝 402−20 | `.padding(.horizontal, DSSpacing.s3)` = **12** + 44 터치 틀 안 원 32 → 안쪽 6 | 뒤로 원 왼쪽 **18.0**, `+` 원 오른쪽 여백 **18.3** | **차이·중간** (−2pt 양쪽) — 원인은 여백 `s3`인데 44 틀이 6pt를 더해 우연히 비슷해진 것. 버튼을 28로 바꾸면 안쪽이 8 → 12+8 = 20으로 맞지만, 다른 시트 머리(`SpaceSheetView` `s5`)와 방식이 달라요 → **코드** |
| 1-2b | 버튼–제목 간격 | **8** `{2}` (뒤로 20–48, 제목 x 56) | `HStack(spacing: DSSpacing.s1)` = 4 + 틀 안쪽 6 = **10** | 제목 시작 ≈ **60pt** (Figma 56) | **차이·중간** (+2pt 간격, 제목 +4pt 오른쪽). 버튼 28 + 44 틀이면 안쪽 8 + 4 = 12가 돼서 더 벌어져요 → **코드**: 간격을 Figma 8에 맞추려면 틀 대신 `contentShape`/음수 여백으로 터치만 넓히고 `HStack(spacing: s2)` |
| 1-2c | Title Row 높이 | 48 | `.frame(minHeight: DSSize.s12)` = 48 | 손잡이 위~그림 칸 위 92.2pt (Figma 82+2+8 = 92) | 일치 |
| 1-3 | 제목 글자 | Round/Title 24/32, `text/primary`, **"유제품, 계란"** | `DSFont.title`, `Text.primary`, 칸 이름 **"유제품·계란"** | — | 글꼴·색 일치. 글자는 **차이·낮음** — 앱 다른 곳(뱃지 · 정보 바 부제)은 모두 `·`예요 → **디자인**: Figma 제목을 `유제품·계란`으로 |

### 격자 (`Ingredient Grid` `711:45177`)

| # | 속성 | Figma | 코드 | 앱 측정 (390 폭) | 결과 |
|---|---|---|---|---|---|
| 1-4 | 열 수 | 5 (GRID) | `GridItem(.flexible) × 5` | 5 | 일치 |
| 1-4b | 가로 · 세로 간격 | 4 · 4 (`gridColumnGap {1}`, `gridRowGap {1}`) | `DSSpacing.s1` 둘 다 | — | 일치 |
| 1-4c | 여백 | 위아래 2 `{0_5}`, 좌우 20 `{5}` | `.padding(.vertical, s0_5)`, `.padding(.horizontal, s5)` | 첫 열 가운데 53.3pt (기대 20 + 66.8/2 = 53.4) | 일치 |
| 1-4d | 칸 크기 | (402−40−16)/5 = **69.2**, 아이템 69×133 | 폭 꽉 + 정사각 그림 칸 | 그림 칸 ≈ **66.8** (= (390−40−16)/5) | 일치 (화면 폭 비례) |
| 1-5 | 아이템 세로 구성 | 위아래 8 `{2}`, 간격 4 `{1}`, Body = 그림 69 + 이름 20, 태그 24 → 133 | `.padding(.vertical, s2)`, `VStack(spacing: s1)`, 정사각 + `DSFont.body` + `StatusTag` | 시트 위 → 그림 칸 위 92.2pt (Figma 92) | 일치 |
| 1-5b | 순서 | 가염버터 · 요거트 · 치즈 · 계란 · 우유 · 요구르트 | 최근 담은 순 (`addedAt` 내림) | 우유 · 무염버터 · 계란 · 슬라이스 치즈 · 요거트 · 크림치즈 · 피자치즈 (시드의 최근 순) | 확인 — 아래 "개발 질문 2" |
| 1-6 | 그림 Slot | 52×52 `Slot`, 가운데. 안 그림은 **제각각**: 우유 26×52, 요거트컵 39×39, 가염버터 44.6×22.3, 계란 43.3×21.7, 슬라이스 치즈 **53.5×26.7** (Slot 밖으로 0.7pt), 요구르트 58.8×19.6 (밖으로 3.4pt) | `IngredientIllustration(fitSide: 52)` — 긴 변을 52에 맞춤 (2×1 → 52×26, 1.5×1.5 → 52×52) | 우유 자리 그림 51.7pt 높이 | **차이·낮음** — 코드는 규칙대로(긴 변 52), Figma가 인스턴스마다 다름 (CLAUDE.md "카드 그림 크기를 원래대로 다시 맞춰요"). → **디자인**: Slot 안 그림을 긴 변 52로 통일. 그림 자체는 앱에 아직 없어 회색 자리 그림 → 그림 비교는 **확인 못 함** |
| 1-7 | 이름 | Round/Body 16/20, `text/primary`, 가운데, `HEIGHT` 자동 (줄 수 제한 없음) | `DSFont.body`, `Text.primary`, 가운데, `lineLimit(2)` | "슬라이스 치즈" 2줄 → 그 열 태그만 **20pt 아래**(240 vs 260pt) | 글꼴 일치. 줄 어긋남은 **차이·낮음** (Figma 예시가 모두 1줄이라 정해지지 않음) → **디자인**: 2줄 이름일 때 한 줄 안 태그 위치를 맞출지(태그를 아이템 아래에 붙이기) 정해 주세요. 지금 코드(위에서부터 쌓기)는 Figma auto-layout과 같은 동작 |
| 1-14 | 이름 줄바꿈 위치 | — | 글자 단위 | "토마토파스 / 타 소스" | **차이·낮음** → **코드**: 한국어 낱말 단위 줄바꿈(`.lineBreakStrategy(.hangulWordPriority)` 등) 검토 |

### `Status Tag` (`1058:2054`) ↔ `DS/StatusTag.swift`

| # | 속성 | Figma | 코드 | 앱 측정 | 결과 |
|---|---|---|---|---|---|
| 1-8 | 여백 · 간격 · 모서리 | 4/8/4/8 `{1}` `{2}`, 간격 2 `{0_5}`, 9999 `{full}` | `s1` · `s2` · `s0_5`, `Capsule` | `보통` 태그 폭 44.7pt (Figma 45) · `넉넉` 46.7 (Figma 47) | 일치 |
| 1-8b | 바탕 | `bg/success-subtle` #dbf7de · `bg/warning-subtle` #fff8d6 · `bg/danger-subtle` #ffedea | `Background.successSubtle` · `warningSubtle` · `dangerSubtle` | #fff8d6 · #ffedea 픽셀 확인 | 일치 |
| 1-8c | 글자 | Round/Caption 12/16, `text/success` #1db64c · `text/warning` #dbbd1e · `text/danger` #ff2200 | `DSFont.caption`, `Text.success/warning/danger` | #dbbd1e 픽셀 확인 | 일치 |
| 1-8d | 글자 내용 | 넉넉 · 보통 · **부족** | 넉넉 · 보통 · **조금** | — | 결정대로 (`decisions.md` 2026-12-07) — **디자인**: Figma `675:26224` · `752:66999`의 `부족` → `조금` (디자인 할 일로 남음) |
| 1-8e | 단계 ↔ 색 | 넉넉 Success · 보통 Warning · 부족 Danger | `.plenty → success`, `.normal → warning`, `.low → danger` | 47%로 바꾸자 태그가 넉넉 → 보통으로 바로 바뀜 | 일치 |
| 1-9 | 아이콘 | 12×12 `{3}` 두 색 그림: positive = `green/600` 10×10 둥근 사각 + 흰 체크 / caution = **연한** `yellow/300` #fff1b4 원 + `yellow/500` #ffdd34 `!` / warning = **연한** `red/200` #ffbaad 삼각 + `red/500` `!` | SF Symbol 10pt bold, 한 색(=글자색): `checkmark.square.fill` / `exclamationmark.circle.fill` #dbbd1e / `exclamationmark.triangle.fill` #ff2200, 속 `!`는 흰색 | 화면에서 보통 · 조금 아이콘이 진한 노랑 · 빨강 덩어리로 보여요 | 넉넉은 일치(진한 초록 + 흰 체크). **보통 · 조금 차이·중간** — 밝기가 반대(Figma 연한 모양 + 진한 `!`, 코드 진한 모양 + 흰 `!`)라 태그가 무거워 보여요. → **코드**: `Icon/illust/positive · caution · warning` 그림 내보내기 전까지는 `.symbolRenderingMode(.palette)`로 `!` = 글자색, 모양 = `yellow300`/`red200`. 그림 내보내기는 **디자인** 할 일 |

### `Ingredient Item` 선택 꺾쇠 (`1059:1864` Selected)

| # | 속성 | Figma | 코드 (`IngredientItem.swift:40-45`) | 앱 측정 | 결과 |
|---|---|---|---|---|---|
| 1-10 | 한 변 · 모서리 | 12 `{3}` · 4 `{1}` | `CornersShape(arm: DSSize.s3, radius: DSRadius.s1)` | — | 일치 (audit 6-3의 8pt 차이는 이 컴포넌트에서 해결) |
| 1-10b | 선 | 1 `{1}`, `primitive/rose/400` #ff70d3 | `DSBorderWidth.s1`, `Primitive.rose400` | 분홍 #ff70d3 계열 | 일치 |
| 1-10c | 자리 | 그림 칸 69×69 네 모서리 | 그림 칸(정사각) overlay | 꺾쇠 바깥 폭 67.3pt (칸 66.8 + 선) | 일치 |
| 1-11 | 선 정렬 · 끝 | **INSIDE**, 끝 NONE | 가운데 정렬(선 반이 칸 밖), 끝 `.round` | — | **차이·낮음** (0.5pt 바깥, 끝 0.5pt 둥긂) → **코드**: `strokeBorder`처럼 안쪽으로 0.5 들이기 (급하지 않음) |

### 정보 바 (`Ingredient Sheet` `1080:6744` in `752:66999`)

| # | 속성 | Figma | 코드 | 앱 측정 | 결과 |
|---|---|---|---|---|---|
| 1-12 | 좌우 자리 | x 20, 폭 362 (= 402−40) | `SpaceSheetView` `bottomOverlay` `.padding(.horizontal, s5)` | x 20.0–370.0 → 폭 350 (= 390−40) | 일치 |
| 1-12b | 아래 자리 | 화면 아래에서 **20** (854/874, 홈 인디케이터 숨김) | 안전 영역 위 | 화면 아래에서 **34.3** | **차이·낮음** — 공간 시트와 같은 동작(이번 변경 아님). → **디자인**: 실제 기기엔 홈 인디케이터(34)가 있어서 Figma를 안전 영역 기준으로 고치는 쪽 추천 |
| 1-12c | 칸 상세 위에도 뜸 | `752:66999`처럼 격자 위 | `NavigationStack` 밖 overlay | 칸 상세 위에 뜸, 재료 추가 화면에선 숨김 | 일치 |
| 1-12d | 제목 · 부제 | "버터", 부제 없음 | `displayName` "무염버터", 부제 칸 이름 | — | 부제는 audit 3-3 "(임시) 칸 이름 A" 그대로. 제목은 아래 "개발 질문 1" |
| 1-13 | 그림자 | #000 8% · y0 · blur 16 | `Shadow.neutral` 100% · y4 · radius 16 | 정보 바 아래에 회색 띠 보임 | **차이·중간(기존)** — audit 3-3과 같아요, 이번 브랜치 범위 밖. → **코드** |
| 1-12e | 높이 | 214 (부제 없음) | 부제 + 막대 + 버튼 | 냉장 ≈ 225pt, 양념(막대 없음) ≈ 161pt | 부제(+11)만큼 큼 — 1-12d와 같은 원인, 따로 세지 않음 |

---

## 2. 양 막대 (`Quantity Bar` `1059:1808` + `_Element/Fill` `1088:3769`) ↔ `DS/QuantityBar.swift`

| # | 속성 | Figma | 코드 | 앱 측정 | 결과 |
|---|---|---|---|---|---|
| 2-1 | 높이 · 모서리 | 32 `{8}`, 9999 `{full}` | `DSSize.s8`, `Capsule` | 채움 높이 96px = **32.0pt** | 일치 |
| 2-2 | Track 색 | `bg/subtle` #f5f5f5 (지금은 의미 변수에 연결됨 — audit 2-6 때의 primitive에서 고쳐짐) | `Background.subtle` | #f5f5f5 | 일치 |
| 2-3 | Fill 색 (단계별) | 넉넉 `bg/success` #29da5e · 보통 `bg/warning` #ffdd34 · 조금 `bg/danger` #ff2200 | `Background.success/warning/danger` | 85% #29da5e · 47% #ffdd34 · 5% #ff2200 | 일치 |
| 2-4 | **Track 안쪽 그림자** | `primitive/gray/200` #eaeaea · y2 · blur 0 (색이 변수에 연결) | 없음 | Track 위 가장자리 2pt 띠 없음 | **차이·중간** (audit 2-6 그대로) → **코드**: `.overlay`로 위 안쪽 2pt 그림자. 토큰은 `DSColor.Primitive.gray200`, y `DSSpacing.s0_5` |
| 2-4b | **Fill 안쪽 그림자** | 넉넉 `green/600` · 보통 `yellow/600` · 조금 `red/700`, y2 · blur 0 | 없음 | 47% 채움 위아래 전부 #ffdd34 (띠 없음) | **차이·중간** (audit 2-6 그대로) → **코드**: 단계별 색은 `QuantityLevel`에 `innerShadow` 추가 |
| 2-5 | Fill 여백 | 4 / 4 / 4 / 8 `{1}` `{2}` | `.padding(.leading, s2)` `.padding(.trailing, s1)` | 손잡이 오른쪽 끝 → 채움 끝 4.0pt | 일치 |
| 2-5b | 글자–손잡이 간격 | 4 `{1}` | `HStack(spacing: s1)` | ≈ 4–5pt (글리프 여백 포함) | 일치 |
| 2-6 | 글자 | Round/Label 14/20, `text/inverse` | `DSFont.label`, `Text.inverse` | 흰 글자 | 일치 (낱말: 조금 · 보통 · 넉넉 = Figma Fill 그대로) |
| 2-7 | 손잡이 | 24×24 `{6}`, `primitive/white`, 9999 | `DSSize.s6`, `Background.default`(= white), `Circle` | 70px ≈ 23.3pt + 안티앨리어싱 | 일치 (값 같음, 토큰 이름만 semantic) |
| 2-7b | **47% 연속 채움** | Figma엔 25.5 / 52.8 / 82%만 있음 | `percent / 100 × 폭`, 최소 32 | 끌어서 47%: 채움 40.2–185.3pt = **145.2 / 309.3 = 46.9%** · 단계 보통 · 노랑. 닫고 다시 골라도 그대로 47% | 일치 (결정대로 단계에 맞추지 않음). 끄는 **도중** 모습은 스크린샷으로 못 잡아서 **확인 못 함** (코드상 `onChanged`마다 채움 갱신) |
| 2-7c | 85% 채움 | 넉넉 예시 264/322 = 82% | 85 → 0.85 × 309.3 = 262.9 | 채움 끝 303.0pt → 262.8pt | 일치 (값이 85라서 Figma 82와 다른 건 시드 값 때문) |
| 2-8 | **낮은 값 (0–18%)** | 없음 (가장 낮은 예시 82pt = 25%) | 채움 최소 `DSSize.s8` = 32, 안의 `조금` + 손잡이(8 + 18 + 4 + 24 + 4 ≈ **58pt**)는 그대로 그리고 `clipShape(Capsule())`로 잘라요 | 5%: 채움 **32pt**, `조금` 글자가 왼쪽으로 반쯤 잘리고 손잡이도 왼쪽이 잘림 (`-quantity-5-crop.png`) | **차이·높음** — 조금 구간(0–33)의 절반 이상(약 0–18%, 309 폭 기준 58/309)에서 막대가 깨져 보여요. → **코드 + 디자인**: 코드는 채움 최소 폭을 내용 폭(≈58)으로 올리거나 낮을 때 글자를 숨겨 손잡이만 32 안에 보이게. 어느 쪽인지는 **디자인**이 `Quantity Bar`에 낮은 값 예시(0% · 10%)를 그려 정해 드릴게요 (추천: 0–18%는 글자 숨기고 손잡이만, 채움 최소 32 유지 — 손잡이 24 + 여백 4·4 = 32라 딱 맞아요) |

---

## 3. 개발 담당의 Figma 질문 — 디자인 의견

1. **`752:66999`에서 정보 바는 열렸는데 꺾쇠가 없고, 바는 "버터"인데 아이템은 "가염버터"예요. Figma 실수인가요?**
   네, Figma 실수예요. 이 화면은 `675:26224`를 복제해 정보 바만 얹은 것이고, 격자 아이템 6개가 모두 `State=Default`예요 (`1145:36334` 등). 정보 바가 열렸다는 건 재료 하나가 골라졌다는 뜻이니, 그 아이템은 `State=Selected`(꺾쇠)여야 해요. 제목도 아이템 이름과 같아야 해요 — 앱은 둘 다 `displayName`을 쓰니 지금 코드(꺾쇠 + "무염버터")가 맞아요. **디자인**이 `752:66999`의 가염버터를 Selected로, 정보 바 제목을 "가염버터"로 고칠게요 (이번 QA에선 안 고침).

2. **아이템 순서: 코드는 최근 담은 순이에요.**
   좋아요, 그대로 두세요. 선반 장면도 최근 순이라 칸 상세에서 같은 재료가 같은 순서로 이어져 보여요. Figma 순서(가염버터 · 요거트 · 치즈 · 계란 · 우유 · 요구르트)는 예시일 뿐 규칙이 아니에요. 나중에 "양 적은 순"(조금 먼저) 같은 정렬이 필요하면 기획과 따로 정해요. `decisions.md`의 "최근 담은 순 — 임시"는 디자인 의견으로는 확정해도 돼요.

3. **빈 칸 디자인이 없어요.**
   맞아요, 빠졌어요. 디자인 의견: 격자 자리에 가운데 정렬로 짧은 안내 한 줄(Round/Body, `text/tertiary`, 예: "아직 담은 재료가 없어요") + 그 아래 `Button/Text` Tinted Small "재료 추가"(머리 `+`와 같은 동작). 그림은 넣지 않아요. 지금 칸 상세로 들어오는 길은 뱃지(개수 ≥ 1)뿐이라 빈 칸은 "마지막 재료를 다 썼어요/지움" 직후에만 생겨요 — 그때 자동으로 뒤로 가지 말고 이 빈 화면을 보여 주는 쪽 추천. **디자인**이 Figma 프레임을 만들고, 문구는 기획 확인 필요 → PM에게 미정으로 올려 주세요.

4. **양념 칸 상세 시안이 없고, 코드는 태그를 숨겨요.**
   코드가 맞아요. `Ingredient Item`에 `Show status` 속성이 있고, 양념은 양을 재지 않으니 끄는 게 컴포넌트 의도예요. 앱에서 확인: 태그 없이 그림 + 이름만, 정보 바에도 막대 없이 `다 썼어요!`만 (스크린샷 `seasoning-*`). 태그가 빠져 줄 높이가 낮아지는 것(133 → 105)도 괜찮아요. **디자인**이 양념 칸 상세 시안 1장(`Show status` 끔)을 추가해 기록으로 남길게요.

---

## 4. 고칠 곳 정리 (PM 전달용)

**코드**
- [높음] 2-8 양 막대 낮은 값 잘림 — 0–18%에서 글자 숨김(손잡이만) 또는 최소 폭 조정. 디자인 예시 나오면 맞추기.
- [중간] 1-1 · 1-2 칸 상세 머리: 버튼 28 · 아이콘 20, Title Row 좌우 20 · 간격 8 (터치 44는 유지). `IconButton` 수정은 다른 화면(정보 바 · 재료 추가)에도 영향 — audit 2-2와 함께.
- [중간] 1-9 `StatusTag` 보통 · 조금 아이콘 palette 렌더링 (임시), 그림 들어오면 교체.
- [중간] 2-4 · 2-4b 막대 안쪽 그림자 (Track gray/200, Fill 단계별) y2.
- [낮음] 1-11 꺾쇠 선 안쪽 정렬, 1-14 이름 낱말 단위 줄바꿈.

**디자인 (Figma)**
- `675:26224` · `752:66999` 태그 `부족` → `조금` (결정 반영), 제목 `유제품, 계란` → `유제품·계란`.
- `752:66999` 가염버터 Selected + 정보 바 제목 "가염버터".
- `Ingredient Item` 인스턴스 Slot 안 그림 긴 변 52로 통일 (슬라이스 치즈 · 요구르트는 Slot 밖으로 나감).
- `Quantity Bar` 낮은 값 예시(0% · 10%), 빈 칸 화면, 양념 칸 상세 시안 추가.
- 정보 바 아래 여백을 안전 영역 기준(34)으로 할지 확정.
- `Icon/illust/positive · caution · warning` 그림 내보내기.

**확인 못 함**
- 재료 그림 (앱에 그림 파일이 없어 회색 자리 그림).
- 막대를 끄는 도중 모습 · 단계 경계 진동 (스크린샷으로 못 잡음, 코드상 `onChanged` · `sensoryFeedback(.selection)`).
- 402pt 폭 기기 (17e만 사용).
