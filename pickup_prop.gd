extends RigidBody3D
## Физический предмет, который можно взять в инвентарь и держать в руке.
## Сам не решает, когда его берут/кладут — этим управляет Inventory.

@export var visual_path: NodePath = NodePath("Model")
@export var display_name: String = ""           ## имя для UI; пусто → имя узла
@export var inventory_icon: Texture2D           ## иконка слота

## Как предмет лежит в руке.
const HOLD_POS   := Vector3(0.14, -0.30, -0.43)
const HOLD_ROT   := Vector3(15.0, 40.0, -8.0)
const HOLD_SCALE := Vector3(0.04, 0.04, 0.04)

## Покачивание при ходьбе.
const SWAY_FREQ := 2.2
const SWAY_X    := 0.010
const SWAY_Y    := 0.005

## Анимация появления в руке.
const ANIM_IN := 0.28

var _held         := false   ## показан ли сейчас в руке
var _animating_in := false
var _visual: Node3D = null
var _original_visual_transform: Transform3D
var _anchor: Node3D = null
var _player: Node3D = null


func is_physics_prop() -> bool:
	return true


func is_held() -> bool:
	return _held


func get_prompt() -> String:
	return "[E]  взять"


func get_display_name() -> String:
	return display_name if display_name != "" else name


func get_inventory_icon() -> Texture2D:
	return inventory_icon


## Inventory зовёт при подборе: «припарковать» тело (физика/коллизия off),
## перенести визуал под руку игрока, спрятать до активации слота.
func enter_inventory(anchor: Node3D) -> void:
	var visual := get_node_or_null(visual_path) as Node3D
	if visual == null or anchor == null:
		return
	_anchor = anchor
	_visual = visual
	_player = get_tree().get_first_node_in_group("player")
	_original_visual_transform = visual.transform

	freeze          = true
	collision_layer = 0
	collision_mask  = 0

	remove_child(visual)
	anchor.add_child(visual)
	visual.scale            = HOLD_SCALE
	visual.position         = HOLD_POS
	visual.rotation_degrees = HOLD_ROT
	visual.visible          = false
	_held = false


## Показать/спрятать предмет в руке (вызывает Inventory при переключении слота).
func set_held_visible(value: bool) -> void:
	if _visual == null:
		return
	if value:
		_visual.visible = true
		_held = true
		_play_appear()
	else:
		_visual.visible = false
		_held = false


## Inventory зовёт при выбросе: вернуть визуал телу, поставить тело в точку,
## включить физику — предмет падает.
func release_to_world(global_xform: Transform3D) -> void:
	if _visual != null:
		var parent := _visual.get_parent()
		if parent != null:
			parent.remove_child(_visual)
		add_child(_visual)
		_visual.transform = _original_visual_transform
	global_transform = global_xform
	collision_layer  = 1
	collision_mask   = 1
	freeze           = false
	_held    = false
	_anchor  = null
	_visual  = null


func _play_appear() -> void:
	_visual.position         = HOLD_POS + Vector3(0.06, -0.25, 0.0)
	_visual.rotation_degrees = HOLD_ROT + Vector3(-20.0, 0.0, -30.0)
	_animating_in = true
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_visual, "position", HOLD_POS, ANIM_IN)
	tw.parallel().tween_property(_visual, "rotation_degrees", HOLD_ROT, ANIM_IN)
	tw.tween_callback(func(): _animating_in = false)


func _process(_delta: float) -> void:
	## Покачивание, только пока в руке и не идёт анимация появления.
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
