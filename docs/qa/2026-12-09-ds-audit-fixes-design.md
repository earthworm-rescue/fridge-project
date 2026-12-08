# 디자인 QA — 디자인 시스템 점검 반영 (`ds-audit-fixes` d263966)

- 날짜: 2026-12-09 · 디자인 담당
- 기준: Figma 컴포넌트 페이지 `UI` 섹션(`814:1011`)의 각 컴포넌트, 다 썼어요 창은 화면 `주방/상세_v1-재료선택`
  - Figma 값은 읽기만 했어요 (반경 · 여백 · 간격 · 색 변수 · 효과 스타일). Figma는 고치지 않았어요.
- 앱: 새 시뮬레이터(iPhone 17, 402×874 @3x)에서 직접 찍었어요.
  - 실행 인자: `-inMemoryStore -skipFirstVisit -seedSampleItems`에 `-openSpace fridge`, `-selectItem milk -showUsedUpDialog`, `-openCompartment dairyEgg -selectItem milk`, `-openAddIngredient`를 붙였어요.
  - 눌림 상태는 시뮬레이터를 누를 수 없어 코드 값과 Figma 값을 비교했어요.
- 개발 전후 비교 묶음(`2026-12-09-dsfix-merge-pairs1/2.png`)도 같이 봤어요.

## 요약

| # | 컴포넌트 | 결과 |
|---|---|---|
| 1 | Button/Text (모서리 · Plain · Filled · 크기) | 통과 (확인 질문 1) |
| 2 | Button/Icon (원 28 · 눌림 바탕) | 통과 (작은 참고 1) |
| 3 | Button/Link (`CompartmentBadge`) | 통과 |
| 4 | 선택 꺾쇠 (`SelectionCorners`) | 통과 (작은 참고 1) |
| 5 | 시트 손잡이 (`SheetHandle`) | 통과 |
| 6 | 시트 머리 (`SheetHeader`) | 통과 (화면에는 아직 안 붙음, 참고 1) |
| 7 | Dialog (여백 · 간격 · 그림자 · 뒤 어둡게) | **차이 2** |
| 8 | 탭 바 (`Shadow/Bar` · 아래 24) | 통과 |
| 9 | 재료 추가 머리 (왼쪽 20 · 간격 8) | 통과 |
| — | 뒤 어둡게 50%가 Figma `bg/dim`과 같은가 | 색은 같음 (검정 50%). 덮는 범위가 달라요 → 7번 |

![화면 5개: 다 썼어요 창 · 칸 상세 · 재료 추가 · 냉장 시트 · 부엌](screenshots/2026-12-09-ds-audit-fixes-design-screens.png)

## 1. Button/Text — 통과

Figma `Button/Text` 27개 변형의 값을 읽어 코드와 맞춰 봤어요.

| 항목 | Figma | 앱 |
|---|---|---|
| 높이 | Large 44 · Medium 40 · Small 28 | 같음 |
| 모서리 | Large · Medium 12 · Small 8 | 같음 |
| 여백 | Large · Medium 좌우 16 위아래 8 · Small 8 / 4 | 같음 |
| 아래 테 | Large · Medium 4 · Small 2 | 같음 |
| 글자 | Body Large · Body · Label | 같음 |
| Plain 글자 | `text/primary` | 같음 |
| Plain 눌림 바탕 | `bg/subtle-pressed` #EAEAEA | 같음 |
| Filled | 바탕 `bg/filled` #CBF302, 테 #BBE01A, 눌림 `bg/filled-pressed` | 같음 |
| 비활성 | 바탕 `bg/disabled` #EAEAEA + 테 #CECECE, 글자 `text/on-disabled` #989898 | 같음 |

- 재료 추가 화면의 비활성 "초기화"(Plain) · "추가하기"(Tinted)를 화면에서 쟀어요.
  - 바탕 #EAEAEA 44pt, 아래 테 #CECECE 4pt, 두 글자 모두 #989898이에요.
- Filled · Medium · Small은 지금 화면에서 쓰지 않아 코드 값만 확인했어요.

![재료 추가 아래 버튼 (비활성)](screenshots/2026-12-09-ds-audit-fixes-design-text-button.png)

- 확인 질문 (고칠 것 아님): 테가 있는 버튼(Tinted · Filled)을 누를 때 모습이 Figma와 달라요.
  - Figma 눌림 변형: 테만 없어지고 버튼은 제자리예요.
  - 앱: 버튼이 2pt 내려가고 테가 뒤로 숨어요.
  - 코드에 "Figma에 움직임 표시가 없어 기존 동작 유지"라고 적혀 있어요. 이 움직임을 그대로 둘지 사용자 · 기획 확인이 필요해요.

## 2. Button/Icon — 통과

- 원 28 · 아이콘 자리 20 · 모두 둥글게 · Subtle 바탕 `bg/subtle` #F5F5F5 · 눌림 `bg/subtle-pressed`(Subtle · Plain 둘 다)가 Figma와 같아요.
- 화면에서 쟀어요: 재료 추가 · 칸 상세의 뒤로 원 x 20–48 · y 106–134, 칸 상세 + 원 x 354–382(오른쪽 여백 20).
- 작은 참고: Figma `Style=Subtle, State=Disabled`는 아이콘이 40%인데 `IconButton`에는 비활성 모습이 없어요. 지금 비활성 아이콘 버튼을 쓰는 화면은 없어요.

## 3. Button/Link (`CompartmentBadge`) — 통과

- 높이 32, 왼쪽 12 · 나머지 4 여백, 4pt 간격, 점 2×2 `brown/500`, 셰브런 원 24(`bg/card-chip`)가 Figma와 같아요.
- 눌림은 알약 바탕만 `bg/subtle-pressed`예요. 비활성은 글자 `text/disabled` · 점과 셰브런 원 40%예요. 둘 다 Figma와 같아요 (코드 확인).
- 셰브런 그림은 SF Symbol이라 Figma 아이콘보다 조금 굵어요. 개발 미정 목록에 이미 있어요 (아이콘 에셋 여부).

![냉장 시트 칸 뱃지(왼쪽) · Figma Button/Link(오른쪽)](screenshots/2026-12-09-ds-audit-fixes-design-link.png)

## 4. 선택 꺾쇠 — 통과

- 칸 상세 그림 칸(Figma `Ingredient Item` 선택): 한 변 12 · 모서리 4 · `rose/400` · 69×69 칸에 맞춰요.
  - 화면에서 쟀어요: 칸 x 20–89 · y 154–223, 꺾쇠 한 변 12.3이에요.
- 선반 선택(Figma `Selected Item`): 한 변 8 · 셀 바깥 4는 그대로예요 (디자인 결정대로).
- 작은 참고: 그림 칸은 새 `SelectionCorners(armLength: 12, placement: .inside)`를 쓰지 않고 `IngredientItem` 안에서 직접 그려요.
  - 그래서 선 반(0.5pt)이 칸 밖으로 나가요. Figma는 선이 안쪽이에요.
  - 눈으로는 차이가 없어요. 컴포넌트 재사용 차원에서 새 API로 바꾸면 좋아요.

![칸 상세 우유 선택 꺾쇠](screenshots/2026-12-09-ds-audit-fixes-design-corners.png)

## 5. 시트 손잡이 — 통과

- 시트 위 끝 62 → 손잡이 78–80 (위 16), 폭 45, 높이 2, 색 #CECECE(`gray/300`)예요. 모두 Figma Grabber와 같아요.

## 6. 시트 머리 (`SheetHeader`, Figma `814:1230`) — 통과 (코드)

- Grabber 34 + Title Row 48(좌우 20 · 위아래 8 · 간격 8), 제목 `Round/Title`이 같아요.
- `Show back` · `Show title row` · `Actions` 속성과 맞는 인자가 있어요.
- 화면에는 아직 안 붙어 있어요 (개발 메모대로). 같은 모양을 손으로 만든 재료 추가 · 칸 상세 머리로 확인했어요 → 9번.
- 참고: 뒤로 버튼은 터치 영역 바깥 8을 당겨 Figma 위치에 맞추지만, `actions`에 `IconButton` 하나를 넣으면 오른쪽 여백이 28(20 + 8)로 보일 거예요.
  - 칸 상세처럼 바깥 여백 12로 줄이거나, 머리 안에서 같은 방식으로 당겨야 해요. 화면에 붙일 때 확인 부탁해요.

![Figma Sheet Header(왼쪽) · 재료 추가 · 칸 상세 머리](screenshots/2026-12-09-ds-audit-fixes-design-header.png)

## 7. Dialog — 차이 2

![Figma 주방/상세_v1-재료선택(왼쪽) · 앱 다 썼어요 창(오른쪽)](screenshots/2026-12-09-ds-audit-fixes-design-dialog.png)

맞는 것:

- 폭 320 (x 41–361), 모서리 32, 흰 바탕이에요.
- 여백 24 · 제목–버튼 16 · 버튼 사이 8이에요 (코드).
- 그림자 `Shadow/Float` (0/0/16, 검정 8%)이고, 보조 글자 `text/tertiary` #989898이에요.
- 주 버튼 높이 44 + 테 4예요.
- 뒤 어둡게 색: 흰 시트 위에서 #808080이에요. Figma(#7F7F7F)와 같은 검정 50% = `bg/dim`이에요.

**차이 A — 시트 위 띠가 어두워지지 않아요.**

- Figma는 화면 전체(상태 막대 · 시트 위 부엌 띠 포함)를 `Dim` 50%로 덮어요.
  - 그 아래에도 시트 뒤 `Dim`이 하나 더 있어서, 시트 위 띠는 아주 어두워요 (#3F3E35).
- 앱은 창의 어둡게가 시트 안에만 깔려서, 시트 위 띠(y 0–62)는 시트를 띄울 때의 색 그대로예요 (#CCC2BE).
  - 다 썼어요 창이 없는 냉장 시트와 같은 색이에요.
- 그래서 앱에서는 위쪽이 밝게 떠 보여요. 50%로 진해진 뒤라 시트와 띠의 차이가 더 눈에 띄어요.
- 제안: 어둡게를 화면 전체(시트 위까지)에 덮기.

**차이 B — 창 높이와 놓이는 자리가 달라요.**

| | Figma | 앱 |
|---|---|---|
| 창 위치 | y 325–549 (높이 224) | y 344–558 (높이 214) |
| 위 끝 → 첫 줄 글자 | 30 | 25.7 |
| 둘째 줄 글자 → 주 버튼 | 26 | 21 |

- 두 줄 사이(32)와 주 버튼 → 보조 글자(19 · 18), 보조 글자 → 아래 끝(40 · 38.6)은 같아요.
- 원인은 제목 두 줄의 위아래 반줄 여백이에요.
  - Figma는 `Round/Headline` 줄 높이 32를 첫 줄 위 · 끝 줄 아래에도 반씩 두는데, 앱은 줄 사이에만 둬요 (약 4.5 + 4.5 = 9pt 차이).
  - 툴팁에서 "줄 높이 28(위아래 반씩 더함)"로 고친 것과 같은 문제예요.
- 자리: Figma는 창을 화면 전체 가운데(874 기준)에, 앱은 안전 영역(62–840) 가운데에 놓아요.
  - 높이 차이와 겹쳐서 19pt 아래에 있어요.
- 제안: 제목에 위아래 반줄 여백을 더하고, 창을 화면 전체 가운데에 놓기.

## 8. 탭 바 — 통과

- 그림자는 `DSShadow.bar`(0/8/40 → radius 20, 검정 12%)로 Figma `Shadow/Bar`와 같아요.
- 위 16 · 아래 24로 Figma 92 높이와 같아요 (코드).
- 화면 유리 바탕 아래 끝은 약 852pt예요. 그림자 번짐 때문에 ±2pt 안에서만 잴 수 있었어요.

## 9. 재료 추가 머리 — 통과

- 뒤로 원 x 20–48 (왼쪽 20), 제목 글자 시작 58 (틀 56 + 글자 옆 여백 약 2) → 버튼–제목 8이에요.
- 원 y 106–134 (시트 위 62 + 34 + 10)이에요. 칸 상세 머리도 같은 값이에요. Figma Sheet Header와 같아요.

## Figma 쪽에 필요한 것 (고치지 않았어요 — 확인 부탁)

1. `Flow` 페이지 `Used Up Dialog` 화면의 `Dim` 두 개는 색 변수 없이 검정 50%예요. `semantic/bg/dim`에 묶으면 좋아요.
   - 같은 모양의 `Screen` 페이지 `주방/상세_v1-재료선택`은 묶여 있어요.
2. 효과 스타일 `Shadow/Bar` 색(검정 12%)은 변수가 아니에요. `Shadow/Float` · `Shadow/Toast`는 `shadow/ambient`를 써요. 맞출지 정하기.
3. Dialog 폭 320 · 손잡이 폭 45는 변수 없는 고정 값이에요 (개발 미정 목록과 같음). Size 토큰으로 만들지 정하기.

## 정리

- 고칠 것 (개발): Dialog 2가지.
  - 어둡게를 시트 위 띠까지 덮기.
  - 제목 위아래 반줄 여백 더하기와 화면 가운데에 놓기 (높이 224, y 325).
- 확인 질문: 테 있는 버튼을 누를 때 2pt 내려가는 움직임을 그대로 둘지.
- 작은 참고: 그림 칸 꺾쇠를 새 `SelectionCorners(.inside)`로, `SheetHeader` 오른쪽 아이콘 버튼 여백, `IconButton` 비활성 모습.
- 나머지(Button/Text · Button/Icon · Button/Link · 손잡이 · 머리 · 탭 바 · 재료 추가 머리)는 Figma와 같아요.
