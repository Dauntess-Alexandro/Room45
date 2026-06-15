extends Node3D
## Маня the cat. Normally wanders the apartment by following paths it asks the
## navigation server for (snapping its start onto the navmesh so a slight height
## offset can't break pathing). When the voice feature is enabled in the
## dev-console, holding V (push-to-talk) near the cat records the player, then:
## speech -> text (CatSTT) -> reply (CatChat) -> voice (CatTTS), spoken from the
## cat with an on-screen subtitle.

@export var walk_speed: float = 0.35
@export var turn_speed: float = 4.0
@export var talk_distance: float = 4.0   # how close the player must be to talk
@export var ambient_range: float = 6.0   # how close you must be for her to mutter on her own

# Lines Маня mutters on her own when you're nearby (no question asked).
const AMBIENT_DAY := [
	"опять ты тут шляешься, двуногий",
	"жрать давай, я с голоду подыхаю бля",
	"куда попёрся, раб? а ну стоять",
	"пойду диван подеру, не мешай",
	"о, моя коробка. нахуй с дороги",
	"погладить меня не судьба, да?",
	"весь день дома торчишь, а покормить лень",
	"мда, и это мой хозяин... позорище",
	"опять со своим долбаёбом Ростиком в железяке завис",
]
const AMBIENT_NIGHT := [
	"тихо. слышишь? там за окном что-то скребётся... да похуй, спи",
	"не нравится мне эта ночь, бля. чую хуйню какую-то",
	"опять глухая ночь, а я как ошпаренная носиться должна",
	"ты дрыхнешь, а я тут одна со всей этой жутью, спасибо нахуй",
	"в коридоре что-то есть. шучу. или нет, хер знает",
]
const AMBIENT_MEOW := [
	"мяу. всё, разговор окончен",
	"мяу. отстань от меня",
	"мяу. я с тобой не разговариваю",
]

# When the player loiters at the computer, Маня trots over (nudging the wood
# door open on the way) to dunk on Ростик.
const COMPUTER_POS := Vector3(0.77, 0.02, -0.9)
const ROSTIK_JABS := [
	"опять со своим долбаёбом Ростиком в железяке сидишь",
	"Ростик твой дебил редкостный, а ты с ним ещё и переписываешься",
	"ну что, опять с долбаёбом своим? а покормить меня кто будет, а",
	"сидишь тут с Ростиком, а я тебя по всей квартире искала, козёл",
]
# Waypoints from the living room, through the wood door, to a spot in front of
# the desk. Кошка swings left (x≈0.5) to clear the тумба at (x1, z0.56) and
# stops short of the desk (its front edge is ~z-0.26) so she doesn't bump it.
const ERRAND_PATH_IN := [
	Vector3(1.4, 0.02, 3.0),
	Vector3(0.86, 0.02, 2.9),   # door, living-room side
	Vector3(0.86, 0.02, 1.7),   # just through the door
	Vector3(0.5, 0.02, 1.2),    # swing left, past the тумба
	Vector3(0.5, 0.02, 0.35),   # stand here, beside the тумба, facing the desk
]

@onready var _anim: AnimationPlayer = _find_anim(self)

var _walk_name := ""
var _idle_name := ""
var _state := "idle"            # idle | walk | talk
var _wait := 0.0

var _path: PackedVector3Array = PackedVector3Array()
var _path_i := 0

var _voice: AudioStreamPlayer3D
var _chat: CatChat
var _tts: CatTTS
var _stt: CatSTT
var _listening := false
var _player: Node3D
var _ambient_wait := randf_range(8.0, 18.0)
var _sit_game_seconds := 0.0   # game-time the player has been sitting at the PC
var _last_game_time := 0.0
var _errand_day := -1          # game day-key of the last errand (once per day)
var _errand_cooldown := 0.0
var _door: PhysicsDoor
var _terminal: Node

func _ready() -> void:
	randomize()
	_resolve_anims()
	_setup_voice()
	_begin_idle(randf_range(0.5, 2.0))

# ---------- setup ----------
func _setup_voice() -> void:
	_voice = AudioStreamPlayer3D.new()
	# Positional falloff: clearly audible up close, fades as the player walks away.
	_voice.unit_size = 2.5          # reference distance for full volume
	_voice.max_distance = 12.0      # inaudible beyond this
	_voice.volume_db = -1.0         # ~10% quieter overall
	_voice.attenuation_filter_cutoff_hz = 20500.0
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
	for anim_name in _anim.get_animation_list():
		var ln := anim_name.to_lower()
		if ln.contains("walk"):
			_walk_name = anim_name
		elif ln.contains("idle"):
			_idle_name = anim_name
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

func _play(anim_name: String) -> void:
	if _anim and anim_name != "" and _anim.current_animation != anim_name:
		_anim.play(anim_name)

func _begin_idle(t: float) -> void:
	_state = "idle"
	_wait = t
	_play(_idle_name)

func _pick_new_target() -> void:
	var map := get_world_3d().navigation_map
	var floor_y := global_position.y
	var from := NavigationServer3D.map_get_closest_point(map, global_position)
	for i in 12:
		var p := NavigationServer3D.map_get_random_point(map, 1, true)
		if p == Vector3.ZERO:
			continue
		if absf(p.y - floor_y) > 0.4:
			continue   # skip points up on furniture, keep her on the ground
		var path := NavigationServer3D.map_get_path(map, from, p, true)
		if path.size() >= 2:
			_path = path
			_path_i = 1   # index 0 is the start point under her feet
			_state = "walk"
			_play(_walk_name)
			return
	_begin_idle(randf_range(1.0, 2.0))   # navmesh not ready yet — try again soon

func _physics_process(delta: float) -> void:
	match _state:
		"idle":
			_wait -= delta
			if _wait <= 0.0:
				_pick_new_target()
		"walk":
			if _path_i >= _path.size():
				_begin_idle(randf_range(2.0, 5.0))
				return
			var next := _path[_path_i]
			var to := next - global_position
			to.y = 0.0
			var dist := to.length()
			if dist < 0.12:
				_path_i += 1
				return
			var dir := to / dist
			var want_yaw := atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * turn_speed, 0.0, 1.0))
			global_position += dir * walk_speed * delta
		"talk":
			_face_player(delta)

# ---------- push-to-talk ----------
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("cat_talk"):
		_try_start_listening()
	elif Input.is_action_just_released("cat_talk") and _listening:
		_stop_listening()
	_ambient_wait -= delta
	if _ambient_wait <= 0.0:
		_ambient_wait = randf_range(20.0, 40.0)
		_try_ambient_line()
	_update_errand(delta)

## After the player has sat at the computer for 30 game-minutes, Маня goes over
## to dunk on Ростик — once per game day, regardless of the voice toggle.
func _update_errand(delta: float) -> void:
	if _errand_cooldown > 0.0:
		_errand_cooldown -= delta
	if _state != "idle" and _state != "walk":
		return
	var term := _get_terminal()
	var sitting: bool = term != null and term.has_method("is_active") and term.is_active()
	var dt := GameClock.get_datetime()
	var now_game := float(Time.get_unix_time_from_datetime_dict(dt))
	if sitting and _last_game_time > 0.0:
		_sit_game_seconds += maxf(0.0, now_game - _last_game_time)
	elif not sitting:
		_sit_game_seconds = 0.0
	_last_game_time = now_game
	var day_key := int(dt.year) * 10000 + int(dt.month) * 100 + int(dt.day)
	if _sit_game_seconds >= 1800.0 and day_key != _errand_day and _errand_cooldown <= 0.0:
		_errand_day = day_key
		_sit_game_seconds = 0.0
		_errand_cooldown = 10.0
		_do_computer_errand()

func _get_terminal() -> Node:
	if _terminal == null or not is_instance_valid(_terminal):
		_terminal = get_node_or_null("../../ComputerTerminal")
	return _terminal

## Walk waypoints to the desk, nudging the wood door open, dunk on Ростик, return.
func _do_computer_errand() -> void:
	_state = "errand"
	if _door == null or not is_instance_valid(_door):
		_door = get_node_or_null("../SimpleWoodDoor/DoorLeaf") as PhysicsDoor
	await _walk_to(ERRAND_PATH_IN[0])
	await _walk_to(ERRAND_PATH_IN[1])
	await _open_door(true)
	await _walk_to(ERRAND_PATH_IN[2])
	await _walk_to(ERRAND_PATH_IN[3])
	await _walk_to(ERRAND_PATH_IN[4])
	if _state != "errand":
		return
	_face_point(COMPUTER_POS)
	# Voice on → dunk on Ростик out loud; voice off → she just shows up silently.
	if CatVoiceSettings.is_enabled():
		_say(ROSTIK_JABS[randi() % ROSTIK_JABS.size()])
		await get_tree().create_timer(6.0).timeout
	else:
		await get_tree().create_timer(2.5).timeout
	await _walk_to(ERRAND_PATH_IN[3])
	await _walk_to(ERRAND_PATH_IN[2])
	await _walk_to(ERRAND_PATH_IN[1])   # back through the still-open door FIRST
	await _open_door(false)             # then pull it shut from the living-room side
	await _walk_to(Vector3(1.6, 0.02, 3.6))
	if _state == "errand":
		_begin_idle(randf_range(2.0, 4.0))

func _open_door(opening: bool) -> void:
	if _door == null or not is_instance_valid(_door):
		return
	_door.grab_begin(self, opening)
	await get_tree().create_timer(1.5).timeout
	_door.grab_end()

## Move toward a world point each physics frame until reached (used by the errand).
func _walk_to(target: Vector3) -> void:
	_play(_walk_name)
	while _state == "errand":
		var to := target - global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.15:
			return
		var dir := to / dist
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.12)
		global_position += dir * (walk_speed * 1.8) * get_physics_process_delta_time()
		await get_tree().physics_frame

func _face_point(p: Vector3) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length() > 0.01:
		rotation.y = atan2(to.x, to.z)

func _say(text: String) -> void:
	CatSubtitle.show_line("Маня: " + text, 7.0)
	_tts.synthesize(text)

## Маня mutters on her own when you're nearby and not in a conversation.
func _try_ambient_line() -> void:
	if not CatVoiceSettings.is_enabled():
		return
	if _listening or _state == "talk" or _state == "errand":
		return
	if _tts.is_busy() or _voice.playing:
		return
	if _player_distance() > ambient_range:
		return
	var line := _pick_ambient_line()
	CatSubtitle.show_line("Маня: " + line, 5.0)
	_tts.synthesize(line)

func _pick_ambient_line() -> String:
	if randf() < 0.15:
		return AMBIENT_MEOW[randi() % AMBIENT_MEOW.size()]
	var hour := int(GameClock.get_datetime().get("hour", 12))
	var is_night := hour >= 22 or hour < 6
	if is_night and randf() < 0.6:
		return AMBIENT_NIGHT[randi() % AMBIENT_NIGHT.size()]
	return AMBIENT_DAY[randi() % AMBIENT_DAY.size()]

func _try_start_listening() -> void:
	if _listening or not CatVoiceSettings.is_enabled():
		return
	if _player_distance() > talk_distance:
		return
	_listening = true
	_ambient_wait = randf_range(25.0, 45.0)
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

func _on_speech(stream: AudioStreamWAV) -> void:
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
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		return _player.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else global_position

## Horizontal (floor) distance to the player, so talk_distance reads as metres
## on the ground and isn't inflated by the camera's eye height.
func _player_distance() -> float:
	var to := _player_position() - global_position
	to.y = 0.0
	return to.length()

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null
