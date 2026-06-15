class_name ExplorerApp
extends Control
## XP-ish My Computer / Explorer browser backed by FileStore.

signal open_file_requested(name: String)

const ICON_PATHS := {
	"folder": "res://assets/system_icons/folder.png",
	"drive_c": "res://assets/system_icons/drive_c.png",
	"drive_a": "res://assets/system_icons/drive_a.png",
	"drive_antenna": "res://assets/system_icons/drive_antenna.png",
	"drive_system": "res://assets/system_icons/drive_system.png",
	"file_txt": "res://assets/system_icons/file_txt.png",
	"file_cfg": "res://assets/system_icons/file_cfg.png",
	"file_log": "res://assets/system_icons/file_log.png",
}

var _file_store
var _desktop_os
var _grid: GridContainer
var _empty_label: Label
var _path_label: Label
var _back_button: Button
var _location_id := ""
var _path := ""
var _icons: Dictionary = {}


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
	if _file_store != null:
		for sig in ["file_added", "file_changed", "secret_unlocked"]:
			if _file_store.has_signal(sig):
				var cb := Callable(self, "_on_file_store_changed")
				if _file_store.is_connected(sig, cb):
					_file_store.disconnect(sig, cb)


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

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 6)
	box.add_child(toolbar)

	_back_button = Button.new()
	_back_button.text = "Назад"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.custom_minimum_size = Vector2(74, 26)
	_back_button.pressed.connect(_go_back)
	toolbar.add_child(_back_button)

	var refresh := Button.new()
	refresh.text = "Обновить"
	refresh.focus_mode = Control.FOCUS_NONE
	refresh.custom_minimum_size = Vector2(92, 26)
	refresh.pressed.connect(_refresh_files)
	toolbar.add_child(refresh)

	_path_label = Label.new()
	_path_label.text = "Мой компьютер"
	_path_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_path_label.add_theme_color_override("font_color", Color(0.04, 0.08, 0.16))
	_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(_path_label)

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
	if _file_store == null:
		return
	for sig in ["file_added", "file_changed", "secret_unlocked"]:
		if not _file_store.has_signal(sig):
			continue
		var cb := Callable(self, "_on_file_store_changed")
		if not _file_store.is_connected(sig, cb):
			_file_store.connect(sig, cb)


func _refresh_files(_unused = null) -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	var items: Array = []
	if _file_store != null:
		if _location_id.is_empty() and _file_store.has_method("list_locations"):
			items = _file_store.list_locations()
		elif _file_store.has_method("list_items"):
			items = _file_store.list_items(_location_id, _path)
	if _empty_label != null:
		_empty_label.visible = items.is_empty()
	if _back_button != null:
		_back_button.disabled = _location_id.is_empty()
	if _path_label != null:
		_path_label.text = _current_path_text()
	for item in items:
		_add_item_button(item)


func _add_item_button(item: Dictionary) -> void:
	var button := Button.new()
	button.text = str(item.get("title", item.get("name", "")))
	button.icon = _icon_for_id(str(item.get("icon", "file_txt")))
	button.expand_icon = false
	button.custom_minimum_size = Vector2(126, 84)
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.gui_input.connect(func(event): _on_item_input(event, item))
	_grid.add_child(button)


func _on_item_input(event: InputEvent, item: Dictionary) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and mouse.double_click:
			_activate_item(item)


func _activate_item(item: Dictionary) -> void:
	var kind := str(item.get("kind", ""))
	if kind == "drive":
		_location_id = str(item.get("id", ""))
		_path = ""
		_refresh_files()
	elif kind == "folder":
		_path = str(item.get("path", ""))
		_refresh_files()
	elif kind == "file":
		if bool(item.get("locked", false)):
			_show_error(str(item.get("error", "Файл занят неизвестным процессом.")))
			return
		_open_file(str(item.get("path", item.get("name", ""))))


func _open_file(path: String) -> void:
	if _desktop_os != null and _desktop_os.has_method("open_notepad_file"):
		_desktop_os.open_notepad_file(path)
	else:
		open_file_requested.emit(path)


func _go_back() -> void:
	if _path != "":
		_path = ""
	elif _location_id != "":
		_location_id = ""
	_refresh_files()


func _show_error(text: String) -> void:
	if _desktop_os != null and _desktop_os.has_method("show_xp_error"):
		_desktop_os.show_xp_error(text)


func _current_path_text() -> String:
	if _location_id.is_empty():
		return "Мой компьютер"
	if _path.is_empty():
		return _location_id.to_upper() + ":\\"
	return _path.replace("/", "\\")


func _on_file_store_changed(_unused = null) -> void:
	_refresh_files()


func _icon_for_id(icon_id: String) -> Texture2D:
	if _icons.has(icon_id):
		return _icons[icon_id]
	var path := str(ICON_PATHS.get(icon_id, ICON_PATHS["file_txt"]))
	var image := Image.new()
	if image.load(path) != OK:
		return null
	var tex := ImageTexture.create_from_image(image)
	_icons[icon_id] = tex
	return tex
