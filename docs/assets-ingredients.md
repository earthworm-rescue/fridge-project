# 재료 그림 에셋 (Ingredients)

작성 2026-12-07 · 디자인 담당 · 원본: Figma `0s8y4JNETDm7n1e9FcVXyF`, Component 페이지 Illustration 섹션 `1091:5267`

## 1. 어디에 있나

- `App/Assets.xcassets/Ingredients/<재료 key>.imageset` — 재료마다 **PDF 벡터** 한 장 (`Preserve Vector Data` 켬, 원래 색 그대로, 템플릿 아님).
- 이름 = `Data/ingredients.json`의 재료 **`key`** (예: `milk`, `sliced_cheese`). `IngredientIllustration`이 `assetName: key`로 찾아요 (`docs/decisions.md` "재료 그림 파일 이름", 임시 `key`). 코드는 고치지 않아도 회색 자리 그림 대신 그림이 나와요.
- 폴더 이름은 이름 앞에 붙지 않아요 (`provides-namespace: false`).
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
- 주의: 붓 선이 많은 그림은 PDF가 커요. 마카로니 2.9MB, 펜네 0.97MB, 양파망 0.82MB, 푸실리 0.65MB, 통마늘 0.49MB. 227장 합계 약 20MB. 앱 크기가 문제가 되면 이 몇 장만 PNG 2배 · 3배로 바꾸는 걸 추천해요 (`docs/decisions.md` 미정에 올림).

## 4. 다시 내보내는 방법

Figma 파일은 **읽기만** 해요.

1. `tools/figma_ingredient_nodes.json`의 노드마다 PDF를 받아 한 폴더에 `n<노드 ID의 : 를 _로>.pdf`로 저장해요.
   - MCP `download_assets` (`defaultFormat: "pdf"`). Figma MCP는 1분에 부를 수 있는 횟수가 정해져 있어요. 한 번에 3개 안팎씩 받아요.
   - 컴포넌트를 더하거나 이름을 바꿨다면 Illustration 섹션 `1091:5267`에서 `Illust/Ingredient/` 컴포넌트 목록을 다시 뽑아 이 JSON을 고쳐요.
2. `python3 tools/export_ingredients.py <PDF 폴더>` — `Ingredients/` 폴더를 지우고 다시 써요. 끝에 짝 안 맞는 목록을 출력해요.
3. `~/.local/xcodegen/bin/xcodegen generate`

## 5. 앱에서 확인 (2026-12-07)

- `xcodegen generate` 뒤 `xcodebuild build` (iPhone Air 시뮬레이터) 성공. 에셋 카탈로그 경고 · 오류 없음. `Assets.car` 약 26MB (Debug, 시뮬레이터).
- `-inMemoryStore -seedSampleItems -openSpace fridge`로 연 공간 시트: 코드 변경 없이 회색 자리 그림이 그림으로 바뀌었어요. 그림 없는 두부 · 김치만 회색 그대로 (`docs/qa/screenshots/2026-12-07-ingredient-assets-space-fridge.png`).
- 우유(흰 팩)는 냉장 카드 바탕(`#FFF2EE`) 위에서 대비가 낮아 흐려 보여요. 그림은 선명해요 (번짐 없음).
