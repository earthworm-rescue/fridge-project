# QA — 공간 아이콘 그림 교체 (2026-12-07)

- 대상: 커밋 `15e7e90` "Use custom Figma illustrations for space tab and nav icons"
- 범위: 내 재료 보기 시트 탭(`SpaceTabBar`), 재료 추가 왼쪽 목록(`CategoryNavItem`)
- 기준: `docs/assets-icons.md` (fridge=broccoli, freezer=snowflake, pantry=bread, seasoning=jar, 20×20, 원래 색)
- 기기: iPhone Air 시뮬레이터 (`501752C9-…`, 420×912pt, @3x)
- 빌드: `-derivedDataPath /tmp/fridge-icons-qa-dd CODE_SIGNING_ALLOWED=NO`
- 실행 인자: `-inMemoryStore -seedSampleItems -openSpace <공간>` (+ `-openAddIngredient -browseSpace <공간>`)
- 비교용 "이전" 화면: 부모 커밋 `7023523`을 `git archive`로 임시 폴더에 풀어 따로 빌드 (`/tmp/fridge-icons-qa-dd-before`). 작업 폴더는 건드리지 않았어요.
- 디자인 QA(Figma 대비)는 디자인 담당 보고서 `docs/qa/2026-12-07-space-icons-design.md`에서 따로 해요.

## 결론

**통과.** 버그 없음. 참고 사항 2개 (아래 "관찰").

## 결과

| # | 확인 항목 | 결과 | 근거 |
|---|---|---|---|
| 1 | 시트 탭: 4개 공간 모두 맞는 그림 (냉장 브로콜리, 냉동 눈송이, 실온 식빵, 조미료 잼병) | 통과 | `…-qa-sheet-tabs-all.png` |
| 2 | 재료 추가 목록: 4개 항목 모두 맞는 그림 | 통과 | `…-qa-add-nav-all.png` |
| 3 | 크기 20×20pt | 통과 | 그림 자리 `DSSize.s5`(20) 고정. 화면에서 잰 그림 범위 브로콜리 56×45px, 잼병 54×45px(@3x = 약 18.7×15pt). PDF 24×24 아트보드 중 그림이 220/240을 차지하니 20pt 자리에서 18.3pt가 맞아요. 시트와 목록 크기가 같아요. |
| 4 | 컬러, 틴트 없음 | 통과 | `renderingMode(.original)`, 에셋 `template-rendering-intent: original`. 시트 탭의 `foregroundStyle(Icon.primary)`는 그림에 적용되지 않아요. 검은 선택 바탕 위에서도 원래 색. 색 표본: 브로콜리 `#24DC71`/`#004716`, 잼병 `#FF3B00`/`#FFC2E8`. 시트와 목록 값이 같아요. PDF 안 색 `#29DA5E`/`#023912`(sRGB)과 같은 계열이에요 (스크린샷 색 공간 변환 차이 정도). |
| 5 | 시트: 선택된 탭에만 아이콘 | 통과 | 4개 공간 각각 선택 탭만 그림, 나머지는 글자만 (`…-qa-sheet-tabs-all.png`) |
| 6 | 재료 추가: 선택·미선택 모두 아이콘 | 통과 | 4개 공간 각각 4개 항목 모두 그림 (`…-qa-add-nav-all.png`) |
| 7 | 탭 바꾸기 (시트) | 통과 | 냉장 → 냉동 탭 누름: 눈송이가 냉동 탭으로 옮겨감 (`…-qa-tap-sheet-freezer.png`). 냉동 → 실온: 식빵 (`…-qa-tap-sheet-pantry.png`) |
| 8 | 목록 바꾸기 (재료 추가) | 통과 | 냉장 → 조미료 누름: 선택 바탕이 조미료로, 오른쪽 목록이 장류·소스로 바뀜, 아이콘 4개 유지 (`…-qa-tap-add-seasoning.png`) |
| 9 | VoiceOver 라벨 변화 없음 (코드) | 통과 | `SpaceTabBar`: `.accessibilityLabel(item.title)`, `.isButton`/`.isSelected` 그대로. `CategoryNavItem`: `.accessibilityLabel(title)`, `.isSelected` 그대로. 새 그림은 `.accessibilityHidden(true)`라 라벨에 섞이지 않아요. 버튼 라벨이 직접 지정돼 있어 예전에도 SF Symbol 이름은 읽히지 않았어요. |
| 10 | 레이아웃 이동 없음 (이전 대비) | 통과 (관찰 1) | 이전/이후 스크린샷 픽셀 비교. 탭 바 높이 39pt 그대로, 밑줄·경계선 위치 같음, 시트 본문 같음. 재료 추가 목록 항목 위치·글자 위치 같음 (예전에도 20×20 자리). 다른 차이는 아이콘 영역과 위쪽 Dynamic Island 그림자(시트 띄우는 시점 차이)뿐. (`…-qa-sheet-before-after.png`, `…-qa-add-before-after.png`) |
| 11 | 테스트 | 통과 | `xcodebuild test` (iPhone Air, 같은 derived data): **49개 테스트, 11개 Suite 모두 통과**. 새 Suite "Space icons" 4개 인자(공간별 에셋 존재, 24×24, 템플릿 아님) 통과. |
| 12 | 예전 `iconSystemName` 참조 남음 | 없음 | `grep`: App·AppTests·Packages에 `iconSystemName` 없음 |

## 관찰 (버그 아님)

1. **선택 탭 글자가 조금 오른쪽으로 이동.** 아이콘 자리가 예전 SF Symbol(14pt, 고정 폭 없음)보다 넓은 20pt라, 가운데 정렬된 "아이콘 + 글자" 묶음이 넓어졌어요. 이전 대비 글자 왼쪽 끝: 냉장 탭 +1px(0.3pt), 조미료 탭 +5px(약 1.7pt). 선택 탭 안에서만 생기고 탭 폭·높이·밑줄은 그대로예요. Figma가 20×20이므로 의도대로예요.
2. **(범위 밖, 이전부터) 재료 그림 자리.** 시트 선반과 재료 추가 카드의 재료 그림이 회색 칸 + 첫 글자로 보여요. 부모 커밋 `7023523` 빌드에서도 똑같아 이번 커밋과 관계없어요.

## 확인 못 함

- iPhone SE / Pro Max 크기: 지정 시뮬레이터(iPhone Air)만 썼어요. 그림 자리는 고정 20pt라 기기 크기 영향은 작을 것으로 보지만 화면으로 확인하지 않았어요.
- 큰 글자 크기: 확인하지 않았어요. 아이콘은 예전처럼 고정 크기(Dynamic Type 따라 안 커짐)예요.
- VoiceOver 실제 읽기: 코드로만 확인했어요.

## 스크린샷

`docs/qa/screenshots/`
- `2026-12-07-space-icons-qa-sheet-tabs-all.png` — 시트 탭, 공간 4개 (위에서부터 냉장·냉동·실온·조미료 선택)
- `2026-12-07-space-icons-qa-add-nav-all.png` — 재료 추가 목록, 공간 4개 선택
- `2026-12-07-space-icons-qa-sheet-before-after.png` — 시트 탭 이전/이후 (냉장 이전·이후, 조미료 이전·이후)
- `2026-12-07-space-icons-qa-add-before-after.png` — 목록 이전/이후 (냉장 이전·이후, 조미료 이전·이후)
- `2026-12-07-space-icons-qa-tap-sheet-freezer.png`, `…-tap-sheet-pantry.png` — 탭 눌러 바꾸기
- `2026-12-07-space-icons-qa-tap-add-seasoning.png` — 목록 눌러 바꾸기
