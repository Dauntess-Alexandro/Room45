class_name ShindowsLoginBackground
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	var top_h := h * 0.105
	var bottom_h := h * 0.155
	var mid_top := top_h
	var mid_bottom := h - bottom_h

	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.08, 0.25, 0.78))
	_draw_vertical_gradient(Rect2(Vector2(0, 0), Vector2(w, top_h)), Color(0.04, 0.12, 0.46), Color(0.0, 0.06, 0.32))
	_draw_vertical_gradient(Rect2(Vector2(0, mid_top), Vector2(w, mid_bottom - mid_top)), Color(0.56, 0.70, 1.0), Color(0.20, 0.38, 0.88))
	_draw_vertical_gradient(Rect2(Vector2(0, mid_bottom), Vector2(w, bottom_h)), Color(0.03, 0.08, 0.46), Color(0.10, 0.12, 0.66))

	draw_rect(Rect2(Vector2(0, mid_top - 2), Vector2(w, 2)), Color(0.75, 0.84, 1.0, 0.55))
	draw_rect(Rect2(Vector2(0, mid_bottom), Vector2(w, 3)), Color(1.0, 0.64, 0.03))
	draw_rect(Rect2(Vector2(0, mid_bottom + 3), Vector2(w, 2)), Color(0.28, 0.18, 0.03, 0.8))

	var glow_center := Vector2(w * 0.09, h * 0.20)
	for i in range(15, 0, -1):
		var a := float(i) / 15.0
		draw_circle(glow_center, h * (0.018 + a * 0.11), Color(1.0, 1.0, 1.0, 0.010 * a))


func _draw_vertical_gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	var steps := 44
	for i in range(steps):
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var color := top.lerp(bottom, t0)
		draw_rect(Rect2(
			Vector2(rect.position.x, rect.position.y + rect.size.y * t0),
			Vector2(rect.size.x, rect.size.y * (t1 - t0) + 1.0)),
			color)
