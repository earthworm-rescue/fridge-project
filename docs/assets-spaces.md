# 공간 테마 배경 에셋 (냉동 · 실온 · 양념)

작성 2026-12-07 · 디자인 담당 · 원본: Figma `0s8y4JNETDm7n1e9FcVXyF`, Screen 페이지
최종 시안: 냉동 `648:2494` · 실온 `648:7817` · 양념 `648:12471` (모두 `주방/상세_v1-재료선택`, 402 × 874, 공간 시트가 열린 모습)

## 1. 어디에 있나

- `App/Assets.xcassets/Spaces/` — 모두 **PNG 2배 · 3배** (1배 칸은 비움, iPhone 전용). 폴더 이름은 이름 앞에 붙지 않아요 (`provides-namespace: false`).
- 그림이 아닌 것(선반 판 · 카드 바탕색)은 에셋이 없어요. 아래 3장 "코드로 그리는 것"의 값으로 그려요.

## 2. 에셋

| 에셋 | Figma 노드 | 크기 (pt) | 픽셀 (2배 / 3배) | 쓰는 곳 |
|---|---|---|---|---|
| ~~`space_seasoning_wallpaper`~~ (2026-12-11 삭제, 벽지는 코드로 그려요) | `Wallpaper_bg` `1346:41035` (Screen 페이지 맨 위, x −4542 · y 1039) | 1200 × 1200 | 2400² / 3600² | 양념 공간 시트 `Shelves` 뒤 벽지 (튤립 무늬 + 세로 줄). 시안 `648:12471` 안 `Wallpaper` `709:26301`(403 × 688)과 같은 무늬의 큰 판 |
| `space_freezer_card_texture_half` | `Texture` `648:4482` (냉동 `Category Card` `648:4481` 안) | 177 × 153 | 354 × 306 / 531 × 459 | 냉동 칸 카드(반 폭) 바탕: 하늘색 원형 그라데이션 + 잡티(Noise) |
| `space_freezer_card_texture_wide` | `Texture` `648:4663` (냉동 `Category Card` `648:4662` 안) | 362 × 153 | 724 × 305 / 1086 × 457 | 냉동 칸 카드(전체 폭) 바탕. 같은 효과를 넓은 카드 비율로 |

### 쓰는 방법

- **양념 벽지**: PNG 안에 Figma 레이어 투명도 **50%가 이미 들어 있어요** (알파 128). 코드에서 `.opacity`를 또 주지 마세요. 순서: `Shelves` 바탕색 `#FFF2EE`(`semantic/bg/card`) → 벽지 (왼쪽 위 맞춤, 시트 폭에 맞게 잘라 씀, 1pt = 1pt) → 칸 카드.
  - 벽지 바탕색 `#FAF4EC`(`primitive/amber/100`)도 PNG 안에 50%로 들어 있어요. 그래서 시트에서 보이는 바탕은 두 색이 섞인 색이에요.
- **냉동 카드 바탕**: 카드(모서리 20pt, `Radius 5`) 안을 가득 채우고 모서리로 잘라요 (`scaledToFill` + `clipShape`). Figma `Texture`는 모서리 없는 사각형이고 카드가 잘라요. 기기 폭이 달라 카드 크기가 바뀌면 늘려 써도 돼요 (그라데이션이라 티가 거의 안 나요). 반 폭 카드는 `_half`, 전체 폭은 `_wide`.
  - 왜 PNG: Figma `NOISE` 효과(흑백 잡티, 크기 0.5, 색 `#BCF5FF`)는 PDF 벡터로 나오지 않고 코드로 똑같이 만들기 어려워요. 그라데이션만 코드로 그리면 잡티가 빠져요.

## 3. 코드로 그리는 것 (에셋 없음)

| 무엇 | Figma | 값 | 메모 |
|---|---|---|---|
| 실온 선반 판 | 실온 `Category Card` (예: `648:10196`) 아래 선 | 아래쪽만 **8pt** 안쪽 선, `primitive/orange/400` `#FF9272` | 나무 무늬 · 그림 없음. 카드 아래 끝에 붙은 판 |
| 양념 선반 판 | 양념 `Category Card` (예: `648:15529`) 아래 선 | 아래쪽만 **8pt** 안쪽 선, `primitive/brown/600` `#87402E` | 같은 방식 |
| 실온 시트 바탕 | 실온 `Shelves` `648:10195` | `#FFF5D8` | **변수에 안 묶인 색** (아래 4장) |
| 양념 시트 바탕 | 양념 `Shelves` `648:15528` | `#FFF2EE` `semantic/bg/card` | |
| 냉동 카드 바탕색 | 냉동 `Category Card` `648:4481` | `#E1FBFF` `primitive/cyan/100`, 모서리 20pt | 텍스처 PNG 밑에 깔리는 색 (텍스처가 덮어 거의 안 보임) |
| 냉동 카드 텍스처 그라데이션 | `Texture` `648:4482` | 원형: `#BCF5FF` 0% → `#BCF5FF` 44% → `#FFFFFF` 100% (`primitive/cyan/200` → `primitive/white`) | 참고용. PNG에 들어 있어요 |
| 냉동 시트 바탕 | 냉동 `Shelves` `648:4480` | 채움 없음 (시트 흰색) | |

- 실온 벽지 `Wallpaper` `711:35352`(403 × 688, 투명도 40%)는 **숨김(visible off)** 이에요. 최종 시안에 안 보여서 내보내지 않았어요. 쓰려면 Figma에서 켜고 다시 정해야 해요.

## 4. 토큰 후보 (`docs/tokens.json`은 고치지 않았어요)

| 값 | 지금 | 제안 |
|---|---|---|
| `#FFF5D8` 실온 시트 바탕 | 변수 없음 (하드코딩) | 새 원시색 (예: `primitive/amber/50` 또는 `yellow/50`) + 의미 토큰 `semantic/bg/space-pantry` |
| `#FFF2EE` 양념 시트 바탕 | `semantic/bg/card` (= `primitive/orange/100`) | 공간 테마 의미 토큰 `semantic/bg/space-seasoning`로 따로 (카드 색을 바꾸면 양념 배경도 같이 바뀌는 걸 막기) |
| `#FF9272` / `#87402E` 선반 판 | `primitive/orange/400` / `primitive/brown/600` 직접 | 의미 토큰 `semantic/shelf/pantry` · `semantic/shelf/seasoning` |
| 선반 판 두께 8pt | `Border Width`에 1 · 2만 있음 | `Border Width/8` 또는 `Size/shelf-plank` |
| `#E1FBFF` 냉동 카드 바탕 · `#BCF5FF` 텍스처 | 원시색 직접 | 의미 토큰 `semantic/bg/space-freezer-card` |
| 벽지 투명도 50% (양념) · 40% (실온, 숨김) | 레이어 투명도 | 토큰 아님 — PNG에 넣었어요 (양념) |
| 카드 모서리 20pt | `Radius/5` | 그대로 |

## 5. 내보내는 방법 · 주의

Figma 파일은 **읽기만** 해요.

1. MCP `download_assets` (`defaultFormat: "png"`, `defaultScale: 2` 그리고 `3`)로 위 노드를 받아요.
2. **주의 — 투명도 있는 노드**: MCP PNG 내보내기는 레이어 투명도(`Wallpaper_bg` 50%)를 Figma 어두운 캔버스색 `#1E1E1E` 위에 **불투명하게 섞어** 줘요 (그래서 회색 판으로 나와요). Figma 앱 Export · 플러그인 `exportAsync`는 투명하게 줘요. 그래서 받은 PNG를 되돌려요:
   - `swiftc -O tools/unflatten_png.swift -o /tmp/unflatten_png`
   - `/tmp/unflatten_png <받은.png> <결과.png> 0.5 30` — 색 = (받은 값 − 0.5 × 30) ÷ 0.5, 알파 = 128. 다시 섞어 원본과 비교해 차이 0을 확인해요 (`maxDiff=0`).
   - 확인: 왼쪽 위 픽셀이 받은 PNG `(140, 137, 133)` → 결과 `#FAF4EC` 50% (= `Wallpaper_bg` 채움색). `exportAsync` 작은 크기(24px)로 알파가 128인지 따로 확인했어요.
3. 냉동 텍스처는 투명도가 1이라 받은 PNG 그대로 써요.
4. `<에셋>.imageset/<에셋>@2x.png`, `@3x.png` + `Contents.json`(1배 칸 비움).
5. `~/.local/xcodegen/bin/xcodegen generate`
