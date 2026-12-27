# 냉장고 프로젝트 (fridge-app)

iOS 전용 식단·재료 관리 앱. App Store 정식 출시가 목표예요.
기획 · 디자인 · 개발 · QA를 `.claude/agents/`의 에이전트가 나눠 맡고, 메인 세션이 PM으로 일을 나눠요.

## 원본 자료

- **Figma 파일:** `0s8y4JNETDm7n1e9FcVXyF`
  - Component 페이지 `44:2378`: UI 섹션 `814:1011` (Navigation, Buttons & Controls, Data Display, Lists, Sheet, Feedback, Stationery), Illustration 섹션 `1091:5267`
  - Screen 페이지 `0:1`: 화면 시안. 백업 페이지 `1057:1007`은 수정하지 않아요.
- **Figma 스펙 문서** (Screen 페이지 안):
  - 재료 분류표 `529:187` — 공간 › 칸 › 재료, 배정 규칙
  - 칸 화면 스펙 `513:189` — 공간 시트 화면 구조, 셀 규격, 상호작용
- 스펙과 Figma가 코드보다 우선이에요. 충돌하면 고치기 전에 PM(메인 세션)에게 알려요.

## 용어

- **공간**: 냉장 / 냉동 / 실온 / 양념 (`fridge` / `freezer` / `pantry` / `seasoning`)
- **칸**: 공간 안의 분류. 내부 키와 표시 이름을 따로 저장해요. 자동 배정·비교는 내부 키로.
- **재료**: 식재료. 그림은 재료마다 1개.
- **포스트잇 뷰 / 리스트 뷰**: 식단표의 두 화면. 요일별 종이로 보는 화면이 포스트잇 뷰, 요일 없이 한 장에 쭉 보는 화면이 리스트 뷰. (전에 쓰던 "플래너", "요일별 화면"은 포스트잇 뷰예요)

## 디자인 규칙 (Figma)

- 라이트 모드만.
- 레이어·컴포넌트 이름은 영어, Apple식으로 쉬운 말 (예: Group Header, Stationery).
- 간격은 4단위만. 예외는 2pt 토큰 `0_5` 하나예요 (사용자 결정, 2026-12-07). 토큰에 1_5, 2_5 같은 중간 값을 만들지 않아요.
- 컴포넌트 안 텍스트 내용 = 레이어 이름 (Toast, Tooltip 예외).
- 재료 일러스트: `Illust/Ingredient/<Fridge|Frozen|Pantry>/<Category>/<English Name>`
  - 24pt 칸 단위, 한 변 1 · 1.5 · 2 · 3칸 (24 · 36 · 48 · 72pt)
  - 설명란 `<한글 이름> · <가로>x<세로>` (예: `우유 · 1x2`)
  - 선반 크기 변수 `Shelf/Unit 1 · 1_5 · 2 · 3`
  - 카드(Selectable Card, Ingredient Item)의 그림 자리는 Slot. 그림 컴포넌트 크기를 바꾸면 카드 속 그림도 같이 변하니 원래 카드 크기로 다시 맞춰요.
- 큰 일괄 수정 뒤에는 Figma 캔버스가 바로 안 바뀔 수 있어요. 파일을 다시 열어 확인해 달라고 안내해요.

## 개발 규칙

- SwiftUI, iOS 전용. 최소 iOS 버전은 `docs/decisions.md`에서 정해요.
- 디자인 시스템은 로컬 Swift 패키지 `DesignSystem` (Tokens / Components / Catalog).
  - Figma 변수 → Swift 상수. 하드코딩한 색·간격을 쓰지 않아요.
  - 컴포넌트를 구현하면 바로 `#Preview`에 등록해요 (Storybook 대신).
  - Figma variant → `enum`, 눌림·비활성 → `ButtonStyle`, Slot → `@ViewBuilder`.
- 선반 배치는 커스텀 `Layout` (24pt 칸, 줄바꿈, 바닥 정렬).
- 재료 목록은 Figma에서 뽑은 JSON 시드 (`key`, `name`, `space`, `compartment`, `cell`, `asset`).
- 접근성: 터치 영역 44pt 이상, VoiceOver 라벨 필수.

## 자주 쓰는 명령

- Xcode 프로젝트 만들기: `~/.local/xcodegen/bin/xcodegen generate` (설정은 `project.yml`, `Fridge.xcodeproj`는 생성물이라 Git에 넣지 않아요. 파일을 추가·삭제한 뒤에는 다시 돌려요)
- 앱 빌드·테스트: `xcodebuild test -project Fridge.xcodeproj -scheme Fridge -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO`
- 토큰 다시 만들기: `python3 tools/gen_tokens.py` (원본 `docs/tokens.json` = Figma 변수 내보내기)
- 재료 시드 다시 만들기: `python3 tools/gen_ingredients.py` (원본 `tools/figma_illustrations.json` → `Data/ingredients.json`)
- DesignSystem 테스트: `cd Packages/DesignSystem && xcodebuild test -scheme DesignSystem -destination 'platform=iOS Simulator,name=iPhone 17'`
- 생성 파일(`Tokens/DS*.swift`, `Data/ingredients.json`)은 직접 고치지 말고 원본을 고친 뒤 스크립트를 다시 돌려요.

## 작업 흐름

1. **기획**이 기능의 요구사항과 완료 조건을 `docs/features/<기능>.md`에 써요.
2. **디자인**이 Figma에 반영하고 바뀐 노드 ID를 남겨요.
3. **개발**이 구현하고 빌드·테스트를 통과시켜요.
4. **QA**가 완료 조건과 Figma 대비 화면을 확인하고 `docs/qa/`에 결과를 남겨요. QA는 코드를 고치지 않아요.
   - 같은 단계에서 **디자인**도 디자인 QA를 해요 (`.claude/agents/designer.md` "디자인 QA"). 결과는 `docs/qa/<날짜>-<기능>-design.md`.

결정이 필요한 항목은 혼자 정하지 말고 `docs/decisions.md`의 "미정"에 올리고 PM에게 알려요.
