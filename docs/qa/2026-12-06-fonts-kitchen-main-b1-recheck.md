# QA 다시 확인 — B1 글자 크기 상한 (2026-12-06)

- 대상 버그: `docs/qa/2026-12-06-fonts-kitchen-main.md`의 **B1** (공간 시트 안 글자가 xLarge보다 커지고 "…"로 잘림)
- 고친 커밋: `4253ad6` (시트 내용에도 상한 `appTextSizeLimit()`을 붙임), `cb5ca41` (`AppTests/TextSizeLimitTests.swift` 추가)
- 기기: iPhone 17 시뮬레이터, Debug 앱 (`com.earthworm.fridge`)

## 결과: B1 **통과**

가장 큰 접근성 글자 크기에서도 시트 · 재료 추가 · 다 썼어요 창의 글자가 xLarge와 **똑같은 크기**예요. "…" 잘림도 없어요.

## 1. 테스트

`xcodegen generate` 뒤 `xcodebuild test` (iPhone 17):

```
✔ Suite "Text size limit" passed after 0.020 seconds.
✔ Test run with 31 tests in 7 suites passed after 0.151 seconds.
** TEST SUCCEEDED **
```

"Text size limit" 묶음이 실제로 돌았어요. 그 안의 테스트 3개(경우 8개)가 모두 통과:
- "가장 큰 글자 설정이어도 xLarge까지만 커져요" — `.xxLarge`, `.xxxLarge`, `.accessibility1`, `.accessibility5`
- "xLarge보다 작은 설정은 그대로예요" — `.small`, `.large`, `.xLarge`
- "상한이 없으면 설정 그대로 커져요" (테스트가 차이를 잡는지 확인)

참고: 이 테스트는 `appTextSizeLimit()` 자체만 확인해요. "시트에 이 상한이 붙어 있는지"는 테스트하지 않아서, 나중에 시트에서 빠져도 테스트로는 못 잡아요. 그 부분은 아래 화면 확인으로 봤어요.

## 2. 화면 (가장 큰 글자 `accessibility-extra-extra-extra-large`)

| # | 화면 | 결과 | 근거 |
|---|---|---|---|
| R1 | 주방 메인 (`-seedSampleItems`) | 통과 | `2026-12-06-recheck-b1-axxxl-main.png` — 안내 카드 글자 안 커짐, 잘림 없음 |
| R2 | 냉장 시트 + 정보 바 (`-openSpace fridge -selectItem unsalted_butter`) | 통과 | `…-axxxl-fridge-infobar.png` — 탭 "냉장 · 냉동 · 실온 · 조미료", 칸 뱃지 "유제품·계란 · 7", "고기·생선 · 3", "음료 · 3", 정보 바 제목 "무염버터" 모두 다 보여요 |
| R3 | 재료 추가 (`-openAddIngredient`) | 통과 | `…-axxxl-add.png` — 제목, 왼쪽 공간 목록, 재료 이름, "초기화" · "추가하기" 잘림 없음 |
| R4 | 다 썼어요 창 (`-showUsedUpDialog`) | 통과 | `…-axxxl-dialog.png` — 문구와 두 버튼 다 보여요 |
| R5 | 냉동 · 실온 · 조미료 탭 (`-openSpace freezer/pantry/seasoning`) | 통과 | `…-axxxl-freezer.png`, `…-axxxl-pantry.png`, `…-axxxl-seasoning.png` — 칸 뱃지 (예: "건어물·말린 것 · 0", "간장·기름·식초 · 0") 잘림 없음 |
| R6 | **실제 길**: 주방 메인에서 냉장고 문 (60, 300) 누르기 | 통과 | `…-axxxl-tap-fridge.png` — 시트가 열리고 글자 크기가 R2와 같아요 |
| R7 | 이어서 무염버터 (80, 280) 누르기 | 통과 | `…-axxxl-tap-fridge-item.png` — 정보 바 "무염버터" 잘림 없음, R2와 같은 화면 |

### xLarge와 비교

같은 화면을 xLarge(`extra-large`)로도 찍었어요: `2026-12-06-recheck-b1-xlarge-fridge-infobar.png`, `…-xlarge-add.png`, `…-xlarge-dialog.png`.
가장 큰 글자 화면과 **픽셀 단위로 비교하니 차이 0** (세 화면 모두). 즉 글자가 xLarge보다 더 커지지 않아요. 고치기 전에는 제목 "내 재료 보기" 폭이 약 2.4배였어요.

## 확인 못 함

- 재료 추가 화면의 "어느 칸에 둘까요?" 선택 창(`confirmationDialog`, 자동 배정이 안 되는 재료에서만 나옴)은 띄우지 못했어요. 시스템 창이라 상한을 따르는지 따로 보지 않았어요. 다음 큰 글자 점검 때 확인하면 좋아요.

## 새 버그

없음.

## 정리

- 시뮬레이터 글자 크기는 끝나고 `large`로 되돌렸어요.
- 앱 코드 · 테스트 · 기존 문서는 고치지 않았어요. 이 보고서와 `docs/qa/screenshots/2026-12-06-recheck-b1-*.png` 12장만 새로 만들었어요.
