# 식단표 요리 카탈로그 (한식 집밥 30개) — 2026-12-11 사용자 확정 "이대로 확정"

재료는 Data/ingredients.json의 key. `*` 표시 = 앱 재료 목록에 없는 것. 양념류(소금·후추·설탕 등)는 주재료에서 뺐어요. 이름은 모두 20자 이하.

| # | 이름 | 분류 | 주재료 | 임시 key |
|---|------|------|--------|----------|
| 1 | 김치찌개 | 국/찌개 | kimchi, pork, tofu, green_onion | kimchi_jjigae |
| 2 | 된장찌개 | 국/찌개 | doenjang, tofu, zucchini, onion, green_onion | doenjang_jjigae |
| 3 | 순두부찌개 | 국/찌개 | tofu(순두부), egg, green_onion, clam, 고춧가루* | sundubu_jjigae |
| 4 | 미역국 | 국/찌개 | 미역*, beef, soup_soy_sauce, peeled_garlic | miyeok_guk |
| 5 | 계란국 | 국/찌개 | egg, green_onion, soup_soy_sauce, dried_anchovy | gyeran_guk |
| 6 | 콩나물국 | 국/찌개 | 콩나물*, green_onion, peeled_garlic, soup_soy_sauce | kongnamul_guk |
| 7 | 떡국 | 국/찌개 | sliced_rice_cake, beef, egg, green_onion, laver | tteok_guk |
| 8 | 제육볶음 | 볶음 | pork, onion, green_onion, gochujang, 고춧가루* | jeyuk_bokkeum |
| 9 | 어묵볶음 | 볶음 | fish_cake, onion, carrot, green_onion | eomuk_bokkeum |
| 10 | 감자볶음 | 볶음 | potato, onion, carrot, green_onion | gamja_bokkeum |
| 11 | 애호박볶음 | 볶음 | zucchini, onion, peeled_garlic, dried_shrimp | aehobak_bokkeum |
| 12 | 멸치볶음 | 볶음 | dried_anchovy, peeled_garlic, green_chili, sesame_oil | myeolchi_bokkeum |
| 13 | 채소볶음 | 볶음 | zucchini, carrot, onion, green_onion (Figma 카드 예시) | chaeso_bokkeum |
| 14 | 고등어조림 | 조림 | mackerel, radish, green_onion, gochujang, 고춧가루* | godeungeo_jorim |
| 15 | 두부조림 | 조림 | tofu, green_onion, dark_soy_sauce, 고춧가루* | dubu_jorim |
| 16 | 계란장조림 | 조림 | egg, beef, dark_soy_sauce, green_chili, peeled_garlic | gyeran_jangjorim |
| 17 | 불고기 | 구이 | beef, onion, green_onion, carrot, dark_soy_sauce | bulgogi |
| 18 | 삼겹살구이 | 구이 | pork, lettuce, perilla_leaf, ssamjang, peeled_garlic | samgyeopsal_gui |
| 19 | 고등어구이 | 구이 | mackerel, salt, cooking_oil | godeungeo_gui |
| 20 | 시금치나물 | 나물/반찬 | spinach, peeled_garlic, sesame_oil, soup_soy_sauce | sigeumchi_namul |
| 21 | 콩나물무침 | 나물/반찬 | 콩나물*, green_onion, peeled_garlic, sesame_oil, 고춧가루* | kongnamul_muchim |
| 22 | 오이무침 | 나물/반찬 | cucumber, onion, peeled_garlic, 고춧가루*, 식초(apple_vinegar) | oi_muchim |
| 23 | 계란말이 | 나물/반찬 | egg, carrot, green_onion, salt | gyeranmari |
| 24 | 김치전 | 전/부침 | kimchi, pancake_mix, green_onion, cooking_oil | kimchi_jeon |
| 25 | 부추전 | 전/부침 | chives, pancake_mix, egg, onion | buchu_jeon |
| 26 | 두부부침 | 전/부침 | tofu, egg, cooking_oil, dark_soy_sauce | dubu_buchim |
| 27 | 김치볶음밥 | 밥/면 | kimchi, rice(또는 frozen_rice), egg, green_onion | kimchi_bokkeumbap |
| 28 | 비빔밥 | 밥/면 | rice, spinach, carrot, egg, gochujang | bibimbap |
| 29 | 카레라이스 | 밥/면 | curry_powder, potato, onion, carrot, rice | curry_rice |
| 30 | 잔치국수 | 밥/면 | 소면*, zucchini, egg, dried_anchovy, green_onion | janchi_guksu |

## 분류별 개수
국/찌개 7 · 볶음 6 · 조림 3 · 구이 3 · 나물/반찬 4 · 전/부침 3 · 밥/면 4 = 30

## 앱 재료 목록에 없는 것 (* 표시)
- 고춧가루 (순두부찌개, 제육볶음, 고등어조림, 두부조림, 콩나물무침, 오이무침)
- 콩나물 (콩나물국, 콩나물무침)
- 미역 (미역국)
- 소면 (잔치국수)
- 그 밖에 없는 것: 생강, 쪽파, 설탕, 깨, 숙주. 설탕·깨는 양념이라 주재료에서 뺐어요.
- 이름이 겹치거나 헷갈리는 것: 순두부는 tofu로 대신 (따로 key 없음), 양파는 onion과 onion_bag 두 key가 있음 (실온 양파는 onion_bag).
