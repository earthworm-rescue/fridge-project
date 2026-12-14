# 디자인 QA — 장보기 탭 1차 (브랜치 `shopping-v1`, HEAD b166d80)

2026-12-14 · 디자인 담당 · Figma는 읽기만 했어요 (고친 것 없음).

- 기기: 임시 시뮬레이터 `tmp-design-shopping` (iPhone 17, iOS 27.2) 하나만 사용 → 끝나고 끄고 지움.
- 비교 방법: Figma 화면을 1배(402×874)로 받고, 앱 화면(3배 1206×2622)을 402폭으로 줄여 나란히 놓고, 점선 · 글자 · 칠의 자리를 픽셀로 재서 pt로 적었어요. 색은 Figma 변수 값과 앱 픽셀 hex를 비교했어요.
- 기준: 사용자 시안(`Screen` 페이지 `장보기/…`) + `Shopping Drafts (Claude)`. 값이 다르면 `docs/decisions.md` 결정 > Figma 현재 값 > 명세 순.
- 비교 그림 (스크래치 폴더, 커밋 안 함): `/private/tmp/claude-502/s/824587982822/scratchpad/dqa-shop/` 의 `cmp_empty.png` · `cmp_struck.png` · `cmp_swipe.png` · `cmp_typing.png` · `cmp_typing2.png` · `cmp_misc.png` · `cmp_sheet.png` · `crop_top.png` · `crop_dd.png` (왼쪽 Figma · 오른쪽 앱).

링크 틀: `https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=<id>`

## 요약

| # | 화면 (Figma) | 결과 |
|---|---|---|
| 1 | 빈 화면 + 툴팁 ① — [장보기/메인/빈화면](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=736-37244) | **차이 (중간)** — 세로 자리 · 안내 글 크기 (D1 · D2) |
| 2 | 빈 화면 + 툴팁 ② — [장보기/메인/빈화면](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1678-27979) | 확인 못 함 (화면) · 코드 자리 일치 |
| 3 | 빈 화면 + 키보드 — [장보기/메인/빈화면_키보드](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=285-16126) | **차이 (중간)** — 안내 글 20 vs 18 (D2) |
| 4 | 쓰는 중 · 추천 목록 — [장보기/메인/빈화면_키보드_입력중 "양"](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1680-34860) | 일치 (예시 재료만 다름 — 개발 확인 3) + 낮음 D6 |
| 5 | 앱에 없는 재료 — [장보기/메인/빈화면_키보드_입력중 "리스트에 없는…"](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1680-36176) | 일치 (세로 자리는 D1과 같은 원인) |
| 6 | 줄 밀기 삭제 — [장보기/메인/재료입력완료_목록스와이프_삭제](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1680-30813) | 일치 + 낮음 D4 (`삭제` 알약 6pt 왼쪽) |
| 7 | 줄 밀기 샀음 — [장보기/메인/재료입력완료_목록스와이프_완료](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1680-31759) | 일치 |
| 8 | 4줄 그음 + `정리・4` — [장보기/메인/재료입력완료_목록스와이프_완료 (연필 여러 줄)](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1680-32492) | 일치 + 낮음 D3 (점선마다 1pt 밀림) · 개발 확인 1 (정렬 아이콘 색) |
| 9 | 넣은 줄 — 초안 [장보기/메인/재료입력완료_넣음](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1687-32414) | 일치 + 낮음 D5 (`넣음` 사이 4 vs 8) |
| 10 | 정렬 분류별 — 초안 [장보기/메인/정렬_분류별](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1687-33381) | 일치 (아이콘 색은 개발 확인 1) |
| 11 | 재료 보기 시트 — [장보기/재료선택](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1678-31892) | 일치 + 낮음 D7 (뒤 어둡기, 기존 시트 공통) |
| 12 | 토스트 (담기 · 샀어요 · 삭제 · 정리) — [재료입력완료_toast](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1678-28345) 등 | 확인 못 함 (화면) · 문구 · 아이콘 코드 일치 |
| 13 | 수정테이프 띠 — 초안 [재료입력완료_수정테이프_지우는중](https://www.figma.com/design/0s8y4JNETDm7n1e9FcVXyF/?node-id=1687-32725) | 확인 못 함 (끌기 필요) |
| 14 | 눌림: `Dropdown Item` Pressed · `정리・n` Pressed | 코드 값 일치 · 화면 캡처 못 함 |

확인 못 함 사유: 시뮬레이터 패널(탭 · 끌기) 접근이 이 세션에 허락되지 않아, 실행 인자로 열 수 있는 화면만 찍었어요. 누르고 있는 동안의 화면(눌림)은 실행 인자로 못 만들어요. → 휴대폰 확인 또는 다음 QA에서 패널 허락 뒤 다시 보기.

## 공통 — 위 바 · 영수증 · 줄 (숫자)

| 항목 | Figma | 앱 | 결과 |
|---|---|---|---|
| 위 바 날짜 칸 | x 24, 165×40 (글자 길이에 맞춤), 테 1 `semantic/border/strong`(primitive/black), `Date.` IBM Plex Mono Medium 10/16 `text/primary`, 값 mr_round 20/32 | x 24 ~ 187 (값 글자 "26.12 / 3주차"라 1~2pt 좁음), 테 검정 1 | 일치 |
| `정리・n` 켜짐 | `Button/Text` Inverse Default, 바탕 `semantic/bg/inverse` = primitive/gray/900 #2e2e2e, 높이 40, 안쪽 8·16, 아이콘 `Icon/tab/cart_on` 24 + 사이 4 + 글자 16/20 `text/inverse` #fff, 오른쪽 끝 x 330 | #2e2e2e, 글자 #fff, 왼끝 x 230 (Figma 229) · 오른끝 같음 | 일치 |
| `정리` 꺼짐 | Disabled 바탕 `semantic/bg/disabled` = primitive/gray/200 #eaeaea, 글자 `text/on-disabled` | #eaeaea, 글자 #989898 (Figma 픽셀도 #989898) | 일치 |
| `+` | `Button/Icon` Accent 40, `semantic/bg/accent` = primitive/rose/300 #ffb2e3, x 338 | #ffb2e3, 오른끝 377.7 | 일치 |
| 영수증 점선 | 점 2 · 사이 4, 두께 1, 둥근 끝, `semantic/border/strong`(빈 화면은 `primitive/black` 직접 — 같은 값) | 3배 픽셀로 칠 10px · 빔 8px = 칠 3.3 · 빔 2.7pt (점 2 + 둥근 끝 0.5×2) → 6pt 주기 | 일치 |
| 구역 사이 | 16 (재료 있는 시안), 빈 화면 시안만 12 | 16 (결정 12-14) | 재료 있는 화면 일치 · 빈 화면 D1 |
| 점선 자리 (y, 재료 7줄) | 130 · 182 · 242 · 566 · 724 | 130.3 · 183.3 · 244.3 · 569.3 · 728.3 | 낮음 D3 (+1 · +2 · +3 · +4) |
| 수량 줄 | IBM Plex Mono 12/20 `text/primary`, `** QTY : NEED 7 ITEM, BUY 4 ITEM.` | 같음 | 일치 |
| 목록 머리 | `[  ]` 29 · 사이 32 · `ITEM` + 사이 4 + `Sort Button` 28(아이콘 20) · `CATEGORY` 오른쪽 맞춤 x 382, 모두 Mono 12/20 | 같은 x (`[` 22.7, `ITEM` 81, `CATEGORY` 끝 381) | 일치 · 아이콘 색 개발 확인 1 |
| 재료 줄 | 높이 28 + 사이 16 = 44, 체크 29 · 사이 32 · 이름 x 81 · 이름 칸 229(81~310) · 사이 8 · 분류 칸 64, 이름 · 분류 mr_round Medium 18/28 `text/primary` | 44 간격 · 이름 x 81 · 분류 오른끝 380 · 이름 칸 223(81~304) · 분류 칸 70 | 일치 + 낮음 D4 |
| 그은 줄 | `[●]`(점 x +9), `Pencil Strike` 두께 3 `primitive/black`, 글자 폭 | 같음 (`HandDrawnStroke`) | 일치 |
| 넣은 줄 | 이름 뒤 **8** `넣음` mr_round 12/16 `semantic/text/tertiary` = primitive/gray/500 #989898 | 이름 뒤 **4**, 색 같음 | 낮음 D5 |
| 연필 · 수정테이프 | 테이프 x 278 y 618 100×64, 연필 x 298 y 682 80×100 | 같은 자리 (나란히 놓고 겹침 확인) | 일치 |

## 차이 (심각도 · 추천)

### D1 · 빈 화면 세로 자리 (중간) — 개발이 짚은 2번
- Figma 빈 화면 4장(툴팁 ① · ② · 키보드 · 쓰는 중)은 `Shopping Sheet` 사이 **12**, 안내 줄 높이 **28**. 점선 y 130 · 174 · 226 · 278 · 428.
- 앱은 사이 **16** + 안내 줄 **32**(20/32) + 점선 1pt씩: 점선 y 130.3 · 183.3 · 244.3 · 309.3 · 468.3.
- 그래서 목록 머리 가운데 200 → 213 (**+13**), 안내 줄 가운데 252 → 276 (**+24**), 툴팁 ① y 274 → 약 300 (**+26**). 개발이 적은 "약 10pt"보다 커요(머리는 13, 안내 줄은 24).
- **추천: 코드는 16 그대로, Figma 빈 화면 4장을 16으로 고치기 (사용자 OK 뒤 디자인 세션).** 결정 2026-12-14 "16.44"가 구역 사이를 16으로 정했고, 빈 화면만 12면 첫 재료를 적는 순간 영수증이 4pt씩 튀어요. 줄 높이 차이(32 vs 28)는 D2를 따라가요.

### D2 · 안내 글 크기 (중간)
- Figma: `List Row/Shopping` Placeholder · Focus 모두 **mr_round 18/28** `semantic/text/placeholder`(primitive/gray/400 #b4b4b4) — 빈 화면 · 키보드 · 다음 줄 "재료를 계속 입력해보세요." 4장 다 같아요. (명세 3-5의 "Medium 20"은 Figma보다 늦은 값.)
- 앱: 키보드가 있어도 없어도 **20/32** (글자 폭 Figma 151 → 앱 약 167pt, 1.11배 = 20/18).
- 키보드 올라온 화면은 식단표 결정(12-14 "키보드가 올라오면 Body Large 18/28")과도 Figma와도 다르니 **코드를 18/28로** 고쳐요.
- 키보드 없는 빈 화면은 Figma 18 vs 식단표 규칙 20/32가 갈려요. **추천: 식단표와 같은 규칙(키보드 없음 20/32 · 키보드 18/28)으로 맞추고 Figma 빈 화면 2장을 20/32로 고침 — 사용자에게 한 번 확인.** 두 탭의 빈 장 첫 줄이 같은 모양이 되는 쪽이 나아요.

### D3 · 점선이 1pt씩 자리를 차지 (낮음)
- Figma 점선은 높이 0 선이라 사이 16만 더해져요. 앱 `ReceiptDivider`는 높이 1 칸이라 점선 하나마다 1pt 아래로 밀려, 영수증 맨 아래 점선이 724 → 728 (+4).
- **추천: 코드** — 점선 칸 높이를 0으로(선은 overlay로 그리기) 또는 위아래 −0.5. 화면 느낌 차이는 작아서 급하지 않아요.

### D4 · 이름 칸 · 분류 칸 폭 (낮음)
- Figma `List Row/Shopping`: `Item Group` 229 (x 81~310) · 사이 8 · `Category` **64**. 앱 `ReceiptColumns.categoryWidth` **70** → 이름 칸 223 (x 81~304).
- 눈에 보이는 곳: 줄 밀기 `삭제` 알약 x 249~310 → 앱 243~304 (**6pt 왼쪽**). 긴 이름은 Figma보다 6pt 먼저 … 처리돼요.
- **추천: 코드** — `categoryWidth` 64 (분류 글자는 오른쪽 맞춤이라 자리 그대로). 명세 3-4 칸 표(29 · 24 · 215 · 24 · 70)도 Figma 값(29 · 32 · 229 · 8 · 64)으로 고쳐 두기 (PM).

### D5 · `넣음` 사이 (낮음)
- Figma `Item Group` 간격 8: "토마토" 끝 118 → `넣음` 126. 앱 `ShoppingRowItem` 간격 `DSSpacing.s1`(4): `넣음` 시작 123 (Figma 픽셀 127).
- **추천: 코드** — 간격 `DSSpacing.s2`(8).

### D6 · 위로 뜬 추천 목록 모서리로 아래 글자가 보임 (낮음)
- 쓰는 줄이 키보드 가까워 목록이 위로 뜨면(목록 7줄 + 새 줄 "양"), 모서리 24 둥근 틈으로 가려진 줄 이름 첫 글자 윗부분이 `'`처럼 보여요 (`cmp_typing.png` 셋째, y 약 338 x 83). 칸 바탕이 `bg/default` 불투명이라 모서리만 비쳐요.
- Figma에는 위로 뜬 시안이 없어 기준이 없어요. **추천: 코드** — 목록이 덮는 줄의 이름을 숨기거나, 틀 바탕 유리 아래에 흰 바탕을 깔기. 또는 받아들이기(PM 판단).

### D7 · 재료 보기 시트 뒤 어둡기 (낮음, 이번 범위 밖)
- Figma `장보기/재료선택` 뒤 화면 #7f7f7f (검정 50%), 앱 #cccccc (시스템 시트 기본 약 20%). 내 주방 `AddIngredientView`를 그대로 다시 쓴 것이라 내 주방에서도 같아요.
- **추천: 기록만** — 시트 공통 문제로 따로 정하기 (PM). 장보기 1차 막을 일은 아님.

## 개발이 짚은 차이 7개 — 의견

1. **정렬 아이콘 색 (Figma 검정 vs 앱 회색)** — Figma에서 이 색은 화면 한 장의 덮어쓰기가 아니라 **`List Header` 컴포넌트 자체**(`1696:33818`) 안 `Sort Button`(`Button/Icon` Style=Plain)의 아이콘을 `semantic/icon/primary`(primitive/black)로 바꿔 둔 것이에요. Plain 기본은 `semantic/icon/secondary`(primitive/gray/600 #7d7d7d) 그대로고요. 영수증 글자가 전부 검정이라 회색 아이콘만 떠 보여요. **추천: 코드** — DS Plain 규칙은 그대로 두고 `ListHeader`(또는 `IconButton`에 아이콘 색 덮어쓰기 옵션)에서 `Icon.primary`로. (낮음~중간)
2. **빈 화면 안내 줄이 Figma보다 아래** — 위 D1 · D2. 실제 차이는 머리 +13 · 안내 줄 +24 · 툴팁 +26. **추천: 코드 16 유지 + Figma 빈 화면을 16으로(사용자 OK), 글자 크기는 D2.**
3. **추천 예시가 Figma와 다름** — Figma 예시(양배추 · 양상추 · 양파 · 양파 · 적양파)는 보여 주기용이에요. 앱은 진짜 카탈로그 + 결정된 순서 규칙이라 다르게 나오는 게 맞아요. 칸 모양은 같아요: 높이 44, 그림 16 x 97, 이름 x 약 122 (Figma 121), `이름・분류` 18/28. **추천: 그대로(코드 · 디자인 안 고침).** 명세 7장 완료 조건의 "양 → 양배추…" 문구만 카탈로그 기준으로 고치기 (PM).
4. **아스키 그림 IBM Plex Mono (Figma B612 Mono 5pt)** — 앱에 B612 Mono가 없어 생긴 임시 값(decisions 12-14 임시 목록). 크기는 같은 177×126 칸 안이고 모양도 읽혀요. 명세 3-2가 원래 "그림 파일(에셋)로 내보내 써요"라 **추천: 디자인** — `장보기/ASCII Art Set`(`1688:32564`) 5장을 PDF 에셋으로 내보내 코드 그리기를 바꾸기 (디자인 작업, 사용자 OK 필요 없음 — Figma는 안 고치고 내보내기만). 그 전까지 지금 값으로 OK. (낮음)
5. **두부 그림 없음 (글자 상자)** — 장보기 문제가 아니라 카탈로그 공통이에요: `Data/ingredients.json`에서 `tofu`(두부) · `sparkling_water`(탄산수) · `kimchi` · `konjac` · `rice_cake`가 `asset: null`이고 테스트(`IngredientArtTests`)가 이 5개를 "아직 없음"으로 알고 있어요. Figma 재료 보기 시안에서도 탄산수 칸은 그림이 비어 있어요. 16pt 추천 칸에서는 대체 상자 글자가 안 읽혀요. **추천: 디자인** — 5개 그림을 그려 에셋으로 내보내기(PM에 일 올리기). 그 전에는 **코드**로 추천 목록에서 그림 없는 재료는 그림 칸을 비우는 것도 괜찮아요. (중간 — 사용자 눈에 깨져 보여요)
6. **DS `DateField`에 `tone: .strong`** — Figma에서 날짜 칸은 따로 컴포넌트가 아니라 `Top Bar` 변형마다 들어 있는 프레임이고, `Screen=Shopping`(`814:1306`)은 테 `semantic/border/strong` · `Date.` `semantic/text/primary`, 식단표는 info 색이에요. 한 컴포넌트에 색 묶음(Tone) 하나를 더한 건 재사용 규칙에 맞는 방법이에요. **추천: 그대로 OK.** 나중에 Figma에도 `Date Field` 컴포넌트 + `Tone` 속성을 만들면 짝이 맞아요(사용자 OK 뒤).
7. **`Dropdown` 바탕 `bg/subtle` 20%** — Figma 컴포넌트 `Dropdown`(`1704:33017`) 지금 값이 `semantic/bg/subtle`(primitive/gray/100 #f5f5f5) **20%** + 유리(Glass 4)라 앱이 맞아요. 명세 3-5의 "50%"가 늦은 값. 칸(`Dropdown Item`) 바탕이 `semantic/bg/default` 불투명이라 실제로 보이는 건 모서리뿐이에요(D6). **추천: 코드 그대로, 명세 50% → 20% (PM).**

## 눌림 상태

| 상태 | Figma | 앱 코드 | 화면 |
|---|---|---|---|
| `Dropdown Item` Pressed (`1704:33004`) | 바탕 `semantic/bg/subtle-pressed` = primitive/gray/200 #eaeaea (Default `semantic/bg/default` #fff) | `DSColor.Background.subtlePressed` / `default` | 캡처 못 함 |
| `정리・n` Pressed (`Button/Text` Inverse `1707:33477`) | 바탕 `semantic/bg/inverse-pressed` = primitive/black #000 (Default gray/900 #2e2e2e) | `DSColor.Background.inversePressed` = black | 캡처 못 함 |

둘 다 토큰까지 같아요. 손가락을 대고 있는 순간은 실행 인자로 못 만들어서 휴대폰에서 눈으로 봐 주세요.

## 그 밖에 확인한 것

- **커서**: Figma 1×20 `primitive/black`, 앱 2×24 (x 81, iOS 기본). 결정 12-14 "커서 iOS 기본 2×24"(식단표 결정, 같은 입력 칸 `MealLineField`)대로라 **일치로 봐요** — Figma 장보기 커서도 식단표처럼 고칠 목록에 넣기 (디자인 세션).
- **툴팁 ①** x 73 (= 29 + 32 − 8 + 20) 일치, 바탕 `semantic/bg/inverse` #2e2e2e, 글자 `text/inverse-subtle` 18/28. 세로는 D1만큼 아래.
- **툴팁 ②** 코드 자리: 위 바 아래 8 + 40 + 4 → y 114, 오른쪽 12 → 오른끝 390 = Figma (x 201 · y 114 · 189×96). 화면은 못 봤어요.
- **토스트 문구 · 아이콘 (코드)**: 샀어요 "재료를 샀어요." / "재료 n개를 샀어요." 연필 · 삭제 "재료를 삭제했어요." 휴지통 · 담기 "n개를 추가했어요." · 정리 "재료 n개를 내 주방에 넣었어요." check_circle — 명세 3-7 · 결정과 같아요. Figma 토스트 틀(`Toast` 바탕 inverse · 테 `border/strong` 1 · 모서리 16 · 안쪽 12 · 그림자 y 8 번짐 14 검정 8% · `실행취소` Tinted Small)은 식단표에서 쓰는 같은 DS `Toast`라 이번엔 따로 재지 않았어요.
- **줄 밀기 `샀음`**: 알약 x 81~137 (Figma 81~137), 이름 x 148 (Figma 148), 바탕 `semantic/bg/filled` = primitive/lime/500 #cbf302. 일치.
- **키보드가 올라오면** 연필 · 수정테이프 숨김, 탭 바는 키보드 뒤 — 명세대로.
- 시안 Figma 값 중 명세가 늦은 곳(PM 정리용): 칸 폭(D4), 안내 글 18(D2), 드롭다운 20%(7번), 빈 화면 12(D1).

## 넘길 일 (PM)

| 누가 | 무엇 | 심각도 |
|---|---|---|
| 코드 | D2 키보드 올라온 안내 글 18/28 | 중간 |
| 코드 | 개발 확인 1 — 정렬 아이콘 `icon/primary` | 낮음~중간 |
| 디자인 (+PM) | 개발 확인 5 — 그림 없는 재료 5개 그리기 · 그 전 추천 목록 대체 처리 | 중간 |
| 사용자 확인 → 디자인 | D1 빈 화면 4장 사이 16 · D2 키보드 없는 안내 글 20 vs 18 | 중간 |
| 코드 | D3 점선 높이 0 · D4 분류 칸 64 · D5 `넣음` 사이 8 · D6 위로 뜬 목록 모서리 | 낮음 |
| 디자인 | 개발 확인 4 — 아스키 그림 5장 PDF 내보내기 | 낮음 |
| PM | 명세 3-4 칸 폭 · 3-5 안내 글 · 드롭다운 20% · 7장 추천 예시 문구 고치기 | 낮음 |
| 다음 QA | 툴팁 ② · 토스트 4종 · 수정테이프 띠 · 눌림 2종 화면 확인 (시뮬레이터 패널 허락 필요) | — |
