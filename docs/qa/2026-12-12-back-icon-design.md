# 디자인 QA — 선택한 메뉴 보기 뒤로 가기 아이콘 (2026-12-12)

- 브랜치 `back-icon`, 커밋 `064939d`. 시뮬레이터 없이, 미리 찍은 스크린샷(앱 @3x, Figma @1x · 아이콘 @10x)을 픽셀로 쟀어요.
- 기준: 사용자 결정(decisions.md 최신) — 회색 Muted 바탕 + Figma `Icon/stroke/arrow_curl_left` (`1598:32187`).
- 화면: Figma "선택한 메뉴 보기" (`1598:27304`) 위 바.

**결과: 통과** (차이 0건, 사용자 수정 대기 1건)

| 항목 | Figma | 앱 | 판정 |
|---|---|---|---|
| 아이콘 모양 | `arrow_curl_left` 원본 (따로 그린 왼쪽 그림) | 같은 그림. 에셋 PDF가 Figma 내보내기 `export.pdf`와 바이트까지 같음, 뒤집기(`mirrored`) 안 씀 | 일치 |
| 아이콘 크기 | 24pt 칸, 그림 18×12pt (10x에서 180×120px, x 3–21 · y 6–18) | 24pt(`Size/6`), 그림 54×36px@3x = 18×12pt | 일치 |
| 아이콘 위치 | 칸 가운데 (중심 12,12) | 버튼 중심 (131.5,169.5)px = 그림 중심 (131.5,169.5)px | 일치 |
| 아이콘 색 | Muted `icon/secondary` = `gray/600` #7D7D7D | #7D7D7D (535px 모두) — `DSColor.Icon.secondary` | 일치 |
| 버튼 바탕 | Muted `bg/muted` = `gray/200` #EAEAEA | #EAEAEA | 일치 |
| 버튼 크기 | 40×40 | 120×120px@3x = 40×40 | 일치 |
| 왼쪽 여백 | 24 (x 24–63) | 72px@3x = 24 | 일치 |
| 줄 맞춤 | 뒤로 · 다음 둘 다 y 40–79, 카운터 위쪽 40 | 뒤로 · 다음 둘 다 y 110–229px, 카운터 위쪽 110px | 일치 |
| 오른쪽 '다음으로 가기' | 분홍 #FFB2E3, 오른쪽 여백 24 | #FFB2E3, 오른쪽 여백 72px@3x = 24 | 일치 |
| 에셋 설정 | 선 아이콘 = 템플릿 | `Contents.json`: `template-rendering-intent: template`, `preserves-vector-representation: true`, PDF 한 장(벡터). `DSIcon.isTemplate`에도 들어감 | 일치 |

## 사용자 수정 대기 (버그 아님)
- Figma 화면 `1598:27304`의 뒤로 버튼(인스턴스 `1640:40586`)은 아직 분홍(#FFB2E3) 바탕 + 흰 아이콘이에요. 사용자 결정대로 회색으로 맞추는 건 사용자가 직접 해요. 앱이 맞고, Figma만 기다려요.

## 추천
- 코드는 고칠 것 없음. Figma는 위 한 곳만 사용자가 회색 Muted로 바꾸면 끝이에요.
