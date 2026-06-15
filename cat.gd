extends Node3D
## Drives the animated cat: makes it wander the living-room floor — walk to a
## random spot, pause and look around, repeat. The model has a real skeleton,
## so "Walk"/"Idle" are played on its AnimationPlayer. Its colours come straight
## from the model's own materials (grey coat, white chest, blue eyes).

## Open patch of floor the cat roams (world X/Z) and the floor height (Y).
@export var area_center: Vector3 = Vector3(2.0, 0.02, 5.0)
@export var area_half: Vector2 = Vector2(0.8, 0.9)   # half-size in X and Z
@export var walk_speed: float = 0.35
@export var turn_speed: float = 4.0

@onready var _anim: AnimationPlayer = _find_anim(self)

var _walk_name := ""
var _idle_name := ""
var _target: Vector3
var _state := "idle"
var _wait := 0.0

func _ready() -> void:
	randomize()
	_resolve_anims()
	_begin_idle(randf_range(0.5, 2.0))

func _resolve_anims() -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		var ln := n.to_lower()
		if ln.contains("walk"):
			_walk_name = n
		elif ln.contains("idle"):
			_idle_name = n
		# loop every clip so it cycles forever
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func _play(name: String) -> void:
	if _anim and name != "" and _anim.current_animation != name:
		_anim.play(name)

func _begin_idle(t: float) -> void:
	_state = "idle"
	_wait = t
	_play(_idle_name)

func _pick_new_target() -> void:
	_target = area_center + Vector3(
		randf_range(-area_half.x, area_half.x), 0.0,
		randf_range(-area_half.y, area_half.y))

func _process(delta: float) -> void:
	match _state:
		"idle":
			_wait -= delta
			if _wait <= 0.0:
				_pick_new_target()
				_state = "walk"
				_play(_walk_name)
		"walk":
			var to := _target - global_position
			to.y = 0.0
			var dist := to.length()
			if dist < 0.06:
				_begin_idle(randf_range(2.0, 5.0))
				return
			var dir := to / dist
			# model faces +Z; turn smoothly toward the travel direction
			var want_yaw := atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * turn_speed, 0.0, 1.0))
			global_position += dir * walk_speed * delta

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null
