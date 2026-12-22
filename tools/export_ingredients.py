#!/usr/bin/env python3
"""재료 그림 에셋 만들기 (원본 PDF → App/Assets.xcassets/Ingredients 의 PNG 2x · 3x).

사용법:
    python3 tools/export_ingredients.py                    # Assets/Ingredients/*.pdf 에서 PNG만 다시 만들기
    python3 tools/export_ingredients.py <figma_pdf_폴더>    # Figma에서 새로 받은 PDF로 원본을 바꾸고 PNG 만들기
    --device <시뮬레이터 UDID>  켜져 있는 시뮬레이터를 빌려 써요. 없으면 임시 iPhone 17 시뮬레이터를 만들고 끝나면 지워요.

<figma_pdf_폴더> 안에는 Figma에서 받은 PDF가 노드 ID 이름으로 있어야 해요
(예: 노드 1137:16687 → n1137_16687.pdf). 받는 방법은 docs/assets-ingredients.md 참고.

하는 일 (사용자 결정 2026-12-09 "재료 그림은 PNG + 카드용 그림 (C′)"):
1. tools/figma_ingredient_nodes.json (Figma 컴포넌트 경로 → 노드 ID)과
   Data/ingredients.json (재료 key ↔ asset 경로)을 맞춰요.
2. (폴더를 주면) Figma PDF를 원본 `Assets/Ingredients/<key>.pdf`로 복사해요. 원본은 앱에 들어가지 않아요.
3. 재료마다 PNG 2x · 3x를 두 벌 그려요 (tools/render_ingredients.swift, iOS 시뮬레이터에서 SwiftUI로):
   - 선반용 `Ingredients/<key>.imageset` — 칸 크기 그대로 (24pt × cell, 예: 우유 1x2 → 24 × 48pt)
   - 카드용 `Ingredients/Card/<key>.imageset` (이름 `Card/<key>`) — 긴 변 52pt에 맞춘 크기
     (IngredientIllustration.cardSide. 3칸 그림도 코드와 같이 52pt로 줄여요)
   Preserve Vector Data는 끄고 PDF는 넣지 않아요 → iPhone에는 그 화면 배율의 PNG 하나만 내려가요.
   그리는 방법: PDF를 예전처럼 벡터 에셋으로 임시 카탈로그에 넣고(actool), 앱과 같은 SwiftUI 코드로 그려요.
   그래서 PDF 시절 앱 화면과 픽셀이 같아요 (Mac의 CoreGraphics로 그리면 가장자리가 조금 달라요).
4. 컴포넌트는 있는데 key가 없는 것, key는 있는데 컴포넌트가 없는 것을 출력해요.
PDF는 Figma가 준 그대로 써요 (크기 = 컴포넌트 크기 = 24pt 칸 × cell). 고치지 않아요.
Xcode 도구(actool · swiftc · simctl) 말고는 표준 라이브러리만 써요. 같은 원본 · 같은 시뮬레이터 런타임이면 같은 PNG가 나와요.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Assets.xcassets", "Ingredients")
SRC = os.path.join(ROOT, "Assets", "Ingredients")
NODES = os.path.join(ROOT, "tools", "figma_ingredient_nodes.json")
SEED = os.path.join(ROOT, "Data", "ingredients.json")
RENDERER = os.path.join(ROOT, "tools", "render_ingredients.swift")
MIN_IOS = "17.0"

# 재료 목록(Data/ingredients.json)에 없는 그림 — 앱에 없는 재료(이름으로 넣은 재료)의 그림 (사용자 결정 2026-12-22 (가)).
# key → (Figma 컴포넌트 경로, cell). cell은 Figma 컴포넌트 크기 ÷ 24 (Etc 36×18 → 1.5 × 0.75).
EXTRAS = {
    "etc": ("Illust/Ingredient/Etc", [1.5, 0.75]),
}

UNIT = 24      # 선반 한 칸 (pt)
CARD = 52      # 카드 그림 정사각 한 변 (pt) — IngredientIllustration.cardSide 와 같아야 해요
SCALES = (2, 3)
INFO = {"author": "xcode", "version": 1}


def media_box(data):
    m = re.search(rb"/MediaBox\s*\[\s*([^\]]*)\]", data)
    return [float(v) for v in m.group(1).split()]


def card_points(w, h):
    s = CARD / max(w, h)
    return w * s, h * s


def write_json(path, obj):
    with open(path, "w") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")


def write_imageset(folder, key, pt_w, pt_h, jobs, pdf):
    os.makedirs(folder)
    images = []
    for s in SCALES:
        name = "%s@%dx.png" % (key, s)
        jobs.append((key, os.path.join(folder, name), round(pt_w * s), round(pt_h * s), s))
        images.append({"filename": name, "idiom": "universal", "scale": "%dx" % s})
    write_json(os.path.join(folder, "Contents.json"), {
        "images": images,
        "info": INFO,
        "properties": {"template-rendering-intent": "original"},
    })


def vector_catalog(tmp, pdfs):
    """PDF 시절과 같은 벡터 에셋 카탈로그를 임시로 만들어 컴파일해요. Assets.car가 든 폴더를 돌려줘요."""
    xc = os.path.join(tmp, "Vector.xcassets")
    os.makedirs(xc)
    write_json(os.path.join(xc, "Contents.json"), {"info": INFO})
    for key, pdf in pdfs:
        folder = os.path.join(xc, key + ".imageset")
        os.makedirs(folder)
        shutil.copy(pdf, os.path.join(folder, key + ".pdf"))
        write_json(os.path.join(folder, "Contents.json"), {
            "images": [{"filename": key + ".pdf", "idiom": "universal"}],
            "info": INFO,
            "properties": {"preserves-vector-representation": True, "template-rendering-intent": "original"},
        })
    out = os.path.join(tmp, "bundle")
    os.makedirs(out)
    subprocess.run(["xcrun", "actool", "--compile", out, "--platform", "iphonesimulator",
                    "--minimum-deployment-target", MIN_IOS, "--target-device", "iphone", xc],
                   check=True, stdout=subprocess.DEVNULL)
    return out


def temp_simulator():
    """임시 iPhone 17 시뮬레이터 (가장 새 iOS 런타임)를 만들어요."""
    runtimes = json.loads(subprocess.run(["xcrun", "simctl", "list", "-j", "runtimes"], check=True,
                                         capture_output=True, text=True).stdout)["runtimes"]
    ios = [r for r in runtimes if r["platform"] == "iOS" and r["isAvailable"]
           and "iPhone-17" in json.dumps(r.get("supportedDeviceTypes", []))]
    runtime = max(ios, key=lambda r: [int(x) for x in r["version"].split(".")])["identifier"]
    return subprocess.run(["xcrun", "simctl", "create", "export-ingredients (temp)",
                           "com.apple.CoreSimulator.SimDeviceType.iPhone-17", runtime],
                          check=True, capture_output=True, text=True).stdout.strip()


def render(jobs, pdfs, device):
    with tempfile.TemporaryDirectory() as tmp:
        bundle = vector_catalog(tmp, pdfs)
        tool = os.path.join(tmp, "render_ingredients")
        subprocess.run(["xcrun", "-sdk", "iphonesimulator", "swiftc", "-O",
                        "-target", "arm64-apple-ios%s-simulator" % MIN_IOS, RENDERER, "-o", tool], check=True)
        job_file = os.path.join(tmp, "jobs.txt")
        with open(job_file, "w") as f:
            f.write("".join("%s\t%s\t%d\t%d\t%d\n" % j for j in jobs))
        created = device is None
        if created:
            device = temp_simulator()
        try:
            if created:
                subprocess.run(["xcrun", "simctl", "bootstatus", device, "-b"], check=True, stdout=subprocess.DEVNULL)
            subprocess.run(["xcrun", "simctl", "spawn", device, tool, bundle, job_file], check=True)
        finally:
            if created:
                subprocess.run(["xcrun", "simctl", "shutdown", device])
                subprocess.run(["xcrun", "simctl", "delete", device])


def main():
    argv = sys.argv[1:]
    device = None
    if "--device" in argv:
        i = argv.index("--device")
        device = argv[i + 1]
        del argv[i:i + 2]
    if len(argv) > 1:
        raise SystemExit(__doc__)
    raw_dir = argv[0] if argv else None
    nodes = json.load(open(NODES))["nodes"]
    seed = json.load(open(SEED))["ingredients"]
    by_asset = {x["asset"]: x for x in seed if x["asset"]}
    for key, (asset, cell) in EXTRAS.items():
        by_asset[asset] = {"key": key, "asset": asset, "cell": cell}

    no_key = sorted(a for a in nodes if a not in by_asset)
    no_component = [x for x in seed if x["asset"] not in nodes]

    if raw_dir:
        if os.path.isdir(SRC):
            shutil.rmtree(SRC)
        os.makedirs(SRC)
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(os.path.join(OUT, "Card"))
    write_json(os.path.join(OUT, "Contents.json"), {"info": INFO, "properties": {"provides-namespace": False}})
    write_json(os.path.join(OUT, "Card", "Contents.json"), {"info": INFO, "properties": {"provides-namespace": True}})

    mismatched = []
    jobs = []
    pdfs = []
    for asset, node in nodes.items():
        item = by_asset.get(asset)
        if item is None:
            continue
        key = item["key"]
        pdf = os.path.join(SRC, key + ".pdf")
        if raw_dir:
            data = open(os.path.join(raw_dir, "n" + node.replace(":", "_") + ".pdf"), "rb").read()
            open(pdf, "wb").write(data)
        else:
            data = open(pdf, "rb").read()
        if not data.startswith(b"%PDF"):
            raise SystemExit("PDF가 아니에요: " + pdf)
        x0, y0, x1, y1 = media_box(data)
        cw, ch = item["cell"][0] * UNIT, item["cell"][1] * UNIT
        if abs(x1 - x0 - cw) > 0.5 or abs(y1 - y0 - ch) > 0.5:
            mismatched.append((key, node, (x1 - x0, y1 - y0), (cw, ch)))
        pdfs.append((key, pdf))
        # 크기는 PDF가 아니라 cell 기준 (앱 화면 크기와 같게)
        write_imageset(os.path.join(OUT, key + ".imageset"), key, cw, ch, jobs, pdf)
        write_imageset(os.path.join(OUT, "Card", key + ".imageset"), key, *card_points(cw, ch), jobs, pdf)

    render(jobs, pdfs, device)

    print("내보냄: 재료 %d개 (PNG %d장)" % (len(jobs) // (2 * len(SCALES)), len(jobs)))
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
