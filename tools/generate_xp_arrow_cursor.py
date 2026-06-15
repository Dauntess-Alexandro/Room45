"""Generate a crisp Windows XP-style arrow cursor (32x32, tip at top-left)."""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "cursors" / "xp_arrow.png"
SIZE = 32

# Classic XP pointer silhouette (tip at 0,0), traced from the system cursor shape.
BLACK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
SHADOW = (0, 0, 0, 90)

OUTLINE = [
	(0, 0),
	(0, 20),
	(5, 15),
	(9, 24),
	(12, 23),
	(8, 14),
	(19, 13),
	(19, 11),
	(8, 12),
	(8, 10),
	(0, 0),
]

INNER = [
	(1, 1),
	(1, 18),
	(5, 15),
	(8, 21),
	(10, 20),
	(7, 13),
	(17, 12),
	(1, 1),
]

# Soft XP drop shadow along the lower/right edges.
SHADOW_STRIP = [
	(1, 21),
	(5, 16),
	(9, 25),
	(13, 24),
	(9, 15),
	(20, 14),
	(20, 12),
	(9, 13),
	(9, 11),
	(1, 1),
]


def main() -> None:
	img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	draw = ImageDraw.Draw(img)

	# Shadow first (offset down-right by 1 px).
	shadow_pts = [(x + 1, y + 1) for x, y in SHADOW_STRIP]
	draw.polygon(shadow_pts, fill=SHADOW)

	draw.polygon(OUTLINE, fill=BLACK)
	draw.polygon(INNER, fill=WHITE)
	img.putpixel((0, 0), BLACK)

	OUT.parent.mkdir(parents=True, exist_ok=True)
	img.save(OUT)
	print(f"Wrote {OUT} ({SIZE}x{SIZE})")


if __name__ == "__main__":
	main()
