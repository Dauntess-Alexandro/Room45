extends Node
## Runtime computer monitor host rendered into the in-world ComputerScreen mesh.

const DRIVE_SOUND_PATH := "res://sound/old-hard-drive-booting-up-and-shutting-down.wav"
const DRIVE_LOOP_BEGIN_TIME := 16.0
const DRIVE_LOOP_END_TIME := 69.0
const DRIVE_SHUTDOWN_TIME := 70.0
const DRIVE_VOLUME_DB := -15.0
const DRIVE_SILENT_DB := -80.0
const DRIVE_CROSSFADE_TIME := 0.35

@export var screen_path: NodePath
@export var power_led_path: NodePath
@export var activity_led_path: NodePath
@export var drive_audio_origin_path: NodePath
@export var player_path: NodePath
@export var crosshair_path: NodePath
@export var prompt_path: NodePath
@export var viewport_size := Vector2i(1024, 768)

var _screen: MeshInstance3D
var _power_led: Node3D
var _power_led_light: Light3D
var _activity_led: Node3D
var _activity_led_light: Light3D
var _drive_audio_origin: Node3D
var _player: Node
var _crosshair: Control
var _prompt: Control
var _prompt_label: Label
var _viewport: SubViewport
var _screen_layer: CanvasLayer
var _screen_container: SubViewportContainer
var _desktop                       # DesktopOS instance (dynamic)
const DesktopOSScript := preload("res://desktop_os.gd")
var _screen_mat: StandardMaterial3D
var _screen_glow_tween: Tween
var _power_led_tween: Tween
var _activity_led_tween: Tween
var _beep_player: AudioStreamPlayer
var _drive_player_a: AudioStreamPlayer3D
var _drive_player_b: AudioStreamPlayer3D
var _drive_active_player: AudioStreamPlayer3D
var _drive_standby_player: AudioStreamPlayer3D
var _drive_tweens: Array[Tween] = []
var _drive_audio_id := 0
var _drive_looping := false
var _drive_crossfading := false
var _beep_id := 0
var _boot_id := 0
var _prompt_hint_id := 0
var _active := false
var _powered_on := false
var _booting := false
var _bios_setup_active := false

@export var room_lights_path: NodePath   ## node holding room Light3D(s); empty = auto-find

const SCREEN_CUTOUT_X_INSET := 0.90
const SCREEN_CUTOUT_Y_TOP_INSET := 0.86
const SCREEN_CUTOUT_Y_BOTTOM_INSET := 0.99
const SCREEN_CUTOUT_Z_MIN := -0.35
const SCREEN_CUTOUT_Z_MAX := 0.9


func _ready() -> void:
	_screen = get_node_or_null(screen_path) as MeshInstance3D
	_power_led = get_node_or_null(power_led_path) as Node3D
	_power_led_light = _power_led as Light3D
	_activity_led = get_node_or_null(activity_led_path) as Node3D
	_activity_led_light = _activity_led as Light3D
	_drive_audio_origin = get_node_or_null(drive_audio_origin_path) as Node3D
	_player = get_node_or_null(player_path)
	_crosshair = get_node_or_null(crosshair_path) as Control
	_prompt = get_node_or_null(prompt_path) as Control
	if _prompt != null:
		_prompt_label = _prompt.get_node_or_null("PromptLabel") as Label
	_build_viewport()
	_cut_computer_screen_occluder()
	_apply_screen_texture()
	_setup_boot_audio()
	_setup_power_led()
	_setup_activity_led()
	_set_powered(false)


func _input(event: InputEvent) -> void:
	if _booting and event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F1:
			_enter_bios_setup()
			get_viewport().set_input_as_handled()
			return
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		close_terminal()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_update_drive_audio(delta)


## True while the player is seated using the computer (terminal open).
func is_active() -> bool:
	return _active


func open_terminal(_by: Node = null) -> void:
	if _active:
		return
	if not _powered_on and not _booting:
		_flash_interaction_hint("TURN ON COMPUTER FIRST")
		return
	_active = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _player != null:
		if _player is CharacterBody3D:
			(_player as CharacterBody3D).velocity = Vector3.ZERO
		_player.set_physics_process(false)
		_player.set_process_unhandled_input(false)
	if _crosshair != null:
		_crosshair.visible = false
	if _prompt != null:
		_prompt.visible = false
	_show_screen_layer(true)
	if _desktop != null and _desktop.has_method("set_screen_active"):
		_desktop.set_screen_active(true)
	if _booting and _bios_setup_active and _desktop != null:
		_desktop.call_deferred("focus_bios_command")


func toggle_power(_by: Node = null) -> void:
	if _booting:
		power_off()
		return
	if _powered_on:
		power_off()
	else:
		power_on()


func power_on() -> void:
	if _powered_on or _booting:
		return
	_boot_sequence()


func power_off() -> void:
	if not _powered_on and not _booting:
		return
	if _active:
		close_terminal()
	_booting = false
	_bios_setup_active = false
	_boot_id += 1
	_set_powered(false)


func _set_powered(value: bool) -> void:
	var had_power := _powered_on or _booting
	_powered_on = value
	if _desktop != null:
		_desktop.set_powered(value)
	if not value:
		_set_screen_emission(0.0)
		if _beep_player != null:
			_beep_player.stop()
		if had_power:
			_stop_drive_audio()
		else:
			_silence_drive_audio()
	else:
		_start_drive_audio()
	_set_power_led(value)
	_set_activity_led(value)


func close_terminal() -> void:
	if not _active:
		return
	_active = false
	_show_screen_layer(false)
	if _desktop != null and _desktop.has_method("set_screen_active"):
		_desktop.set_screen_active(false)
	if _player != null:
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	if _crosshair != null:
		_crosshair.visible = true
	if _prompt != null:
		_prompt.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_viewport() -> void:
	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "ScreenView"
	_screen_layer.layer = 10
	add_child(_screen_layer)

	_screen_container = SubViewportContainer.new()
	_screen_container.name = "ScreenContainer"
	_screen_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_container.stretch = true
	# Drawn (so the SubViewport keeps rendering for the 3D monitor) but invisible
	# and click-through until we "sit down".
	_screen_container.modulate.a = 0.0
	_screen_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_layer.add_child(_screen_container)

	_viewport = SubViewport.new()
	_viewport.name = "DesktopViewport"
	# Render the Shindows XP screen at the player's chosen game resolution so the
	# seated fullscreen view is crisp and matches the rest of the game.
	_viewport.size = DisplaySettings.get_resolution()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.gui_disable_input = false
	_screen_container.add_child(_viewport)

	_desktop = DesktopOSScript.new()
	_desktop.name = "DesktopOS"
	_desktop.world_event.connect(trigger_world_event)
	_desktop.bios_resume_requested.connect(_on_bios_resume_requested)
	_viewport.add_child(_desktop)


func _show_screen_layer(seated: bool) -> void:
	if _screen_container == null:
		return
	_screen_container.modulate.a = 1.0 if seated else 0.0
	_screen_container.mouse_filter = Control.MOUSE_FILTER_STOP if seated else Control.MOUSE_FILTER_IGNORE


func _apply_screen_texture() -> void:
	if _screen == null:
		push_warning("ComputerTerminal: screen_path is not set.")
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _viewport.get_texture()
	mat.emission_enabled = true
	mat.emission_texture = _viewport.get_texture()
	mat.emission = Color(0.55, 1.0, 0.55, 1.0)
	mat.emission_energy_multiplier = 1.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.render_priority = 10
	_screen.material_override = mat
	_screen_mat = mat


func _cut_computer_screen_occluder() -> void:
	if _screen == null:
		return
	var computer := _screen.get_parent() as Node3D
	if computer == null or computer.has_meta("terminal_screen_cutout_done"):
		return
	var screen_size := _screen_mesh_size()
	var half := screen_size * 0.5
	var cutout_min := Vector2(-half.x * SCREEN_CUTOUT_X_INSET, -half.y * SCREEN_CUTOUT_Y_BOTTOM_INSET)
	var cutout_max := Vector2(half.x * SCREEN_CUTOUT_X_INSET, half.y * SCREEN_CUTOUT_Y_TOP_INSET)
	var cutout_rect := Rect2(cutout_min, cutout_max - cutout_min)
	var changed := false
	for node in computer.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node == _screen or mesh_node.mesh == null:
			continue
		var cut_mesh := _mesh_with_screen_cutout(mesh_node, cutout_rect)
		if cut_mesh != null:
			mesh_node.mesh = cut_mesh
			changed = true
	if changed:
		computer.set_meta("terminal_screen_cutout_done", true)


func _screen_mesh_size() -> Vector2:
	if _screen != null and _screen.mesh is QuadMesh:
		return (_screen.mesh as QuadMesh).size
	if _screen != null and _screen.mesh != null:
		var aabb := _screen.mesh.get_aabb()
		return Vector2(aabb.size.x, aabb.size.y)
	return Vector2(1.0, 1.0)


func _mesh_with_screen_cutout(mesh_node: MeshInstance3D, cutout_rect: Rect2) -> ArrayMesh:
	var source := mesh_node.mesh
	if source == null:
		return null
	var to_screen := _screen.global_transform.affine_inverse() * mesh_node.global_transform
	var result := ArrayMesh.new()
	result.resource_name = "%s_terminal_cutout" % source.resource_name
	var removed_any := false
	for surface in source.get_surface_count():
		var primitive: Mesh.PrimitiveType = source.surface_get_primitive_type(surface)
		var arrays: Array = source.surface_get_arrays(surface)
		if primitive != Mesh.PRIMITIVE_TRIANGLES:
			result.add_surface_from_arrays(primitive, arrays)
			result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept_indices := PackedInt32Array()
		var tri_count := indices.size() / 3 if not indices.is_empty() else vertices.size() / 3
		for tri in tri_count:
			var i0 := indices[tri * 3] if not indices.is_empty() else tri * 3
			var i1 := indices[tri * 3 + 1] if not indices.is_empty() else tri * 3 + 1
			var i2 := indices[tri * 3 + 2] if not indices.is_empty() else tri * 3 + 2
			var p0 := to_screen * vertices[i0]
			var p1 := to_screen * vertices[i1]
			var p2 := to_screen * vertices[i2]
			if _is_screen_occluder_triangle(p0, p1, p2, cutout_rect):
				removed_any = true
				continue
			kept_indices.append(i0)
			kept_indices.append(i1)
			kept_indices.append(i2)
		arrays[Mesh.ARRAY_INDEX] = kept_indices
		result.add_surface_from_arrays(primitive, arrays)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	return result if removed_any else null


func _is_screen_occluder_triangle(p0: Vector3, p1: Vector3, p2: Vector3, cutout_rect: Rect2) -> bool:
	var center := (p0 + p1 + p2) / 3.0
	return (
		_is_screen_occluder_point(center, cutout_rect)
		or _is_screen_occluder_point(p0, cutout_rect)
		or _is_screen_occluder_point(p1, cutout_rect)
		or _is_screen_occluder_point(p2, cutout_rect)
	)


func _is_screen_occluder_point(point: Vector3, cutout_rect: Rect2) -> bool:
	return (
		cutout_rect.has_point(Vector2(point.x, point.y))
		and point.z >= SCREEN_CUTOUT_Z_MIN
		and point.z <= SCREEN_CUTOUT_Z_MAX
	)


func _set_screen_emission(value: float) -> void:
	if _screen_glow_tween != null:
		_screen_glow_tween.kill()
		_screen_glow_tween = null
	if _screen_mat != null:
		_screen_mat.emission_energy_multiplier = value


func _tween_screen_emission(value: float, duration: float) -> void:
	if _screen_mat == null:
		return
	if _screen_glow_tween != null:
		_screen_glow_tween.kill()
	_screen_glow_tween = create_tween()
	_screen_glow_tween.tween_property(_screen_mat, "emission_energy_multiplier", value, duration)


func _setup_boot_audio() -> void:
	_beep_player = AudioStreamPlayer.new()
	_beep_player.name = "BootBeepPlayer"
	_beep_player.volume_db = -8.0
	add_child(_beep_player)

	var drive_stream := load(DRIVE_SOUND_PATH) as AudioStream
	if drive_stream == null:
		push_warning("ComputerTerminal: drive sound not found at %s." % DRIVE_SOUND_PATH)
		return
	_drive_player_a = _create_drive_player("ComputerDrivePlayerA", drive_stream)
	_drive_player_b = _create_drive_player("ComputerDrivePlayerB", drive_stream)
	_drive_active_player = _drive_player_a
	_drive_standby_player = _drive_player_b


func _create_drive_player(player_name: String, stream: AudioStream) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = player_name
	player.stream = stream
	player.volume_db = DRIVE_SILENT_DB
	player.max_distance = 5.0
	player.unit_size = 1.0
	if _drive_audio_origin != null:
		_drive_audio_origin.add_child(player)
	elif _screen != null:
		_screen.add_child(player)
	else:
		add_child(player)
	return player


func _start_drive_audio() -> void:
	if _drive_active_player == null:
		return
	_drive_audio_id += 1
	_drive_looping = true
	_drive_crossfading = false
	_kill_drive_tweens()
	_drive_player_a.stop()
	_drive_player_b.stop()
	_drive_active_player = _drive_player_a
	_drive_standby_player = _drive_player_b
	_drive_active_player.volume_db = DRIVE_SILENT_DB
	_drive_active_player.play(0.0)
	_tween_drive_volume(_drive_active_player, DRIVE_VOLUME_DB, 0.9)


func _stop_drive_audio() -> void:
	if _drive_active_player == null:
		return
	_drive_audio_id += 1
	var audio_id := _drive_audio_id
	_drive_looping = false
	_drive_crossfading = false
	_kill_drive_tweens()
	_drive_player_a.stop()
	_drive_player_b.stop()
	_drive_active_player = _drive_player_a
	_drive_standby_player = _drive_player_b
	_drive_active_player.volume_db = DRIVE_VOLUME_DB
	_drive_active_player.play(DRIVE_SHUTDOWN_TIME)
	_stop_drive_shutdown_later(audio_id)


func _silence_drive_audio() -> void:
	_drive_audio_id += 1
	_drive_looping = false
	_drive_crossfading = false
	_kill_drive_tweens()
	if _drive_player_a != null:
		_drive_player_a.stop()
		_drive_player_a.volume_db = DRIVE_SILENT_DB
	if _drive_player_b != null:
		_drive_player_b.stop()
		_drive_player_b.volume_db = DRIVE_SILENT_DB


func _update_drive_audio(_delta: float) -> void:
	if not _drive_looping or _drive_crossfading or _drive_active_player == null:
		return
	if not _drive_active_player.playing:
		return
	if _drive_active_player.get_playback_position() >= DRIVE_LOOP_END_TIME - DRIVE_CROSSFADE_TIME:
		_crossfade_drive_loop()


func _crossfade_drive_loop() -> void:
	if _drive_active_player == null or _drive_standby_player == null:
		return
	_drive_crossfading = true
	var audio_id := _drive_audio_id
	_drive_standby_player.stop()
	_drive_standby_player.volume_db = DRIVE_SILENT_DB
	_drive_standby_player.play(DRIVE_LOOP_BEGIN_TIME)
	_tween_drive_volume(_drive_active_player, DRIVE_SILENT_DB, DRIVE_CROSSFADE_TIME)
	_tween_drive_volume(_drive_standby_player, DRIVE_VOLUME_DB, DRIVE_CROSSFADE_TIME)
	await get_tree().create_timer(DRIVE_CROSSFADE_TIME).timeout
	if audio_id != _drive_audio_id or not _drive_looping:
		return
	_drive_active_player.stop()
	var previous_active := _drive_active_player
	_drive_active_player = _drive_standby_player
	_drive_standby_player = previous_active
	_drive_crossfading = false


func _tween_drive_volume(player: AudioStreamPlayer3D, volume_db: float, duration: float) -> void:
	var tween := create_tween()
	_drive_tweens.append(tween)
	tween.tween_property(player, "volume_db", volume_db, duration)


func _kill_drive_tweens() -> void:
	for tween in _drive_tweens:
		if tween != null and tween.is_running():
			tween.kill()
	_drive_tweens.clear()


func _stop_drive_shutdown_later(audio_id: int) -> void:
	var stream_length := 0.0
	if _drive_active_player != null and _drive_active_player.stream != null:
		stream_length = _drive_active_player.stream.get_length()
	var wait_time := maxf(0.2, stream_length - DRIVE_SHUTDOWN_TIME + 0.1)
	await get_tree().create_timer(wait_time).timeout
	if audio_id == _drive_audio_id and not _drive_looping and _drive_active_player != null:
		_drive_active_player.stop()


func _setup_power_led() -> void:
	if _power_led_light == null:
		return
	_power_led_light.light_color = Color(0.1, 1.0, 0.22, 1.0)
	_power_led_light.light_energy = 0.0


func _set_power_led(enabled: bool) -> void:
	if _power_led_light == null:
		return
	if _power_led_tween != null:
		_power_led_tween.kill()
		_power_led_tween = null
	if enabled:
		_power_led_light.visible = true
		_power_led_light.light_energy = 0.18
		_power_led_tween = create_tween().set_loops()
		_power_led_tween.tween_property(_power_led_light, "light_energy", 0.42, 0.12).set_delay(4.2)
		_power_led_tween.tween_property(_power_led_light, "light_energy", 0.18, 0.24)
	else:
		_power_led_light.light_energy = 0.0


func _setup_activity_led() -> void:
	if _activity_led_light == null:
		return
	_activity_led_light.light_color = Color(1.0, 0.08, 0.04, 1.0)
	_activity_led_light.light_energy = 0.0


func _set_activity_led(enabled: bool) -> void:
	if _activity_led_light == null:
		return
	if _activity_led_tween != null:
		_activity_led_tween.kill()
		_activity_led_tween = null
	_activity_led_light.light_energy = 0.0
	if enabled:
		_activity_led_light.visible = true
		_activity_led_tween = create_tween().set_loops()
		_activity_led_tween.tween_property(_activity_led_light, "light_energy", 0.34, 0.08).set_delay(6.2)
		_activity_led_tween.tween_property(_activity_led_light, "light_energy", 0.0, 0.18)


func _blink_activity_once(energy := 0.42, hold := 0.08) -> void:
	if _activity_led_light == null:
		return
	var tween := create_tween()
	tween.tween_property(_activity_led_light, "light_energy", energy, 0.05)
	tween.tween_interval(hold)
	tween.tween_property(_activity_led_light, "light_energy", 0.0, 0.16)


func _flash_interaction_hint(message: String) -> void:
	if _prompt == null or _prompt_label == null:
		return
	_prompt_hint_id += 1
	var hint_id := _prompt_hint_id
	_prompt.visible = true
	_prompt_label.text = message
	await get_tree().create_timer(1.3).timeout
	if hint_id != _prompt_hint_id or _active or _prompt_label == null:
		return
	_prompt_label.text = "[E]  USE COMPUTER"


func _play_boot_beep(frequency: float = 880.0, duration: float = 0.13, volume: float = 0.16) -> void:
	if _beep_player == null:
		return
	_beep_id += 1
	var beep_id: int = _beep_id
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = duration + 0.08
	_beep_player.stop()
	_beep_player.stream = generator
	_beep_player.play()
	var playback := _beep_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var frames: int = int(generator.mix_rate * duration)
	var attack_frames: int = maxi(1, int(generator.mix_rate * 0.008))
	var release_frames: int = maxi(1, int(generator.mix_rate * 0.025))
	for i in range(frames):
		var t: float = float(i) / generator.mix_rate
		var attack: float = minf(1.0, float(i) / float(attack_frames))
		var release: float = minf(1.0, float(frames - i) / float(release_frames))
		var envelope: float = minf(attack, release)
		var sample: float = sin(TAU * frequency * t) * volume * envelope
		playback.push_frame(Vector2(sample, sample))
	_stop_boot_beep_later(beep_id, duration + 0.08)


func _stop_boot_beep_later(beep_id: int, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if beep_id == _beep_id and _beep_player != null:
		_beep_player.stop()


func _push_tone(playback: AudioStreamGeneratorPlayback, rate: float, frequency: float, duration: float, volume: float) -> void:
	var frames: int = int(rate * duration)
	var attack_frames: int = maxi(1, int(rate * 0.006))
	var release_frames: int = maxi(1, int(rate * 0.02))
	for i in range(frames):
		var t: float = float(i) / rate
		var attack: float = minf(1.0, float(i) / float(attack_frames))
		var release: float = minf(1.0, float(frames - i) / float(release_frames))
		var envelope: float = minf(attack, release)
		var sample: float = sin(TAU * frequency * t) * volume * envelope
		playback.push_frame(Vector2(sample, sample))


func _push_silence(playback: AudioStreamGeneratorPlayback, rate: float, duration: float) -> void:
	for i in range(int(rate * duration)):
		playback.push_frame(Vector2(0.0, 0.0))


## Double "ring" used when Ростик triggers a [event:звонок].
func _play_ring() -> void:
	if _beep_player == null:
		return
	_beep_id += 1
	var beep_id: int = _beep_id
	var ring := 0.3
	var gap := 0.12
	var total := ring * 2.0 + gap
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = total + 0.25
	_beep_player.stop()
	_beep_player.stream = generator
	_beep_player.play()
	var playback := _beep_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	_push_tone(playback, generator.mix_rate, 1000.0, ring, 0.14)
	_push_silence(playback, generator.mix_rate, gap)
	_push_tone(playback, generator.mix_rate, 1000.0, ring, 0.14)
	_stop_boot_beep_later(beep_id, total + 0.25)


func _is_boot_current(boot_id: int) -> bool:
	return _powered_on and _booting and boot_id == _boot_id


func _enter_bios_setup() -> void:
	if not _booting:
		return
	if _bios_setup_active:
		if not _active:
			open_terminal()
		if _desktop != null:
			_desktop.call_deferred("focus_bios_command")
		return
	_bios_setup_active = true
	if not _active:
		open_terminal()
	if _desktop != null:
		_desktop.enter_bios_setup()


func _on_bios_resume_requested() -> void:
	_bios_setup_active = false


func _wait_while_bios_setup(boot_id: int) -> bool:
	while _is_boot_current(boot_id) and _bios_setup_active:
		await get_tree().create_timer(0.1).timeout
	return _is_boot_current(boot_id)


func _boot_write(boot_id: int, line: String, delay: float, activity_blink := false) -> bool:
	if not _is_boot_current(boot_id):
		return false
	if not await _wait_while_bios_setup(boot_id):
		return false
	if activity_blink:
		_blink_activity_once()
	if _desktop != null:
		_desktop.print_bios(line)
	await get_tree().create_timer(delay).timeout
	return await _wait_while_bios_setup(boot_id)


func _boot_sequence() -> void:
	_booting = true
	_powered_on = true
	_bios_setup_active = false
	_boot_id += 1
	var boot_id := _boot_id
	if _desktop != null:
		_desktop.begin_bios_boot()
	_start_drive_audio()
	_set_power_led(true)
	_set_activity_led(true)
	_set_screen_emission(0.25)
	await get_tree().create_timer(0.25).timeout
	if not _is_boot_current(boot_id):
		return
	_play_boot_beep()
	_tween_screen_emission(1.65, 0.12)
	if not await _boot_write(boot_id, "AcerAlb BIOS v1.45", 0.58):
		return
	if not await _boot_write(boot_id, "(C) 1997 AlbSystems ROM", 0.44):
		return
	if not await _boot_write(boot_id, "Press F1 to enter SETUP / developer console", 1.65):
		return
	if not await _boot_write(boot_id, "CPU: Intel 486DX2 @ 66 MHz", 0.48):
		return
	if not await _boot_write(boot_id, "Base memory: 640K OK", 0.58, true):
		return
	if not await _boot_write(boot_id, "Extended memory: 8192K OK", 0.62, true):
		return
	if not await _boot_write(boot_id, "Keyboard controller... OK", 0.46):
		return
	if not await _boot_write(boot_id, "CMOS battery... weak", 0.62):
		return
	if randf() < 0.04:
		if not await _boot_write(boot_id, "ANTENNA BUS: someone whispered behind IRQ7", 0.72):
			return
	if not await _boot_write(boot_id, "Detecting IDE drives...", 0.72, true):
		return
	if not await _boot_write(boot_id, "Primary Master: ROOM45_DISK 512MB", 0.58, true):
		return
	var boot_priority := "HDD"
	if _desktop != null and _desktop.has_method("get_bios_boot_priority"):
		boot_priority = str(_desktop.get_bios_boot_priority())
	if not await _boot_write(boot_id, "Press F1 now for SETUP", 1.20):
		return
	if boot_priority == "FLOPPY":
		if not await _boot_write(boot_id, "Boot priority: FLOPPY", 0.42, true):
			return
		if not await _boot_write(boot_id, "Drive A: not ready. Falling back to HDD...", 0.86, true):
			return
	elif boot_priority == "ANTENNA":
		if not await _boot_write(boot_id, "Boot priority: ANTENNA", 0.42, true):
			return
		if not await _boot_write(boot_id, "Listening to local signal... no bootable station", 0.86, true):
			return
	if not await _boot_write(boot_id, "Booting from C:\\", 0.58):
		return
	if not await _boot_write(boot_id, "Loading ROOM45.SYS", 0.66, true):
		return
	if not await _boot_write(boot_id, "Starting Shindows XP...", 0.58):
		return
	if _desktop != null:
		_desktop.run_os_boot()
	_tween_screen_emission(1.4, 0.35)
	_booting = false
	_bios_setup_active = false
	print("[SHINDOWS] bios done -> os boot")


func trigger_world_event(name: String) -> void:
	_trigger_event(name.strip_edges().to_lower())


func _trigger_event(ev: String) -> void:
	match ev:
		"свет", "light", "lights":
			_flicker_room_lights()
		"звонок", "ring", "call", "phone":
			_play_ring()
			_flicker_room_lights()
		_:
			pass


func _get_room_lights() -> Array:
	var lights: Array = []
	var explicit := get_node_or_null(room_lights_path)
	if explicit != null:
		if explicit is Light3D:
			lights.append(explicit)
		lights.append_array(explicit.find_children("*", "Light3D", true, false))
	else:
		lights = get_tree().root.find_children("*", "Light3D", true, false)
	# Don't flicker the computer's own status LEDs.
	lights.erase(_power_led_light)
	lights.erase(_activity_led_light)
	return lights


func _flicker_room_lights() -> void:
	for l in _get_room_lights():
		var light := l as Light3D
		if light == null or light.light_energy <= 0.0:
			continue
		var base := light.light_energy
		var tw := create_tween()
		tw.tween_property(light, "light_energy", base * 0.1, 0.05)
		tw.tween_property(light, "light_energy", base, 0.06)
		tw.tween_property(light, "light_energy", base * 0.2, 0.05)
		tw.tween_property(light, "light_energy", base, 0.10)
