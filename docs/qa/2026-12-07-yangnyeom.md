# QA · 4번째 공간 이름 조미료 → 양념 (2026-12-07)

대상 커밋 `447acac`. 기기: iPhone 17 시뮬레이터만. 스크린샷: `docs/qa/screenshots/2026-12-07-yangnyeom-qa-*.png`

| 항목 | 결과 |
|---|---|
| 앱 테스트 (`-derivedDataPath /tmp/fridge-qa-dd`) | 통과 — 11개 묶음에서 58개 테스트 통과 |
| DesignSystem 테스트 (`/tmp/fridge-qa-ds-dd`) | 통과 — 6개 묶음에서 18개 테스트 통과 |
| `grep -rn 조미료` 남은 곳 | 통과 — 남은 곳은 `KitchenSeeder.swift` 3줄(9 · 10 · 96), `KitchenInventoryTests.swift` 5줄, `docs/decisions.md:27` 새 항목뿐 |
| `Data/ingredients.json` 바뀐 내용 | 통과 — `git show 447acac --stat` 기준 1줄 추가 · 1줄 삭제, 바뀐 건 `seasoning` 공간의 `"name"`뿐. `git diff --check` 문제 없음. 지금 `tools/gen_ingredients.py`를 임시 폴더에서 다시 돌린 결과와 같음 (232개 재료) |
| 주방 화면 | 통과 — 그림에는 공간 이름 글자가 없음. VoiceOver 버튼 라벨은 `양념 선반`(`KitchenMainView.swift` `KitchenAccessibilityItem`). 이 라벨은 `90d1b7a`에서도 이미 `양념 선반`이었음 (`qa-kitchen`) |
| 공간 시트 탭 (`-inMemoryStore -seedSampleItems -openSpace seasoning`) | 통과 — 4번째 탭에 `양념` 표시, 잘림 없음, 아이콘은 그대로 빨간 병(`icon_space_seasoning`), 밑줄은 4번째 탭 아래 (`qa-sheet-seasoning`) |
| 재료 추가 (`-openAddIngredient`, `-browseSpace seasoning`) | 통과 — 왼쪽 목록 4번째 줄 `양념`, 선택 상태, 잘림 없음, 아이콘 맞음 (`qa-add-seasoning`, `qa-add-browse-seasoning`) |
| 공간 이름이 들어가는 토스트 · 제목 | 통과 (코드로 확인) — 시트 토스트는 `삭제했어요` · `장보기 목록에 추가했어요.`뿐이고 공간 이름이 없음. 시트 제목은 `내 재료 보기`로 고정. 공간 이름이 들어가는 글은 재료 추가의 칸 고르기 창 `…을(를) {공간 이름}에 넣을 칸을 골라 주세요.` 하나이고, 저장된 `displayName`을 써요(`AddIngredientView.spaceName`). 이 창은 화면에서 띄워 보지 못함 (자동 배정이 안 되는 재료가 있어야 떠요) |
| 이전 버전 저장소에서 이어받기: 이전 빌드 | 통과 — `90d1b7a` 빌드를 따로 작업 폴더와 따로 derived data로 설치, `-inMemoryStore` 없이 `-seedSampleItems`로 실행. 저장소 `default.store`에 `seasoning = 조미료`, 재료 19개(냉장), 칸 19개. 화면 탭 `조미료` (`qa-migration-1-old-build`) |
| 이전 버전 저장소에서 이어받기: 덮어 설치 | 통과 — 지우지 않고 현재 빌드를 덮어 설치하고 실행. 저장소 `seasoning = 양념`, 재료 19개 · 칸 19개 그대로. 탭 `양념` (`qa-migration-2-new-build-seasoning`), 냉장 화면 재료 7 + 3 + 3 + 2 + 4 = 19 (`qa-migration-3-new-build-fridge-items`) |
| 이전 버전 저장소에서 이어받기: 유저가 바꾼 이름 | 통과 — 앱에 이름 바꾸기 화면이 없어서 저장소를 sqlite로 직접 고쳐 흉내 냄. ① 덮어 설치 전에 `pantry`를 `찬장`으로 바꿈 → 덮어 설치 뒤에도 `찬장` 그대로, `조미료`만 `양념`이 됨. ② 그 뒤 `seasoning`을 `소스통`으로 바꾸고 다시 켬 → `소스통` 그대로 (`qa-migration-4-user-name-kept`) |
| 동기화 중복 정리 때 이름 바꾸기 (`removeDuplicates`) | 코드 · 테스트로만 확인 — `KitchenInventoryTests` 89줄 테스트 통과. 실제 iCloud 동기화는 확인 못 함 (서명 없는 빌드라 CloudKit 권한이 없음) |
| VoiceOver 라벨 (코드) | 통과 — 주방 `양념 선반`. 공간 탭 · 재료 추가 왼쪽 목록은 `SegmentTabItem` · `CategoryNavItem`의 `title`(= 저장된 `displayName`)을 그대로 읽어서 `양념`. 코드에 남은 `조미료` 라벨 없음 |
| 아이콘 · 에셋 이름 | 통과 — `icon_space_seasoning`, `kitchen_seasoning_shelf`, `-openSpace seasoning` 그대로, 화면 아이콘 이전과 같음 |

## 버그

없음.

## 참고

- 재료 그림이 회색 자리 그림(첫 글자)으로 보이는 건 이번 변경과 상관없는 기존 임시 상태예요 (`IngredientIllustration.swift` 주석).
- 확인 전에 시뮬레이터의 기존 앱(`com.earthworm.fridge`)을 지우고 시작했어요. 지금 시뮬레이터에는 현재 빌드와, 시험으로 `실온 = 찬장`, `양념 = 소스통`으로 바꾼 저장소가 남아 있어요. 다음 확인 전에 앱을 지우고 다시 설치하세요.
- 작업 폴더에 `App/Resources/Motion/Motion_basket.json` 수정(1줄)이 커밋되지 않은 채 있어요. QA를 시작할 때(`git status`)는 없었고 확인하는 동안 생겼어요. QA가 고친 게 아니라서, 다른 작업이 같은 폴더에서 돌고 있는지 PM이 확인해 주세요.
