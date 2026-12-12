# QA — 추천 요리 담기: 체크 완료 · 도착 강조 · 담았어요 토스트 · '담은 요리' 버튼 (2026-12-13)

- 브랜치 `dish-picker-done`, 커밋 `bc5e6e2` · `acfd10d` · `709abaa` · `0c4179b` (origin/main `5105b2d` 위).
- 기기: iPhone 17 시뮬레이터(`322130B3…`) 한 대만. Fairy iPhone은 건드리지 않음. 끝난 뒤 iPhone 17 끔.
  - 다른 개발 에이전트(swipe-hit-area)가 쓰고 있어 기다렸다가 시작했어요. 한 번은 제가 설치한 뒤 그쪽이 같은 앱(`com.earthworm.fridge`)을 다시 설치해서 옛 화면(숫자 · 화살표)이 떴어요 → 15분 동안 그쪽 움직임이 없는 걸 확인하고 다시 설치해 진행했어요. 그쪽이 시뮬레이터에 다시 깔면 지금은 이 브랜치 빌드가 들어 있어요.
- 실행: `-inMemoryStore -skipFirstVisit -openTab mealPlan -mealSeed list|blanks -openDishPicker -dishPickerSeed 1 [-dishPickerPreadd n] [-dishPickerAutoAdd n -dishPickerAutoAddGap 1.2]`.
  첫 담기 툴팁은 앱 설정 키 `mealPlan.dishPickerAddTooltipShown`을 지우고 확인.
- 동작 줄이기: `simctl spawn … defaults write com.apple.Accessibility ReduceMotionEnabled -bool true` 후 앱 다시 켜기 (끝나고 false로 되돌림).
- 강조 · 들썩임은 `simctl io recordVideo`로 찍고 0.05초 간격 프레임에서 연두 픽셀 수 · 버튼 위치를 쟀어요.
- 캡처: `/private/tmp/claude-502/-Users-denimordanim/9a2e42cd-f05e-4dea-9c45-5f7f731a642d/scratchpad/pickdone-qa/` (`01_`–`25_*.png`, `burst1/` · `burst2/`, `rm_on.mp4` · `rm_off.mp4` · `jolt.mp4`, `app-tests.xcresult`, `ds-tests.xcresult`)

## 결과: 통과 (버그 없음, 느낌 확인 거리 3개, 재현 안 된 관찰 1개)

| 항목 | 결과 | 근거 |
|---|---|---|
| 1-1 위 바 오른쪽 체크 아이콘 | 통과 | 분홍 원 + 체크, '담은 요리' 버튼 오른쪽 (`01_picker_zero.png`) |
| 1-2 체크 VoiceOver 이름 "담기 완료" | 통과(코드) | `DishPickerView.commitLabel = "담기 완료"`, 힌트 "담은 요리 n개를 식단표에 옮겨요" / 0개 "식단표로 돌아가요". 실제 VoiceOver 읽기는 시뮬레이터에서 못 들음 |
| 1-3 n개 담고 체크 → 옮기고 식단표로, 첫 새 줄로 스크롤 | 통과 | 13줄 + 3개 → 카운터 16, 목록이 내려가 새 줄(불고기 · 계란말이 · 잔치국수)이 보임 (`04_arrival_highlight_toast.png`) |
| 1-4 연두 강조 ~1초 뒤 사라짐 | 통과 | 강조 색 앱 픽셀 `#E4FB99` = `primitive/lime/400 #D8F96E` 70% 흰 바탕 계산값과 같음. 영상: 0.15초에 켜짐 → 약 1초 유지 → 0.3–0.4초에 꺼짐 (`rm_off.mp4`, `05_arrival_after_fade.png`) |
| 1-5 토스트 "요리 n개를 담았어요." + 실행취소, 자리 100pt | 통과 | 문구 그대로, 체크 원 그림 + 분홍 실행취소. 토스트 아래 끝 y 2321px → 화면 아래에서 **100.0pt** |
| 1-6 실행취소 → 옮긴 줄 모두 빠지고 전과 같음 | 통과 | 강조 중 실행취소 → 카운터 16 → **13**, 줄 13개 그대로 · 순서 같음 · 강조도 같이 꺼짐 (`07_after_undo_13.png`). 99 근처(아래)에서도 99 → **90** (`13_cap_after_undo_90.png`). 참고: 체크를 누르고 곧바로(약 0.3초) 누른 실행취소 탭은 토스트가 뜨기 전이라 빗나갔고, 토스트가 보인 뒤 다시 누름 |
| 1-7 0개 담고 체크 → 강조 · 토스트 없음 | 통과 | 0.5초 간격 4장 모두 토스트 · 연두 픽셀 0 (`08_zero_commit_*.png`) |
| 1-8 동작 줄이기 → 페이드 없음 | 통과 | 영상 `rm_on.mp4`: 연두 픽셀 0 → 4268(한 프레임에) → 약 1초 → 0(한 프레임에). 동작 줄이기 끔(`rm_off.mp4`)은 0 → 4232(덜 진함) → 4269로 서서히, 끌 때 5프레임에 걸쳐 옅어짐 |
| 1-9 99 상한 근처 합친 토스트 | 통과 | `blanks`(요리 90) + 12개 → 99, 9줄 강조, 한 토스트 "요리 9개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요." + 실행취소 (`12_cap_combined_toast_highlight.png`) |
| 1-10 `직접 써서 추가할래요 →` 길 | 통과 | 3개 담고 누름 → 16, 새 3줄 강조 + "요리 3개를 담았어요." + 실행취소, 키보드 · 새 줄 열림. 토스트 아래 끝이 키보드 위 체크 버튼 위 **8.0pt** (키보드 규칙대로) (`14_typeinstead_highlight_toast.png`) |
| 2-1 0개: 꺼진 memo_mono "담은요리" | 통과 | 바탕 `#EAEAEA` = gray/200(bg/disabled), 회색 memo 그림 (`01_picker_zero.png`) |
| 2-2 담으면 켜진 "담은요리・n" | 통과 | 바탕 `#7BECFF` = cyan/300(bg/info), 글자 `#016470` = cyan/800(text/on-info), 색 memo 그림 (`03_first_add_tooltip.png`) |
| 2-3 담을 때마다 통 튐 | 통과 | `jolt.mp4`(자동 담기 3번): 담을 때마다 버튼 위 끝이 약 2pt 올라갔다 내려오며 한 번 출렁(위 210 → 204–205 → 212 → 210px) |
| 2-4 두 자리 숫자면 넓어짐 | 통과 | 9 → 10 될 때 버튼 왼쪽 끝 648 → 624px(약 8pt 넓어짐, 오른쪽 끝 고정). 12개 "담은요리・12" 잘림 없음 (`10_picked_button_0_1_12.png`), 다 담음 30개 "담은요리・30"도 잘림 없음 |
| 2-5 누르면 선택한 메뉴 보기 | 통과 | 3개 담고 버튼 → 카드 3장 화면, 위 바에도 같은 버튼 · 체크 (`15_selected_menu.png`) |
| 2-6 첫 담기 툴팁 한 번, 문구 | 통과 | 기록 지운 뒤 첫 담기 → 버튼 아래 툴팁 "담은 요리는 여기서 볼 수 있어요!" + memo 그림. 두 번 더 담으니 닫히고 다시 안 뜸 (`03_first_add_tooltip.png`) |
| 2-7 '다 담음' 화면에도 버튼 | 통과 | 비행기 화면 위에 "담은요리・30" + 체크 (`17_all_added.png`) |
| 3 요정 문구 ③ | 통과 | "다 골랐으면 / 오른쪽 위 체크를 눌러 주세요!" — ①②③ 차례로 5초마다 돎 (`16_fairy_line3_check.png`, `burst2/fairy.png`) |
| 4 DS 버튼 회귀 | 통과 | 식단표 '가져오기'(Tinted Small), 줄 밀기 '완료'(연두) · '삭제'(분홍), 재료 추가 '2개 추가하기'(Tinted Large, 아래 테), 공간 시트 정보 바 '다 썼어요!', 다 썼어요 확인 창 버튼 모두 전과 같은 모양 — 테(입체) · 모서리 그대로 (`20_`–`25_*.png`, `reg_sheet.png`). 코드도 기존 Style의 기본 Type(Tinted·Filled=Extrude, Plain=Flat)과 Radius Basic(= 예전 `size.cornerRadius`)이라 바뀌는 값 없음. main 빌드와의 픽셀 비교는 안 함 |
| 5 99 토스트 마침표 | 통과 | 코드 `pageFullMessage` "한 주에 99개까지 적을 수 있어요." · `commitToastMessage` "99개가 다 차서 N개는 못 옮겼어요." 둘 다 마침표. 화면에서도 합친 토스트 끝 "…못 옮겼어요." |
| 6-1 앱 테스트 | 통과 | `xcresulttool get test-results summary` → Passed, **411 / 411**(실행 717회), 실패 0, 건너뜀 0 |
| 6-2 DesignSystem 테스트 | 통과 | `Test run with 74 tests in 17 suites passed`, summary Passed 74 / 74 |

## 버그

없음.

## 재현 안 된 관찰 (1회)

- 99 근처 체크 첫 시도에서, 공책으로 넘어가는 중(겹쳐 보이는 프레임) 토스트가 아래 40pt 자리에 잠깐 보였고, 약 2초 뒤 찍은 화면에는 토스트 · 강조가 모두 없었어요 (`11a_cap_transition.png`, `11_cap_combined_toast.png`). 같은 조건으로 3번(바로 · 60초 기다린 뒤 · 실행취소 확인) 다시 했을 땐 토스트가 6초 동안 100pt 자리에 그대로 있어서 재현 안 됨. 넘어가는 중 토스트가 '탭 바 없음' 자리(40pt)에 먼저 그려지는 건 전환 프레임을 잡은 두 번 모두 보였어요(아래 느낌 확인 1).

## 느낌 확인 거리 (버그 아님, 휴대폰에서 보면 좋음)

1. **넘어가는 순간 토스트가 아래(40pt)에서 위(100pt)로 튀어 보여요.** 추천 화면 → 공책 전환 첫 프레임에 토스트가 탭 바 쪽 낮은 자리에 있다가 공책이 다 나오면 100pt 자리로 가요(`burst2/01_*.png`). 짧지만 눈에 띌 수 있어요.
2. **합친 토스트 줄바꿈이 숫자와 '개'를 떼어 놓아요:** "… 다 차서 3 / 개는 못 옮겼어요." (`12_…`). 숫자+단위를 붙여 두면 읽기 좋을 것 같아요.
3. **`직접 써서 추가할래요 →` 뒤 토스트가 새로 쓰는 줄을 6초 동안 가려요.** 토스트가 키보드 위 체크 버튼 위 8pt 규칙대로 서서, 바로 위 쓰는 줄(커서 · "요리 이름")과 겹쳐요(`14_typeinstead_highlight_toast.png`). 규칙대로지만 쓰기 시작할 때 거슬릴 수 있어요.

## 참고

- 디자인(Figma)과의 숫자 비교는 디자이너 몫으로 캡처만 남겼어요. 색은 위 표처럼 토큰 hex와 앱 픽셀을 맞춰 봤어요.
- 앱 테스트 수: 이번 summary 411(앞 보고서 401 + 이번에 늘어난 테스트).
