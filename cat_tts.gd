class_name CatTTS
extends Node
## Yandex SpeechKit text-to-speech for the cat — a native Russian female voice.
## Returns an AudioStreamWAV (raw 16-bit PCM) the cat plays from a positional speaker.
##
## Credentials live in res://yandex_key.txt (gitignored), two lines:
##   line 1: API key (Api-Key ...)
##   line 2: folder id (b1g...)

signal speech_ready(stream: AudioStreamWAV)
signal failed(message: String)

const URL := "https://tts.api.cloud.yandex.net/speech/v1/tts:synthesize"
const VOICE := "alena"        # female; alternatives: jane, omazh (sassier with emotion=evil)
const EMOTION := "good"       # alena: neutral|good ; jane/omazh also support evil
const SPEED := "1.0"
const SAMPLE_RATE := 48000
const REQUEST_TIMEOUT := 20.0
const KEY_FILE := "res://yandex_key.txt"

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
		failed.emit("нет ключа yandex")
		return
	var body := "text=%s&lang=ru-RU&voice=%s&emotion=%s&speed=%s&format=lpcm&sampleRateHertz=%d&folderId=%s" % [
		text.uri_encode(), VOICE, EMOTION, SPEED, SAMPLE_RATE, String(creds["folder"]).uri_encode()
	]
	var headers := PackedStringArray([
		"Content-Type: application/x-www-form-urlencoded",
		"Authorization: Api-Key " + String(creds["key"]),
	])
	var err := _http.request(URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		failed.emit("не дозвониться")
		return
	_busy = true

func _on_completed(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty():
		failed.emit("голос не пришёл (%d)" % code)
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = body
	speech_ready.emit(stream)

## Reads API key (line 1) and folder id (line 2) from yandex_key.txt.
func _resolve_creds() -> Dictionary:
	if not FileAccess.file_exists(KEY_FILE):
		return {}
	var f := FileAccess.open(KEY_FILE, FileAccess.READ)
	if f == null:
		return {}
	var key := f.get_line().strip_edges()
	var folder := f.get_line().strip_edges()
	f.close()
	if key.is_empty() or folder.is_empty() or key.begins_with("PASTE"):
		return {}
	return {"key": key, "folder": folder}
