#!/usr/bin/env python3
"""재료 그림 에셋 만들기 (Figma PDF → App/Assets.xcassets/Ingredients).

사용법:
    python3 tools/export_ingredients.py <figma_pdf_폴더>

<figma_pdf_폴더> 안에는 Figma에서 받은 PDF가 노드 ID 이름으로 있어야 해요
(예: 노드 1137:16687 → n1137_16687.pdf). 받는 방법은 docs/assets-ingredients.md 참고.

하는 일:
1. tools/figma_ingredient_nodes.json (Figma 컴포넌트 경로 → 노드 ID)과
   Data/ingredients.json (재료 key ↔ asset 경로)을 맞춰요.
2. 재료마다 `<key>.imageset` (PDF 한 장, Preserve Vector Data, 원래 색)을 써요.
   이름이 재료 key인 이유: IngredientIllustration이 key 이름의 이미지를 찾아요 (docs/decisions.md, 임시 결정).
3. 컴포넌트는 있는데 key가 없는 것, key는 있는데 컴포넌트가 없는 것을 출력해요.
PDF는 Figma가 준 그대로 써요 (크기 = 컴포넌트 크기 = 24pt 칸 × cell). 고치지 않아요.
외부 라이브러리 없이 표준 라이브러리만 써요.
"""
import json
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Assets.xcassets", "Ingredients")
NODES = os.path.join(ROOT, "tools", "figma_ingredient_nodes.json")
SEED = os.path.join(ROOT, "Data", "ingredients.json")


def media_box(data):
    m = re.search(rb"/MediaBox\s*\[\s*([^\]]*)\]", data)
    return [float(v) for v in m.group(1).split()]


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    raw_dir = sys.argv[1]
    nodes = json.load(open(NODES))["nodes"]
    seed = json.load(open(SEED))["ingredients"]
    by_asset = {x["asset"]: x for x in seed if x["asset"]}

    no_key = sorted(a for a in nodes if a not in by_asset)
    no_component = [x for x in seed if x["asset"] not in nodes]

    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}},
              open(os.path.join(OUT, "Contents.json"), "w"), indent=2)

    mismatched = []
    count = 0
    for asset, node in nodes.items():
        item = by_asset.get(asset)
        if item is None:
            continue
        key = item["key"]
        path = os.path.join(raw_dir, "n" + node.replace(":", "_") + ".pdf")
        data = open(path, "rb").read()
        if not data.startswith(b"%PDF"):
            raise SystemExit("PDF가 아니에요: " + path)
        x0, y0, w, h = media_box(data)
        cw, ch = item["cell"][0] * 24, item["cell"][1] * 24
        if abs(w - x0 - cw) > 0.5 or abs(h - y0 - ch) > 0.5:
            mismatched.append((key, node, (w - x0, h - y0), (cw, ch)))
        d = os.path.join(OUT, key + ".imageset")
        os.makedirs(d)
        open(os.path.join(d, key + ".pdf"), "wb").write(data)
        json.dump({
            "images": [{"filename": key + ".pdf", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"preserves-vector-representation": True, "template-rendering-intent": "original"},
        }, open(os.path.join(d, "Contents.json"), "w"), indent=2)
        count += 1

    print("내보냄: %d" % count)
    print("컴포넌트는 있는데 재료 key가 없음: %d" % len(no_key))
    for a in no_key:
        print("  %s  %s" % (nodes[a], a))
    print("재료 key는 있는데 컴포넌트가 없음: %d" % len(no_component))
    for x in no_component:
        print("  %s (%s)  asset=%s" % (x["key"], x["name"], x["asset"]))
    print("크기가 cell과 다름: %d" % len(mismatched))
    for m in mismatched:
        print("  %s %s pdf=%s cell=%s" % m)


if __name__ == "__main__":
    main()
