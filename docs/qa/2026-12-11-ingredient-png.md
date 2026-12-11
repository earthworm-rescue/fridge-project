# QA — 재료 그림 PNG로 바꾸기 (C′)

- 날짜: 2026-12-11 · QA 담당
- 대상: 브랜치 `ingredient-png`, 커밋 `83dc150` ("Ingredient art: ship @2x/@3x PNG (shelf + card) instead of vector PDF (C′)")
- 범위: PM이 준 5가지만 확인했어요 (재료 그림 에셋 · 앱 화면 · 부엌 PDF 안 바뀜 · Release 설치 크기 · 문서).
- 빌드: 한 worktree에서 차례로 두 번 (같은 `-derivedDataPath`). ① Release `generic/platform=iOS` (크기 · `Assets.car` 확인) ② Debug 시뮬레이터 (화면 확인). 둘 다 성공, 에셋 카탈로그 경고 · 오류 0.
- 시뮬레이터: 임시 iPhone 17 (iOS 27.2) "qa-png (temp)" — 끝나고 지웠어요.

## 결과 요약

| # | 항목 | 결과 |
|---|---|---|
| 1 | 그림 있는 재료 227개 모두 선반용 · 카드용 PNG가 빌드된 앱에 있음, 빠짐 · 남는 것 없음, 그림 없는 5개는 회색 자리 그림 | 통과 |
| 2 | 앱 화면: 4개 공간 선반, 재료 추가 카드, Ingredient Item 카드에 그림이 나옴 (빈칸 없음, 크기 맞음) | 통과 |
| 3 | 부엌 장면 PDF 안 바뀜 | 통과 |
| 4 | Release 설치 크기 (iPhone 17용) | 통과 — 27.3MB (개발 보고와 같음) |
| 5 | 문서: 내보내기 명령 · 에셋 문서 맞음 | 통과 (작은 문서 차이 2개, 아래 "참고") |

버그: 없음.

## 1. 에셋 확인 (스크립트)

`Data/ingredients.json` 재료 232개 중 `asset` 있음 227 · 없음 5 (`sparkling_water`, `kimchi`, `tofu`, `konjac`, `rice_cake`).

**소스 카탈로그 (`App/Assets.xcassets/Ingredients`)**
- 선반용 imageset 227 · 카드용(`Card/`) imageset 227. 빠진 것 0, 남는 것 0 (두 쪽 모두 key 목록과 똑같음).
- 모든 imageset이 `<key>@2x.png` · `<key>@3x.png` 두 장 + `Contents.json`만 있고, `template-rendering-intent: original`. 다른 파일 · PDF 0.
- PNG 픽셀 크기: 선반 = 24pt × cell × 배율, 카드 = 긴 변 52pt에 맞춘 크기 × 배율 (반올림). 908장 모두 맞음.
- `Ingredients` 폴더 `provides-namespace: false`, `Card` 폴더 `true` → 에셋 이름 `<key>` / `Card/<key>`.
- 원본 PDF `Assets/Ingredients/*.pdf` 227개 = 그림 있는 key와 똑같음. `project.yml` 소스는 `App` + `Data/ingredients.json`뿐이라 원본 PDF는 앱에 안 들어가요.

**빌드된 앱 (Release, `Fridge.app/Assets.car`, `xcrun assetutil --info`)**
- 이름 `<key>` 227개 · `Card/<key>` 227개 모두 있음. 그림 없는 5개는 `<key>` · `Card/<key>` 둘 다 없음. key 목록에 없는 `Card/…` 이름 0.
- 재료 그림은 모두 `Image`(PNG) 2x · 3x, 재료 `Vector`(PDF) 렌디션 0. 렌디션 픽셀 크기도 위 기준과 908개 모두 맞음.
- iPhone 17용으로 줄인 `Assets.car`(아래 4번)에는 3x만 남음 (454개: 227 × 2벌).
- 카탈로그 폴더와 `Assets.car` 이름 비교: 카탈로그에만 있는 것 = `AppIcon`(따로 들어감)뿐, car에만 있는 것 = Xcode 묶음 이미지(`ZZZZPackedAsset-*`)뿐.

**회색 자리 그림:** 냉장 "기타" 칸에 김치 · 두부를 넣으면 회색 둥근 사각형 + 첫 글자(`김`, `두`)로 나와요 (`2026-12-11-ingredient-png-shelf-fridge.png`).

## 2. 앱 화면

설정: Debug 빌드, 저장소 그대로(`-inMemoryStore` 없이) `-seedSampleItems -skipFirstVisit`으로 냉장 · 양념 샘플을 넣고, 냉동 · 실온 · 냉장(기타 · 고기)은 `-openAddIngredient -browseSpace <공간> -pickIngredients …`로 고른 뒤 `N개 추가하기`를 눌러 넣었어요. 여러 칸 그림(쌀 3×3, 양파망 2×3, 감자 3×2, 다시마 1.5×3, 생수 1.5×3, 돈까스 2×2, 베이글 1×2 등)을 일부러 골랐어요.

| 화면 | 스크린샷 | 결과 |
|---|---|---|
| 냉장 선반 | `screenshots/2026-12-11-ingredient-png-shelf-fridge.png` | 그림 모두 나옴, 김치 · 두부는 회색 자리 그림 |
| 냉동 선반 | `screenshots/2026-12-11-ingredient-png-shelf-freezer.png` | 아이스크림 · 베이글 · 피자 · 돈까스 · 냉동딸기 나옴 |
| 실온 선반 | `screenshots/2026-12-11-ingredient-png-shelf-pantry.png` | 초콜릿 · 다시마 · 참치캔 · 쌀(3×3) · 감자 · 양파망 나옴 |
| 양념 선반 | `screenshots/2026-12-11-ingredient-png-shelf-seasoning.png` | 장류 · 소스 6개 나옴 |
| 재료 추가 카드 (냉동) | `screenshots/2026-12-11-ingredient-png-add-freezer-cards.png` | 카드 그림 모두 나옴, 선택 표시와 겹침 없음 |
| 재료 추가 카드 (실온) | `screenshots/2026-12-11-ingredient-png-add-pantry-cards.png` | 3칸 그림(쌀) · 양파망 · 펜네 · 마카로니도 52pt 칸 안에 맞음 |
| Ingredient Item (칸 상세 유제품 · 계란) | `screenshots/2026-12-11-ingredient-png-item-dairy-egg.png` | 7개 모두 그림, 52pt 칸 안 바닥 맞춤 |

- 빈칸 · 깨진 그림 · 흐린(번진) 그림 없음. 크기는 선반 = 칸 크기, 카드 = 긴 변 52pt로 보여요. (PDF 시절과의 픽셀 비교는 개발 담당이 `docs/assets-ingredients.md` 6장에 적었고, 이번 QA에서는 다시 하지 않았어요.)
- 카드에서 카드용 그림을 고르는 조건은 `fitSide == cardSide`(52)이고, 재료 추가 카드 · Ingredient Item 둘 다 `IngredientIllustration.cardSide`를 넘겨요 (코드 확인).
- 흰 그림(우유 · 마요네즈)이 분홍 카드 바탕에서 흐려 보이는 건 예전부터 있던 대비 문제예요 (`docs/assets-ingredients.md` 5장). 이번 변경과 상관없어요.

## 3. 부엌 장면 PDF

- `git diff --name-only e18191a 83dc150` (브랜치 시작점 → 이번 커밋): `Ingredients` 밖의 PDF 변경 0. `App/Assets.xcassets/Kitchen`(PDF 29개) · `Fairy` · `Icons` · `Spaces` 변경 없음.
- 바뀐 파일은 재료 에셋, `Assets/Ingredients/`(이동한 원본), `IngredientIllustration` · `IngredientItem` · `IngredientSelectCard`, `AppTests/IngredientArtTests.swift`, `tools/` 2개, 문서 2개, 개발 담당 비교 스크린샷 3장뿐이에요.

## 4. Release 설치 크기

방법: `docs/asset-size-comparison.md` 5장과 같아요.
`xcodebuild build … -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO` → `xcrun assetutil -i phone -s 3 -p P3 -M 8 -g APPLE10 -o thin.car Assets.car` → `.app`의 `Assets.car`를 바꿔 `du -sk`, `ditto -c -k`로 zip.

| | 이번 QA | 개발 보고 |
|---|---|---|
| `Assets.car` (빌드 그대로) | 21.70MB | — |
| iPhone 17용 `Assets.car` | **17.31MB** | 17.3MB |
| 설치 크기 (줄인 `.app`) | **26,704 KiB = 27.3MB** | 27.3MB |
| 다운로드 (zip 어림) | 19.86MB | 19.9MB |
| `.app` (빌드 그대로) | 31,000 KiB = 31.7MB | 31.0MB (아래 참고) |

설치 크기 44.5 → 27.3MB (−17.2MB) 맞아요.

## 5. 문서

- 내보내기 명령: `docs/assets-ingredients.md` 4장에 세 가지 쓰임(`<PDF 폴더>` · 인자 없음 · `--device <UDID>`)과 `xcodegen generate`가 있고, `tools/export_ingredients.py` 맨 위 사용법 · 실제 인자 처리(`--device`, 폴더 하나)와 같아요. 원본 위치(`Assets/Ingredients`), 출력 위치(`Ingredients/` + `Card/`), 카드 크기 52(`CARD` = `IngredientIllustration.cardSide`)도 코드와 같아요.
- 1장(어디에 있나) · 6장(PNG로 바꾼 뒤 확인)은 지금 카탈로그 · 코드와 맞아요. 3장 · 5장은 PDF 시절 기록(날짜 있음)이라 그대로 둬도 돼요.

### 참고 (버그 아님, 문서 작은 차이)

1. **`.app` 크기 단위** — `docs/assets-ingredients.md` 6장 "`.app` 47.6 → 31.0MB". `du -sk` 31,000 KiB는 31.7MB(10진)예요. 같은 줄의 설치 크기 27.3MB는 10진 MB라서 단위가 섞였어요. 결론(설치 27.3MB)은 맞아요. 심각도: 낮음 (문서).
2. **결정 문구와 구현의 3칸 그림** — `docs/decisions.md` 2026-12-09 결정은 "카드 크기(긴 변 52pt, 3칸 그림은 원래 크기)"라고 적혀 있는데, 구현과 `docs/assets-ingredients.md`는 3칸 그림(긴 변 72pt)도 카드용을 52pt로 따로 그려요 (앱이 카드에서 52pt로 그리니까 이쪽이 화면과 픽셀이 맞아요). 결정 문구를 구현에 맞출지 PM이 확인해 주세요. 심각도: 낮음 (문서).

## 확인 못 함

- 2x 기기(iPhone SE 등) 화면은 띄워 보지 않았어요 (범위 밖, 2x PNG 크기는 1번 스크립트로만 확인).
- 칸 상세(Ingredient Item)에서 그림 없는 재료의 회색 자리 그림은 화면으로 보지 않았어요 (선반 화면과 앱 테스트 `IngredientArtTests`로만 확인). 앱 테스트는 이번에 다시 돌리지 않았어요 (개발 보고 211 통과).
