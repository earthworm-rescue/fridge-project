# 디자인 QA — 투명 검정 primitive · shadow/bar · bg/dim-sheet 토큰 (2026-12-09)

- 브랜치: `tokens-black-alpha` (HEAD `03feac5`)
- Figma 파일: `0s8y4JNETDm7n1e9FcVXyF` (변수·효과 스타일을 읽기만 함, 수정 없음)
- 대상: `docs/tokens.json`, `Packages/DesignSystem/Sources/DesignSystem/Tokens/DSColor.swift`, `DSShadow.swift`
- 결과: **통과** (차이 0건)

## 1. 색 변수 (Figma `Colors` 컬렉션 ↔ tokens.json `Colors`)

| 항목 | Figma | tokens.json | 결과 |
|---|---|---|---|
| 컬렉션 / 모드 | `Colors` 1개 모드 (`Mode 1`) | — | 일치 (다른 모드 없음) |
| 색 변수 개수 | 165 | 165 | 일치 |
| 이름 · 값(hex, 알파 포함) · alias 대상 · 순서 | 165행 직렬화 | 165행 직렬화 | 일치 — 두 JSON 문자열 길이 6971자, 해시 같음 (순서까지 동일) |
| 빠진 변수 / 남는 변수 | — | — | 없음 |

새로 들어간 4개 (Figma 값 그대로):

| 변수 | 값 | alias |
|---|---|---|
| `primitive/black-12` | `#0000001f` (검정 12%) | — |
| `primitive/black-20` | `#00000033` (검정 20%) | — |
| `semantic/shadow/bar` | `#0000001f` | `primitive/black-12` |
| `semantic/bg/dim-sheet` | `#00000033` | `primitive/black-20` |

참고 (이번 범위 밖, 변경 없음): `semantic/shadow/ambient` `#00000014`, `semantic/bg/dim` `#00000080`은 Figma에서도 alias 없이 원시 값이에요. tokens.json도 같아요.

## 2. 효과 스타일

| 스타일 | Figma | tokens.json | 결과 |
|---|---|---|---|
| `Shadow/Float` | 드롭 그림자 x0 y0 번짐16 퍼짐0, `#00000014` → `semantic/shadow/ambient` | 같음 | 일치 |
| `Shadow/Toast` | x0 y8 번짐14 퍼짐0, `#00000014` → `semantic/shadow/ambient` | 같음 | 일치 |
| `Shadow/Bar` | x0 y8 번짐40 퍼짐0, `#0000001f` → **`semantic/shadow/bar`** | 같음 (`semantic/shadow/bar` 바인딩 포함) | 일치 |

## 3. 생성된 Swift 토큰

- `tools/gen_tokens.py`를 tokens.json 복사본으로 따로 돌린 결과가 커밋된 생성 파일 7개(`DSColor`, `DSShadow`, `DSSpacing`, `DSRadius`, `DSSize`, `DSBorderWidth`, `DSFont`)와 **글자 하나까지 같아요** → 생성 파일을 손으로 고친 흔적 없음.
- `DSColor.Primitive.black12` = `Color(hex: 0x000000, opacity: 0.12)`, `black20` = `opacity: 0.2` — 일치
- `DSColor.Background.dimSheet` = `Primitive.black20` — alias 유지, 일치
- `DSColor.Shadow.bar` = `Primitive.black12` — alias 유지, 일치
- `DSShadow.bar` = `DSShadowStyle(color: DSColor.Shadow.bar, radius: 20, x: 0, y: 8)` — Figma 번짐 40 → SwiftUI radius 20 (기존 규칙 번짐/2, Float·Toast와 같음), 일치. 보이는 색은 이전과 똑같이 검정 12%라 화면 변화 없음.

## 4. 확인 못 함 / 메모

- 시뮬레이터 비교는 하지 않았어요 (토큰만 바뀐 작업이라 필요 없음).
- `dimSheet`를 실제로 시트 dim에 쓰는 화면 연결은 이 커밋 범위 밖이에요. 나중에 시트 dim 작업 때 디자인 QA에서 다시 볼 것.

## 고칠 점

없음. 디자인도 코드도 고칠 필요 없어요.
