# QA: 투명 검정 토큰 추가 (tokens-black-alpha 03feac5)

2026-12-09 · 임시 시뮬레이터 "QA Tokens" (iPhone 17, iOS 27.2) · 브랜치 `tokens-black-alpha` 03feac5 (main 30a53d9에서 시작)
바뀐 것: `docs/tokens.json`에 Figma 변수 4개(`primitive/black-12` · `primitive/black-20` · `semantic/shadow/bar` · `semantic/bg/dim-sheet`)를 다시 내보내고, `DSColor.swift` · `DSShadow.swift`를 다시 만들었어요. `DSShadow.bar`는 이제 `DSColor.Shadow.bar`를 써요 (값은 그대로 검정 12%). `TokenTests`에 테스트 1개 추가. 화면은 안 바뀌어야 해요.

(참고: QA 도중 같은 브랜치에 디자인 QA 문서 커밋 32d0016이 올라왔어요. 문서만이라 코드는 03feac5와 같아요.)

## 결과 한눈에

| 항목 | 결과 |
|---|---|
| 1) 테스트 | **통과** — 앱 208개 (30묶음) · 디자인 시스템 44개 (12묶음) |
| 2) 토큰 생성기 다시 돌리기 | **통과** — `python3 tools/gen_tokens.py` 두 번 돌려도 바뀐 파일 없음 |
| 3) 화면 회귀 (main과 픽셀 비교) | **통과** — 탭 바(그림자) 자리 · 공간 시트 · 다 썼어요 창 모두 같아요 |

실패는 없어요.

## 1) 테스트 — 통과

- 앱: `✔ Test run with 208 tests in 30 suites passed` (`CODE_SIGNING_ALLOWED=NO`, 임시 시뮬레이터)
- DesignSystem (`Packages/DesignSystem`에서 xcodebuild): `✔ Test run with 44 tests in 12 suites passed`
  - 새 테스트 "투명 검정 primitive: black-12 → shadow/bar, black-20 → bg/dim-sheet" 통과 ✔

## 2) 토큰 생성기 — 통과

- 브랜치에서 `python3 tools/gen_tokens.py`를 두 번 돌렸어요. 매번 `tokens written to …` 뒤 `git status`가 비어 있어요. 저장소의 Swift 파일이 tokens.json에서 만든 그대로예요 ✔

## 3) 화면 회귀 — 통과

방법: main 30a53d9를 스크래치패드의 임시 git worktree로 꺼내 따로 빌드했어요 (`Fridge.xcodeproj`는 git에 없어서 브랜치 쪽 생성본을 복사 — 두 커밋 사이 `project.yml`과 파일 목록은 같아요). 같은 시뮬레이터에 차례로 깔고 같은 실행 인자로 켠 뒤 12초 기다려 찍었어요.
공통 인자: `-inMemoryStore -seedSampleItems -skipFirstVisit -fairyLine QA -freezeSway 0.32`, 상태 막대는 9:41로 고정.

| 화면 | 추가 인자 | main vs 브랜치 | 판단 |
|---|---|---|---|
| 부엌 낮 | — | 다른 픽셀 있음 (y 0~2261px) · **탭 바 자리 (y 2262px~ 아래) 0px** | 통과 |
| 부엌 밤 (탭 바 그림자 Shadow/Bar) | `-startNight` | 다른 픽셀 있음 (y 516~2260px) · **탭 바 자리 0px** | 통과 |
| 공간 시트 (냉장) | `-openSpace fridge` | **0px — 완전히 같아요** | 통과 |
| 다 썼어요 확인 창 | `-openSpace fridge -selectItem milk -showUsedUpDialog` | 다이내믹 아일랜드 자리 (x 0~792, y 0~153px)만 | 통과 |

부엌 화면의 차이는 토큰 때문이 아니에요:
- 같은 빌드를 두 번 찍어도 비슷하게 달라요 — 브랜치 vs 브랜치 다시 찍기 낮 78,191px · 밤 44,472px, main vs main 다시 찍기 낮 102,901px · 밤 70,955px. main vs 브랜치 (다시 찍기끼리) 낮 63,398px · 밤 80,402px로 같은 크기예요.
- 다른 곳은 냉장고 테두리 · 장바구니 · 요정 · 후추통 윤곽처럼 계속 움직이는 그림이에요 (흔들림 애니메이션). 그리고 시뮬레이터 스크린샷에 다이내믹 아일랜드가 찍히기도 하고 안 찍히기도 해요.
- `Shadow/Bar`를 쓰는 곳은 탭 바뿐이에요 (`TabBar.swift` `.dsShadow(DSShadow.bar)`). 탭 바와 그 그림자가 있는 아래쪽 (y 2262px~, 그림자 위로 번지는 자리 포함)은 다섯 번 비교 모두 **0px** 차이예요 ✔
- `bg/dim-sheet` (검정 20%)는 아직 화면에서 안 써요. 다 썼어요 창의 어둡게(검정 50%, `bg/dim`)는 main과 같아요 ✔

## 확인 못 함 · 하지 않은 것

- iPhone SE · Pro Max 크기, 접근성(큰 글자 · VoiceOver)은 안 봤어요. 값이 같은 색 이름만 바꾼 변경이라 화면 영향이 없어서요 (위 픽셀 비교로 확인).

## 정리

- 임시 시뮬레이터 "QA Tokens"는 지웠어요. Fairy iPhone · 다른 시뮬레이터는 건드리지 않았어요.
- main 임시 worktree와 빌드 폴더는 지웠어요.

## 스크린샷 (`docs/qa/screenshots/2026-12-09-tokens-qa-…`)

각 파일: 왼쪽 main 30a53d9 · 가운데 브랜치 03feac5 · 오른쪽 차이 (흰색 = 다른 픽셀)

| 파일 | 내용 |
|---|---|
| `-kitchen-day.png` | 부엌 낮 (탭 바 차이 없음, 위쪽은 애니메이션 · 다이내믹 아일랜드) |
| `-kitchen-night.png` | 부엌 밤 (탭 바 그림자 차이 없음) |
| `-space-sheet.png` | 냉장 시트 (차이 0) |
| `-usedup-dialog.png` | 다 썼어요 창 (다이내믹 아일랜드만) |
