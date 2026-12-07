# 디자인 QA — 공간 아이콘 (Figma 그림으로 교체)

- 날짜: 2026-12-07
- 담당: 디자인 (디자인 QA, 읽기만)
- 대상: 커밋 `15e7e90` "Use custom Figma illustrations for space tab and nav icons"
  - 내 재료 보기 시트 탭 (`SpaceTabBar` ← Figma `Segment Tabs` 1036:1419 / `Underline Tab Item` 1031:1366)
  - 재료 추가 왼쪽 목록 (`CategoryNavItem` ← Figma `Category Nav` 1087:3709 / `Category Nav Item` 1031:1476)
  - 그림: `Icon/illust/broccoli` 962:4217 · `snowflake` 962:4218 · `bread` 962:4219 · `jar` 962:4220
- 스펙: 아이콘 20×20, 원래 색. 탭은 선택된 탭에만 아이콘, 목록은 선택·미선택 모두 아이콘.
- 기기: iPhone 17e 시뮬레이터 (390×844pt, 3x). Debug 빌드 `-derivedDataPath /tmp/fridge-icons-design-dd`.
  - 실행 인자: `-inMemoryStore -seedSampleItems -openSpace <fridge|freezer|pantry|seasoning>`, 추가 화면은 `-openAddIngredient` (+ `-browseSpace seasoning`).
- 개발자 스크린샷(`2026-12-07-space-icons-{sheet,add}-*.png`, 1206×2622 기기)도 함께 봤어요. 새 스크린샷과 같은 모습이에요.
- 측정 방법: 스크린샷 픽셀을 배경과 다른 색 영역으로 잘라 bbox를 재고 3으로 나눠 pt로 적었어요. Figma 값은 `get_design_context` / `get_metadata`, Figma 그림 색은 내려받은 SVG의 fill 값, 앱 그림 색은 에셋 PDF의 색 연산자 값이에요.

## 결론

**통과 (아이콘 교체 자체는 Figma와 일치).** 크기 · 색(틴트 없음) · 선택 상태 규칙 · 검은 선택 줄 · 벡터 선명도 · 잘림 모두 일치해요.
차이 3건은 모두 이번 커밋 전부터 있던 배치 값이에요. 아이콘이 들어오면서 눈에 띄게 된 것이라 함께 적어요.

| # | 항목 | 결과 |
|---|---|---|
| 1 | 아이콘 크기 | 일치 |
| 2 | 아이콘–글자 간격 | 일치 |
| 3 | 세로 정렬 (아이콘 ↔ 글자) | 일치 |
| 4 | 색 (원래 색, 틴트 없음) | 일치 |
| 5 | 탭 선택/미선택 아이콘 규칙 | 일치 |
| 6 | 목록 선택/미선택 아이콘 규칙 | 일치 |
| 7 | 검은 선택 줄 (목록) | 일치 (참고 1건) |
| 8 | 선명도 (벡터) | 일치 |
| 9 | 잘림 | 일치 |
| 10 | 그림 ↔ 공간 대응 | 일치 |
| D1 | 목록 항목 가로 안쪽 여백 4pt (Figma 8pt) → 아이콘·글자가 4pt 왼쪽 | 차이 (중간) — 이전부터 |
| D2 | 목록 줄 간격 52pt (Figma 42pt) | 차이 (낮음) — 이전부터 |
| D3 | 탭 내용 세로 위치 1.7pt 아래 | 차이 (낮음) — 이전부터 |
| — | 탭 글자색 `#000000`/`#989898` (Figma `#1f1f1f`/`#8b8b8b`) | 범위 밖, `docs/decisions.md` 미정에 이미 있음 |

## 항목별

### 1. 아이콘 크기 — 일치

- Figma: 두 컴포넌트 모두 그림 자리 20×20 (`size-[20px]`). 그림 컴포넌트 원본은 24×24이고 인스턴스에서 20으로 줄여 써요.
- 코드: `ItemIcon.image` → `.resizable().scaledToFit().frame(DSSize.s5 × DSSize.s5)` = 20×20. 에셋 PDF는 24×24 아트보드라 같은 비율로 줄어요.
- 화면에서 잰 그림(색이 칠해진 부분) 크기 — 20pt 자리 안:

| 그림 | 앱 탭 | 앱 목록 | Figma 목록 (1x) |
|---|---|---|---|
| broccoli | 18.67 × 15.33 | 18.67 × 15.00 | 18 × 15 |
| snowflake | 15.33 × 16.67 | 15.33 × 16.67 | 16 × 16 |
| bread | 16.67 × 15.33 | 16.67 × 15.33 | 16 × 16 |
| jar | 18.00 × 15.00 | 18.00 × 15.00 | 18 × 15 |

  Figma 쪽은 1x 렌더라 ±1pt 반올림이 있어요. 차이 없음.

### 2. 아이콘–글자 간격 — 일치

- Figma: 두 컴포넌트 모두 `gap 4` (Spacing `1`).
- 코드: 둘 다 `HStack(spacing: DSSpacing.s1)` = 4pt.
- 화면: 20pt 자리 오른쪽 끝 → 글자 첫 획까지 5.3pt (목록 냉장: 자리 끝 44.0pt, 글자 49.3pt). 4pt + 글꼴 왼쪽 여백 약 1.3pt라 값대로예요. 탭 냉장은 그림 끝 → 글자 6.0pt (그림 안쪽 여백 0.67pt 포함).

### 3. 세로 정렬 — 일치

아이콘 그림 중심과 글자 중심의 y 차이 (pt):

| 화면 | 냉장 | 냉동 | 실온 | 조미료 |
|---|---|---|---|---|
| 탭 (선택된 탭) | 0.17 | 0.17 | 0.34 | 0.7 (조미료 글자 모양 때문에 글자 bbox가 낮음) |
| 목록 | 0.33 | 0.33 | 0.67 | 1.0 (같은 이유) |
| Figma 목록 (1x) | 0 | 0 | 0 | 0.3 |

- 목록 선택 줄: 줄 중심 163.0pt, 그림 중심 162.83pt, 글자 중심 162.5pt.
- 0.5pt 안팎은 글자 bbox 차이(한글 받침 유무)라 정렬은 같다고 봐요.

### 4. 색 (원래 색, 틴트 없음) — 일치

- 에셋: `template-rendering-intent: original`, 코드 `.renderingMode(.original)`. 탭의 `.foregroundStyle(Icon.primary)`는 그림에 영향이 없어요 (아래 측정으로 확인).
- Figma SVG fill ↔ 에셋 PDF 색 ↔ 화면 픽셀 (화면 값은 8단위로 묶어 쟀어요):

| 그림 | Figma | PDF | 화면 (흰 배경) | 화면 (검은 선택 줄) |
|---|---|---|---|---|
| broccoli | `#29DA5E` `#023912` | `#29da5e` `#023912` | `#28d858` `#003810` | 같음 |
| snowflake | `#7BECFF` | `#7becff` | `#78e8f8` | — (선택 줄 미측정, 흰 배경과 같은 코드 경로) |
| bread | `#E1C299` `#FFF8D6` | `#e1c299` `#fff8d6` | `#e0c098` + 밝은 면 | — |
| jar | `#FF2200` `#FFB2E3` white | `#ff2200` `#ffb2e3` `#ffffff` | `#f82000` `#f8b0e0` | `#f82000` `#f8b0e0` + 흰 라벨 `#f8f8f8` |

- 검은 줄 위에서도 글자는 흰색(`Text.inverse`)으로 바뀌지만 그림은 같은 색이에요. 틴트 없음.

### 5. 탭 선택/미선택 아이콘 규칙 — 일치

- Figma: "아이콘은 Selected일 때만 보입니다" (1031:1366 설명). Selected 높이 36 + 밑줄 2, Unselected 36.
- 화면: 4개 공간을 각각 열어 확인. 선택된 탭에만 그림이 있고, 나머지 3개 탭은 글자만 있어요 (`tabs-*.png`).
- 선택된 탭 내용(그림+글자)은 탭 가운데: 탭 폭 97.5pt, 내용 중심 48.3pt (가운데 48.75pt).
- 밑줄 2pt 검정, 아래 경계선 1pt — 이전 탭 QA와 같아요.

### 6. 목록 선택/미선택 아이콘 규칙 — 일치

- Figma: Selected·Unselected 모두 Icon 있음.
- 화면: 냉장 선택, 조미료 선택 두 경우 모두 4줄 전부 그림이 보여요 (`nav-*.png`).

### 7. 검은 선택 줄 — 일치 (참고 1건)

- 선택 줄: 87.0 × 34.0pt, x 20pt에서 시작, 배경 `#000000` (`Background.selected`) — Figma `87×34`, `bg-selected black`, 왼쪽 여백 20 과 같아요. 모서리 8 (`DSRadius.s2`, Figma `rounded 8`).
- 글자 흰색, 그림 원래 색.
- **참고 (낮음, 디자인 판단):** broccoli 줄기 `#023912`는 검은 배경과 대비가 약 1.6:1이라 선택 줄 위에서 줄기가 거의 안 보여요. Figma 시안(1087:3709)에서도 똑같이 보이니 구현 차이는 아니에요. 아이콘은 장식이고 글자가 뜻을 전하니 그대로 둬도 돼요. 바꾸려면 디자인에서 그림을 손봐요 (코드 X).

### 8. 선명도 (벡터) — 일치

- 에셋 4개 모두 PDF, MediaBox 24×24, 비트맵 이미지 없음 (`/Subtype /Image` 없음), `preserves-vector-representation: true`.
- 3x 화면을 4배 확대해 보니 가장자리 번짐이 1px 안티에일리어싱뿐이고 계단·흐림이 없어요.

### 9. 잘림 — 일치

- 그림은 모두 20pt 자리 안에 들어가고 잘린 곳이 없어요 (가장 넓은 broccoli 18.67pt).
- 목록 "조미료": 글자 끝 84.3pt, 선택 줄 오른쪽 끝 106.7pt → 22pt 남아요. "…"로 줄지 않아요.
- 탭 선택 상태에서도 글자·그림 모두 탭 폭 안에 들어가요.

### 10. 그림 ↔ 공간 대응 — 일치

fridge→broccoli, freezer→snowflake, pantry→bread, seasoning→jar. Figma `Category Nav` 인스턴스(Fridge/Freezer/Pantry/Seasoning)의 그림과 같아요.

## 차이

### D1. 목록 항목 가로 안쪽 여백 4pt (Figma 8pt) — 차이 (중간)

- Figma `Category Nav Item`: `px 8` (Spacing `2`). 그림 자리 x 28–48pt, 글자 시작 53pt (Category Nav 기준).
- 앱: `.padding(.horizontal, DSSpacing.s1)` = 4pt. 그림 자리 x 24–44pt, 글자 시작 49.3pt → **그림·글자가 4pt 왼쪽**. 검은 줄 왼쪽 끝 → 그림 색 부분까지 4.7pt (Figma 8.7pt)라 그림이 모서리에 붙어 보여요.
- 이 값은 이번 커밋이 아니라 `6723005` (12-04 QA B1 "조미료" 잘림 수정, 당시 시스템 글꼴)에서 8 → 4로 바뀐 거예요. 지금 mr_round 글꼴로는 여백 8이어도 8 + 20 + 4 + 34.3(조미료) + 8 = 74.3pt < 87pt라 들어가요.
- **추천: 코드 고치기.** `CategoryNavItem` 가로 여백을 `DSSpacing.s2`(8)로 되돌리고, "조미료"가 `minimumScaleFactor`로 줄어들지 않는지 다시 확인.

### D2. 목록 줄 간격 52pt (Figma 42pt) — 차이 (낮음)

- Figma `Category Nav`: 줄 높이 34, 간격 8 → 줄 시작 간격 42pt (y 12, 54, 96, 138).
- 앱: 줄마다 `.frame(minHeight: DSSize.s11)`(44pt 터치 영역) + `VStack(spacing: DSSpacing.s2)` → 52pt. 냉장 줄 시작 146pt, 조미료 줄 시작 302pt (3줄 차 156pt).
- 이번 커밋 전부터 있던 값이에요.
- **추천: 코드 고치기 (낮은 순위).** 보이는 줄은 34pt + 간격 8pt(42pt 간격)로 두고, 터치 영역만 `contentShape`로 위아래 넓히기 (탭 바가 39pt 그림 + 44pt 터치로 한 방식과 같게). 44pt 터치 영역을 줄 사이에 겹치기 싫으면 간격 10pt 차이는 그대로 두고 Figma를 맞춰도 돼요 — PM 판단.

### D3. 탭 내용 세로 위치 1.7pt 아래 — 차이 (낮음)

- Figma `Underline Tab Item` Selected: 위 8 + 내용 20 + 아래 8 + 밑줄 2 → 내용 중심이 탭 위에서 18pt.
- 앱: 39pt 틀 가운데 정렬 → 그림 중심 탭 위에서 19.67pt, 글자도 같이 내려가요. 1.67pt 차이.
- 이번 커밋 전부터 있던 값이고, 그림·글자가 함께 움직여 둘 사이 정렬(항목 3)은 맞아요.
- **추천: 코드 고치기 (낮은 순위).** 내용을 위 8pt 기준으로 놓거나(아래쪽에 밑줄·경계선 3pt를 더한 여백), 그대로 두고 다음 탭 QA 때 같이 봐요.

### 범위 밖 (참고)

- 탭 글자색: 선택 `#000000`, 미선택 `#989898` (Figma `#1f1f1f` / `#8b8b8b`). `docs/decisions.md` 미정 항목(토큰 없음)에 이미 있어 이번 판정에 넣지 않았어요.

## 이미지

`docs/qa/screenshots/`:

- `2026-12-07-space-icons-design-sheet-fridge.png`, `-sheet-seasoning.png` — 시트 전체 (iPhone 17e)
- `2026-12-07-space-icons-design-tabs-{fridge,freezer,pantry,seasoning}.png` — 탭 바 확대 (공간별 선택 상태)
- `2026-12-07-space-icons-design-add-fridge.png`, `-add-seasoning.png` — 재료 추가 전체 (냉장 선택 / 조미료 선택)
- `2026-12-07-space-icons-design-nav-fridge.png`, `-nav-seasoning.png` — 왼쪽 목록 확대
- `2026-12-07-space-icons-design-figma-segment-tabs.png` (1036:1419), `-figma-category-nav.png` (1087:3709) — Figma 기준 (MCP가 1x로만 내줘요)

## 하지 않은 것

- Figma · 코드는 고치지 않았어요. 커밋하지 않았어요.
- 움직임(탭 바꿀 때 그림 나타나는 시점)은 이번 범위가 아니라 보지 않았어요 — 확인 못 함.
