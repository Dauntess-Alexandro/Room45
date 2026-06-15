class_name CatTTS
extends Node
## AITUNNEL text-to-speech for the cat. Asks for MP3 and returns an
## AudioStreamMP3 the cat can play from a positional speaker.

signal speech_ready(stream: AudioStreamMP3)
signal failed(message: String)

const MODEL := "gpt-4o-mini-tts"
const VOICE := "nova"
const INSTRUCTIONS := "Говори по-русски женским голосом: дерзко, лениво и с сарказмом, как избалованная кошка."
const REQUEST_TIMEOUT := 20.0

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
	var key := CatApi.resolve_key()
	if key.is_empty():
		failed.emit("нет ключа")
		return
	var body := {
		"model": MODEL,
		"voice": VOICE,
		"input": text,
		"instructions": INSTRUCTIONS,
		"response_format": "mp3",
	}
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + key,
	])
	var err := _http.request(CatApi.BASE_URL + "/audio/speech", headers, HTTPClient.METHOD_POST, JSON.stringify(body))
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
