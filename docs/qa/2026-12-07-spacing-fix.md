# QA — 간격 수정 (디자인 QA D1–D3)

- 날짜: 2026-12-07
- 담당: QA
- 대상: 커밋 `b855504` "Match Figma spacing in category nav and space tabs (design QA D1-D3)"
  - 원래 차이: `docs/qa/2026-12-07-space-icons-design.md` D1 · D2 · D3
- 기기: iPhone 17 시뮬레이터 (402×874pt, 3x). Debug 빌드 `-derivedDataPath /tmp/fridge-spacing-qa-dd CODE_SIGNING_ALLOWED=NO`.
  - 실행 인자: `-inMemoryStore -seedSampleItems -openSpace <공간>`, 추가 화면은 `-openAddIngredient` (+ `-browseSpace seasoning`).
- 측정: 스크린샷 픽셀을 색으로 잘라 bbox를 재고 3으로 나눠 pt로 적었어요. 탭은 시뮬레이터 탭 입력(pt 좌표), 결과는 검은 선택 줄 위치로 판정했어요.

## 결론

**통과.** 세 수정 모두 Figma 값과 맞고, 테스트 두 묶음 통과, 모든 줄 탭 정상, "조미료" 잘림 없음, 두 화면 회귀 없음. 버그 0건. 참고 1건 (시스템 터치 여유, 아래).

| # | 항목 | 결과 |
|---|---|---|
| 1 | 앱 테스트 (`Fridge` 스킴) | 통과 — 49개 / 11 묶음 |
| 2 | DesignSystem 패키지 테스트 | 통과 — 18개 / 6 묶음 |
| 3 | D1 목록 항목 가로 여백 8pt | 통과 |
| 4 | D2 목록 줄 간격 42pt, 터치 44pt | 통과 |
| 5 | D3 탭 내용 1.67pt 위로 | 통과 |
| 6 | 목록 줄 탭 (가운데 · 가장자리 · 겹치는 곳) | 통과 — 15회 모두 맞는 공간 |
| 7 | "조미료" 잘림 | 통과 (기본 · xLarge) |
| 8 | 회귀 (공간 시트 · 재료 추가) | 없음 |
| 9 | 큰 글자 (xLarge, 기본보다 한 단계 위) | 통과 |

## 항목별

### 1–2. 테스트

- `xcodebuild test -project Fridge.xcodeproj -scheme Fridge -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath /tmp/fridge-spacing-qa-dd CODE_SIGNING_ALLOWED=NO` → `Test run with 49 tests in 11 suites passed`, `** TEST SUCCEEDED **`.
- `cd Packages/DesignSystem && xcodebuild test -scheme DesignSystem -destination 'platform=iOS Simulator,name=iPhone 17'` → `Test run with 18 tests in 6 suites passed`, `** TEST SUCCEEDED **`.

### 3. D1 목록 항목 가로 여백 — 통과

냉장 선택 상태, 재료 추가 화면 (`qa-add-fridge.png`):

| 값 | 수정 전 (디자인 QA) | 지금 | Figma |
|---|---|---|---|
| 검은 줄 x | 20–107 | 20.0–107.0 (87pt) | 20–107 |
| 그림(broccoli) 시작 x | 24.7 | 28.67 | 28.7 (자리 28 + 그림 안쪽 0.7) |
| 글자 시작 x | 49.3 | 53.67 (4줄 모두 53.67–54.0) | 53 + 글꼴 여백 |

그림·글자가 정확히 4pt 오른쪽으로 옮겨졌어요. 코드: `.padding(.horizontal, DSSpacing.s2)`.

### 4. D2 목록 줄 간격 — 통과

| 줄 | 그리는 영역 y (pt) | 줄 높이 |
|---|---|---|
| 냉장 | 156.0–190.0 | 34 |
| 냉동 | 198.0–232.0 | 34 |
| 실온 | 240.0–274.0 | 34 |
| 조미료 | 282.0–316.0 | 34 |

- 줄 시작 간격 42pt (Figma 34 + 8). 수정 전 52pt.
- 그림·글자 세로 중심이 줄 중심과 0.5pt 안 (예: 냉동 줄 중심 215.0, 그림 215.0, 글자 214.5).
- 터치 영역은 `contentShape(Rectangle().inset(by: -5))`로 44pt. 아래 6번에서 탭으로 확인.

### 5. D3 탭 내용 세로 위치 — 통과

탭 바 위 = 144.0pt, 경계선 182.0–183.0pt (39pt). 선택된 탭 (`qa-sheet-fridge.png`, `qa-sheet-seasoning.png`):

| 탭 | 그림 중심 (탭 위에서) | 글자 중심 | Figma |
|---|---|---|---|
| 냉장 | 17.83 | 17.83 | 18 |
| 조미료 | 18.17 | 16.83 (받침 없는 글자라 bbox가 위로 쏠림) | 18 |
| 미선택 탭 글자 | — | 17.83 | 18 |

- 개발자 전·후 스크린샷(`2026-12-07-spacing-fix-{before,after}-sheet.png`, 390pt 기기)으로 같은 방법으로 재면 그림 중심이 탭 위에서 19.50 → 17.83, **1.67pt 위로** 옮겨졌어요.
- 0.17pt 차이는 3x 픽셀 반올림(1px = 0.33pt) 안이에요.
- 밑줄 2pt · 경계선 1pt 위치는 그대로예요.

### 6. 목록 줄 탭 — 통과

44pt 터치 영역 기준 (pt): 냉장 151–195, 냉동 193–237, 실온 235–279, 조미료 277–321. 겹치는 곳 193–195 · 235–237 · 277–279.

| 탭 (x, y) | 위치 | 기대 | 결과 |
|---|---|---|---|
| (60, 173) | 냉장 가운데 | 냉장 | 냉장 |
| (60, 215) | 냉동 가운데 | 냉동 | 냉동 |
| (60, 299) | 조미료 가운데 | 조미료 | 조미료 |
| (17, 257) | 실온 가운데, 줄 왼쪽 끝 밖 3pt | 실온 | 실온 |
| (105, 200) | 냉동 오른쪽 위 가장자리 | 냉동 | 냉동 |
| (60, 152) | 냉장 위 넓힌 영역 | 냉장 | 냉장 |
| (60, 192) | 냉장 아래 넓힌 영역 (겹침 전) | 냉장 | 냉장 |
| (60, 194) | **겹침** 냉장/냉동 | 둘 중 하나 (주석: 아래 줄) | 냉동 |
| (60, 196) | 냉동 위 넓힌 영역 (겹침 후) | 냉동 | 냉동 |
| (60, 236) | **겹침** 냉동/실온 | 둘 중 하나 (주석: 아래 줄) | 실온 |
| (60, 276) | 실온 아래 넓힌 영역 (겹침 전) | 실온 | 실온 |
| (60, 278) | **겹침** 실온/조미료 | 둘 중 하나 (주석: 아래 줄) | 조미료 |
| (60, 320) | 조미료 아래 넓힌 영역 | 조미료 | 조미료 |
| (60, 236) xLarge | **겹침** 냉동/실온 | 실온 | 실온 |
| (60, 338), (60, 345) | 목록 밖 | 바뀌지 않음 | 바뀌지 않음 |

- 겹친 곳 3군데 모두 코드 주석대로 아래 줄이 받았어요. 엉뚱한 공간이 골라지거나 아무 반응이 없는 곳은 없었어요.
- 고를 때마다 오른쪽 재료 목록도 그 공간 것으로 바뀌어요 (`qa-add-seasoning.png`: 장류·소스 …).

**참고 (버그 아님):** 마지막 줄 아래 (60, 326), (60, 332)도 조미료를 골랐어요 (넓힌 영역 끝 321pt보다 5–11pt 아래). (60, 338)부터는 반응 없음. 줄 사이에서는 경계가 정확했으니, 아래가 비어 있을 때만 iOS가 가까운 버튼으로 터치를 보정해 주는 시스템 동작으로 보여요. 이번 커밋에서 생긴 것인지는 이전 빌드로 재지 않아 확인 못 함. 아래 쪽은 빈 공간이라 잘못 고를 대상이 없어요.

### 7. "조미료" 잘림 — 통과

| 글자 크기 | 글자 x | 너비 | 줄 안쪽 오른쪽 끝 (107 − 8) | 남는 폭 |
|---|---|---|---|---|
| 기본 (Large) | 54.0–88.33 | 34.33 | 99 | 10.7pt |
| xLarge | 54.33–92.33 | 38.0 | 99 | 6.7pt |

- 선택·미선택 너비가 같고 (34.33), 디자인 QA 때 잰 34.3pt와 같아 `minimumScaleFactor`로 줄어들지 않았어요. "…" 없음.
- xLarge 너비 38.0은 글자 크기 비율대로 커진 값이라 역시 줄지 않았다고 봐요.
- 탭 바 "조미료"도 기본·xLarge 모두 탭 폭 안 (xLarge 글자 끝 381.0pt, 탭 끝 402pt).

### 8. 회귀 — 없음

- 공간 시트: 냉장(샘플 재료)·조미료 시트 모양이 이전과 같아요. 제목, +/× 버튼, 칸 카드, 칸 이름표 위치 변화 없음 (`qa-sheet-fridge.png`, `qa-sheet-seasoning.png`).
- 탭 바: 선택 탭에만 그림, 밑줄 2pt, 경계선 1pt 그대로. 탭 아래쪽 (146, 164)를 눌러 냉동으로 바뀌는 것 확인 (`qa-xl-sheet-tap-freezer.png`).
- 재료 추가: 뒤로 버튼, 오른쪽 재료 목록, 아래 초기화·추가하기 버튼 그대로. 목록 세로 구분선 위치 변화 없음.

### 9. 큰 글자 (xLarge) — 통과

- `xcrun simctl ui … content_size extra-large`로 한 단계 올려 확인 (앱 상한 xLarge). 끝난 뒤 `large`로 되돌렸어요.
- 목록 줄 높이 34pt · 간격 42pt 그대로, 글자가 줄 안에 들어가요 (`qa-xl-add-seasoning.png`).
- 탭 바 39pt · 그림 중심 18.17pt 그대로, 글자 잘림 없음 (`qa-xl-sheet-seasoning.png`).
- 겹친 곳 탭도 같아요 (6번 표).

## 확인 못 함

- iPhone SE · Pro Max 크기: 이번 요청 범위(iPhone 17)만 봤어요. 목록·탭 바는 고정 폭/같은 폭 배치라 영향은 작을 것으로 보지만 확인하지 않았어요.
- VoiceOver 실제 읽기: 라벨 코드(`accessibilityLabel(title)`, `.isSelected`)는 바뀌지 않았지만 화면 읽기로는 확인하지 않았어요.
- 6번 참고의 아래쪽 터치 여유가 이 커밋 전에도 같았는지.

## 이미지

`docs/qa/screenshots/` (iPhone 17, 1206×2622):

- `2026-12-07-spacing-fix-qa-add-fridge.png` — 재료 추가, 냉장 선택 (D1 · D2 측정)
- `2026-12-07-spacing-fix-qa-add-seasoning.png` — 조미료 줄 탭 뒤 (선택 · 재료 목록 바뀜)
- `2026-12-07-spacing-fix-qa-sheet-fridge.png`, `-sheet-seasoning.png` — 공간 시트 (D3 측정, 회귀)
- `2026-12-07-spacing-fix-qa-xl-add-seasoning.png`, `-xl-sheet-seasoning.png` — xLarge 글자
- `2026-12-07-spacing-fix-qa-xl-sheet-tap-freezer.png` — xLarge에서 냉동 탭 누른 뒤

## 하지 않은 것

- 코드 · 기존 문서는 고치지 않았어요. 커밋하지 않았어요.
