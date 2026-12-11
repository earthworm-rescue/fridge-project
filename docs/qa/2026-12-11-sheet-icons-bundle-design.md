# 디자인 QA — 시트 묶음 1·2 (실온·양념 벽지/선반판, 빈 칸 배지, 아이콘 교체)

- 날짜: 2026-12-11 · 브랜치 `sheet-icons-bundle` (9a8d30e) · 디자인 담당 (읽기만, 시뮬레이터 안 켬)
- 근거: 개발 스크린샷 `docs/qa/screenshots/2026-12-11-bundle1-*`, `-bundle2-*` + 코드 + Figma `0s8y4JNETDm7n1e9FcVXyF` 값 읽기
- 결과: **통과** (높음·중간 차이 없음, 낮음 1건 · 참고 1건)

## 1. 실온 · 양념 시트 (실온 화면 `648:7817`, 양념 화면 `648:12471`)

| 항목 | Figma | 앱 | 판정 |
|---|---|---|---|
| 칸 영역 바탕 | `Shelves` 채움 `primitive/orange/100` (#FFF2EE) | `.background(DSColor.Primitive.orange100)` | 일치 |
| 벽지 묶음 | `Wallpaper` 투명도 50%, 바탕 `primitive/amber/100` | Canvas 한 장에 amber100 → 묶음 전체 `.opacity(0.5)` | 일치 |
| 벽지 조각 | `Layer_1` 460×241, x −14, y 0·160·320·480 | `tileOffsetX −14`, `tileStep 160`, 높이 241 | 일치 |
| 줄무늬 | 조각당 140줄, 0.75pt, 끝 둥글게, `primitive/blue/300` | 10줄 × 기둥(33.033 간격), 0.75pt round, blue300 | 일치 |
| 튤립 | 바탕 `amber/100` · 잎 `blue/300` · 꽃 `red/400` (각 56개/조각) | 같은 토큰, Figma 벡터 좌표 그대로 | 일치 |
| 색이 primitive 토큰인지 | — | amber100 · orange100 · blue300 · red400 · brown600 모두 `DSColor.Primitive` (hex 값도 Figma와 같음) | 일치 |
| 칸 모양 | `Category Card` 채움 없음 · 모서리 0 · 아래 테두리 8 안쪽 `primitive/brown/600` (#87402E) | `.plank`: 채움·모서리 없음, 아래 8pt `Primitive.brown600` 판 | 일치 |
| 스크린샷 비교 | 실온·양념 나란히 (`bundle1-pantry/seasoning-vs-figma`) | 무늬 위치 · 색 · 판 두께 같아 보임 | 일치 |

- 칸 높이 157 vs Figma 153.25는 결정된 유지 사항이라 적지 않아요.

## 2. 빈 칸 배지 (빈 냉장 시트 `1456:32166`, 배지 `Show count` 끔)

- Figma: `Show count=false` → `음료 ›` (점 · 개수 없음), 셰브런 `Icon/stroke/caret_right` 16, `primitive/brown/500`.
- 앱 (`bundle1-empty-compartment-no-count`, 양념 시트의 빈 칸도): 개수 0이면 점 · 개수를 빼고 `이름 ›`만. → **일치**

## 3. 아이콘 교체 (대응표 `icon-map.md` 기준)

| 자리 | Figma 아이콘 · 크기 · 색 | 앱 | 판정 |
|---|---|---|---|
| 시트 머리 + / ✕, 정보 바 ✕ | `stroke/plus`·`close` 20, `semantic/icon/secondary` | `icon_plus`·`icon_close` 20, `Icon.secondary` | 일치 |
| 칸 상세 · 재료 추가 뒤로 / + | `stroke/back`·`plus` 20, icon/secondary | `IconButton` 20, `Icon.secondary` | 일치 |
| 정보 바 옮기기 · 삭제 · 다 썼어요 | `illust/arrow`·`trash`·`energy` 20, 원래 색 | `icon_move`·`icon_trash`·`icon_energy` 20, original | 일치 (스크린샷 `752:66999`와 같음) |
| 다 썼어요 확인 창 버튼 | `stroke/arrow_curl` 20, `semantic/icon/on-tinted` | 20, 버튼 글자색 `Text.onTinted` | **차이 낮음** (아래) |
| 재료 추가 `N개 추가하기` | `stroke/arrow_curl` 20 | 20, 버튼 글자색 | 일치 |
| 이미 추가한 재료 토스트 | `illust/check_circle` 20 | `icon_check_circle` 20, original | 일치 |
| 장보기 토스트 | `tab/cart_on` 20 (Toast `1116:50514`) | `tab_shopping_on` 20 | 일치 |
| 칸 배지 셰브런 | `stroke/caret_right` 16, `primitive/brown/500` | 16, `Text.category`(= brown500) | 일치 |
| 고른 재료 Chip ✕ | `stroke/close` 16, `semantic/text/on-chip` | 16, `Text.onChip` | 일치 |
| 양 태그 넉넉 · 보통 · 조금 | `illust/positive`·`caution`·`warning` 12 | `icon_status_*` 12, original | 일치 |
| 빈 칸 `재료 추가` 버튼 | (Figma 화면 없음) | `icon_plus` 20, 글자색 | 확인 못 함 (Figma 없음) |

- 에셋 (`Packages/DesignSystem/Sources/DesignSystem/Resources/Icons.xcassets`): 13개 모두 24×24 PDF, 그림(비트맵) 없음 = 벡터, `preserves-vector-representation: true`.
  stroke 6개(plus · close · back · arrow_curl · caret_right · check) = `template`, illust 7개(trash · move · energy · check_circle · status 3개) = `original`. → 일치
- **차이 낮음 — 확인 창 화살표 색 토큰:** Figma는 `semantic/icon/on-tinted`, 코드는 `Text.onTinted`. 둘 다 `primitive/red/500`이라 화면은 같아요. 추천: 그대로 두어도 됨 (나중에 Dialog 손볼 때 `Icon.onTinted`로 바꾸면 깔끔).
- **참고 — 칸 옮기기 메뉴 체크:** `Icon/stroke/check`를 넣었고 색은 시스템 메뉴가 정해요 (결정된 사항, 판정 안 함).

## 고칠 것

- 없음 (낮음 1건은 선택).
