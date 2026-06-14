class_name Taskbar
extends Panel
## Bottom taskbar: a Start button, one toggle button per open window, and a clock.
## Instantiate via preload(...).new(); call add_window_button / set_clock etc.

signal start_pressed
signal window_button_pressed(window_id)
signal tray_button_pressed(tray_id)

const HEIGHT := 34

var _running_row: HBoxContainer
var _tray_row: HBoxContainer
var _clock_label: Label
var _buttons: Dictionary = {}   # window_id (String) -> Button
var _tray_buttons: Dictionary = {}   # tray_id (String) -> Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -HEIGHT
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.26, 0.60)
	add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -6
	row.add_theme_constant_override("separation", 6)
	add_child(row)

	var start_btn := Button.new()
	start_btn.text = "ПУСК"
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.custom_minimum_size = Vector2(72, 0)
	start_btn.pressed.connect(func(): start_pressed.emit())
	row.add_child(start_btn)

	_running_row = HBoxContainer.new()
	_running_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_running_row.add_theme_constant_override("separation", 4)
	row.add_child(_running_row)

	_tray_row = HBoxContainer.new()
	_tray_row.add_theme_constant_override("separation", 3)
	row.add_child(_tray_row)

	_clock_label = Label.new()
	_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_clock_label.custom_minimum_size = Vector2(56, 0)
	row.add_child(_clock_label)


func add_window_button(window_id: String, title: String) -> void:
	if _buttons.has(window_id):
		return
	var btn := Button.new()
	btn.text = title
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(120, 0)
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


func add_tray_button(tray_id: String, title: String) -> void:
	if _tray_buttons.has(tray_id):
		return
	if _tray_row == null:
		call_deferred("add_tray_button", tray_id, title)
		return
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(42, 0)
	btn.pressed.connect(func(): tray_button_pressed.emit(tray_id))
	_tray_row.add_child(btn)
	_tray_buttons[tray_id] = btn


func set_tray_attention(tray_id: String, active: bool) -> void:
	if not _tray_buttons.has(tray_id):
		return
	var btn := _tray_buttons[tray_id] as Button
	btn.modulate = Color(1.0, 0.78, 0.28) if active else Color.WHITE


func set_clock(text: String) -> void:
	if _clock_label != null:
		_clock_label.text = text
