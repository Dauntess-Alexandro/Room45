extends Node
## Shared settings for the talking cat "Маня". Bridges the in-game computer
## (the BIOS dev-console writes the on/off toggle and brain model here) and the
## 3D world (the cat reads them here). Persisted so choices survive a restart.

signal enabled_changed(enabled: bool)

const SAVE_PATH := "user://cat_voice.cfg"
const DEFAULT_MODEL := "gemini-2.5-flash-lite"

var _enabled := false
var _brain_model := DEFAULT_MODEL

func _ready() -> void:
	_load()

func is_enabled() -> bool:
	return _enabled

func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	_save()
	enabled_changed.emit(_enabled)

func get_brain_model() -> String:
	return _brain_model

func set_brain_model(model: String) -> void:
	var clean := model.strip_edges()
	if clean.is_empty():
		return
	_brain_model = clean
	_save()

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cat", "enabled", _enabled)
	cfg.set_value("cat", "brain_model", _brain_model)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	_enabled = bool(cfg.get_value("cat", "enabled", false))
	_brain_model = str(cfg.get_value("cat", "brain_model", DEFAULT_MODEL))
