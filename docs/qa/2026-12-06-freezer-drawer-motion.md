# QA — 냉동 서랍 3D 움직임 (2026-12-06)

- 대상 커밋: `3a7eaba` (서랍 3D로 나오기), `6a6bcd3` (나와 있는 동안 노란 테두리)
- 기준: `docs/decisions.md` 2026-12-06 "냉동 서랍 3D 움직임" 결정 · "냉동 서랍 테두리" 미정
- 기기: iPhone 17 시뮬레이터 (iOS 27.2), 앱 실행 `-seedSampleItems`
- 방법: 6초 녹화(`simctl io recordVideo`)를 0.1초마다 장면으로 뽑아 서랍 부분을 잘라 보고, 픽셀 차이(색 차이 30 넘는 픽셀 수)를 셌어요. ffmpeg가 없어서 AVFoundation으로 장면을 뽑았어요.
- 멈춘 모습 비교용으로 서랍 작업 전 커밋 `df0def4`도 따로 빌드해 같은 시뮬레이터에서 찍었어요 (`git archive`로 임시 폴더에 풀어 빌드, 저장소는 건드리지 않음). 비교 뒤 지금 빌드로 다시 설치했어요.
- 코드 · 테스트 · 기존 문서 · `project.yml` · 에셋 · Figma는 고치지 않았어요.

## 요약

| 결과 | 개수 |
|---|---|
| 통과 | 11 |
| 실패 | 0 |
| 확인 못 함 | 1 (VoiceOver를 실제로 켜서 듣기) |

새 버그: 없음. 참고할 점 1개(아래 "참고").

## 테스트

`~/.local/xcodegen/bin/xcodegen generate` 뒤 `xcodebuild test -project Fridge.xcodeproj -scheme Fridge -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO`

```
✔ Test "문 흔들림과 서랍은 같은 때 움직이지 않아요" passed after 0.001 seconds.
✔ Test "서랍 그림은 냉동 누르는 영역 위, Lottie 서랍 자리(그림 x 2.1, y 486.3)에 있어요" passed after 0.001 seconds.
✔ Suite "Freezer drawer slide" passed after 0.004 seconds.
✔ Suite "Fridge door wobble" passed after 0.001 seconds.
✔ Suite "Kitchen illustration motions" passed after 0.010 seconds.
✔ Test run with 46 tests in 10 suites passed after 0.183 seconds.
** TEST SUCCEEDED **
```

## 항목별 결과

| # | 확인할 것 | 결과 | 근거 |
|---|---|---|---|
| 1 | 단위 테스트 | 통과 | 위 출력. 46개 모두 통과. |
| 2 | 문 흔들림이 끝난 뒤, 2.64초 반복마다 서랍이 **두 번** 나왔다 들어감 | 통과 | 녹화 장면의 서랍 부분 차이: 다 나옴 0.9–1.1초 → 들어감 1.4초 → 다시 다 나옴 1.6–1.7초 → 들어감 2.1초, 다음 반복 3.6–3.7초 · 4.2–4.3초. 두 번 사이 약 0.6초(키프레임 53.6%→76.6% = 0.61초), 반복 간격 약 2.6초. 문 흔들림 장면(0.1–0.3초 등)과 겹치지 않아요. |
| 3 | 아래 끝을 축으로 위가 앞으로 기울고, 아래로 내려오며 작아짐 | 통과 | `qa-drawer-max.png`: 서랍 위가 넓고 아래가 좁은 사다리꼴, 손잡이가 약 6–7pt 아래로. 아래 끝은 멈춤일 때보다 15px(5pt, 테두리 포함) 아래 — 알려진 "다 내려오면 몸통보다 약 3pt 아래"와 같은 내용(테두리 3.5pt 더해짐). |
| 4 | 나와 있는 동안 노란(`yellow500`) 테두리가 서랍과 함께 움직임 | 통과 | `qa-drawer-mid.png`, `qa-drawer-max.png`: 서랍 둘레(위 · 옆 · 아래)에 진한 노란 선이 서랍 모양대로 따라 기울어요. |
| 5 | 몸통 테두리가 뒤에 그대로 보임 | 통과 | `qa-drawer-max-right-top.png`: 오른쪽 몸통 노란 선이 끊기지 않고 보여요. 위 문 아래 선도 그대로. |
| 6 | 멈춰 있을 땐 예전과 똑같음 (테두리 더 없음, 틈 없음) | 통과 | 서랍 작업 전 빌드(`df0def4`)와 지금 빌드의 멈춤 화면을 서랍 부분(가로 0–760, 세로 1480–1960px)에서 비교: 다른 픽셀 **0개**. `qa-drawer-rest.png`. |
| 7 | 냉장고 옆으로 삐져나오지 않음 | 통과 | 다 나왔을 때 확대(`qa-drawer-max-right-top.png`, 3배): 서랍 위 오른쪽 모서리가 몸통 오른쪽 선 안쪽. 왼쪽은 화면 끝(그림 x 0)이라 왼쪽 몸통 선 안쪽에 머물러요. |
| 8 | 문 흔들림 · 다른 움직임은 그대로 | 통과 | 문 각도 계산은 공용 함수로 옮겨졌을 뿐 내용이 한 줄도 다르지 않아요(옛 `angle(at:)`와 새 `KitchenMotionKeyframes.value` 비교). 녹화에서 문 흔들림 반복 간격도 2.6초. 토스터 · 전등은 이번 코드에서 건드리지 않음. |
| 9 | 서랍 누르면 냉동 시트 | 통과 | 서랍(130, 570pt)을 누르고 떼면 `내 재료 보기` 시트가 **냉동** 탭으로 열려요. `qa-drawer-tap-sheet.png`. |
| 10 | 움직이는 중에도 눌림 어두워짐 | 통과 | 4초 길게 누르며 녹화: 누르는 동안(0.5–4.1초) 서랍이 나왔다 들어가는 내내 서랍 · 테두리가 어두워요. `qa-drawer-pressed-moving.png`(서랍이 나와 있는 장면). |
| 11 | **손 움직임 줄이기 → 서랍 멈춤** | 통과 | 설정 › 손쉬운 사용 › 동작 › 동작 줄이기 켬(`qa-drawer-reduce-motion-setting.png`) → 앱 다시 실행 → 6.3초(두 반복 넘게) 녹화한 64장면 모두 서랍 부분 차이 0. 멈춘 모습도 평소 멈춤 화면과 다른 픽셀 0개, 노란 테두리 없음. `qa-drawer-reduce-motion.png`. 확인 뒤 동작 줄이기는 다시 껐어요. |
| 12 | VoiceOver 그대로 | 확인 못 함 | VoiceOver를 실제로 켜서 듣지는 않았어요. 코드상 서랍 그림은 `.accessibilityHidden(true)` · `.allowsHitTesting(false)`이고, 냉동 버튼은 예전 누르는 영역 그대로예요. 테스트 "장바구니가 뒤의 냉동 서랍 · 아래 찬장보다 먼저 눌려요" 통과. |

## 참고 (새 버그 아님)

- 다 나왔을 때 냉장고 **왼쪽 아래 모서리**에 아주 작은 홈이 보여요: 몸통 왼쪽 선은 원래 자리에서 끝나고, 서랍 테두리의 둥근 모서리는 약 5pt 아래에서 시작해서 그 사이로 배경색이 살짝 보여요(`qa-drawer-max-left-bottom.png`, 3배 확대). 알려진 "다 내려오면 서랍이 몸통보다 약 3pt 아래"(Figma 6.8pt 내려옴)에서 생기는 모습이라 따로 버그로 올리지 않았어요. 서랍 테두리를 디자인 담당이 다시 내보낼 때(미정 "냉동 서랍 테두리" B) 같이 보면 좋아요. 심각도로 치면 낮음(0.2초쯤만 보이고 아주 작음).
- 알려진 것(이번엔 다시 적지 않음): 토스터 Lottie가 반복마다 툭 돌아감, 서랍 테두리는 임시 SwiftUI 그림.

## 하지 못한 것

- iPhone SE · Pro Max 크기에서는 보지 않았어요(이번 범위는 움직임 자체, 그림 크기는 기기와 상관없이 1pt = 1pt).
- 시뮬레이터 설정 앱이 처음 열 때 빈 화면이거나 첫 탭을 놓치는 일이 있었어요. 그 사이 "메시지 효과 자동 재생"이 꺼져 있는 것을 보고 원래대로(켬) 돌려 놓았어요. 동작 줄이기도 끔으로 돌려 놓았어요.

## 스크린샷

- `screenshots/2026-12-06-qa-drawer-rest.png` — 멈춤
- `screenshots/2026-12-06-qa-drawer-mid.png` — 나오는 중
- `screenshots/2026-12-06-qa-drawer-max.png` — 다 나옴
- `screenshots/2026-12-06-qa-drawer-max-right-top.png` — 다 나옴, 오른쪽 위 3배
- `screenshots/2026-12-06-qa-drawer-max-left-bottom.png` — 다 나옴, 왼쪽 아래 3배
- `screenshots/2026-12-06-qa-drawer-pressed-moving.png` — 누른 채 나와 있음
- `screenshots/2026-12-06-qa-drawer-tap-sheet.png` — 누르면 냉동 시트
- `screenshots/2026-12-06-qa-drawer-reduce-motion-setting.png` — 동작 줄이기 켬
- `screenshots/2026-12-06-qa-drawer-reduce-motion.png` — 동작 줄이기 때 서랍
