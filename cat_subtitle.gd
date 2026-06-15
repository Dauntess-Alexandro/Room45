extends CanvasLayer
## Bottom-screen subtitle for the cat's conversation. Autoloaded so any script
## can call CatSubtitle.show_line(text). Auto-hides after a few seconds.

var _label: Label
var _timer: Timer

func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.anchor_left = 0.0
	_label.anchor_right = 1.0
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = -130
	_label.offset_bottom = -40
	_label.offset_left = 60
	_label.offset_right = -60
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 26)
	_label.visible = false
	add_child(_label)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_hide)

func show_line(text: String, seconds := 5.0) -> void:
	_label.text = text
	_label.visible = true
	_timer.start(seconds)

func _hide() -> void:
	_label.visible = false
