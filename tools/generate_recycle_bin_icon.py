"""Generate Windows XP-style recycle bin icons (empty + full)."""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "desktop_icons"
SIZE = 48


def _draw_bin(draw: ImageDraw.ImageDraw, full: bool) -> None:
	# Bin body
	draw.polygon([(10, 18), (38, 18), (35, 42), (13, 42)], fill=(70, 130, 70), outline=(20, 55, 20))
	draw.rectangle((12, 20, 36, 22), fill=(95, 165, 95))
	# Lid
	draw.polygon([(8, 16), (40, 16), (38, 18), (10, 18)], fill=(120, 185, 120), outline=(20, 55, 20))
	draw.rectangle((18, 12, 30, 16), fill=(140, 200, 140), outline=(20, 55, 20))
	# Side shading
	draw.line([(13, 22), (15, 40)], fill=(45, 95, 45), width=2)
	draw.line([(35, 22), (33, 40)], fill=(130, 210, 130), width=2)
	if full:
		# Crumpled papers
		draw.polygon([(16, 24), (24, 22), (28, 28), (20, 31)], fill=(245, 245, 230), outline=(170, 170, 150))
		draw.polygon([(24, 26), (32, 24), (30, 32), (22, 33)], fill=(255, 255, 245), outline=(170, 170, 150))
		draw.line([(18, 27), (26, 25)], fill=(210, 210, 190), width=1)


def _make(full: bool) -> Image.Image:
	img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	draw = ImageDraw.Draw(img)
	_draw_bin(draw, full)
	return img


def main() -> None:
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	_make(False).save(OUT_DIR / "recycle_bin_empty.png")
	_make(True).save(OUT_DIR / "recycle_bin_full.png")
	print(f"Wrote icons to {OUT_DIR}")


if __name__ == "__main__":
	main()
