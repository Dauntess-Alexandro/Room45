class_name ExplorerApp
extends Control
## Simple My Computer file browser for Shindows XP.

signal open_file_requested(name: String)

var _file_store
var _desktop_os
var _grid: GridContainer
var _empty_label: Label


func setup(file_store, desktop_os = null) -> void:
	_file_store = file_store
	_desktop_os = desktop_os
	_connect_file_store()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_file_store()
	_refresh_files()


func _exit_tree() -> void:
	if _file_store != null and _file_store.has_signal("file_added"):
		var cb := Callable(self, "_on_file_added")
		if _file_store.is_connected("file_added", cb):
			_file_store.disconnect("file_added", cb)


func _build_ui() -> void:
	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.93, 0.94, 0.90)
	bg_style.border_color = Color(0.54, 0.54, 0.50)
	bg_style.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	bg.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Мой компьютер"
	title.add_theme_color_override("font_color", Color(0.04, 0.08, 0.16))
	box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	_empty_label = Label.new()
	_empty_label.text = "Файлов пока нет"
	_empty_label.visible = false
	_empty_label.add_theme_color_override("font_color", Color(0.25, 0.25, 0.25))
	box.add_child(_empty_label)


func _connect_file_store() -> void:
	if _file_store == null or not _file_store.has_signal("file_added"):
		return
	var cb := Callable(self, "_on_file_added")
	if not _file_store.is_connected("file_added", cb):
		_file_store.connect("file_added", cb)


func _refresh_files() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	var files: Array = []
	if _file_store != null and _file_store.has_method("list_files"):
		files = _file_store.list_files()
	if _empty_label != null:
		_empty_label.visible = files.is_empty()
	for item in files:
		_add_file_button(str(item))


func _add_file_button(name: String) -> void:
	var button := Button.new()
	button.text = "TXT\n" + name
	button.custom_minimum_size = Vector2(118, 74)
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.gui_input.connect(func(event): _on_file_button_input(event, name))
	_grid.add_child(button)


func _on_file_button_input(event: InputEvent, name: String) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and mouse.double_click:
			_open_file(name)


func _open_file(name: String) -> void:
	if _desktop_os != null and _desktop_os.has_method("open_notepad_file"):
		_desktop_os.open_notepad_file(name)
	else:
		open_file_requested.emit(name)


func _on_file_added(_name: String) -> void:
	_refresh_files()
