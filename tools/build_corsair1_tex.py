"""Build tex_corsair1.png — firecracker cylinder atlas for tools/texture_corsair1.py.

Layout (normalized, TOP-LEFT origin):
  SIDE  — black wrap with КОРСАР-1 label (cylindrical projection)
  CAP+ / CAP- — solid red end plugs
"""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT  = os.path.join(ROOT, "tex_corsair1.png")
S    = 2048

# Must match RECTS in texture_corsair1.py
RECTS = {
    "SIDE":   (0,    0, 2048, 1536),
    "CAP_PLUS": (768, 1536, 256, 512),
    "CAP_MINUS": (1024, 1536, 256, 512),
}

BLACK = (18, 18, 18)
RED   = (192, 32, 28)
WHITE = (240, 240, 240)


def _font(bold=True, italic=True, size=120):
    candidates = [
        "C:/Windows/Fonts/arialbi.ttf" if bold and italic else None,
        "C:/Windows/Fonts/arialbd.ttf" if bold else None,
        "C:/Windows/Fonts/arial.ttf",
        "C:/Windows/Fonts/segoeui.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
    ]
    for p in candidates:
        if p and os.path.isfile(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def _paper_noise(w, h, base, spread=8):
    img = Image.new("RGB", (w, h), base)
    px = img.load()
    rng = random.Random(42)
    for y in range(h):
        for x in range(w):
            n = rng.randint(-spread, spread)
            px[x, y] = tuple(max(0, min(255, c + n)) for c in base)
    return img.filter(ImageFilter.GaussianBlur(radius=0.6))


def build_side(w, h):
    side = _paper_noise(w, h, BLACK, spread=6)
    draw = ImageDraw.Draw(side)

    title = _font(True, True, int(h * 0.11))
    sub   = _font(True, True, int(h * 0.045))
    t1 = "КОРСАР-1"
    t2 = "K0201-60"

    bb1 = draw.textbbox((0, 0), t1, font=title)
    bb2 = draw.textbbox((0, 0), t2, font=sub)
    tw1, th1 = bb1[2] - bb1[0], bb1[3] - bb1[1]
    tw2, th2 = bb2[2] - bb2[0], bb2[3] - bb2[1]
    gap = int(h * 0.04)
    total = th1 + gap + th2
    y0 = (h - total) // 2

    # centre the label band in the middle third of the wrap so it reads on one face
    cx = w // 2
    draw.text((cx - tw1 // 2, y0), t1, fill=WHITE, font=title)
    draw.text((cx - tw2 // 2, y0 + th1 + gap), t2, fill=WHITE, font=sub)

    # faint seam lines where the paper overlaps (subtle vertical bands)
    for frac in (0.08, 0.92):
        x = int(w * frac)
        for dy in range(h):
            c = side.getpixel((max(0, x - 1), dy))
            side.putpixel((x, dy), tuple(max(0, c[i] - 12) for i in range(3)))
    return side


def build_cap(w, h):
    cap = Image.new("RGB", (w, h), RED)
    draw = ImageDraw.Draw(cap)
    # recessed plug look — darker ring
    margin = int(min(w, h) * 0.08)
    draw.ellipse(
        (margin, margin, w - margin, h - margin),
        fill=(160, 24, 22),
    )
    inner = int(min(w, h) * 0.18)
    draw.ellipse(
        (inner, inner, w - inner, h - inner),
        fill=RED,
    )
    return cap


def main():
    atlas = Image.new("RGB", (S, S), BLACK)
    side = build_side(*RECTS["SIDE"][2:])
    cap  = build_cap(*RECTS["CAP_PLUS"][2:])
    for name, img in (("SIDE", side), ("CAP_PLUS", cap), ("CAP_MINUS", cap.copy())):
        x, y, w, h = RECTS[name]
        atlas.paste(img, (x, y))
    atlas.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
