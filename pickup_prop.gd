extends RigidBody3D

@export var visual_path: NodePath = NodePath("Model")

const HOLD_POS   := Vector3(0.2, -0.23, -0.48)
const HOLD_ROT   := Vector3(68.0, 8.0, -14.0)
const HOLD_SCALE := Vector3(0.04, 0.04, 0.04)
const PLACE_DIST := 1.5  ## fallback drop distance when ray hits nothing

var _held := false
var _visual: Node3D = null
var _original_visual_transform: Transform3D
var _player: Node3D = null


func is_physics_prop() -> bool:
	return true


func is_held() -> bool:
	return _held


func get_prompt() -> String:
	return "[E]  положить" if _held else "[E]  взять"


func interact(by: Node) -> void:
	if _held:
		_place(by as Node3D)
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
	_held = true
	_visual = visual
	_original_visual_transform = visual.transform

	freeze = true
	collision_layer = 0
	collision_mask = 0

	remove_child(visual)
	anchor.add_child(visual)
	visual.position = HOLD_POS
	visual.rotation_degrees = HOLD_ROT
	visual.scale = HOLD_SCALE


func _place(player: Node3D) -> void:
	if _visual == null:
		_held = false
		_player = null
		return

	var ray := player.get("interaction_ray") as RayCast3D
	var place_pos: Vector3
	if ray != null and ray.is_colliding():
		place_pos = ray.get_collision_point() + ray.get_collision_normal() * 0.05
	else:
		var cam := player.get_node_or_null("Camera3D") as Camera3D
		if cam != null:
			place_pos = cam.global_position + (-cam.global_basis.z) * PLACE_DIST
		else:
			place_pos = player.global_position + Vector3(0, 0.5, -1.0)

	var anchor := _visual.get_parent()
	anchor.remove_child(_visual)
	add_child(_visual)
	_visual.transform = _original_visual_transform

	global_position = place_pos
	rotation = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1
	_held = false
	_player = null
	_visual = null
	freeze = false
