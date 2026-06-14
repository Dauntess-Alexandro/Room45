class_name ShindowsBootBar
extends Control

var _phase := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(560, 54)
	set_process(true)


func restart() -> void:
	_phase = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.55, 1.0)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2(0, 6), Vector2(size.x, size.y - 12))
	var radius := rect.size.y * 0.5
	_draw_capsule(rect, radius, Color(0.78, 0.78, 0.80), 4.0)
	_draw_capsule(rect.grow(-5), maxf(radius - 5.0, 2.0), Color(0.02, 0.02, 0.025), 2.0)

	var inner := rect.grow(-11)
	var block_w := 30.0
	var gap := 12.0
	var group_w := block_w * 3.0 + gap * 2.0
	var travel := inner.size.x + group_w
	var start_x := inner.position.x - group_w + fmod(_phase * travel, travel)
	for i in range(3):
		var x := start_x + float(i) * (block_w + gap)
		if x + block_w < inner.position.x or x > inner.end.x:
			continue
		var block := Rect2(Vector2(x, inner.position.y + 4), Vector2(block_w, inner.size.y - 8))
		draw_rect(block, Color(0.05, 0.30, 1.0))
		draw_rect(Rect2(block.position + Vector2(4, 4), Vector2(block.size.x - 8, block.size.y * 0.34)), Color(0.45, 0.75, 1.0, 0.82))
		draw_rect(Rect2(block.position + Vector2(4, block.size.y * 0.64), Vector2(block.size.x - 8, 4)), Color(0.0, 0.12, 0.62, 0.7))


func _draw_capsule(rect: Rect2, radius: float, color: Color, width: float) -> void:
	var left := rect.position.x + radius
	var right := rect.end.x - radius
	var top := rect.position.y
	var bottom := rect.end.y
	var center_y := rect.position.y + radius
	draw_line(Vector2(left, top), Vector2(right, top), color, width)
	draw_line(Vector2(left, bottom), Vector2(right, bottom), color, width)
	draw_arc(Vector2(left, center_y), radius, PI * 0.5, PI * 1.5, 28, color, width)
	draw_arc(Vector2(right, center_y), radius, -PI * 0.5, PI * 0.5, 28, color, width)
