class_name CatApi
extends RefCounted
## Shared AITUNNEL config + key lookup for the cat's voice pipeline.
## One OpenAI-compatible key powers STT, chat and TTS.

const BASE_URL := "https://api.aitunnel.ru/v1"
const KEY_FILE := "res://aitunnel_key.txt"

## Lookup order: env AITUNNEL_API_KEY, then res://aitunnel_key.txt.
static func resolve_key() -> String:
	var env := OS.get_environment("AITUNNEL_API_KEY").strip_edges()
	if not env.is_empty():
		return env
	if FileAccess.file_exists(KEY_FILE):
		var f := FileAccess.open(KEY_FILE, FileAccess.READ)
		if f != null:
			var k := f.get_as_text().strip_edges()
			f.close()
			return k
	return ""
