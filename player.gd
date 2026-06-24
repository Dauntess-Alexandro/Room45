extends CharacterBody3D
## First-person player controller (VotV-style).
##
## Features: WASD movement, mouse look, sprint, crouch and jump, plus a
## centered RayCast3D used to detect and trigger `Interactable` objects.
##
## The interaction prompt lives in the Main scene's UI layer; this controller
## reaches it through the two exported NodePaths below (set on the Player
## instance inside main.tscn), so the controller stays self-contained and the
## UI can live wherever it likes.

# --- Movement tuning ---------------------------------------------------------
@export_group("Movement")
@export var mouse_sensitivity: float = 0.0025
@export var walk_speed: float = 3.0
@export var sprint_speed: float = 6.0
@export var crouch_speed: float = 1.5
@export var jump_velocity: float = 4.2
@export var acceleration: float = 12.0   ## How snappily we reach target speed.
@export var grab_max_distance: float = 2.5  ## how far the player can be and still hold a physics door

# --- Crouch tuning -----------------------------------------------------------
@export_group("Crouch")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_camera_y: float = 1.6
@export var crouch_camera_y: float = 0.9
@export var crouch_lerp_speed: float = 10.0

# --- Look limits -------------------------------------------------------------
@export_group("Look")
@export var min_pitch: float = -1.5   ## radians (~ -86 deg)
@export var max_pitch: float = 1.5    ## radians (~ +86 deg)

# --- UI links (set on the Player instance in main.tscn) ----------------------
@export_group("UI Links")
@export var prompt_root_path: NodePath
@export var prompt_label_path: NodePath

@export_group("Interaction")
## StaticBodies a small prop may sit *inside* (e.g. a shelf's solid collision box).
## The interaction ray is told to ignore these, so props resting on/in them stay
## grabbable. The bodies still block the player's movement and still occlude nothing
## else — walls are untouched, so you still can't interact through walls.
@export var interaction_passthrough_paths: Array[NodePath] = []

# --- Node references ---------------------------------------------------------
@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay
@onready var held_item_anchor: Node3D = get_node_or_null("Camera3D/HeldItemAnchor") as Node3D
@onready var capsule: CollisionShape3D = $CollisionShape3D
@onready var prompt_root: Control = get_node_or_null(prompt_root_path)
@onready var prompt_label: Label = get_node_or_null(prompt_label_path)
@onready var inventory: Node = get_node_or_null("Inventory")

# --- Internal state ----------------------------------------------------------
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _pitch: float = 0.0
var _is_crouching: bool = false
var _current_target: Object = null
var _grabbed_door: Node = null
var _grab_button: int = 0
var _held_item: Node3D = null


func _ready() -> void:
	# Capture the mouse for first-person look.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Never let our own body block the interaction ray.
	interaction_ray.add_exception(self)
	# Let the ray reach props that sit inside furniture collision (e.g. a lighter
	# resting on a shelf, where the shelf's solid box would otherwise block it).
	for path in interaction_passthrough_paths:
		var body := get_node_or_null(path)
		if body is CollisionObject3D:
			interaction_ray.add_exception(body)
	_set_prompt_visible(false)
	# Let other nodes (e.g. the cat) reliably find the player.
	add_to_group("player")


func _unhandled_input(event: InputEvent) -> void:
	# Mouse look.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, min_pitch, max_pitch)
		camera.rotation.x = _pitch

	# Re-capture the mouse after closing the pause menu (Esc is handled there).
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# --- Inventory hotbar ---
	if inventory == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			inventory.select_prev()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			inventory.select_next()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: inventory.select_slot(0)
			KEY_2: inventory.select_slot(1)
			KEY_3: inventory.select_slot(2)
			KEY_4: inventory.select_slot(3)
			KEY_G: inventory.drop_active()


func _physics_process(delta: float) -> void:
	_update_crouch(delta)
	_update_movement(delta)
	_update_interaction()


# --- Movement ----------------------------------------------------------------
func _update_movement(delta: float) -> void:
	# Gravity.
	if not is_on_floor():
		velocity.y -= _gravity * delta

	# Jump (not while crouched).
	if is_on_floor() and Input.is_action_just_pressed("jump") and not _is_crouching:
		velocity.y = jump_velocity

	# Desired horizontal direction, relative to where we face.
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	# Pick a speed based on state.
	var speed: float = walk_speed
	if _is_crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint"):
		speed = sprint_speed

	# Smoothly accelerate toward the target horizontal velocity.
	var target: Vector3 = direction * speed
	var weight: float = clamp(acceleration * delta, 0.0, 1.0)
	velocity.x = lerp(velocity.x, target.x, weight)
	velocity.z = lerp(velocity.z, target.z, weight)

	move_and_slide()


# --- Crouch ------------------------------------------------------------------
func _update_crouch(delta: float) -> void:
	_is_crouching = Input.is_action_pressed("crouch")

	var shape := capsule.shape as CapsuleShape3D
	if shape == null:
		return

	var weight: float = clamp(crouch_lerp_speed * delta, 0.0, 1.0)
	var target_height: float = crouch_height if _is_crouching else stand_height
	shape.height = lerp(shape.height, target_height, weight)
	# Keep the capsule's feet planted on the floor as it shrinks/grows.
	capsule.position.y = shape.height * 0.5

	var target_camera_y: float = crouch_camera_y if _is_crouching else stand_camera_y
	camera.position.y = lerp(camera.position.y, target_camera_y, weight)


# --- Interaction -------------------------------------------------------------
func _update_interaction() -> void:
	# While operating a door (left mouse held), it swings itself. Keep going until
	# the button is released, the door is gone, or we walk too far away.
	if _grabbed_door != null:
		var still_valid := is_instance_valid(_grabbed_door)
		var holding := Input.is_mouse_button_pressed(_grab_button)
		var too_far := still_valid and global_position.distance_to(
			(_grabbed_door as Node3D).global_position) > grab_max_distance
		if not holding or too_far or not still_valid:
			if still_valid:
				_grabbed_door.grab_end()
			_grabbed_door = null
			_current_target = null
			_set_prompt_visible(false)
		return

	# Find what we are aiming at.
	var target: Object = null
	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider()
		if collider is Interactable:
			target = collider
			# Some interactables (e.g. a wall switch) should only respond at
			# arm's reach. Honour their per-object distance limit.
			var max_dist: float = (collider as Interactable).max_interact_distance
			if max_dist > 0.0:
				var dist := interaction_ray.global_position.distance_to(interaction_ray.get_collision_point())
				if dist > max_dist:
					target = null
		elif collider != null and collider.has_method("is_grabbable") and collider.is_grabbable():
			var gdist := interaction_ray.global_position.distance_to(interaction_ray.get_collision_point())
			if gdist <= grab_max_distance:
				target = collider
		elif collider != null and collider.has_method("is_physics_prop") and collider.is_physics_prop():
			var pdist := interaction_ray.global_position.distance_to(interaction_ray.get_collision_point())
			if pdist <= 1.8:
				target = collider

	# Update the on-screen prompt only when the target changes.
	if target != _current_target:
		_current_target = target
		if target != null:
			_refresh_prompt_text()
			_set_prompt_visible(true)
		else:
			_set_prompt_visible(false)

	if _current_target == null:
		return

	# Grabbable door: hold LMB/RMB. Physics prop: tap E to pick up. Else: tap E.
	if _current_target.has_method("is_grabbable") and _current_target.is_grabbable():
		# Physics door: hold LMB to open, RMB to close.
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if _current_target.grab_begin(self, true):
				_grab_button = MOUSE_BUTTON_LEFT
				_grabbed_door = _current_target
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			if _current_target.grab_begin(self, false):
				_grab_button = MOUSE_BUTTON_RIGHT
				_grabbed_door = _current_target
	elif _current_target.has_method("is_physics_prop") and _current_target.is_physics_prop():
		# Physics prop: tap E → into inventory.
		if Input.is_action_just_pressed("interact") and inventory != null:
			if inventory.add_item(_current_target):
				_current_target = null
				_set_prompt_visible(false)
	elif Input.is_action_just_pressed("interact"):
		_current_target.interact(self)
		if not is_instance_valid(_current_target):
			_current_target = null
			_set_prompt_visible(false)
		else:
			_refresh_prompt_text()


func _refresh_prompt_text() -> void:
	if prompt_label == null or _current_target == null or not _current_target.has_method("get_prompt"):
		return
	# Tap interactables use the "[E]" key; grabbable doors carry their own key hint.
	if _current_target is Interactable:
		prompt_label.text = "[E]  " + _current_target.get_prompt()
	else:
		prompt_label.text = _current_target.get_prompt()


func _set_prompt_visible(value: bool) -> void:
	if prompt_root != null:
		prompt_root.visible = value


func hold_item(
	item: Node3D,
	local_position: Vector3 = Vector3(0.22, -0.22, -0.55),
	local_rotation_degrees: Vector3 = Vector3.ZERO,
	local_scale: Vector3 = Vector3.ONE
) -> bool:
	if item == null or held_item_anchor == null:
		return false
	if _held_item != null and is_instance_valid(_held_item):
		return false

	var previous_parent := item.get_parent()
	if previous_parent != null:
		previous_parent.remove_child(item)
	held_item_anchor.add_child(item)
	item.position = local_position
	item.rotation_degrees = local_rotation_degrees
	item.scale = local_scale
	_disable_item_collision(item)
	_held_item = item
	return true


func _disable_item_collision(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = true
	for child in node.get_children():
		_disable_item_collision(child)
