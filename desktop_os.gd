class_name DesktopOS
extends Control
## The fake XP-flavored shell ("Shindows XP") that runs inside the monitor's
## SubViewport. Owns wallpaper, desktop icons, window manager, taskbar, the
## boot/login sequence, and a subtle CRT overlay. Built in code (no .tscn).
## The hardware host instantiates this via preload(...).new().

signal world_event(name: String)
signal bios_resume_requested

const WindowFrameScript := preload("res://window_frame.gd")
const TaskbarScript := preload("res://taskbar.gd")
const FileStoreScript := preload("res://file_store.gd")
const IcqAppScript := preload("res://icq_app.gd")
const RostikChatScript := preload("res://rostik_chat.gd")
const RecycleBinAppScript := preload("res://recycle_bin_app.gd")
const ExplorerAppScript := preload("res://explorer_app.gd")
const NotepadAppScript := preload("res://notepad_app.gd")
const TicTacToeAppScript := preload("res://tictactoe_app.gd")
const BootLogoScript := preload("res://shindows_boot_logo.gd")
const BootBarScript := preload("res://shindows_boot_bar.gd")
const LoginBackgroundScript := preload("res://shindows_login_background.gd")
const PCAvatarScript := preload("res://shindows_pc_avatar.gd")
const LoginFont := preload("res://fonts/Perfect DOS VGA 437 Win.ttf")
const WALLPAPER_PATH := "res://wallpaper.png"
const ICON_MY_COMPUTER := preload("res://assets/desktop_icons/my_computer.png")
const ICON_ICQ := preload("res://assets/desktop_icons/icq.png")
const ICON_TICTACTOE := preload("res://assets/desktop_icons/tictactoe.png")
const ICON_ABOUT_SYSTEM := preload("res://assets/desktop_icons/about_system.png")
const ICON_RECYCLE_EMPTY_PATH := "res://assets/desktop_icons/recycle_bin_empty.png"
const ICON_RECYCLE_FULL_PATH := "res://assets/desktop_icons/recycle_bin_full.png"
const ICON_POWER_OFF_PATH := "res://assets/system_icons/power_off.png"
const CURSOR_ARROW_PATH := "res://assets/ui/cursors/xp_arrow.png"
const CURSOR_HAND_PATH := "res://assets/ui/cursors/xp_hand.png"
const CURSOR_IBEAM_PATH := "res://assets/ui/cursors/xp_ibeam.png"
const CURSOR_SCALE := 1.4
const ARROW_CURSOR_SCALE := 0.7
const CURSOR_HOTSPOTS := {
	"arrow": Vector2(0, 0),
	"hand": Vector2(6, 1),
	"ibeam": Vector2(12, 2),
}
const ICON_FOLDER_PATH := "res://assets/system_icons/folder.png"
const ICON_FILE_TXT_PATH := "res://assets/system_icons/file_txt.png"
const UI_SOUND_PATHS := {
	"click": "res://sound/ui/click.wav",
	"open": "res://sound/ui/open.wav",
	"close": "res://sound/ui/close.wav",
	"error": "res://sound/ui/error.wav",
	"ding": "res://sound/ui/ding.wav",
	"notify": "res://sound/ui/notify.wav",
	"uh_oh": "res://sound/ui/uh_oh.wav",
}
const DESKTOP_LAYOUT_PATH := "user://desktop_layout.cfg"
const DESKTOP_LAYOUT_VERSION := 4
const BIOS_SETTINGS_PATH := "user://bios.cfg"
const DESKTOP_TILE_SIZE := Vector2(128, 112)
const DESKTOP_ICON_SIZE := Vector2(48, 48)
const DESKTOP_LABEL_Y := 72
const DESKTOP_LABEL_INSET := 4
const DESKTOP_LABEL_WIDTH := DESKTOP_TILE_SIZE.x - DESKTOP_LABEL_INSET * 2
const DESKTOP_LABEL_FONT_SIZE := 14
const DESKTOP_LABEL_COLLAPSED_HEIGHT := 18
const DESKTOP_GRID_ORIGIN := Vector2(12, 12)
const DESKTOP_GRID_STEP := Vector2(132, 112)
const DESKTOP_GRID_COLUMNS := 8
const DESKTOP_ICON_ORDER := ["my_computer", "icq", "tictactoe", "about"]
const ROSTIK_PRESENCE_DELAY_MIN := 55.0
const ROSTIK_PRESENCE_DELAY_MAX := 150.0
const DESKTOP_DRAG_THRESHOLD := 5.0
const BIOS_BOOT_PRIORITIES := ["HDD", "FLOPPY", "ANTENNA"]

var _wallpaper: Control
var _icons: Control
var _desktop_context_menu: PopupMenu
var _desktop_context_icon_id := ""
var _desktop_icons_data: Dictionary = {}
var _desktop_icon_nodes: Dictionary = {}
var _desktop_layout: Dictionary = {}
var _selected_icon_id := ""
var _dragging_icon_id := ""
var _drag_start_mouse := Vector2.ZERO
var _drag_start_pos := Vector2.ZERO
var _dragging_icon_moved := false
var _desktop_layout_ready := false
var _window_layer: Control
var _taskbar                       # Taskbar instance (dynamic)
var _start_menu: Panel
var _notification_layer: Control
var _notifications: Array[Control] = []
var _ui_audio: AudioStreamPlayer
var _ui_sounds: Dictionary = {}
var _cursor_textures: Dictionary = {}
var _cursor_hotspots: Dictionary = {}
var _boot_overlay: ColorRect
var _bios_label: Label
var _bios_footer_label: Label
var _bios_command_line: LineEdit
var _bios_setup_panel: Panel
var _bios_setup_body: RichTextLabel
var _bios_boot_row: HBoxContainer
var _bios_tab_buttons: Dictionary = {}
var _bios_output_lines: Array[String] = []
var _bios_setup_open := false
var _bios_current_tab := "MAIN"
var _bios_boot_priority := "HDD"
var _splash: Control
var _splash_bar: Control
var _login: Control
var _flicker: ColorRect
var _windows: Dictionary = {}      # window_id (String) -> WindowFrame instance
var _file_store: FileStore
var _icq_app
var _icq_attention_timer: Timer
var _icq_attention_visible := false
var _rostik_chat
var _rostik_presence_timer: Timer
var _rostik_inbox: Array[String] = []
var _rostik_spoke_this_session := false
var _rostik_presence_retry_used := false
var _desktop_ready_ticks := 0
var _desktop_shell_visible := false


func _ready() -> void:
	# Top-left anchor (equal opposite anchors) so our explicit _fit_to_viewport()
	# size is respected and not overridden by the layout system.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_file_store = FileStoreScript.new()
	_file_store.name = "FileStore"
	add_child(_file_store)
	_connect_file_store()
	_load_desktop_layout()
	_load_bios_settings()
	_setup_ui_audio()
	_setup_custom_cursors()
	_build_wallpaper()
	_build_desktop_icons()

	_window_layer = Control.new()
	_window_layer.name = "WindowLayer"
	_window_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window_layer.z_index = 10
	_window_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window_layer)

	_build_taskbar()
	_build_start_menu()
	_build_notification_layer()
	_build_boot_overlay()   # above desktop
	_build_crt_overlay()    # topmost, click-through
	_bind_clock()
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_set_desktop_shell_visible(false)
	set_powered(false)


## A Control added to an already-sized SubViewport keeps its default 0x0 size
## (its anchors are not recomputed), so force-fit it to the viewport and keep it
## in sync when the resolution changes.
func _fit_to_viewport() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	if _start_menu != null:
		_start_menu.position = Vector2(4, size.y - TaskbarScript.HEIGHT - _start_menu.size.y)
	if _icons != null:
		if _desktop_viewport_ready():
			if not _desktop_layout_ready or _layout_has_overlaps(_ordered_desktop_icon_ids()):
				_desktop_layout_ready = true
				_apply_desktop_layout()
			else:
				_clamp_all_desktop_icons()
		_position_recycle_bin_icon()
	_clamp_all_windows()
	_layout_notifications()


func _set_desktop_shell_visible(visible: bool) -> void:
	_desktop_shell_visible = visible
	if _wallpaper != null:
		_wallpaper.visible = visible
	if _icons != null:
		_icons.visible = visible
	if _window_layer != null:
		_window_layer.visible = visible
	if _taskbar != null:
		_taskbar.visible = visible
	if _notification_layer != null:
		_notification_layer.visible = visible
	if not visible and _start_menu != null:
		_start_menu.visible = false


# --- Wallpaper + icons -------------------------------------------------------
func _build_wallpaper() -> void:
	_wallpaper = Control.new()
	_wallpaper.name = "Wallpaper"
	_wallpaper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wallpaper)

	var desktop_texture := load(WALLPAPER_PATH) as Texture2D
	if desktop_texture == null:
		var fallback := ColorRect.new()
		fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback.color = Color(0.25, 0.47, 0.86)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wallpaper.add_child(fallback)
		return

	var image := TextureRect.new()
	image.texture = desktop_texture
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper.add_child(image)


func _build_desktop_icons() -> void:
	_icons = Control.new()
	_icons.name = "DesktopIcons"
	_icons.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icons.z_index = 0
	_icons.mouse_filter = Control.MOUSE_FILTER_STOP
	_icons.gui_input.connect(_on_desktop_background_input)
	add_child(_icons)

	_build_desktop_context_menu()
	_register_desktop_icon("my_computer", "Мой компьютер", ICON_MY_COMPUTER, _open_explorer, _open_system_properties)
	_register_desktop_icon("icq", "Аська", ICON_ICQ, _open_icq)
	_register_desktop_icon("tictactoe", "Крестики-нолики", ICON_TICTACTOE, _open_tictactoe)
	_register_desktop_icon("about", "О системе", ICON_ABOUT_SYSTEM, _open_system_properties)
	_register_recycle_bin_icon()
	_sync_received_desktop_icons()
	_apply_desktop_layout()


func _register_desktop_icon(id: String, title: String, texture: Texture2D, open_callable: Callable, properties_callable := Callable(), path := "") -> void:
	_desktop_icons_data[id] = {
		"id": id,
		"title": title,
		"texture": texture,
		"open": open_callable,
		"properties": properties_callable,
		"path": path,
		"pinned": false,
	}
	if _icons != null:
		_add_desktop_icon_node(id)


func _add_desktop_icon_node(id: String) -> void:
	if _desktop_icon_nodes.has(id) or not _desktop_icons_data.has(id):
		return
	var data := _desktop_icons_data[id] as Dictionary
	var tile := Control.new()
	tile.name = "Icon_" + id.replace(":", "_").replace("/", "_")
	tile.size = DESKTOP_TILE_SIZE
	tile.custom_minimum_size = DESKTOP_TILE_SIZE
	tile.clip_contents = true
	tile.position = DESKTOP_GRID_ORIGIN
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_icons.add_child(tile)

	var hover := Panel.new()
	hover.set_anchors_preset(Control.PRESET_FULL_RECT)
	hover.visible = false
	hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover.add_theme_stylebox_override("panel", _desktop_icon_style(Color(0.45, 0.68, 1.0, 0.08), true))
	tile.add_child(hover)

	tile.mouse_entered.connect(func(): _set_desktop_icon_hover(id, true))
	tile.mouse_exited.connect(func(): _set_desktop_icon_hover(id, false))
	tile.gui_input.connect(func(event): _on_desktop_icon_input(event, id))

	var icon_slot := CenterContainer.new()
	icon_slot.position = Vector2(0, 4)
	icon_slot.size = Vector2(DESKTOP_TILE_SIZE.x, 66)
	icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(icon_slot)

	var icon := TextureRect.new()
	icon.texture = data.get("texture", null)
	icon.custom_minimum_size = DESKTOP_ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_slot.add_child(icon)

	var label_bg := Panel.new()
	label_bg.name = "LabelSelection"
	label_bg.position = Vector2(DESKTOP_LABEL_INSET, DESKTOP_LABEL_Y)
	label_bg.size = Vector2(DESKTOP_LABEL_WIDTH, DESKTOP_LABEL_COLLAPSED_HEIGHT)
	label_bg.visible = false
	label_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_bg.add_theme_stylebox_override("panel", _desktop_label_style())
	tile.add_child(label_bg)

	var label := Label.new()
	label.text = str(data.get("title", ""))
	label.position = Vector2(DESKTOP_LABEL_INSET, DESKTOP_LABEL_Y)
	label.size = Vector2(DESKTOP_LABEL_WIDTH, DESKTOP_LABEL_COLLAPSED_HEIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.max_lines_visible = 1
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", DESKTOP_LABEL_FONT_SIZE)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.70))
	label.add_theme_constant_override("outline_size", 1)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	tile.add_child(label)

	_desktop_icon_nodes[id] = {
		"tile": tile,
		"hover": hover,
		"icon": icon,
		"label_bg": label_bg,
		"label": label,
	}
	_update_desktop_icon_visual(id)
	_clamp_desktop_icon(id)


func _on_desktop_icon_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				_select_desktop_icon(id)
				_play_ui_sound("click")
				if mouse_event.double_click:
					_open_desktop_icon(id)
					return
				_dragging_icon_id = id
				_drag_start_mouse = _icons.get_local_mouse_position()
				_drag_start_pos = (_desktop_icon_nodes[id]["tile"] as Control).position
				_dragging_icon_moved = false
			else:
				if _dragging_icon_id == id and _dragging_icon_moved:
					var tile: Control = _desktop_icon_nodes[id]["tile"] as Control
					tile.position = _resolve_icon_position(id, tile.position)
					_save_desktop_layout()
				_dragging_icon_id = ""
		elif mouse_event.button_index == MOUSE_BUTTON_RIGHT and mouse_event.pressed:
			_select_desktop_icon(id)
			_play_ui_sound("click")
			_show_desktop_context_menu(id)
	elif event is InputEventMouseMotion and _dragging_icon_id == id:
		if _is_pinned_desktop_icon(id):
			return
		var current := _icons.get_local_mouse_position()
		var delta := current - _drag_start_mouse
		if not _dragging_icon_moved and delta.length() < DESKTOP_DRAG_THRESHOLD:
			return
		_dragging_icon_moved = true
		var tile: Control = _desktop_icon_nodes[id]["tile"] as Control
		tile.position = _clamp_icon_position(_drag_start_pos + delta)


func _on_desktop_background_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_select_desktop_icon("")
		elif mouse.button_index == MOUSE_BUTTON_RIGHT:
			_show_desktop_context_menu("")


func _build_desktop_context_menu() -> void:
	_desktop_context_menu = PopupMenu.new()
	_desktop_context_menu.name = "DesktopContextMenu"
	_desktop_context_menu.id_pressed.connect(_on_desktop_context_id_pressed)
	add_child(_desktop_context_menu)


func _rebuild_desktop_context_menu(id: String) -> void:
	if _desktop_context_menu == null:
		return
	_desktop_context_menu.clear()
	if id.is_empty():
		_desktop_context_menu.add_item("Обновить", 3)
		return
	_desktop_context_menu.add_item("Открыть", 1)
	if id == "recycle_bin":
		_desktop_context_menu.add_item("Очистить корзину", 4)
		var is_recycle_empty: bool = _file_store == null or _file_store.get_recycle_count() == 0
		_desktop_context_menu.set_item_disabled(_desktop_context_menu.get_item_index(4), is_recycle_empty)
	elif id.begins_with("file:"):
		_desktop_context_menu.add_item("Удалить", 5)
	_desktop_context_menu.add_item("Свойства", 2)
	_desktop_context_menu.add_separator()
	_desktop_context_menu.add_item("Обновить", 3)


func _show_desktop_context_menu(id: String) -> void:
	if _desktop_context_menu == null:
		return
	_desktop_context_icon_id = id
	_rebuild_desktop_context_menu(id)
	_desktop_context_menu.position = get_local_mouse_position()
	_desktop_context_menu.popup()


func _on_desktop_context_id_pressed(menu_id: int) -> void:
	match menu_id:
		1:
			_open_desktop_icon(_desktop_context_icon_id)
		2:
			_open_desktop_icon_properties(_desktop_context_icon_id)
		3:
			_refresh_desktop_icons()
		4:
			confirm_recycle_empty()
		5:
			_delete_desktop_file_icon(_desktop_context_icon_id)


func _select_desktop_icon(id: String) -> void:
	_selected_icon_id = id
	for icon_id in _desktop_icon_nodes.keys():
		_update_desktop_icon_visual(str(icon_id))


func _set_desktop_icon_hover(id: String, hovered: bool) -> void:
	if not _desktop_icon_nodes.has(id):
		return
	(_desktop_icon_nodes[id]["hover"] as Control).visible = hovered


func _update_desktop_icon_visual(id: String) -> void:
	if not _desktop_icon_nodes.has(id):
		return
	var nodes := _desktop_icon_nodes[id] as Dictionary
	var selected := id == _selected_icon_id
	var tile := nodes["tile"] as Control
	var label_bg := nodes["label_bg"] as Panel
	var label := nodes["label"] as Label
	var title := str(label.text)

	if selected:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = -1
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.clip_text = false
		var expanded_h := _desktop_label_text_height(title)
		label.size = Vector2(DESKTOP_LABEL_WIDTH, expanded_h)
		label_bg.size = Vector2(DESKTOP_LABEL_WIDTH, expanded_h)
		label_bg.visible = true
		var tile_h := maxf(DESKTOP_TILE_SIZE.y, DESKTOP_LABEL_Y + expanded_h + 4)
		tile.size.y = tile_h
		tile.custom_minimum_size.y = tile_h
		tile.clip_contents = true
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.0))
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.max_lines_visible = 1
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.size = Vector2(DESKTOP_LABEL_WIDTH, DESKTOP_LABEL_COLLAPSED_HEIGHT)
		label_bg.visible = false
		tile.size.y = DESKTOP_TILE_SIZE.y
		tile.custom_minimum_size.y = DESKTOP_TILE_SIZE.y
		tile.clip_contents = true
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.70))


func _desktop_label_text_height(text: String) -> float:
	var font := ThemeDB.fallback_font
	var size := font.get_multiline_string_size(
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		DESKTOP_LABEL_WIDTH,
		DESKTOP_LABEL_FONT_SIZE,
		-1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	)
	return maxf(DESKTOP_LABEL_COLLAPSED_HEIGHT, ceilf(size.y + 2.0))


func _open_desktop_icon(id: String) -> void:
	if id.is_empty() or not _desktop_icons_data.has(id):
		return
	_select_desktop_icon("")
	_play_ui_sound("open")
	var cb: Callable = _desktop_icons_data[id].get("open", Callable())
	if cb.is_valid():
		cb.call()


func _open_desktop_icon_properties(id: String) -> void:
	if id.is_empty() or not _desktop_icons_data.has(id):
		return
	var cb: Callable = _desktop_icons_data[id].get("properties", Callable())
	if cb.is_valid():
		cb.call()
		return
	var title := str(_desktop_icons_data[id].get("title", "Файл"))
	var body := "Тип: ярлык Shindows XP\nИмя: " + title
	var path := str(_desktop_icons_data[id].get("path", ""))
	if not path.is_empty():
		body += "\nПуть: " + path.replace("/", "\\")
	_open_text_window("properties:" + id, "Свойства: " + title, body, Vector2(360, 190), null)


func _refresh_desktop_icons() -> void:
	_sync_received_desktop_icons()
	_apply_desktop_layout()
	_select_desktop_icon("")
	_play_ui_sound("click")


func _icons_per_column() -> int:
	var usable_h := size.y - TaskbarScript.HEIGHT - DESKTOP_GRID_ORIGIN.y
	if usable_h <= DESKTOP_TILE_SIZE.y:
		return 1
	return maxi(1, int(floor((usable_h - DESKTOP_TILE_SIZE.y) / DESKTOP_GRID_STEP.y)) + 1)


func _desktop_viewport_ready() -> bool:
	return size.x >= DESKTOP_TILE_SIZE.x + 24.0 and size.y >= TaskbarScript.HEIGHT + DESKTOP_TILE_SIZE.y + 24.0


func _layout_missing_icons(ordered: Array[String]) -> bool:
	for id in ordered:
		if _is_pinned_desktop_icon(id):
			continue
		if not _desktop_layout.has(id):
			return true
	return false


func _layout_has_overlaps(ordered: Array[String]) -> bool:
	var positions: Array[Vector2] = []
	for id in ordered:
		if _is_pinned_desktop_icon(id):
			continue
		if not _desktop_layout.has(id):
			continue
		var pos: Vector2 = _desktop_layout[id]
		for existing in positions:
			if existing.distance_to(pos) < 8.0:
				return true
		positions.append(pos)
	return false


func _ordered_desktop_icon_ids() -> Array[String]:
	var ordered: Array[String] = []
	for id in DESKTOP_ICON_ORDER:
		if _desktop_icon_nodes.has(id):
			ordered.append(id)
	var extras: Array[String] = []
	for id in _desktop_icon_nodes.keys():
		var sid := str(id)
		if sid == "recycle_bin" or sid in ordered:
			continue
		extras.append(sid)
	extras.sort()
	ordered.append_array(extras)
	return ordered


func _is_pinned_desktop_icon(id: String) -> bool:
	return _desktop_icons_data.has(id) and bool(_desktop_icons_data[id].get("pinned", false))


func _default_icon_position(index: int) -> Vector2:
	var per_col := _icons_per_column()
	var col := index / per_col
	var row := index % per_col
	return DESKTOP_GRID_ORIGIN + Vector2(col * DESKTOP_GRID_STEP.x, row * DESKTOP_GRID_STEP.y)


func _assign_default_desktop_layout(ordered: Array[String]) -> void:
	_desktop_layout.clear()
	var slot := 0
	for id in ordered:
		if _is_pinned_desktop_icon(id):
			continue
		var pos := _default_icon_position(slot)
		(_desktop_icon_nodes[id]["tile"] as Control).position = pos
		_desktop_layout[id] = pos
		slot += 1


func _assign_missing_icon_slots(ordered: Array[String]) -> void:
	for i in ordered.size():
		var id := ordered[i]
		if _is_pinned_desktop_icon(id):
			continue
		if _desktop_layout.has(id):
			continue
		var pos := _find_free_icon_slot(id)
		if _icon_slot_taken(pos, id):
			pos = _default_icon_position(i)
		(_desktop_icon_nodes[id]["tile"] as Control).position = pos
		_desktop_layout[id] = pos


func _apply_desktop_layout() -> void:
	var ordered := _ordered_desktop_icon_ids()
	if ordered.is_empty():
		_position_recycle_bin_icon()
		return
	if not _desktop_viewport_ready():
		return
	if _layout_has_overlaps(ordered):
		_assign_default_desktop_layout(ordered)
	elif _layout_missing_icons(ordered):
		_assign_missing_icon_slots(ordered)
	elif _desktop_layout.is_empty():
		_assign_default_desktop_layout(ordered)
	for id in ordered:
		if _is_pinned_desktop_icon(id):
			continue
		var tile: Control = _desktop_icon_nodes[id]["tile"] as Control
		var pos := _clamp_icon_position(_snap_icon_position(_desktop_layout[id]))
		if _icon_slot_taken(pos, id):
			pos = _find_free_icon_slot(id)
		tile.position = pos
		_desktop_layout[id] = pos
	_save_desktop_layout()
	_position_recycle_bin_icon()


func _resolve_icon_position(id: String, pos: Vector2) -> Vector2:
	var snapped := _snap_icon_position(pos)
	if not _icon_slot_taken(snapped, id):
		return snapped
	return _find_free_icon_slot(id)


func _snap_icon_position(pos: Vector2) -> Vector2:
	var local := pos - DESKTOP_GRID_ORIGIN
	var col := clampi(int(round(local.x / DESKTOP_GRID_STEP.x)), 0, DESKTOP_GRID_COLUMNS - 1)
	var row := maxi(0, int(round(local.y / DESKTOP_GRID_STEP.y)))
	return DESKTOP_GRID_ORIGIN + Vector2(col * DESKTOP_GRID_STEP.x, row * DESKTOP_GRID_STEP.y)


func _icon_slot_taken(pos: Vector2, ignore_id := "") -> bool:
	for icon_id in _desktop_icon_nodes.keys():
		if str(icon_id) == ignore_id:
			continue
		if _is_pinned_desktop_icon(str(icon_id)):
			continue
		var tile: Control = _desktop_icon_nodes[icon_id]["tile"] as Control
		if tile.position.distance_to(pos) < 8.0:
			return true
	return false


func _find_free_icon_slot(ignore_id := "") -> Vector2:
	var per_col := _icons_per_column()
	for col in range(DESKTOP_GRID_COLUMNS):
		for row in range(per_col):
			var pos := DESKTOP_GRID_ORIGIN + Vector2(col * DESKTOP_GRID_STEP.x, row * DESKTOP_GRID_STEP.y)
			if _clamp_icon_position(pos) != pos:
				continue
			if not _icon_slot_taken(pos, ignore_id):
				return pos
	return DESKTOP_GRID_ORIGIN


func _clamp_icon_position(pos: Vector2) -> Vector2:
	if not _desktop_viewport_ready():
		return pos
	var max_x := maxf(0.0, size.x - DESKTOP_TILE_SIZE.x)
	var max_y := maxf(0.0, size.y - TaskbarScript.HEIGHT - DESKTOP_TILE_SIZE.y)
	return Vector2(clampf(pos.x, 0.0, max_x), clampf(pos.y, 0.0, max_y))


func _clamp_desktop_icon(id: String) -> void:
	if not _desktop_icon_nodes.has(id):
		return
	if _is_pinned_desktop_icon(id):
		_position_recycle_bin_icon()
		return
	var tile: Control = _desktop_icon_nodes[id]["tile"] as Control
	tile.position = _clamp_icon_position(_snap_icon_position(tile.position))


func _clamp_all_desktop_icons() -> void:
	for id in _desktop_icon_nodes.keys():
		_clamp_desktop_icon(str(id))


func _desktop_icon_style(color: Color, outlined := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	if outlined:
		style.border_color = Color(0.72, 0.84, 1.0, 0.55)
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
	return style


func _desktop_label_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.26, 0.78, 0.92)
	style.border_color = Color(0.76, 0.86, 1.0, 0.42)
	style.set_border_width_all(1)
	return style


func _connect_file_store() -> void:
	if _file_store == null:
		return
	if _file_store.has_signal("file_added"):
		_file_store.connect("file_added", Callable(self, "_on_file_added"))
	if _file_store.has_signal("secret_unlocked"):
		_file_store.connect("secret_unlocked", Callable(self, "_on_secret_unlocked"))
	if _file_store.has_signal("recycle_changed"):
		_file_store.connect("recycle_changed", Callable(self, "_on_recycle_changed"))


func _sync_received_desktop_icons() -> void:
	if _file_store == null or not _file_store.has_method("list_items"):
		return
	for item in _file_store.list_items("c", "c:/received"):
		var name := str(item.get("name", ""))
		if not name.is_empty():
			_add_file_desktop_icon(name, str(item.get("path", "")))
	if _file_store.has_method("is_secret_unlocked") and _file_store.is_secret_unlocked():
		_add_secret_desktop_icon()


func _on_file_added(name: String) -> void:
	_add_file_desktop_icon(name, "c:/received/" + name.to_lower())


func _on_secret_unlocked() -> void:
	_add_secret_desktop_icon()
	_show_notification("Секретная папка", "появилась на диске C:", "folder", {"path": "c:/secret"})


func _add_file_desktop_icon(name: String, path: String) -> void:
	var id := "file:" + name.to_lower()
	if _desktop_icons_data.has(id):
		return
	var title := name
	_register_desktop_icon(id, title, _load_png_texture(ICON_FILE_TXT_PATH), func(): open_notepad_file(path), Callable(), path)
	_apply_desktop_layout()


func _add_secret_desktop_icon() -> void:
	if _desktop_icons_data.has("secret_folder"):
		return
	_register_desktop_icon("secret_folder", "Секретная папка", _load_png_texture(ICON_FOLDER_PATH), _open_explorer, Callable(), "c:/secret")
	_apply_desktop_layout()


func _register_recycle_bin_icon() -> void:
	_register_desktop_icon(
		"recycle_bin",
		"Корзина",
		_recycle_bin_icon_texture(),
		_open_recycle_bin,
		_open_recycle_bin_properties,
		"recycle:/"
	)
	_desktop_icons_data["recycle_bin"]["pinned"] = true
	_position_recycle_bin_icon()


func _recycle_bin_corner_position() -> Vector2:
	return Vector2(
		maxf(12.0, size.x - DESKTOP_TILE_SIZE.x - 12),
		maxf(12.0, size.y - TaskbarScript.HEIGHT - DESKTOP_TILE_SIZE.y - 8)
	)


func _position_recycle_bin_icon() -> void:
	if not _desktop_icon_nodes.has("recycle_bin"):
		return
	var tile: Control = _desktop_icon_nodes["recycle_bin"]["tile"] as Control
	tile.position = _recycle_bin_corner_position()


func _recycle_bin_icon_texture() -> Texture2D:
	var path: String = ICON_RECYCLE_FULL_PATH if _file_store != null and _file_store.get_recycle_count() > 0 else ICON_RECYCLE_EMPTY_PATH
	return _load_png_texture(path)


func _update_recycle_bin_icon() -> void:
	if not _desktop_icons_data.has("recycle_bin"):
		return
	var tex := _recycle_bin_icon_texture()
	_desktop_icons_data["recycle_bin"]["texture"] = tex
	if not _desktop_icon_nodes.has("recycle_bin"):
		return
	var nodes := _desktop_icon_nodes["recycle_bin"] as Dictionary
	var icon := nodes.get("icon") as TextureRect
	if icon != null:
		icon.texture = tex
	_position_recycle_bin_icon()


func _on_recycle_changed() -> void:
	_update_recycle_bin_icon()


func _open_recycle_bin() -> void:
	if _windows.has("recycle_bin"):
		var existing = _windows["recycle_bin"]
		existing.visible = true
		_focus_window(existing)
		return
	var app = RecycleBinAppScript.new()
	app.setup(_file_store, self)
	open_window("recycle_bin", "Корзина", Vector2(500, 360), _recycle_bin_icon_texture(), app)


func _open_recycle_bin_properties() -> void:
	var count: int = 0 if _file_store == null else _file_store.get_recycle_count()
	var body := "Тип: системная корзина Shindows XP\nОбъектов: %d\nРасположение: рабочий стол" % count
	_open_text_window("properties:recycle_bin", "Свойства: Корзина", body, Vector2(360, 190), _recycle_bin_icon_texture())


func confirm_recycle_empty() -> void:
	if _file_store == null or _file_store.get_recycle_count() == 0:
		return
	var count: int = _file_store.get_recycle_count()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "Удалить %d объект(ов) из корзины навсегда?" % count
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var yes := Button.new()
	yes.text = "Да"
	yes.focus_mode = Control.FOCUS_NONE
	yes.pressed.connect(func():
		_file_store.empty_recycle_bin()
		_play_ui_sound("close")
		if _windows.has("recycle_empty_confirm"):
			_on_window_close(_windows["recycle_empty_confirm"]))
	row.add_child(yes)
	var no := Button.new()
	no.text = "Нет"
	no.focus_mode = Control.FOCUS_NONE
	no.pressed.connect(func():
		if _windows.has("recycle_empty_confirm"):
			_on_window_close(_windows["recycle_empty_confirm"]))
	row.add_child(no)
	box.add_child(row)
	open_window("recycle_empty_confirm", "Очистка корзины", Vector2(360, 160), _recycle_bin_icon_texture(), box)


func open_recycle_item(recycle_id: String) -> void:
	if _file_store == null:
		return
	open_notepad_file("recycle:/" + recycle_id)


func _delete_desktop_file_icon(id: String) -> void:
	if not id.begins_with("file:") or not _desktop_icons_data.has(id):
		return
	var path := str(_desktop_icons_data[id].get("path", ""))
	if _file_store == null or not _file_store.trash_received_file(path):
		show_xp_error("Не удалось переместить файл в корзину.")
		return
	_remove_desktop_icon_node(id)
	_select_desktop_icon("")
	_play_ui_sound("close")
	_show_notification("Корзина", "Файл перемещён в корзину", "recycle", {})


func _remove_desktop_icon_node(id: String) -> void:
	if not _desktop_icon_nodes.has(id):
		return
	(_desktop_icon_nodes[id]["tile"] as Control).queue_free()
	_desktop_icon_nodes.erase(id)
	_desktop_icons_data.erase(id)
	if _desktop_layout.has(id):
		_desktop_layout.erase(id)
	_save_desktop_layout()


func _load_desktop_layout() -> void:
	_desktop_layout.clear()
	var cfg := ConfigFile.new()
	if cfg.load(DESKTOP_LAYOUT_PATH) != OK:
		return
	var version := int(cfg.get_value("meta", "version", 0))
	if version < DESKTOP_LAYOUT_VERSION:
		return
	for key in cfg.get_section_keys("icons"):
		var value: Variant = cfg.get_value("icons", key)
		if value is Vector2:
			_desktop_layout[str(key)] = value


func _save_desktop_layout() -> void:
	if not _desktop_viewport_ready():
		return
	if _layout_has_overlaps(_ordered_desktop_icon_ids()):
		return
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", DESKTOP_LAYOUT_VERSION)
	for id in _desktop_icon_nodes.keys():
		if _is_pinned_desktop_icon(str(id)):
			continue
		var nodes := _desktop_icon_nodes[id] as Dictionary
		if nodes.has("tile"):
			cfg.set_value("icons", str(id), (nodes["tile"] as Control).position)
	cfg.save(DESKTOP_LAYOUT_PATH)


func _open_text_window(id: String, title: String, text: String, win_size := Vector2(360, 220), icon: Texture2D = null) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	open_window(id, title, win_size, icon, label)


func show_xp_error(text: String) -> void:
	_play_ui_sound("error")
	_open_text_window("error:%d" % Time.get_ticks_msec(), "Ошибка", text, Vector2(390, 170), null)


# --- Taskbar + Start menu ----------------------------------------------------
func _build_taskbar() -> void:
	_taskbar = TaskbarScript.new()
	_taskbar.name = "Taskbar"
	_taskbar.z_index = 20
	add_child(_taskbar)
	_taskbar.start_pressed.connect(_on_start_pressed)
	_taskbar.window_button_pressed.connect(_on_taskbar_window_pressed)
	_taskbar.tray_button_pressed.connect(_on_tray_button_pressed)
	_taskbar.add_tray_button("icq", "", ICON_ICQ)

	_icq_attention_timer = Timer.new()
	_icq_attention_timer.name = "IcqAttentionTimer"
	_icq_attention_timer.wait_time = 0.45
	_icq_attention_timer.timeout.connect(_on_icq_attention_timer_timeout)
	add_child(_icq_attention_timer)


func _build_start_menu() -> void:
	_start_menu = Panel.new()
	_start_menu.name = "StartMenu"
	_start_menu.size = Vector2(248, 236)
	var vp := get_viewport_rect().size
	_start_menu.position = Vector2(4, vp.y - TaskbarScript.HEIGHT - _start_menu.size.y)
	_start_menu.visible = false
	_start_menu.add_theme_stylebox_override("panel", _start_menu_panel_style())
	add_child(_start_menu)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 1
	root.offset_top = 1
	root.offset_right = -1
	root.offset_bottom = -1
	root.add_theme_constant_override("separation", 0)
	_start_menu.add_child(root)

	var sidebar := Panel.new()
	sidebar.custom_minimum_size = Vector2(54, 0)
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_stylebox_override("panel", _start_menu_sidebar_style())
	root.add_child(sidebar)

	var sidebar_label := Label.new()
	sidebar_label.text = "XP"
	sidebar_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sidebar_label.offset_left = 8
	sidebar_label.offset_right = -8
	sidebar_label.offset_bottom = -10
	sidebar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_label.add_theme_color_override("font_color", Color(1, 1, 1))
	sidebar_label.add_theme_font_size_override("font_size", 22)
	sidebar.add_child(sidebar_label)

	var menu_area := Panel.new()
	menu_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_area.add_theme_stylebox_override("panel", _start_menu_body_style())
	root.add_child(menu_area)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 6
	vb.offset_top = 6
	vb.offset_right = -6
	vb.offset_bottom = -6
	vb.add_theme_constant_override("separation", 2)
	menu_area.add_child(vb)

	_add_start_button(vb, "Мой компьютер", _open_explorer, ICON_MY_COMPUTER)
	_add_start_button(vb, "Аська", _open_icq, ICON_ICQ)
	_add_start_button(vb, "Крестики-нолики", _open_tictactoe, ICON_TICTACTOE)
	_add_start_button(vb, "О системе Shindows XP", _open_system_properties, ICON_ABOUT_SYSTEM)


func _start_menu_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.95, 0.97)
	style.border_color = Color(0.08, 0.28, 0.72)
	style.set_border_width_all(2)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	return style


func _start_menu_sidebar_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.28, 0.78)
	style.border_color = Color(0.02, 0.18, 0.58)
	style.border_width_right = 1
	return style


func _start_menu_body_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.97, 0.99)
	return style


func _start_menu_item_style(hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.42, 0.92, 0.0) if not hovered else Color(0.18, 0.42, 0.92, 0.92)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _scaled_menu_icon(texture: Texture2D) -> Texture2D:
	if texture == null:
		return texture
	var image := texture.get_image()
	if image == null or image.is_empty():
		return texture
	const MAX_SIZE := 24
	var size := Vector2i(image.get_width(), image.get_height())
	if size.x <= MAX_SIZE and size.y <= MAX_SIZE:
		return texture
	var target := size
	if target.x >= target.y:
		target = Vector2i(MAX_SIZE, maxi(1, int(round(float(MAX_SIZE) * float(size.y) / float(size.x)))))
	else:
		target = Vector2i(maxi(1, int(round(float(MAX_SIZE) * float(size.x) / float(size.y)))), MAX_SIZE)
	var copy := image.duplicate()
	copy.resize(target.x, target.y, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(copy)


func _add_start_button(container: Container, title: String, pressed: Callable, icon: Texture2D = null) -> void:
	var button := Button.new()
	button.text = title
	button.icon = _scaled_menu_icon(icon)
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_stylebox_override("normal", _start_menu_item_style(false))
	button.add_theme_stylebox_override("hover", _start_menu_item_style(true))
	button.add_theme_stylebox_override("pressed", _start_menu_item_style(true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Color(0.05, 0.05, 0.08))
	button.pressed.connect(func():
		_play_ui_sound("click")
		_start_menu.visible = false
		pressed.call())
	container.add_child(button)


func _on_start_pressed() -> void:
	_play_ui_sound("click")
	_start_menu.visible = not _start_menu.visible
	if _start_menu.visible:
		_start_menu.move_to_front()


# --- Window manager ----------------------------------------------------------
func open_window(id: String, title: String, win_size: Vector2, icon: Texture2D, content: Control):
	if _windows.has(id):
		var existing = _windows[id]
		existing.visible = true
		_focus_window(existing)
		return existing
	var frame = WindowFrameScript.new()
	frame.setup(id, title, win_size, icon)
	frame.add_content(content)
	frame.position = Vector2(140 + _windows.size() * 28, 90 + _windows.size() * 28)
	_window_layer.add_child(frame)
	_windows[id] = frame
	frame.close_requested.connect(_on_window_close)
	frame.minimize_requested.connect(_on_window_minimize)
	frame.focus_requested.connect(_focus_window)
	frame.clamp_to_desktop(_desktop_window_bounds())
	_taskbar.add_window_button(id, title, icon)
	_focus_window(frame)
	_play_ui_sound("open")
	return frame


func _focus_window(frame) -> void:
	_select_desktop_icon("")
	frame.move_to_front()
	for id in _windows.keys():
		var other = _windows[id]
		if other != null and other.has_method("set_active_visual"):
			other.set_active_visual(other == frame)
	_taskbar.set_active(frame.window_id)
	_sync_window_activity()
	if frame.window_id == "icq":
		_set_icq_attention(false)


func _on_window_close(frame) -> void:
	_play_ui_sound("close")
	if frame.has_method("set_active_visual"):
		frame.set_active_visual(false)
	_taskbar.remove_window_button(frame.window_id)
	_windows.erase(frame.window_id)
	if frame.window_id == "icq":
		_icq_app = null
		_set_icq_attention(false)
	frame.queue_free()
	_sync_window_activity()


func _on_window_minimize(frame) -> void:
	_play_ui_sound("click")
	frame.visible = false
	if frame.has_method("set_active_visual"):
		frame.set_active_visual(false)
	_taskbar.set_active("")
	_sync_window_activity()


func _on_taskbar_window_pressed(window_id: String) -> void:
	_play_ui_sound("click")
	if not _windows.has(window_id):
		return
	var frame = _windows[window_id]
	if frame.visible and frame == _topmost_window():
		frame.visible = false
		_taskbar.set_active("")
	else:
		frame.visible = true
		_focus_window(frame)


func _desktop_window_bounds() -> Rect2:
	return Rect2(global_position, Vector2(size.x, maxf(0.0, size.y - TaskbarScript.HEIGHT)))


func _clamp_all_windows() -> void:
	for id in _windows.keys():
		var frame = _windows[id]
		if frame != null and frame.has_method("clamp_to_desktop"):
			frame.clamp_to_desktop(_desktop_window_bounds())


func _topmost_window():
	var top = null
	for child in _window_layer.get_children():
		if child.visible:
			top = child
	return top


func _sync_window_activity() -> void:
	if _icq_app == null or not _icq_app.has_method("set_window_active"):
		return
	var top = _topmost_window()
	var active: bool = top != null and top.window_id == "icq"
	_icq_app.set_window_active(active)


# --- About window (placeholder app to test windowing) ------------------------
func _open_about() -> void:
	_open_system_properties()


func _open_system_properties() -> void:
	var uptime_seconds := 0
	if _desktop_ready_ticks > 0:
		uptime_seconds = int((Time.get_ticks_msec() - _desktop_ready_ticks) / 1000)
	var minutes := int(uptime_seconds / 60)
	var seconds := uptime_seconds % 60
	var text := "Shindows XP\nbuild 2600.room45\n\nCPU: Intel 486DX2 @ 66 MHz\nRAM: 8192K + 640K base\nUptime: %02d:%02d\nBoot priority: %s\n\nВыдуманная система для комнаты 45." % [
		minutes,
		seconds,
		_bios_boot_priority,
	]
	_open_text_window("about", "Свойства системы", text, Vector2(410, 260), ICON_ABOUT_SYSTEM)


# --- Apps ---------------------------------------------------------------------
func _open_icq() -> void:
	if _windows.has("icq"):
		var existing = _windows["icq"]
		existing.visible = true
		_focus_window(existing)
		if _icq_app != null and _icq_app.has_method("grab_input_focus"):
			_icq_app.grab_input_focus()
		if _icq_app != null and not _rostik_inbox.is_empty():
			_icq_app.display_inbox(_rostik_inbox.duplicate())
			_rostik_inbox.clear()
			_set_icq_attention(false)
		return

	_ensure_rostik_chat()
	var app = IcqAppScript.new()
	app.setup(_file_store)
	app.use_shared_chat(_rostik_chat)
	app.world_event.connect(_on_app_world_event)
	app.attention.connect(_on_icq_attention)
	app.notification_requested.connect(_on_app_notification_requested)
	_icq_app = app
	open_window("icq", "Аська - Ростик", Vector2(540, 430), ICON_ICQ, app)
	if not _rostik_inbox.is_empty():
		app.display_inbox(_rostik_inbox.duplicate())
		_rostik_inbox.clear()
		_set_icq_attention(false)
	app.call_deferred("grab_input_focus")


func _open_tictactoe() -> void:
	if _windows.has("tictactoe"):
		var existing = _windows["tictactoe"]
		existing.visible = true
		_focus_window(existing)
		return

	var app = TicTacToeAppScript.new()
	open_window("tictactoe", "Крестики-нолики", Vector2(310, 440), ICON_TICTACTOE, app)


func _open_explorer() -> void:
	if _windows.has("explorer"):
		var existing = _windows["explorer"]
		existing.visible = true
		_focus_window(existing)
		return

	var app = ExplorerAppScript.new()
	app.setup(_file_store, self)
	app.open_file_requested.connect(open_notepad_file)
	open_window("explorer", "Мой компьютер", Vector2(560, 380), ICON_MY_COMPUTER, app)


func open_notepad_file(name: String) -> void:
	if _file_store != null and _file_store.has_method("get_item"):
		var item: Dictionary = _file_store.get_item(name)
		if item.is_empty():
			show_xp_error("Файл не найден: " + name)
			return
		if bool(item.get("locked", false)):
			show_xp_error(str(item.get("error", "Файл занят неизвестным процессом.")))
			return
	var window_id := "notepad:" + name.to_lower()
	if _windows.has(window_id):
		var existing = _windows[window_id]
		existing.visible = true
		_focus_window(existing)
		return

	var app = NotepadAppScript.new()
	app.setup(_file_store)
	app.open_file(name)
	app.title_changed.connect(func(title):
		if _windows.has(window_id):
			_windows[window_id].set_title(title))
	open_window(window_id, app.get_window_title(), Vector2(520, 360), null, app)


func _on_tray_button_pressed(tray_id: String) -> void:
	_play_ui_sound("click")
	if tray_id == "icq":
		_open_icq()


func _on_app_world_event(name: String) -> void:
	var clean := name.strip_edges().to_lower()
	if clean in ["secret", "secret_folder", "штаб"]:
		if _file_store != null and _file_store.has_method("unlock_secret_folder"):
			_file_store.unlock_secret_folder()
	world_event.emit(clean)


func _on_app_notification_requested(title: String, body: String, kind: String, payload: Dictionary) -> void:
	_show_notification(title, body, kind, payload)


func _on_icq_attention() -> void:
	var frame = _windows.get("icq", null)
	if frame != null and frame.visible and frame == _topmost_window():
		return
	_set_icq_attention(true)
	_play_ui_sound("uh_oh")


func _set_icq_attention(active: bool) -> void:
	if _taskbar == null:
		return
	if not active:
		_icq_attention_visible = false
		_taskbar.set_tray_attention("icq", false)
		if _icq_attention_timer != null:
			_icq_attention_timer.stop()
		return
	if _icq_attention_timer != null and _icq_attention_timer.is_stopped():
		_icq_attention_timer.start()
	_icq_attention_visible = true
	_taskbar.set_tray_attention("icq", true)


func _on_icq_attention_timer_timeout() -> void:
	_icq_attention_visible = not _icq_attention_visible
	if _taskbar != null:
		_taskbar.set_tray_attention("icq", _icq_attention_visible)


# --- Notifications / UI sound / cursor ---------------------------------------
func _build_notification_layer() -> void:
	_notification_layer = Control.new()
	_notification_layer.name = "Notifications"
	_notification_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_notification_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notification_layer)


func _show_notification(title: String, body: String, kind := "info", payload := {}) -> void:
	if _notification_layer == null:
		return
	_play_ui_sound("notify")
	var note := Panel.new()
	note.custom_minimum_size = Vector2(280, 78)
	note.size = Vector2(280, 78)
	note.mouse_filter = Control.MOUSE_FILTER_STOP
	note.add_theme_stylebox_override("panel", _notification_style())
	note.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_notification_clicked(kind, payload)
			note.queue_free())
	_notification_layer.add_child(note)
	_notifications.append(note)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(margin)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)

	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_color_override("font_color", Color(0.02, 0.08, 0.36))
	title_label.add_theme_font_size_override("font_size", 15)
	box.add_child(title_label)

	var body_label := Label.new()
	body_label.text = body
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	box.add_child(body_label)

	_layout_notifications()
	_auto_close_notification(note, 4.8)


func _on_notification_clicked(kind: String, payload: Dictionary) -> void:
	_play_ui_sound("click")
	if kind == "icq":
		_open_icq()
	elif kind == "file":
		open_notepad_file(str(payload.get("path", "")))
	elif kind == "folder":
		_open_explorer()


func _auto_close_notification(note: Control, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(note):
		_notifications.erase(note)
		note.queue_free()
		_layout_notifications()


func _layout_notifications() -> void:
	var alive: Array[Control] = []
	for note in _notifications:
		if is_instance_valid(note):
			alive.append(note)
	_notifications = alive
	var x := size.x - 294
	var y := size.y - TaskbarScript.HEIGHT - 88
	for note in _notifications:
		note.position = Vector2(x, y)
		y -= 86


func _notification_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.97, 0.88, 0.96)
	style.border_color = Color(0.15, 0.30, 0.72)
	style.set_border_width_all(2)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style


func _setup_ui_audio() -> void:
	_ui_audio = AudioStreamPlayer.new()
	_ui_audio.name = "UiAudio"
	_ui_audio.volume_db = -10.0
	add_child(_ui_audio)
	for key in UI_SOUND_PATHS.keys():
		_ui_sounds[key] = load(str(UI_SOUND_PATHS[key]))


func _play_ui_sound(name: String) -> void:
	if _ui_audio == null:
		return
	var stream := _ui_sounds.get(name, null) as AudioStream
	if stream == null:
		return
	_ui_audio.stop()
	_ui_audio.stream = stream
	_ui_audio.play()


func _setup_custom_cursors() -> void:
	_register_cursor("arrow", CURSOR_ARROW_PATH)
	_register_cursor("hand", CURSOR_HAND_PATH)
	_register_cursor("ibeam", CURSOR_IBEAM_PATH)


func _register_cursor(id: String, path: String) -> void:
	var hotspot: Vector2 = CURSOR_HOTSPOTS.get(id, Vector2.ZERO)
	var scale := ARROW_CURSOR_SCALE if id == "arrow" else CURSOR_SCALE
	var loaded := _load_cursor_texture(path, hotspot, scale)
	_cursor_textures[id] = loaded.get("texture")
	_cursor_hotspots[id] = loaded.get("hotspot", hotspot)


func _load_cursor_texture(path: String, hotspot: Vector2, scale: float = CURSOR_SCALE) -> Dictionary:
	var image := Image.new()
	if image.load(path) != OK:
		push_warning("DesktopOS: failed to load cursor at %s." % path)
		return {"texture": null, "hotspot": hotspot}
	if absf(scale - 1.0) > 0.01:
		var new_w := maxi(1, int(round(float(image.get_width()) * scale)))
		var new_h := maxi(1, int(round(float(image.get_height()) * scale)))
		image.resize(new_w, new_h, Image.INTERPOLATE_NEAREST)
		hotspot *= scale
	return {
		"texture": ImageTexture.create_from_image(image),
		"hotspot": hotspot,
	}


func set_screen_active(active: bool) -> void:
	if active:
		Input.set_custom_mouse_cursor(
			_cursor_textures.get("arrow", null),
			Input.CURSOR_ARROW,
			_cursor_hotspots.get("arrow", Vector2.ZERO)
		)
		Input.set_custom_mouse_cursor(
			_cursor_textures.get("hand", null),
			Input.CURSOR_POINTING_HAND,
			_cursor_hotspots.get("hand", Vector2(12, 2))
		)
		Input.set_custom_mouse_cursor(
			_cursor_textures.get("ibeam", null),
			Input.CURSOR_IBEAM,
			_cursor_hotspots.get("ibeam", Vector2(24, 4))
		)
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_IBEAM)


# --- Clock -------------------------------------------------------------------
func _bind_clock() -> void:
	GameClock.minute_changed.connect(_on_minute_changed)
	_on_minute_changed()


func _on_minute_changed() -> void:
	_taskbar.set_clock(GameClock.date_string(), GameClock.time_string(false))


# --- Boot / login ------------------------------------------------------------
func _build_boot_overlay() -> void:
	_boot_overlay = ColorRect.new()
	_boot_overlay.name = "BootOverlay"
	_boot_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_overlay.z_index = 30
	_boot_overlay.color = Color(0, 0, 0, 1)
	_boot_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_boot_overlay)

	_bios_label = Label.new()
	_bios_label.name = "BiosOutput"
	_bios_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bios_label.offset_left = 58
	_bios_label.offset_top = 46
	_bios_label.offset_right = -58
	_bios_label.offset_bottom = -86
	_bios_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bios_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_bios_label.add_theme_font_override("font", LoginFont)
	_bios_label.add_theme_color_override("font_color", Color(0.72, 1.0, 0.72))
	_bios_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_bios_label.add_theme_constant_override("outline_size", 2)
	_bios_label.add_theme_font_size_override("font_size", 34)
	_boot_overlay.add_child(_bios_label)

	_bios_footer_label = Label.new()
	_bios_footer_label.name = "BiosFooter"
	_bios_footer_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bios_footer_label.offset_left = 58
	_bios_footer_label.offset_right = -58
	_bios_footer_label.offset_top = -68
	_bios_footer_label.offset_bottom = -20
	_bios_footer_label.add_theme_font_override("font", LoginFont)
	_bios_footer_label.add_theme_font_size_override("font_size", 24)
	_bios_footer_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.78))
	_bios_footer_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_bios_footer_label.add_theme_constant_override("outline_size", 2)
	_bios_footer_label.text = "Press F1 to enter SETUP / developer console"
	_boot_overlay.add_child(_bios_footer_label)

	_bios_command_line = LineEdit.new()
	_bios_command_line.name = "BiosCommandLine"
	_bios_command_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bios_command_line.offset_left = 58
	_bios_command_line.offset_right = -58
	_bios_command_line.offset_top = -58
	_bios_command_line.offset_bottom = -18
	_bios_command_line.placeholder_text = "/help"
	_bios_command_line.visible = false
	_bios_command_line.add_theme_font_override("font", LoginFont)
	_bios_command_line.add_theme_font_size_override("font_size", 26)
	_bios_command_line.text_submitted.connect(_on_bios_command_submitted)
	_boot_overlay.add_child(_bios_command_line)

	_build_bios_setup_panel()

	_splash = _build_splash()
	_splash.visible = false
	_boot_overlay.add_child(_splash)

	_login = _build_login()
	_login.visible = false
	_boot_overlay.add_child(_login)


func _build_splash() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)

	var group := Control.new()
	group.custom_minimum_size = Vector2(980, 650)
	center.add_child(group)

	var logo = BootLogoScript.new()
	logo.position = Vector2(330, 8)
	logo.size = Vector2(390, 260)
	group.add_child(logo)

	var maker := Label.new()
	maker.text = "Shicrosoft"
	maker.position = Vector2(68, 286)
	maker.add_theme_font_size_override("font_size", 42)
	maker.add_theme_font_override("font", LoginFont)
	maker.add_theme_color_override("font_color", Color(0.88, 0.88, 0.90))
	maker.add_theme_color_override("font_outline_color", Color.BLACK)
	maker.add_theme_constant_override("outline_size", 2)
	group.add_child(maker)

	var maker_tm := Label.new()
	maker_tm.text = "TM"
	maker_tm.position = Vector2(340, 286)
	maker_tm.add_theme_font_size_override("font_size", 22)
	maker_tm.add_theme_font_override("font", LoginFont)
	maker_tm.add_theme_color_override("font_color", Color.WHITE)
	group.add_child(maker_tm)

	var title := HBoxContainer.new()
	title.position = Vector2(60, 330)
	title.add_theme_constant_override("separation", 16)
	group.add_child(title)

	var shindows := Label.new()
	shindows.text = "Shindows"
	shindows.add_theme_font_size_override("font_size", 118)
	shindows.add_theme_font_override("font", LoginFont)
	shindows.add_theme_color_override("font_color", Color.WHITE)
	shindows.add_theme_color_override("font_outline_color", Color.BLACK)
	shindows.add_theme_constant_override("outline_size", 3)
	title.add_child(shindows)

	var xp := Label.new()
	xp.text = "XP"
	xp.add_theme_font_size_override("font_size", 118)
	xp.add_theme_font_override("font", LoginFont)
	xp.add_theme_color_override("font_color", Color(1.0, 0.24, 0.04))
	xp.add_theme_color_override("font_outline_color", Color.BLACK)
	xp.add_theme_constant_override("outline_size", 3)
	title.add_child(xp)

	var xp_tm := Label.new()
	xp_tm.text = "TM"
	xp_tm.add_theme_font_size_override("font_size", 28)
	xp_tm.add_theme_font_override("font", LoginFont)
	xp_tm.add_theme_color_override("font_color", Color.WHITE)
	title.add_child(xp_tm)

	_splash_bar = BootBarScript.new()
	_splash_bar.position = Vector2(210, 520)
	_splash_bar.size = Vector2(560, 54)
	group.add_child(_splash_bar)
	return c


func _build_bios_setup_panel() -> void:
	_bios_setup_panel = Panel.new()
	_bios_setup_panel.name = "BiosSetup"
	_bios_setup_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bios_setup_panel.offset_left = 44
	_bios_setup_panel.offset_top = 36
	_bios_setup_panel.offset_right = -44
	_bios_setup_panel.offset_bottom = -86
	_bios_setup_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.02, 0.04, 0.12, 0.98)
	panel_style.border_color = Color(0.38, 0.62, 1.0)
	panel_style.set_border_width_all(2)
	_bios_setup_panel.add_theme_stylebox_override("panel", panel_style)
	_boot_overlay.add_child(_bios_setup_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_bios_setup_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)

	for tab in ["MAIN", "BOOT", "TOOLS"]:
		var tab_name := str(tab)
		var btn := Button.new()
		btn.text = tab_name
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(110, 28)
		btn.pressed.connect(func(): _set_bios_tab(tab_name))
		tabs.add_child(btn)
		_bios_tab_buttons[tab_name] = btn

	_bios_setup_body = RichTextLabel.new()
	_bios_setup_body.fit_content = false
	_bios_setup_body.scroll_active = false
	_bios_setup_body.bbcode_enabled = false
	_bios_setup_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bios_setup_body.add_theme_font_override("normal_font", LoginFont)
	_bios_setup_body.add_theme_font_size_override("normal_font_size", 24)
	_bios_setup_body.add_theme_color_override("default_color", Color(0.76, 1.0, 0.76))
	box.add_child(_bios_setup_body)

	_bios_boot_row = HBoxContainer.new()
	_bios_boot_row.add_theme_constant_override("separation", 8)
	_bios_boot_row.visible = false
	box.add_child(_bios_boot_row)
	for priority in BIOS_BOOT_PRIORITIES:
		var priority_name := str(priority)
		var btn := Button.new()
		btn.text = priority_name
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(150, 32)
		btn.pressed.connect(func(): _set_bios_boot_priority(priority_name))
		_bios_boot_row.add_child(btn)


func _build_login() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg = LoginBackgroundScript.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)

	var group := Control.new()
	group.custom_minimum_size = Vector2(1180, 710)
	center.add_child(group)

	var left_logo = BootLogoScript.new()
	left_logo.position = Vector2(290, 118)
	left_logo.size = Vector2(190, 150)
	group.add_child(left_logo)

	var title := HBoxContainer.new()
	title.position = Vector2(142, 275)
	title.add_theme_constant_override("separation", 10)
	group.add_child(title)

	var shindows := Label.new()
	shindows.text = "Shindows"
	_style_login_label(shindows, 72, Color.WHITE, true)
	title.add_child(shindows)

	var xp := Label.new()
	xp.text = "XP"
	_style_login_label(xp, 72, Color(1.0, 0.36, 0.03), true)
	title.add_child(xp)

	var hint := Label.new()
	hint.text = "To begin, click your user name"
	hint.position = Vector2(70, 385)
	_style_login_label(hint, 30, Color.WHITE)
	group.add_child(hint)

	var divider := ColorRect.new()
	divider.position = Vector2(610, 120)
	divider.size = Vector2(3, 430)
	divider.color = Color(0.78, 0.86, 1.0, 0.35)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(divider)

	var user_btn := Button.new()
	user_btn.name = "XP-PC"
	user_btn.text = ""
	user_btn.position = Vector2(675, 255)
	user_btn.size = Vector2(320, 118)
	user_btn.focus_mode = Control.FOCUS_NONE
	user_btn.flat = true
	user_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	user_btn.add_theme_stylebox_override("normal", _login_button_style(Color(0.18, 0.38, 0.95, 0.0)))
	user_btn.add_theme_stylebox_override("hover", _login_button_style(Color(0.65, 0.78, 1.0, 0.25)))
	user_btn.add_theme_stylebox_override("pressed", _login_button_style(Color(0.25, 0.44, 0.95, 0.32)))
	user_btn.pressed.connect(_on_login_clicked)
	group.add_child(user_btn)

	var avatar = PCAvatarScript.new()
	avatar.position = Vector2(8, 11)
	avatar.size = Vector2(96, 96)
	user_btn.add_child(avatar)

	var user_name := Label.new()
	user_name.text = "XP-PC"
	user_name.position = Vector2(134, 33)
	_style_login_label(user_name, 40, Color.WHITE)
	user_btn.add_child(user_name)

	var power_icon := Button.new()
	power_icon.text = ""
	power_icon.position = Vector2(28, 610)
	power_icon.size = Vector2(62, 62)
	power_icon.focus_mode = Control.FOCUS_NONE
	power_icon.flat = true
	power_icon.add_theme_stylebox_override("normal", _desktop_icon_style(Color(0, 0, 0, 0)))
	power_icon.add_theme_stylebox_override("hover", _desktop_icon_style(Color(0.65, 0.78, 1.0, 0.22), true))
	power_icon.add_theme_stylebox_override("pressed", _desktop_icon_style(Color(0.25, 0.44, 0.95, 0.30), true))
	group.add_child(power_icon)

	var power_texture := TextureRect.new()
	power_texture.texture = _load_png_texture(ICON_POWER_OFF_PATH)
	power_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	power_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	power_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	power_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_icon.add_child(power_texture)

	var power_text := Label.new()
	power_text.text = "Turn off computer"
	power_text.position = Vector2(108, 622)
	_style_login_label(power_text, 34, Color.WHITE)
	group.add_child(power_text)

	var footer := Label.new()
	footer.text = "After you log on, you can add or change accounts.\nJust go to Control Panel and click User Accounts."
	footer.position = Vector2(680, 620)
	_style_login_label(footer, 24, Color.WHITE)
	group.add_child(footer)
	return c


func _style_login_label(label: Label, font_size: int, color: Color, outlined := false) -> void:
	label.add_theme_font_override("font", LoginFont)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outlined:
		label.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.36, 0.9))
		label.add_theme_constant_override("outline_size", 2)


func _load_png_texture(path: String) -> Texture2D:
	var imported := load(path) as Texture2D
	if imported != null:
		return imported
	var image := Image.new()
	if image.load(path) != OK:
		push_warning("DesktopOS: failed to load texture at %s." % path)
		return null
	return ImageTexture.create_from_image(image)


func _login_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.75, 0.88, 1.0, minf(color.a + 0.15, 1.0))
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	return style


func begin_bios_boot() -> void:
	_set_desktop_shell_visible(false)
	_bios_output_lines.clear()
	_bios_setup_open = false
	if _bios_label != null:
		_bios_label.text = ""
		_bios_label.offset_bottom = -86
		_bios_label.visible = true
	if _bios_footer_label != null:
		_bios_footer_label.visible = true
		_bios_footer_label.text = "Press F1 to enter SETUP / developer console"
	if _bios_command_line != null:
		_bios_command_line.visible = false
		_bios_command_line.text = ""
	if _bios_setup_panel != null:
		_bios_setup_panel.visible = false
	if _boot_overlay != null:
		_boot_overlay.visible = true
	if _splash != null:
		_splash.visible = false
	if _login != null:
		_login.visible = false


func enter_bios_setup() -> void:
	if _bios_setup_open:
		focus_bios_command()
		return
	_set_desktop_shell_visible(false)
	_bios_setup_open = true
	if _bios_label != null:
		_bios_label.visible = false
	if _bios_setup_panel != null:
		_bios_setup_panel.visible = true
	if _bios_footer_label != null:
		_bios_footer_label.text = "BIOS SETUP: MAIN / BOOT / TOOLS    /exit continues boot"
	_append_bios_line("")
	_append_bios_line(">>> AcerAlb SETUP UTILITY")
	_append_bios_line("Developer console enabled. Type /help for commands.")
	_set_bios_tab("MAIN")


func focus_bios_command() -> void:
	if _bios_command_line == null or not _bios_command_line.visible:
		return
	_bios_command_line.grab_focus()


func _append_bios_line(line: String) -> void:
	_bios_output_lines.append(line)
	var max_lines := 24 if _bios_setup_open else 22
	while _bios_output_lines.size() > max_lines:
		_bios_output_lines.pop_front()
	_refresh_bios_output()


func _refresh_bios_output() -> void:
	if _bios_setup_open and _bios_setup_panel != null and _bios_setup_panel.visible:
		_refresh_bios_setup_body()
		return
	if _bios_label == null:
		return
	var output := ""
	for line in _bios_output_lines:
		output += line + "\n"
	_bios_label.text = output


func _on_bios_command_submitted(text: String) -> void:
	var command := text.strip_edges()
	if _bios_command_line != null:
		_bios_command_line.text = ""
	if command.is_empty():
		focus_bios_command()
		return
	_append_bios_line("> " + command)
	_run_bios_command(command)
	focus_bios_command()


func _run_bios_command(command: String) -> void:
	var lower := command.to_lower()
	var parts := lower.split(" ", false)
	match parts[0] if parts.size() > 0 else "":
		"/help":
			_append_bios_line("Commands: /time, /settime HH:MM[:SS], /boot HDD|FLOPPY|ANTENNA, /cat on|off|status|model, /clear, /exit")
		"/time":
			_append_bios_line("Game time: " + GameClock.datetime_string(true))
			var system_time := Time.get_datetime_dict_from_system()
			_append_bios_line("System time: %04d-%02d-%02d %02d:%02d:%02d" % [
				system_time["year"],
				system_time["month"],
				system_time["day"],
				system_time["hour"],
				system_time["minute"],
				system_time["second"],
			])
		"/settime":
			if parts.size() < 2:
				_append_bios_line("Usage: /settime HH:MM[:SS]")
			elif GameClock.set_time_from_string(parts[1]):
				_append_bios_line("Game time set: " + GameClock.datetime_string(true))
			else:
				_append_bios_line("Invalid time. Example: /settime 23:45")
		"/clear":
			_bios_output_lines.clear()
			_append_bios_line(">>> AcerAlb SETUP UTILITY")
		"/boot":
			if parts.size() < 2:
				_append_bios_line("Boot priority: " + _bios_boot_priority)
			else:
				_set_bios_boot_priority(parts[1].to_upper())
		"/exit", "/continue":
			_leave_bios_setup()
		"/cat":
			_run_cat_command(parts)
		_:
			_append_bios_line("Unknown command. Type /help.")


func _run_cat_command(parts: PackedStringArray) -> void:
	var sub := parts[1] if parts.size() > 1 else "status"
	match sub:
		"on":
			CatVoiceSettings.set_enabled(true)
			_append_bios_line("Cat voice: ON")
		"off":
			CatVoiceSettings.set_enabled(false)
			_append_bios_line("Cat voice: OFF")
		"model":
			if parts.size() > 2:
				CatVoiceSettings.set_brain_model(parts[2])
				_append_bios_line("Cat brain model: " + parts[2])
			else:
				_append_bios_line("Brain model: " + CatVoiceSettings.get_brain_model())
				_append_bios_line("Try: /cat model gpt-4o   or   /cat model deepseek-r1")
		_:
			_append_bios_line("Cat voice: " + ("ON" if CatVoiceSettings.is_enabled() else "OFF"))
			_append_bios_line("Brain model: " + CatVoiceSettings.get_brain_model())
			_append_bios_line("Usage: /cat on | off | status | model <name>")


func _set_bios_tab(tab: String) -> void:
	_bios_current_tab = tab
	for key in _bios_tab_buttons.keys():
		(_bios_tab_buttons[key] as Button).button_pressed = str(key) == tab
	if _bios_command_line != null:
		_bios_command_line.visible = tab == "TOOLS"
		if tab == "TOOLS":
			_bios_command_line.text = ""
			call_deferred("focus_bios_command")
	if _bios_boot_row != null:
		_bios_boot_row.visible = tab == "BOOT"
	_refresh_bios_setup_body()


func _refresh_bios_setup_body() -> void:
	if _bios_setup_body == null:
		return
	match _bios_current_tab:
		"MAIN":
			_bios_setup_body.text = "AcerAlb SETUP UTILITY\n\nSystem Date: %s\nSystem Time: %s\nCPU Type: Intel 486DX2 @ 66 MHz\nBase Memory: 640K\nExtended Memory: 8192K\nPrimary Master: ROOM45_DISK 512MB\nShindows XP Build: 2600.room45\nBoot Priority: %s" % [
				GameClock.date_string(),
				GameClock.time_string(true),
				_bios_boot_priority,
			]
		"BOOT":
			_bios_setup_body.text = "BOOT PRIORITY\n\nCurrent first boot device: %s\n\nChoose a fake boot device below.\nHDD boots normally.\nFLOPPY clicks sadly, then boots C:.\nANTENNA listens to the room, then boots C:." % _bios_boot_priority
		"TOOLS":
			var output := "DEVELOPER TOOLS\n\n"
			output += "Commands: /help, /time, /settime HH:MM[:SS], /boot HDD|FLOPPY|ANTENNA, /clear, /exit\n\n"
			for line in _bios_output_lines:
				output += line + "\n"
			_bios_setup_body.text = output


func _set_bios_boot_priority(priority: String) -> void:
	var clean := priority.to_upper()
	if not BIOS_BOOT_PRIORITIES.has(clean):
		_append_bios_line("Invalid boot device: " + priority)
		return
	_bios_boot_priority = clean
	_save_bios_settings()
	_append_bios_line("Boot priority set to " + clean)
	_refresh_bios_setup_body()


func _leave_bios_setup() -> void:
	_append_bios_line("Leaving SETUP, continuing boot...")
	_bios_setup_open = false
	if _bios_setup_panel != null:
		_bios_setup_panel.visible = false
	if _bios_label != null:
		_bios_label.offset_bottom = -86
		_bios_label.visible = true
	if _bios_footer_label != null:
		_bios_footer_label.text = "Continuing boot..."
	if _bios_command_line != null:
		_bios_command_line.visible = false
	bios_resume_requested.emit()


func get_bios_boot_priority() -> String:
	return _bios_boot_priority


func _load_bios_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BIOS_SETTINGS_PATH) != OK:
		return
	var priority := str(cfg.get_value("boot", "priority", "HDD")).to_upper()
	if BIOS_BOOT_PRIORITIES.has(priority):
		_bios_boot_priority = priority


func _save_bios_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("boot", "priority", _bios_boot_priority)
	cfg.save(BIOS_SETTINGS_PATH)


## Called by the hardware host for each BIOS line (before the OS boot).
func print_bios(line: String) -> void:
	_set_desktop_shell_visible(false)
	_boot_overlay.visible = true
	_splash.visible = false
	_login.visible = false
	_bios_label.visible = true
	if _bios_footer_label != null:
		_bios_footer_label.visible = true
	_append_bios_line(line)


## Called by the host after BIOS: splash with progress, then the login screen.
func run_os_boot() -> void:
	_bios_label.visible = false
	if _bios_footer_label != null:
		_bios_footer_label.visible = false
	if _bios_command_line != null:
		_bios_command_line.visible = false
	if _bios_setup_panel != null:
		_bios_setup_panel.visible = false
	_splash.visible = true
	if _splash_bar.has_method("restart"):
		_splash_bar.restart()
	await get_tree().create_timer(2.2).timeout
	_splash.visible = false
	_login.visible = true


func _on_login_clicked() -> void:
	_login.visible = false
	_boot_overlay.visible = false
	_set_desktop_shell_visible(true)
	_desktop_ready_ticks = Time.get_ticks_msec()
	_start_rostik_presence()
	_play_ui_sound("ding")
	_run_desktop_fade_in()
	print("[SHINDOWS] desktop ready")


func _run_desktop_fade_in() -> void:
	var fade := ColorRect.new()
	fade.name = "DesktopFadeIn"
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0.95)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 0.0, 0.35)
	tween.finished.connect(func(): fade.queue_free())


## Power off: clear everything back to a black screen so the next boot starts clean.
func set_powered(on: bool) -> void:
	if on:
		return
	_set_desktop_shell_visible(false)
	_icq_app = null
	_set_icq_attention(false)
	for id in _windows.keys():
		(_windows[id]).queue_free()
		_taskbar.remove_window_button(id)
	_windows.clear()
	if _start_menu != null:
		_start_menu.visible = false
	if _bios_label != null:
		_bios_label.text = ""
		_bios_label.visible = false
		_bios_label.offset_bottom = -86
	if _bios_footer_label != null:
		_bios_footer_label.visible = false
		_bios_footer_label.text = "Press F1 to enter SETUP / developer console"
	if _bios_command_line != null:
		_bios_command_line.visible = false
		_bios_command_line.text = ""
	if _bios_setup_panel != null:
		_bios_setup_panel.visible = false
	_bios_output_lines.clear()
	_bios_setup_open = false
	if _boot_overlay != null:
		_boot_overlay.visible = true
	if _splash != null:
		_splash.visible = false
	if _login != null:
		_login.visible = false
	_stop_rostik_presence()


# --- Rostik presence (shared ICQ backend) ------------------------------------
func _ensure_rostik_chat() -> void:
	if _rostik_chat != null:
		return
	_rostik_chat = RostikChatScript.new()
	_rostik_chat.name = "RostikChat"
	add_child(_rostik_chat)
	_rostik_chat.reply_ready.connect(_on_rostik_chat_reply)
	_rostik_chat.request_failed.connect(_on_rostik_chat_failed)


func _start_rostik_presence() -> void:
	_ensure_rostik_chat()
	_rostik_spoke_this_session = false
	_rostik_presence_retry_used = false
	_rostik_inbox.clear()
	if _rostik_presence_timer == null:
		_rostik_presence_timer = Timer.new()
		_rostik_presence_timer.name = "RostikPresenceTimer"
		_rostik_presence_timer.one_shot = true
		_rostik_presence_timer.timeout.connect(_on_rostik_presence_timeout)
		add_child(_rostik_presence_timer)
	_rostik_presence_timer.wait_time = randf_range(ROSTIK_PRESENCE_DELAY_MIN, ROSTIK_PRESENCE_DELAY_MAX)
	_rostik_presence_timer.start()


func _stop_rostik_presence() -> void:
	if _rostik_presence_timer != null:
		_rostik_presence_timer.stop()
	_rostik_spoke_this_session = false
	_rostik_presence_retry_used = false
	_rostik_inbox.clear()
	if _rostik_chat != null:
		_rostik_chat.cancel()


func _on_rostik_presence_timeout() -> void:
	if not _desktop_shell_visible:
		return
	if _rostik_spoke_this_session or _rostik_chat == null or _rostik_chat.is_busy():
		return
	_rostik_spoke_this_session = true
	_rostik_chat.greet(_rostik_chat.has_saved_conversation())


func _on_rostik_chat_reply(text: String) -> void:
	if _icq_app != null and is_instance_valid(_icq_app):
		_icq_app.handle_rostik_reply(text)
		_set_icq_attention(false)
		return
	_rostik_inbox.append(text)
	_set_icq_attention(true)
	_play_ui_sound("notify")
	_show_notification("Аська", "Ростик написал", "icq", {})


func _on_rostik_chat_failed(message: String) -> void:
	if _icq_app != null and is_instance_valid(_icq_app) and _icq_app.is_waiting_for_reply():
		_icq_app.handle_rostik_error(message)
		return
	if _rostik_spoke_this_session and not _rostik_presence_retry_used:
		_rostik_presence_retry_used = true
		_rostik_spoke_this_session = false
		if _rostik_presence_timer != null:
			_rostik_presence_timer.wait_time = randf_range(25.0, 50.0)
			_rostik_presence_timer.start()


# --- CRT overlay (subtle; no blur, per project visual preference) ------------
func _build_crt_overlay() -> void:
	var crt := Control.new()
	crt.name = "CRT"
	crt.set_anchors_preset(Control.PRESET_FULL_RECT)
	crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crt)

	var scan := TextureRect.new()
	scan.texture = _make_scanline_texture()
	scan.stretch_mode = TextureRect.STRETCH_TILE
	scan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scan.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt.add_child(scan)

	var vign := TextureRect.new()
	vign.texture = _make_vignette_texture(192, 144)
	vign.set_anchors_preset(Control.PRESET_FULL_RECT)
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vign.modulate = Color(1, 1, 1, 0.55)
	crt.add_child(vign)

	_flicker = ColorRect.new()
	_flicker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flicker.color = Color(0, 0, 0, 0)
	_flicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt.add_child(_flicker)


func _process(_delta: float) -> void:
	if _flicker != null:
		var t := Time.get_ticks_msec() / 1000.0
		_flicker.color.a = 0.015 + 0.012 * (0.5 + 0.5 * sin(t * 6.7))


func _make_scanline_texture() -> Texture2D:
	# 1x3 strip: two clear rows + one faint dark row -> a scanline every 3 px tiled.
	var img := Image.create(1, 3, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0, 0, 0, 0))
	img.set_pixel(0, 1, Color(0, 0, 0, 0))
	img.set_pixel(0, 2, Color(0, 0, 0, 0.10))
	return ImageTexture.create_from_image(img)


func _make_vignette_texture(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var nx := float(x) / float(w - 1) * 2.0 - 1.0
			var ny := float(y) / float(h - 1) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny) / 1.4142136
			var a := clampf(pow(d, 2.5) * 0.85, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(img)
