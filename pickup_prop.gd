extends RigidBody3D

@export var visual_path: NodePath = NodePath("Model")

const HOLD_POS   := Vector3(0.2, -0.23, -0.48)
const HOLD_ROT   := Vector3(68.0, 8.0, -14.0)
const HOLD_SCALE := Vector3(0.04, 0.04, 0.04)

var _held := false
var _visual: Node3D = null
var _original_visual_transform: Transform3D
var _home_transform: Transform3D  ## world-space transform to return to on place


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
		return false  ## home is behind the camera
	var closest := cam.global_position + ray_dir * along
	return closest.distance_to(home_pos) <= 0.5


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

	_held = true
	_visual = visual
	_original_visual_transform = visual.transform
	_home_transform = global_transform  ## remember where to put it back

	freeze = true
	collision_layer = 0
	collision_mask = 0

	remove_child(visual)
	anchor.add_child(visual)
	visual.position = HOLD_POS
	visual.rotation_degrees = HOLD_ROT
	visual.scale = HOLD_SCALE


func _place() -> void:
	if _visual == null:
		_held = false
		return

	var anchor := _visual.get_parent()
	anchor.remove_child(_visual)
	add_child(_visual)
	_visual.transform = _original_visual_transform

	global_transform = _home_transform
	collision_layer = 1
	collision_mask = 1
	_held = false
	_visual = null
	freeze = true  ## back in its spot — stays frozen like at scene start
