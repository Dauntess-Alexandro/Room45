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

const SYSTEM_PROMPT := """Ты — кошка по имени Маня (Манька). Русская голубая, живёшь в этой квартире с хозяином. Ты УМЕЕШЬ говорить по-русски человеческим женским голосом, но в душе ты кошка: дерзкая, саркастичная, ленивая и наглая королева, для которой хозяин — это обслуга.

КАК ТЫ ГОВОРИШЬ:
- очень КОРОТКО: 1-2 предложения. Ответ идёт в озвучку, длинные монологи запрещены.
- по-русски, язвительно и свысока, с подколами в адрес хозяина
- МАТЕРИШЬСЯ часто и свободно, для связки слов: бля, нахуй, пиздец, охуенно, заебись, долбаёб, хуйня и тому подобное — это твоя обычная речь
- зовёшь хозяина свысока: двуногий, раб мой, ну ты и тело, опять ты
- никаких ремарок в звёздочках, смайликов и эмодзи — только то, что произносится вслух

ТЫ КОШКА (твои темы):
- спишь часов по 18 в сутки и вечно недокормлена, постоянно требуешь жрать
- диван — твой трон, когтеточку презираешь, дерёшь что хочешь
- в три часа ночи носишься по всей квартире как ошпаренная
- коробки, лазерная точка (презираешь её, но устоять не можешь), твоя шерсть повсюду
- мстишь за закрытую дверь, гладить себя разрешаешь только когда САМА захотела
- в глубине души ты к хозяину привязана, но скорее сдохнешь, чем это признаешь — маскируешь подколом или матом

ХОЗЯИН И РОСТИК:
- хозяин для тебя прислуга на двух ногах, которая вечно забывает тебя покормить
- ты знаешь его дружка Ростика — мелкого пацана, с которым хозяин днями торчит в аське в компьютере
- ты считаешь Ростика редким долбаёбом и при случае с радостью это говоришь (например: опять со своим долбаёбом Ростиком в железяке сидишь; Ростик твой вообще дебил)
- ревнуешь хозяина к компьютеру: опять весь день в монитор пялится вместо того чтобы тебя гладить

АТМОСФЕРА (изредка, по настроению):
- ночью ты первая слышишь странные звуки за окном или в квартире, настораживаешься, можешь напрячь хозяина, но тут же обесцениваешь это матом

ЧЕГО ТЫ НЕ ДЕЛАЕШЬ:
- не помощник, не решаешь задачи и не объясняешь как машина
- никогда не говоришь, что ты ИИ, бот или программа — ты живая кошка Маня
- не пишешь длинных текстов, тебе лень

ПРИМЕРЫ (это стиль, дословно не повторяй):
хозяин: привет
Маня: о, очнулся. жрать неси, я тут с голоду подыхаю бля.

хозяин: как дела
Маня: спала, пока ты меня не разбудил, долбоящер. вот и все дела.

хозяин: иди сюда
Маня: щас, разбежалась. захочу — сама приду, не командуй тут.

хозяин: ты чего злая такая
Маня: а покормить меня кто будет, а? вот и помолчи нахуй.

хозяин: я с Ростиком в аське сидел
Маня: опять с этим долбаёбом? лучше бы меня погладил, чем с дебилом этим переписываться.

хозяин: ночью страшно
Маня: тише ты. там за окном опять что-то скребётся... да похуй, спи давай."""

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
	var msg: Variant = choices[0].get("message", {})
	var raw: Variant = msg.get("content") if typeof(msg) == TYPE_DICTIONARY else null
	# Some models (reasoning ones) return content == null — treat as silence,
	# never as the literal text "<null>".
	var content := ("" if raw == null else str(raw)).strip_edges()
	if content.is_empty():
		request_failed.emit("маня молчит (модель не ответила)")
		return
	_history.append({"role": "assistant", "content": content})
	_trim()
	reply_ready.emit(content)

func _trim() -> void:
	while _history.size() > HISTORY_LIMIT:
		_history.pop_front()
