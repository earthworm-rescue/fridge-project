# 2026-12-07 · 후추통 Lottie (양념 선반) 확인

- 대상: 커밋 `7023523` (`KitchenMotion.pepper`, 그림 좌표 301, 156, 60×102, 양념 선반 다음 · 전등 앞) + 새 파일 `App/Resources/Motion/Motion_pepper.json`.
- 빌드: 깨끗한 작업 사본(git worktree, HEAD + `Motion_pepper.json`). 메인 저장소는 다른 작업 중인 DesignSystem 때문에 쓰지 않았어요.
- 기기: iPhone 17 시뮬레이터, 실행 인자 `-inMemoryStore -seedSampleItems`.

## 결과: 통과 (버그 없음)

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 1 | 빈 자리에서 재생, 후추통 1개 | 통과 | 예전 "Lottie 없음" 화면(`2026-12-07-pepper-shelf-no-lottie.png`)의 빈 자리(투명 병과 케첩 사이)에 검은 후추통 하나만 보여요. 선반 PDF에는 후추통이 없어요. `2026-12-07-pepper-qa-kitchen-main.png` |
| 2 | 들어 올린 후추통이 위에서 잘리지 않음, 알갱이 보임 | 통과 | 데이터: 후추통 anchor (10.57, 31.5), 들었을 때 위치 y 54.87 + 15° 기울기 → 가장 위 모서리 y ≈ 21.7, 가로 ≈ 13–49 (상자 60×102 안). 알갱이 11개는 y 86 → 99.4(+반지름 0.875 = 100.3 < 102). 화면: 들어 올림 · 기울기 · 알갱이 모두 보이고 머리 둥근 부분이 온전해요. `2026-12-07-pepper-qa-frames.png` |
| 3 | 반복 이음매 | 통과 | 데이터: 60fps, ip 0 / op 159, 레이어 12. 움직이는 값 35개(후추 위치 · 회전, 알갱이 x · y · 투명도) 모두 0 → 158.4프레임이고 첫 값 = 끝 값, op 159 ≥ 158.4. 녹화(14초): 움직임 묶음이 1.79 · 4.44 · 7.09 · 9.74 · 12.39초에 시작 = 정확히 2.65초 간격. 이음매가 있는 쉬는 구간(4곳, 316프레임)의 후추 영역 프레임 간 차이 최대 0.23(움직일 때 최대 4.72) → 툭 튀는 장면 없음 |
| 4 | 손 움직임 줄이기 = 첫 장면 정지 | 통과 (코드) | `motionView`가 `isPlaying: !reduceMotion`, `setPlaying(false)` → `stop()` 후 `currentProgress = KitchenMotion.reducedMotionProgress`(0). 0프레임 = 후추 위치 (30.43, 68.87), 회전 0(선반 위에 서 있음), 알갱이 투명도 0. 화면 확인은 못 함: `xcrun simctl ui`에 손 움직임 줄이기 옵션이 없어요 |
| 5 | 터치 · VoiceOver 안 받음, 선반 누르면 조미료 시트 | 통과 | 코드: SwiftUI `.allowsHitTesting(false)` · `.accessibilityHidden(true)`, UIView `isUserInteractionEnabled = false` · `isAccessibilityElement = false` · `accessibilityElementsHidden = true`, `pressRegions` 비어 있음. 화면: 후추통 몸통(402pt 기준 330, 235)을 누르면 "내 재료 보기" 시트가 **조미료** 탭으로 열려요. `2026-12-07-pepper-qa-tap-seasoning-sheet.png` |
| 6 | 부엌 메인 회귀 | 통과 | 냉장고 · 토스터 자리 · 전등 · 장바구니 · 선반 병 그림이 예전 자리에 그대로. 냉장고를 누르면 냉장 탭 시트가 열려요. 앱이 멈추지 않아요 |
| 7 | 앱 테스트 | 통과 | `xcodebuild test` 48개 / 10묶음 통과 (`** TEST SUCCEEDED **`). "번들에 있는 Lottie는 Figma 크기와 같아요"가 후추도 실제 파일로 확인(60×102) |

## 참고 (버그 아님)

- 테스트 이름 "번들에 있는 Lottie는 Figma 크기와 같아요 (없는 파일은 건너뜀 — 후추는 사용자가 내보낼 예정)"의 괄호 문구가 이제 맞지 않아요. 파일이 들어왔으니 다음에 테스트를 고칠 때 문구를 바꾸면 좋아요 (낮음).
- 알갱이는 후추통 바닥(상자 안 y ≈ 96)보다 3pt쯤 아래까지 떨어져 선반 판 윗부분 위에 그려져요. 화면에서는 선반에 떨어지는 것처럼 보여 자연스러워요. Figma 원본과 같은지는 디자인 QA에서 봐 주세요.
- `-seedSampleItems`는 냉장 재료만 넣어서 조미료 칸이 모두 0개로 보이는 건 정상이에요.
- 기기 크기별(SE · Pro Max) 확인은 이번 범위에서 하지 않았어요 (iPhone 17만).

## 스크린샷

- `screenshots/2026-12-07-pepper-qa-kitchen-main.png` — 부엌 메인, 후추통 한 개
- `screenshots/2026-12-07-pepper-qa-frames.png` — 녹화에서 0.2초 간격 16장 (쉼 → 들어 올림 → 기울여 갈기 · 알갱이 → 내려놓음)
- `screenshots/2026-12-07-pepper-qa-tap-seasoning-sheet.png` — 후추통 위를 눌러 열린 조미료 시트
