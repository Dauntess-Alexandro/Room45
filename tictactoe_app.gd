class_name TicTacToeApp
extends Control
## Крестики-нолики против компьютера для Shindows XP.
## Игрок — ✕ (ходит первым), компьютер — ◯. Два уровня сложности:
## "Легко" (в основном случайные ходы — можно обыграть) и
## "Сложно" (непобедимый minimax — максимум ничья).
## Всё рисуется кодом, без ассетов; живёт внутри WindowFrame.

const EMPTY := 0
const PLAYER := 1    # ✕ — крестик
const COMPUTER := 2  # ◯ — нолик

# Восемь линий, по которым проверяется победа (3 ряда, 3 столбца, 2 диагонали).
const LINES := [
	[0, 1, 2], [3, 4, 5], [6, 7, 8],
	[0, 3, 6], [1, 4, 7], [2, 5, 8],
	[0, 4, 8], [2, 4, 6],
]

const PLAYER_COLOR := Color(0.10, 0.28, 0.70)    # синий крестик
const COMPUTER_COLOR := Color(0.78, 0.12, 0.10)  # красный нолик

var _board: Array[int] = [EMPTY, EMPTY, EMPTY, EMPTY, EMPTY, EMPTY, EMPTY, EMPTY, EMPTY]
var _cells: Array[Button] = []
var _status_label: Label
var _score_label: Label
var _difficulty := 0   # 0 = Легко, 1 = Сложно
var _game_over := false
var _busy := false     # блокирует клики, пока компьютер "думает"
var _wins := 0
var _losses := 0
var _draws := 0
var _ai_timer: Timer


func _ready() -> void:
	randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_ai_timer = Timer.new()
	_ai_timer.one_shot = true
	_ai_timer.wait_time = 0.3
	_ai_timer.timeout.connect(_do_computer_move)
	add_child(_ai_timer)
	_build_ui()
	_new_game()


# --- UI ----------------------------------------------------------------------
func _build_ui() -> void:
	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.93, 0.93, 0.90)
	bg_style.border_color = Color(0.58, 0.58, 0.54)
	bg_style.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	bg.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.06))
	box.add_child(_status_label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)

	for i in range(9):
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(80, 80)
		cell.focus_mode = Control.FOCUS_NONE
		cell.add_theme_font_size_override("font_size", 48)
		cell.pressed.connect(_on_cell_pressed.bind(i))
		grid.add_child(cell)
		_cells.append(cell)

	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_color_override("font_color", Color(0.10, 0.10, 0.10))
	box.add_child(_score_label)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	box.add_child(controls)

	var diff_label := Label.new()
	diff_label.text = "Сложность:"
	diff_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.06))
	controls.add_child(diff_label)

	var diff := OptionButton.new()
	diff.focus_mode = Control.FOCUS_NONE
	diff.add_item("Легко", 0)
	diff.add_item("Сложно", 1)
	diff.selected = 0
	diff.item_selected.connect(_on_difficulty_selected)
	controls.add_child(diff)

	var new_btn := Button.new()
	new_btn.text = "Новая игра"
	new_btn.focus_mode = Control.FOCUS_NONE
	new_btn.pressed.connect(_new_game)
	controls.add_child(new_btn)


# --- Game flow ---------------------------------------------------------------
func _new_game() -> void:
	_ai_timer.stop()
	_busy = false
	_game_over = false
	for i in range(9):
		_board[i] = EMPTY
		_cells[i].text = ""
		_cells[i].disabled = false
	_status_label.text = "Ваш ход"
	_update_score()


func _on_difficulty_selected(index: int) -> void:
	_difficulty = index
	_new_game()


func _on_cell_pressed(index: int) -> void:
	if _game_over or _busy:
		return
	if _board[index] != EMPTY:
		return
	_set_cell(index, PLAYER)
	if _resolve_end():
		return
	# Ход компьютера с небольшой задержкой, чтобы его было видно.
	_busy = true
	_status_label.text = "Ход компьютера..."
	_ai_timer.start()


func _do_computer_move() -> void:
	var move := _choose_computer_move()
	if move >= 0:
		_set_cell(move, COMPUTER)
	_busy = false
	if _resolve_end():
		return
	_status_label.text = "Ваш ход"


func _set_cell(index: int, who: int) -> void:
	_board[index] = who
	var cell := _cells[index]
	var color := PLAYER_COLOR if who == PLAYER else COMPUTER_COLOR
	cell.text = "X" if who == PLAYER else "O"
	cell.add_theme_color_override("font_color", color)
	# Сохраняем цвет знака, даже когда кнопка заблокирована.
	cell.add_theme_color_override("font_disabled_color", color)
	cell.disabled = true


func _resolve_end() -> bool:
	var w := _winner_of(_board)
	if w == PLAYER:
		_wins += 1
		_end_game("Победа!")
		return true
	if w == COMPUTER:
		_losses += 1
		_end_game("Компьютер выиграл")
		return true
	if _is_full(_board):
		_draws += 1
		_end_game("Ничья")
		return true
	return false


func _end_game(message: String) -> void:
	_game_over = true
	_status_label.text = message
	_update_score()
	for cell in _cells:
		cell.disabled = true


func _update_score() -> void:
	_score_label.text = "Вы: %d   Ничьи: %d   Компьютер: %d" % [_wins, _draws, _losses]


# --- Board helpers -----------------------------------------------------------
func _winner_of(board: Array) -> int:
	for line in LINES:
		var a: int = board[line[0]]
		if a != EMPTY and a == board[line[1]] and a == board[line[2]]:
			return a
	return EMPTY


func _is_full(board: Array) -> bool:
	return not board.has(EMPTY)


# --- Computer "AI" -----------------------------------------------------------
func _choose_computer_move() -> int:
	if _difficulty == 1:
		return _minimax_move()
	return _easy_move()


## Лёгкий уровень: часто играет наугад, иногда забирает победу/закрывает угрозу.
func _easy_move() -> int:
	if randf() < 0.6:
		var win := _find_winning_move(COMPUTER)
		if win >= 0:
			return win
		var block := _find_winning_move(PLAYER)
		if block >= 0:
			return block
	return _random_move()


func _find_winning_move(who: int) -> int:
	for i in range(9):
		if _board[i] == EMPTY:
			_board[i] = who
			var won := _winner_of(_board) == who
			_board[i] = EMPTY
			if won:
				return i
	return -1


func _random_move() -> int:
	var empty: Array[int] = []
	for i in range(9):
		if _board[i] == EMPTY:
			empty.append(i)
	if empty.is_empty():
		return -1
	return empty[randi() % empty.size()]


## Сложный уровень: minimax с глубиной — непобедим (максимум ничья).
func _minimax_move() -> int:
	var best_score := -1000
	var best_move := -1
	for i in range(9):
		if _board[i] == EMPTY:
			_board[i] = COMPUTER
			var score := _minimax(_board, 0, false)
			_board[i] = EMPTY
			if score > best_score:
				best_score = score
				best_move = i
	return best_move


func _minimax(board: Array, depth: int, is_maximizing: bool) -> int:
	var w := _winner_of(board)
	if w == COMPUTER:
		return 10 - depth
	if w == PLAYER:
		return depth - 10
	if _is_full(board):
		return 0
	if is_maximizing:
		var best := -1000
		for i in range(9):
			if board[i] == EMPTY:
				board[i] = COMPUTER
				best = maxi(best, _minimax(board, depth + 1, false))
				board[i] = EMPTY
		return best
	var worst := 1000
	for i in range(9):
		if board[i] == EMPTY:
			board[i] = PLAYER
			worst = mini(worst, _minimax(board, depth + 1, true))
			board[i] = EMPTY
	return worst
