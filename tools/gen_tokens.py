#!/usr/bin/env python3
"""docs/tokens.json (Figma 변수 내보내기) → DesignSystem Swift 토큰 파일.

사용: python3 tools/gen_tokens.py
Figma 변수가 바뀌면 디자인 담당이 docs/tokens.json을 다시 내보내고 이 스크립트를 돌려요.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "docs" / "tokens.json"
OUT = ROOT / "Packages" / "DesignSystem" / "Sources" / "DesignSystem" / "Tokens"

HEADER = "// 자동 생성 파일 — 직접 고치지 마세요. tools/gen_tokens.py로 docs/tokens.json에서 만들어요.\n\n"


SWIFT_KEYWORDS = {"default", "case", "class", "default", "in", "is", "as", "repeat", "return", "self", "static"}


def camel(s: str) -> str:
    parts = re.split(r"[-\s_/]+", s)
    head, *rest = [p for p in parts if p]
    ident = head[0].lower() + head[1:] + "".join(p[:1].upper() + p[1:] for p in rest)
    return f"`{ident}`" if ident in SWIFT_KEYWORDS else ident


def scale_name(key: str) -> str:
    """'0_5' → 's0_5', '1' → 's1', 'none' → 'none', 'full' → 'full'."""
    return key if not key[0].isdigit() else "s" + key


def rgb(hexstr: str) -> str:
    h = hexstr.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    # Figma 알파는 0.08 · 0.5처럼 두 자리로 정해요. 8자리 hex(0x14 = 0.0784)에서 두 자리로 되돌려요.
    a = round(int(h[6:8], 16) / 255, 2) if len(h) == 8 else 1.0
    return f"Color(hex: 0x{r:02X}{g:02X}{b:02X}" + (f", opacity: {a:g})" if a < 1 else ")")


def gen_colors(rows):
    prim, sem = {}, {}
    for row in rows:
        name, value = row[0], row[1]
        alias = row[2] if len(row) > 2 else None
        parts = name.split("/")
        if parts[0] == "primitive":
            ident = camel("".join(parts[1:2]) + "".join(p for p in parts[2:]))
            prim[name] = (ident, value)
        else:
            sem.setdefault(parts[1], []).append((camel(parts[2]), value, alias))
    lines = [HEADER, "import SwiftUI\n\n",
             "/// Figma `Colors` 컬렉션. 화면에서는 `DSColor.Text`, `DSColor.Background` 같은 의미 색만 써요.\n",
             "public enum DSColor {\n",
             "    /// 기본 팔레트. 의미 색이 없을 때만 직접 써요.\n    public enum Primitive {\n"]
    for name, (ident, value) in prim.items():
        lines.append(f"        public static let {ident} = {rgb(value)}  // {name}\n")
    lines.append("    }\n")
    group_names = {"text": "Text", "bg": "Background", "border": "Border", "icon": "Icon", "shadow": "Shadow"}
    for g, items in sem.items():
        lines.append(f"\n    public enum {group_names.get(g, g.capitalize())} {{\n")
        for ident, value, alias in items:
            ref = prim.get(alias, (None,))[0] if alias else None
            rhs = f"Primitive.{ref}" if ref else rgb(value)
            lines.append(f"        public static let {ident} = {rhs}  // semantic/{g}\n")
        lines.append("    }\n")
    lines.append("}\n")
    return "".join(lines)


def gen_scale(enum, doc, rows, extra=None):
    lines = [HEADER, "import CoreGraphics\n\n", f"/// {doc}\npublic enum {enum} {{\n"]
    nested = {}
    for key, value in rows:
        if "/" in key:
            group, sub = key.split("/", 1)
            # 'Unit 1_5' → 'unit1_5' (밑줄은 소수점 자리로 남겨요)
            word, _, num = sub.partition(" ")
            ident = word.lower() + num if num else camel(sub)
            nested.setdefault(group, []).append((ident, value))
            continue
        lines.append(f"    public static let {scale_name(key)}: CGFloat = {value}\n")
    for group, items in nested.items():
        lines.append(f"\n    public enum {group} {{\n")
        for ident, value in items:
            lines.append(f"        public static let {ident}: CGFloat = {value}\n")
        lines.append("    }\n")
    lines.append("}\n")
    return "".join(lines)


# Figma 글꼴 (패밀리, 스타일) → 앱에 넣은 글꼴 파일의 PostScript 이름 (App/Resources/Fonts).
POSTSCRIPT = {
    ("mr_round", "Medium"): "mr_round-Medium",
    ("IBM Plex Mono", "Medium"): "IBMPlexMono-Medium",
    ("IBM Plex Mono", "Regular"): "IBMPlexMono-Regular",
}

# 크기가 가까운 iOS 텍스트 스타일. Dynamic Type을 따라 커질 때 기준이 돼요 (docs/decisions.md).
RELATIVE_TO = {24: ".title2", 20: ".title3", 18: ".body", 16: ".callout", 14: ".subheadline", 12: ".caption",
               10: ".caption2"}


def fmt(n) -> str:
    return f"{float(n):g}"


def gen_fonts(rows):
    lines = [HEADER, "import SwiftUI\n\n",
             "/// Figma 로컬 텍스트 스타일. 글자에는 `.dsFont(DSFont.body)`처럼 써요 (`TextStyle.swift`).\n",
             "public enum DSFont {\n"]
    idents = []
    for name, family, style, size, line_height, letter_spacing in rows:
        group, _, title = name.partition("/")
        ident = camel(title) if group == "Round" else camel(group + " " + title)
        idents.append(ident)
        ps = POSTSCRIPT[(family, style)]
        tracking = size * letter_spacing / 100  # Figma 자간 %는 글자 크기 기준
        lines.append(f"    /// `{name}` — {family} {style} {fmt(size)}/{fmt(line_height)}, 자간 {fmt(letter_spacing)}%\n")
        lines.append(f"    public static let {ident} = DSTextStyle(figmaName: \"{name}\", fontName: \"{ps}\", "
                     f"size: {fmt(size)}, lineHeight: {fmt(line_height)}, tracking: {fmt(tracking)}, "
                     f"relativeTo: {RELATIVE_TO[size]})\n")
    lines.append(f"\n    public static let all: [DSTextStyle] = [{', '.join(idents)}]\n")
    lines.append("}\n")
    return "".join(lines)


def color_ref(name: str) -> str:
    """'semantic/shadow/ambient' → 'DSColor.Shadow.ambient' (gen_colors와 같은 이름 규칙)."""
    group_names = {"text": "Text", "bg": "Background", "border": "Border", "icon": "Icon", "shadow": "Shadow"}
    _, g, key = name.split("/", 2)
    return f"DSColor.{group_names.get(g, g.capitalize())}.{camel(key)}"


def gen_shadows(rows):
    """Figma 효과 스타일 (그림자) → `DSShadow`. 행: [이름, x, y, blur, spread, 색 hex, (색 변수)].
    SwiftUI `shadow(radius:)`는 Figma blur의 절반이에요 (`radius = blur / 2`)."""
    lines = [HEADER, "import SwiftUI\n\n",
             "/// Figma 효과 스타일 (그림자). 뷰에는 `.dsShadow(DSShadow.float)`처럼 써요 (`ShadowStyle.swift`).\n",
             "public enum DSShadow {\n"]
    for row in rows:
        name, x, y, blur, spread, value = row[:6]
        var = row[6] if len(row) > 6 else None
        if spread:
            raise SystemExit(f"{name}: spread {spread}는 SwiftUI shadow로 못 옮겨요")
        _, _, title = name.partition("/")
        color = color_ref(var) if var else rgb(value)
        lines.append(f"    /// `{name}` — x{fmt(x)} y{fmt(y)} blur{fmt(blur)}, {var or value}\n")
        lines.append(f"    public static let {camel(title)} = DSShadowStyle(color: {color}, "
                     f"radius: {fmt(blur / 2)}, x: {fmt(x)}, y: {fmt(y)})\n")
    lines.append("}\n")
    return "".join(lines)


def main():
    data = json.loads(SRC.read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "DSColor.swift").write_text(gen_colors(data["Colors"]))
    (OUT / "DSSpacing.swift").write_text(gen_scale("DSSpacing", "Figma `Spacing` 컬렉션 (4단위). 키 `2` → `s2` = 8pt.", data["Spacing"]))
    (OUT / "DSRadius.swift").write_text(gen_scale("DSRadius", "Figma `Radius` 컬렉션.", data["Radius"]))
    (OUT / "DSSize.swift").write_text(gen_scale("DSSize", "Figma `Size` 컬렉션. `Shelf.unit1`… 은 재료 그림 칸 크기.", data["Size"]))
    (OUT / "DSBorderWidth.swift").write_text(gen_scale("DSBorderWidth", "Figma `Border Width` 컬렉션.", data["Border Width"]))
    (OUT / "DSFont.swift").write_text(gen_fonts(data["Text Styles"]))
    (OUT / "DSShadow.swift").write_text(gen_shadows(data.get("Effects", [])))
    print("tokens written to", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
