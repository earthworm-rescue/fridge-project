# 디자인 QA — 추천 요리 담기: 체크 완료 · '담은 요리' 버튼 · 도착 강조 (2026-12-13)

- 브랜치 `dish-picker-done` (커밋 bc5e6e2 · acfd10d · 709abaa · 0c4179b)
- 비교: 앱 스크린샷(@3x, 402×874pt)을 픽셀로 재고, Figma는 변수(get_variable_defs) · 레이어 크기(get_metadata)로 읽었어요. Figma · 코드는 고치지 않았어요.
- 화면: 식단표/재료추가(담은 것 0개) · 재료추가/1개 이상 · 재료추가/다 담음 · 첫 담기 툴팁 · 식단표 도착(강조 + 토스트).

## 요약

| # | 항목 | 결과 |
|---|---|---|
| 1 | 위 바 완료 버튼 = Icon/stroke/check | 일치 |
| 2 | '담은 요리' 버튼 켜짐 · 꺼짐 | 일치 (Figma 글자 변수는 PM이 붙여 이제 일치) |
| 2-b | 재료추가/다 담음 화면 | 차이 — 사용자 결정으로 앱이 앞섬, Figma 갱신 필요 |
| 3 | 첫 담기 툴팁 | 일치 |
| 4 | DS Button/Text 속성 · 값 | 일치 (Info Pressed는 Figma에 없음 — 임시 값) |
| 5 | 도착 강조 · 토스트 | 일치 / 강조는 Figma 시안 없음(임시 값), 보기에 문제 없음 |

## 1. 위 바 완료 버튼 — 일치

- 앱: `IconButton(.check, style: .accent)` = `Icon/stroke/check` (962:4249), 바탕 primitive/rose/300 (픽셀 #ffb2e3 = rose/300 값과 같음), 흰 체크.
- 크기 40 (픽셀 120px ÷ 3), 화면 오른쪽 끝에서 24, '담은 요리' 버튼과 간격 8 — Figma 위 바 크롭과 같아요.
- 참고: 자료의 `1-topbar-check.png`는 버튼 바꾸기 전(709abaa 앞) 화면이라 왼쪽에 옛 숫자가 보여요. 체크만 이 사진으로 봤고, 버튼은 4~7번 사진으로 봤어요.

## 2. '담은 요리' 버튼 (Picked Dishes Button = Button/Text Info · Flat · Full · Medium)

| 값 | Figma | 앱 (코드 · 픽셀) | 결과 |
|---|---|---|---|
| 높이 | 40 (Size/10) | 40 (120px) | 일치 |
| 안쪽 여백 | 위아래 8 (Spacing/2) · 좌우 16 (Spacing/4) | 8 / 16 | 일치 |
| 아이콘 | 켜짐 Icon/illust/memo · 꺼짐 Icon/illust/memo_mono, 24 | memo / memoMono, 24 (DSSize.s6) | 일치 |
| 아이콘–글자 간격 | 0 (아이콘 16+24=40, 글자 x 40) | HStack spacing 0 | 일치 |
| 문구 | "담은요리・3" / "담은요리" | "담은요리・n" (U+30FB) / "담은요리" | 일치 |
| 글꼴 | Round/Body 16/20 | DSFont.body | 일치 |
| 모서리 | Radius/full | DSRadius.full | 일치 |
| 켜짐 바탕 | semantic/bg/info → primitive/cyan/300 | 픽셀 #7becff = cyan/300 | 일치 |
| 켜짐 글자 | semantic/text/on-info → primitive/cyan/800 | 픽셀(가장 진한 곳) #016470 = cyan/800 | 일치 |
| 꺼짐 바탕 | semantic/bg/disabled → primitive/gray/200 | 픽셀 #eaeaea = gray/200 | 일치 |
| 꺼짐 글자 | semantic/text/on-disabled → primitive/gray/500 | 픽셀 #989898 = gray/500 | 일치 |
| 폭 (꺼짐) | 102 | 102 (684~990px) | 일치 |
| 폭 (켜짐 "・3") | 117 | 116.3 (641~990px) — 글자 폭 반올림 차이 | 일치 |
| 두 자리 ("・12") | — | 125, 왼쪽으로 늘고 오른쪽 끝 고정 | 문제 없음 |
| 자리 | 위 바, 체크 왼쪽 8 | 체크 왼쪽 8, 위아래 가운데 맞음 | 일치 |

- **글자 변수:** 처음엔 Figma 화면 인스턴스(재료추가/1개 이상)의 글자에 변수가 없어 검정이었는데, PM이 Info Default 컴포넌트 글자에 semantic/text/on-info를 붙였어요. 다시 읽어 보니 인스턴스가 text-on-info(primitive/cyan/800)를 써요 → **일치, Figma 쪽 할 일 아님.**
- **2-b 재료추가/다 담음 (차이 · 낮음 · 사용자 결정으로 앱이 앞섬):** Figma 이 화면은 아직 옛 숫자(Progress Counter)를 보여 줘요. 앱은 '담은요리・30' 버튼이에요. 추천: **디자인을 고쳐요** — 화면의 숫자를 Picked Dishes Button 인스턴스로 바꿔 주세요.

## 3. 첫 담기 툴팁 — 일치

| 값 | Figma (Tooltip 인스턴스) | 앱 | 결과 |
|---|---|---|---|
| 문구 | "담은 요리는 여기서 볼 수 있어요!" | 같음 | 일치 |
| 그림 | Icon/illust/memo 24 (전 kitchen gloves) | DSIcon.memo | 일치 |
| 말풍선 | x 76 ~ 330, 높이 60 | 77.3 ~ 330, 높이 59.7 (글자 폭 반올림) | 일치 |
| 꼬리 | 위쪽, 말풍선 왼쪽에서 214~230 → 꼬리 가운데 x 298 | 꼬리 끝 x ≈ 298 | 일치 |
| 위 틈 | 위 바 62 + 8 + 버튼 40 + 4 = y 114 | 버튼 아래 4 (코드 addTooltipTop) | 일치 |
| 오른쪽 끝 | 버튼 오른쪽 끝과 같음 (330) | 72 = 24 + 40 + 8 | 일치 |

- 꼬리는 버튼 가운데가 아니라 버튼 오른쪽 끝에서 32 안쪽을 가리켜요 — Figma도 같아요.

## 4. DS Button/Text (컴포넌트 세트 1045:1590) — 코드 값 대조

Figma 세트에 있는 조합: Tinted · Filled = Extrude, Plain = Flat, 모두 Radius Basic (각 Large · Medium · Small × Default · Pressed · Disabled = 27개) + Info Flat · Full · Medium Default · Disabled 2개.

| 값 | Figma | 코드 (TextButtonStyle) | 결과 |
|---|---|---|---|
| Large | 높이 44 (Size/11) · 모서리 12 (Radius/3) · 여백 16/8 · Round/Body Large · 아래 테 4 | 44 · 12 · 16/8 · bodyLarge · 4 | 일치 |
| Medium | 40 · 12 · 16/8 · Round/Body | 40 · 12 · 16/8 · body | 일치 |
| Small | 28 (Size/7) · 8 (Radius/2) · 8/4 · Round/Label | 28 · 8 · 8/4 · label · 테 2 | 일치 (Small 테 2는 Figma 변수가 아니라 숫자로 확인 못 함) |
| Radius Full | Radius/full 9999 | DSRadius.full | 일치 |
| Tinted | bg/tinted · text/on-tinted · shadow/tinted | 같음 | 일치 |
| Filled Disabled | bg/disabled · text/on-disabled · shadow/neutral | 같음 | 일치 |
| Info Default | bg/info · text/on-info | 같음 | 일치 |
| Info Disabled | bg/disabled · text/on-disabled | 같음 | 일치 |
| Info Pressed | **없음** | 임시 bg/info-strong (primitive/cyan/400) | 확인 못 함 — Figma에 없음 |
| 기본 Type | Tinted·Filled Extrude, Plain·Info Flat | `Kind.defaultType` 같음 | 일치 |
| 기본 Radius | Info Full, 나머지 Basic | 같음 | 일치 |

- 코드는 Figma에 없는 조합(예: Tinted Flat, Info Extrude)도 만들 수 있어요. Info · Plain은 Extrude여도 테 색이 없어 테가 안 그려져요 — Figma에 생기면 맞춰야 해요 (지금 화면에서 쓰는 곳 없음, 낮음).
- 추천: **Info Pressed는 디자인을 정해요** (Figma에 variant 추가). 그 전까지 코드 임시 값 그대로.

## 5. 도착 강조 · 토스트

**강조 (Figma 시안 없음 — 개발 임시 값, decisions.md 미정 항목)**
- 색: primitive/lime/400 70% → 흰 바탕 위 픽셀 #e4fb99 (계산값과 같음).
- 띠: 줄 높이 28 (Figma List Row/Meal 28과 같음), 글자 폭 + 양옆 4, 모서리 4 (Radius/1). 공책 빨간 세로줄(x 24) 오른쪽 4에서 시작해 줄을 넘지 않아요.
- 읽기: 검정 글자 · 연두 띠 대비 약 18:1 — 글자가 잘 읽혀요. 하늘색 공책 줄(primitive/cyan/200)과 색이 겹치지 않아 새 줄이 바로 눈에 띄어요.
- 시간: 켜기 0.15초 → 1초 유지 → 0.4초 꺼짐. 사진 한 장이라 움직임 느낌은 확인 못 함 — 한두 줄일 땐 충분하고, 여러 줄(예: 10줄 이상)이 화면 밖까지 이어질 때 1초가 짧을 수 있어요. 휴대폰에서 정할 때 함께 봐 주세요.
- 결과: 보기 문제 없음. 추천: **디자인을 정해요** — 사용자가 휴대폰에서 OK하면 Figma에 강조 상태 시안(색 · 시간)을 남겨요.

**토스트 "요리 3개를 담았어요." — 일치**
- 틀: 삭제 토스트(식단표/메인/식단추가의 Toast)와 같은 DS 토스트 — 어두운 바탕 primitive/gray/900 (픽셀 #2e2e2e), 높이 50 + 테두리 = 52 (Figma 52), 내용 폭.
- 그림: Icon/illust/check_circle (바탕 픽셀 #ffb2e3 = primitive/rose/300, 흰 체크) — 재료 추가 "담았어요" 토스트와 같은 그림.
- 자리: 토스트 아래 끝이 화면 아래에서 100 (픽셀 101 = 테두리 포함 1 차이). Figma 삭제 토스트 y 722 + 52 = 774 → 874 − 774 = 100. 일치.
- 실행취소 버튼 · 마침표 있음.

## Figma 쪽 할 일 (사용자 확인)

1. **재료추가/다 담음 화면** — 아직 옛 숫자(Progress Counter). Picked Dishes Button("담은요리・n")으로 바꿔 주세요 (사용자 결정으로 앱이 앞서 있어요).
2. **Button/Text Info Pressed variant 없음** — 앱은 임시로 semantic/bg/info-strong(primitive/cyan/400). 정해 주세요.
3. **도착 강조 시안 없음** — 휴대폰에서 정한 뒤 색(primitive/lime/400 70%) · 시간(1초)을 Figma에 남길지.
4. (해결됨) Info 글자 변수 — PM이 semantic/text/on-info를 붙여 이제 일치.
