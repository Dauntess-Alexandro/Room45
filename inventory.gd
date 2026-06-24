extends Node
## 4-слотовый хотбар-инвентарь. Висит ребёнком на Player.
## Владеет слотами и активным выбором (что в руке). «Как предмет выглядит в
## руке» решает сам предмет (pickup_prop.gd) — Inventory только дёргает его хуки.

const SLOT_COUNT := 4
const DROP_DIST  := 0.6   ## на сколько метров перед камерой падает выброшенный предмет

signal changed   ## любое изменение (взяли/выбросили/переключили) — хотбар перерисуется

## Пути относительно Player (Inventory — его ребёнок).
@export var anchor_path: NodePath = NodePath("../Camera3D/HeldItemAnchor")
@export var camera_path: NodePath = NodePath("../Camera3D")

var slots: Array = [null, null, null, null]
var active_index: int = 0

@onready var _anchor: Node3D = get_node_or_null(anchor_path)
@onready var _camera: Camera3D = get_node_or_null(camera_path)


func _ready() -> void:
	add_to_group("inventory")


func has_free_slot() -> bool:
	return _first_free_slot() != -1


func is_full() -> bool:
	return _first_free_slot() == -1


func get_slot(index: int) -> Node:
	if index < 0 or index >= SLOT_COUNT:
		return null
	return slots[index]


## Положить предмет в первый свободный слот. Если рука была пуста — сразу в руку.
func add_item(prop: Node3D) -> bool:
	var idx := _first_free_slot()
	if idx == -1:
		return false
	var hand_was_empty: bool = slots[active_index] == null
	slots[idx] = prop
	prop.enter_inventory(_anchor)
	if hand_was_empty:
		active_index = idx
		prop.set_held_visible(true)
	changed.emit()
	return true


func select_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT or index == active_index:
		return
	var current = slots[active_index]
	if current != null:
		current.set_held_visible(false)
	active_index = index
	var next = slots[index]
	if next != null:
		next.set_held_visible(true)
	changed.emit()


func select_next() -> void:
	select_slot((active_index + 1) % SLOT_COUNT)


func select_prev() -> void:
	select_slot((active_index - 1 + SLOT_COUNT) % SLOT_COUNT)


func drop_active() -> void:
	var prop = slots[active_index]
	if prop == null:
		return
	prop.release_to_world(_drop_transform())
	slots[active_index] = null
	changed.emit()


func _first_free_slot() -> int:
	for i in range(SLOT_COUNT):
		if slots[i] == null:
			return i
	return -1


func _drop_transform() -> Transform3D:
	if _camera == null:
		return Transform3D.IDENTITY
	var forward := -_camera.global_basis.z
	var origin := _camera.global_position + forward * DROP_DIST + Vector3(0, -0.2, 0)
	return Transform3D(Basis.IDENTITY, origin)
