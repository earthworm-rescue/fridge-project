# 재료 그림 에셋 (Ingredients)

작성 2026-12-07 · 디자인 담당 · 원본: Figma `0s8y4JNETDm7n1e9FcVXyF`, Component 페이지 Illustration 섹션 `1091:5267`

## 1. 어디에 있나

2026-12-09 결정 "재료 그림은 PNG + 카드용 그림 (C′)" (`docs/decisions.md`, `docs/asset-size-comparison.md`)으로 PDF 벡터 대신 **PNG 2x · 3x**를 넣어요.

- `App/Assets.xcassets/Ingredients/<재료 key>.imageset` — **선반용** PNG 2x · 3x. 크기 = 칸 크기 그대로 (24pt × `cell`, 예: 우유 1x2 → 24 × 48pt → 3x 72 × 144px).
- `App/Assets.xcassets/Ingredients/Card/<재료 key>.imageset` — **카드용** PNG 2x · 3x, 에셋 이름 `Card/<key>`. 긴 변 52pt에 맞춘 크기 (재료 추가 카드 · Ingredient Item의 그림 칸 = `IngredientIllustration.cardSide`). 3칸 그림(긴 변 72pt)도 코드가 52pt로 줄여 그리니까 카드용 그림을 52pt로 따로 둬요.
- 왜 두 벌인가: PNG 하나를 키우거나 줄여 쓰면 흐려져요. 앱이 PDF로 그리던 두 크기를 미리 그려 두면 두 곳 모두 지금(PDF 시절)과 픽셀이 같아요. `IngredientIllustration`은 `fitSide == cardSide`면 `Card/<key>`를, 아니면 `<key>`를 써요.
- 원본 PDF는 `Assets/Ingredients/<key>.pdf` (앱에 들어가지 않아요). PNG는 이 PDF로만 만들어요.
- 원래 색 그대로, 템플릿 아님. `Preserve Vector Data`는 꺼요 (iPhone에는 그 화면 배율 PNG 하나만 내려가요).
- 이름 = `Data/ingredients.json`의 재료 **`key`** (예: `milk`, `sliced_cheese`). `IngredientIllustration`이 `assetName: key`로 찾아요 (`docs/decisions.md` "재료 그림 파일 이름", 임시 `key`). 코드는 고치지 않아도 회색 자리 그림 대신 그림이 나와요.
- `Ingredients` 폴더 이름은 이름 앞에 붙지 않고 (`provides-namespace: false`), `Card` 폴더는 붙어요 (`Card/milk`).
- PDF 크기 = Figma 컴포넌트 크기 = 24pt 칸 × `cell` (예: 우유 1x2 → 24 × 48). 227장 모두 `cell`과 같아요.

## 2. Figma 컴포넌트 ↔ 재료 key

- 대응표: `tools/figma_ingredient_nodes.json` (컴포넌트 경로 `Illust/Ingredient/<Fridge|Frozen|Pantry>/<Category>/<English Name>` → 노드 ID). 재료 key는 `Data/ingredients.json`의 `asset`이 같은 줄이에요.
- 2026-12-07 기준: 컴포넌트 227개, 재료 232개.
  - 짝 맞음 **227**
  - 컴포넌트는 있는데 key 없음 **0**
  - key는 있는데 컴포넌트 없음 **5** — 그림을 아직 안 그린 재료 (`gen_ingredients.py`의 `NO_ART`, 스펙 7장 ° 표시). 회색 자리 그림 그대로예요.

| key | 이름 |
|---|---|
| `sparkling_water` | 탄산수 |
| `kimchi` | 김치 |
| `tofu` | 두부 |
| `konjac` | 곤약 |
| `rice_cake` | 떡 |

## 3. 벡터로 괜찮은지 확인한 것

- 동적 붓 선(`DYNAMIC` stroke, 39개 컴포넌트) · 선형 그라데이션 · 곱하기(`MULTIPLY`) · 배경 흐림(`BACKGROUND_BLUR`, 매실청)이 있는 그림을 골라 Figma PNG(3배)와 PDF(3배로 그림)를 나란히 비교했어요: 마카로니 `1137:26370`, 매실청 `1137:27711`, 모짜렐라 `1137:16530`, 양파망 `1137:26718`. 차이 없음.
- 동적 붓 선은 PDF에서 **벡터 패스로 풀려서** 나와요 (흐림 · 래스터 없음). 227장 모두 PDF 안에 이미지(`/Subtype /Image`)가 없고 `nan` 값도 없어요.
- 227장을 한 장에 그려 눈으로 봤어요 (빠진 · 깨진 그림 없음).
- 주의: 붓 선이 많은 그림은 PDF가 커요. 마카로니 2.9MB, 펜네 0.97MB, 양파망 0.82MB, 푸실리 0.65MB, 통마늘 0.49MB. 227장 합계 약 20MB. → 2026-12-09 결정으로 앱에는 PNG만 넣어요 (1장).

## 4. 다시 내보내는 방법

Figma 파일은 **읽기만** 해요.

1. `tools/figma_ingredient_nodes.json`의 노드마다 PDF를 받아 한 폴더에 `n<노드 ID의 : 를 _로>.pdf`로 저장해요.
   - MCP `download_assets` (`defaultFormat: "pdf"`). Figma MCP는 1분에 부를 수 있는 횟수가 정해져 있어요. 한 번에 3개 안팎씩 받아요.
   - 컴포넌트를 더하거나 이름을 바꿨다면 Illustration 섹션 `1091:5267`에서 `Illust/Ingredient/` 컴포넌트 목록을 다시 뽑아 이 JSON을 고쳐요.
2. 저장소 맨 위에서:
   ```
   python3 tools/export_ingredients.py <PDF 폴더>     # 새 Figma PDF로 원본(Assets/Ingredients)을 바꾸고 PNG를 다시 만들기
   python3 tools/export_ingredients.py                # 원본 PDF는 그대로, PNG만 다시 만들기
   python3 tools/export_ingredients.py --device <UDID>   # 켜져 있는 시뮬레이터를 빌려 쓰기 (빠름)
   ```
   - `Ingredients/` 폴더(선반용 + `Card/`)를 지우고 다시 써요. 끝에 짝 안 맞는 목록 · 크기가 cell과 다른 목록을 출력해요.
   - 그리는 방법: PDF를 예전처럼 **벡터 에셋**으로 임시 카탈로그에 넣고(`actool`), iOS 시뮬레이터에서 `tools/render_ingredients.swift`가 앱과 같은 SwiftUI 코드(`resizable` · `scaledToFit` · 바닥 맞춤)로 그려 PNG로 저장해요. 그래서 PDF 시절 앱 화면과 픽셀이 같아요. (Mac에서 CoreGraphics로 PDF를 바로 그리면 가장자리 픽셀이 조금 달라요 — 평균 0.1~1.3/255.)
   - `--device`를 안 주면 임시 iPhone 17 시뮬레이터를 만들어 켜고, 끝나면 지워요 (몇 분 걸려요).
   - 같은 원본 PDF · 같은 시뮬레이터 런타임이면 같은 바이트의 PNG가 나와요 (2026-12-11, iOS 27.2 런타임에서 두 번 돌려 908장 모두 같음 확인).
3. `~/.local/xcodegen/bin/xcodegen generate`

## 5. 앱에서 확인 (2026-12-07)

- `xcodegen generate` 뒤 `xcodebuild build` (iPhone Air 시뮬레이터) 성공. 에셋 카탈로그 경고 · 오류 없음. `Assets.car` 약 26MB (Debug, 시뮬레이터).
- `-inMemoryStore -seedSampleItems -openSpace fridge`로 연 공간 시트: 코드 변경 없이 회색 자리 그림이 그림으로 바뀌었어요. 그림 없는 두부 · 김치만 회색 그대로 (`docs/qa/screenshots/2026-12-07-ingredient-assets-space-fridge.png`).
- 우유(흰 팩)는 냉장 카드 바탕(`#FFF2EE`) 위에서 대비가 낮아 흐려 보여요. 그림은 선명해요 (번짐 없음).

## 6. PNG로 바꾼 뒤 확인 (2026-12-11, 개발 담당)

- **모양:** PDF 시절(main `e18191a`)과 지금을 같은 방법(앱 테스트에서 `IngredientIllustration`을 ImageRenderer로 그림)으로 그려 픽셀을 비교했어요. 마카로니 · 펜네 · 양파망 · 우유 · 사과 + 여러 칸 그림 대파(3×1.5) · 생수(1.5×3).
  - 선반 3x: 7장 모두 **0 차이** (대파만 최대 1/255). 선반 2x(PNG 파일 vs PDF 시절 2x): 7장 모두 **0 차이**.
  - 카드 3x: 최대 3/255 (평균 0.05/255 이하, 눈으로 구분 안 됨). 그라데이션 픽셀에서만 나요.
  - 카드 2x: 칸 비율 때문에 카드 그림 폭이 2x에서 픽셀로 딱 안 떨어지는 그림(예: 양파망 34.67pt = 69.33px)은 반 픽셀만큼 다시 맞춰 그려져 가장자리가 조금 달라요. 2x 기기(구형 · SE)만 해당.
  - 실제 앱 화면 비교 (디자인 QA `docs/qa/2026-12-11-ingredient-png-design.md`, iPhone 17): 가는 선 · 글자 가장자리 픽셀만 최대 약 60/255(평균 0.04–1.3), 눈으로는 차이 없음. 위 숫자는 내보내기 도구 안에서 잰 값이에요.
  - 비교 그림 (왼쪽 PDF 시절 · 가운데 지금 · 오른쪽 빨강 = 1/255라도 다른 픽셀): `docs/qa/screenshots/2026-12-09-png-shelf-3x.png`, `2026-12-09-png-card-3x.png`, `2026-12-09-png-shelf-2x.png`.
- **크기 (Release, `docs/asset-size-comparison.md` 5장과 같은 방법, iPhone 17용):** `.app` 47.6 → 31.7MB · iPhone 17용 `Assets.car` 34.5 → 17.3MB · **설치 크기 44.5 → 27.3MB** · 다운로드(zip 어림) 36.5 → 19.9MB. 비교 문서의 C′ 어림(25.7MB)보다 1.6MB 큰 건 선반용과 카드용을 두 벌 넣었기 때문이에요.
- 회색 자리 그림 5개(탄산수 · 김치 · 두부 · 곤약 · 떡)는 그대로 (`AppTests/IngredientArtTests.swift`).

## 앱에 없는 재료 그림 `etc` (2026-12-22, 사용자 결정 (가))

- Figma `Illust/Ingredient/Etc` `1791:34798` (36×18)을 MCP `download_assets` PDF 그대로 `Assets/Ingredients/etc.pdf`에 두고, `tools/export_ingredients.py`의 `EXTRAS`(재료 목록 밖 그림, cell 1.5 × 0.75)가 `Ingredients/etc` · `Card/etc` PNG를 만들어요. `Data/ingredients.json`은 바꾸지 않아요.
- 코드: `IngredientCatalog.Unknown`. 쓰는 곳(사용자 결정 2026-12-22): 장보기 정리 얼럿 카드 32×16 · 칸 상세 카드 52×26(긴 변 52, 가운데) · 선반 24×12(배치 칸은 1×1 그대로, 그림은 칸 아래 — 선반 바닥 정렬 규칙). 선반은 36×18 PNG를 줄여 그려요.
