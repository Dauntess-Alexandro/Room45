class_name WindowFrame
extends Panel
## One draggable XP-style desktop window.

signal close_requested(frame)
signal minimize_requested(frame)
signal focus_requested(frame)

const TITLEBAR_HEIGHT := 28
const SNAP_DISTANCE := 12.0

var window_id := ""
var window_title := "Окно"

var _content: MarginContainer
var _titlebar: Panel
var _title_label: Label
var _dragging := false
var _drag_offset := Vector2.ZERO
var _desktop_bounds := Rect2()
var _active := true


func setup(id: String, title: String, win_size: Vector2, icon: Texture2D = null) -> void:
	window_id = id
	window_title = title
	custom_minimum_size = win_size
	size = win_size
	_build(icon)
	set_active_visual(true)


func _build(icon: Texture2D) -> void:
	add_theme_stylebox_override("panel", _window_style())

	_titlebar = Panel.new()
	_titlebar.name = "TitleBar"
	_titlebar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_titlebar.offset_bottom = TITLEBAR_HEIGHT
	add_child(_titlebar)

	var tb_row := HBoxContainer.new()
	tb_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	tb_row.offset_left = 6
	tb_row.offset_right = -4
	tb_row.add_theme_constant_override("separation", 4)
	_titlebar.add_child(tb_row)

	if icon != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon
		icon_rect.custom_minimum_size = Vector2(18, 18)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tb_row.add_child(icon_rect)

	_title_label = Label.new()
	_title_label.text = window_title
	_title_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_title_label.add_theme_constant_override("shadow_offset_x", 1)
	_title_label.add_theme_constant_override("shadow_offset_y", 1)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tb_row.add_child(_title_label)

	var min_btn := Button.new()
	min_btn.text = "_"
	min_btn.custom_minimum_size = Vector2(24, 20)
	min_btn.focus_mode = Control.FOCUS_NONE
	_style_caption_button(min_btn, false)
	min_btn.pressed.connect(func(): minimize_requested.emit(self))
	tb_row.add_child(min_btn)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(24, 20)
	close_btn.focus_mode = Control.FOCUS_NONE
	_style_caption_button(close_btn, true)
	close_btn.pressed.connect(func(): close_requested.emit(self))
	tb_row.add_child(close_btn)

	_content = MarginContainer.new()
	_content.name = "Content"
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.offset_top = TITLEBAR_HEIGHT
	_content.add_theme_constant_override("margin_left", 4)
	_content.add_theme_constant_override("margin_right", 4)
	_content.add_theme_constant_override("margin_top", 4)
	_content.add_theme_constant_override("margin_bottom", 4)
	add_child(_content)

	_titlebar.gui_input.connect(_on_titlebar_input)
	gui_input.connect(_on_window_input)


func add_content(node: Control) -> void:
	_content.add_child(node)


func set_title(text: String) -> void:
	window_title = text
	if _title_label != null:
		_title_label.text = text


func set_active_visual(active: bool) -> void:
	_active = active
	if _titlebar == null:
		return
	_titlebar.add_theme_stylebox_override("panel", _titlebar_style(active))
	modulate = Color.WHITE if active else Color(0.88, 0.91, 0.96)


func clamp_to_desktop(bounds: Rect2) -> void:
	_desktop_bounds = bounds
	_apply_drag_bounds()


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		focus_requested.emit(self)


func _on_titlebar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			focus_requested.emit(self)
			_drag_offset = get_global_mouse_position() - global_position
		else:
			_apply_snap()
			_apply_drag_bounds()
	elif event is InputEventMouseMotion and _dragging:
		global_position = get_global_mouse_position() - _drag_offset
		_apply_drag_bounds()


func _apply_drag_bounds() -> void:
	if _desktop_bounds.size == Vector2.ZERO:
		return
	var min_pos := _desktop_bounds.position
	var max_pos := _desktop_bounds.position + _desktop_bounds.size - size
	max_pos.x = maxf(min_pos.x, max_pos.x)
	max_pos.y = maxf(min_pos.y, max_pos.y)
	global_position = Vector2(
		clampf(global_position.x, min_pos.x, max_pos.x),
		clampf(global_position.y, min_pos.y, max_pos.y)
	)


func _apply_snap() -> void:
	if _desktop_bounds.size == Vector2.ZERO:
		return
	var min_pos := _desktop_bounds.position
	var max_pos := _desktop_bounds.position + _desktop_bounds.size - size
	var pos := global_position
	if absf(pos.x - min_pos.x) <= SNAP_DISTANCE:
		pos.x = min_pos.x
	if absf(pos.y - min_pos.y) <= SNAP_DISTANCE:
		pos.y = min_pos.y
	if absf(pos.x - max_pos.x) <= SNAP_DISTANCE:
		pos.x = max_pos.x
	if absf(pos.y - max_pos.y) <= SNAP_DISTANCE:
		pos.y = max_pos.y
	global_position = pos


func _window_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.88, 0.91, 0.96)
	style.border_color = Color(0.05, 0.21, 0.72)
	style.set_border_width_all(2)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	return style


func _titlebar_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.25, 0.82) if active else Color(0.42, 0.52, 0.70)
	style.border_color = Color(0.42, 0.68, 1.0) if active else Color(0.58, 0.66, 0.78)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	return style


func _style_caption_button(btn: Button, close := false) -> void:
	btn.add_theme_stylebox_override("normal", _caption_button_style(close, false, false))
	btn.add_theme_stylebox_override("hover", _caption_button_style(close, true, false))
	btn.add_theme_stylebox_override("pressed", _caption_button_style(close, true, true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color.WHITE)


func _caption_button_style(close: bool, hovered: bool, pressed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.38, 0.95)
	if close:
		style.bg_color = Color(0.82, 0.08, 0.02)
	if hovered:
		style.bg_color = Color(0.20, 0.52, 1.0) if not close else Color(0.98, 0.22, 0.08)
	if pressed:
		style.bg_color = Color(0.04, 0.20, 0.64) if not close else Color(0.55, 0.04, 0.02)
	style.border_color = Color(0.80, 0.92, 1.0, 0.85)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	return style
