# 디자인 QA — 장보기 칸 고르기 시트 (2026-12-15)

- 대상: 브랜치 `feat-shopping-compartment-picker` 커밋 `c425807` (워크트리 밖 복사본에서 빌드, 임시 시뮬레이터 `tmp-dqa-picker` iPhone 17 / iOS 27.2, 끝나고 지움)
- 비교 기준 Figma (`0s8y4JNETDm7n1e9FcVXyF`, 읽기만 함)
  - 장보기 칸 고르기 처음 — [재료입력완료_칸고르기_처음](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF?node-id=1756-33998)
  - 냉동을 펴서 간식,얼음을 고른 모습 — [재료입력완료_칸고르기_선택](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF?node-id=1756-34571)
  - 시트를 닫고 곤드레나물 분류가 `냉동`으로 바뀐 목록 — [재료입력완료_칸고르기_완료](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF?node-id=1756-35001)
  - DS 원본: `List Row/Group Header` 1130:16391, `List Row/Option` Middle 1130:16415 · Last 1130:16507, `Radio` On 1130:16353 · Off 1130:16351 · Disabled 1130:16355, `Button Group` 1065:1809, `Sheet Header` 814:1230, `Tag/Style=Neutral` 1058:1801, `Icon/stroke/caret-down` 1116:39369 · `caret-up` 1116:39371
  - 내 주방 칸 옮기기 시트 (같은 시트의 `현재칸` 태그 · 흐린 Radio 참고) — [주방/메인](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF?node-id=1116-36922)
- 방법: Figma 노드 값(크기 · 여백 · 색 변수 · 글꼴 · 효과)을 읽고, 앱 3배 스크린샷을 점 단위로 재서 비교. 색은 앱 픽셀 hex와 Figma 변수 값을 숫자로 맞춰 봄.
  Figma 화면 그림은 1배로만 받아져서 위치 차이는 ±1pt 안쪽은 가려낼 수 없어요 (아래 "확인 못 함").
- 나란히 비교 그림 (왼쪽 Figma · 오른쪽 앱): `~/Library/Application Support/Claude/side-session-notes/local_9667405a-5f41-4707-9a55-148c40e7bc69/shopping-picker/`
  `dqa-1-first-figma-vs-app.png` · `dqa-2-select-figma-vs-app.png` · `dqa-3-done-figma-vs-app.png` · `dqa-2a-expanded-app.png`(펴기만 한 모습) · `dqa-4-reopen-app.png`(다시 열기 · `현재칸` 태그)

## 결과 요약

시트 · 목록 쪽에서 Figma와 다른 값은 찾지 못했어요. 바로 알 수 있는 차이는 칸 이름 `간식·얼음`(앱) vs `간식,얼음`(Figma) 하나이고, 이건 이미 사용자에게 물어볼 목록에 있어요.

## 일치 (숫자로 확인)

| 항목 | Figma | 앱 |
|---|---|---|
| 뒤 어둡게 | `bg/dim-sheet` 검정 50%, 화면 전체(상태 막대 포함) | 흰 바탕 위 #808080 (= 검정 50%), 상태 막대까지 덮음 ✓ |
| 시트 자리 (처음) | x 20–382, y 496–854 (아래 20 · 좌우 20) | x 20.0–382.0, y 496.0–854.0 ✓ |
| 시트 자리 (고르는 중) | x 20–382, y 296–854 | x 20.0–382.0, y 296.0–854.0 ✓ |
| 시트 모서리 | 32 (`Radius/8`) | 모서리 곡선 픽셀이 Figma와 ±0.6pt 안에서 겹침 ✓ |
| 시트 그림자 | Drop shadow y0 · blur 16 · 검정 8% (`Shadow/Float`) | 시트 아래 바깥 픽셀 #7a7a7a = Figma #7a7a7a ✓, 코드 `DSShadow.float` |
| 시트 바탕 | `bg/default` #ffffff | #ffffff ✓ |
| 손잡이 | 45×2, `primitive/gray/300` #cecece, y 512–514 | #cecece, y 512.0–514.0 ✓ |
| 제목 `칸 고르기` | `Round/Title` 24/32, `text/primary`, x 42 | x 42.0–110.0, #000000 ✓ (세로는 아래 "확인 못 함") |
| 닫기 버튼 | `Button/Icon` Subtle 28, 바탕 `bg/subtle` #f5f5f5, 아이콘 `icon/secondary` #7d7d7d, y 540–568 | #f5f5f5 · #7d7d7d, y 540.0–568.0, 아이콘 x 342–354 · y 548–560 ✓ |
| 공간 줄 (`List Row/Group Header`) | 높이 44, 위아래 8, 사이 8, 아이콘 24 (원래 색), 이름 `Round/Body Large` 18/28 | 줄 간격 44 (611 · 655 · 699 · 743), 아이콘 테두리 상자 Figma와 같은 자리 · 같은 색(#023912 · #e1c299 · #ff2200 등) ✓ |
| 꺾쇠 아이콘 | `Button/Icon` Plain(안쪽 4) + `caret-down`/`caret-up` 20, `icon/secondary` #7d7d7d, 모양 11.7×5.8 | x 341.7–353.3 · y 609–615(접힘) / 453–459(펼침), #7d7d7d ✓. 펼친 무리만 `caret-up` ✓ |
| 칸 줄 (`List Row/Option`) | 높이 40, 좌우 4, 사이 8, 이름 x 69 | 줄 간격 40 (498 · 538 · 578 · 618 · 658), 이름 시작 x 69.3 ✓ |
| 가지 선 | 16×40, `border/default` #eaeaea 1pt; Middle = 꺾쇠 + 아래로 이어지는 선, Last = 꺾쇠만 | 세로선 x 50.7–51.3 #eaeaea (Figma x 50–51), 꺾쇠 끝 x 57, 마지막 줄 아래 선 없음 ✓ |
| Radio Off | 20, 테 1 안쪽 `border/default` #eaeaea | #eaeaea, y 528–548 ✓ |
| Radio On | 20, 테 7 안쪽 `border/selected` #ffb2e3, 가운데 흰 6 | #ffb2e3 테 · 가운데 #ffffff, 같은 자리 ✓ |
| 버튼 꺼짐 (처음) | `Button/Text` Extrude Tinted Disabled: 바탕 `bg/disabled` #eaeaea, 아래 테 4 #cecece, 글자 · 아이콘 `text/on-disabled` #989898, 모서리 12, 322×44, y 786–830(+4) | #eaeaea · #cecece · #989898(글자 · 화살표 둘 다), y 786–834 ✓ |
| 버튼 켜짐 (고른 뒤) | 바탕 `bg/tinted` #ffd7ef, 아래 테 `shadow/tinted` #ffb2e3, 글자 `text/on-tinted` #ff2200 | #ffd7ef · #ffb2e3 · #ff2200 ✓ |
| 버튼 글자 · 아이콘 자리 | 글자 x 141–261, `arrow_curl` 20 | x 141.0–260.3 ✓ |
| 분류 칸 흐린 `분류` | `Round/Body Large` 18/28, `text/placeholder` #b4b4b4, 오른쪽 맞춤 | 어둡게 없을 때 #b4b4b4, 어둡게 위에서 #5a5a5a = Figma #5a5a5a, x 360.7–380.0 (Figma 361–381) ✓ |
| 고른 뒤 분류 칸 | `냉동`, `text/primary` #000000, 오른쪽 맞춤 x 359–381 | `냉동` #000000, x 358.7–380.3 ✓ |
| 고른 뒤 화면 나머지 | 문구 `NEED 2 ITEM, BUY 0 ITEM`, 정리 버튼 꺼짐(Info Disabled), 연필 · 수정테이프 자리 | 같음 ✓ |
| `현재칸` 태그 (다시 열 때) | `Tag` Neutral 61×24: 바탕 `bg/subtle` #f5f5f5, 안쪽 4/8, 사이 2, `check_circle` 12, `Round/Caption` 12/16 `text/secondary` #7d7d7d, 이름 뒤 8 | 바탕 #f5f5f5 x 137–197.7 · y 486.3–509.7 (≈61×24), 아이콘 분홍 원 x 146.3–155.7, 글자 #7d7d7d ✓ |
| 토큰 연결 | 위 색은 모두 semantic/primitive 변수에 묶여 있음 | 코드도 `DSColor.Background.dimSheet` · `Border.selected/default` · `Text.placeholder` · `Background.tinted/disabled` · `Shadow.tinted/neutral` · `DSRadius.s8` · `DSSpacing.s5` 등 토큰으로 씀 ✓. 숫자 그대로 쓴 값은 Radio 테 7 · Secondary 폭 115 · 움직임 0.3/0.2초뿐 — 앞 두 개는 Figma에도 변수가 없는 값 |

## 차이 → 질문 (사용자 확인 필요)

새로 찾은 시각 차이는 없어요. 이미 물을 예정인 것과 겹치는 의견만 적어요.

1. **칸 이름 구분 기호** (이미 질문 목록에 있음) — Figma `간식,얼음` · `밥,면,빵` · `고기,생선` · `채소,과일` / 앱 `간식·얼음` · `밥·면·빵` …. 위치: 칸 줄 이름 (`dqa-2-select-figma-vs-app.png`). 앱 글자가 가운뎃점 때문에 2–3pt 더 길어요 (간식·얼음 x 69–127 vs Figma 69–124).
   의견: 내 주방 칸 이름(카탈로그)과 같은 글자를 쓰는 게 맞다고 봐요 → Figma 글자를 앱에 맞추는 쪽 추천 (디자인 고침, 낮음).
2. **옵션 줄 높이 40** (이미 질문 목록에 있음) — Figma 40 = 앱 40으로 같아요. 의견: 칸 줄은 줄 전체가 눌리고 위아래 줄과 붙어 있어 40도 쓸 만하지만, Apple 기준 44를 지키려면 Figma `List Row/Option`을 44로 바꾸는 쪽(디자인 고침)이 깔끔해요.
3. **다시 열 때 모습 · 시트 움직임** (이미 질문 목록에 있음) — 다시 열면 고른 무리가 펴지고 고른 칸에 `현재칸` 태그 + 분홍 Radio, 버튼 켜짐 (`dqa-4-reopen-app.png`). Figma에 이 화면이 없어서 비교 기준이 없어요. 의견: 태그 모양 자체는 내 주방 칸 옮기기 시트의 태그와 값이 같아요.

## 확인 못 함

- **제목 · 버튼 글자 세로 위치 ±1pt 안쪽**: Figma 그림이 1배로만 받아져서 0.7pt 정도 차이(제목 잉크 y 545.7 vs 545, 처음 화면 버튼 글자 y 801 vs 802 — 고르는 중 화면에서는 둘 다 801)를 진짜 차이인지 반올림인지 가려낼 수 없어요. 레이아웃 값(제목 줄 위 8 · 높이 48, 버튼 위아래 8)은 코드와 Figma가 같아요.
- **흐린 Radio (Disabled, 테 7 #eaeaea)**: 장보기에서는 고를 수 없는 칸이 없어 화면에 안 나와요. 코드 값(테 7 `border/default`)은 Figma `1130:16355`와 같음. 내 주방 칸 옮기기 연결 때 다시 봐요.
- **시트 움직임**: Figma에 움직임 값이 없어 비교 대상 없음 (이미 질문 목록).

## 범위 밖 (이번 변경 아님, 참고)

- 뒤 화면의 날짜(`26.12 / 3주차` vs Figma `26.10 / 2주차`)와 주간 ASCII 그림은 날짜에 따라 바뀌는 값이라 달라요.
- 탭 바 유리 효과 · 상태 막대 배터리 모양은 시스템/기존 화면 몫이라 이번 비교에서 뺐어요.
