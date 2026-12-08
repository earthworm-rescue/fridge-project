# 재료 추가 · 고른 재료 — 디자인 QA (2026-12-07)

- 브랜치: `add-ingredient-picks` (4bb1a0e), 워크트리에서 xcodegen → 빌드 (derived data `/tmp/fridge-design-add-dd`)
- 범위: Selectable Card `Selected` · `Added`, `N개 추가하기`, 새 `Chip` + 한 줄 가로 스와이프 칩 줄, 왼쪽 공간 목록 주황 점, "이미 추가한 재료예요." 토스트, `Toast` 새 모양
- Figma (읽기만): 화면 `898:54565`(2개 고름) · `898:57900`(많이 고름) · `1116:25054`(토스트) · `770:70384`(0개 Bottom Bar), 컴포넌트 `Selectable Card` `1091:5303` · `Chip` `1065:1803` · `Toast` `814:1173`
- 방법: `use_figma` 읽기 전용으로 레이어마다 크기 · 위치 · 변수 연결 · 효과를 읽고, 앱은 새 시뮬레이터 `Design Add iPhone`(iPhone 17, 402pt, iOS 27.2) 스크린샷(@3x)을 픽셀로 쟀어요. 표기는 main `docs/qa/2026-12-07-design-system-audit-values.md`와 같아요 (`{2}` = 변수 연결, **날값** = 변수 없음, 그림자 blur ↔ SwiftUI radius ≈ blur ÷ 2).
- 실행: `-inMemoryStore -seedSampleItems -openSpace fridge -openAddIngredient` + `-pickIngredients …` / `-showAddedToast`.
  - 샘플 재료에 `sliced_cheese` · `egg`가 이미 들어 있어 Figma처럼 "슬라이스 치즈 · 계란 고름"은 만들 수 없어요(Added가 우선). 그래서 `mozzarella,strawberry_milk`(2개)와 7개(`…,king_oyster_mushroom,ricotta,brie,enoki_mushroom,onion`)를 골랐어요. 모양 비교에는 문제없어요.
- Figma · 코드 · 기존 문서는 고치지 않았어요. 커밋하지 않았어요. 백업 페이지 `1057:1007`은 열지 않았어요.

> 참고: 앱의 재료 그림은 아직 내보내지 않아 **자리 그림**(회색 둥근 네모 + 첫 글자, `IngredientIllustration.swift:5`)이에요. 그림 자체 비교는 확인 못 함, 그림 **칸 크기**만 쟀어요.

## 요약

| 결과 | 개수 |
|---|---|
| 일치 | 31 |
| 차이·높음 | 0 |
| 차이·중간 | 3 (토스트 높이 46 vs 54 → 코드 · Added 그림 흐림 → Figma · 0개 추가 버튼 켜짐 → Figma) |
| 차이·낮음 | 9 (그중 3개는 이번 변경 아님: 격자 · 시트 세로 1pt · 화살표 아이콘) |
| 확인 못 함 | 5 |

이번 변경 밖의 `초기화` 글자색(차이·중간)은 세지 않았어요 (감사 문서 2-1).

가장 눈에 띄는 것은 **토스트가 Figma보다 8pt 낮아요** (46 vs 54). 한 줄 글자의 줄 높이가 28이 아니라 글꼴 기본값(약 22)으로 잡히기 때문이에요 → 코드 고침 추천. 나머지는 대부분 1pt 안팎이거나 Figma 정리 거리예요.

스크린샷 (`docs/qa/screenshots/`):

| 파일 | 내용 |
|---|---|
| `2026-12-07-add-picks-design-2-full.png` | Figma `898:54565` ↔ 앱 2개 고름, 전체 |
| `2026-12-07-add-picks-design-many-full.png` | Figma `898:57900` ↔ 앱 7개 고름, 칩 줄 잘림 |
| `2026-12-07-add-picks-design-toast-full.png` | Figma `1116:25054` ↔ 앱 `-showAddedToast` |
| `2026-12-07-add-picks-design-0-bottom.png` | Figma `770:70384` ↔ 앱 0개 버튼 줄 |
| `2026-12-07-add-picks-design-selected-card.png` | Selected 카드 6배 |
| `2026-12-07-add-picks-design-added-card.png` | Added 카드 6배 (자르기 위치만 맞춤, 세로 위치 비교용 아님) |
| `2026-12-07-add-picks-design-nav-dot.png` | 냉장 항목 + 주황 점 6배 |
| `2026-12-07-add-picks-design-chips.png` | 칩 2개 4배 |
| `2026-12-07-add-picks-design-buttons.png` | `초기화` · `2개 추가하기` 3배 |
| `2026-12-07-add-picks-design-toast.png` | 토스트 4배 |

---

## 1. Selectable Card `1091:5303` ↔ `DS/IngredientSelectCard.swift`

Figma 변수 연결은 지난 점검 뒤 많이 좋아졌어요: Name = `Round/Body` 스타일, 여백 `{1}` · 간격 `{0_5}` · 모서리 `{2}` · 테 `{1}` · Check 모서리 `{full}` 모두 연결.

| 속성 | Figma | 앱 (측정) · 코드 | 결과 |
|---|---|---|---|
| 카드 크기 | 60×90, 두 줄 이름 60×110 | 60×90 / 두 줄 카드 196–256 × 187.3–296 (≈60×109) | 일치 |
| 카드 모서리 · 테 | 8 `{2}` · 1 안쪽 `{1}` | `DSRadius.s2` · `DSBorderWidth.s1` (`:49-50`) | 일치 |
| Selected 테 · 점 색 | `border/selected` #ffb2e3 | 같은 토큰, 측정 #ffc2e9(가장자리 섞임) | 일치 |
| Added 테 · 점 색 | `border/added` #7becff | 같은 토큰 | 일치 |
| 바탕 | 없음 | 없음 | 일치 |
| 위아래 여백 · 그림–이름 간격 | 4 `{1}` · 2 `{0_5}` | `s1` · `s0_5` | 일치 |
| 이름 글자 | Round/Body 16/20, `text/primary` | `DSFont.body`, `Text.primary` | 일치 |
| Check 점 | 12×12, `{full}`, 체크선 `icon/inverse` 0.75 | `DSSize.s3`, 0.75 선, Figma 벡터 좌표 그대로 | 일치 |
| Check 위치 | **x 43 · y 4** (절대 위치, 오른쪽·위 고정) → 바깥 가장자리에서 **위 4 · 오른쪽 5** (테 안쪽에서 재면 3 · 4) | `.padding(.top, s1)` · `.padding(.trailing, s1)` → 측정 위 4.0 · 오른쪽 4 | 위 일치 / **오른쪽 차이·낮음 (1pt)** — 질문 3 |
| Selected · Added 그림 칸 | `Illustration Area` **58×58 → 그림 칸 50** (Default는 60 → 52). 원인: 이 두 variant만 `strokesIncludedInLayout = true`라 테 1pt씩이 안쪽을 밀어요. 이름도 y 66 → 65, 폭 60 → 58 | 상태와 관계없이 칸 60, 그림 맞춤 52 (`:27-28`), 측정 자리 그림 52pt | **차이·낮음 (2pt)** — 질문 4 |
| Added 흐림 | Name만 40% (**날값**). 그림 영역 불투명도 1 | 그림 + 이름 둘 다 40% (`:43`) | **차이·중간 (Figma 쪽)** — 질문 1 |
| 상태 전환 움직임 | 정의 없음 | 즉시 바뀜 (`PressDimStyle` 눌림 0.6) | 확인 못 함 (기준 없음) |
| 그림 자체 | Illust 인스턴스 | 자리 그림 | 확인 못 함 (에셋 미내보냄) |
| 격자 | 열 x 132 · 195.5 · 259 · 322.5 (간격 3.5), 오른쪽 끝 382.5 | 132 · 196 · 260 · 324 (간격 4), 끝 384 | 차이·낮음 (마지막 열 +1.5pt) — 이번 브랜치 변경 아님 |

## 2. 버튼 줄 · `N개 추가하기` (Bottom Bar `898:57123`, `770:70384`)

| 속성 | Figma | 앱 (측정) · 코드 | 결과 |
|---|---|---|---|
| Bottom Bar 여백 · 간격 | 위 20 `{5}` · 좌우 20 · 아래 4 `{1}`, 칩 줄–버튼 12 `{3}` | 같음 (`AddIngredientView.swift:174-179`) | 일치 |
| 높이 | 칩 있음 108 (732–840) / 없음 68 | 칩 752–780, 버튼 792–840(아래 테 4 포함) — Figma와 같은 y | 일치 |
| `초기화` | Plain Large 115×44 | `frame(width: 115)` | 일치 (폭) |
| `초기화` 글자색 | `text/primary` #000 (Default) · `text/on-disabled` #989898 (Disabled) | `Text.secondary` #7d7d7d · 비활성 `Text.disabled` #eaeaea (거의 안 보임) | 차이·중간 — **이번 변경 아님**, 감사 문서 2-1 그대로 |
| 추가 버튼 글자 | 1개 이상 `2개 추가하기` · `17개 추가하기`, 0개 `추가하기` | `2개 추가하기` · `7개 추가하기` · 0개 `추가하기` | 일치 |
| 추가 버튼 크기 · 바탕 · 테 | Tinted Large 239×44, `bg/tinted`, 아래 테 4 `shadow/tinted` | 측정 792–840, 같은 토큰 | 일치 |
| 0개일 때 추가 버튼 | **Default(분홍, 켜짐)** | **비활성**(회색 `bg/disabled` + `text/on-disabled`) | **차이·중간 (Figma 쪽)** — 질문 2, 디자인 고침 추천 |
| 화살표 아이콘 | `Icon/stroke/arrow_curl` (손그림) | SF `arrow.turn.down.right` | 차이·낮음 — 이번 변경 아님 (임시 SF Symbol) |

## 3. Chip `1065:1803` + 칩 줄

| 속성 | Figma | 앱 (측정) · 코드 | 결과 |
|---|---|---|---|
| 크기 · 모서리 | 높이 28, `{full}` | 측정 752.3–779.7 (28), `Capsule` | 일치 |
| 바탕 · 글자색 | `bg/chip` #87402e · `text/on-chip` #29da5e | `Background.chip` · `Text.onChip` (같은 값) | 일치 |
| 여백 · 간격 | 4 / 8 / 4 / 8 `{1}{2}`, 글자–✕ 2 `{0_5}` | `s1` · `s2` · `s0_5` | 일치 |
| 글자 | **Round/Body 16/20 (이제 연결됨)** | `DSFont.body` | 일치 (지난 감사의 "글자 스타일 없음" 해결) |
| ✕ 아이콘 | `Icon/stroke/close` 16 `{4}`, 그림 9.33×9.33 손그림 | 틀 16, SF `xmark` 11pt bold → 측정 9.0×9.0 | 차이·낮음 (크기는 같고 선 모양만 다름, 임시 SF Symbol) — 질문 6 |
| ✕ 누르는 영역 | — | 44pt (`:37`) | 일치 (규칙) |
| 칩 사이 간격 | 4 (**날값**, `Chips` 프레임) | `s1` = 4, 측정 131 → 135 | 일치 (값) — 디자인 고침: `{1}` 연결 |
| 칩 줄 좌우 | 20, 넘치면 화면 끝에서 잘림 (`898:57900` 6번째 칩 x 447) | `contentMargins` 20, 스크롤 막대 없음, 오른쪽 칩이 402에서 잘림 | 일치 |
| 칩 글자 | `슬라이스치즈` (띄어쓰기 없음) | 카탈로그 이름 그대로 `모짜렐라 치즈` · `새송이 버섯` (띄어쓰기 있음) | 차이·낮음 — 디자인 고침 추천: Figma 칩 글자를 카탈로그 이름 `슬라이스 치즈`로 (카드도 그 띄어쓰기로 두 줄을 나눠요) |
| 새 칩으로 스크롤 | 정의 없음 | 늘 때만 끝으로 스크롤 (결정 2026-12-07) | 확인 못 함 (움직임 기준 없음, 실행 인자로 미리 고른 상태라 스크롤은 안 일어남) |

## 4. 왼쪽 공간 목록 · 주황 점 (Category Nav `1087:3709`, Item `1031:1476`)

| 속성 | Figma | 앱 (측정) · 코드 | 결과 |
|---|---|---|---|
| 점 | `Dot` 4×4, `bg/indicator` #ff4e00, 크기 `{1}`, 글자 뒤 간격 4 `{1}` | `DSSize.s1` 원, `Background.indicator`, HStack 간격 `s1` | 일치 |
| 점 위치 | 냉장 항목 안 x 65 · y 15 → 화면 85–89 × 172–176 | 84.7–88.7 × 171–175 | 일치 (−0.3pt 가로; 세로 −1은 아래 행의 화면 전체 1pt 차이와 같음) |
| 언제 보임 | `898:54565` · `57900` · `1116:25054` 모두 냉장에만 | 그 공간에서 지금 고른 칩이 있을 때 (0개 화면에서 꺼짐 확인) | 일치 |
| Label 글자 | **Round/Body Large 18/28 (이제 연결됨)** | `DSFont.bodyLarge` 18/28 | 일치 (지난 감사의 18/26 차이 해결) |
| 항목 크기 · 모서리 · 여백 | 87×34, 8, 4/8/4/8 | 같음, 측정 x 20–107 | 일치 |
| 화면 세로 위치 | 냉장 항목 y 157–191, 첫 카드 y 189 | 156–190, 첫 카드 187.3 | 차이·낮음 (1~1.7pt 위) — 이번 변경 아님(시트 머리 영역). 다음 시트 QA에서 함께 봐요 |

## 5. Toast `814:1173` + "이미 추가한 재료예요." (`1116:27737`)

| 속성 | Figma | 앱 (측정) · 코드 | 결과 |
|---|---|---|---|
| 바탕 · 테 | `bg/inverse` #2e2e2e · `border/strong` #000 1 안쪽 | 같은 토큰, 측정 바탕 #2e2e2e · 검정 테 | 일치 |
| 모서리 · 여백 · 간격 | 16 `{4}` · 12 사방 `{3}` · 내용–동작 8 `{2}` · 아이콘–글 4 `{1}` | `DSRadius.s4` · `s3` · `s2` · `s1` | 일치 |
| 문구 | Round/Body Large 18/28, `text/inverse`, 최대 폭 257 | `DSFont.bodyLarge`, `Text.inverse`, `HuggingWidth(max: 257)` | 일치 |
| 폭 | 187 (= 12 + 161 + 12 + 테 2: `strokesIncludedInLayout`) · 가운데 x 107.5 | 측정 184.3 (109–293.3), 가운데 | 차이·낮음 (−2.7pt, 대부분 Figma 테 2pt) |
| **높이** | **54** (12 + 28 + 12 + 테 2) | **46** (측정 714–760) | **차이·중간 (−8pt)** — 한 줄 `Text`는 `lineSpacing`만 받아 줄 높이가 글꼴 기본값(≈22)이 돼요 (`TextStyle.swift:41-54`). 코드 고침: 문구(또는 `Content`)에 최소 높이 28(`DSSize.s7`) |
| 위치 | 위 707 · 아래 761, 버튼 위 **31** | 아래 760, 버튼 위 **32** (`AddIngredientView.swift:158`), 위 714 | 아래 차이·낮음 (1pt) — 질문 5. 높이를 고치면 위도 708로 맞아요 |
| 그림자 | `shadow/ambient` (#000 8%) · y 8 · blur 14 | `Primitive.black` 0.08 · radius 7 · y `s2` (`Toast.swift:74`) | 일치 (값) — 토큰 없음: `docs/tokens.json`에 `shadow/ambient`가 아직 없어 코드는 날값 0.08. 변수 내보내기 → `gen_tokens.py` 뒤 `DSColor.Shadow.ambient`로 (코드 고침, 낮음) |
| 배경 흐림 · Glass | `BACKGROUND_BLUR` 10 · `GLASS` 4 (지난 감사표에 없던 효과) | 없음 | 확인 못 함 — 바탕이 불투명(100%)이라 배경 흐림은 보이지 않고, Glass 4는 1x 스크린샷에서 차이가 안 보여요. 디자인 고침 추천: 불투명 바탕에서 효과가 없으니 두 효과를 지우거나, 쓰려면 바탕 투명도를 정해 주기 |
| 동작 버튼 | Tinted Small 28, 모서리 8, 아래 테 2 | `ToastActionStyle` 같은 값 (이 토스트는 동작 없음) | 일치 (값) — 남은 일: `TextButtonStyle(.tinted, size: .small)`로 합치기 (감사 문서 A-1 뒤) |
| 아이콘 `check_circle` | 20 칸, 분홍 원 ≈16.7 (`primitive/rose/300`) + 흰 체크 ≈6.7 | SF `checkmark.circle.fill` 17pt, palette 흰 + `Background.accent`(= rose300) → 측정 원 17.0 · 체크 7.7 | 일치 (크기 · 색), 손그림 모양만 다름 — 질문 6 |
| 나타남 · 사라짐 | 정의 없음 | 아래에서 올라오며 투명도, `.snappy(0.25)`, 4초 | 확인 못 함 (Figma 움직임 기준 없음) |

---

## 6. 개발 질문에 대한 디자인 의견

### 질문 1 — Added: Figma는 이름만 40%, 스펙은 그림·글자 40%

- **의견: 그림 + 이름 둘 다 40% (지금 코드)가 맞아요. Figma를 고쳐요.**
- 이유: `Selectable Card` 설명에도 "그림·글자 40%"라고 적혀 있고, Added는 "다시 고를 수 없음"이라 카드 내용 전체가 물러나 보여야 Selected(분홍)와 한눈에 갈려요. 그림이 진하면 고를 수 있는 카드처럼 보여요. 테두리 · 체크는 흐리지 않는 지금 코드도 맞아요(상태 표시는 또렷하게).
- 디자인 할 일: Added variant `Illustration Area`(1111:9359)에도 불투명도 40%. 40%를 변수로 둘지는 선택(지금 Name도 날값).

### 질문 2 — 0개: Figma `770:70384`는 추가 버튼 분홍·켜짐, 스펙은 비활성

- **의견: 비활성 (지금 코드). Figma `770:70384`의 Primary를 `State=Disabled`로 바꿔요.**
- 이유: 고른 게 없으면 눌러도 아무 일이 없어요. 분홍은 "눌러 보세요"라는 신호라 헛누름을 만들어요. `초기화`는 이미 Figma에서도 Disabled라 둘을 맞추는 게 자연스러워요.
- 덧붙임 (이번 변경 아님, 감사 문서 2-1): 비활성 Plain 글자가 앱에서 #eaeaea라 거의 안 보이고(Figma `text/on-disabled` #989898), Tinted 비활성 아래 테가 #eaeaea(Figma `shadow/neutral` #cecece)예요. 0개 화면에서 두 차이가 같이 보이니 그 작업 때 함께 고쳐요.

### 질문 3 — 체크 점 위 여백: Figma 3, 코드 4

- Figma 실제 값은 `Check` x 43 · y 4 (절대 위치) → **바깥 가장자리 기준 위 4 · 오른쪽 5**예요. "3"은 1pt 테 안쪽에서 잰 값이에요. 그래서 위는 코드와 같고, **오른쪽이 1pt 달라요** (코드 4).
- **의견: 위 4 · 오른쪽 4 (지금 코드)로 두고 Figma `Check` x를 44로 옮겨요.** 4단위이고 위·오른쪽이 같아 점이 모서리에 똑바로 앉아요. 차이·낮음.

### 질문 4 — Selected에서 그림이 작아짐 (버터 44.6 → 41.17)

- 원인: Selected · Added variant만 `strokesIncludedInLayout`이 켜져 테 1pt가 안쪽을 밀어요 → 그림 영역 60 → 58, 그림 칸 52 → 50 (−4%), 그림 인스턴스는 −7.7%(44.6 → 41.17), 이름도 1pt 위로 · 폭 58.
- **의견: 한 크기 유지 (지금 코드). Figma에서 두 variant의 "Strokes included in layout"을 꺼요.** 고를 때마다 그림이 2~4pt 줄었다 커지면 떨려 보여요. 선택 표시는 테두리 · 체크로 충분해요.
- 앱 그림이 아직 자리 그림이라 실제 그림 크기는 확인 못 함 (자리 그림 칸 52pt는 측정으로 확인).

### 질문 5 — 토스트가 버튼 위 31 (Figma) vs 32 (코드)

- **의견: 32 (지금 코드). Figma 토스트 아래 끝을 761 → 760으로 맞춰요.**
  - Figma 토스트 높이 54는 테 2pt가 레이아웃에 들어간 값이에요. Toast 컴포넌트의 `strokesIncludedInLayout`을 끄면 52가 되고, 위 708 · 아래 760 · 버튼까지 32로 4단위에 맞아요.
- **더 큰 차이는 앱 쪽 높이예요**: 앱 토스트는 46pt(위 714)로 Figma보다 8pt 낮아요. 한 줄 문구의 줄 높이가 28이 아니라 ≈22로 잡혀서예요. 코드 고침 추천: `Toast` 문구 줄에 최소 높이 `DSSize.s7`(28). (같은 원인이 다른 한 줄 `dsFont` 글자에도 있을 수 있어요 — 칩은 28로 잰 결과 영향이 거의 없었어요.)

### 질문 6 — 손그림 아이콘 대신 SF Symbol, 한 겹 휴지통이 흰색

- `check_circle`: 크기(원 17 vs 16.7) · 색(흰 체크 + rose300) 모두 맞아요. 임시로 충분해요.
- 칩 ✕: 크기 9.0 vs 9.33으로 같고, 굵은 SF 선이라 손그림보다 단단해 보이는 정도. 임시로 충분해요.
- 한 겹 심볼(`trash.fill`, 지금 장보기 토스트의 `basket.fill`도 같음): palette의 첫 색(흰)으로만 그려져요. Figma `Icon/illust/trash`는 회색 두 톤(#cecece 몸통 `primitive/gray/300` + #989898 줄 `gray/500`)이라 어두운 토스트 위에서 흰 아이콘은 너무 튀어요.
- **의견 (둘 다):**
  1. 디자인: `Icon/illust/*`(check_circle · trash · basket) · `Icon/stroke/close` · `arrow_curl`을 PDF/SVG로 내보내 `.xcassets`에 넣어요 → 코드는 원래 색 그대로(`renderingMode(.original)`) 써요. 이게 진짜 해결이에요.
  2. 그 전까지 코드: 한 겹 심볼이면 흰 대신 회색(`Primitive.gray300`) 한 색으로 그려 Figma 인상에 가깝게. 낮음.

---

## 7. 고칠 곳 정리

### 디자인 (Figma) — 디자인 담당

| # | 무엇 | 노드 | 심각도 |
|---|---|---|---|
| D1 | Added variant `Illustration Area` 불투명도 40% | `1091:5292` › `1111:9359` | 중간 |
| D2 | 0개 Bottom Bar Primary → `State=Disabled` | `770:70384` › `1080:7902` | 중간 |
| D3 | Selected · Added variant "Strokes included in layout" 끄기 (그림 칸 52 유지) | `1091:5281` · `1091:5292` | 낮음 |
| D4 | `Check` x 43 → 44 (세 variant) | `1091:5277` · `5288` · `5299` | 낮음 |
| D5 | Toast "Strokes included in layout" 끄기 → 52pt, 화면 토스트 y 708 (버튼 위 32) | `814:1173`, `1116:27737` | 낮음 |
| D6 | Toast `BACKGROUND_BLUR` 10 · `GLASS` 4 정리 (불투명 바탕에서는 효과 없음) | `814:1173` | 낮음 |
| D7 | `Chips` 프레임 간격 4 → `{1}` 연결 (세 화면) | `898:57779` · `898:60474` · `1116:25925` | 낮음 |
| D8 | 칩 글자를 카탈로그 이름(`슬라이스 치즈`)으로 | 세 화면 Chip 인스턴스 | 낮음 |
| D9 | 아이콘 에셋 내보내기 (`check_circle` · `trash` · `basket` · `close` · `arrow_curl`) | Component 페이지 | 낮음 (질문 6) |

### 코드 — 개발 담당

| # | 무엇 | 파일 | 심각도 |
|---|---|---|---|
| C1 | 토스트 문구 줄 최소 높이 28 (`DSSize.s7`) → 토스트 46 → 52pt | `DS/Toast.swift:50-55` | 중간 |
| C2 | 한 겹 SF Symbol 아이콘을 회색 한 색으로 (에셋 들어오기 전 임시) | `DS/Toast.swift:43-47` | 낮음 |
| C3 | 그림자 색을 `DSColor.Shadow.ambient` 토큰으로 (변수 내보내기 → `gen_tokens.py` 뒤) | `DS/Toast.swift:74` | 낮음 |

### 그대로 두기 (코드가 맞음)

- Added 그림 + 이름 40% (질문 1), 0개 비활성 (질문 2), 체크 위 4 · 오른쪽 4 (질문 3), 그림 한 크기 (질문 4), 토스트–버튼 32 (질문 5).

### 이번 변경과 무관하게 본 것 (참고)

- `초기화` Plain 글자색 · 비활성 글자색, Tinted 비활성 테 색 — 감사 문서 2-1 (차이·중간/낮음).
- 재료 격자 간격 4 vs 3.5 (마지막 열 +1.5pt), 시트 내용 전체 1~1.7pt 위 — 시트 머리 영역 QA 때 함께.
- 추가 버튼 화살표 SF Symbol (`arrow_curl` 에셋 대기).

## 8. 확인 못 함

- 재료 그림 자체 (앱이 자리 그림).
- 움직임: 카드 상태 전환, 새 칩으로 스크롤, 토스트 등장 · 4초 — Figma에 움직임 기준이 없어요.
- Toast `GLASS` 효과가 실제로 보이는 차이 (불투명 바탕, Figma 1x 스크린샷에서 구분 안 됨).
- VoiceOver 동작 (디자인 QA 범위 밖, QA 담당).

## 9. 진행 메모

- 이 머신의 부하(load average 500~900)로 `simctl` 스크린샷 · 실행이 여러 번 멈췄어요. 시뮬레이터를 한 번 껐다 켜고 다시 찍었어요. 상태 표시줄 덮어쓰기는 끝내 멈춰서 빼고 찍었어요(앱 화면 비교에는 영향 없음).
- 시뮬레이터 `Design Add iPhone` (30CF9F46-F0C6-4D94-A469-214B741E4209)는 남겨 두었어요.
