class_name FileStore
extends Node
## Shared fake file system for Shindows XP apps.

signal file_added(name: String)
signal file_changed(name: String)
signal secret_unlocked
signal recycle_changed

const SAVE_PATH := "user://rostik_files.save"
const CHAT_LOG_PATH := "c:/chat_history.log"

const BUILTIN_CONTENT := {
	"c:/room45.log": "...system log truncated...\nlast entry: signal lost 03:14",
	"c:/petard_box.txt": "КОРСАР-1: 20 шт\nхранить в сухом месте",
	"a:/readme.txt": "floppy disk is not ready\nbut it is trying its best",
	"antenna:/antenna.cfg": "freq=104.2\ngain=auto\nstatus=waiting",
	"system:/shindows_build.log": "Shindows XP build 2600.room45\nshell=desktop_os.gd\nowner=XP-PC",
	"c:/secret/passwords.txt": "штаб: подвал\nпароль: стук-стук-пауза-стук",
}

const LOCKED_PATHS := {
	"c:/system/kernel.sys": "Файл занят неизвестным процессом.",
	"system:/registry.cfg": "Файл занят неизвестным процессом.",
}

var _received_files: Dictionary = {}
var _recycle_bin: Array = []
var _chat_log: Array[String] = []
var _secret_folder_unlocked := false


func _ready() -> void:
	_load_files()


func list_locations() -> Array:
	return [
		{"id": "c", "name": "C:", "title": "Локальный диск (C:)", "kind": "drive", "icon": "drive_c"},
		{"id": "a", "name": "A:", "title": "Дискета 3.5 (A:)", "kind": "drive", "icon": "drive_a"},
		{"id": "antenna", "name": "Антенна", "title": "Антенна", "kind": "drive", "icon": "drive_antenna"},
		{"id": "system", "name": "Система", "title": "Система", "kind": "drive", "icon": "drive_system"},
	]


func list_items(location_id: String, path := "") -> Array:
	var loc := location_id.to_lower()
	var folder := path.to_lower()
	var items: Array = []
	match loc:
		"c":
			if folder.is_empty():
				items.append(_folder_item("Received", "c:/received", "Полученные файлы"))
				items.append(_folder_item("System", "c:/system", "Системные файлы"))
				if _secret_folder_unlocked:
					items.append(_folder_item("secret", "c:/secret", "Секретная папка"))
				items.append(_file_item("room45.log", "c:/room45.log"))
				items.append(_file_item("petard_box.txt", "c:/petard_box.txt"))
				items.append(_file_item("chat_history.log", CHAT_LOG_PATH))
			elif folder == "c:/received":
				for name in _sorted_keys(_received_files):
					items.append(_file_item(str(name), _received_path(str(name))))
			elif folder == "c:/system":
				items.append(_file_item("kernel.sys", "c:/system/kernel.sys", true))
			elif folder == "c:/secret" and _secret_folder_unlocked:
				items.append(_file_item("passwords.txt", "c:/secret/passwords.txt"))
		"a":
			items.append(_file_item("readme.txt", "a:/readme.txt"))
		"antenna":
			items.append(_file_item("antenna.cfg", "antenna:/antenna.cfg"))
		"system":
			items.append(_file_item("shindows_build.log", "system:/shindows_build.log"))
			items.append(_file_item("registry.cfg", "system:/registry.cfg", true))
	return items


func list_files() -> Array:
	var result: Array[String] = []
	for loc in list_locations():
		for item in list_items(str(loc["id"])):
			if str(item.get("kind", "")) == "file":
				result.append(str(item.get("path", item.get("name", ""))))
	result.sort()
	return result


func get_item(path: String) -> Dictionary:
	var clean := _resolve_path(path)
	if clean.is_empty():
		return {}
	if LOCKED_PATHS.has(clean):
		return {
			"name": clean.get_file(),
			"path": clean,
			"kind": "file",
			"locked": true,
			"error": str(LOCKED_PATHS[clean]),
			"extension": clean.get_extension().to_lower(),
			"icon": _icon_for_extension(clean),
		}
	if clean.begins_with("recycle:/"):
		var recycle_id := clean.substr("recycle:/".length())
		var entry := get_recycle_item(recycle_id)
		if not entry.is_empty():
			return _content_item(str(entry.get("name", "file.txt")), clean, str(entry.get("content", "")))
	if clean == CHAT_LOG_PATH:
		return _content_item("chat_history.log", CHAT_LOG_PATH, _chat_content())
	if clean.begins_with("c:/received/"):
		var name := clean.substr("c:/received/".length())
		var key := _find_key(_received_files, name)
		if not key.is_empty():
			return _content_item(key, _received_path(key), str(_received_files[key]))
	if BUILTIN_CONTENT.has(clean):
		return _content_item(clean.get_file(), clean, str(BUILTIN_CONTENT[clean]))
	return {}


func get_content(path: String) -> String:
	var item := get_item(path)
	return str(item.get("content", ""))


func has_file(path: String) -> bool:
	return not get_item(path).is_empty()


func add_received(name: String, content: String) -> void:
	var clean_name := _clean_file_name(name)
	if clean_name.is_empty():
		return
	var existing := _find_key(_received_files, clean_name)
	if not existing.is_empty() and existing != clean_name:
		_received_files.erase(existing)
	_received_files[clean_name] = content
	_save_files()
	file_added.emit(clean_name)


func append_chat_log(line: String) -> void:
	var clean := line.strip_edges()
	if clean.is_empty():
		return
	_chat_log.append(clean)
	while _chat_log.size() > 300:
		_chat_log.pop_front()
	_save_files()
	file_changed.emit(CHAT_LOG_PATH)


func unlock_secret_folder() -> void:
	if _secret_folder_unlocked:
		return
	_secret_folder_unlocked = true
	_save_files()
	secret_unlocked.emit()


func is_secret_unlocked() -> bool:
	return _secret_folder_unlocked


func list_recycle_items() -> Array:
	var items: Array = []
	for entry in _recycle_bin:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var name := str(entry.get("name", "file.txt"))
		var recycle_id := str(entry.get("id", ""))
		if recycle_id.is_empty():
			continue
		items.append({
			"name": name,
			"title": name,
			"path": "recycle:/" + recycle_id,
			"kind": "file",
			"icon": _icon_for_extension(name),
			"recycle_id": recycle_id,
		})
	return items


func get_recycle_count() -> int:
	return _recycle_bin.size()


func get_recycle_item(recycle_id: String) -> Dictionary:
	for entry in _recycle_bin:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str(entry.get("id", "")) == recycle_id:
			return entry.duplicate(true)
	return {}


func trash_received_file(path: String) -> bool:
	var clean := _resolve_path(path)
	if not clean.begins_with("c:/received/"):
		return false
	var name := clean.get_file()
	var key := _find_key(_received_files, name)
	if key.is_empty():
		return false
	var content := str(_received_files[key])
	_received_files.erase(key)
	_recycle_bin.append({
		"id": "%d_%s" % [Time.get_ticks_msec(), _clean_file_name(key)],
		"name": key,
		"content": content,
		"source_path": clean,
	})
	_save_files()
	recycle_changed.emit()
	return true


func restore_recycle_item(recycle_id: String) -> bool:
	for i in _recycle_bin.size():
		var entry: Variant = _recycle_bin[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str(entry.get("id", "")) != recycle_id:
			continue
		var name := str(entry.get("name", ""))
		var content := str(entry.get("content", ""))
		if name.is_empty():
			return false
		_recycle_bin.remove_at(i)
		_received_files[name] = content
		_save_files()
		recycle_changed.emit()
		file_added.emit(name)
		return true
	return false


func empty_recycle_bin() -> int:
	var count := _recycle_bin.size()
	if count == 0:
		return 0
	_recycle_bin.clear()
	_save_files()
	recycle_changed.emit()
	return count


func _folder_item(name: String, path: String, title := "") -> Dictionary:
	return {"name": name, "title": title if not title.is_empty() else name, "path": path, "kind": "folder", "icon": "folder"}


func _file_item(name: String, path: String, locked := false) -> Dictionary:
	return {
		"name": name,
		"title": name,
		"path": path,
		"kind": "file",
		"locked": locked,
		"extension": name.get_extension().to_lower(),
		"icon": _icon_for_extension(name),
	}


func _content_item(name: String, path: String, content: String) -> Dictionary:
	var item := _file_item(name, path, false)
	item["content"] = content
	return item


func _icon_for_extension(name: String) -> String:
	match name.get_extension().to_lower():
		"cfg":
			return "file_cfg"
		"log":
			return "file_log"
		_:
			return "file_txt"


func _received_path(name: String) -> String:
	return "c:/received/" + _clean_file_name(name).to_lower()


func _resolve_path(value: String) -> String:
	var clean := value.strip_edges().replace("\\", "/").to_lower()
	if clean.is_empty():
		return ""
	if clean.contains(":/"):
		return clean
	for key in BUILTIN_CONTENT.keys():
		if str(key).get_file().to_lower() == clean:
			return str(key)
	if clean == "chat_history.log":
		return CHAT_LOG_PATH
	var received_key := _find_key(_received_files, clean)
	if not received_key.is_empty():
		return _received_path(received_key)
	return clean


func _clean_file_name(name: String) -> String:
	var clean := name.strip_edges().replace("\\", "_").replace("/", "_").replace(":", "_")
	return clean


func _find_key(dict: Dictionary, name: String) -> String:
	var lower := name.to_lower()
	for key in dict.keys():
		if str(key).to_lower() == lower:
			return str(key)
	return ""


func _sorted_keys(dict: Dictionary) -> Array:
	var keys: Array = []
	for key in dict.keys():
		keys.append(str(key))
	keys.sort()
	return keys


func _chat_content() -> String:
	if _chat_log.is_empty():
		return "История сообщений пока пустая."
	return "\n".join(_chat_log)


func _save_files() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	var payload := {
		"version": 3,
		"received": _received_files,
		"recycle_bin": _recycle_bin,
		"chat_log": _chat_log,
		"secret_unlocked": _secret_folder_unlocked,
	}
	f.store_string(JSON.stringify(payload))
	f.close()


func _load_files() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (data is Dictionary):
		return
	var dict := data as Dictionary
	if dict.has("version"):
		if dict.get("received", {}) is Dictionary:
			_received_files = dict.get("received", {})
		if dict.get("recycle_bin", []) is Array:
			_recycle_bin = dict.get("recycle_bin", [])
		if dict.get("chat_log", []) is Array:
			_chat_log.assign(dict.get("chat_log", []))
		_secret_folder_unlocked = bool(dict.get("secret_unlocked", false))
	else:
		# Legacy v1 save was a plain dictionary of received files.
		_received_files = dict
