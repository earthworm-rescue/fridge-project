# 2026-12-07 · 장바구니 Lottie (`Motion_basket`) 확인

- 대상: 커밋 `3e90a10` (`KitchenMotion.basket`, 그림 좌표 228, 486, 168×164, 멈춘 그림 `kitchen_basket` 대신) + `App/Resources/Motion/Motion_basket.json`.
- 기기: iPhone 17 시뮬레이터만 (`322130B3…`), 실행 인자 `-inMemoryStore -seedSampleItems`. 빌드 폴더는 `/tmp/fridge-qa-dd`, `/tmp/fridge-qa-ds-dd`.

## 결과: 통과 (버그 없음)

| 항목 | 결과 |
|---|---|
| 1. 앱 테스트 | 통과 — 55개 / 11묶음 (`** TEST SUCCEEDED **`) |
| 1. DesignSystem 테스트 | 통과 — 18개 / 6묶음 |
| JSON 파일 | 통과 — 60fps, 0–159프레임(2.65초), 168×164, 레이어 15. 움직이는 값은 재료 6개의 위치뿐이고 모두 첫 값 = 끝 값. 시작 순서: 우유 12 → 바나나 18 → 대파 24 → 사과 30 → 마늘 36 → 참치캔 42프레임, 마지막 끝 81.6프레임 (= 0.2–1.36초) |
| 2. 자리 | 통과 — 쉬는 장면의 Lottie와 멈춘 그림을 같은 화면 위치에서 겹쳐 보면 우유 · 대파 · 바나나 · 사과 · 바구니 테두리가 같은 자리 (밀림 없음). 다른 점은 바구니 철망 선 질감과 가장자리 부드럽게 처리뿐 (바구니 오른쪽 134×162pt 안에서 픽셀 9.9% , 평균 차이 3.2/255). `…-placement-still-lottie-diff.png` (왼쪽 멈춘 그림, 가운데 Lottie, 오른쪽 다른 픽셀 분홍) |
| 2. 두 번 그림 · 빈자리 · 잘림 | 통과 — Lottie 화면에 멈춘 그림의 매끈한 철망 선이 남아 있지 않음 (한 번만 그림). 바구니 둘레 찬장 · 바닥 끊김 없음. 가장 높이 뛰는 대파 끝은 Lottie 위쪽에서 약 2.5pt 안쪽 (JSON 계산), 녹화에서도 위 · 아래 잘림 없음 |
| 3. 움직임 순서 | 통과 — 녹화(8.4초, 557장)에서 우유 영역이 먼저 (1.44 · 4.09 · 6.73초), 대파 영역이 0.20초 뒤 (1.64 · 4.29 · 6.94초) 움직여요 (JSON 차이 12프레임 = 0.20초와 같음). 장면 모음에서 우유 → 대파 → 마늘 · 사과 순으로 뛰어요. `…-frames.png` |
| 3. 쉬기 · 반복 간격 | 통과 — 움직임 시작 간격 2.65 · 2.64초, 움직임 길이 약 1.16초 (1.44→2.60, 4.09→5.22, 6.73→7.86초), 그다음 약 1.5초 쉼 |
| 3. 이음매 튐 | 통과 — 반복 이음매(우유 시작 0.2초 전, 3.89 · 6.53초)가 든 쉬는 구간의 장바구니 영역 프레임 간 차이 최대 0.072 (움직일 때 평균 1.04 · 최대 3.23). 녹화 안 키프레임(0.44초마다 화면 전체가 같이 바뀌는 것, 20장)은 영상 압축 탓이라 뺐어요 |
| 4. 누르기 | 통과 — 바구니(330, 600pt)를 누르고 있으면 Lottie 전체가 어두워지고 배경은 그대로 (`…-press.png`). 떼면 예전처럼 장보기 탭("곧 만들어요")으로 가요 (`…-tap-shopping.png`). 누른 채 밖으로 끌면 이동 없이 부엌에 남아요. 누르는 영역 코드(`KitchenHitMap` `.basket` 232, 496, 158×152)는 이 커밋에서 안 바뀜 |
| 5. 손 움직임 줄이기 | 통과 — `simctl ui`에 옵션이 없어 `simctl spawn … defaults write com.apple.Accessibility ReduceMotionEnabled -bool true` 후 앱을 다시 켬. 2.4초 동안 찍은 화면 3장끼리 다른 픽셀 0개 (모든 움직임 멈춤). 장바구니 영역은 이 커밋에 든 "Lottie 전" 화면(`2026-12-07-basket-hook-before.png`)과 다른 픽셀 0개 = 멈춘 그림. 확인 뒤 다시 끔 (값 0 확인). `…-reduce-motion.png` |
| 5. 파일 없을 때 | 통과 (테스트) — `basketMissingFileFallback` · `basketDrawnExactlyOnce` (4조합) 통과. 화면으로는 파일을 빼 보지 않았어요 |
| 6. 다른 움직임 | 통과 — 토스터 2.65초 · 후추 2.64/2.65초 · 냉장고 2.64/2.66초 · 전등 2.00초 간격으로 계속 움직여요 (JSON 길이 2.65 · 2.65 · 2.65 · 2.0초와 같음). 이 커밋에서 바뀐 JSON은 `Motion_basket.json`뿐이고, 다른 움직임은 `presentation`이 예전처럼 Lottie / 건너뜀 (`otherMotionsUnchanged` 통과) |

## 참고 (버그 아님)

- Lottie의 바구니 철망 선은 멈춘 그림보다 거칠고 질감이 있어요 (`…-placement-still-lottie-diff.png`). Figma `Motion_basket` 원본과 같은지는 디자인 QA에서 봐 주세요.
- 기기 크기별(SE · Pro Max) 확인은 이번 범위가 아니에요 (iPhone 17만).

## 스크린샷 (`screenshots/`)

- `2026-12-07-basket-motion-qa-kitchen-main.png` — 부엌 메인, 장바구니 Lottie
- `2026-12-07-basket-motion-qa-placement-still-lottie-diff.png` — 멈춘 그림 / Lottie 쉬는 장면 / 다른 픽셀
- `2026-12-07-basket-motion-qa-frames.png` — 녹화 3.79–5.31초 16장 (쉼 → 차례로 뜀 → 쉼)
- `2026-12-07-basket-motion-qa-press.png` — 쉬는 장면 / 누르는 중
- `2026-12-07-basket-motion-qa-tap-shopping.png` — 눌러서 간 장보기 탭
- `2026-12-07-basket-motion-qa-reduce-motion.png` — 손 움직임 줄이기 켬, 멈춘 그림
