class_name DesktopOS
extends Control
## The fake XP-flavored shell ("Shindows XP") that runs inside the monitor's
## SubViewport. Owns wallpaper, desktop icons, window manager, taskbar, the
## boot/login sequence, and a subtle CRT overlay. Built in code (no .tscn).
## The hardware host instantiates this via preload(...).new().

signal world_event(name: String)

const WindowFrameScript := preload("res://window_frame.gd")
const TaskbarScript := preload("res://taskbar.gd")
const FileStoreScript := preload("res://file_store.gd")
const IcqAppScript := preload("res://icq_app.gd")
const ExplorerAppScript := preload("res://explorer_app.gd")
const NotepadAppScript := preload("res://notepad_app.gd")
const BootLogoScript := preload("res://shindows_boot_logo.gd")
const BootBarScript := preload("res://shindows_boot_bar.gd")
const LoginBackgroundScript := preload("res://shindows_login_background.gd")
const PCAvatarScript := preload("res://shindows_pc_avatar.gd")
const LoginFont := preload("res://fonts/Perfect DOS VGA 437 Win.ttf")
const WALLPAPER_PATH := "res://wallpaper.png"

var _wallpaper: Control
var _icons: Control
var _window_layer: Control
var _taskbar                       # Taskbar instance (dynamic)
var _start_menu: Panel
var _boot_overlay: ColorRect
var _bios_label: Label
var _splash: Control
var _splash_bar: Control
var _login: Control
var _flicker: ColorRect
var _windows: Dictionary = {}      # window_id (String) -> WindowFrame instance
var _file_store
var _icq_app
var _icq_attention_timer: Timer
var _icq_attention_visible := false


func _ready() -> void:
	# Top-left anchor (equal opposite anchors) so our explicit _fit_to_viewport()
	# size is respected and not overridden by the layout system.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_file_store = FileStoreScript.new()
	_file_store.name = "FileStore"
	add_child(_file_store)
	_build_wallpaper()
	_build_desktop_icons()

	_window_layer = Control.new()
	_window_layer.name = "WindowLayer"
	_window_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window_layer)

	_build_taskbar()
	_build_start_menu()
	_build_boot_overlay()   # above desktop
	_build_crt_overlay()    # topmost, click-through
	_bind_clock()
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)
	set_powered(false)


## A Control added to an already-sized SubViewport keeps its default 0x0 size
## (its anchors are not recomputed), so force-fit it to the viewport and keep it
## in sync when the resolution changes.
func _fit_to_viewport() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	if _start_menu != null:
		_start_menu.position = Vector2(4, size.y - 34 - _start_menu.size.y)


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
	_icons = VBoxContainer.new()
	_icons.name = "DesktopIcons"
	_icons.position = Vector2(16, 16)
	_icons.add_theme_constant_override("separation", 10)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icons)

	_add_desktop_icon("Мой компьютер", _open_explorer)
	_add_desktop_icon("Аська", _open_icq)
	_add_desktop_icon("О системе", _open_about)


func _add_desktop_icon(title: String, pressed: Callable) -> void:
	var icon := Button.new()
	icon.text = title
	icon.custom_minimum_size = Vector2(108, 42)
	icon.focus_mode = Control.FOCUS_NONE
	icon.pressed.connect(pressed)
	_icons.add_child(icon)


# --- Taskbar + Start menu ----------------------------------------------------
func _build_taskbar() -> void:
	_taskbar = TaskbarScript.new()
	_taskbar.name = "Taskbar"
	add_child(_taskbar)
	_taskbar.start_pressed.connect(_on_start_pressed)
	_taskbar.window_button_pressed.connect(_on_taskbar_window_pressed)
	_taskbar.tray_button_pressed.connect(_on_tray_button_pressed)
	_taskbar.add_tray_button("icq", "АС")

	_icq_attention_timer = Timer.new()
	_icq_attention_timer.name = "IcqAttentionTimer"
	_icq_attention_timer.wait_time = 0.45
	_icq_attention_timer.timeout.connect(_on_icq_attention_timer_timeout)
	add_child(_icq_attention_timer)


func _build_start_menu() -> void:
	_start_menu = Panel.new()
	_start_menu.name = "StartMenu"
	_start_menu.size = Vector2(230, 190)
	var vp := get_viewport_rect().size
	_start_menu.position = Vector2(4, vp.y - 34 - _start_menu.size.y)
	_start_menu.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.95, 0.97)
	_start_menu.add_theme_stylebox_override("panel", style)
	add_child(_start_menu)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_top = 8
	vb.offset_right = -8
	vb.offset_bottom = -8
	_start_menu.add_child(vb)

	_add_start_button(vb, "Мой компьютер", _open_explorer)
	_add_start_button(vb, "Аська", _open_icq)
	_add_start_button(vb, "О системе Shindows XP", _open_about)


func _add_start_button(container: Container, title: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func():
		_start_menu.visible = false
		pressed.call())
	container.add_child(button)


func _on_start_pressed() -> void:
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
	_taskbar.add_window_button(id, title)
	_focus_window(frame)
	return frame


func _focus_window(frame) -> void:
	frame.move_to_front()
	_taskbar.set_active(frame.window_id)
	_sync_window_activity()
	if frame.window_id == "icq":
		_set_icq_attention(false)


func _on_window_close(frame) -> void:
	_taskbar.remove_window_button(frame.window_id)
	_windows.erase(frame.window_id)
	if frame.window_id == "icq":
		_icq_app = null
		_set_icq_attention(false)
	frame.queue_free()
	_sync_window_activity()


func _on_window_minimize(frame) -> void:
	frame.visible = false
	_taskbar.set_active("")
	_sync_window_activity()


func _on_taskbar_window_pressed(window_id: String) -> void:
	if not _windows.has(window_id):
		return
	var frame = _windows[window_id]
	if frame.visible and frame == _topmost_window():
		frame.visible = false
		_taskbar.set_active("")
	else:
		frame.visible = true
		_focus_window(frame)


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
	var label := Label.new()
	label.text = "Shindows XP\nверсия 0.1\n\nВыдуманная система\nдля комнаты 45."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	open_window("about", "О системе Shindows XP", Vector2(360, 220), null, label)


# --- Apps ---------------------------------------------------------------------
func _open_icq() -> void:
	if _windows.has("icq"):
		var existing = _windows["icq"]
		existing.visible = true
		_focus_window(existing)
		if _icq_app != null and _icq_app.has_method("grab_input_focus"):
			_icq_app.grab_input_focus()
		return

	var app = IcqAppScript.new()
	app.setup(_file_store)
	app.world_event.connect(func(name): world_event.emit(str(name)))
	app.attention.connect(_on_icq_attention)
	_icq_app = app
	open_window("icq", "Аська - Ростик", Vector2(540, 430), null, app)
	app.call_deferred("grab_input_focus")


func _open_explorer() -> void:
	if _windows.has("explorer"):
		var existing = _windows["explorer"]
		existing.visible = true
		_focus_window(existing)
		return

	var app = ExplorerAppScript.new()
	app.setup(_file_store, self)
	app.open_file_requested.connect(open_notepad_file)
	open_window("explorer", "Мой компьютер", Vector2(560, 380), null, app)


func open_notepad_file(name: String) -> void:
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
	if tray_id == "icq":
		_open_icq()


func _on_icq_attention() -> void:
	var frame = _windows.get("icq", null)
	if frame != null and frame.visible and frame == _topmost_window():
		return
	_set_icq_attention(true)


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


# --- Clock -------------------------------------------------------------------
func _bind_clock() -> void:
	GameClock.minute_changed.connect(_on_minute_changed)
	_on_minute_changed()


func _on_minute_changed() -> void:
	_taskbar.set_clock(GameClock.time_string(false))


# --- Boot / login ------------------------------------------------------------
func _build_boot_overlay() -> void:
	_boot_overlay = ColorRect.new()
	_boot_overlay.name = "BootOverlay"
	_boot_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_overlay.color = Color(0, 0, 0, 1)
	_boot_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_boot_overlay)

	_bios_label = Label.new()
	_bios_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_bios_label.offset_left = 32
	_bios_label.offset_top = 28
	_bios_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	# Bigger so the boot screen reads clearly on the in-world monitor too.
	_bios_label.add_theme_font_size_override("font_size", 30)
	_boot_overlay.add_child(_bios_label)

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
	power_icon.add_theme_stylebox_override("normal", _power_button_style())
	group.add_child(power_icon)

	var power_symbol := Label.new()
	power_symbol.text = "I"
	power_symbol.position = Vector2(21, 7)
	_style_login_label(power_symbol, 42, Color.WHITE)
	power_icon.add_child(power_symbol)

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


func _login_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.75, 0.88, 1.0, minf(color.a + 0.15, 1.0))
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	return style


func _power_button_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.88, 0.18, 0.08)
	style.border_color = Color.WHITE
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	return style


## Called by the hardware host for each BIOS line (before the OS boot).
func print_bios(line: String) -> void:
	_boot_overlay.visible = true
	_splash.visible = false
	_login.visible = false
	_bios_label.visible = true
	_bios_label.text += line + "\n"


## Called by the host after BIOS: splash with progress, then the login screen.
func run_os_boot() -> void:
	_bios_label.visible = false
	_splash.visible = true
	if _splash_bar.has_method("restart"):
		_splash_bar.restart()
	await get_tree().create_timer(2.2).timeout
	_splash.visible = false
	_login.visible = true


func _on_login_clicked() -> void:
	_login.visible = false
	_boot_overlay.visible = false
	print("[SHINDOWS] desktop ready")


## Power off: clear everything back to a black screen so the next boot starts clean.
func set_powered(on: bool) -> void:
	if on:
		return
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
	if _boot_overlay != null:
		_boot_overlay.visible = true
	if _splash != null:
		_splash.visible = false
	if _login != null:
		_login.visible = false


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
