class_name ShindowsPCAvatar
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := minf(size.x / 96.0, size.y / 96.0)
	var origin := Vector2((size.x - 96.0 * s) * 0.5, (size.y - 96.0 * s) * 0.5)
	draw_set_transform(origin, 0.0, Vector2(s, s))

	draw_rect(Rect2(Vector2(2, 2), Vector2(92, 92)), Color(0.72, 0.86, 1.0))
	draw_rect(Rect2(Vector2(6, 6), Vector2(84, 84)), Color(0.12, 0.08, 0.06))
	_draw_stars()

	draw_rect(Rect2(Vector2(25, 24), Vector2(46, 39)), Color(0.76, 0.63, 0.45))
	draw_rect(Rect2(Vector2(29, 28), Vector2(38, 27)), Color(0.10, 0.14, 0.12))
	draw_rect(Rect2(Vector2(33, 32), Vector2(30, 19)), Color(0.02, 0.07, 0.04))
	draw_line(Vector2(39, 40), Vector2(44, 40), Color(0.1, 1.0, 0.28), 3.0)
	draw_line(Vector2(52, 40), Vector2(57, 40), Color(0.1, 1.0, 0.28), 3.0)
	draw_arc(Vector2(48, 44), 10.0, 0.25, PI - 0.25, 16, Color(0.1, 1.0, 0.28), 3.0)

	draw_rect(Rect2(Vector2(20, 64), Vector2(56, 15)), Color(0.69, 0.58, 0.43))
	draw_rect(Rect2(Vector2(25, 67), Vector2(46, 8)), Color(0.38, 0.31, 0.22))
	for i in range(6):
		draw_rect(Rect2(Vector2(28 + i * 7, 69), Vector2(4, 3)), Color(0.88, 0.78, 0.62))

	draw_rect(Rect2(Vector2(17, 82), Vector2(62, 6)), Color(0.36, 0.28, 0.18))
	draw_rect(Rect2(Vector2(16, 88), Vector2(64, 3)), Color(0.10, 0.07, 0.04))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_stars() -> void:
	var star_color := Color(0.72, 0.84, 1.0)
	for p in [Vector2(18, 18), Vector2(78, 18), Vector2(18, 44), Vector2(76, 58)]:
		draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), star_color, 2.0)
		draw_line(p + Vector2(0, -3), p + Vector2(0, 3), star_color, 2.0)
