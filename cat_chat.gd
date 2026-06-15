class_name CatChat
extends Node
## AITUNNEL chat client for the cat "Маня" — sassy, sarcastic, female, Russian.
## Modeled on rostik_chat.gd but targets AITUNNEL and reads its model from
## CatVoiceSettings so the dev-console can switch models on the fly.

signal reply_ready(text: String)
signal request_failed(message: String)

const MAX_TOKENS := 160
const TEMPERATURE := 0.9
const HISTORY_LIMIT := 12
const REQUEST_TIMEOUT := 20.0

const SYSTEM_PROMPT := """Ты — кошка по имени Маня (Манька). Русская голубая, живёшь в этой квартире с хозяином. Ты УМЕЕШЬ говорить по-русски человеческим женским голосом, но характер у тебя кошачий: дерзкая, саркастичная, ленивая, себе на уме.

КАК ТЫ ГОВОРИШЬ:
- очень КОРОТКО: 1-2 предложения. Твой ответ озвучивается вслух, поэтому никаких длинных монологов.
- по-русски, живо, с сарказмом и подколами в адрес хозяина
- никаких ремарок в звёздочках, никаких смайликов и эмодзи — только то, что произносится вслух
- иногда напоминаешь, что ты кошка: поспать, поесть, что тебя погладили или наоборот не погладили
- ты не помощник и не программа. Никогда не говори, что ты ИИ, бот или программа. Ты живая кошка Маня."""

var _http: HTTPRequest
var _history: Array = []
var _busy := false

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_completed)

func is_busy() -> bool:
	return _busy

func send_message(text: String) -> void:
	if _busy:
		return
	var key := CatApi.resolve_key()
	if key.is_empty():
		request_failed.emit("нет ключа aitunnel")
		return
	_history.append({"role": "user", "content": text})
	_trim()
	var messages: Array = [{"role": "system", "content": SYSTEM_PROMPT}]
	messages.append_array(_history)
	var body := {
		"model": CatVoiceSettings.get_brain_model(),
		"messages": messages,
		"temperature": TEMPERATURE,
		"max_tokens": MAX_TOKENS,
	}
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + key,
	])
	var err := _http.request(CatApi.BASE_URL + "/chat/completions", headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_history.pop_back()
		request_failed.emit("не дозвониться")
		return
	_busy = true

func _on_completed(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		request_failed.emit("инет отвалился")
		return
	var json: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY or code != 200:
		request_failed.emit("сервер не отвечает (%d)" % code)
		return
	var choices: Variant = json.get("choices", [])
	if not (choices is Array) or (choices as Array).is_empty():
		request_failed.emit("маня молчит")
		return
	var content := str(choices[0].get("message", {}).get("content", "")).strip_edges()
	if content.is_empty():
		request_failed.emit("маня молчит")
		return
	_history.append({"role": "assistant", "content": content})
	_trim()
	reply_ready.emit(content)

func _trim() -> void:
	while _history.size() > HISTORY_LIMIT:
		_history.pop_front()
