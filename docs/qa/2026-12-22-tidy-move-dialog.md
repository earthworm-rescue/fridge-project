# QA · 장보기 정리 얼럿 — 카드 · 쪽 점 · 쪽 번호 (2026-12-22)

- 브랜치 `feat-tidy-move-dialog` (정리 얼럿 쪽 번호 · 쪽 점, DS `Dialog` 내용 자리, `TidyMoveCard`, Etc 그림).
- 기기: 임시 시뮬레이터 `qa-tidy` (iPhone 17, iOS 27.2). 끝나고 지웠어요.
- 명세: PM이 준 완료 조건 (제목 끝 "(n/N)" · 재료 하나면 없음, `Dialog` 내용 자리 간격 16 · 폭 채움, 카드, 점 규칙, Etc 32×16).

## 결과 요약

| # | 항목 | 결과 | 근거 |
|---|------|------|------|
| 1 | 앱 테스트 | 통과 | `Test run with 534 tests in 61 suites passed` |
| 2 | DS 테스트 | 통과 | `Test run with 131 tests in 23 suites passed` |
| 3 | 점 규칙 20장 앞으로 (1 · 3 · 4 · 5 · 18 · 19 · 20쪽) | 통과 (테스트 · 코드) | `dotsTwentyForward` + `TidyPageDots.dots` 코드를 명세 표와 하나씩 맞춰 봄 |
| 4 | 뒤로 가기 거울 규칙 (5/20 → 4/20 = "2 4 6 6* 6 4 2") | 통과 (테스트 · 코드) | `dotsBackward`, `windowStart`가 현재가 묶음 처음보다 앞일 때만 당김 |
| 5 | 5장 이하 모두 6, 1장은 점 · 번호 없음 | 통과 (테스트) | `dotsFewPages`, `titleWithPage` |
| 6 | DS `Dialog` 내용 자리 꺼짐이면 예전과 같음 (192) · 켬이면 간격 16 · 폭 272 | 통과 (테스트) | `DialogTests.noContentHeight`, `contentSlot` |
| 7 | Etc 그림 32×16 | 통과 (테스트) | `cardIllustration`, `etcAsset` |
| 8 | 시뮬레이터 화면 확인 (넘기기 · 뒤로 밀기 · 주 버튼 · 보조 버튼 · 실제로 칸 옮겨짐 · 1/5/20장 · 긴 칸 이름 · Etc · xLarge · 다 썼어요 얼럿) | **확인 못 함** | 시뮬레이터 패널 접근 허락을 받지 못했어요 (요청에 응답 없음). 허락 없이 다른 방법으로 조작 · 캡처하지 않았어요. 스크린샷 없음 |

## 버그

- 없음 (테스트 · 코드 범위에서). 화면 확인은 8번처럼 남아 있어요.

## 다음에 할 것

- 시뮬레이터 접근 허락을 받은 뒤 8번 항목만 다시 확인 (실행 인자 `-openTab shopping -shoppingSeed tidyMany -tidyCount 20 -openShoppingTidy -tidyPage 5`, `tidyLong`, `tidyEtc`, `-tidyCount 1` · `5`).
- 화면 비교는 디자인 QA(Figma 색 숫자 비교)와 같이 해요.
