# Инвентарь на 4 слота (VotV-style хотбар) — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Хотбар на 4 слота: E кладёт предмет в инвентарь, колесо мыши / клавиши 1–4 переключают активный слот (предмет в руке), G выбрасывает перед собой; внизу экрана 4 рамки с иконками, активная подсвечена.

**Architecture:** Вариант A — предметы остаются живыми узлами сцены. Новый узел `Inventory` (на игроке) владеет 4 слотами и активным выбором; делегирует «как предмет в руке» самому предмету. `pickup_prop.gd` теряет «домашнее место» и получает хуки инвентаря. `player.gd` роутит ввод. `hotbar.gd` рисует UI по сигналу `changed`.

**Tech Stack:** Godot 4.6 GDScript, RigidBody3D, Control/Panel UI, Blender 5.1 headless для рендера иконок. Запуск/проверка — через `godot` MCP (`run_project` → `get_debug_output` → `stop_project`).

## Global Constraints

- Godot **4.6**, Forward+, 1920×1080. Главная сцена `res://main.tscn`.
- В проекте **нет фреймворка юнит-тестов**. «Тест» каждой задачи = запустить проект через godot MCP и убедиться в выводе, что **нет** строк `SCRIPT ERROR` / `ERROR` (известные довоенные варнинги navmesh/cat/desktop_os игнорируем), плюс ручной чек-лист поведения.
- Узлы сцены: `Player` (корень, `parent="."`), `UI` (CanvasLayer, корень), `Player/Camera3D/HeldItemAnchor` (Node3D), `Player/Camera3D/InteractionRay` (RayCast3D).
- `main.tscn` заголовок — `[gd_scene format=3 ...]` **без** `load_steps`; счётчик обновлять не нужно, просто добавляй `[ext_resource ...]`.
- Игрок уже в группе `"player"` (`player.gd::_ready`).
- Палитра UI: бирюзово-зелёная, `Color(0, 1, 0.6, …)` — как кроссхэр.
- Коммиты с подписью `Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>`.

---

## Файлы

| Действие | Путь | Ответственность |
|----------|------|-----------------|
| Создать | `c:/Room45/inventory.gd` | «Мозг»: 4 слота, активный индекс, add/select/drop, сигнал `changed` |
| Изменить | `c:/Room45/pickup_prop.gd` | Предмет: убрать «дом», добавить `enter_inventory`/`set_held_visible`/`release_to_world` + геттеры |
| Изменить | `c:/Room45/player.gd` | Ввод: E→add_item, колесо/1-4→select, G→drop; убрать старый `_held_prop`-блок |
| Изменить | `c:/Room45/main.tscn` | Узел `Inventory` под Player; узлы хотбара под UI; ext_resource иконки/скриптов |
| Создать | `c:/Room45/hotbar.gd` | UI хотбара: рисует слоты/иконки/подсветку по `changed` |
| Создать | `c:/Room45/tools/render_icon.py` | Blender-скрипт: GLB → PNG-иконка на прозрачном фоне |
| Создать (рендером) | `c:/Room45/icons/lighter.png` | Иконка зажигалки |

---

## Task 1: inventory.gd — «мозг» инвентаря

**Files:**
- Create: `c:/Room45/inventory.gd`

**Interfaces:**
- Produces (для player.gd и hotbar.gd):
  - `add_item(prop: Node3D) -> bool`
  - `select_slot(index: int) -> void`
  - `select_next() -> void`, `select_prev() -> void`
  - `drop_active() -> void`
  - `get_slot(index: int) -> Node`
  - `is_full() -> bool`, `has_free_slot() -> bool`
  - `var active_index: int`
  - `signal changed`
- Consumes (от pickup_prop.gd, Task 2): `prop.enter_inventory(anchor)`, `prop.set_held_visible(bool)`, `prop.release_to_world(global_xform)`.
- Узел добавляет себя в группу `"inventory"` (hotbar найдёт его через группу).

- [ ] **Шаг 1: Создать файл `c:/Room45/inventory.gd`**

```gdscript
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
```

- [ ] **Шаг 2: Проверить, что файл парсится**

Запусти проект и прочитай вывод:
- `mcp__godot__run_project` путь `C:/Room45`
- `mcp__godot__get_debug_output`
- `mcp__godot__stop_project`

Ожидаемое: нет `SCRIPT ERROR` про `inventory.gd`. (Сам узел в сцену ещё не добавлен — это нормально, проверяем только что скрипт компилируется без синтаксических ошибок. Godot парсит .gd при загрузке проекта.)

- [ ] **Шаг 3: Закоммитить**

```bash
git add inventory.gd
git commit -m "feat(inventory): add Inventory node — 4 slots, select/add/drop, changed signal"
```

---

## Task 2: pickup_prop.gd — убрать «дом», добавить хуки инвентаря

**Files:**
- Modify: `c:/Room45/pickup_prop.gd` (полностью переписать)

**Interfaces:**
- Produces (для Inventory, Task 1): `enter_inventory(anchor: Node3D) -> void`, `set_held_visible(value: bool) -> void`, `release_to_world(global_xform: Transform3D) -> void`, `get_display_name() -> String`, `get_inventory_icon() -> Texture2D`.
- Produces (для player.gd, Task 4): `is_physics_prop() -> bool`, `is_held() -> bool`, `get_prompt() -> String`.
- `@export var display_name: String`, `@export var inventory_icon: Texture2D` — задаются на узле в main.tscn (Task 6).

- [ ] **Шаг 1: Полностью заменить содержимое `c:/Room45/pickup_prop.gd` на:**

```gdscript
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
```

- [ ] **Шаг 2: Проверить парсинг**

`mcp__godot__run_project` `C:/Room45` → `mcp__godot__get_debug_output` → `mcp__godot__stop_project`.
Ожидаемое: нет `SCRIPT ERROR`. (Зажигалка сейчас «мертва» — её больше никто не подбирает, так как player.gd ещё зовёт старый интерфейс. Это починит Task 4. Главное — скрипт компилируется.)

- [ ] **Шаг 3: Закоммитить**

```bash
git add pickup_prop.gd
git commit -m "refactor(prop): drop home-return, add inventory hooks (enter/show/release)"
```

---

## Task 3: main.tscn — добавить узел Inventory под Player

**Files:**
- Modify: `c:/Room45/main.tscn`

**Interfaces:**
- Produces: узел `Player/Inventory` со скриптом `inventory.gd` — player.gd (Task 4) найдёт его как `$Inventory`; hotbar (Task 5) — через группу `"inventory"`.

- [ ] **Шаг 1: Добавить ext_resource для inventory.gd**

В `c:/Room45/main.tscn` найти строку (она на строке 70):
```
[ext_resource type="Script" uid="uid://cwqrc63hy782p" path="res://pickup_prop.gd" id="62_pickup_prop"]
```
**Сразу после неё** вставить:
```
[ext_resource type="Script" path="res://inventory.gd" id="63_inventory"]
```

- [ ] **Шаг 2: Добавить узел Inventory как ребёнка Player**

В `main.tscn` найти блок узла Player (строки 1275–1279):
```
[node name="Player" parent="." unique_id=821891331 instance=ExtResource("1_player")]
transform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, -0.037701845, -0.04842785, -1.3283021)
prompt_root_path = NodePath("../UI/InteractionPrompt")
prompt_label_path = NodePath("../UI/InteractionPrompt/PromptLabel")
interaction_passthrough_paths = Array[NodePath]([NodePath("../Furniture/ShelfBody")])
```
**Сразу после строки `interaction_passthrough_paths = ...`** (перед пустой строкой и блоком `[node name="Furniture"...]`) вставить:
```

[node name="Inventory" type="Node" parent="Player"]
script = ExtResource("63_inventory")
```

- [ ] **Шаг 3: Запустить и проверить**

`mcp__godot__run_project` `C:/Room45` → `mcp__godot__get_debug_output` → `mcp__godot__stop_project`.
Ожидаемое: нет `SCRIPT ERROR`, нет `ERROR` про `inventory.gd` или невалидный узел. В выводе может быть ошибка про `get_node_or_null(anchor_path)` только если путь неверен — тогда `_anchor`/`_camera` станут `null`, но падения быть не должно (мы используем `get_node_or_null`).

- [ ] **Шаг 4: Закоммитить**

```bash
git add main.tscn
git commit -m "feat(scene): add Inventory node under Player"
```

---

## Task 4: player.gd — роутинг ввода инвентаря

**Files:**
- Modify: `c:/Room45/player.gd`

**Interfaces:**
- Consumes (Inventory, Task 1): `inventory.add_item`, `select_slot`, `select_next`, `select_prev`, `drop_active`.
- Consumes (prop, Task 2): `is_physics_prop`, `is_held`, `get_prompt`.

- [ ] **Шаг 1: Удалить старое prop-состояние**

В `c:/Room45/player.gd` найти строку (≈63):
```gdscript
var _held_prop: Node = null
```
и **удалить её целиком**.

- [ ] **Шаг 2: Добавить ссылку на инвентарь**

В блоке `@onready` (после строки `@onready var prompt_label: Label = get_node_or_null(prompt_label_path)`, ≈53) добавить:
```gdscript
@onready var inventory: Node = get_node_or_null("Inventory")
```

- [ ] **Шаг 3: Удалить старый `_held_prop`-блок в начале `_update_interaction()`**

Найти и **удалить целиком** этот блок (≈153–173, начинается сразу после `func _update_interaction() -> void:` и его комментария):
```gdscript
	if _held_prop != null:
		var still_valid := is_instance_valid(_held_prop)
		var still_held: bool = still_valid and _held_prop.is_held()
		if not still_valid or not still_held:
			_held_prop = null
			_current_target = null
			_set_prompt_visible(false)
		elif _held_prop.can_place(self):
			_current_target = _held_prop
			_refresh_prompt_text()
			_set_prompt_visible(true)
			if Input.is_action_just_pressed("interact"):
				_held_prop.interact(self)
				if not (is_instance_valid(_held_prop) and _held_prop.is_held()):
					_held_prop = null
					_current_target = null
					_set_prompt_visible(false)
		else:
			_current_target = null
			_set_prompt_visible(false)
		return
```
(Сразу за ним должен остаться блок `if _grabbed_door != null:` — он не трогается.)

- [ ] **Шаг 4: Переписать ветку обработки нажатия для пропов**

Найти блок в конце `_update_interaction()` (≈223–242):
```gdscript
	# Grabbable door: hold LMB to open, RMB to close. Everything else: tap [E].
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
	elif Input.is_action_just_pressed("interact"):
		_current_target.interact(self)
		if not is_instance_valid(_current_target):
			_current_target = null
			_set_prompt_visible(false)
		else:
			_refresh_prompt_text()
		# Track a newly picked-up physics prop.
		if is_instance_valid(_current_target) and _current_target.has_method("is_held") and _current_target.is_held():
			_held_prop = _current_target
```
и **заменить его целиком** на:
```gdscript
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
```

- [ ] **Шаг 5: Добавить ввод инвентаря (колесо мыши + клавиши 1-4 + G)**

В `c:/Room45/player.gd` найти конец функции `_unhandled_input(event)` — последний её блок (≈90–92):
```gdscript
	# Re-capture the mouse after closing the pause menu (Esc is handled there).
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
```
**Сразу после него** (всё ещё внутри `_unhandled_input`) добавить:
```gdscript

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
```

- [ ] **Шаг 6: Запустить и проверить (первый полноценный игровой тест)**

`mcp__godot__run_project` `C:/Room45` → `mcp__godot__get_debug_output`.
Ожидаемое: нет `SCRIPT ERROR` / `ERROR`. Затем вручную (`C:\tools\godot --path C:/Room45`) проверить:
```
[ ] Навёл на зажигалку → подсказка "[E]  взять"
[ ] Нажал E → зажигалка исчезла с полки, появилась в руке (с анимацией)
[ ] Колесо мыши / клавиши 2,3,4 → рука пустеет (слот пуст); клавиша 1 → зажигалка снова в руке
[ ] G (когда зажигалка в руке) → она выпадает перед игроком и падает с физикой
[ ] Навёл на упавшую зажигалку → снова "[E]  взять", можно поднять
[ ] Двери ЛКМ/ПКМ работают как раньше
```
`mcp__godot__stop_project`.

- [ ] **Шаг 7: Закоммитить**

```bash
git add player.gd
git commit -m "feat(player): route input to inventory — E pick up, wheel/1-4 select, G drop"
```

---

## Task 5: hotbar.gd + UI-узлы хотбара

**Files:**
- Create: `c:/Room45/hotbar.gd`
- Modify: `c:/Room45/main.tscn`

**Interfaces:**
- Consumes (Inventory, Task 1): группа `"inventory"`, `get_slot(i)`, `active_index`, сигнал `changed`.
- Consumes (prop, Task 2): `get_inventory_icon()`.

- [ ] **Шаг 1: Создать `c:/Room45/hotbar.gd`**

```gdscript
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
```

- [ ] **Шаг 2: Добавить ext_resource для hotbar.gd**

В `c:/Room45/main.tscn` найти строку:
```
[ext_resource type="Script" path="res://inventory.gd" id="63_inventory"]
```
**Сразу после неё** вставить:
```
[ext_resource type="Script" path="res://hotbar.gd" id="64_hotbar"]
```

- [ ] **Шаг 3: Добавить sub_resource для рамки слота**

В `main.tscn` найти строку (≈366):
```
[sub_resource type="BoxShape3D" id="LighterPickupShape"]
```
**Прямо перед ней** вставить:
```
[sub_resource type="StyleBoxFlat" id="HotbarSlotStyle"]
bg_color = Color(0, 0.05, 0.04, 0.45)
border_width_left = 2
border_width_top = 2
border_width_right = 2
border_width_bottom = 2
border_color = Color(0, 1, 0.6, 0.5)
corner_radius_top_left = 3
corner_radius_top_right = 3
corner_radius_bottom_right = 3
corner_radius_bottom_left = 3

```

- [ ] **Шаг 4: Добавить узлы хотбара под UI**

В `main.tscn` найти узел `PauseMenu` (≈1696):
```
[node name="PauseMenu" parent="UI" unique_id=1586447312 instance=ExtResource("9_pause")]
```
**Прямо перед ним** вставить весь блок хотбара (4 слота 72×72, по центру внизу, отступ 20px от низа):
```
[node name="Hotbar" type="Control" parent="UI"]
layout_mode = 3
anchors_preset = 7
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 0
mouse_filter = 2
script = ExtResource("64_hotbar")

[node name="Slot1" type="Panel" parent="UI/Hotbar"]
layout_mode = 1
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = -156.0
offset_top = -92.0
offset_right = -84.0
offset_bottom = -20.0
mouse_filter = 2
theme_override_styles/panel = SubResource("HotbarSlotStyle")

[node name="Icon" type="TextureRect" parent="UI/Hotbar/Slot1"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = 6.0
offset_top = 6.0
offset_right = -6.0
offset_bottom = -6.0
mouse_filter = 2
expand_mode = 1
stretch_mode = 5

[node name="Num" type="Label" parent="UI/Hotbar/Slot1"]
layout_mode = 0
offset_left = 4.0
offset_top = 0.0
offset_right = 22.0
offset_bottom = 18.0
mouse_filter = 2
theme_override_colors/font_color = Color(0, 1, 0.6, 0.8)
theme_override_font_sizes/font_size = 13
text = "1"

[node name="Slot2" type="Panel" parent="UI/Hotbar"]
layout_mode = 1
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = -76.0
offset_top = -92.0
offset_right = -4.0
offset_bottom = -20.0
mouse_filter = 2
theme_override_styles/panel = SubResource("HotbarSlotStyle")

[node name="Icon" type="TextureRect" parent="UI/Hotbar/Slot2"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = 6.0
offset_top = 6.0
offset_right = -6.0
offset_bottom = -6.0
mouse_filter = 2
expand_mode = 1
stretch_mode = 5

[node name="Num" type="Label" parent="UI/Hotbar/Slot2"]
layout_mode = 0
offset_left = 4.0
offset_top = 0.0
offset_right = 22.0
offset_bottom = 18.0
mouse_filter = 2
theme_override_colors/font_color = Color(0, 1, 0.6, 0.8)
theme_override_font_sizes/font_size = 13
text = "2"

[node name="Slot3" type="Panel" parent="UI/Hotbar"]
layout_mode = 1
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = 4.0
offset_top = -92.0
offset_right = 76.0
offset_bottom = -20.0
mouse_filter = 2
theme_override_styles/panel = SubResource("HotbarSlotStyle")

[node name="Icon" type="TextureRect" parent="UI/Hotbar/Slot3"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = 6.0
offset_top = 6.0
offset_right = -6.0
offset_bottom = -6.0
mouse_filter = 2
expand_mode = 1
stretch_mode = 5

[node name="Num" type="Label" parent="UI/Hotbar/Slot3"]
layout_mode = 0
offset_left = 4.0
offset_top = 0.0
offset_right = 22.0
offset_bottom = 18.0
mouse_filter = 2
theme_override_colors/font_color = Color(0, 1, 0.6, 0.8)
theme_override_font_sizes/font_size = 13
text = "3"

[node name="Slot4" type="Panel" parent="UI/Hotbar"]
layout_mode = 1
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = 84.0
offset_top = -92.0
offset_right = 156.0
offset_bottom = -20.0
mouse_filter = 2
theme_override_styles/panel = SubResource("HotbarSlotStyle")

[node name="Icon" type="TextureRect" parent="UI/Hotbar/Slot4"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
offset_left = 6.0
offset_top = 6.0
offset_right = -6.0
offset_bottom = -6.0
mouse_filter = 2
expand_mode = 1
stretch_mode = 5

[node name="Num" type="Label" parent="UI/Hotbar/Slot4"]
layout_mode = 0
offset_left = 4.0
offset_top = 0.0
offset_right = 22.0
offset_bottom = 18.0
mouse_filter = 2
theme_override_colors/font_color = Color(0, 1, 0.6, 0.8)
theme_override_font_sizes/font_size = 13
text = "4"

```

- [ ] **Шаг 5: Запустить и проверить**

`mcp__godot__run_project` `C:/Room45` → `mcp__godot__get_debug_output`.
Ожидаемое: нет `SCRIPT ERROR` / `ERROR`. Вручную:
```
[ ] Внизу по центру видны 4 рамки с цифрами 1-4
[ ] Слот 1 ярче остальных (активный по умолчанию)
[ ] Колесо мыши / клавиши 1-4 → подсветка перескакивает на выбранный слот
[ ] Взял зажигалку (E) → слот 1 стал активным/подсвечен (иконки пока нет — это Task 6)
```
`mcp__godot__stop_project`.

- [ ] **Шаг 6: Закоммитить**

```bash
git add hotbar.gd main.tscn
git commit -m "feat(ui): add 4-slot hotbar — frames, numbers, active highlight"
```

---

## Task 6: Иконки предметов (Blender-рендер) + привязка к зажигалке

**Files:**
- Create: `c:/Room45/tools/render_icon.py`
- Create (рендером): `c:/Room45/icons/lighter.png`
- Modify: `c:/Room45/main.tscn`

**Interfaces:**
- Produces: `res://icons/lighter.png` + проставленные `display_name`/`inventory_icon` на `BasicLighter`, которые читает `pickup_prop.get_inventory_icon()` / `get_display_name()` (Task 2) и рисует hotbar (Task 5).

- [ ] **Шаг 1: Создать папку и скрипт `c:/Room45/tools/render_icon.py`**

```python
"""Рендер иконки предмета: GLB → PNG на прозрачном фоне.

Запуск (headless):
  blender --background --python tools/render_icon.py -- <input.glb> <output.png>
"""
import bpy
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb_path = argv[0]
out_path = argv[1]

# Пустая сцена.
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Импорт модели.
bpy.ops.import_scene.gltf(filepath=glb_path)

# Общий bounding box всех мешей.
meshes = [o for o in scene.objects if o.type == "MESH"]
min_c = Vector((1e9, 1e9, 1e9))
max_c = Vector((-1e9, -1e9, -1e9))
for o in meshes:
    for corner in o.bound_box:
        wc = o.matrix_world @ Vector(corner)
        for i in range(3):
            min_c[i] = min(min_c[i], wc[i])
            max_c[i] = max(max_c[i], wc[i])
center = (min_c + max_c) * 0.5
size = max((max_c - min_c).length, 0.001)

# Камера под углом 3/4.
cam_data = bpy.data.cameras.new("IconCam")
cam = bpy.data.objects.new("IconCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
direction = Vector((1.0, -1.0, 0.7)).normalized()
cam.location = center + direction * size * 1.6
look = center - cam.location
cam.rotation_euler = look.to_track_quat('-Z', 'Y').to_euler()
cam_data.lens = 50

# Свет.
light_data = bpy.data.lights.new("IconSun", type='SUN')
light_data.energy = 3.5
light = bpy.data.objects.new("IconSun", light_data)
scene.collection.objects.link(light)
light.rotation_euler = (0.6, 0.2, 0.4)

# Движок рендера (пробуем по очереди — id отличается между версиями Blender).
for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE', 'BLENDER_WORKBENCH'):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue

# Прозрачный PNG 256×256.
scene.render.film_transparent = True
scene.render.resolution_x = 256
scene.render.resolution_y = 256
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.filepath = out_path

bpy.ops.render.render(write_still=True)
print("ICON WRITTEN:", out_path)
```

- [ ] **Шаг 2: Отрендерить иконку зажигалки**

Выполнить (Blender headless, GUI не нужен):
```bash
mkdir -p c:/Room45/icons
"C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" --background --python c:/Room45/tools/render_icon.py -- c:/Room45/models/basic_lighter.glb c:/Room45/icons/lighter.png
```
Ожидаемое: в конце вывода строка `ICON WRITTEN: c:/Room45/icons/lighter.png`, файл `c:/Room45/icons/lighter.png` существует и не пустой (открыть и убедиться, что видна зажигалка на прозрачном фоне). Если зажигалки не видно/пусто — проверить, что путь к GLB верный и что в выводе нет ошибок импорта.

- [ ] **Шаг 3: Дать Godot импортировать иконку**

Запустить редактор один раз, чтобы Godot создал `.import` для PNG:
- `mcp__godot__run_project` `C:/Room45` (импорт ассетов происходит при загрузке проекта) → `mcp__godot__get_debug_output` → `mcp__godot__stop_project`.

Ожидаемое: нет `ERROR`. Появился файл `c:/Room45/icons/lighter.png.import`.

- [ ] **Шаг 4: Добавить ext_resource иконки и проставить её на BasicLighter**

В `c:/Room45/main.tscn` найти строку:
```
[ext_resource type="Script" path="res://hotbar.gd" id="64_hotbar"]
```
**Сразу после неё** вставить:
```
[ext_resource type="Texture2D" path="res://icons/lighter.png" id="65_lighter_icon"]
```

Затем найти блок узла `BasicLighter` (≈1478–1485):
```
[node name="BasicLighter" type="RigidBody3D" parent="Furniture" unique_id=185489353]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.918, 0.799, 0.405)
mass = 0.1
```
(далее идут `gravity_scale`/`linear_damp`/`angular_damp`/`script` — порядок строк может отличаться). **Сразу после строки `script = ExtResource("62_pickup_prop")`** добавить две строки:
```
display_name = "Зажигалка"
inventory_icon = ExtResource("65_lighter_icon")
```

- [ ] **Шаг 5: Запустить и проверить (полный визуальный тест)**

`mcp__godot__run_project` `C:/Room45` → `mcp__godot__get_debug_output`.
Ожидаемое: нет `SCRIPT ERROR` / `ERROR`. Вручную:
```
[ ] Взял зажигалку (E) → в слоте 1 хотбара появилась её иконка
[ ] Переключил слот (2) → зажигалка ушла из руки, но иконка в слоте 1 осталась
[ ] Вернулся на слот 1 → зажигалка снова в руке
[ ] G → иконка из слота 1 пропала (предмет выпал в мир)
```
`mcp__godot__stop_project`.

- [ ] **Шаг 6: Закоммитить**

```bash
git add tools/render_icon.py icons/lighter.png icons/lighter.png.import main.tscn
git commit -m "feat(inventory): render lighter icon, show it in hotbar slot"
```

---

## Task 7: Финальная проверка

**Files:** нет изменений — только проверка.

- [ ] **Шаг 1: Полный прогон**

`mcp__godot__run_project` `C:/Room45`, подождать ~4 c, `mcp__godot__get_debug_output`.
Убедиться: нет `ERROR` / `SCRIPT ERROR` (игнорируем известные варнинги navmesh/cat/desktop_os).

- [ ] **Шаг 2: Полный игровой чек-лист** (вручную, `C:\tools\godot --path C:/Room45`)

```
[ ] Навёл на зажигалку → "[E]  взять"
[ ] E → зажигалка с полки → в руку (анимация появления) + иконка в слоте 1, слот подсвечен
[ ] Колесо вверх/вниз циклит по 4 слотам; рука показывает предмет только на занятом активном слоте
[ ] Клавиши 1-4 прыгают на нужный слот
[ ] Ходьба с предметом → лёгкое покачивание в руке (как раньше)
[ ] G → зажигалка выпадает перед игроком, падает с физикой, слот пустеет
[ ] Поднял снова с пола (E) → опять в руке и в слоте
[ ] Двери ЛКМ/ПКМ — без регрессий
```

- [ ] **Шаг 3 (только при проблемах): отладка**

- **Иконка не появляется в слоте:** проверить, что `inventory_icon` на BasicLighter указывает на существующий `res://icons/lighter.png` и что `hotbar.gd` нашёл инвентарь (`get_first_node_in_group("inventory")` не `null`). Временный принт в `hotbar.gd::_ready`: `print("[hotbar] inv=", _inventory)`.
- **Предмет не появляется в руке:** проверить, что `_anchor` в Inventory не `null` (путь `../Camera3D/HeldItemAnchor` от узла Player). Временный принт в `inventory.gd::_ready`: `print("[inv] anchor=", _anchor, " cam=", _camera)`.
- **E не подбирает:** луч не доходит до зажигалки. Убедиться, что `interaction_passthrough_paths` на Player всё ещё содержит `../Furniture/ShelfBody`.

- [ ] **Шаг 4: Финальный коммит статуса (если были хотфиксы)**

```bash
git add -A
git commit -m "fix(inventory): tuning after gameplay test"
```
