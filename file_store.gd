class_name FileStore
extends Node
## Shared file store for Shindows XP apps. Holds built-in flavor files and
## files received from Rostik; received files persist between sessions.

signal file_added(name: String)

const SAVE_PATH := "user://rostik_files.save"
const BUILTIN_FILES := {
	"room45.log": "...system log truncated...\nlast entry: signal lost 03:14",
	"antenna.cfg": "freq=104.2\ngain=auto\nstatus=waiting",
	"petard_box.txt": "КОРСАР-1: 20 шт\nхранить в сухом месте",
}

var _received_files: Dictionary = {}


func _ready() -> void:
	_load_files()


func list_files() -> Array:
	var names: Array[String] = []
	for name in BUILTIN_FILES.keys():
		names.append(str(name))
	for name in _received_files.keys():
		var exists := false
		for current in names:
			if current.to_lower() == str(name).to_lower():
				exists = true
				break
		if not exists:
			names.append(str(name))
	names.sort()
	return names


func get_content(name: String) -> String:
	var builtin_key := _find_key(BUILTIN_FILES, name)
	if not builtin_key.is_empty():
		return str(BUILTIN_FILES[builtin_key])
	var received_key := _find_key(_received_files, name)
	if not received_key.is_empty():
		return str(_received_files[received_key])
	return ""


func has_file(name: String) -> bool:
	return not _find_key(BUILTIN_FILES, name).is_empty() or not _find_key(_received_files, name).is_empty()


func add_received(name: String, content: String) -> void:
	var clean_name := name.strip_edges()
	if clean_name.is_empty():
		return
	var existing := _find_key(_received_files, clean_name)
	if not existing.is_empty() and existing != clean_name:
		_received_files.erase(existing)
	_received_files[clean_name] = content
	_save_files()
	file_added.emit(clean_name)


func _find_key(dict: Dictionary, name: String) -> String:
	var lower := name.to_lower()
	for key in dict.keys():
		if str(key).to_lower() == lower:
			return str(key)
	return ""


func _save_files() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_received_files))
	f.close()


func _load_files() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary:
		_received_files = data
