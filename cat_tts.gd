class_name CatTTS
extends Node
## ElevenLabs text-to-speech for the cat — a lively, natural female voice
## (far less robotic than the old Yandex v1 voice). Returns an AudioStreamMP3
## the cat plays from a positional speaker.
##
## Credentials live in res://elevenlabs_key.txt (gitignored):
##   line 1: API key (starts with "sk_...")
##   line 2: voice id (optional) — paste one from your ElevenLabs "Voice Library"
##           to change Маня's voice WITHOUT touching code. For a native Russian
##           accent, add a Russian voice to your account and put its id here.
##           If line 2 is empty, DEFAULT_VOICE is used.

signal speech_ready(stream: AudioStream)
signal failed(message: String)

const BASE_URL := "https://api.elevenlabs.io/v1/text-to-speech/"
const DEFAULT_VOICE := "FGY2WhTYpPnrIDTdsKH5"  # "Laura" — premade female, sassy/quirky; swap via line 2
const MODEL := "eleven_multilingual_v2"        # natural multilingual voice, handles Russian
const OUTPUT_FORMAT := "mp3_44100_128"         # MP3 works on the free tier
const REQUEST_TIMEOUT := 25.0
const KEY_FILE := "res://elevenlabs_key.txt"

# Voice character — tuned for a sassy, expressive cat rather than a flat reader.
const STABILITY := 0.4          # lower = more emotion/variation
const SIMILARITY := 0.8
const STYLE := 0.45             # exaggerate the voice's own style a bit
const SPEAKER_BOOST := true

var _http: HTTPRequest
var _busy := false

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_completed)

func is_busy() -> bool:
	return _busy

func synthesize(text: String) -> void:
	if _busy or text.strip_edges().is_empty():
		return
	var creds := _resolve_creds()
	if creds.is_empty():
		failed.emit("нет ключа elevenlabs")
		return
	var url := BASE_URL + String(creds["voice"]) + "?output_format=" + OUTPUT_FORMAT
	var payload := {
		"text": text,
		"model_id": MODEL,
		"voice_settings": {
			"stability": STABILITY,
			"similarity_boost": SIMILARITY,
			"style": STYLE,
			"use_speaker_boost": SPEAKER_BOOST,
		},
	}
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: audio/mpeg",
		"xi-api-key: " + String(creds["key"]),
	])
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		failed.emit("не дозвониться")
		return
	_busy = true

func _on_completed(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty():
		failed.emit("голос не пришёл (%d)" % code)
		return
	var stream := AudioStreamMP3.new()
	stream.data = body
	speech_ready.emit(stream)

## Reads API key (line 1) and optional voice id (line 2) from elevenlabs_key.txt.
## Env ELEVENLABS_API_KEY overrides the key if set.
func _resolve_creds() -> Dictionary:
	var key := OS.get_environment("ELEVENLABS_API_KEY").strip_edges()
	var voice := DEFAULT_VOICE
	if FileAccess.file_exists(KEY_FILE):
		var f := FileAccess.open(KEY_FILE, FileAccess.READ)
		if f != null:
			var line1 := f.get_line().strip_edges()
			var line2 := f.get_line().strip_edges()
			f.close()
			if key.is_empty():
				key = line1
			if not line2.is_empty() and not line2.begins_with("PASTE"):
				voice = line2
	if key.is_empty() or key.begins_with("PASTE"):
		return {}
	return {"key": key, "voice": voice}
