class_name RecycleBinApp
extends Control
## Recycle Bin window — list trashed files, restore, empty.

signal open_file_requested(path: String)

const ICON_FILE_TXT_PATH := "res://assets/system_icons/file_txt.png"

var _file_store: FileStore
var _desktop_os: Node
var _list: ItemList
var _empty_button: Button
var _restore_button: Button
var _open_button: Button
var _status: Label
var _icon: Texture2D


func setup(file_store: FileStore, desktop_os: Node = null) -> void:
	_file_store = file_store
	_desktop_os = desktop_os


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon = _load_icon()
	_build_ui()
	_connect_store()
	_refresh_list()


func _exit_tree() -> void:
	if _file_store != null and _file_store.has_signal("recycle_changed"):
		var cb := Callable(self, "_refresh_list")
		if _file_store.is_connected("recycle_changed", cb):
			_file_store.disconnect("recycle_changed", cb)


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

	_empty_button = Button.new()
	_empty_button.text = "Очистить корзину"
	_empty_button.focus_mode = Control.FOCUS_NONE
	_empty_button.pressed.connect(_empty_recycle_bin)
	toolbar.add_child(_empty_button)

	_restore_button = Button.new()
	_restore_button.text = "Восстановить"
	_restore_button.focus_mode = Control.FOCUS_NONE
	_restore_button.pressed.connect(_restore_selected)
	toolbar.add_child(_restore_button)

	_open_button = Button.new()
	_open_button.text = "Открыть"
	_open_button.focus_mode = Control.FOCUS_NONE
	_open_button.pressed.connect(_open_selected)
	toolbar.add_child(_open_button)

	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Color(0.12, 0.18, 0.28))
	toolbar.add_child(_status)

	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_activated.connect(func(_index): _open_selected())
	_list.item_selected.connect(func(_index): _update_buttons())
	box.add_child(_list)


func _connect_store() -> void:
	if _file_store != null and _file_store.has_signal("recycle_changed"):
		if not _file_store.is_connected("recycle_changed", Callable(self, "_refresh_list")):
			_file_store.connect("recycle_changed", Callable(self, "_refresh_list"))


func _refresh_list(_unused = null) -> void:
	if _list == null or _file_store == null:
		return
	_list.clear()
	for item in _file_store.list_recycle_items():
		var entry: Dictionary = item if item is Dictionary else {}
		var title := str(entry.get("title", entry.get("name", "Файл")))
		var idx := _list.add_item(title, _icon)
		_list.set_item_metadata(idx, str(entry.get("recycle_id", "")))
	var count: int = _file_store.get_recycle_count()
	if _status != null:
		_status.text = "Объектов: %d" % count
	_update_buttons()


func _update_buttons() -> void:
	var has_items: bool = _file_store != null and _file_store.get_recycle_count() > 0
	var selected: bool = _list != null and _list.get_selected_items().size() > 0
	if _empty_button != null:
		_empty_button.disabled = not has_items
	if _restore_button != null:
		_restore_button.disabled = not selected
	if _open_button != null:
		_open_button.disabled = not selected


func _selected_recycle_id() -> String:
	if _list == null:
		return ""
	var selected := _list.get_selected_items()
	if selected.is_empty():
		return ""
	return str(_list.get_item_metadata(selected[0]))


func _empty_recycle_bin() -> void:
	if _file_store == null or _file_store.get_recycle_count() == 0:
		return
	if _desktop_os != null and _desktop_os.has_method("confirm_recycle_empty"):
		_desktop_os.confirm_recycle_empty()
	else:
		_file_store.empty_recycle_bin()


func _restore_selected() -> void:
	var recycle_id := _selected_recycle_id()
	if recycle_id.is_empty() or _file_store == null:
		return
	if _file_store.restore_recycle_item(recycle_id):
		_refresh_list()


func _open_selected() -> void:
	var recycle_id := _selected_recycle_id()
	if recycle_id.is_empty() or _file_store == null:
		return
	var item: Dictionary = _file_store.get_recycle_item(recycle_id)
	if item.is_empty():
		return
	var temp_path := "recycle:/" + recycle_id
	if _desktop_os != null and _desktop_os.has_method("open_recycle_item"):
		_desktop_os.open_recycle_item(recycle_id)
	else:
		open_file_requested.emit(temp_path)


func _load_icon() -> Texture2D:
	var image := Image.new()
	if image.load(ICON_FILE_TXT_PATH) != OK:
		return null
	return ImageTexture.create_from_image(image)
