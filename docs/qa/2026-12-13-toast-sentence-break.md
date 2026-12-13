# QA — 두 문장 토스트는 문장 끝에서 줄 바꿈 (2026-12-13)

- 브랜치 `toast-sentence-break`, 커밋 `c860b5e` (사용자 결정 `08812ca`).
- 기기: iPhone 17 시뮬레이터(`322130B3…`) 한 대만. 새 기기 만들지 않음. 확인할 때마다 이 브랜치 빌드(`com.earthworm.fridge`)를 다시 설치한 뒤 실행. 끝난 뒤 iPhone 17 끔 (Fairy iPhone은 건드리지 않음).
- 실행: `-inMemoryStore -skipFirstVisit -openTab mealPlan -mealSeed blanks -openDishPicker -dishPickerSeed 1 -dishPickerPreadd 12 | 9` (요리 90개 + 빈 줄).
- 움직임은 `simctl io recordVideo`로 찍고 프레임을 뽑아 토스트 위치 · 나타난 시간을 쟀어요.
- 캡처: `/private/tmp/claude-502/-Users-denimordanim/9a2e42cd-f05e-4dea-9c45-5f7f731a642d/scratchpad/tbreak-qa/` (`01_`–`10_*.png`, `v1_`–`v4_*.mp4`, `app-tests.xcresult`, `ds-tests.xcresult`)

## 결과: 통과 (버그 없음, 참고 3개)

| 항목 | 결과 | 근거 |
|---|---|---|
| 2-1 체크(12개 담음, 99 상한): 두 줄, 첫 문장 끝에서 바뀜 | 통과 | "요리 9개를 담았어요." / "99개가 다 차서 3개는 못 옮겼어요." — 첫 줄은 첫 문장만, 둘째 문장은 한 줄에 다 들어가고 문장 중간 줄바꿈 없음 (`01_check_twoline_toast.png`) |
| 2-2 `직접 써서 추가할래요 →` (12개 담음, 99 상한) | 통과 | 같은 두 줄 "요리 9개를 담았어요." / "99개가 다 차서 3개는 못 옮겼어요." (`03_write_cap_toast.png`) |
| 2-3 `직접 써서 추가할래요 →` (9개 담음, 딱 99 → 꽉 참) | 통과 | "요리 9개를 담았어요." / "한 주에 99개까지 적을 수 있어요." 두 줄, 문장 중간 줄바꿈 없음 (`04_write_pagefull_toast.png`) |
| 2-4 실행취소 | 통과 | 체크 길: 카운터 99 → 90, 옮긴 9줄만 빠지고 요리 1–90 그대로 (`02_after_undo.png`). 직접 써서 길(9개): 99 → 90, 같음 (`05_write_after_undo.png`) |
| 2-5 제자리에서 흐려졌다 진해짐, 100pt | 통과 | 체크 길 프레임: 처음 보이는 프레임(흐림)부터 토스트 아래 끝이 화면 아래에서 100.0pt, 투명도만 올라가고 위치 변화 없음. 직접 써서 두 길도 처음 프레임부터 100.0pt (`v2_`, `v3_`, `v4_*.mp4`). 두 줄 토스트 높이 약 71pt |
| 2-6 6초 | 통과 | 체크 길(`v1_check.mp4`): 2.64초에 나타나 8.57초부터 흐려지기 시작 → 약 5.9초 + 사라지는 움직임. 직접 써서 길은 실행취소를 눌러 끝까지는 재지 않음 (같은 `MealToast` 시간) |
| 3 한 문장 토스트 그대로 | 통과 | 화면: 줄 밀기 삭제 "요리를 삭제했어요." · 줄 밀기 완료 "요리를 완료했어요." 모두 한 줄, 전과 같음 (`06_delete_toast.png`, `07_complete_toast.png`). 앱 코드에서 `Toast.sentences`를 쓰는 곳은 `movedMessage` 하나뿐 (grep). 나머지(n개 삭제/완료, 꽉 참, 재료 추가, 공간 시트, 다른 곳에 추가)는 단위 테스트 `한 문장 토스트는 줄 바꿈 문자가 없어요` 통과로 확인 — 화면으로는 안 봄 |
| 4 VoiceOver 글에 줄 바꿈 · 이음표 없음 | 통과(테스트) · 음성 확인 못 함 | `ToastSpokenTextTests`(토스트를 실제로 그려 접근성 라벨을 읽음): 라벨 = "요리 9개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요.", `spokenText`에 `\n` 없음. `ToastSentenceBreakTests`: `spokenText("3⁠개⁠는\n나.") == "3개는 나."`. 모두 통과 |
| 5 큰 글자 (xLarge · xxxLarge · AX5) | 통과 | xLarge: 두 줄 그대로, 잘림 없음 (`08_xlarge_check.png`). xxxLarge · AX5: 앱이 `FridgeApp`에서 글자 크기를 xLarge까지로 막아 둬서 xLarge와 같은 모양, 잘림 없음 (`09_`, `10_*.png`) |
| 6-1 앱 테스트 (FridgeTests) | 통과 | `xcresulttool get test-results summary` → Passed, **426 / 426**, 실패 0, 건너뜀 0 (`app-tests.xcresult`) |
| 6-2 DesignSystem 테스트 | 통과 | summary Passed, **79 / 79** (`ds-tests.xcresult`) |

## 버그

없음.

## 참고 (버그 아님)

1. **iPhone 17을 다른 에이전트와 같이 써서 결과가 섞일 뻔했어요.** 처음 돌린 테스트 두 번은 테스트 앱이 "signal kill"로 죽어 실패(2개)했는데, 그때 다른 에이전트가 같은 기기에서 `xcodebuild test`를 돌리고 있었어요. 다른 실행이 끝난 뒤 `-parallel-testing-enabled NO`로 다시 돌려 426/426 통과. 화면 확인 중에도 내가 누르지 않은 카드 담기 · 체크가 한 번씩 보여서, 그 판은 버리고 매번 다시 설치 · 실행해 녹화로 확인한 판만 적었어요.
2. **가장 좁은 화면(375pt)에서 못 옮긴 수가 두 자리면** ("99개가 다 차서 12개는 못 옮겼어요.") 둘째 문장이 한 줄에 다 들어가는지는 확인 못 했어요. 단위 테스트도 한 자리(1–9)만 봐요. 들어가지 않으면 문장 안에서 줄바꿈되는데, 큰 글자처럼 받아들일지 PM 확인 거리로 남겨요.
3. 마치는 시점에 이 worktree에 다른 에이전트의 커밋 안 된 수정(`Toast.swift`, `ToastSentenceBreakTests.swift`)이 생겼어요. 이 QA는 그 수정 전 `c860b5e`로 만든 빌드를 확인했어요. 커밋에는 이 보고서만 넣었어요.

## 확인 못 한 것

- 실제 VoiceOver 음성 (테스트로 라벨 · 알림 글자만 확인).
- iPhone SE · Pro Max 크기 (이번엔 iPhone 17 한 대만).
- Figma 디자인 비교는 디자이너 몫.
