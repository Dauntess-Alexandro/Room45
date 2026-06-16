# Зажигалка с физикой — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Дать зажигалке настоящую физику и перенос мышью: зажать ЛКМ = нести перед собой, отпустить = падает/кувыркается.

**Architecture:** Новый скрипт `pickup_prop.gd` (extends RigidBody3D) реализует spring-velocity carry. `BasicLighter` в `main.tscn` меняется с `StaticBody3D`+`interactable.gd` на `RigidBody3D`+`pickup_prop.gd`. В `player.gd` добавляется параллельный слот `_grabbed_prop` — не трогает дверную логику.

**Tech Stack:** Godot 4.6 GDScript, RigidBody3D physics, MCP godot server для запуска.

---

## Файлы

| Действие | Путь |
|----------|------|
| Создать | `c:/Room45/pickup_prop.gd` |
| Изменить | `c:/Room45/main.tscn` — добавить `[ext_resource]` в заголовок + заменить блок `BasicLighter` |
| Изменить | `c:/Room45/player.gd` — добавить `_grabbed_prop` + prop-grab ветку |

---

## Task 1: Создать pickup_prop.gd

**Файлы:**
- Создать: `c:/Room45/pickup_prop.gd`

- [ ] **Шаг 1: Создать файл**

Создать `c:/Room45/pickup_prop.gd` со следующим содержимым:

```gdscript
extends RigidBody3D

const CARRY_DIST := 1.2
const SPRING := 15.0
const MAX_DIST := 2.5

var _carrying := false
var _player: Node3D = null
var _has_been_grabbed := false


func is_grabbable() -> bool:
	return true


func is_physics_prop() -> bool:
	return true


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
	_player = null


func _physics_process(_delta: float) -> void:
	if not _carrying or _player == null or not is_instance_valid(_player):
		return
	var camera: Camera3D = _player.get_node_or_null("Camera3D")
	if camera == null:
		grab_end()
		return
	if global_position.distance_to(_player.global_position) > MAX_DIST:
		grab_end()
		return
	var target := camera.global_position + (-camera.global_basis.z) * CARRY_DIST
	linear_velocity = (target - global_position) * SPRING
	angular_velocity *= 0.8
```

Три комментария к константам (чтобы было понятно что крутить):
- `CARRY_DIST` — расстояние перед камерой (1.2 м ≈ длина вытянутой руки)
- `SPRING` — жёсткость «пружины»; выше = дёргается резче; ниже = плывёт лениво
- `MAX_DIST` — при удалении дальше этого расстояния предмет автоматически бросается

`freeze = false` в `grab_begin` активирует физику в момент первого подбора (на старте предмет заморожен, не падает с полки).

`add_collision_exception_with(player)` — отключает столкновение предмета с капсулой игрока, чтобы не отталкивал его при переносе.

- [ ] **Шаг 2: Проверить parse-ошибки**

Запустить проект: `mcp__godot__run_project` путь `C:/Room45`.  
Подождать 3–4 секунды, вызвать `mcp__godot__get_debug_output`.  
**Ожидаемое:** нет строк `SCRIPT ERROR` или `ERROR`. Проект запускается нормально (зажигалка пока ещё Interactable).

- [ ] **Шаг 3: Закоммитить**

```bash
git add c:/Room45/pickup_prop.gd
git commit -m "feat(prop): add pickup_prop.gd — RigidBody3D spring-velocity mouse carry"
```

---

## Task 2: Обновить main.tscn — переключить BasicLighter

**Файлы:**
- Изменить: `c:/Room45/main.tscn`

### Шаг 2а: добавить ext_resource в заголовок

- [ ] **Шаг 1: Добавить строку ext_resource**

В `c:/Room45/main.tscn` найти строку (она на строке 69):
```
[ext_resource type="Script" path="res://navmesh_baker.gd" id="61_navbaker"]
```

**Сразу после неё** (перед пустой строкой и `[sub_resource ...]`) вставить:
```
[ext_resource type="Script" path="res://pickup_prop.gd" id="62_pickup_prop"]
```

### Шаг 2б: заменить блок BasicLighter

- [ ] **Шаг 2: Заменить заголовок и свойства BasicLighter**

В `main.tscn` найти блок (строки 1479–1488):
```
[node name="BasicLighter" type="StaticBody3D" parent="Furniture"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.918, 0.799, 0.405)
script = ExtResource("2_inter")
kind = 2
prompt_text = "TAKE LIGHTER"
max_interact_distance = 1.6
pickup_visual_path = NodePath("Model")
pickup_hold_position = Vector3(0.2, -0.23, -0.48)
pickup_hold_rotation_degrees = Vector3(68, 8, -14)
pickup_hold_scale = Vector3(0.04, 0.04, 0.04)
```

Заменить **ровно этот блок** на:
```
[node name="BasicLighter" type="RigidBody3D" parent="Furniture"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.918, 0.799, 0.405)
script = ExtResource("62_pickup_prop")
freeze = true
mass = 0.1
linear_damp = 0.5
angular_damp = 2.0
```

Дочерние узлы (строки 1490–1494) **не трогать** — они остаются как есть:
```
[node name="Model" parent="Furniture/BasicLighter" instance=ExtResource("34_lighter")]
transform = Transform3D(0, 0, 0.04, 0, 0.04, 0, -0.04, 0, 0, 0, 0, 0)

[node name="Collision" type="CollisionShape3D" parent="Furniture/BasicLighter"]
shape = SubResource("LighterPickupShape")
```

- [ ] **Шаг 3: Запустить и проверить**

`mcp__godot__run_project` → `mcp__godot__get_debug_output`.  
**Ожидаемое:** нет `SCRIPT ERROR`, нет `Resource not found`.  

Если появилась ошибка `res://pickup_prop.gd not found` — убедиться что файл существует в `c:/Room45/pickup_prop.gd` (не в подпапке).

- [ ] **Шаг 4: Закоммитить**

```bash
git add c:/Room45/main.tscn
git commit -m "feat(scene): convert BasicLighter to RigidBody3D with pickup_prop script"
```

---

## Task 3: Обновить player.gd — добавить prop-grab ветку

**Файлы:**
- Изменить: `c:/Room45/player.gd`

### Изменение 1: переменная состояния

- [ ] **Шаг 1: Добавить `_grabbed_prop`**

В `player.gd` найти блок `# --- Internal state ---`. После строки:
```gdscript
var _held_item: Node3D = null
```
Добавить:
```gdscript
var _grabbed_prop: Node = null
```

### Изменение 2: проверка состояния в начале _update_interaction

- [ ] **Шаг 2: Добавить prop state check**

В функции `_update_interaction()` найти строку:
```gdscript
	if _grabbed_door != null:
```

**Прямо перед ней** вставить следующий блок (отступы — табуляция, как везде в файле):
```gdscript
	if _grabbed_prop != null:
		var still_valid := is_instance_valid(_grabbed_prop)
		var holding := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if not holding or not still_valid:
			if still_valid:
				_grabbed_prop.grab_end()
			_grabbed_prop = null
			_current_target = null
			_set_prompt_visible(false)
		else:
			_current_target = _grabbed_prop
			_refresh_prompt_text()
			_set_prompt_visible(true)
		return

```

Объяснение блока:
- Пока ЛКМ зажата и предмет жив → обновляем промпт (покажет "[ЛКМ]  нести") и возвращаемся раньше — никакой другой интеракции пока несём.
- Если ЛКМ отпущена или предмет исчез → вызываем `grab_end()`, очищаем состояние, прячем промпт.

### Изменение 3: prop-grab ветка в input handling

- [ ] **Шаг 3: Разделить дверную и prop-grab ветки**

В `_update_interaction()` найти блок (он начинается примерно на строке 196):
```gdscript
	if _current_target.has_method("is_grabbable") and _current_target.is_grabbable():
		# Only enter grab mode if the door can actually move that way (so RMB on a
		# shut door / LMB on a fully open one simply does nothing).
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if _current_target.grab_begin(self, true):
				_grab_button = MOUSE_BUTTON_LEFT
				_grabbed_door = _current_target
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			if _current_target.grab_begin(self, false):
				_grab_button = MOUSE_BUTTON_RIGHT
				_grabbed_door = _current_target
```

Заменить **весь этот блок** на:
```gdscript
	if _current_target.has_method("is_grabbable") and _current_target.is_grabbable():
		if _current_target.has_method("is_physics_prop") and _current_target.is_physics_prop():
			# Physics prop: hold LMB = carry, release = drop.
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _grabbed_prop == null:
				_current_target.grab_begin(self)
				_grabbed_prop = _current_target
		else:
			# Physics door: hold LMB to open, RMB to close.
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				if _current_target.grab_begin(self, true):
					_grab_button = MOUSE_BUTTON_LEFT
					_grabbed_door = _current_target
			elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				if _current_target.grab_begin(self, false):
					_grab_button = MOUSE_BUTTON_RIGHT
					_grabbed_door = _current_target
```

Отличие от старого кода: добавлена внутренняя проверка `is_physics_prop()`. Если метод есть → prop-grab; если нет → дверная логика (без изменений).

- [ ] **Шаг 4: Проверить parse-ошибки**

`mcp__godot__run_project` → `mcp__godot__get_debug_output`.  
**Ожидаемое:** нет `SCRIPT ERROR`.

- [ ] **Шаг 5: Закоммитить**

```bash
git add c:/Room45/player.gd
git commit -m "feat(player): add physics prop grab — hold LMB to carry, release to drop"
```

---

## Task 4: Конечное тестирование

**Файлы:** нет изменений — только проверка.

- [ ] **Шаг 1: Запустить проект**

`mcp__godot__run_project` путь `C:/Room45`. Подождать 4 секунды.

- [ ] **Шаг 2: Проверить debug output**

`mcp__godot__get_debug_output`. Убедиться: нет `ERROR`, нет `SCRIPT ERROR`.  
Игнорируемые варнинги: `W: ...navmesh...` или `W: ...Cat...` — они были до нас.

- [ ] **Шаг 3: Чек-лист gameplay (ручная проверка)**

Запустить игру вручную: `C:\tools\godot --path C:/Room45` и проверить:

```
[ ] Навести на зажигалку → видна подсказка "[ЛКМ]  взять"
[ ] Зажать ЛКМ → зажигалка плывёт к точке перед игроком (~1.2 м)
[ ] Двигать мышью → зажигалка следует за взглядом
[ ] Задеть зажигалкой стену → она упирается, не проходит сквозь
[ ] Отпустить ЛКМ → зажигалка падает, кувыркается, лежит где упала
[ ] Навести на лежащую зажигалку → промпт снова показывается
[ ] Зажать ЛКМ снова → предмет поднимается повторно
[ ] Открыть дверь ЛКМ → дверь работает как раньше (нет конфликта)
```

- [ ] **Шаг 4 (только при проблемах): Отладка**

**Зажигалка не реагирует на ЛКМ** — добавить временный принт в начало prop-grab ветки в `player.gd`:
```gdscript
if _current_target.has_method("is_physics_prop") and _current_target.is_physics_prop():
    print("[prop] LMB=", Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), " target=", _current_target.name)
```
Запустить через MCP, прочитать output. Если принт не появляется — ray не доходит до зажигалки (ShelfBody блокирует). Убедиться что `interaction_passthrough_paths` в main.tscn всё ещё содержит `NodePath("../Furniture/ShelfBody")`.

**Зажигалка вылетает при первом подборе** — `freeze` не сохранился в main.tscn. Прочитать строки 1479–1488 в main.tscn, убедиться что `freeze = true` присутствует.

**Зажигалка проходит сквозь стены** — SPRING слишком высокий. Снизить константу в `pickup_prop.gd` с `15.0` до `8.0`.

- [ ] **Шаг 5: Закоммитить итоговый статус (если были hotfix)**

```bash
git add -p
git commit -m "fix(prop): lighter physics tuning after gameplay test"
```
