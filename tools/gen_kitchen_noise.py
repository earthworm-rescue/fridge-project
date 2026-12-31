#!/usr/bin/env python3
"""내 주방 노이즈 그림 만들기 (Figma PNG → App/Assets.xcassets/Kitchen/kitchen_noise_a · b).

사용법:
    python3 tools/gen_kitchen_noise.py <figma_png_폴더>

<figma_png_폴더> 안: kitchen-noise-a@2x.png, kitchen-noise-a@3x.png, kitchen-noise-b@2x.png, kitchen-noise-b@3x.png
(Figma `주방/메인` 599:20030의 노이즈 795:79178 = a, 1968:51250 = b. 460x1000pt, 불투명도 100%, 투명 PNG, 섞기 없음)

하는 일:
Figma의 Linear burn은 `아래 - a * (1 - 색)`이에요. 앱은 `.plusDarker`로 같은 셈을 하려고, 투명한 그림을
`255 - a * (255 - 색) / 255` (반올림)인 불투명한 그림으로 바꿔요 — 흰색이면 그대로, 어두운 만큼 아래를 어둡게 해요.
파일을 줄이려고 어두운 정도를 3 간격(0 · 3 · 6 …)으로 묶어요 — 색 차이는 최대 1/255라 눈에 안 띄어요 (사용자 결정 2026-12-31).
색이 256개 이하면 팔레트 PNG로 저장해요 (픽셀 값은 같아요). sRGB.
외부 라이브러리 없이 표준 라이브러리만 써요.
"""
import json
import pathlib
import struct
import sys
import zlib

# 어두운 정도를 묶는 간격. 3이면 가장 가까운 3의 배수라 차이가 1을 넘지 않아요.
STEP = 3
ASSETS = pathlib.Path(__file__).resolve().parent.parent / "App/Assets.xcassets/Kitchen"


def read_rgba(path):
    """8비트 RGBA PNG의 (폭, 높이, 픽셀 바이트)."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        sys.exit(f"PNG가 아니에요: {path}")
    at, packed = 8, b""
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        body = data[at + 8:at + 8 + size]
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if (depth, color, interlace) != (8, 6, 0):
                sys.exit(f"8비트 RGBA PNG가 아니에요: {path}")
        elif kind == b"IDAT":
            packed += body
        at += size + 12
    raw, stride = zlib.decompress(packed), width * 4
    out, above = bytearray(), bytearray(stride)
    for row in range(height):
        start = row * (stride + 1)
        rule, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        if rule == 1:
            for i in range(4, stride):
                line[i] = (line[i] + line[i - 4]) & 255
        elif rule == 2:
            line = bytearray((x + y) & 255 for x, y in zip(line, above))
        elif rule == 3:
            for i in range(stride):
                line[i] = (line[i] + (((line[i - 4] if i > 3 else 0) + above[i]) >> 1)) & 255
        elif rule == 4:
            for i in range(stride):
                a, b, c = (line[i - 4], above[i], above[i - 4]) if i > 3 else (0, above[i], 0)
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        out += line
        above = line
    return width, height, bytes(out)


def darkening(pixel):
    """투명한 색 → `.plusDarker`에 넣을 불투명한 색."""
    alpha = pixel[3]
    dark = ((2 * alpha * (255 - c) + 255) // 510 for c in pixel[:3])
    return bytes(255 - (d + 1) // STEP * STEP for d in dark)


def write_png(path, width, height, colors):
    """RGB 색 목록을 PNG로. 색이 적으면 팔레트."""
    palette = sorted(set(colors))
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    if len(palette) <= 256:
        index = {c: bytes([i]) for i, c in enumerate(palette)}
        cells, color_type, extra = [index[c] for c in colors], 3, chunk(b"PLTE", b"".join(palette))
    else:
        cells, color_type, extra = colors, 2, b""
    rows = b"".join(b"\0" + b"".join(cells[y * width:(y + 1) * width]) for y in range(height))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0))
                     + chunk(b"sRGB", b"\0") + extra + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
    return len(palette)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    source = pathlib.Path(sys.argv[1])
    for name in ("a", "b"):
        folder = ASSETS / f"kitchen_noise_{name}.imageset"
        folder.mkdir(parents=True, exist_ok=True)
        images = []
        for scale in (2, 3):
            width, height, pixels = read_rgba(source / f"kitchen-noise-{name}@{scale}x.png")
            if (width, height) != (460 * scale, 1000 * scale):
                sys.exit(f"크기가 460x1000pt가 아니에요: {name}@{scale}x {width}x{height}")
            known, colors = {}, []
            for i in range(0, len(pixels), 4):
                pixel = pixels[i:i + 4]
                color = known.get(pixel)
                if color is None:
                    color = known[pixel] = darkening(pixel)
                colors.append(color)
            file = f"kitchen_noise_{name}@{scale}x.png"
            count = write_png(folder / file, width, height, colors)
            images.append({"filename": file, "idiom": "universal", "scale": f"{scale}x"})
            print(f"{file}: {width}x{height}, 색 {count}개, {(folder / file).stat().st_size / 1e6:.2f}MB")
        contents = {"images": images, "info": {"author": "xcode", "version": 1}}
        (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


if __name__ == "__main__":
    main()
