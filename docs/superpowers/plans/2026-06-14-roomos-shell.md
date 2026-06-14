# RoomOS Shell — Implementation Plan (Milestone 1, Plan 1 of 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the in-world CRT/DOS terminal with the shell of a fake Windows-XP-style OS ("RoomOS"): boot → login → desktop, with a taskbar (clock from `GameClock`), a Start menu, and a working window manager you reach by "sitting down" at the monitor (fullscreen + mouse).

**Architecture:** Three boxes. (1) *Hardware host* = the existing `computer_terminal.gd`, slimmed to own the screen `SubViewport`, power/BIOS/LEDs/audio, and the new "sit down / stand up" + mouse logic. (2) *DesktopOS* = a `Control` built in code that lives inside the `SubViewport` (wallpaper, icons, window manager, taskbar, boot/login). (3) *Window/Taskbar* = small reusable in-code UI classes. The same `SubViewport` feeds both the 3D monitor mesh (always) and the fullscreen view (when seated) via a `SubViewportContainer`.

**Tech Stack:** Godot 4.6, GDScript, Forward+ renderer. UI is built in code (no `.tscn`), matching the existing project style.

**Branch:** All work is on `winxp-desktop-roomos` (already checked out). No worktree.

---

## How we verify in this project (read first)

This is a 3D/interactive game, so most verification is **running the project**, not unit tests
(per `CLAUDE.md`). Two kinds of checks appear below:

- **Automated:** run via the `godot` MCP `run_project` on `C:/Room45`, then `get_debug_output`,
  and confirm there are **no script/parse errors** and the expected `print("[ROOMOS] ...")`
  markers appear. Stop the run with `stop_project`.
- **Player check (GUI, needs the human):** a short click-by-click the user performs in the
  running game window (pressing **E**, clicking icons). These are unavoidable because the MCP
  cannot drive in-game mouse/keyboard. Keep them short and explicit.

New scripts in Tasks 1–3 are not referenced by the scene yet, so their first real
parse/runtime check happens in **Task 4** (when the host loads them and we run the project).
Review each new file against the code in this plan as you create it.

---

## File structure

| File | Status | Responsibility |
|---|---|---|
| `window_frame.gd` | **create** | One draggable window: title bar (icon, title, minimize, close) + content area. |
| `taskbar.gd` | **create** | Bottom bar: Start button, buttons for open windows, tray clock. |
| `desktop_os.gd` | **create** | The RoomOS shell inside the SubViewport: wallpaper, icons, window manager, Start menu, boot/login, CRT overlay. Drives `taskbar.gd` + `window_frame.gd`. |
| `computer_terminal.gd` | **modify** | Slim to hardware host: builds the SubViewport + `SubViewportContainer`, instantiates `DesktopOS`, routes BIOS text + power to it, and handles sit/stand + mouse. |
| `main.tscn` | untouched | The `ComputerTerminal` node keeps the same script + exports; no scene edits needed. |

Cross-file instances are created with `preload(...).new()` (not global `class_name`) so runs don't
depend on the editor's class cache. The old chat/command code in `computer_terminal.gd` is left
**dormant** (its methods simply stop being called) and gets removed in Plan 2 when the ICQ app
takes over. The chat is therefore temporarily unavailable on this branch between Plan 1 and Plan 2 —
that is expected and only affects the dev branch.

---

## Task 1: Window frame (`window_frame.gd`)

**Files:**
- Create: `window_frame.gd`

- [ ] **Step 1: Create the file with the full implementation**

```gdscript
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
```

- [ ] **Step 2: Review against this plan**

Confirm: signals are `close_requested` / `minimize_requested` / `focus_requested`; `setup()` and
`add_content()` exist; dragging uses `get_global_mouse_position()` (viewport space). Runtime check
is deferred to Task 4.

- [ ] **Step 3: Commit**

```bash
git add window_frame.gd
git commit -m "feat(roomos): add draggable WindowFrame UI class"
```

---

## Task 2: Taskbar (`taskbar.gd`)

**Files:**
- Create: `taskbar.gd`

- [ ] **Step 1: Create the file with the full implementation**

```gdscript
class_name Taskbar
extends Panel
## Bottom taskbar: a Start button, one toggle button per open window, and a clock.
## Instantiate via preload(...).new(); call add_window_button / set_clock etc.

signal start_pressed
signal window_button_pressed(window_id)

const HEIGHT := 34

var _running_row: HBoxContainer
var _clock_label: Label
var _buttons: Dictionary = {}   # window_id (String) -> Button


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


func set_clock(text: String) -> void:
	if _clock_label != null:
		_clock_label.text = text
```

- [ ] **Step 2: Review against this plan**

Confirm signals `start_pressed` / `window_button_pressed(window_id)` and the methods
`add_window_button` / `remove_window_button` / `set_active` / `set_clock`. Runtime check deferred to Task 4.

- [ ] **Step 3: Commit**

```bash
git add taskbar.gd
git commit -m "feat(roomos): add Taskbar UI class with clock + window buttons"
```

---

## Task 3: Desktop shell (`desktop_os.gd`)

**Files:**
- Create: `desktop_os.gd`

- [ ] **Step 1: Create the file with the full implementation**

```gdscript
class_name DesktopOS
extends Control
## The fake Windows-XP-style shell ("RoomOS") that runs inside the monitor's
## SubViewport. Owns wallpaper, desktop icons, window manager, taskbar, the
## boot/login sequence, and a subtle CRT overlay. Built in code (no .tscn).
## The hardware host instantiates this via preload(...).new().

const WindowFrameScript := preload("res://window_frame.gd")
const TaskbarScript := preload("res://taskbar.gd")

var _wallpaper: Control
var _icons: Control
var _window_layer: Control
var _taskbar                       # Taskbar instance (dynamic)
var _start_menu: Panel
var _boot_overlay: ColorRect
var _bios_label: Label
var _splash: Control
var _splash_bar: ProgressBar
var _login: Control
var _flicker: ColorRect
var _windows: Dictionary = {}      # window_id (String) -> WindowFrame instance


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	set_powered(false)


# --- Wallpaper + icons -------------------------------------------------------
func _build_wallpaper() -> void:
	_wallpaper = Control.new()
	_wallpaper.name = "Wallpaper"
	_wallpaper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wallpaper)

	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.color = Color(0.25, 0.47, 0.86)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper.add_child(sky)

	var hill := ColorRect.new()
	hill.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hill.offset_top = -220
	hill.color = Color(0.33, 0.55, 0.20)
	hill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper.add_child(hill)


func _build_desktop_icons() -> void:
	_icons = VBoxContainer.new()
	_icons.name = "DesktopIcons"
	_icons.position = Vector2(16, 16)
	_icons.add_theme_constant_override("separation", 10)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icons)

	var about_icon := Button.new()
	about_icon.text = "О системе"
	about_icon.custom_minimum_size = Vector2(96, 40)
	about_icon.focus_mode = Control.FOCUS_NONE
	about_icon.pressed.connect(_open_about)
	_icons.add_child(about_icon)


# --- Taskbar + Start menu ----------------------------------------------------
func _build_taskbar() -> void:
	_taskbar = TaskbarScript.new()
	_taskbar.name = "Taskbar"
	add_child(_taskbar)
	_taskbar.start_pressed.connect(_on_start_pressed)
	_taskbar.window_button_pressed.connect(_on_taskbar_window_pressed)


func _build_start_menu() -> void:
	_start_menu = Panel.new()
	_start_menu.name = "StartMenu"
	_start_menu.size = Vector2(220, 160)
	var vp := get_viewport_rect().size
	_start_menu.position = Vector2(4, vp.y - 34 - 160)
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

	var about := Button.new()
	about.text = "О системе RoomOS"
	about.focus_mode = Control.FOCUS_NONE
	about.pressed.connect(func():
		_start_menu.visible = false
		_open_about())
	vb.add_child(about)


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


func _on_window_close(frame) -> void:
	_taskbar.remove_window_button(frame.window_id)
	_windows.erase(frame.window_id)
	frame.queue_free()


func _on_window_minimize(frame) -> void:
	frame.visible = false
	_taskbar.set_active("")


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


# --- About window (placeholder app to test windowing) ------------------------
func _open_about() -> void:
	var label := Label.new()
	label.text = "RoomOS\nверсия 0.1\n\nВыдуманная система\nдля комнаты 45."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	open_window("about", "О системе RoomOS", Vector2(360, 220), null, label)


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
	_bios_label.offset_left = 20
	_bios_label.offset_top = 16
	_bios_label.add_theme_color_override("font_color", Color(0.80, 0.85, 0.80))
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
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	center.add_child(vb)
	var title := Label.new()
	title.text = "RoomOS"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	_splash_bar = ProgressBar.new()
	_splash_bar.custom_minimum_size = Vector2(280, 18)
	_splash_bar.show_percentage = false
	vb.add_child(_splash_bar)
	return c


func _build_login() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.10, 0.26, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)
	var hint := Label.new()
	hint.text = "Войти в RoomOS"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(1, 1, 1))
	vb.add_child(hint)
	var user_btn := Button.new()
	user_btn.text = "Хозяин"
	user_btn.custom_minimum_size = Vector2(160, 48)
	user_btn.focus_mode = Control.FOCUS_NONE
	user_btn.pressed.connect(_on_login_clicked)
	vb.add_child(user_btn)
	return c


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
	_splash_bar.value = 0.0
	var tw := create_tween()
	tw.tween_property(_splash_bar, "value", 100.0, 2.2)
	await tw.finished
	_splash.visible = false
	_login.visible = true


func _on_login_clicked() -> void:
	_login.visible = false
	_boot_overlay.visible = false
	print("[ROOMOS] desktop ready")


## Power off: clear everything back to a black screen so the next boot starts clean.
func set_powered(on: bool) -> void:
	if on:
		return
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
```

- [ ] **Step 2: Review against this plan**

Confirm the public methods the host will call exist with these exact names: `print_bios(line)`,
`run_os_boot()`, `set_powered(on)`. Confirm `open_window(...)` dedupes by `id`. Runtime check is Task 4.

- [ ] **Step 3: Commit**

```bash
git add desktop_os.gd
git commit -m "feat(roomos): add DesktopOS shell (wallpaper, windows, taskbar, boot/login)"
```

---

## Task 4: Wire the hardware host + first full run

Edit `computer_terminal.gd` so it stops building the terminal UI and instead hosts `DesktopOS` in a
`SubViewport` shown via a `SubViewportContainer`, routes BIOS/power into it, and implements sit/stand.
Each edit below gives the exact existing text to replace.

**Files:**
- Modify: `computer_terminal.gd`

- [ ] **Step 1: Raise the screen resolution to 1024×768**

Replace:

```gdscript
@export var viewport_size := Vector2i(512, 384)
```

with:

```gdscript
@export var viewport_size := Vector2i(1024, 768)
```

- [ ] **Step 2: Add host member variables**

Replace:

```gdscript
	var _viewport: SubViewport
	var _log: RichTextLabel
```

with:

```gdscript
	var _viewport: SubViewport
	var _screen_layer: CanvasLayer
	var _screen_container: SubViewportContainer
	var _desktop                       # DesktopOS instance (dynamic)
	const DesktopOSScript := preload("res://desktop_os.gd")
	var _log: RichTextLabel
```

- [ ] **Step 3: Drop the dead UI/chat setup calls in `_ready()`**

Replace:

```gdscript
	_setup_chat()
	_setup_game_clock()
	_setup_cursor_blink()
	_set_powered(false)
```

with:

```gdscript
	_set_powered(false)
```

- [ ] **Step 4: Replace `_build_viewport()` to host the desktop**

Replace the entire `_build_viewport()` function (from `func _build_viewport() -> void:` down to and
including its final `root.add_child(_flicker_layer)` line — the whole body that builds the terminal
Controls) with:

```gdscript
func _build_viewport() -> void:
	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "ScreenView"
	_screen_layer.layer = 10
	add_child(_screen_layer)

	_screen_container = SubViewportContainer.new()
	_screen_container.name = "ScreenContainer"
	_screen_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_container.stretch = true
	# Drawn (so the SubViewport keeps rendering for the 3D monitor) but invisible
	# and click-through until we "sit down".
	_screen_container.modulate.a = 0.0
	_screen_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_layer.add_child(_screen_container)

	_viewport = SubViewport.new()
	_viewport.name = "DesktopViewport"
	_viewport.size = viewport_size
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.gui_disable_input = false
	_screen_container.add_child(_viewport)

	_desktop = DesktopOSScript.new()
	_desktop.name = "DesktopOS"
	_viewport.add_child(_desktop)
```

- [ ] **Step 5: Add the sit/stand screen toggle (new function)**

Directly **after** the new `_build_viewport()` function, add:

```gdscript
func _show_screen_layer(seated: bool) -> void:
	if _screen_container == null:
		return
	_screen_container.modulate.a = 1.0 if seated else 0.0
	_screen_container.mouse_filter = Control.MOUSE_FILTER_STOP if seated else Control.MOUSE_FILTER_IGNORE
```

- [ ] **Step 6: Make `_input()` only handle Esc (let the mouse reach the desktop)**

Replace:

```gdscript
func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		close_terminal()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed:
		_handle_key(event)
		get_viewport().set_input_as_handled()
```

with:

```gdscript
func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		close_terminal()
		get_viewport().set_input_as_handled()
```

- [ ] **Step 7: Make `open_terminal()` "sit down" instead of writing terminal text**

Replace:

```gdscript
	if _prompt != null:
		_prompt.visible = false
	_current_command = ""
	_refresh_prompt_line()
	_write("session opened. type 'help' or 'exit'.")
```

with:

```gdscript
	if _prompt != null:
		_prompt.visible = false
	_show_screen_layer(true)
```

- [ ] **Step 8: Make `close_terminal()` "stand up"**

Replace the entire `close_terminal()` function:

```gdscript
func close_terminal() -> void:
	if not _active:
		return
	_active = false
	_chat_mode = false
	_chat_waiting = false
	_delivery_id += 1
	_stop_typing_indicator()
	if _chat != null:
		_chat.cancel()
	_set_header(_idle_header())
	_current_command = ""
	_refresh_prompt_line()
	if _player != null:
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	if _crosshair != null:
		_crosshair.visible = true
	if _prompt != null:
		_prompt.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_write("session closed.")
```

with:

```gdscript
func close_terminal() -> void:
	if not _active:
		return
	_active = false
	_show_screen_layer(false)
	if _player != null:
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	if _crosshair != null:
		_crosshair.visible = true
	if _prompt != null:
		_prompt.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
```

- [ ] **Step 9: Tell DesktopOS about power state**

Replace:

```gdscript
	var had_power := _powered_on or _booting
	_powered_on = value
	if not value:
```

with:

```gdscript
	var had_power := _powered_on or _booting
	_powered_on = value
	if _desktop != null:
		_desktop.set_powered(value)
	if not value:
```

- [ ] **Step 10: Route BIOS lines to the desktop**

Replace:

```gdscript
	if activity_blink:
		_blink_activity_once()
	_write(line)
	await get_tree().create_timer(delay).timeout
	return _is_boot_current(boot_id)
```

with:

```gdscript
	if activity_blink:
		_blink_activity_once()
	if _desktop != null:
		_desktop.print_bios(line)
	await get_tree().create_timer(delay).timeout
	return _is_boot_current(boot_id)
```

- [ ] **Step 11: Hand off to the OS boot after BIOS**

Replace:

```gdscript
	if not await _boot_write(boot_id, "Starting CRT terminal...", 0.48):
		return
	_write("CRT online")
	_set_header(_idle_header())
	if _chat != null and _chat.has_saved_conversation():
		_write("* аська: ростик писал, пока тебя не было")
		_write("  набери 'chat' чтобы открыть")
	else:
		_write("press [E] near the monitor to focus")
	_tween_screen_emission(1.4, 0.35)
	_booting = false
	_refresh_prompt_line()
```

with:

```gdscript
	if not await _boot_write(boot_id, "Starting RoomOS...", 0.48):
		return
	if _desktop != null:
		_desktop.run_os_boot()
	_tween_screen_emission(1.4, 0.35)
	_booting = false
	print("[ROOMOS] bios done -> os boot")
```

- [ ] **Step 12: Run the project (automated check)**

Use the `godot` MCP: `run_project` on `C:/Room45`, wait ~3s, then `get_debug_output`.

Expected: **no parse/script errors** (no "Parse Error", no "Invalid call", no "nonexistent function").
The 3D room loads. (The monitor is off until powered on, so no `[ROOMOS]` markers yet.)
Then `stop_project`.

If there are errors, fix them before continuing (common causes: a mismatched `Replace` block, or a
typo in a method name — compare against Tasks 1–3).

- [ ] **Step 13: Player check (you run this in the game window)**

Run the project again (`run_project`) and tell the user to do exactly this, then report what they see:

1. Walk to the desk and look at the **computer power button**; press **E** → the monitor lights up,
   BIOS text scrolls, then the **RoomOS** splash with a progress bar, then a **login** screen.
2. Click **"Хозяин"** → the blue desktop with the **"О системе"** icon and the **taskbar** (clock on
   the right) appears on the monitor.
3. Look at the **monitor screen** and press **E** → it fills the whole screen and a mouse cursor
   appears.
4. Click **ПУСК** → menu opens; click **"О системе RoomOS"** → a window opens. Drag it by its title
   bar; click **X** to close; open it again and click **_** to minimize, then its taskbar button to
   restore.
5. Press **Esc** → you stand up, back in the room; the monitor still shows the desktop from across
   the room.
6. Press the power button (**E**) → screen goes dark.

Confirm in `get_debug_output` that `[ROOMOS] bios done -> os boot` and `[ROOMOS] desktop ready`
printed. Then `stop_project`.

Expected result: every step works; the clock shows the in-game time; the monitor shows the live
desktop even when standing (Step 5). If Step 5 shows a black/frozen monitor when standing, that means
the hidden SubViewport stopped rendering — note it and we will switch the container to stay fully
drawn; otherwise proceed.

- [ ] **Step 14: Commit**

```bash
git add computer_terminal.gd
git commit -m "feat(roomos): host DesktopOS in the monitor; sit-down fullscreen + mouse"
```

---

## Definition of done (Plan 1)

- Power on → BIOS → RoomOS splash → login → desktop, with existing hard-drive sound + LEDs.
- **E** sits down (fullscreen + cursor); **Esc** stands up; the monitor shows the live desktop from
  across the room.
- Taskbar clock matches `GameClock`; Start menu opens/closes.
- Windows open from the desktop icon and Start menu; drag, minimize, restore (via taskbar), close.
- No script errors in `get_debug_output`.

## Out of scope (these come in Plan 2 — "RoomOS Apps")

- The **аська (ICQ)** window that re-hosts the existing Ростик chat (`rostik_chat.gd`), including
  moving the chat/typing/dropout/file/event logic and the chat sound effects out of
  `computer_terminal.gd` and deleting the now-dead terminal/command code.
- **Мой компьютер / Проводник** and **Блокнот** over a shared `FileStore` (built-in files +
  files Ростик sends).
- Double-click to open file icons.

---

## Self-review

**Spec coverage (vs `2026-06-14-winxp-desktop-design.md`):**
- §3.1 Hardware host (SubViewport, screen, LEDs, audio, BIOS, power, seating) → Task 4. ✔
- §3.2 DesktopOS (desktop, taskbar+Пуск, window manager, clock, OS boot) → Tasks 2–3. ✔
- §4 Sit-down fullscreen + mouse, 1024×768, monitor always live → Task 4 (Steps 1, 4, 5, 7, 8, 13). ✔
- §3.3 Apps (ICQ, Explorer, Notepad) → **deferred to Plan 2** (explicitly out of scope above). ✔
- §6.1 Boot→login→desktop, §6.2 sit/stand, §6.3 taskbar+clock+Start, §6.6 window ops → covered. ✔
- §6.4 ICQ, §6.5 Explorer/Notepad → Plan 2. ✔
- §10 RoomOS name, green hills, subtle CRT no-blur, system font → Task 3 (wallpaper, CRT, default Label font). ✔

**Placeholder scan:** No "TBD/TODO"; every code step shows complete code; every edit shows exact
old→new text. The one conditional ("if Step 5 shows black…") is a verification observation with a
concrete documented follow-up, not an unfinished implementation step.

**Type/name consistency:** `print_bios` / `run_os_boot` / `set_powered` / `open_window` /
`add_window_button` / `remove_window_button` / `set_active` / `set_clock` / `add_content` / `setup`
are used identically in caller and definition. `GameClock.minute_changed` and
`GameClock.time_string(false)` match the existing autoload API used elsewhere in the codebase. Cross-
file instances use `preload(...).new()` with dynamic calls, so no global `class_name` registration is
required at runtime.
