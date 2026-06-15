class_name IcqApp
extends Control
## Windowed ICQ-style chat app for Shindows XP.

signal attention
signal world_event(name: String)
signal notification_requested(title: String, body: String, kind: String, payload: Dictionary)

const RostikChatScript := preload("res://rostik_chat.gd")

const TYPING_BASE := "Ростик печатает"
const ERASE_BASE := "Ростик стирает"
const BURST_PAUSE_MIN := 1.4
const BURST_PAUSE_MAX := 3.0
const ERASE_CHANCE := 0.22
const MAX_LOG_LINES := 48
const AWAY_DELAY := 36.0

var _file_store
var _chat: RostikChat
var _using_shared_chat := false
var _audio: AudioStreamPlayer
var _away_timer: Timer
var _log: RichTextLabel
var _status: Label
var _input: LineEdit
var _send_button: Button
var _history: Array[String] = []
var _chat_waiting := false
var _typing_id := 0
var _delivery_id := 0
var _beep_id := 0
var _window_active := false
var _online := true


func setup(file_store) -> void:
	_file_store = file_store


func use_shared_chat(chat: RostikChat) -> void:
	_chat = chat
	_using_shared_chat = true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_setup_audio()
	_setup_status_timer()
	_setup_chat()
	_connect_to_rostik()


func _exit_tree() -> void:
	_online = false
	_delivery_id += 1
	_typing_id += 1
	if not _using_shared_chat and _chat != null:
		_chat.cancel()


func is_waiting_for_reply() -> bool:
	return _chat_waiting


func handle_rostik_reply(text: String) -> void:
	_on_rostik_reply(text)


func handle_rostik_error(message: String) -> void:
	_on_rostik_error(message)


func display_inbox(messages: Array) -> void:
	for item in messages:
		var text := str(item).strip_edges()
		if not text.is_empty():
			_on_rostik_reply(text)


func set_window_active(active: bool) -> void:
	_window_active = active


func grab_input_focus() -> void:
	if _input != null and _input.editable:
		_input.grab_focus()


func _build_ui() -> void:
	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.93, 0.95, 0.89)
	bg_style.border_color = Color(0.45, 0.55, 0.43)
	bg_style.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	bg.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)

	var title := Label.new()
	title.text = "Аська: Ростик"
	title.add_theme_color_override("font_color", Color(0.07, 0.16, 0.08))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_status = Label.new()
	_status.text = "не в сети"
	_status.add_theme_color_override("font_color", Color(0.16, 0.36, 0.18))
	header.add_child(_status)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = false
	_log.scroll_active = true
	_log.scroll_following = true
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_color_override("default_color", Color(0.08, 0.16, 0.07))
	_log.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.6))
	_log.add_theme_constant_override("shadow_offset_x", 1)
	_log.add_theme_constant_override("shadow_offset_y", 1)
	var log_bg := StyleBoxFlat.new()
	log_bg.bg_color = Color(0.99, 1.0, 0.95)
	log_bg.border_color = Color(0.55, 0.62, 0.51)
	log_bg.set_border_width_all(1)
	_log.add_theme_stylebox_override("normal", log_bg)
	box.add_child(_log)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)

	_input = LineEdit.new()
	_input.placeholder_text = "сообщение Ростику..."
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(_handle_chat_input)
	row.add_child(_input)

	_send_button = Button.new()
	_send_button.text = "Отправить"
	_send_button.pressed.connect(func(): _handle_chat_input(_input.text))
	row.add_child(_send_button)


func _setup_audio() -> void:
	_audio = AudioStreamPlayer.new()
	_audio.name = "IcqAudio"
	add_child(_audio)


func _setup_status_timer() -> void:
	_away_timer = Timer.new()
	_away_timer.name = "RostikAwayTimer"
	_away_timer.one_shot = true
	_away_timer.wait_time = AWAY_DELAY
	_away_timer.timeout.connect(_on_away_timeout)
	add_child(_away_timer)


func _setup_chat() -> void:
	if _chat == null:
		_chat = RostikChatScript.new()
		_chat.name = "RostikChat"
		add_child(_chat)
		_chat.reply_ready.connect(_on_rostik_reply)
		_chat.request_failed.connect(_on_rostik_error)


func _connect_to_rostik() -> void:
	_online = true
	_chat_waiting = false
	_write("* dialing rostik...")
	_write("* online — Ростик в сети")
	_set_status_online()
	_reset_away_timer()
	if _chat != null and _chat.is_busy():
		_chat_waiting = true
		_set_status_typing()
		_start_typing_indicator()
	if _input != null:
		_input.editable = true
	if _send_button != null:
		_send_button.disabled = false


func _disconnect_from_rostik() -> void:
	_online = false
	_chat_waiting = false
	_delivery_id += 1
	_stop_typing_indicator()
	if _chat != null:
		_chat.cancel()
	_set_status("Ростик [оффлайн]")
	_write("* disconnected from rostik")
	if _input != null:
		_input.editable = false
	if _send_button != null:
		_send_button.disabled = true


func _handle_chat_input(text: String) -> void:
	text = text.strip_edges()
	if text.is_empty() or not _online:
		return
	var lower := text.to_lower()
	if lower == "пока" or lower == "bye" or lower == "/exit" or lower == "exit":
		_disconnect_from_rostik()
		_input.clear()
		return
	if _chat_waiting:
		_write("(Ростик ещё печатает...)")
		_input.clear()
		return
	_write("[%s] you> %s" % [_now(), text])
	_input.clear()
	_play_send_blip()
	_reset_away_timer()
	_chat_waiting = true
	_set_status_typing()
	_start_typing_indicator()
	if _chat != null:
		_chat.send_message(text)


func _on_rostik_reply(text: String) -> void:
	_chat_waiting = false
	_stop_typing_indicator()
	if not _online:
		return
	_set_status_online()
	_reset_away_timer()
	var parsed := _parse_rostik(text)
	var segments: Array[String] = []
	if not str(parsed.clean).is_empty():
		segments = _split_messages(str(parsed.clean))
	_deliver_rostik(segments, parsed.files, parsed.events)


func _on_rostik_error(message: String) -> void:
	_chat_waiting = false
	_stop_typing_indicator()
	if not _online:
		return
	_play_error_buzz()
	_set_status("Ростик [молчит подозрительно]")
	_write("* ошибка API/сети: " + message)


func _parse_rostik(text: String) -> Dictionary:
	var files: Dictionary = {}
	var events: Array = []
	var clean := text

	var file_re := RegEx.new()
	file_re.compile("\\[file:([^\\]]+)\\]([\\s\\S]*?)\\[/file\\]")
	for m in file_re.search_all(clean):
		var fname := m.get_string(1).strip_edges()
		var fcontent := m.get_string(2).strip_edges()
		if not fname.is_empty():
			files[fname] = fcontent
	clean = file_re.sub(clean, "", true)

	var ev_re := RegEx.new()
	ev_re.compile("\\[event:([^\\]]+)\\]")
	for m in ev_re.search_all(clean):
		events.append(m.get_string(1).strip_edges().to_lower())
	clean = ev_re.sub(clean, "", true)

	return {"clean": clean.strip_edges(), "files": files, "events": events}


func _split_messages(text: String) -> Array[String]:
	var parts: Array[String] = []
	for chunk in text.split("\n\n", false):
		var c := chunk.strip_edges()
		if not c.is_empty():
			parts.append(c)
	if parts.is_empty():
		parts.append(text.strip_edges())
	while parts.size() > 2:
		parts[1] = parts[1] + "\n" + parts.pop_back()
	return parts


func _deliver_rostik(segments: Array[String], files: Dictionary = {}, events: Array = []) -> void:
	_delivery_id += 1
	var id := _delivery_id
	for index in range(segments.size()):
		if not _is_delivery_current(id):
			return
		if index > 0:
			_chat_waiting = true
			_set_status_typing()
			_start_typing_indicator()
			await get_tree().create_timer(randf_range(BURST_PAUSE_MIN, BURST_PAUSE_MAX)).timeout
			_chat_waiting = false
			_stop_typing_indicator()
			if not _is_delivery_current(id):
				return
			_set_status_online()
			_reset_away_timer()
		await _emit_rostik_segment(segments[index])
		if not _is_delivery_current(id):
			return

	for fname in files:
		if not _is_delivery_current(id):
			return
		await get_tree().create_timer(randf_range(0.8, 1.6)).timeout
		if not _is_delivery_current(id):
			return
		_receive_file(str(fname), str(files[fname]))

	for ev in events:
		if not _is_delivery_current(id):
			return
		await get_tree().create_timer(0.5).timeout
		if not _is_delivery_current(id):
			return
		world_event.emit(str(ev))


func _emit_rostik_segment(segment: String) -> void:
	if segment.length() < 40 and randf() < ERASE_CHANCE:
		_start_erase_indicator()
		await get_tree().create_timer(randf_range(0.7, 1.3)).timeout
		_stop_typing_indicator()
	_play_message_chime()
	for raw_line in segment.split("\n", false):
		var line := raw_line.strip_edges()
		if not line.is_empty():
			_write("[%s] Rostik> %s" % [_now(), line])
			_notify_attention("Аська", line, "icq", {})


func _receive_file(name: String, content: String) -> void:
	if _file_store != null and _file_store.has_method("add_received"):
		_file_store.add_received(name, content)
	_play_message_chime()
	_write("* Ростик отправляет " + name)
	_write("  открой его в Мой компьютер")
	_notify_attention("Новый файл", name, "file", {"path": "c:/received/" + name.to_lower()})


func _start_typing_indicator() -> void:
	_typing_id += 1
	_history.append(TYPING_BASE + "...")
	_trim_history()
	_refresh_log()
	_animate_typing(_typing_id)


func _start_erase_indicator() -> void:
	_typing_id += 1
	_history.append(ERASE_BASE + "...")
	_trim_history()
	_refresh_log()


func _animate_typing(id: int) -> void:
	var dots := 0
	while id == _typing_id and _chat_waiting and _online and is_inside_tree():
		if not _history.is_empty() and (_history[_history.size() - 1] as String).begins_with(TYPING_BASE):
			_history[_history.size() - 1] = TYPING_BASE + ".".repeat(dots)
			_refresh_log()
		dots = (dots + 1) % 4
		await get_tree().create_timer(0.4).timeout


func _stop_typing_indicator() -> void:
	_typing_id += 1
	if _history.is_empty():
		return
	var last := _history[_history.size() - 1] as String
	if last.begins_with(TYPING_BASE) or last.begins_with(ERASE_BASE):
		_history.pop_back()
		_refresh_log()


func _write(line: String) -> void:
	_history.append(line)
	_trim_history()
	_refresh_log()
	if _file_store != null and _file_store.has_method("append_chat_log"):
		_file_store.append_chat_log(line)


func _trim_history() -> void:
	while _history.size() > MAX_LOG_LINES:
		_history.pop_front()


func _refresh_log() -> void:
	if _log == null:
		return
	var lines := PackedStringArray()
	for item in _history:
		lines.append(_format_log_line(item))
	_log.text = "\n".join(lines)


func _format_log_line(raw: String) -> String:
	var color := "234d12"
	var italic := false
	if raw.begins_with(TYPING_BASE) or raw.begins_with(ERASE_BASE):
		color = "6a7a66"
		italic = true
	elif "Rostik>" in raw:
		color = "1f7a1f"
	elif "you>" in raw:
		color = "1265a8"
	elif raw.begins_with("*") or raw.begins_with("(") or raw.begins_with("---"):
		color = "6f7468"
	var esc := raw.replace("[", "[lb]")
	var styled := "[color=#" + color + "]" + esc + "[/color]"
	if italic:
		styled = "[i]" + styled + "[/i]"
	return styled


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text


func _set_status_online() -> void:
	_set_status("Ростик [online]")


func _set_status_typing() -> void:
	_set_status("Ростик [печатает...]")


func _reset_away_timer() -> void:
	if _away_timer == null:
		return
	_away_timer.stop()
	if _online and not _chat_waiting:
		_away_timer.start()


func _on_away_timeout() -> void:
	if _online and not _chat_waiting:
		_set_status("Ростик [отошел]")


func _notify_attention(title := "Аська", body := "Новое сообщение", kind := "icq", payload := {}) -> void:
	notification_requested.emit(title, body, kind, payload)
	if not _window_active:
		attention.emit()


func _is_delivery_current(id: int) -> bool:
	return id == _delivery_id and _online and is_inside_tree()


func _now() -> String:
	return GameClock.time_string(false)


func _play_message_chime() -> void:
	if _audio == null:
		return
	_beep_id += 1
	var beep_id := _beep_id
	var tone_a := 0.06
	var tone_b := 0.11
	var total := tone_a + tone_b
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = total + 0.08
	_audio.stop()
	_audio.stream = generator
	_audio.play()
	var playback := _audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	_push_tone(playback, generator.mix_rate, 660.0, tone_a, 0.16)
	_push_tone(playback, generator.mix_rate, 990.0, tone_b, 0.16)
	_stop_audio_later(beep_id, total + 0.08)


func _play_send_blip() -> void:
	if _audio == null:
		return
	_beep_id += 1
	var beep_id := _beep_id
	var duration := 0.05
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = duration + 0.06
	_audio.stop()
	_audio.stream = generator
	_audio.play()
	var playback := _audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	_push_tone(playback, generator.mix_rate, 520.0, duration, 0.10)
	_stop_audio_later(beep_id, duration + 0.06)


func _play_error_buzz() -> void:
	if _audio == null:
		return
	_beep_id += 1
	var beep_id := _beep_id
	var tone_a := 0.13
	var tone_b := 0.22
	var total := tone_a + tone_b
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = total + 0.08
	_audio.stop()
	_audio.stream = generator
	_audio.play()
	var playback := _audio.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	_push_tone(playback, generator.mix_rate, 311.0, tone_a, 0.15)
	_push_tone(playback, generator.mix_rate, 196.0, tone_b, 0.16)
	_stop_audio_later(beep_id, total + 0.08)


func _push_tone(playback: AudioStreamGeneratorPlayback, rate: float, frequency: float, duration: float, volume: float) -> void:
	var frames := int(rate * duration)
	var attack_frames := maxi(1, int(rate * 0.006))
	var release_frames := maxi(1, int(rate * 0.02))
	for i in range(frames):
		var t := float(i) / rate
		var attack := minf(1.0, float(i) / float(attack_frames))
		var release := minf(1.0, float(frames - i) / float(release_frames))
		var envelope := minf(attack, release)
		var sample := sin(TAU * frequency * t) * volume * envelope
		playback.push_frame(Vector2(sample, sample))


func _stop_audio_later(beep_id: int, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if beep_id == _beep_id and _audio != null:
		_audio.stop()
