extends RigidBody3D

@export var visual_path: NodePath = NodePath("Model")

## Variant 1 — tuned hold transform
const HOLD_POS   := Vector3(0.17, -0.27, -0.46)
const HOLD_ROT   := Vector3(65.0, 22.0, -6.0)
const HOLD_SCALE := Vector3(0.04, 0.04, 0.04)

## Variant 2 — sway while walking
const SWAY_FREQ := 2.2    ## oscillation frequency (Hz)
const SWAY_X    := 0.010  ## lateral amplitude per m/s of player speed
const SWAY_Y    := 0.005  ## vertical amplitude per m/s

## Variant 3 — animation durations
const ANIM_IN  := 0.28
const ANIM_OUT := 0.20

var _held         := false
var _placing      := false
var _animating_in := false
var _visual: Node3D = null
var _original_visual_transform: Transform3D
var _home_transform: Transform3D
var _player: Node3D = null


func is_physics_prop() -> bool:
	return true


func is_held() -> bool:
	return _held


func get_prompt() -> String:
	return "[E]  положить" if _held else "[E]  взять"


func can_place(player: Node3D) -> bool:
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return false
	var home_pos := _home_transform.origin
	if player.global_position.distance_to(home_pos) > 3.0:
		return false
	var ray_dir := -cam.global_basis.z
	var to_home := home_pos - cam.global_position
	var along := to_home.dot(ray_dir)
	if along <= 0.0:
		return false
	return (cam.global_position + ray_dir * along).distance_to(home_pos) <= 0.5


func interact(by: Node) -> void:
	if _held:
		_place()
	else:
		_pick_up(by as Node3D)


func _pick_up(player: Node3D) -> void:
	var visual := get_node_or_null(visual_path) as Node3D
	if visual == null:
		return
	var anchor: Node3D = player.get_node_or_null("Camera3D/HeldItemAnchor")
	if anchor == null:
		return

	_player = player
	_held   = true
	_visual = visual
	_original_visual_transform = visual.transform
	_home_transform = global_transform

	freeze          = true
	collision_layer = 0
	collision_mask  = 0

	remove_child(visual)
	anchor.add_child(visual)
	visual.scale = HOLD_SCALE

	## Variant 3: start off-screen low-right with extra tilt, tween into hand
	visual.position         = HOLD_POS + Vector3(0.06, -0.25, 0.0)
	visual.rotation_degrees = HOLD_ROT + Vector3(-20.0, 0.0, -30.0)

	_animating_in = true
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(visual, "position",         HOLD_POS, ANIM_IN)
	tw.parallel().tween_property(visual, "rotation_degrees", HOLD_ROT, ANIM_IN)
	tw.tween_callback(func(): _animating_in = false)


func _place() -> void:
	if _visual == null or _placing:
		return
	_placing = true
	_held    = false  ## player.gd clears _held_prop on the next frame

	## Variant 3: animate out before restoring to home position
	var visual := _visual
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(visual, "position",
		HOLD_POS + Vector3(0.08, -0.28, 0.04), ANIM_OUT)
	tw.parallel().tween_property(visual, "rotation_degrees",
		HOLD_ROT + Vector3(-15.0, 0.0, -25.0), ANIM_OUT)
	await tw.finished

	if not is_instance_valid(self) or not is_instance_valid(visual):
		_placing = false
		return

	var anchor := visual.get_parent()
	if anchor != null:
		anchor.remove_child(visual)
	add_child(visual)
	visual.transform = _original_visual_transform

	global_transform = _home_transform
	collision_layer  = 1
	collision_mask   = 1
	_visual  = null
	_player  = null
	_placing = false
	freeze   = true


func _process(_delta: float) -> void:
	## Variant 2: sway the visual while held and not animating
	if not _held or _visual == null or _animating_in:
		return
	var speed := 0.0
	if _player != null and is_instance_valid(_player) and _player is CharacterBody3D:
		speed = (_player as CharacterBody3D).velocity.length()
	var t := Time.get_ticks_msec() * 0.001
	_visual.position = HOLD_POS + Vector3(
		sin(t * SWAY_FREQ) * speed * SWAY_X,
		sin(t * SWAY_FREQ * 2.0) * speed * SWAY_Y,
		0.0
	)
