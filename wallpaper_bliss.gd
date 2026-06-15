class_name WallpaperBliss
extends Control
## A self-drawn "rolling green hills under a blue sky" wallpaper in the spirit of
## the classic XP desktop. This is our own art (no copyrighted image), drawn in
## code, so it is licence-safe.

const SKY_TOP := Color(0.14, 0.36, 0.78)
const SKY_HORIZON := Color(0.55, 0.76, 0.98)
const HILL_CREST := Color(0.48, 0.66, 0.26)
const HILL_BASE := Color(0.27, 0.49, 0.15)

var _puff: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_puff = _make_puff_texture()
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var horizon := h * 0.70

	# Sky: vertical gradient (deep blue at top -> bright near the horizon).
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([SKY_TOP, SKY_TOP, SKY_HORIZON, SKY_HORIZON]))

	# Soft clouds.
	_draw_cloud(Vector2(w * 0.20, h * 0.18), w * 0.13)
	_draw_cloud(Vector2(w * 0.63, h * 0.12), w * 0.16)
	_draw_cloud(Vector2(w * 0.86, h * 0.32), w * 0.10)

	# Rolling hill: a gentle curved crest (the Bliss silhouette) with a soft
	# top-to-bottom green gradient.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var steps := 96
	for i in steps + 1:
		var t := float(i) / float(steps)
		var crest := horizon - h * 0.06 * sin(t * PI) - h * 0.03 * sin(t * PI * 3.0 + 0.6)
		pts.append(Vector2(w * t, crest))
		cols.append(HILL_CREST)
	pts.append(Vector2(w, h))
	cols.append(HILL_BASE)
	pts.append(Vector2(0, h))
	cols.append(HILL_BASE)
	draw_polygon(pts, cols)


func _draw_cloud(center: Vector2, radius: float) -> void:
	# A handful of overlapping soft puffs read as one fluffy cloud.
	var offsets := [Vector2(-0.8, 0.18), Vector2(-0.3, -0.1), Vector2(0.25, -0.15), Vector2(0.8, 0.12), Vector2(0.2, 0.22)]
	var scales := [0.7, 1.0, 1.05, 0.7, 0.85]
	for i in offsets.size():
		var d := radius * float(scales[i])
		var pos: Vector2 = center + Vector2(offsets[i].x * radius, offsets[i].y * radius)
		draw_texture_rect(_puff, Rect2(pos - Vector2(d, d) * 0.5, Vector2(d, d)), false, Color(1, 1, 1, 0.55))


func _make_puff_texture() -> Texture2D:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s / 2.0, s / 2.0)
	for y in s:
		for x in s:
			var dist := Vector2(x, y).distance_to(c) / (s / 2.0)
			var a := clampf(1.0 - dist, 0.0, 1.0)
			a = a * a  # softer falloff toward the edge
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
