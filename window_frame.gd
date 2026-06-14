class_name WindowFrame
extends Panel
## One draggable desktop window: a blue title bar (optional icon, title, minimize
## and close buttons) above a content area. Built in code so it needs no .tscn.
## Cross-file callers should instantiate via preload(...).new() then call setup().

signal close_requested(frame)
signal minimize_requested(frame)
signal focus_requested(frame)

const TITLEBAR_HEIGHT := 28

var window_id := ""
var window_title := "Окно"

var _content: MarginContainer
var _title_label: Label
var _dragging := false
var _drag_offset := Vector2.ZERO


func setup(id: String, title: String, win_size: Vector2, icon: Texture2D = null) -> void:
	window_id = id
	window_title = title
	custom_minimum_size = win_size
	size = win_size
	_build(icon)


func _build(icon: Texture2D) -> void:
	var titlebar := Panel.new()
	titlebar.name = "TitleBar"
	titlebar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	titlebar.offset_bottom = TITLEBAR_HEIGHT
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = Color(0.13, 0.30, 0.66)
	titlebar.add_theme_stylebox_override("panel", tb_style)
	add_child(titlebar)

	var tb_row := HBoxContainer.new()
	tb_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	tb_row.offset_left = 6
	tb_row.offset_right = -4
	tb_row.add_theme_constant_override("separation", 4)
	titlebar.add_child(tb_row)

	if icon != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon
		icon_rect.custom_minimum_size = Vector2(18, 18)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tb_row.add_child(icon_rect)

	_title_label = Label.new()
	_title_label.text = window_title
	_title_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tb_row.add_child(_title_label)

	var min_btn := Button.new()
	min_btn.text = "_"
	min_btn.custom_minimum_size = Vector2(22, 20)
	min_btn.focus_mode = Control.FOCUS_NONE
	min_btn.pressed.connect(func(): minimize_requested.emit(self))
	tb_row.add_child(min_btn)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(22, 20)
	close_btn.focus_mode = Control.FOCUS_NONE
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

	titlebar.gui_input.connect(_on_titlebar_input)
	gui_input.connect(_on_window_input)


func add_content(node: Control) -> void:
	_content.add_child(node)


func set_title(text: String) -> void:
	window_title = text
	if _title_label != null:
		_title_label.text = text


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		focus_requested.emit(self)


func _on_titlebar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			focus_requested.emit(self)
			_drag_offset = get_global_mouse_position() - global_position
	elif event is InputEventMouseMotion and _dragging:
		global_position = get_global_mouse_position() - _drag_offset
