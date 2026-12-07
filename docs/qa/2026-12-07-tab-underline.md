# QA · 공간 탭 밑줄 2pt · 탭 바로 바뀜 (2026-12-07)

- 대상: 커밋 `36e1dfc` `SpaceTabBar.swift` (내 재료 보기 공간 시트 탭)
- Figma: `Underline Tab Item` `1031:1366`, `Segment Tabs` `1036:1419`
- 기기: iPhone 17 시뮬레이터만 (iOS, 3x). 실행 인자 `-inMemoryStore -seedSampleItems -openSpace fridge`
- 결과: **전부 통과** (버그 없음). VoiceOver 실제 읽기만 확인 못 함

| 항목 | 결과 |
|---|---|
| 빌드 + 앱 테스트 | 통과 · 49개 / 11 suites (`-derivedDataPath /tmp/fridge-qa-dd`) |
| DesignSystem 테스트 | 통과 · 18개 / 6 suites (`/tmp/fridge-qa-ds-dd`) |
| 밑줄 2pt 다 보임 | 통과 · 냉장 탭 세로 픽셀: 검정(0,0,0) 6px = **2.00pt** (화면 y 180.00–182.00pt = 탭 위에서 36–38pt), 바로 아래 경계선 `#EAEAEA` 3px = **1pt** (182–183pt). 겹침 0px. 선택 안 된 탭은 같은 자리에 경계선 1pt만. `…-qa-zoom.png`, `…-qa-fridge.png` |
| 아이콘 + 레이블 바로 바뀜 | 통과 · 탭 전환 5번(냉장→냉동, 냉동→실온, 실온→조미료, 조미료→냉장, 냉장→냉동 길게 누름) 모두 **1프레임** 안에 이전 탭 아이콘·검정 글자가 사라지고 새 탭 아이콘·검정 글자가 나타남. 중간 프레임 0개 (프레임 간격 약 16ms). 예: f0337(4.827s) 냉장 선택 → f0338(4.828s) 냉동 선택. `…-qa-switch-fridge-freezer.png`, `…-qa-switch-freezer-pantry.png` |
| 레이블 밀림 · 크기 변화 없음 | 통과 · 글자 무게중심 x(pt)가 전환 프레임부터 끝까지 고정: 선택 시 냉장 61.0–61.3 / 냉동 163.0 / 실온 263.4 / 조미료 364.0, 선택 안 됨 49.8 / 151.0 / 251.4–251.5 / 352.0–352.1. 아이콘 색 픽셀 수도 전환 뒤 ±1% 안에서 고정 (흐려졌다 진해지는 단계 없음) |
| 누르는 동안 흐림 없음 (보고된 변화) | 확인 · 냉동 탭을 1.2초 길게 누르는 동안(12.1–15.1s) 네 탭 레이블 진하기 변화 없음. 손을 뗀 15.135s에 바로 전환. 개발 보고와 같고, `docs/decisions.md` 2026-12-07 결정에 적혀 있음 |
| 밑줄 전환 (변화 없어야 함) | 통과 · 이전 탭 밑줄은 전환 프레임에서 바로 0. 새 탭 밑줄은 진하기 0 → 255로 흐렸다 진해짐: 5번 모두 **0.40–0.43s** 걸림 (처음 0.03s는 안 보임, 0.3s 무렵 90%). 미끄러지지 않고 제자리에서 나타남. 결정 문서대로 |
| 시트 칸 영역 전환 (변화 없어야 함) | 통과 · 칸 영역(200–800pt)이 탭 글자와 **같은 프레임**에서 한 번에 바뀌고 중간 프레임 없음. 이번 커밋은 `SpaceSheetView.swift`를 건드리지 않음 (`git diff 36e1dfc~1 36e1dfc -- App` 0줄) |
| 터치 영역 44pt 이상 | 통과 · 코드: 그리는 높이 39pt + `contentShape` 위아래 2.5pt = **44pt** (141.5–185.5pt), 폭 100.5pt. 화면: 냉장 탭 y=142pt(바 위끝 144pt보다 2pt 위) 누름 → 전환됨, 냉동 탭 y=185pt(바 아래끝 183pt보다 2pt 아래) 누름 → 전환됨. 아이콘·레이블 덮개는 `.allowsHitTesting(false)`라 누름을 막지 않음 |
| VoiceOver 라벨 | 통과 (코드) · `.accessibilityLabel(item.title)`, `.isButton` / `.isSelected`, 바 `.isTabBar` 그대로. 새로 버튼 밖에 얹은 아이콘·레이블은 `.accessibilityHidden(true)`라 따로 읽히거나 두 번 읽히지 않아요. **화면 읽기로는 확인 못 함**: 이 Mac에서 손쉬운 사용 권한이 없어 시뮬레이터 접근성 트리를 읽지 못했어요 |
| 재료 추가 화면 탭 (`-openAddIngredient`) | 해당 없음 · 왼쪽 공간 목록은 `CategoryNavItem`(세로 목록)이라 `SpaceTabBar`를 쓰지 않아요. `SpaceTabBar`를 쓰는 곳은 `SpaceSheetView` 하나뿐. 화면은 전과 같게 뜸 `…-qa-add-ingredient.png` |

## 측정 방법

- 밑줄: `simctl io screenshot`(1206×2622, 3x) 픽셀을 세로로 읽음 (x=150px 선택 탭, x=600px 선택 안 된 탭).
- 전환: `simctl io recordVideo --codec=h264`로 탭 5번을 녹화 → Swift AVFoundation(`AVAssetReader`)으로 모든 프레임(약 1,220장)을 읽어 탭마다 글자 진하기·아이콘 색 픽셀 수·글자 무게중심 x·밑줄 진하기, 칸 영역 합을 계산. 압축 잡음보다 큰 변화가 있는 프레임만 뽑아 비교.
- 스크립트·녹화 원본은 scratchpad `qa-ul/`에 있고 저장소에는 넣지 않았어요.

## 참고 (버그 아님)

- 밑줄이 진해지는 시간은 개발 보고의 "약 0.3s"보다 조금 긴 **약 0.4s**(끝 꼬리 포함)로 쟀어요. 결정대로 그대로 둔 동작이라 고칠 항목은 아니에요.
- 다른 기기 크기(SE, Pro Max)는 이번에 보지 않았어요 (iPhone 17만 쓰라는 요청). 바뀐 값은 높이·패딩 고정값이라 폭에 따라 달라지지 않아요.

## 스크린샷

- `screenshots/2026-12-07-tab-underline-qa-fridge.png` — 냉장 탭 전체 화면
- `screenshots/2026-12-07-tab-underline-qa-zoom.png` — 밑줄 2pt + 경계선 1pt 확대(4배)
- `screenshots/2026-12-07-tab-underline-qa-switch-fridge-freezer.png` — 전환 직전 / 전환 프레임 / +0.04s / +0.21s / +0.41s
- `screenshots/2026-12-07-tab-underline-qa-switch-freezer-pantry.png` — 전환 전 / 전환 프레임 / +0.03s / +0.17s / +0.40s
- `screenshots/2026-12-07-tab-underline-qa-add-ingredient.png` — 재료 추가 화면
