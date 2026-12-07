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
| seasoning (조미료) | Icon/illust/jar | 962:4220 | icon_space_seasoning | flask.fill |

## 그리는 규칙

- 크기 20×20 (`DSSize.s5`) — Figma `Underline Tab Item` 1031:1366, `Category Nav Item` 1031:1476.
- `Underline Tab Item`: 선택된 탭에만 아이콘.
- `Category Nav Item`: 선택·미선택 모두 아이콘, 원래 색 그대로 (검은 선택 바탕 위에서도 틴트 없음).
- 코드: `ItemIcon.image(Image(asset))` → `.renderingMode(.original)`, `foregroundStyle` 틴트 없음.
  SF Symbol은 `ItemIcon.system(name)` (미리보기·임시용).
