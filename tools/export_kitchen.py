#!/usr/bin/env python3
"""주방 메인 그림 에셋 만들기 (Figma PDF → App/Assets.xcassets/Kitchen).

사용법:
    python3 tools/export_kitchen.py <figma_pdf_폴더>

<figma_pdf_폴더> 안에는 Figma에서 받은 PDF가 노드 ID 이름으로 있어야 해요.
(예: 노드 1000:17257 → n1000_17257.pdf). 받는 방법은 docs/assets-kitchen.md 참고.

하는 일:
1. Figma PDF 고치기
   - 그림 프레임(Illust_v2, 402pt 폭)이 내용을 잘라서, 화면 밖 조각은 PDF 크기가 잘리거나
     (WIDTH_FIX) 위치 값이 nan으로 나와요 (CM_FIX). nan 값은 tools/kitchen_pdf_fixes.json
     (Figma exportAsync useAbsoluteBounds:true 결과에서 뽑은 값)으로 바꿔요.
2. 배경 두 장(kitchen_background, kitchen_background_front)을 1150x650 한 장으로 합쳐요.
3. imageset 폴더 + Contents.json을 써요.
외부 라이브러리 없이 표준 라이브러리만 써요.
"""
import json
import os
import re
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Assets.xcassets", "Kitchen")
FIXES = json.load(open(os.path.join(ROOT, "tools", "kitchen_pdf_fixes.json")))

CANVAS = (1150.0, 650.0)  # 그림 전체 크기 (pt)
PAD = 4.0  # CM_FIX 조각은 선이 노드 경계 밖으로 나갈 수 있어서 둘레에 4pt 여백

# 노드 → (PDF 왼쪽 위의 그림 좌표 x, y, PDF 폭, 높이, 고치는 방법)
# 좌표는 Illust_v2 (1000:16970) 왼쪽 위 기준 pt.
SOURCES = {
    # 배경 (뒤)
    "1000:16971": (256.14, 269.85, 894.200195, 141.099976, "WIDTH_FIX"),  # Wallpaper
    # 배경 (앞) — 냉장고 · 찬장보다 위에 그려지는 것들
    "1000:17301": (636.41, 305.03, None, None, "CM_FIX"),  # Sink
    "1000:17313": (278.91, 313.84, 73.843750, 80.329102, "OK"),  # Union (물주전자)
    "1000:17314": (1016.54, 374.73, None, None, "CM_FIX"),  # Lasagna pan
    "1000:17317": (906.11, 331.52, None, None, "CM_FIX"),  # Pot
    "1000:17473": (452.49, 332.75, None, None, "CM_FIX"),  # Bread
    "1000:17484": (891.08, 393.31, None, None, "CM_FIX"),  # Oven
    # 조각
    "1000:17219": (0.00, 175.45, 256.897461, 464.178223, "OK"),  # Fridge shape
    "1000:17257": (3.59, 179.18, 124.271484, 303.980957, "OK"),  # Door-left
    "1000:17272": (127.62, 178.80, 127.997070, 305.686157, "OK"),  # Door-right (메모지 포함)
    "1000:17254": (1.99, 483.93, 252.073242, 154.040649, "OK"),  # Door-bottom
    "1000:17206": (255.53, 393.36, 382.029297, 246.045654, "WIDTH_FIX"),  # Cabinet (아래)
    "1000:17288": (891.37, 38.08, None, None, "CM_FIX"),  # Cabinet (위)
    "1000:17322": (232.00, 495.53, 157.762207, 152.059448, "OK"),  # Basket
    # Group 521 (양념 선반, 2026-12-07 새 그림 1322:92940 · 후추통 뺌 → Lottie Motion_pepper).
    # 잘리지 않은 PDF라 크기는 MediaBox 그대로 (375.365723 x 83.388031). 예전 Group 520 1000:17498(WIDTH_FIX)을 대신해요.
    "1334:19585": (259.00, 188.00, None, None, "OK"),
    # 아이콘 (24pt 컴포넌트 → 36pt로 1.5배)
    "962:4213": (0, 0, 24.0, 24.0, "OK"),
    "962:4214": (0, 0, 24.0, 24.0, "OK"),
    "962:4211": (0, 0, 24.0, 24.0, "OK"),
    "962:4212": (0, 0, 24.0, 24.0, "OK"),
    "962:4215": (0, 0, 24.0, 24.0, "OK"),
    "962:4216": (0, 0, 24.0, 24.0, "OK"),
    "617:22864": (0, 0, 36.0, 36.0, "OK"),
}

# 앞 배경에서 뺀 것 — Lottie(App/Resources/Motion/)가 그려요. 다시 넣지 마세요.
FRONT_EXCLUDED = {
    "1000:17296": "Pendant lamp → Motion_pendant.json (1322:96772)",
    "1000:17434": "Toaster (+ 튀어나오는 식빵 조각) → Motion_toaster.json (1322:90547)",
}
# 양념 선반(1334:19585)에서 뺀 것 — 이미 Figma에서 빠진 채로 내보내져요. 참고용.
SHELF_EXCLUDED = {
    "Pepper mill": "→ Motion_pepper.json (1342:18630, 내보내기 1342:18721)",
}

# 에셋 이름 → 그리는 노드 (아래에서 위 순서), 종류
ASSETS = [
    ("kitchen_background", ["1000:16971"], "canvas"),
    # 전등(1000:17296)과 토스터(1000:17434)는 넣지 않아요. 앱이 Lottie
    # (Motion_pendant 1322:96772, Motion_toaster 1322:90547)로 그려요. FRONT_EXCLUDED 참고.
    ("kitchen_background_front",
     ["1000:17301", "1000:17313", "1000:17314", "1000:17317",
      "1000:17473", "1000:17484"], "canvas"),
    ("kitchen_cabinet_lower", ["1000:17206"], "piece"),
    ("kitchen_fridge_body", ["1000:17219"], "piece"),
    ("kitchen_freezer_drawer", ["1000:17254"], "piece"),
    ("kitchen_fridge_left_door", ["1000:17257"], "piece"),
    ("kitchen_fridge_right_door", ["1000:17272"], "piece"),
    ("kitchen_cabinet_upper", ["1000:17288"], "piece"),
    ("kitchen_basket", ["1000:17322"], "piece"),
    ("kitchen_seasoning_shelf", ["1334:19585"], "piece"),
    ("tab_kitchen_on", ["962:4213"], "icon36"),
    ("tab_kitchen_off", ["962:4214"], "icon36"),
    ("tab_mealplan_on", ["962:4211"], "icon36"),
    ("tab_mealplan_off", ["962:4212"], "icon36"),
    ("tab_shopping_on", ["962:4215"], "icon36"),
    ("tab_shopping_off", ["962:4216"], "icon36"),
    ("guide_card_icon", ["617:22864"], "piece"),
]


# ---------- 아주 작은 PDF 읽기 · 쓰기 ----------

def parse_pdf(data):
    """Figma PDF (xref 표 방식) → {번호: [dict 바이트, stream 바이트 또는 None]}"""
    sx = int(re.findall(rb"startxref\s+(\d+)", data)[-1])
    m = re.compile(rb"xref\s+(\d+)\s+(\d+)\s+").match(data, sx)
    start, count = int(m.group(1)), int(m.group(2))
    entries = re.findall(rb"(\d{10}) (\d{5}) ([nf])", data[m.end():m.end() + count * 20 + 20])
    offsets = {start + i: int(o) for i, (o, g, t) in enumerate(entries[:count]) if t == b"n"}
    raw = {}
    for num, off in offsets.items():
        hm = re.compile(rb"\s*(\d+)\s+0\s+obj\s*").match(data, off)
        body = hm.end()
        end = data.find(b"endobj", body)
        st = data.find(b"stream", body)
        if 0 <= st < end and data[body:st].rstrip().endswith(b">>"):
            raw[num] = (data[body:st].rstrip(), st)
        else:
            raw[num] = (data[body:end].strip(), None)
    objs = {}
    for num, (d, st) in raw.items():
        if st is None:
            objs[num] = [d, None]
            continue
        lm = re.search(rb"/Length\s+(\d+)(\s+0\s+R)?", d)
        length = int(raw[int(lm.group(1))][0]) if lm.group(2) else int(lm.group(1))
        p = st + 6
        if data[p:p + 2] == b"\r\n":
            p += 2
        elif data[p:p + 1] in (b"\n", b"\r"):
            p += 1
        objs[num] = [d, data[p:p + length]]
    return objs


def refs(d):
    return [int(x) for x in re.findall(rb"(\d+)\s+0\s+R", d)]


def write_pdf(objs, root):
    out = bytearray(b"%PDF-1.7\n%\x80\x80\x80\x80\n")
    offs = {}
    for num in sorted(objs):
        d, s = objs[num]
        offs[num] = len(out)
        out += b"%d 0 obj\n" % num
        if s is None:
            out += d + b"\nendobj\n"
        else:
            d = re.sub(rb"/Length\s+\d+(\s+0\s+R)?", b"", d)
            d = d[:-2].rstrip() + b" /Length %d >>" % len(s)
            out += d + b"\nstream\n" + s + b"\nendstream\nendobj\n"
    size = max(objs) + 1
    xref = len(out)
    out += b"xref\n0 %d\n0000000000 65535 f\r\n" % size
    for i in range(1, size):
        out += (b"%010d 00000 n\r\n" % offs[i]) if i in offs else b"0000000000 65535 f\r\n"
    out += b"trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (size, root, xref)
    return bytes(out)


def fmt(v):
    return ("%.6f" % v).encode()


def load_source(node, raw_dir):
    """노드 PDF를 읽고 고친 뒤 (objs, page dict, 폭, 높이, 그림 좌표 x, y)를 돌려줘요."""
    path = os.path.join(raw_dir, "n" + node.replace(":", "_") + ".pdf")
    data = open(path, "rb").read()
    if not data.startswith(b"%PDF"):
        raise SystemExit("PDF가 아니에요: " + path)
    objs = parse_pdf(data)
    page_num = next(n for n, (d, s) in objs.items() if re.search(rb"/Type\s*/Page\b", d))
    page = objs[page_num][0]
    box = re.search(rb"/MediaBox\s*\[\s*([^\]]*)\]", page).group(1).strip()
    x, y, w, h, how = SOURCES[node]
    if how == "OK":
        w, h = [float(v) for v in box.split()[2:4]]
    elif how == "WIDTH_FIX":
        new = b"0.000000 0.000000 " + fmt(w) + b" " + fmt(h)
        for o in objs.values():
            o[0] = o[0].replace(box, new)
    elif how == "CM_FIX":
        fix = FIXES[node]
        w, h = fix["size"]
        new = fmt(-PAD) + b" " + fmt(-PAD) + b" " + fmt(w + PAD) + b" " + fmt(h + PAD)
        k = 0
        for o in objs.values():
            o[0] = o[0].replace(box, new)
            if o[1] is not None and b"/FlateDecode" in o[0] and b"/N 3" not in o[0]:
                text = zlib.decompress(o[1])
                if b" cm\n" not in text:
                    continue
                lines = text.split(b"\n")
                for i, line in enumerate(lines):
                    if line.endswith(b" cm"):
                        parts = line.split(b" ")
                        if b"nan" in line or b"inf" in line:
                            e, f = fix["cm"][k]
                            parts[4], parts[5] = fmt(e), fmt(f)
                            lines[i] = b" ".join(parts)
                        k += 1
                o[1] = zlib.compress(b"\n".join(lines), 9)
        if k != len(fix["cm"]):
            raise SystemExit("cm 개수가 달라요: %s (%d / %d)" % (node, k, len(fix["cm"])))
        x, y = x - PAD, y - PAD
        w, h = w + 2 * PAD, h + 2 * PAD
        page = objs[page_num][0]
        # 페이지 내용은 (-PAD, -PAD)부터 그려지니, 아래 compose에서 PAD만큼 옮겨요.
        return objs, page, w, h, x, y, PAD
    return objs, objs[page_num][0], w, h, x, y, 0.0


def compose(sources, page_w, page_h, scale=1.0):
    """여러 PDF 페이지를 Form XObject로 바꿔 한 페이지에 놓아요.
    sources: [(objs, page dict, w, h, tx, ty_top, inner_shift)] — tx/ty_top은 새 페이지 왼쪽 위 기준."""
    out = {}
    nxt = [1]

    def new_id():
        n = nxt[0]
        nxt[0] += 1
        return n

    content = bytearray()
    xobjs = []
    for objs, page, w, h, tx, ty, shift in sources:
        mapping = {}
        res_ref = re.search(rb"/Resources\s+(\d+)\s+0\s+R", page)
        con_ref = int(re.search(rb"/Contents\s+(\d+)\s+0\s+R", page).group(1))
        todo = [int(res_ref.group(1))] if res_ref else []
        while todo:
            n = todo.pop()
            if n in mapping:
                continue
            mapping[n] = new_id()
            todo += refs(objs[n][0])
        for old, new in mapping.items():
            d, s = objs[old]
            d = re.sub(rb"(\d+)(\s+0\s+R)", lambda m: b"%d%s" % (mapping[int(m.group(1))], m.group(2)), d)
            out[new] = [d, s]
        cd, cs = objs[con_ref]
        filt = b" /Filter /FlateDecode" if b"/FlateDecode" in cd else b""
        bbox = b"%s %s %s %s" % (fmt(-shift), fmt(-shift), fmt(w - shift), fmt(h - shift))
        res = (b" /Resources %d 0 R" % mapping[int(res_ref.group(1))]) if res_ref else b""
        fid = new_id()
        out[fid] = [b"<< /Type /XObject /Subtype /Form /BBox [ " + bbox + b" ]" + res + filt +
                    b" /Group << /Type /Group /S /Transparency >> >>", cs]
        name = b"P%d" % len(xobjs)
        xobjs.append((name, fid))
        # PDF는 아래가 0이에요. 왼쪽 위 기준 (tx, ty)를 바꿔요.
        px = tx + shift
        py = page_h - (ty + h) + shift
        content += b"q 1 0 0 1 %s %s cm /%s Do Q\n" % (fmt(px), fmt(py), name)
    # 아이콘은 scale(1.5)로 키워요. 벡터라 그대로 선명해요.
    body = b"q %s 0 0 %s 0 0 cm\n" % (fmt(scale), fmt(scale)) + bytes(content) + b"Q\n"
    cid = new_id()
    out[cid] = [b"<< /Filter /FlateDecode >>", zlib.compress(body, 9)]
    xo = b" ".join(b"/%s %d 0 R" % (n, i) for n, i in xobjs)
    pages_id, page_id, cat_id = new_id(), new_id(), new_id()
    out[page_id] = [b"<< /Type /Page /Parent %d 0 R /MediaBox [ 0 0 %s %s ] /Resources << /XObject << %s >> >> /Contents %d 0 R >>"
                    % (pages_id, fmt(page_w * scale), fmt(page_h * scale), xo, cid), None]
    out[pages_id] = [b"<< /Type /Pages /Kids [ %d 0 R ] /Count 1 >>" % page_id, None]
    out[cat_id] = [b"<< /Type /Catalog /Pages %d 0 R >>" % pages_id, None]
    return write_pdf(out, cat_id)


def write_imageset(name, pdf):
    d = os.path.join(OUT, name + ".imageset")
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, name + ".pdf"), "wb").write(pdf)
    contents = {
        "images": [{"filename": name + ".pdf", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True, "template-rendering-intent": "original"},
    }
    json.dump(contents, open(os.path.join(d, "Contents.json"), "w"), indent=2)


def ensure_catalog_json():
    info = {"info": {"author": "xcode", "version": 1}}
    top = os.path.join(ROOT, "App", "Assets.xcassets", "Contents.json")
    if not os.path.exists(top):
        os.makedirs(os.path.dirname(top), exist_ok=True)
        json.dump(info, open(top, "w"), indent=2)
    folder = os.path.join(OUT, "Contents.json")
    os.makedirs(OUT, exist_ok=True)
    json.dump({**info, "properties": {"provides-namespace": False}}, open(folder, "w"), indent=2)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    raw_dir = sys.argv[1]
    ensure_catalog_json()
    rows = []
    for name, nodes, kind in ASSETS:
        srcs = [load_source(n, raw_dir) for n in nodes]
        if kind == "canvas":
            items = [(o, p, w, h, x, y, s) for (o, p, w, h, x, y, s) in srcs]
            pdf = compose(items, *CANVAS)
            geo = (0.0, 0.0) + CANVAS
        else:
            o, p, w, h, x, y, s = srcs[0]
            scale = 1.5 if kind == "icon36" else 1.0
            pdf = compose([(o, p, w, h, 0.0, 0.0, s)], w, h, scale)
            geo = (x, y, w * scale, h * scale) if kind == "piece" and not name.startswith("guide") else (None, None, w * scale, h * scale)
        assert pdf.startswith(b"%PDF")
        write_imageset(name, pdf)
        rows.append((name, ",".join(nodes), geo))
    for name, nodes, (x, y, w, h) in rows:
        pos = "-" if x is None else "%.2f, %.2f" % (x, y)
        print("%-28s %-12s %s  %.2f x %.2f" % (name, nodes.split(",")[0], pos, w, h))


if __name__ == "__main__":
    main()
