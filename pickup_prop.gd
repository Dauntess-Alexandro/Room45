extends RigidBody3D

const CARRY_DIST := 1.2  ## metres in front of camera
const SPRING := 15.0     ## spring stiffness — higher = snappier
const MAX_DIST := 2.5    ## auto-drop if player moves farther than this
const MAX_SPEED := 8.0   ## cap velocity to prevent tunnelling through thin walls

var _carrying := false
var _player: Node3D = null
var _has_been_grabbed := false


func is_grabbable() -> bool:
	return true


func is_physics_prop() -> bool:
	return true


func is_being_carried() -> bool:
	return _carrying


func get_prompt() -> String:
	return "[ЛКМ]  нести" if _carrying else "[ЛКМ]  взять"


func grab_begin(player: Node3D) -> void:
	if not _has_been_grabbed:
		freeze = false
		_has_been_grabbed = true
	_carrying = true
	_player = player
	add_collision_exception_with(player)


func grab_end() -> void:
	_carrying = false
	if _player != null:
		remove_collision_exception_with(_player)
	_player = null


func _physics_process(_delta: float) -> void:
	if not _carrying or _player == null or not is_instance_valid(_player):
		return
	var camera: Camera3D = _player.get_node_or_null("Camera3D")
	if camera == null:
		_carrying = false  ## signal player.gd to call grab_end() cleanly
		return
	if global_position.distance_to(_player.global_position) > MAX_DIST:
		_carrying = false  ## signal player.gd to call grab_end() cleanly
		return
	var target := camera.global_position + (-camera.global_basis.z) * CARRY_DIST
	linear_velocity = ((target - global_position) * SPRING).limit_length(MAX_SPEED)
