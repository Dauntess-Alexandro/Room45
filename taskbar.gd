class_name Taskbar
extends Panel
## Bottom taskbar: Start, one toggle button per open window, tray buttons, clock.

signal start_pressed
signal window_button_pressed(window_id)
signal tray_button_pressed(tray_id)

const HEIGHT := 48
const TRAY_ICON_SIZE := 22
const TASK_ICON_SIZE := 22

var _running_row: HBoxContainer
var _tray_row: HBoxContainer
var _clock_box: VBoxContainer
var _clock_date_label: Label
var _clock_time_label: Label
var _buttons: Dictionary = {}        # window_id (String) -> Button
var _tray_buttons: Dictionary = {}   # tray_id (String) -> Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -HEIGHT
	custom_minimum_size = Vector2(0, HEIGHT)
	add_theme_stylebox_override("panel", _taskbar_style())

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -6
	row.add_theme_constant_override("separation", 5)
	add_child(row)

	var start_btn := Button.new()
	start_btn.text = "ПУСК"
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.clip_text = true
	start_btn.custom_minimum_size = Vector2(82, 36)
	start_btn.add_theme_stylebox_override("normal", _start_style(false, false))
	start_btn.add_theme_stylebox_override("hover", _start_style(true, false))
	start_btn.add_theme_stylebox_override("pressed", _start_style(true, true))
	start_btn.add_theme_color_override("font_color", Color.WHITE)
	start_btn.pressed.connect(func(): start_pressed.emit())
	row.add_child(start_btn)

	_running_row = HBoxContainer.new()
	_running_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_running_row.add_theme_constant_override("separation", 4)
	row.add_child(_running_row)

	_tray_row = HBoxContainer.new()
	_tray_row.add_theme_constant_override("separation", 2)
	row.add_child(_tray_row)

	var clock_spacer := Control.new()
	clock_spacer.custom_minimum_size = Vector2(6, 0)
	row.add_child(clock_spacer)

	_clock_box = VBoxContainer.new()
	_clock_box.custom_minimum_size = Vector2(78, 0)
	_clock_box.add_theme_constant_override("separation", 0)
	row.add_child(_clock_box)

	_clock_date_label = Label.new()
	_clock_date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_date_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_clock_date_label.add_theme_font_size_override("font_size", 15)
	_clock_box.add_child(_clock_date_label)

	_clock_time_label = Label.new()
	_clock_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_time_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_clock_time_label.add_theme_font_size_override("font_size", 18)
	_clock_box.add_child(_clock_time_label)


func add_window_button(window_id: String, title: String, icon: Texture2D = null) -> void:
	if _buttons.has(window_id):
		return
	var btn := Button.new()
	btn.text = title
	btn.icon = _scaled_icon(icon, TASK_ICON_SIZE)
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", TASK_ICON_SIZE)
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	btn.custom_minimum_size = Vector2(138, 36)
	btn.add_theme_stylebox_override("normal", _task_button_style(false, false))
	btn.add_theme_stylebox_override("hover", _task_button_style(true, false))
	btn.add_theme_stylebox_override("pressed", _task_button_style(true, true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(func(): window_button_pressed.emit(window_id))
	_running_row.add_child(btn)
	_buttons[window_id] = btn


func remove_window_button(window_id: String) -> void:
	if _buttons.has(window_id):
		(_buttons[window_id] as Button).queue_free()
		_buttons.erase(window_id)


func set_active(window_id: String) -> void:
	for id in _buttons:
		(_buttons[id] as Button).button_pressed = (id == window_id)


func add_tray_button(tray_id: String, title: String, icon: Texture2D = null) -> void:
	if _tray_buttons.has(tray_id):
		return
	if _tray_row == null:
		call_deferred("add_tray_button", tray_id, title, icon)
		return
	var btn := Button.new()
	btn.text = title
	btn.icon = _scaled_icon(icon, TRAY_ICON_SIZE)
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", TRAY_ICON_SIZE)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(28, 36)
	btn.add_theme_stylebox_override("normal", _tray_style(false))
	btn.add_theme_stylebox_override("hover", _tray_style(true))
	btn.add_theme_stylebox_override("pressed", _tray_style(true))
	btn.pressed.connect(func(): tray_button_pressed.emit(tray_id))
	_tray_row.add_child(btn)
	_tray_buttons[tray_id] = btn


func set_tray_attention(tray_id: String, active: bool) -> void:
	if not _tray_buttons.has(tray_id):
		return
	var btn := _tray_buttons[tray_id] as Button
	btn.modulate = Color(1.0, 0.82, 0.30) if active else Color.WHITE
	btn.add_theme_stylebox_override("normal", _tray_attention_style(active))


func set_clock(date_text: String, time_text: String) -> void:
	if _clock_date_label != null:
		_clock_date_label.text = date_text
	if _clock_time_label != null:
		_clock_time_label.text = time_text


func _taskbar_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.23, 0.63)
	style.border_color = Color(0.22, 0.47, 0.92)
	style.border_width_top = 1
	return style


func _start_style(hovered: bool, pressed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.55, 0.12)
	if hovered:
		style.bg_color = Color(0.10, 0.68, 0.18)
	if pressed:
		style.bg_color = Color(0.04, 0.38, 0.10)
	style.border_color = Color(0.72, 1.0, 0.60, 0.65)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	return style


func _task_button_style(hovered: bool, pressed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.19, 0.42, 0.88)
	if hovered:
		style.bg_color = Color(0.25, 0.50, 0.96)
	if pressed:
		style.bg_color = Color(0.09, 0.23, 0.58)
	style.border_color = Color(0.56, 0.74, 1.0, 0.72)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	return style


func _tray_style(hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.25, 0.66) if not hovered else Color(0.18, 0.39, 0.85)
	style.border_color = Color(0.40, 0.63, 1.0, 0.50)
	style.set_border_width_all(1)
	return style


func _tray_attention_style(active: bool) -> StyleBoxFlat:
	if not active:
		return _tray_style(false)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.53, 0.05)
	style.border_color = Color(1.0, 0.95, 0.52)
	style.set_border_width_all(1)
	return style


func _scaled_icon(texture: Texture2D, max_size: int) -> Texture2D:
	if texture == null or max_size <= 0:
		return texture
	var image := texture.get_image()
	if image == null or image.is_empty():
		return texture
	var size := Vector2i(image.get_width(), image.get_height())
	if size.x <= max_size and size.y <= max_size:
		return texture
	var target := size
	if target.x >= target.y:
		target = Vector2i(max_size, maxi(1, int(round(float(max_size) * float(size.y) / float(size.x)))))
	else:
		target = Vector2i(maxi(1, int(round(float(max_size) * float(size.x) / float(size.y)))), max_size)
	var copy := image.duplicate()
	copy.resize(target.x, target.y, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(copy)
