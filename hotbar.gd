extends Control
## Хотбар внизу по центру: 4 слота. Показывает иконки занятых слотов и
## подсвечивает активный. Перерисовывается по сигналу Inventory.changed.

const ACTIVE_MOD := Color(1, 1, 1, 1)      ## активный слот — полная яркость
const IDLE_MOD   := Color(1, 1, 1, 0.45)   ## неактивный — приглушён

var _inventory: Node = null
var _frames: Array = []   ## Panel каждого слота
var _icons: Array = []    ## TextureRect внутри слота


func _ready() -> void:
	for i in range(4):
		_frames.append(get_node_or_null("Slot%d" % (i + 1)))
		_icons.append(get_node_or_null("Slot%d/Icon" % (i + 1)))
	_inventory = get_tree().get_first_node_in_group("inventory")
	if _inventory != null:
		_inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for i in range(4):
		var prop: Node = _inventory.get_slot(i) if _inventory != null else null
		var icon: TextureRect = _icons[i]
		if icon != null:
			if prop != null and prop.has_method("get_inventory_icon"):
				icon.texture = prop.get_inventory_icon()
				icon.visible = icon.texture != null
			else:
				icon.texture = null
				icon.visible = false
		var frame: Control = _frames[i]
		if frame != null:
			var is_active: bool = _inventory != null and _inventory.active_index == i
			frame.modulate = ACTIVE_MOD if is_active else IDLE_MOD
