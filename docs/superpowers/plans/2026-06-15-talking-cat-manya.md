# Talking Cat «Маня» Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the cat «Маня» wander the whole apartment via a navmesh and — when enabled in the BIOS dev-console — listen to the player on push-to-talk, think, and answer out loud in a sassy female Russian voice, all through one AITUNNEL key.

**Architecture:** One OpenAI-compatible AITUNNEL key powers three leaf clients (`CatSTT` speech→text, `CatChat` text→reply, `CatTTS` text→speech). A `CatVoiceSettings` autoload bridges the in-game computer (dev-console writes the on/off toggle and model) with the 3D world (the cat reads them). The cat node (`cat.gd`) orchestrates: navmesh wandering normally, and on push-to-talk runs STT → Chat → TTS, showing a subtitle via the `CatSubtitle` autoload.

**Tech Stack:** Godot 4.6 (GDScript), `HTTPRequest`, `AudioStreamMicrophone` + `AudioEffectCapture`, `AudioStreamMP3`, `NavigationRegion3D` + `NavigationAgent3D`, AITUNNEL REST API (`https://api.aitunnel.ru/v1`).

---

## Verification note (this project's pattern)

This Godot project has **no unit-test framework**. Per `CLAUDE.md`, every change is verified by **actually running it**: use the `godot` MCP `run_project` on `C:/Room45`, then `get_debug_output` to read prints/errors, plus manual in-editor play where audio/mic/3D are involved. Each task below therefore verifies by launching the project and reading output, not by pytest. "No errors on launch" means `get_debug_output` shows no `SCRIPT ERROR` / parse errors.

---

## File Structure

- Create `cat_voice_settings.gd` — autoload singleton: on/off toggle + brain model, persisted to `user://cat_voice.cfg`.
- Create `cat_api.gd` — tiny shared helper: AITUNNEL base URL + key lookup.
- Create `cat_subtitle.gd` — autoload `CanvasLayer`: bottom-screen subtitle line.
- Create `cat_chat.gd` — AITUNNEL chat client (the "brain"), sassy cat persona.
- Create `cat_tts.gd` — AITUNNEL text-to-speech → `AudioStreamMP3`.
- Create `cat_stt.gd` — mic capture → WAV → AITUNNEL transcription → text.
- Create `navmesh_baker.gd` — bakes the apartment navmesh at runtime.
- Create `aitunnel_key.txt` — the API key (gitignored).
- Modify `cat.gd` — navmesh wandering + voice orchestration + push-to-talk.
- Modify `main.tscn` — add the `NavigationRegion3D` node.
- Modify `desktop_os.gd` — add the `/cat` dev-console command.
- Modify `project.godot` — autoloads, input action `cat_talk`, enable audio input.
- Modify `.gitignore` — ignore `aitunnel_key.txt`.

---

## Task 1: `CatVoiceSettings` autoload (the shared toggle)

**Files:**
- Create: `c:\Room45\cat_voice_settings.gd`
- Modify: `c:\Room45\project.godot` (autoload section, lines 21-24)

- [ ] **Step 1: Create the settings script**

Create `c:\Room45\cat_voice_settings.gd`:

```gdscript
extends Node
## Shared settings for the talking cat "Маня". Bridges the in-game computer
## (the BIOS dev-console writes the on/off toggle and brain model here) and the
## 3D world (the cat reads them here). Persisted so choices survive a restart.

signal enabled_changed(enabled: bool)

const SAVE_PATH := "user://cat_voice.cfg"
const DEFAULT_MODEL := "gpt-4o-mini"

var _enabled := false
var _brain_model := DEFAULT_MODEL

func _ready() -> void:
	_load()

func is_enabled() -> bool:
	return _enabled

func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	_save()
	enabled_changed.emit(_enabled)

func get_brain_model() -> String:
	return _brain_model

func set_brain_model(model: String) -> void:
	var clean := model.strip_edges()
	if clean.is_empty():
		return
	_brain_model = clean
	_save()

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cat", "enabled", _enabled)
	cfg.set_value("cat", "brain_model", _brain_model)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	_enabled = bool(cfg.get_value("cat", "enabled", false))
	_brain_model = str(cfg.get_value("cat", "brain_model", DEFAULT_MODEL))
```

- [ ] **Step 2: Register the autoload**

In `c:\Room45\project.godot`, change the `[autoload]` block (currently lines 21-24) to:

```
[autoload]

DisplaySettings="*res://display_settings.gd"
GameClock="*res://game_clock.gd"
CatVoiceSettings="*res://cat_voice_settings.gd"
```

- [ ] **Step 3: Run and verify no errors**

Use `godot` MCP `run_project` on `C:/Room45`, then `get_debug_output`.
Expected: project launches, no `SCRIPT ERROR`. Then `stop_project`.

- [ ] **Step 4: Commit**

```bash
git add cat_voice_settings.gd project.godot
git commit -m "feat(cat): add CatVoiceSettings autoload (voice toggle + model)"
```

---

## Task 2: `CatApi` helper + key file + gitignore

**Files:**
- Create: `c:\Room45\cat_api.gd`
- Create: `c:\Room45\aitunnel_key.txt`
- Modify: `c:\Room45\.gitignore`

- [ ] **Step 1: Create the API helper**

Create `c:\Room45\cat_api.gd`:

```gdscript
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
```

- [ ] **Step 2: Create the (empty) key file**

Create `c:\Room45\aitunnel_key.txt` containing a single placeholder line:

```
PASTE-YOUR-sk-aitunnel-KEY-HERE
```

(The real key is pasted by the user during execution — see Task 11.)

- [ ] **Step 3: Ignore the key file**

Append to `c:\Room45\.gitignore`:

```
# AITUNNEL API key — never commit this
aitunnel_key.txt
```

- [ ] **Step 4: Run and verify no errors**

`run_project` → `get_debug_output`: no `SCRIPT ERROR`. `stop_project`.
Also confirm `git status` does NOT list `aitunnel_key.txt`.

- [ ] **Step 5: Commit**

```bash
git add cat_api.gd .gitignore
git commit -m "feat(cat): add CatApi helper + ignore aitunnel_key.txt"
```

---

## Task 3: `CatSubtitle` autoload (on-screen line)

**Files:**
- Create: `c:\Room45\cat_subtitle.gd`
- Modify: `c:\Room45\project.godot` (autoload section)

- [ ] **Step 1: Create the subtitle layer**

Create `c:\Room45\cat_subtitle.gd`:

```gdscript
extends CanvasLayer
## Bottom-screen subtitle for the cat's conversation. Autoloaded so any script
## can call CatSubtitle.show_line(text). Auto-hides after a few seconds.

var _label: Label
var _timer: Timer

func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = -130
	_label.offset_bottom = -40
	_label.offset_left = 60
	_label.offset_right = -60
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 26)
	_label.visible = false
	add_child(_label)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_hide)

func show_line(text: String, seconds := 5.0) -> void:
	_label.text = text
	_label.visible = true
	_timer.start(seconds)

func _hide() -> void:
	_label.visible = false
```

- [ ] **Step 2: Register the autoload**

In `c:\Room45\project.godot` `[autoload]`, add one line after `CatVoiceSettings`:

```
CatSubtitle="*res://cat_subtitle.gd"
```

- [ ] **Step 3: Run and verify no errors**

`run_project` → `get_debug_output`: no `SCRIPT ERROR`. `stop_project`.

- [ ] **Step 4: Commit**

```bash
git add cat_subtitle.gd project.godot
git commit -m "feat(cat): add CatSubtitle autoload for conversation captions"
```

---

## Task 4: `CatChat` (the brain)

**Files:**
- Create: `c:\Room45\cat_chat.gd`

- [ ] **Step 1: Create the chat client**

Create `c:\Room45\cat_chat.gd`:

```gdscript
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
```

- [ ] **Step 2: Run and verify no errors**

`run_project` → `get_debug_output`: no `SCRIPT ERROR` (the class compiles; it isn't called yet). `stop_project`.

- [ ] **Step 3: Commit**

```bash
git add cat_chat.gd
git commit -m "feat(cat): add CatChat AITUNNEL brain with sassy Маня persona"
```

---

## Task 5: `CatTTS` (the voice)

**Files:**
- Create: `c:\Room45\cat_tts.gd`

- [ ] **Step 1: Create the TTS client**

Create `c:\Room45\cat_tts.gd`:

```gdscript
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
```

- [ ] **Step 2: Run and verify no errors**

`run_project` → `get_debug_output`: no `SCRIPT ERROR`. `stop_project`.

- [ ] **Step 3: Commit**

```bash
git add cat_tts.gd
git commit -m "feat(cat): add CatTTS AITUNNEL voice (gpt-4o-mini-tts, nova)"
```

---

## Task 6: `CatSTT` (the ears) + enable audio input

**Files:**
- Create: `c:\Room45\cat_stt.gd`
- Modify: `c:\Room45\project.godot` (add audio input setting)

- [ ] **Step 1: Enable microphone input in project settings**

In `c:\Room45\project.godot`, add a new section (after the `[application]` block, anywhere top-level is fine):

```
[audio]

driver/enable_input=true
```

- [ ] **Step 2: Create the STT client**

Create `c:\Room45\cat_stt.gd`:

```gdscript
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
```

- [ ] **Step 3: Run and verify no errors**

`run_project` → `get_debug_output`: no `SCRIPT ERROR`. The mic bus is created at load; confirm no audio errors. `stop_project`.

- [ ] **Step 4: Commit**

```bash
git add cat_stt.gd project.godot
git commit -m "feat(cat): add CatSTT mic capture + AITUNNEL transcription"
```

---

## Task 7: Apartment navmesh + runtime baker

**Files:**
- Create: `c:\Room45\navmesh_baker.gd`
- Modify: `c:\Room45\main.tscn` (add a `NavigationRegion3D` node at the root)

- [ ] **Step 1: Create the runtime baker**

Create `c:\Room45\navmesh_baker.gd`:

```gdscript
extends NavigationRegion3D
## Bakes a walkable navmesh from the whole apartment's visible geometry at
## runtime, so the cat can roam every room without us hand-baking in the editor.

func _ready() -> void:
	var nav := navigation_mesh
	if nav == null:
		push_warning("navmesh_baker: no NavigationMesh assigned")
		return
	var source := NavigationMeshSourceGeometryData3D.new()
	# Parse geometry from the level root (our parent), i.e. the whole apartment.
	NavigationServer3D.parse_source_geometry_data(nav, source, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	set_navigation_mesh(nav)
	print("navmesh_baker: baked ", nav.get_polygon_count(), " polygons")
```

- [ ] **Step 2: Add the NavigationRegion3D to main.tscn**

The cat node lives under the `Zal` room (see `main.tscn:1033`). The navmesh must cover the apartment, so add the region at the scene root.

First, in `main.tscn`, register the new script as an `ext_resource`. Near the other script ext_resources (e.g. line 65 where `cat.gd` is registered), add:

```
[ext_resource type="Script" path="res://navmesh_baker.gd" id="61_navbaker"]
```

Then add a node block at the root level (place it right after the root node's first children, e.g. just before the `[node name="Zal" ...]` block). The `NavigationMesh` sub-resource is declared inline:

```
[sub_resource type="NavigationMesh" id="CatNavMesh"]
geometry_parsed_geometry_type = 0
geometry_source_geometry_mode = 0
cell_size = 0.1
cell_height = 0.1
agent_radius = 0.18
agent_height = 0.3
agent_max_climb = 0.1
agent_max_slope = 30.0

[node name="CatNavRegion" type="NavigationRegion3D" parent="."]
navigation_mesh = SubResource("CatNavMesh")
script = ExtResource("61_navbaker")
```

Notes for the implementer:
- `geometry_parsed_geometry_type = 0` means **mesh instances** (parse visible meshes — robust because every room has visible geometry, including the floor).
- Put the `[sub_resource ...]` block up with the other `[sub_resource]` blocks (they live above the `[node ...]` blocks in a `.tscn`); put the `[node ...]` block among the other root-child node blocks. Keep the existing file ordering valid: all `ext_resource` at top, then `sub_resource`, then `node`.
- Use an `id` for the ext_resource that is not already taken in the file (check existing ids; `61_navbaker` is suggested but verify uniqueness).

- [ ] **Step 3: Run and verify the bake**

`run_project` → `get_debug_output`.
Expected: a line like `navmesh_baker: baked 30 polygons` (any non-zero count). No `SCRIPT ERROR`.
If it prints `baked 0 polygons`: the geometry wasn't parsed — try `geometry_parsed_geometry_type = 1` (static colliders) in the sub-resource, re-run. If still 0, fall back to a manual editor bake: open `main.tscn` in the Godot editor, select `CatNavRegion`, press **"Bake NavigationMesh"** in the toolbar, save the scene.
`stop_project`.

- [ ] **Step 4: Commit**

```bash
git add navmesh_baker.gd main.tscn
git commit -m "feat(cat): add apartment navmesh baked at runtime"
```

---

## Task 8: Rewrite `cat.gd` — navmesh wandering + voice orchestration + push-to-talk

**Files:**
- Modify: `c:\Room45\cat.gd` (full rewrite)
- Modify: `c:\Room45\project.godot` (add `cat_talk` input action)

- [ ] **Step 1: Add the push-to-talk input action**

In `c:\Room45\project.godot`, inside the `[input]` section (after the `interact={...}` block at line 78), add:

```
cat_talk={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":86,"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)
]
}
```

(`physical_keycode 86` is the **V** key.)

- [ ] **Step 2: Rewrite cat.gd**

Replace the entire contents of `c:\Room45\cat.gd` with:

```gdscript
extends Node3D
## Маня the cat. Normally wanders the apartment via the navigation mesh. When the
## voice feature is enabled in the dev-console, holding V (push-to-talk) near the
## cat records the player, then: speech -> text (CatSTT) -> reply (CatChat) ->
## voice (CatTTS), spoken from the cat with an on-screen subtitle.

@export var walk_speed: float = 0.35
@export var turn_speed: float = 4.0
@export var talk_distance: float = 3.0   # how close the player must be to talk

@onready var _anim: AnimationPlayer = _find_anim(self)

var _walk_name := ""
var _idle_name := ""
var _state := "idle"            # idle | walk | talk
var _wait := 0.0

var _agent: NavigationAgent3D
var _voice: AudioStreamPlayer3D
var _chat: CatChat
var _tts: CatTTS
var _stt: CatSTT
var _listening := false

func _ready() -> void:
	randomize()
	_resolve_anims()
	_setup_nav()
	_setup_voice()
	_begin_idle(randf_range(0.5, 2.0))

# ---------- setup ----------
func _setup_nav() -> void:
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.2
	_agent.target_desired_distance = 0.25
	_agent.radius = 0.15
	add_child(_agent)

func _setup_voice() -> void:
	_voice = AudioStreamPlayer3D.new()
	add_child(_voice)
	_voice.finished.connect(_on_voice_finished)
	_chat = CatChat.new()
	_tts = CatTTS.new()
	_stt = CatSTT.new()
	add_child(_chat)
	add_child(_tts)
	add_child(_stt)
	_chat.reply_ready.connect(_on_reply)
	_chat.request_failed.connect(_on_voice_fail)
	_tts.speech_ready.connect(_on_speech)
	_tts.failed.connect(_on_voice_fail)
	_stt.transcribed.connect(_on_transcribed)
	_stt.failed.connect(_on_voice_fail)

# ---------- wandering ----------
func _resolve_anims() -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		var ln := n.to_lower()
		if ln.contains("walk"):
			_walk_name = n
		elif ln.contains("idle"):
			_idle_name = n
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func _play(name: String) -> void:
	if _anim and name != "" and _anim.current_animation != name:
		_anim.play(name)

func _begin_idle(t: float) -> void:
	_state = "idle"
	_wait = t
	_play(_idle_name)

func _pick_new_target() -> void:
	var map := _agent.get_navigation_map()
	var floor_y := global_position.y
	for i in 8:
		var p := NavigationServer3D.map_get_random_point(map, 1, true)
		if p == Vector3.ZERO:
			continue
		if absf(p.y - floor_y) <= 0.4:   # keep her on the ground, not on tables
			_agent.target_position = p
			return
	_begin_idle(randf_range(1.0, 2.0))   # navmesh not ready yet — try again soon

func _physics_process(delta: float) -> void:
	match _state:
		"idle":
			_wait -= delta
			if _wait <= 0.0:
				_pick_new_target()
				if _state == "idle":
					return
				_state = "walk"
				_play(_walk_name)
		"walk":
			if _agent.is_navigation_finished():
				_begin_idle(randf_range(2.0, 5.0))
				return
			var next := _agent.get_next_path_position()
			var to := next - global_position
			to.y = 0.0
			var dist := to.length()
			if dist > 0.001:
				var dir := to / dist
				var want_yaw := atan2(dir.x, dir.z)
				rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * turn_speed, 0.0, 1.0))
				global_position += dir * walk_speed * delta
		"talk":
			_face_player(delta)

# ---------- push-to-talk ----------
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("cat_talk"):
		_try_start_listening()
	elif Input.is_action_just_released("cat_talk") and _listening:
		_stop_listening()

func _try_start_listening() -> void:
	if _listening or not CatVoiceSettings.is_enabled():
		return
	if _player_distance() > talk_distance:
		return
	_listening = true
	_state = "talk"
	_play(_idle_name)
	CatSubtitle.show_line("…слушаю…", 30.0)
	_stt.start()

func _stop_listening() -> void:
	_listening = false
	_stt.stop()
	CatSubtitle.show_line("…Маня думает…", 30.0)

func _on_transcribed(text: String) -> void:
	CatSubtitle.show_line("ты: " + text, 6.0)
	_chat.send_message(text)

func _on_reply(text: String) -> void:
	CatSubtitle.show_line("Маня: " + text, 8.0)
	_tts.synthesize(text)

func _on_speech(stream: AudioStreamMP3) -> void:
	_voice.stream = stream
	_voice.play()

func _on_voice_finished() -> void:
	if _state == "talk":
		_begin_idle(randf_range(1.0, 3.0))

func _on_voice_fail(message: String) -> void:
	CatSubtitle.show_line("Маня: *" + message + "*", 4.0)
	if _state == "talk":
		_begin_idle(randf_range(1.0, 2.0))

# ---------- helpers ----------
func _face_player(delta: float) -> void:
	var to := _player_position() - global_position
	to.y = 0.0
	if to.length() < 0.01:
		return
	var want := atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, want, clampf(delta * turn_speed, 0.0, 1.0))

func _player_position() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else global_position

func _player_distance() -> float:
	return _player_position().distance_to(global_position)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null
```

- [ ] **Step 3: Verify wandering (no key needed)**

`run_project` → play in the editor window. Watch the cat: it should leave the sofa area and walk around the room, turning to follow its path, pausing, then moving on. `get_debug_output`: no `SCRIPT ERROR`. `stop_project`.
(Voice is tested after Task 9, once the dev-console can turn it on.)

- [ ] **Step 4: Commit**

```bash
git add cat.gd project.godot
git commit -m "feat(cat): navmesh wandering + push-to-talk voice orchestration"
```

---

## Task 9: `/cat` dev-console command

**Files:**
- Modify: `c:\Room45\desktop_os.gd` (`_run_bios_command`, line ~1949, and `/help` text, line ~1954)

- [ ] **Step 1: Add the `/cat` case to the command switch**

In `c:\Room45\desktop_os.gd`, in `_run_bios_command`, add a `"/cat"` case to the `match` block. Insert it right before the final `_:` (unknown-command) case (currently around line 1983):

```gdscript
		"/cat":
			_run_cat_command(parts)
```

- [ ] **Step 2: Add the handler method**

Add this method right after `_run_bios_command` ends (after its final line, around line 1985):

```gdscript
func _run_cat_command(parts: PackedStringArray) -> void:
	var sub := parts[1] if parts.size() > 1 else "status"
	match sub:
		"on":
			CatVoiceSettings.set_enabled(true)
			_append_bios_line("Cat voice: ON")
		"off":
			CatVoiceSettings.set_enabled(false)
			_append_bios_line("Cat voice: OFF")
		"model":
			if parts.size() > 2:
				CatVoiceSettings.set_brain_model(parts[2])
				_append_bios_line("Cat brain model: " + parts[2])
			else:
				_append_bios_line("Brain model: " + CatVoiceSettings.get_brain_model())
				_append_bios_line("Try: /cat model gpt-4o   or   /cat model deepseek-r1")
		_:
			_append_bios_line("Cat voice: " + ("ON" if CatVoiceSettings.is_enabled() else "OFF"))
			_append_bios_line("Brain model: " + CatVoiceSettings.get_brain_model())
			_append_bios_line("Usage: /cat on | off | status | model <name>")
```

(Model names are lower-cased by the console's parser — fine for `gpt-4o`, `deepseek-r1`, etc.)

- [ ] **Step 3: Update the `/help` line**

In `_run_bios_command`, change the `"/help"` line (line ~1954) from:

```gdscript
			_append_bios_line("Commands: /time, /settime HH:MM[:SS], /boot HDD|FLOPPY|ANTENNA, /clear, /exit")
```

to:

```gdscript
			_append_bios_line("Commands: /time, /settime HH:MM[:SS], /boot HDD|FLOPPY|ANTENNA, /cat on|off|status|model, /clear, /exit")
```

- [ ] **Step 4: Verify the command**

`run_project`. At the boot screen press **F1** to enter SETUP, go to the **TOOLS** tab, and type `/cat status` → it prints `Cat voice: OFF` and the model. Type `/cat on` → `Cat voice: ON`. Type `/cat model gpt-4o` → confirms. `get_debug_output`: no errors. `stop_project`.

- [ ] **Step 5: Commit**

```bash
git add desktop_os.gd
git commit -m "feat(cat): add /cat dev-console command (on/off/status/model)"
```

---

## Task 10: End-to-end verification

**Files:** none (verification only)

- [ ] **Step 1: Confirm the key is set**

Ensure `c:\Room45\aitunnel_key.txt` contains the real `sk-aitunnel-...` key on one line (see Task 11). Without it, every stage will softly fail with "нет ключа" subtitles (expected) — but for a real test the key must be present.

- [ ] **Step 2: Full conversation run**

`run_project`. At boot press **F1** → TOOLS → `/cat on` → `/exit` to continue booting into the game. Walk the player up to the cat (within ~3 m). **Hold V**, say a short Russian phrase ("привет, как дела"), **release V**. Expect, in order, bottom-screen subtitles: `…слушаю…` → `…Маня думает…` → `ты: <recognised text>` → `Маня: <reply>`, and the reply **spoken aloud** from the cat's position. Confirm `get_debug_output` shows no `SCRIPT ERROR`.

- [ ] **Step 3: Toggle-off check**

Reboot (or via console) `/cat off`. Approach the cat, hold V — nothing should happen (no subtitle, no recording). Confirms the dev-console gate works.

- [ ] **Step 4: Graceful-failure check**

Temporarily rename `aitunnel_key.txt` (or disconnect internet), `/cat on`, hold/release V near the cat. Expect a soft subtitle like `Маня: *нет ключа*` or `Маня: *не расслышала*` and **no crash**. Restore the key file afterward.

- [ ] **Step 5: Roaming sanity**

Watch the cat for ~30 s: it should wander across the room(s) and not stand on furniture or walk through walls. If it climbs onto furniture, lower `agent_max_climb` in the `CatNavMesh` sub-resource (Task 7) or tighten the y-band in `_pick_new_target` (Task 8), re-bake, re-run.

- [ ] **Step 6: Commit (if any tuning was applied)**

```bash
git add -A
git commit -m "chore(cat): tune navmesh/voice after end-to-end verification"
```

---

## Task 11: AITUNNEL key — one manual step for the user

This is the only manual, GUI step. Give the user this exact instruction during execution:

> 1. Открой сайт **aitunnel.ru** и войди в свой аккаунт.
> 2. Зайди в раздел **API-ключи** (в профиле/кабинете) и **скопируй** свой ключ — он начинается с `sk-aitunnel-`.
> 3. Я открою файл `c:\Room45\aitunnel_key.txt` — **вставь туда ключ одной строкой** вместо текста-заглушки и сохрани.

The file is gitignored (Task 2), so the key never gets committed. After the key is in place, run Task 10.

---

## Self-Review

**Spec coverage:**
- Whole-apartment wandering avoiding furniture → Task 7 (navmesh) + Task 8 (NavigationAgent3D). ✓
- Talk via microphone (push-to-talk V) → Task 6 (CatSTT) + Task 8 (input + orchestration). ✓
- Replies in human female Russian voice → Task 5 (CatTTS, voice nova) + Task 4 (CatChat persona). ✓
- AITUNNEL single key, model selectable → Task 2 (CatApi) + Task 1/Task 9 (model in settings + `/cat model`). ✓
- Toggle in dev-console → Task 9 (`/cat on|off|status`). ✓
- Subtitles → Task 3 (CatSubtitle) used throughout Task 8. ✓
- Graceful errors, no crash → soft `failed` subtitles in every client + Task 10 Step 4. ✓
- Manual user step (key) → Task 11. ✓

**Placeholder scan:** No "TBD/TODO" in code steps; every code step is complete. The `aitunnel_key.txt` placeholder line is intentional (replaced by the user in Task 11). ✓

**Type consistency:** Signal names match across files — `CatChat.reply_ready`/`request_failed`, `CatTTS.speech_ready`/`failed`, `CatSTT.transcribed`/`failed`, all connected with matching names in `cat.gd` Task 8. `CatVoiceSettings.is_enabled/set_enabled/get_brain_model/set_brain_model` used identically in `cat.gd` and `desktop_os.gd`. `CatSubtitle.show_line(text, seconds)` called with matching signature. `CatApi.BASE_URL`/`resolve_key()` used in all three clients. ✓
