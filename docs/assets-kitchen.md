# 주방 메인 그림 에셋

작성 2026-12-06 · 디자인 담당 · 원본: Figma `0s8y4JNETDm7n1e9FcVXyF`, 화면 `599:20030` (`주방/메인`), 그림 프레임 `Illust_v2` `1000:16970`
기능 문서: `docs/features/kitchen-main.md` (5장 에셋 표, 4장 누르는 영역)

## 1. 어디에 있나

- `App/Assets.xcassets/Kitchen/` — 모두 **PDF 벡터** 한 장씩 (`Preserve Vector Data` 켬, 원래 색 그대로).
- 폴더 이름은 이름 앞에 붙지 않아요 (`provides-namespace: false`). 코드에서는 `Image("kitchen_basket")`처럼 이름만 써요.
- 파일을 넣었으니 `xcodegen generate`를 다시 돌려야 프로젝트에 보여요.

## 2. 그림 조각과 위치

좌표는 **그림 프레임(`Illust_v2`) 왼쪽 위 기준 pt**예요. 조각은 이 x, y에 **왼쪽 위를 맞춰** 놓고 크기는 그대로(1pt = 1pt) 써요.
그림 전체는 1150 × 650이에요.

| 에셋 이름 | Figma 노드 | x | y | 폭 | 높이 | 메모 |
|---|---|---|---|---|---|---|
| `kitchen_background` | `Wallpaper` `1000:16971` | 0 | 0 | 1150 | 650 | 뒤 배경. 벽지만 있어요. 투명 배경 (배경색은 앱이 칠함) |
| `kitchen_cabinet_lower` | `Cabinet` `1000:17206` | 255.53 | 393.36 | 382.03 | 246.05 | 아래 찬장 · 조리대 판 (실온) |
| `kitchen_fridge_body` | `Fridge shape` `1000:17219` | 0 | 175.45 | 256.90 | 464.18 | 냉장고 몸통 |
| `kitchen_freezer_drawer` | `Door-bottom` `1000:17254` | 1.99 | 483.93 | 252.07 | 154.04 | 냉장고 아래 서랍 (냉동) |
| `kitchen_fridge_left_door` | `Door-left` `1000:17257` | 3.59 | 179.18 | 124.27 | 303.98 | 냉장고 위 왼쪽 문 (냉장) |
| `kitchen_fridge_right_door` | `Door-right` `1000:17272` | 127.62 | 178.80 | 128.00 | 305.69 | 냉장고 위 오른쪽 문 + 메모지 2장 (냉장) |
| `kitchen_cabinet_upper` | `Cabinet` `1000:17288` | 887.37 | 34.08 | 264.13 | 240.33 | 위 찬장 (실온, 옆으로 밀어야 보임) |
| `kitchen_background_front` | 아래 6개 묶음 | 0 | 0 | 1150 | 650 | 앞 배경. 싱크대 `1000:17301`, 물주전자 `1000:17313`, 라자냐 팬 `1000:17314`, 냄비 `1000:17317`, 식빵 `1000:17473`, 오븐 `1000:17484`. **전등 · 토스터는 없어요** (아래 "Lottie가 그리는 것") |
| `kitchen_basket` | `Basket` `1000:17322` | 232.00 | 495.53 | 157.76 | 152.06 | 장바구니 (장보기). 2026-12-07부터 Lottie `Motion_basket`이 대신 그리고, 파일이 없거나 손 움직임 줄이기일 때만 이 그림 |
| `kitchen_seasoning_shelf` | `Group 521` `1334:19585` (새 그림 `1322:92940`) | 259 | 188 | 375.37 | 83.39 | 양념 선반 · 병 (양념 공간). 2026-12-07 바꿈: 후추통 빠짐(Lottie `Motion_pepper`), 오른쪽 병은 마요 · 토마토. PDF가 잘리지 않아 `OK` (MediaBox 375.365723 × 83.388031). 예전 `Group 520` `1000:17498`(258.97, 187.75, 375.37 × 82.88) 대신 |

- 크기가 Figma 노드 크기보다 조금 큰 조각이 있어요 (선 · 메모지가 노드 밖으로 나옴, 위 찬장은 둘레 4pt 투명 여백). 표의 x, y, 폭, 높이가 **PDF 그대로의 값**이니 이 값을 쓰면 원본과 똑같이 맞아요.
- 누르는 영역(기능 문서 4장)은 그림 좌표 사각형이라 이 표와 따로예요. 조각 크기로 영역을 잡지 마세요.

### 그리는 순서 (아래 → 위)

Figma 순서 그대로예요. 이 순서를 지켜야 겹치는 곳(토스터 아래 끝 · 찬장 위 끝, 싱크대 · 찬장 옆 끝)이 원본과 같아요.

1. `kitchen_background`
2. `kitchen_cabinet_lower`
3. `kitchen_fridge_body`
4. `kitchen_freezer_drawer`
5. `kitchen_fridge_left_door`
6. `kitchen_fridge_right_door`
7. `kitchen_cabinet_upper`
8. `kitchen_background_front`
9. Lottie `Motion_basket` (파일 없음 · 손 움직임 줄이기면 `kitchen_basket`)
10. `kitchen_seasoning_shelf`
11. (Lottie `Motion_pepper` — 선반 바로 위, 전등 아래)

- 배경이 두 장인 이유: 싱크대 · 물주전자 · 오븐 등은 Figma에서 냉장고 · 찬장보다 **위**에 그려져 있어요. 한 장으로 합치면 아래 찬장이 앞 물건 아래 끝을 덮어서 원본과 달라져요.

### Lottie가 그리는 것 (앞 배경에서 뺌, 2026-12-06)

| 뺀 노드 | 대신 그리는 Lottie | Figma |
|---|---|---|
| 전등 `Pendant lamp` `1000:17296` | `App/Resources/Motion/Motion_pendant.json` (120 × 320) | `Motion_pendant` `1322:96772` |
| 토스터 `Toaster` `1000:17434` (튀어나오는 식빵 조각 포함) | `App/Resources/Motion/Motion_toaster.json` (110 × 127) | `Motion_toaster` `1322:90547` |
| 장바구니 `Basket` `1000:17322` (2026-12-07) | `App/Resources/Motion/Motion_basket.json` (168 × 164, 그림 x 228 · y 486) | `Motion_basket` `1348:18671` |
| 후추통 (양념 선반 `1334:19585` 안, 2026-12-07) | `App/Resources/Motion/Motion_pepper.json` (60 × 102, 그림 x 301 · y 156) | `Motion_pepper` `1342:18630` (내보내기 `1342:18721`) |

- 식빵 `1000:17473`(토스터 오른쪽 덩어리 빵, 68 × 61)은 Lottie에 없어서 앞 배경에 남겨요. 토스터 Lottie의 `Sliced bread`는 토스터 안에서 튀어나오는 조각(약 42 × 36)이라 다른 그림이에요.
- `Motion_fridge.json`은 냉장고 문 쪽이라 앞 배경과 상관없어요.
- 후추 위치는 **이미 그림 좌표**예요 (+476 안 더함). 선반 새 그림 `1322:92940`도 그림 좌표라 그대로 써요. 후추통은 Figma에서 빠진 채로 내보내져요 (`SHELF_EXCLUDED`).
- `Motion_pepper.json`이 번들에 없으면 앱은 그 움직임만 건너뛰어요 (선반 위 후추 자리는 비어 보임).
- 뺀 목록은 `tools/export_kitchen.py`의 `FRONT_EXCLUDED`에 있어요. 다시 넣지 마세요 (Lottie와 두 번 그려져요).
- 토스터 · 전등이 있던 곳은 앞 배경에서 투명이에요. Lottie를 그 자리에 놓아야 해요.

## 3. 아이콘

| 에셋 이름 | Figma 노드 | 크기 | 메모 |
|---|---|---|---|
| `tab_kitchen_on` | `Icon/tab/space_on` `962:4213` | 36 × 36 | 부엌 탭 켜짐 (하늘색 냉장고) |
| `tab_kitchen_off` | `Icon/tab/space_off` `962:4214` | 36 × 36 | 부엌 탭 꺼짐 |
| `tab_mealplan_on` | `Icon/tab/menu_on` `962:4211` | 36 × 36 | 식단표 탭 켜짐 |
| `tab_mealplan_off` | `Icon/tab/menu_off` `962:4212` | 36 × 36 | 식단표 탭 꺼짐 |
| `tab_shopping_on` | `Icon/tab/cart_on` `962:4215` | 36 × 36 | 장보기 탭 켜짐 |
| `tab_shopping_off` | `Icon/tab/cart_off` `962:4216` | 36 × 36 | 장보기 탭 꺼짐 |
| `guide_card_icon` | `Icon/tab_pack_off` `617:22864` | 36 × 36 | 안내 카드 위 아이콘 |

- 탭 아이콘 컴포넌트는 24pt예요. `Tab Bar`(`814:1131`) 안에서는 36pt로 1.5배 키워 써서, 에셋도 1.5배(36pt)로 만들었어요. 모양은 Figma 36pt 인스턴스와 같아요.
- 탭 항목 뒤의 흰 선택 배경(`Selection`)은 아이콘에 없어요. 코드로 그려요.

## 4. 다시 내보내는 방법

Figma 그림이 바뀌면 아래 순서로 다시 만들어요. Figma 파일은 **읽기만** 해요.

1. 위 표의 노드마다 Figma에서 PDF를 받아 한 폴더에 `n<노드 ID의 : 를 _로>.pdf` 이름으로 저장해요 (예: `1000:17257` → `n1000_17257.pdf`).
   - MCP로는 `download_assets` (`defaultFormat: "pdf"`)가 편해요. 큰 파일(벽지 3MB)도 바로 받아져요.
2. 그림 프레임이 402pt 폭으로 잘려 있어서, 화면 밖 조각은 Figma PDF가 깨져서 나와요.
   - 크기만 잘리는 것 (벽지 · 아래 찬장): 스크립트가 크기를 고쳐요 (`export_kitchen.py`의 `WIDTH_FIX`).
   - 위치 값이 `nan`으로 나오는 것 (위 찬장 · 싱크대 · 라자냐 팬 · 냄비 · 식빵 · 오븐): `tools/kitchen_pdf_fixes.json`의 값으로 바꿔요 (`CM_FIX`). 이 값은 `use_figma`에서 `node.exportAsync({format: 'PDF', useAbsoluteBounds: true})`로 받은 PDF의 `cm` 줄 숫자예요. 그 조각을 Figma에서 고쳤다면 이 값도 다시 뽑아야 해요.
   - 조각 위치가 바뀌었다면 `tools/export_kitchen.py`의 `SOURCES` 좌표도 고쳐요.
     주의: `Illust_v2` 안 내용은 가로로 밀려 있을 수 있어요 (2026-12-06 기준 Figma x = 표 x − 476, y는 같음). 조각끼리의 차이만 보고 `SOURCES`(1150pt 그림 기준)로 옮겨요.
   - 앞 배경 물건을 더하거나 뺄 때는 `ASSETS`의 `kitchen_background_front` 노드 목록을 고쳐요. Lottie로 옮긴 물건은 `FRONT_EXCLUDED`에 적어요.
3. `python3 tools/export_kitchen.py <PDF 폴더>` — imageset과 `Contents.json`을 다시 써요. 끝에 위치 표를 출력해요.
4. 확인: `sips -s format png <에셋>.pdf --out /tmp/a.png`로 몇 장 그림으로 바꿔 봐요.
5. `~/.local/xcodegen/bin/xcodegen generate`

## 5. 확인한 것 (2026-12-06)

- 17개 PDF 모두 `%PDF`로 시작하고 macOS 미리보기(CoreGraphics)로 열려요.
- 모든 조각을 순서대로 겹친 그림이 Figma `Illust_v2` 화면(0~402pt)과 같은 자리에 보여요. 화면 밖(싱크대 · 오븐 · 위 찬장 · 전등)도 빠진 곳 없이 나와요.
- 위 찬장 · 오른쪽 문 · 배경(앞) · 부엌 탭 아이콘을 PNG로 바꿔 눈으로 봤어요.

## 6. 앞 배경 다시 내보냄 (2026-12-06)

- 전등 · 토스터를 빼고 `kitchen_background_front.pdf`를 다시 만들었어요 (1150 × 650, 원점 그대로). 다른 에셋 16개는 바이트까지 같아요.
- `%PDF-1.7`로 시작해요. `sips`로 PNG로 바꿔 예전 PDF와 픽셀 비교: 달라진 픽셀은 모두 토스터 · 전등 자리 안이고, 남은 6개는 같은 자리예요.
- 원본 PDF는 같은 날 받은 Figma PDF를 다시 썼어요. 남은 6개 노드의 크기 · 서로 간 위치가 Figma와 같은지 `get_metadata`로 확인했어요.

## 7. 양념 선반 바꿈 (2026-12-07)

- `kitchen_seasoning_shelf.pdf`를 `Group 521` `1334:19585`(새 그림 `1322:92940`, 후추통 뺌) PDF로 다시 만들었어요. `export_kitchen.py`의 `SOURCES` / `ASSETS`를 고쳐 같은 PDF 폴더로 다시 돌리면 똑같이 나와요 (`OK`, 크기 고치기 없음).
- 그림 좌표 (259, 188), 375.37 × 83.39. 예전 조각과 겹쳐 봤어요: 왼쪽 끝(259) · 선반 판 자리는 같고 위 끝이 0.25pt 아래 · 높이 0.5pt 커요. 병 모양 · 자리가 바뀐 건 새 그림 그대로예요.
- 다른 에셋(배경 · 냉장고 · 토스터 · 전등)은 그대로예요.

## 8. 밤 그림 · 첫 방문 이름표 · 요정 아이콘 (2026-12-07)

밤 장면(기능 명세 10-4)은 Figma `Illust_v2_dark` `1346:28251`(1156 × 650)을 낮 그림처럼 조각으로 내보내 바꿔 끼워요.

- 받기: 아래 노드를 PDF로 받아 낮과 같은 방법(`n<노드>.pdf`)으로 한 폴더에 둬요. 밤 그림은 프레임이 내용을 자르지 않아 `nan` · 크기 고치기가 없어요.
- 만들기: `python3 tools/export_kitchen.py <PDF 폴더> --set night` — 밤 에셋 · 이름표 · 요정 아이콘만 다시 써요 (낮 에셋은 그대로). 요정 아이콘은 `App/Assets.xcassets/Fairy/`에 들어가요.
- 좌표: 밤 그림 x − 2 = 낮 그림 x (아래 찬장 · 위 찬장 · 싱크대 · 주전자 · 식빵 · 오븐 · 전등이 모두 같은 차이). 양념 선반만 후추 Lottie와 맞추려고 낮 선반 자리 (259, 188)예요. 밤 Lottie 3개는 낮 Lottie 자리에 그대로 놓아요 (Figma 밤 그림 안 토스터는 5.7pt, 냉장고는 1pt 다르지만 낮 자리에 맞춤 — 바꿔 끼울 때 튀지 않게).

| 에셋 | Figma 노드 | 그림 좌표 (x, y) | 크기 |
|---|---|---|---|
| `kitchen_night_background` | 벽지 `1346:28252` (그림 (73.14, 269.85)) | 0, 0 | 1150 × 650 |
| `kitchen_night_background_front` | 싱크대 `28535` · 주전자 `28547` · 팬 `28548` · 냄비 `28551` · 식빵 `28645` · 오븐 `28656` | 0, 0 | 1150 × 650 |
| `kitchen_night_cabinet_lower` | `1346:28487` | 255.53, 393.36 | 382.03 × 246.05 |
| `kitchen_night_cabinet_upper` | `1346:28525` | 891.37, 38.08 | 256.13 × 232.33 |
| `kitchen_night_seasoning_shelf` | `Group 522` 안 (후추 `Motion_pepper_dark` 뺌) | 259, 188 | 375.37 × 83.39 |
| `kitchen_night_lit_furniture` | 불빛 받은 가구 `Group 768` `1346:28820` | 387.00, 269.85 | 763.44 × 369.60 |
| `kitchen_night_floor_light` | `Floor light · fixed` `1346:29095` | 535.33, 639.45 | 455.38 × 10.55 |
| `kitchen_night_fridge_right_door` | `1384:18895` | 낮 문 자리 (126.62, 180.35) | 128.00 × 305.69 |
| `kitchen_night_freezer_drawer` | `1384:18888` | 낮 서랍 자리 (0.99, 485.48) | 252.07 × 154.04 |
| `Fairy/fairy_icon` | `Icon/illust/fairy` `1346:40923` | — | 24 × 24 |

- 흔들리는 불빛 원뿔(마스크 `1346:28818` · 밝은 바닥 `28819` · 노란 삼각형 `29094`)은 PDF가 아니라 코드의 벡터 경로예요 (`KitchenNightLightPaths`, `KitchenNightLight`). 마스크 PDF는 크기가 `-inf`로 깨지고, 나머지 둘은 프레임에 잘려 돌리면 틈이 생겨요. 경로는 `download_assets`의 SVG에서 그대로 옮겼어요. 흔들림 축은 그림 (763.048, 176.373) (2026-12-08 밤 전등을 낮 자리로 옮기며 꼭지가 20pt 내려감), 각도는 `Motion_pendant` 갓 회전 키프레임과 같아요. 2026-12-08 Figma에서 세 모양의 아래 끝을 55pt 늘렸어요 (흔들려도 바닥까지 빛이 닿게, 바닥 선 y 639.454에서 잘림) — 새 SVG로 다시 옮김. 마스크·밝은 바닥은 바닥 선에서 곡선을 나눠 바닥 아래 점만 늘렸어요 (바닥 위는 원래 경로 그대로라 쉴 때 모습이 같아요). 2026-12-08 원뿔을 y +20 옮긴 뒤 바닥 불빛 PDF(`1346:29095`)를 다시 받아 `tools/export_kitchen.py`의 같은 방법으로 바꿨어요.
- 첫 방문 화살표(보이는 고리 두 개 `Fridge Arrow` `1456:22747`의 3줄, 2026-12-08 바꿈)와 반짝임 6줄도 trim path로 그리려고 벡터 경로로 넣었어요 (`KitchenVectorPaths.swift`). 첫 방문 D안 이름표 PDF 4개(`first_visit_label_*`)는 E안으로 바꾸며 지웠어요 (2026-12-08).
- 밤 Lottie `Motion_fridge_dark` · `Motion_toaster_dark` · `Motion_pepper_dark`: 낮 파일과 크기(272 × 484 · 110 × 127 · 60 × 102) · 60fps · 159프레임 · 냉장고 문/서랍 묶음 이름이 같은지 확인했어요.
- 확인: 모든 PDF가 `%PDF`로 시작하고 `nan`이 없어요. `sips`로 PNG로 바꿔 낮 그림과 겹쳐 봤어요.

## 9. 첫 방문 4번 장면 (2026-12-08)

Figma `주방/메인_최초_4` (`1456:27061`, 402 × 874 화면 좌표)에서 PDF로 내보냈어요. 모두 화면 틀로 잘린 모양이라 자리도 잘린 자리예요. 앱은 402 × 874 그림을 화면 폭에 맞춰 늘려 그려요 (`FirstVisitDoorScene`).

| 에셋 | Figma 노드 | 화면 좌표 (x, y) | 크기 | 메모 |
|---|---|---|---|---|
| `first_visit_door_scene` | `Fridge` `1456:29732` | 0, 68 | 402 × 806.249 | 냉장고 클로즈업 전체 (열린 오른쪽 문 · 안쪽 선반 그림 포함) = 끝 모습 |
| `first_visit_door_fridge_shape` | `Fridge shape` `1456:29733` | 0, 82 | 402 × 792 | 몸통만. 닫힌 문 사이 틈 · 열린 문이 삐져나온 위 띠를 덮을 때 써요 |
| `first_visit_door_drawer` | `Group 864` `1456:29804` | 0, 711.621 | 402 × 162.379 | 아래 서랍. 열린 문이 삐져나온 아래 띠를 덮을 때 써요 |

- 닫힌 문은 새 에셋이 아니라 부엌 오른쪽 문(`kitchen_fridge_right_door`)을 ×2.0355로 키워 (181.77, 88.82, 260.55 × 622.24)에 그려요. 배율은 왼쪽 문의 부엌 자리 (3.59, 179.18, 124.27 × 303.98)와 4번 자리 (−70.69, 89.59, 252.95 × 618.73)에서 구했어요.
- 확인: PDF 3개 모두 `%PDF`로 시작하고, 앱에서 0.8초(문 다 열림) 모습이 Figma 4번과 같아요.
