# QA — 주방 메인 움직임(Lottie) (2026-12-06)

- 대상 커밋: `917ac97` (Lottie 3개 넣음), `b620373` (앞 배경을 토스터 · 전등 없이 다시 내보냄), `5e24c20` (오른쪽 냉장 문 흔들림 SwiftUI), `cdce77f` (앞 배경 지우는 사각형 없앰)
- 기준: `docs/decisions.md` 2026-12-06 결정 3줄 + "주방 메인 움직임(Lottie) 넣으며 나온 미정", `docs/assets-kitchen.md` "Lottie가 그리는 것"
- Figma: 파일 `0s8y4JNETDm7n1e9FcVXyF`, 화면 `599:20030`, `Motion_fridge` `1322:96700` (272×484), `Motion_toaster` `1322:90547` (110×127), `Motion_pendant` `1322:96772` (120×320) — 읽기만 함
- 기기: iPhone 17 시뮬레이터 (iOS 27.2), Debug 앱 `com.earthworm.fridge`, `-seedSampleItems` (누르는 영역 확인 때는 `-showKitchenHitAreas`도)
- 움직임 확인 방법: `simctl io recordVideo`로 4–6초 녹화 → 0.1초마다 장면을 뽑아 나란히 붙여 봄. "멈춰 있다"는 장면끼리 픽셀을 비교해서 확인 (위쪽 상태 바 빼고 다른 픽셀 수).

## 요약

| 결과 | 개수 |
|---|---|
| 통과 | 14 |
| 실패 | 0 |
| 확인 못 함 | 1 |
| 알려진 문제 (새 버그 아님) | 1 |

새 버그는 없어요. 눈여겨볼 점 1개(아래 "살펴볼 점 O1", 낮음)는 디자인 담당이 Figma 움직임과 비교해 주면 좋아요.

## 1. 테스트

`~/.local/xcodegen/bin/xcodegen generate` 뒤 앱 테스트 (iPhone 17):

```
✔ Suite "Kitchen illustration motions" passed after 0.009 seconds.
✔ Suite "Fridge door wobble" passed after 0.002 seconds.
✔ Test run with 41 tests in 9 suites passed after 0.174 seconds.
** TEST SUCCEEDED **
```

DesignSystem 패키지:

```
✔ Test run with 16 tests in 5 suites passed after 0.017 seconds.
** TEST SUCCEEDED **
```

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 1 | 앱 테스트 | 통과 | 위 출력. 움직임 관련 묶음 2개("Kitchen illustration motions", "Fridge door wobble")가 실제로 돌았어요 |
| 2 | DesignSystem 테스트 | 통과 | 위 출력 |

## 2. 움직임

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 3 | 세 움직임이 계속 반복 | 통과 | 냉장고 6.2초 녹화에서 문 · 서랍 움직임이 2.64초 간격으로 다시 나와요 (`qa-motion-fridge-frames.png`). 토스터 5.3초 녹화에서 식빵이 약 2초마다 다시 튀어나와요 (`qa-motion-toaster-frames.png`). 전등 5.3초 녹화에서 계속 흔들리고 줄 끝 분홍 손잡이가 오르내려요 (`qa-motion-pendant-frames.png`). 같은 녹화 안 장면끼리 픽셀 차이: 1,518–43,899개 (움직이는 중) |
| 4 | Figma 자리 · 크기 | 통과 (눈으로 비교) | 코드 값(`KitchenMotion.figmaFrame`)이 Figma 값과 같고 (272×484 / 110×126.92 / 120×320), 그림 좌표로 x +476 옮김 — 테스트로도 확인. 화면에서 냉장고는 그림 왼쪽 끝, 토스터는 아래 찬장 위 · 식빵 덩어리 왼쪽, 전등은 싱크대 수도꼭지 조금 오른쪽 위에 있어 Figma `599:20030` 화면과 같은 배치예요. 픽셀 단위 측정은 안 했어요 |
| 5 | 냉동 서랍이 움직임 (Lottie) | 통과 | `qa-motion-fridge-frames.png` f001–f004, f022–f023, f028–f030에서 서랍이 내려갔다 올라와요 |
| 6 | 오른쪽 위 문이 오른쪽 끝(경첩) 기준 0→15°→0 두 번 | 통과 | `qa-motion-fridge-frames.png` f009–f012(1.2–1.5초), f015–f018(1.8–2.1초) 두 번 열렸다 닫히고, 2.64초 뒤 f036–f038에서 다시 시작해요. 두 번 사이 간격 약 0.6초 = 키프레임(0.29초 · 0.89초에 15°)과 맞아요. 오른쪽 끝은 그대로고 왼쪽 끝이 앞으로 나와요 (`qa-motion-door-swing.png`). 문 다음에 서랍 차례라 둘이 겹치지 않아요 |
| 7 | 왼쪽 문은 움직이지 않음 | 통과 | 모든 장면에서 왼쪽 문 손잡이 자리가 같아요 |
| 8 | 문이 두 번 그려지지 않음 (겹친 테두리 · 그림자 없음) | 통과 | 쉬는 때: 두 문 사이 선, 오른쪽 둥근 모서리, 문 · 서랍 사이 선을 원래 크기로 4장면 비교 — 선이 하나뿐이에요 (`qa-motion-door-rest-seam.png`). 흔드는 중: 열린 문 뒤에 숨긴 Lottie 문의 테두리나 손잡이가 비치지 않아요 (`qa-motion-door-swing.png`) |
| 9 | 토스터 · 전등이 한 번씩만, 옛 자리에 구멍 없음 | 통과 | 토스터 둘레 벽지 · 조리대가 끊기지 않아요 (`qa-motion-toaster-detail.png`). 전등 둘레 벽 · 벽지도 끊기지 않고 전등은 하나예요 (`qa-motion-pendant-frames.png`). 식빵 덩어리 위 흰 반투명 부분은 Figma 화면에도 있어요 |
| 15 | 움직임 · 스크롤 부드러움 | 통과 (시뮬레이터 기준) | 움직임만 있을 때 6.2초 녹화 395장(약 63장/초), 가로 스크롤 중 3.7초 녹화 231장(약 63장/초), 25ms 넘게 빈 틈 0번. 앱 CPU 1–5% (`top`, 처음 화면에서 움직임 재생 중). 실제 기기에서는 못 봤어요 |

## 3. 누르기 (움직임이 누르기를 막지 않는지)

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 10 | 누르면 맞는 시트 · 탭 | 통과 | 오른쪽 위 문 → 냉장 시트 (`qa-motion-tap-right-door-fridge.png`), 왼쪽 위 문 → 냉장, 서랍 → 냉동, 아래 찬장(토스터 그림 위를 눌러도) → 실온, 위 찬장 → 실온, 양념 선반 → 조미료, 장바구니 → 장보기 탭 "곧 만들어요". 누르는 영역은 `qa-motion-hit-areas.png` |
| 11 | 눌림 때 어두워짐 (문 · 서랍) | 통과 | 냉장 영역을 누르고 있으면 왼쪽 문 · 오른쪽 문이 함께 어두워지고 서랍은 그대로예요. 오른쪽 문이 흔들리는 중에도 같은 밝기로 어두워져요 (`qa-motion-fridge-pressed.png`). 서랍을 누르면 서랍만 어두워져요 (`qa-motion-freezer-pressed.png`) |
| 12 | 가로로 끌면 시트가 열리지 않음 | 통과 | 냉장고 · 양념 선반 · 찬장 위에서 시작한 가로 끌기 5번 — 그림만 옆으로 움직이고 시트는 한 번도 안 열렸어요 |

## 4. 손 움직임 줄이기 (Reduce Motion)

`xcrun simctl ui`에는 이 설정이 없어서 시뮬레이터 설정 › 손쉬운 사용 › 동작 › 동작 줄이기를 직접 켰어요 (`com.apple.Accessibility ReduceMotionEnabled` = 1 확인).

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 13 | 켜면 움직임이 멈추고 문은 닫힘 | 통과 | 앱을 다시 켜고 냉장고 화면 4.3초 녹화: 0.5초 간격 장면끼리 다른 픽셀 **0개** (2.64초 반복보다 김), 문 닫힘 · 서랍 닫힘 (`qa-motion-reduce-motion-fridge.png`). 토스터 화면 3.3초 · 전등 화면 3.7초도 다른 픽셀 0개 (`qa-motion-reduce-motion-toaster-lamp.png`) |
|  | 원래대로 돌려놓기 | 완료 | 동작 줄이기를 다시 껐어요 (값 0 확인). 앱으로 돌아오자 다시 끄고 켜지 않아도 움직임이 다시 시작했어요 (장면끼리 다른 픽셀 1,585–13,156개) |

## 5. 알려진 문제 (새 버그 아님)

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 14 | 토스터 반복할 때 레버 · 식빵이 툭 돌아감 | 알려진 문제 — 그대로 보임 | `qa-motion-toaster-frames.png` f022 → f023: 내려가 있던 레버가 한 장면 만에 위로 튀고 식빵이 다시 튀어나와요. `docs/decisions.md`에 적힌 대로 `Motion_toaster.json`이 120프레임으로 잘려서예요 (키프레임은 158.4까지). 디자인 담당이 160프레임으로 다시 내보내면 다시 볼게요 |

## 6. 확인 못 함

| # | 항목 | 결과 | 이유 |
|---|---|---|---|
| 16 | 흔들리는 문 모양이 Figma 움직임과 같은지 | 확인 못 함 | Figma MCP로는 멈춘 그림만 받을 수 있고 `Door-right` 3D 회전을 재생해 볼 수 없어요. 각도 · 시간은 테스트(키프레임 값)와 녹화로 맞는 걸 봤지만, 원근감 · 가장자리 모양은 비교 못 했어요. 아래 O1 참고 |

## 살펴볼 점 (버그로 정하지 않음)

### O1. 문이 열릴 때 가장자리 모양 — 심각도 낮음 (디자인 확인 필요)

- 재현 단계: 앱 실행 → 주방 메인 첫 화면 → 오른쪽 위 문이 열리는 순간(반복 시작 뒤 약 0.3초 · 0.9초)을 봐요.
- 보이는 것 (`qa-motion-door-swing.png`):
  - 열리는 문의 왼쪽 위 모서리가 냉장고 몸통 위쪽 테두리보다 조금(약 3pt) 위로 나오고, 아래쪽도 냉장 · 냉동 사이 선을 살짝 넘어요 (원근 때문에 앞으로 나온 쪽이 커 보임).
  - 문이 열리는 동안 두 문 사이의 진한 노란 선이 사라지고, 열린 문 왼쪽 끝에는 테두리 선이 없어요. 닫히면 선이 다시 보여요.
- 기대: Figma `Door-right` 움직임과 같은 모양. Figma에서 재생해 볼 수 없어 같은지 다른지 모르겠어요.
- 0.3초쯤 잠깐 보이는 데다 3D로 열리는 문으로는 자연스러워 보여서 버그로 정하지 않았어요. 디자인 담당이 Figma 프로토타입과 나란히 보고 원근 세기(`perspective: 0.5`)나 문 테두리를 정해 주면 좋아요.

## 범위 밖 (이번에 안 봄)

- iPhone SE · Pro Max 크기, VoiceOver(움직임은 `accessibilityHidden`이라 이전 QA 결과와 같을 것으로 보지만 다시 듣지 않았어요), 큰 글자 크기, 실제 기기 성능.

## 스크린샷

`docs/qa/screenshots/` 안:

- `2026-12-06-qa-motion-fridge-frames.png` — 냉장고 0.1초 간격 40장면 (문 · 서랍 움직임)
- `2026-12-06-qa-motion-door-swing.png` — 문 흔드는 중 2장면
- `2026-12-06-qa-motion-door-rest-seam.png` — 쉬는 때 두 문 사이 선 (원래 크기)
- `2026-12-06-qa-motion-toaster-frames.png` — 토스터 0.1초 간격 48장면 (f022 → f023 툭 돌아감)
- `2026-12-06-qa-motion-toaster-detail.png` — 토스터 둘레 (구멍 없음)
- `2026-12-06-qa-motion-pendant-frames.png` — 전등 흔들림 6장면
- `2026-12-06-qa-motion-hit-areas.png` — 누르는 영역 (`-showKitchenHitAreas`)
- `2026-12-06-qa-motion-tap-right-door-fridge.png` — 오른쪽 문 누름 → 냉장 시트
- `2026-12-06-qa-motion-fridge-pressed.png` — 냉장 누르는 중 (문 흔드는 중 · 닫힌 때)
- `2026-12-06-qa-motion-freezer-pressed.png` — 냉동 누르는 중
- `2026-12-06-qa-motion-reduce-motion-fridge.png` — 동작 줄이기 켬, 0 · 1 · 2 · 3.5초 장면이 같음
- `2026-12-06-qa-motion-reduce-motion-toaster-lamp.png` — 동작 줄이기 켬, 전등 화면
