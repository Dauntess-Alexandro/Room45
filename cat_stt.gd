class_name CatSTT
extends Node
## Records the microphone while push-to-talk is held, packs it into a 16-bit
## mono WAV, and sends it to AITUNNEL transcription. Emits the recognised text.

signal transcribed(text: String)
signal failed(message: String)

const MODEL := "whisper-large-v3-turbo"
const BUS_NAME := "CatMic"
const REQUEST_TIMEOUT := 25.0
const MAX_SECONDS := 15.0
const MIN_FRAMES := 1000   # ignore tiny/empty recordings

var _http: HTTPRequest
var _mic_player: AudioStreamPlayer
var _capture: AudioEffectCapture
var _bus_idx := -1
var _recording := false
var _frames: PackedVector2Array = PackedVector2Array()
var _elapsed := 0.0

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	_setup_bus()

func _setup_bus() -> void:
	_bus_idx = AudioServer.get_bus_index(BUS_NAME)
	if _bus_idx == -1:
		AudioServer.add_bus()
		_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_idx, BUS_NAME)
		_capture = AudioEffectCapture.new()
		AudioServer.add_bus_effect(_bus_idx, _capture)
		AudioServer.set_bus_mute(_bus_idx, true)   # don't echo the mic to the speakers
	else:
		_capture = AudioServer.get_bus_effect(_bus_idx, 0) as AudioEffectCapture
	_mic_player = AudioStreamPlayer.new()
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = BUS_NAME
	add_child(_mic_player)

func start() -> void:
	if _recording:
		return
	_frames = PackedVector2Array()
	_elapsed = 0.0
	_capture.clear_buffer()
	_mic_player.play()
	_recording = true

func stop() -> void:
	if not _recording:
		return
	_recording = false
	_pull_frames()
	_mic_player.stop()
	if _frames.size() < MIN_FRAMES:
		failed.emit("не расслышала")
		return
	_send(_frames)

func _process(delta: float) -> void:
	if not _recording:
		return
	_pull_frames()
	_elapsed += delta
	if _elapsed >= MAX_SECONDS:
		stop()

func _pull_frames() -> void:
	var n := _capture.get_frames_available()
	if n > 0:
		_frames.append_array(_capture.get_buffer(n))

func _send(frames: PackedVector2Array) -> void:
	var key := CatApi.resolve_key()
	if key.is_empty():
		failed.emit("нет ключа")
		return
	var rate := int(AudioServer.get_mix_rate())
	var wav := _frames_to_wav(frames, rate)
	var boundary := "----Room45Cat%d" % Time.get_ticks_msec()
	var pre := ""
	pre += "--%s\r\n" % boundary
	pre += "Content-Disposition: form-data; name=\"model\"\r\n\r\n%s\r\n" % MODEL
	pre += "--%s\r\n" % boundary
	pre += "Content-Disposition: form-data; name=\"language\"\r\n\r\nru\r\n"
	pre += "--%s\r\n" % boundary
	pre += "Content-Disposition: form-data; name=\"response_format\"\r\n\r\njson\r\n"
	pre += "--%s\r\n" % boundary
	pre += "Content-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"\r\n"
	pre += "Content-Type: audio/wav\r\n\r\n"
	var post := "\r\n--%s--\r\n" % boundary
	var data := PackedByteArray()
	data.append_array(pre.to_utf8_buffer())
	data.append_array(wav)
	data.append_array(post.to_utf8_buffer())
	var headers := PackedStringArray([
		"Content-Type: multipart/form-data; boundary=" + boundary,
		"Authorization: Bearer " + key,
	])
	var err := _http.request_raw(CatApi.BASE_URL + "/audio/transcriptions", headers, HTTPClient.METHOD_POST, data)
	if err != OK:
		failed.emit("не дозвониться")

func _on_completed(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		failed.emit("не расслышала (%d)" % code)
		return
	var json: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY:
		failed.emit("не расслышала")
		return
	var text := str(json.get("text", "")).strip_edges()
	if text.is_empty():
		failed.emit("не расслышала")
		return
	transcribed.emit(text)

## Stereo float frames -> mono 16-bit PCM WAV bytes.
func _frames_to_wav(frames: PackedVector2Array, rate: int) -> PackedByteArray:
	var pcm := PackedByteArray()
	pcm.resize(frames.size() * 2)
	var i := 0
	for f in frames:
		var mono := clampf((f.x + f.y) * 0.5, -1.0, 1.0)
		pcm.encode_s16(i, int(mono * 32767.0))
		i += 2
	return _wrap_wav(pcm, rate)

func _wrap_wav(pcm: PackedByteArray, rate: int) -> PackedByteArray:
	var data_len := pcm.size()
	var out := PackedByteArray()
	out.append_array("RIFF".to_ascii_buffer())
	out.append_array(_u32(36 + data_len))
	out.append_array("WAVE".to_ascii_buffer())
	out.append_array("fmt ".to_ascii_buffer())
	out.append_array(_u32(16))         # PCM fmt chunk size
	out.append_array(_u16(1))          # format = PCM
	out.append_array(_u16(1))          # channels = mono
	out.append_array(_u32(rate))       # sample rate
	out.append_array(_u32(rate * 2))   # byte rate = rate * channels * bytes
	out.append_array(_u16(2))          # block align
	out.append_array(_u16(16))         # bits per sample
	out.append_array("data".to_ascii_buffer())
	out.append_array(_u32(data_len))
	out.append_array(pcm)
	return out

func _u16(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(2)
	b.encode_u16(0, v)
	return b

func _u32(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, v)
	return b
