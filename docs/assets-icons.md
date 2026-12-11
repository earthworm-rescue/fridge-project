# 아이콘 그림 (Icons)

Figma 파일 `0s8y4JNETDm7n1e9FcVXyF`의 아이콘 그림을 앱 `App/Assets.xcassets/Icons/`에 넣은 대응표예요.
모두 24×24 아트보드 PDF, 컬러(템플릿 아님), Preserve Vector Data 켬, `template-rendering-intent: original`.

## 공간 아이콘

`SpaceKey.iconAsset` (`icon_space_<공간 키>`) → 내 재료 보기 탭(`SpaceTabBar`) · 재료 추가 왼쪽 목록(`CategoryNavItem`).

| 공간 | Figma 컴포넌트 | 노드 | 에셋 | 예전 SF Symbol |
|---|---|---|---|---|
| fridge (냉장) | Icon/illust/broccoli | 962:4217 | icon_space_fridge | carrot.fill |
| freezer (냉동) | Icon/illust/snowflake | 962:4218 | icon_space_freezer | snowflake |
| pantry (실온) | Icon/illust/bread | 962:4219 | icon_space_pantry | basket.fill |
| seasoning (양념) | Icon/illust/jar | 962:4220 | icon_space_seasoning | flask.fill |

## 그리는 규칙

- 크기 20×20 (`DSSize.s5`) — Figma `Underline Tab Item` 1031:1366, `Category Nav Item` 1031:1476.
- `Underline Tab Item`: 선택된 탭에만 아이콘.
- `Category Nav Item`: 선택·미선택 모두 아이콘, 원래 색 그대로 (검은 선택 바탕 위에서도 틴트 없음).
- 코드: `ItemIcon.image(Image(asset))` → `.renderingMode(.original)`, `foregroundStyle` 틴트 없음.
  SF Symbol은 `ItemIcon.system(name)` (미리보기·임시용).

## 화면 아이콘 (2026-12-07)

공간 시트(`743:47125`) · 재료 추가(`757:68274`)에서 SF Symbol을 대신할 그림. 위와 같은 형식 (24×24 PDF, 원래 색, Preserve Vector Data, `template-rendering-intent: original`).
코드는 아직 SF Symbol을 써요. 바꾸는 건 개발 담당 (`IconButton` · `IconPairLabel` · `TextButtonStyle` 라벨 · `CompartmentBadge`).

| 에셋 | Figma 컴포넌트 | 노드 | 대신할 SF Symbol | 쓰는 곳 |
|---|---|---|---|---|
| icon_plus | Icon/stroke/plus | 962:4252 | plus | 공간 시트 머리 "재료 추가" |
| icon_close | Icon/stroke/close | 962:4248 | xmark | 공간 시트 머리 닫기, 정보 바 닫기 |
| icon_trash | Icon/illust/trash | 962:4225 | trash | 정보 바 삭제, 삭제 토스트(앱에 씀, 2026-12-11) |
| icon_move | Icon/illust/arrow | 962:4226 | arrow.left.arrow.right | 정보 바 "칸 옮기기" |
| icon_energy | Icon/illust/energy | 962:4223 | bolt.fill | 정보 바 "다 썼어요!" |
| icon_back | Icon/stroke/back | 1095:8809 | arrow.left | 재료 추가 뒤로 |
| icon_arrow_curl | Icon/stroke/arrow_curl | 962:4251 | arrow.turn.down.right | 재료 추가 "추가하기" |
| icon_caret_right | Icon/stroke/caret_right | 962:4254 | chevron.right | 칸 이름 배지(`CompartmentBadge`) |

- `stroke` 아이콘은 검은 선(#000000)이에요. 지금은 원래 색으로 넣었어요. 글자 색에 맞춰 칠해야 하면 그 에셋만 `template`으로 바꿔요 (개발 담당이 정하기).
- 장바구니(basket) 아이콘은 `Icon/illust` · `Icon/stroke`에 없어요. 두 화면의 `Basket` 레이어(`743:47452`, `757:68601`)는 주방 그림 속 장바구니(이미 `kitchen_basket`)예요. 장보기 탭 아이콘은 `tab_shopping_on/off`(`Icon/tab/cart_*`)를 써요.
- 다시 받는 방법: 노드마다 MCP `download_assets` (`defaultFormat: "pdf"`) → `<에셋>.imageset/<에셋>.pdf`. PDF는 고치지 않아요.
