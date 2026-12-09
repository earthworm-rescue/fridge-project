# 재료 그림 형식 비교 — PDF · SVG · PNG (앱 크기)

작성 2026-12-09 · 개발 담당 · 사용자 결정 기한 2026-12-13 (`docs/decisions.md` "앱 크기 비교는 12/13까지")

질문: "왜 PDF예요? SVG는 안 돼요?" — 재료 그림 227장을 세 가지로 만들어 **배포용(Release) 크기**와 **그림 모양**을 비교했어요.

| | 무엇 | 에셋 설정 |
|---|---|---|
| **A** | 지금 그대로. PDF 벡터 | `preserves-vector-representation: true` (227장 모두) |
| **B** | 같은 그림을 SVG로 | SVG 한 장, `preserves-vector-representation: true` |
| **C** | 같은 PDF, 벡터 보존 끔 | `preserves-vector-representation: false` → 빌드할 때 1x · 2x · 3x PNG로 바뀜 |
| (C′) | 참고: PNG를 카드 크기(52pt)로 미리 만든 것 | 2x · 3x PNG |

## 1. 결과 — 크기

단위 MB = 1,000,000 바이트. Release, `generic/platform=iOS`, `CODE_SIGNING_ALLOWED=NO`, Xcode 27.2. 재료 그림 말고는 모두 같아요.

| | A PDF (지금) | B SVG | C PNG만 |
|---|---:|---:|---:|
| 빌드된 `.app` (모든 기기용) | 47.6 | 41.9 | 47.6 |
| └ `Assets.car` (모든 기기용) | 37.6 | 31.9 | 37.6 |
| **iPhone 17용으로 줄인 `Assets.car`** | 34.5 | 28.8 | **15.4** |
| **iPhone 17에 설치되는 앱 크기** | 44.5 | 38.8 | **25.4** |
| iPhone 17 다운로드 크기 (설치본을 zip으로 압축, 어림) | 36.5 | 31.4 | **18.1** |
| 재료 그림만 (iPhone 17용) | 20.8 | 15.1 | **1.7** (C′ 2.0) |

읽는 법:
- **C는 빌드 결과물(.app)은 A와 같지만, 실제 iPhone에 내려가는 크기는 절반 가까이 줄어요 (설치 44.5 → 25.4MB, −19MB).** 벡터 보존을 꺼도 Xcode가 원본 PDF를 "크기 없는 예비본"으로 `Assets.car`에 넣어 두는데, App Store가 기기별로 줄일 때(App Thinning) 이 예비본과 1x · 2x 그림을 빼요. 그래서 Xcode에서 보는 .app 크기만 보면 C의 효과가 안 보여요.
- A는 기기별로 줄여도 PDF 원본(18.6MB)이 그대로 남아요. 벡터 보존을 켜면 "어떤 크기로도 다시 그릴 수 있게" 원본을 늘 들고 다니기 때문이에요.
- B는 SVG가 압축(lzfse)되어 들어가서 PDF보다 약 6MB 작아요. 그래도 원본을 들고 다니는 건 같아서 C보다 13MB 커요. Figma가 직접 내보낸 SVG는 제 변환본보다 약 15% 작아서(마카로니 압축 후 1.66MB vs 1.95MB), 그걸 써도 재료 그림만 약 13MB예요.
- 나머지 앱(코드 3.9MB, Lottie, 글꼴, 부엌 PDF 약 9.6MB, 양념 벽지 등)은 세 경우 모두 같아요. 부엌 PDF도 같은 방법으로 줄일 수 있는데 이번 비교에는 넣지 않았어요.

## 2. 결과 — 그림 모양

큰 그림 3장(마카로니 · 펜네 · 양파망) + 보통 그림 2장(우유 · 사과)을 앱 크기 그대로 3배(@3x)로 그려 A와 픽셀을 비교했어요.

- 카드 크기 (긴 변 52pt): `docs/qa/screenshots/2026-12-09-asset-size-card52.png`
- 선반 크기 (24pt 칸 그대로): `docs/qa/screenshots/2026-12-09-asset-size-shelf.png`
- 카드 크기 4배 확대: `docs/qa/screenshots/2026-12-09-asset-size-zoom.png`

| | 선반 크기 | 카드 크기 (52pt) |
|---|---|---|
| **B SVG** | 같아요. 마카로니 · 펜네 테두리에 아주 작은 차이(평균 1~2/255) — A가 PDF 높이 48.09pt를 48pt로 맞추는 방식 차이. 그라데이션 그림(양파망 등 9장)은 색이 최대 20/255(약 8%) 달라요 — 눈으로는 거의 같음 | A와 같아요 (최대 4/255) · 그라데이션 9장은 위와 같은 작은 색 차이 |
| **C PNG만** | **A와 픽셀까지 똑같아요** (A도 이 크기에선 미리 그려 둔 PNG를 보여 줘요) | **조금 흐려요.** 선반 크기 PNG를 키워서 보여 주기 때문. 사과(36→52pt, 1.44배)는 가장자리가 부드러워지고, 마카로니 글자도 살짝 뭉개져요 |
| (C′ 카드 크기 PNG) | 카드 크기 PNG를 줄여서 보여 줘요. 아주 살짝 부드러움 (줄이는 거라 키울 때보다 덜 보여요) | A와 똑같아요 |

227장 전체도 A와 B를 3배로 그려 비교했어요: 모두 최대 차이 32/255 이하, 빠진 그림 없음 (아래 "SVG 주의점"의 고침 뒤).

## 3. 실행할 때 차이 (짧게)

- **A · B (벡터):** 그림이 원래 크기(선반)일 때는 미리 그려 둔 PNG를 써서 가벼워요. 원래 크기와 다를 때(카드 52pt)는 iPhone이 그 자리에서 벡터를 다시 그려요. 마카로니처럼 큰 그림은 이 Mac에서 한 번 그리는 데 PDF 약 0.27초, SVG 약 0.36초 걸렸어요 (기계가 매우 바쁜 상태라 참고만, PNG는 0에 가까움). 목록을 빨리 넘길 때 끊김이 생길 수 있어요. 그리는 동안 원본(마카로니 2.9MB)도 메모리에 올라와요.
- **C:** 늘 PNG만 써요. 그리는 비용이 거의 없고 메모리도 그림 크기만큼만 (52pt@3x ≈ 0.1MB).
- **SVG 주의점 (iOS 17, 애셋 카탈로그):** SVG는 iOS 13부터 애셋 카탈로그에서 쓸 수 있지만, iOS가 읽는 SVG는 일부 기능만 돼요. 이번에 확인한 것:
  - 마스크를 `style="mask-type:alpha"`로 쓰면 **그림이 통째로 안 보여요**. Figma가 내보내는 SVG가 이 방식이라, 마스크가 있는 그림 62장(디종 머스터드 등)이 빈칸이 돼요. 밝기 마스크로 바꾸고 마스크 범위(x · y · width · height)를 적어야 보여요.
  - 흐림 같은 필터는 안 돼요 (지금 재료 PDF엔 없음).
  - 그래서 B를 고르면 "Figma SVG → iOS용으로 고치는" 단계를 내보내기마다 거쳐야 해요.

## 4. 추천

**C (벡터 보존 끄기)를 추천해요.** 가장 많이 줄고(iPhone 설치 −19MB, 다운로드 약 −18MB), 선반에서는 지금과 픽셀까지 같아요.

- 카드(52pt)에서 살짝 흐린 게 신경 쓰이면 **C′**: 내보내기 스크립트가 PDF 대신 카드 크기(긴 변 52pt, 3칸 그림은 원래 크기) PNG 2x · 3x를 만들게 바꿔요. 크기는 C보다 0.3MB만 커지고 카드에서 A와 똑같아요.
- B(SVG)는 추천하지 않아요: 줄어드는 양이 C의 1/3 정도(−5.7MB)이고, iOS SVG 제약 때문에 변환 단계가 늘고, 큰 그림은 그리기도 더 느려요.
- 정하면: C는 `tools/export_ingredients.py`의 `preserves-vector-representation`을 `False`로 바꾸고 다시 내보내면 끝. C′는 스크립트에 PNG 만들기를 넣어야 해요(디자인 담당과 같이).

## 5. 어떻게 쟀나

1. **빌드:** 작업 트리의 `App/Assets.xcassets/Ingredients`만 A → B → C로 바꿔 끼우고 같은 DerivedData로 차례로 빌드했어요.
   `xcodebuild build -project Fridge.xcodeproj -scheme Fridge -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO`
   `.app` 크기는 `du -sk`, `Assets.car`는 파일 크기. 잰 뒤 재료 에셋은 A로 되돌렸어요 (B · C 파일은 커밋하지 않음).
2. **iPhone 17용 크기 (App Thinning):** App Store가 기기별로 줄일 때 쓰는 것과 같은 도구로 줄였어요.
   `xcrun assetutil -i phone -s 3 -p P3 -M 8 -g APPLE10 -o thin.car Assets.car` (iPhone, 3배 화면, P3 색, 메모리 8GB, A19 GPU)
   설치 크기 = `.app`에서 `Assets.car`만 줄인 것으로 바꾼 크기 (실행 파일은 이미 arm64만이라 그대로). 다운로드 크기는 그 `.app`을 `ditto -c -k`로 zip한 크기(App Store의 실제 숫자와는 조금 달라요). 어떤 그림이 남고 빠졌는지는 `xcrun assetutil --info`로 확인했어요.
   "재료 그림만" 줄은 재료 폴더만 담은 카탈로그를 `actool --compile … --platform iphoneos --minimum-deployment-target 17.0`로 따로 만들어 같은 방법으로 줄인 크기예요.
3. **SVG 만들기:** Figma MCP의 SVG 내보내기는 한 번에 한 그림씩이고 부모 프레임(검은 바탕 등)까지 같이 나와서 227장에 쓰기 어려웠어요. 그래서 Figma가 준 PDF를 그대로 SVG로 옮겼어요 (Python 표준 라이브러리로 만든 작은 변환기: 패스 · 색 · 그라데이션 · 불투명도 · 마스크를 1:1로 옮기고 숫자는 Figma SVG처럼 유효숫자 6자리). 마카로니는 Figma가 직접 내보낸 SVG와 크기를 비교했어요(위 1장). 변환기는 비교용이라 저장소에 넣지 않았어요.
4. **모양 비교:** A = PDF를 CoreGraphics로 그림(iOS가 PDF 벡터를 그리는 방법) · B = SVG를 CoreSVG로 그림(iOS가 SVG 에셋을 그리는 방법) · C = C의 `Assets.car`에서 꺼낸 3x PNG(카드 크기는 그걸 고품질로 키움). 선반 크기는 세 경우 모두 각 `Assets.car`에 미리 그려진 3x 그림을 꺼내 썼어요. 흰 바탕 위에 놓고 픽셀마다 RGB 차이를 쟀어요 (0 = 같음, 255 = 완전히 다름). 시뮬레이터는 쓰지 않았어요 (Mac에서 같은 그리기 엔진 사용).
