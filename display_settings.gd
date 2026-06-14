extends Node
## Display / resolution helper (autoload). Persists to user://settings.cfg.
##
## RESOLUTIONS holds popular presets; the player's native screen resolution is
## added automatically at startup if it isn't already listed. The chosen
## resolution drives both the game window and the in-world Shindows XP screen
## (computer_terminal.gd sizes its SubViewport to get_resolution()).

signal settings_applied

const DEFAULT_RESOLUTION := Vector2i(1920, 1080)
const SETTINGS_PATH := "user://settings.cfg"

## Popular presets, sorted by width. The monitor's native size is inserted in
## _ready() if missing, so any "other" display is covered too.
var RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),    # HD            16:9
	Vector2i(1280, 800),    # WXGA          16:10
	Vector2i(1366, 768),    # laptop HD     16:9
	Vector2i(1440, 900),    # WXGA+         16:10
	Vector2i(1600, 900),    # HD+           16:9
	Vector2i(1680, 1050),   # WSXGA+        16:10
	Vector2i(1920, 1080),   # Full HD       16:9
	Vector2i(1920, 1200),   # WUXGA         16:10
	Vector2i(2560, 1080),   # UltraWide FHD 21:9
	Vector2i(2560, 1440),   # QHD / 2K      16:9
	Vector2i(3440, 1440),   # UltraWide QHD 21:9
	Vector2i(3840, 2160),   # 4K UHD        16:9
]

var resolution_index: int = 0
var fullscreen: bool = false


func _ready() -> void:
	_add_native_resolution()
	resolution_index = _index_of(DEFAULT_RESOLUTION)
	load_settings()
	call_deferred("apply")


## Insert the monitor's native resolution into the list (kept sorted) if it is
## not already a preset.
func _add_native_resolution() -> void:
	var native := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	if native.x <= 0 or native.y <= 0 or RESOLUTIONS.has(native):
		return
	for i in RESOLUTIONS.size():
		if native.x < RESOLUTIONS[i].x or (native.x == RESOLUTIONS[i].x and native.y < RESOLUTIONS[i].y):
			RESOLUTIONS.insert(i, native)
			return
	RESOLUTIONS.append(native)


func _index_of(res: Vector2i) -> int:
	for i in RESOLUTIONS.size():
		if RESOLUTIONS[i] == res:
			return i
	return 0


func get_resolution() -> Vector2i:
	return RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]


func resolution_label(index: int) -> String:
	var r := RESOLUTIONS[clampi(index, 0, RESOLUTIONS.size() - 1)]
	return "%d × %d%s" % [r.x, r.y, _aspect_label(r)]


func _aspect_label(r: Vector2i) -> String:
	if r.y == 0:
		return ""
	var ratio := float(r.x) / float(r.y)
	if absf(ratio - 16.0 / 9.0) < 0.03:
		return "  (16:9)"
	if absf(ratio - 16.0 / 10.0) < 0.03:
		return "  (16:10)"
	if absf(ratio - 21.0 / 9.0) < 0.06:
		return "  (21:9)"
	if absf(ratio - 4.0 / 3.0) < 0.03:
		return "  (4:3)"
	return ""


func apply() -> void:
	var res := get_resolution()
	var win := get_tree().root

	win.content_scale_size = res

	if fullscreen:
		win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		win.borderless = true
	else:
		win.mode = Window.MODE_WINDOWED
		win.borderless = false
		win.size = res
		var screen := DisplayServer.screen_get_size(win.current_screen)
		win.position = Vector2i(
			int((screen.x - res.x) / 2.0),
			int((screen.y - res.y) / 2.0),
		)

	settings_applied.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	var res := get_resolution()
	# Saved by value (not index) so editing/reordering the preset list never
	# silently changes the player's choice.
	cfg.set_value("display", "width", res.x)
	cfg.set_value("display", "height", res.y)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	var w := int(cfg.get_value("display", "width", DEFAULT_RESOLUTION.x))
	var h := int(cfg.get_value("display", "height", DEFAULT_RESOLUTION.y))
	resolution_index = _index_of(Vector2i(w, h))
