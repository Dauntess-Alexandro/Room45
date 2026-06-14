class_name ShindowsBootLogo
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := minf(size.x / 330.0, size.y / 260.0)
	var origin := Vector2((size.x - 330.0 * s) * 0.5, (size.y - 260.0 * s) * 0.5)
	draw_set_transform(origin, 0.0, Vector2(s, s))

	_draw_pane(
		PackedVector2Array([Vector2(98, 14), Vector2(184, 16), Vector2(178, 94), Vector2(86, 86), Vector2(78, 40)]),
		Color(1.0, 0.43, 0.02),
		0)
	_draw_pane(
		PackedVector2Array([Vector2(202, 34), Vector2(294, 46), Vector2(286, 126), Vector2(188, 116), Vector2(190, 52)]),
		Color(0.48, 0.82, 0.02),
		1)
	_draw_pane(
		PackedVector2Array([Vector2(64, 98), Vector2(176, 94), Vector2(166, 188), Vector2(48, 196), Vector2(52, 136)]),
		Color(0.18, 0.55, 1.0),
		2)
	_draw_pane(
		PackedVector2Array([Vector2(184, 134), Vector2(278, 142), Vector2(268, 224), Vector2(176, 214), Vector2(174, 154)]),
		Color(1.0, 0.78, 0.02),
		3)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pane(points: PackedVector2Array, color: Color, face: int) -> void:
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(6, 6))
	draw_polygon(shadow, _colors(Color(0, 0, 0, 0.65), shadow.size()))

	draw_polygon(points, _colors(color, points.size()))
	_draw_pixel_texture(points, color, face)
	_draw_face(face)

	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, Color(0, 0, 0, 0.98), 7.0)
	draw_polyline(outline, color.lightened(0.20), 2.0)


func _draw_pixel_texture(points: PackedVector2Array, color: Color, face: int) -> void:
	var bounds := _bounds(points)
	for y in range(int(bounds.position.y) + 8, int(bounds.end.y) - 4, 9):
		for x in range(int(bounds.position.x) + 8, int(bounds.end.x) - 4, 9):
			var p := Vector2(x, y)
			if not Geometry2D.is_point_in_polygon(p, points):
				continue
			var checker := (x / 9 + y / 9) % 2 == 0
			if checker:
				draw_rect(Rect2(p, Vector2(5, 5)), color.lightened(0.10))
			elif face == 1 or face == 2:
				draw_rect(Rect2(p + Vector2(2, 2), Vector2(3, 3)), color.darkened(0.16))

	if face == 0:
		_draw_swirl(Vector2(137, 52), color.darkened(0.18))
	elif face == 3:
		for i in range(5):
			draw_arc(Vector2(222, 170), 18.0 + float(i) * 10.0, PI * 1.08, PI * 1.92, 28, color.darkened(0.16), 4.0)


func _draw_face(face: int) -> void:
	var ink := Color(0.03, 0.07, 0.08)
	match face:
		0:
			draw_rect(Rect2(Vector2(123, 51), Vector2(7, 8)), ink)
			draw_rect(Rect2(Vector2(148, 51), Vector2(7, 8)), ink)
			draw_arc(Vector2(139, 62), 16.0, 0.18, PI - 0.18, 18, ink, 4.0)
		1:
			draw_rect(Rect2(Vector2(224, 80), Vector2(8, 7)), ink)
			draw_rect(Rect2(Vector2(254, 82), Vector2(8, 7)), ink)
			draw_line(Vector2(226, 101), Vector2(259, 104), ink, 4.0)
		2:
			draw_rect(Rect2(Vector2(92, 142), Vector2(8, 8)), ink)
			draw_rect(Rect2(Vector2(129, 140), Vector2(8, 8)), ink)
			draw_circle(Vector2(113, 164), 7.0, ink)
			draw_circle(Vector2(113, 164), 3.3, Color(0.18, 0.55, 1.0).lightened(0.28))
		3:
			draw_rect(Rect2(Vector2(207, 172), Vector2(7, 8)), ink)
			draw_rect(Rect2(Vector2(236, 175), Vector2(7, 8)), ink)
			draw_arc(Vector2(224, 186), 18.0, 0.16, PI - 0.16, 18, ink, 4.0)
			draw_rect(Rect2(Vector2(224, 190), Vector2(8, 16)), Color(1.0, 0.18, 0.24))
			draw_line(Vector2(228, 192), Vector2(228, 203), Color(0.58, 0.02, 0.07), 2.0)


func _draw_swirl(center: Vector2, color: Color) -> void:
	var last := center
	for i in range(1, 44):
		var t := float(i) / 7.0
		var r := float(i) * 1.05
		var p := center + Vector2(cos(t), sin(t)) * r
		draw_line(last, p, color, 4.0)
		last = p


func _bounds(points: PackedVector2Array) -> Rect2:
	var min_pos := points[0]
	var max_pos := points[0]
	for p in points:
		min_pos.x = minf(min_pos.x, p.x)
		min_pos.y = minf(min_pos.y, p.y)
		max_pos.x = maxf(max_pos.x, p.x)
		max_pos.y = maxf(max_pos.y, p.y)
	return Rect2(min_pos, max_pos - min_pos)


func _colors(color: Color, count: int) -> PackedColorArray:
	var result := PackedColorArray()
	for _i in range(count):
		result.append(color)
	return result
