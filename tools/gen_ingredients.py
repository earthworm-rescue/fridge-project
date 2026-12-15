#!/usr/bin/env python3
"""tools/figma_illustrations.json (Figma 일러스트 목록) → Data/ingredients.json (앱 재료 시드).

사용: python3 tools/gen_ingredients.py
공간·칸 구조는 Figma 스펙 '재료 분류표'(529:187)를 따라요.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "figma_illustrations.json"
OUT = ROOT / "Data" / "ingredients.json"

# 공간 → 칸 (내부 키, 표시 이름), 스펙 순서대로
SPACES = {
    "fridge": ("냉장", [("dairyEgg", "유제품, 계란"), ("drinks", "음료"), ("meatFish", "고기, 생선"),
                       ("vegetablesFruit", "채소, 과일"), ("others", "기타")]),
    "freezer": ("냉동", [("snacksIce", "간식, 얼음"), ("riceBread", "밥, 면, 빵"), ("readyMeals", "간편식"),
                        ("meatFish", "고기, 생선"), ("vegetablesFruit", "채소, 과일")]),
    "pantry": ("실온", [("grainsNoodles", "곡물, 면"), ("vegetablesFruit", "채소, 과일"), ("cannedInstant", "통조림, 즉석"),
                       ("driedSeafood", "건어물, 말린 것"), ("snacksTea", "간식, 차")]),
    "seasoning": ("양념", [("pastesSauces", "장류, 소스"), ("soySauceOilVinegar", "간장, 기름, 식초"),
                           ("powdersSpices", "가루, 향신료"), ("sweetenersSyrups", "단맛, 시럽")]),
}

# Figma 일러스트 묶음 → (공간, 칸)
GROUP_MAP = {
    "Fridge · Dairy & Egg": ("fridge", "dairyEgg"),
    "Fridge · Drinks": ("fridge", "drinks"),
    "Fridge · Meat & Fish": ("fridge", "meatFish"),
    "Fridge · Vegetables & Fruit": ("fridge", "vegetablesFruit"),
    "Frozen · Snacks & Ice": ("freezer", "snacksIce"),
    "Frozen · Rice & Bread": ("freezer", "riceBread"),
    "Frozen · Ready Meals": ("freezer", "readyMeals"),
    "Frozen · Produce": ("freezer", "vegetablesFruit"),
    "Pantry · Grains & Noodles": ("pantry", "grainsNoodles"),
    "Pantry · Produce": ("pantry", "vegetablesFruit"),
    "Pantry · Canned & Instant": ("pantry", "cannedInstant"),
    "Pantry · Dried Seafood": ("pantry", "driedSeafood"),
    "Pantry · Snacks & Tea": ("pantry", "snacksTea"),
    "Pantry · Oils": ("seasoning", "soySauceOilVinegar"),
    "Pantry · Powders & Spices": ("seasoning", "powdersSpices"),
}

# 'Pantry · Sauces'는 양념 칸 4개로 나눠요 (스펙 6장)
SAUCES = {
    "pastesSauces": ["Gochujang", "Doenjang", "Ssamjang", "Chogochujang", "Ketchup", "Mayonnaise", "Mustard",
                     "Wholegrain Mustard", "Dijon Mustard", "Oyster Sauce", "Sriracha", "Hot Sauce",
                     "Tomato Pasta Sauce", "Cream Pasta Sauce", "Basil Pesto", "Truffle Pesto"],
    "soySauceOilVinegar": ["Dark Soy Sauce", "Brewed Soy Sauce", "Soup Soy Sauce", "Seasoned Soy Sauce",
                           "Tuna Extract", "Anchovy Sauce", "Cooking Essence", "Apple Vinegar", "Lemon Vinegar",
                           "Balsamic", "White Balsamic"],
    "powdersSpices": ["Dashida", "Chicken Stock", "Bone Broth", "Wasabi"],
    "sweetenersSyrups": ["Corn Syrup", "Oligosaccharide Syrup", "Allulose", "Honey", "Maple Syrup",
                         "Agave Syrup", "Plum Syrup"],
}
SAUCE_OF = {name: comp for comp, names in SAUCES.items() for name in names}

# 그림이 아직 없는 재료 (스펙 7장 ° 표시)
NO_ART = [
    ("Sparkling Water", "탄산수", "fridge", "drinks"),
    ("Kimchi", "김치", "fridge", "others"),
    ("Tofu", "두부", "fridge", "others"),
    ("Konjac", "곤약", "fridge", "others"),
    ("Rice Cake", "떡", "fridge", "others"),
]


def key_of(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def cell_of(text: str):
    w, h = (float(v) for v in text.split("x"))
    return [w, h]


def main():
    groups = json.loads(SRC.read_text())
    items = []
    for group, entries in groups:
        storage, category = group.split(" · ")
        for en, ko, cell in entries:
            if group == "Pantry · Sauces":
                space, comp = "seasoning", SAUCE_OF[en]
            else:
                space, comp = GROUP_MAP[group]
            items.append({
                "key": key_of(en),
                "name": ko.replace(" (실온)", ""),
                "space": space,
                "compartment": comp,
                "cell": cell_of(cell),
                "asset": f"Illust/Ingredient/{storage}/{category}/{en}",
            })
    for en, ko, space, comp in NO_ART:
        items.append({"key": key_of(en), "name": ko, "space": space, "compartment": comp,
                      "cell": [1, 1], "asset": None})

    keys = [i["key"] for i in items]
    dupes = {k for k in keys if keys.count(k) > 1}
    assert not dupes, f"duplicate keys: {dupes}"

    spaces = [{"key": k, "name": name, "compartments": [{"key": ck, "name": cn} for ck, cn in comps]}
              for k, (name, comps) in SPACES.items()]
    order = {}
    for si, (space, (_, comps)) in enumerate(SPACES.items()):
        for ci, (comp, _) in enumerate(comps):
            order[(space, comp)] = si * 10 + ci
    items.sort(key=lambda i: order[(i["space"], i["compartment"])])

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({"version": 1, "spaces": spaces, "ingredients": items}, ensure_ascii=False, indent=2) + "\n")
    counts = {}
    for i in items:
        counts[i["space"]] = counts.get(i["space"], 0) + 1
    print(f"{len(items)} ingredients ({sum(1 for i in items if i['asset'])} with art) → {OUT.relative_to(ROOT)}", counts)


if __name__ == "__main__":
    main()
