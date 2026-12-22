# QA · `Tag` Neutral 바탕 = `primitive/black-8` (2026-12-21)

브랜치 `fix-tag-neutral-bg` · 커밋 1768e84 · iPhone 17 임시 시뮬레이터(iOS 27.2), Debug 빌드.

| # | 항목 | 결과 | 근거 |
|---|---|---|---|
| 1 | `DSColor.swift`가 `tokens.json`과 맞음, 손으로 고친 곳 없음, `Tag.swift`에 하드코딩 색 없음 | 통과 | 임시 폴더에서 `gen_tokens.py`를 다시 돌린 결과가 토큰 파일 7개 모두 바이트 단위로 같음. `DSColor` diff는 `black8` 한 줄뿐. `Tag.swift`는 `DSColor.Primitive.black8`만 씀. `black8`은 `Tag`에서만 씀 |
| 2 | 세 곳 모두 새 바탕, 읽기 쉬움, 레이아웃 그대로 | 통과 | 흰 바탕 위 태그 픽셀 = `#EBEBEB` (#000 8% on #FFF = 234.6 → EB, 예전 `bg/subtle`은 `#F5F5F5`). 세 곳 모두 높이 24pt. 글자 `text/secondary`, 아이콘 그대로 |
| 3 | 다른 곳은 바뀌지 않음 | 통과 | 바뀐 코드는 `Tag` 바탕 한 줄 + 토큰 한 줄. `Background.subtle`을 쓰는 다른 곳은 그대로 |

화면 (식단표 요일 태그 `월요일` · 장보기 `넣음` 태그 · 칸 고르기 `현재칸` 태그):
- 식단표: `-openTab mealPlan -mealSeed list`
- 장보기: `-openTab shopping -shoppingSeed stored`
- 칸 고르기: `-openTab shopping -shoppingSeed pickerDone -openShoppingPicker 1`

버그 없음. 참고: 바탕이 반투명이라 흰 바탕이 아닌 곳에 놓이면 색이 달라져요 (지금 세 곳은 모두 흰 바탕).
