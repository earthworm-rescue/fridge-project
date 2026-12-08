# QA: 디자인 에셋 (design-assets)

- 날짜: 2026-12-09 · QA 담당
- 브랜치 `design-assets`, HEAD `8a1acf6` (main `209e8ba`을 합친 상태). 비교 기준: main `209e8ba`.
- 범위: `App/Assets.xcassets`에 더한 그림 — 재료 그림 227장 (`Ingredients/`, 재료 `key` 이름), 화면 아이콘 8개 (`Icons/icon_*`), 공간 그림 3개 (`Spaces/space_seasoning_wallpaper`, `space_freezer_card_texture_half` / `_wide`). Swift 코드 변경 없음.
- 아이콘 8개 · 양념 벽지 · 냉동 카드 무늬는 아직 코드에서 안 써요 (예정된 상태). 이번엔 "카탈로그에 있고 불러와지는지"만 봤어요.
- 기기: QA 전용 임시 시뮬레이터 `QA Assets iPhone` (iPhone 17, iOS 27.2). 끝난 뒤 지웠어요. 빌드는 `CODE_SIGNING_ALLOWED=NO`, Debug.

## 요약

| # | 항목 | 결과 |
|---|---|---|
| 1 | 앱 테스트 · DesignSystem 테스트 | 통과 (앱 189개 / 28 묶음, DesignSystem 43개 / 12 묶음, 실패 0) |
| 2 | 재료마다 그림이 있고 불러와짐, 그림 없는 5개는 회색 자리 그림 | 통과 (227/227 불러옴, 5개 회색) |
| 3 | 화면: 공간 시트 4개 · 칸 상세 · 재료 추가 4개 공간 | 통과 (관찰 사항: 흰색 그림 대비 낮음) |
| 4 | 에셋 카탈로그 정리 상태 · 크기 | 통과 (중복 · 빠진 배율 · 남는 파일 0). 크기는 관찰 사항 |
| 5 | 회귀: 부엌 낮/밤, 첫 방문 6번 툴팁, 다 썼어요 창 | 통과 |

버그 0건. 관찰 사항 3건 (아래 "관찰 사항").

## 1. 테스트

- 앱: `xcodebuild test -project Fridge.xcodeproj -scheme Fridge` → `Test run with 189 tests in 28 suites passed`, `** TEST SUCCEEDED **`.
- DesignSystem: `cd Packages/DesignSystem && xcodebuild test -scheme DesignSystem` → `Test run with 43 tests in 12 suites passed`, `** TEST SUCCEEDED **`.
- 빌드 로그에 에셋 카탈로그 경고 · 오류 없음.

## 2. 재료 그림이 다 있고 불러와지는지

세 가지로 확인했어요.

1. **카탈로그 ↔ JSON**: `Data/ingredients.json` 재료 232개 중 `asset`이 있는 227개 모두 `Ingredients/<key>.imageset`이 있어요. 짝 없는 그림 세트 0, 그림 없는 5개(`sparkling_water`, `kimchi`, `tofu`, `konjac`, `rice_cake`)에는 세트가 없어요.
2. **PDF 크기**: 227장 모두 PDF 1쪽이고 크기 = 24pt × `cell` (예: 우유 1x2 → 24 × 48). 어긋난 것 0.
3. **빌드 결과물 + 실제로 불러오기**:
   - `xcrun assetutil --info Assets.car`: 카탈로그의 그림 세트 276개가 모두 들어 있어요. 재료는 벡터 + 3배 비트맵으로 들어가요 (예: `milk` 72×144 px @3x + Vector).
   - 저장소 밖 복사본에 임시 테스트를 넣어 앱 안에서 `UIImage(named: key)`를 불렀어요 → `ok=227 missing=[] unexpected=[] wrongSize=[]`. 그림 없는 5개는 `nil` (회색 자리 그림으로 감). 아이콘 12개는 24×24pt, 양념 벽지 1200×1200pt, 냉동 카드 무늬 177×153 / 362×152pt로 모두 불러와져요.
   - 같은 임시 테스트로 공간별 재료 전체를 실제 컴포넌트 `IngredientIllustration`으로 그려 한 장씩 만들었어요 (스크린샷 11–14). 이름과 그림이 모두 맞고, 회색은 5개뿐이에요.

## 3. 화면

| 화면 | 스크린샷 | 결과 |
|---|---|---|
| 냉장 시트 | `-qa-01-sheet-fridge` | 그림 나옴, 두부 · 김치만 회색 (그림 없는 재료) |
| 냉동 시트 | `-qa-02-sheet-freezer` | 그림 나옴 |
| 실온 시트 | `-qa-03-sheet-pantry` | 그림 나옴 |
| 양념 시트 | `-qa-04-sheet-seasoning` | 그림 나옴 |
| 칸 상세 (냉장 유제품·계란) | `-qa-05-compartment-fridge-dairy` | 그림 나옴, 양 뱃지와 겹치지 않음 |
| 칸 상세 (양념 장류·소스) | `-qa-06-compartment-seasoning-sauces` | 그림 나옴 |
| 재료 추가 — 냉장 · 냉동 · 실온 · 양념 | `-qa-07` ~ `-qa-10` | 카드마다 맞는 그림, 이미 있는 재료는 흐리게 (기존 동작) |

- 냉동 · 실온 시트는 샘플 재료 인자(`-seedSampleItems`)가 냉장 · 양념만 넣어서 비어 있어요. 저장소 밖 복사본에서 냉동 · 실온 칸마다 재료 6개까지 넣는 임시 인자를 더해 찍었어요 (앱 코드는 안 고침). 화면 그리는 코드는 같아요.
- **늘어남 · 잘림**: 없음. `scaledToFit` + 칸 크기와 PDF 크기가 같아서 비율 그대로예요.
- **선명도**: 벡터(PDF, Preserve Vector Data 켬)라 배율 문제 없음. 3배 화면을 픽셀 그대로 키워 봐도 번짐 없음 (`-qa-15-zoom-crisp`).
- 재료 추가 화면은 스크롤을 직접 밀어 끝까지 보지는 못했어요 (시뮬레이터 터치 도구 권한을 못 받음). 대신 첫 화면을 공간마다 찍고, 전체 재료는 2번의 컴포넌트 한 장 그림으로 확인했어요.

## 4. 에셋 카탈로그 정리 상태 · 크기

- 이름 중복 0 (카탈로그 전체 그림 세트 276개 + 앱 아이콘), 폴더는 `provides-namespace: false`라 이름이 그대로예요.
- `Contents.json`이 가리키는 파일이 없는 경우 0, 세트 안에 안 쓰는 파일 0.
- 배율: 벡터 273개(PDF 1장, 배율 필요 없음). 비트맵 3개(`Spaces/`)는 @2x · @3x 둘 다 있어요 (@1x 없음 — iPhone 전용이라 괜찮음).
- 재료 · 아이콘은 `template-rendering-intent: original` (색 그대로). `Spaces/` 3개는 지정 없음 (사진형 비트맵이라 문제 없음).

### 크기

| | main `209e8ba` | design-assets `8a1acf6` | 차이 |
|---|---|---|---|
| 저장소에 더한 그림 파일 | — | 재료 18.3MB + 공간 3.2MB + 아이콘 0.08MB | 약 21.6MB |
| `Assets.car` (Debug, 시뮬레이터) | 11.1MB | 31.9MB | +20.8MB |
| `Fridge.app` (Debug, 시뮬레이터) | 26.1MB | 51.8MB | +25.7MB |

- 재료 PDF는 대부분 7–100KB인데 몇 장이 커요: 마카로니 2.8MB, 펜네 0.9MB, 양파망 0.8MB, 푸실리 0.6MB, 통마늘 0.5MB, 파스타면 0.4MB.
- 양념 벽지는 @3x 3600×3600 px (1.75MB, 두 배율 합). 냉동 카드 무늬는 합쳐 1.5MB.
- App Store는 기기에 맞는 배율만 보내서(앱 줄이기) 실제 내려받는 크기는 이보다 작아요. 시뮬레이터 Debug 숫자라 참고용이에요.

## 5. 회귀

main과 이 브랜치를 같은 인자로 찍어 비교했어요 (`-qa-17-regression-main-vs-branch`: 왼쪽부터 main 낮 · 브랜치 낮 · main 밤 · 브랜치 밤 · main 다 썼어요 · 브랜치 다 썼어요).

- **부엌 낮 / 밤**: 그림 · 배치 같음. 다른 픽셀은 요정 · 안내 카드 움직임 시점 차이뿐이에요.
- **첫 방문 6번 툴팁** (`-forceFirstVisit -openSpace fridge -firstVisitStep tooltip`): main과 픽셀 차이 0 (`-qa-18-first-visit-step6`). 5번 카드(요정 "아직 재료가 없어요") → 6번 툴팁도 평소처럼 나와요 (`-qa-19-first-visit-step5`).
- **다 썼어요 창** (`-selectItem milk -showUsedUpDialog`): 창 모양 · 글자 · 버튼 같음, 화면 전체 어둡게 그대로. 달라진 곳은 뒤쪽 선반의 회색 자리 그림이 재료 그림으로 바뀐 것뿐 (기대한 변화).

## 관찰 사항 (버그 아님)

1. **흰색 · 아주 연한 그림이 분홍 카드(`#FFF2EE` 근처) 위에서 흐려 보여요.** 그림 자체는 멀쩡해요 (어두운 바탕에 그려 확인, `-qa-16-low-contrast-on-dark`).
   - 특히 눈에 띄는 것: 우유, 마요네즈, 브리치즈, 통마늘(그물 속 흰 마늘 — 파란 줄만 보임), 소금, 찹쌀, 막걸리, 가래떡, 떡국떡, 펜네 · 푸실리 · 마카로니(흰 봉지 부분).
   - 제안 (디자인 판단 필요): 흰 그림에 아주 연한 외곽선 넣기, 또는 카드 안 그림 자리에 살짝 그림자. `docs/decisions.md` 미정에 올릴지 PM이 정해 주세요.
2. **앱 크기가 Debug 기준 약 2배(26 → 52MB)가 됐어요.** 재료 PDF 몇 장(마카로니 2.8MB 등)과 양념 벽지 3600px가 큰 몫이에요. `docs/assets-ingredients.md`에 이미 "큰 몇 장은 PNG로" 제안이 있어요. 출시 전에 Release + 앱 줄이기 크기로 다시 재 보길 추천해요.
3. (디버그 전용, 이번 범위 밖) `-openCompartment`에 없는 칸 키(예: `sauces`)를 주면 칸 상세 제목에 키가 그대로 나오고 빈 화면이 떠요. 개발용 인자라 영향 없음.

## 확인 못 한 것

- 재료 추가 화면을 손가락으로 끝까지 스크롤하기: 시뮬레이터 터치 도구 권한이 없어서 못 했어요. 전체 재료는 2번 방법으로 대신 확인했어요.
- iPhone SE · Pro Max 크기: 이번 변경은 그림 파일만이라 레이아웃 영향이 없어 iPhone 17 한 기기만 봤어요.
- 실제 기기, Release 빌드 크기.
