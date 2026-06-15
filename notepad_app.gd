class_name NotepadApp
extends Control
## Read-only Shindows XP notepad viewer backed by FileStore.

signal title_changed(title: String)

var _file_store
var _file_name := ""
var _display_name := ""
var _title_label: Label
var _body: RichTextLabel


func setup(file_store) -> void:
	_file_store = file_store


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_file()


func open_file(name: String) -> void:
	_file_name = name
	_display_name = name.get_file()
	_refresh_file()
	title_changed.emit(get_window_title())


func get_window_title() -> String:
	if _file_name.is_empty():
		return "Блокнот"
	return "Блокнот - " + (_display_name if not _display_name.is_empty() else _file_name)


func _build_ui() -> void:
	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.96, 0.96, 0.92)
	bg_style.border_color = Color(0.58, 0.58, 0.54)
	bg_style.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 8)
	bg.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	_title_label = Label.new()
	_title_label.text = "Файл не выбран"
	_title_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.06))
	box.add_child(_title_label)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = false
	_body.fit_content = false
	_body.scroll_active = true
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_color_override("default_color", Color(0.02, 0.02, 0.02))
	var body_style := StyleBoxFlat.new()
	body_style.bg_color = Color(1, 1, 1)
	body_style.border_color = Color(0.52, 0.52, 0.52)
	body_style.set_border_width_all(1)
	_body.add_theme_stylebox_override("normal", body_style)
	box.add_child(_body)


func _refresh_file() -> void:
	if _title_label == null or _body == null:
		return
	if _file_name.is_empty():
		_title_label.text = "Файл не выбран"
		_body.text = ""
		return
	var item := {}
	if _file_store != null and _file_store.has_method("get_item"):
		item = _file_store.get_item(_file_name)
		if not item.is_empty():
			_display_name = str(item.get("name", _display_name))
	_title_label.text = _display_name if not _display_name.is_empty() else _file_name
	if bool(item.get("locked", false)):
		_body.text = str(item.get("error", "Файл занят неизвестным процессом."))
		return
	if _file_store == null or not _file_store.has_method("has_file") or not _file_store.has_file(_file_name):
		_body.text = "Файл не найден: " + _file_name
		return
	if _file_store.has_method("get_content"):
		_body.text = str(_file_store.get_content(_file_name))
