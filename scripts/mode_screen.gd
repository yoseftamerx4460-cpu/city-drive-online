extends CanvasLayer

## The screen between the loading bar and the city: how he is playing this time.
##
## Offline is the game as it is today. Online goes on to the account step, which
## is not in this build yet, so the button says so instead of pretending.

signal chosen(mode: String)

var _font: Font
var _root: Control
var _note: Label
var _picked: String = ""

func _ready() -> void :
	layer = 19
	# hidden until something asks for it: a screen that starts visible sits on top
	# of every probe run and every frame taken from them
	visible = false
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg: = ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var title: = Label.new()
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.text = "City Drive"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-400, 90)
	title.custom_minimum_size = Vector2(800, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)
	var sub: = Label.new()
	sub.add_theme_font_override("font", _font)
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", Color(0.85, 0.86, 0.9))
	sub.text = "هتلعب إزاي؟"
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.position = Vector2(-400, 175)
	sub.custom_minimum_size = Vector2(800, 50)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(sub)
	_button("أونلاين", "Online", -110, Color(0.16, 0.55, 0.42), "online")
	_button("أوفلاين", "Offline", 60, Color(0.30, 0.33, 0.42), "offline")
	_note = Label.new()
	_note.add_theme_font_override("font", _font)
	_note.add_theme_font_size_override("font_size", 26)
	_note.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
	_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note.position = Vector2(-400, 600)
	_note.custom_minimum_size = Vector2(800, 90)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.text = ""
	_root.add_child(_note)

func _button(ar: String, en: String, y: float, col: Color, mode: String) -> void :
	var b: = Button.new()
	b.text = ar + "\n" + en
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	var sb: = StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_width_top = 3
	sb.border_width_bottom = 3
	sb.border_color = Color(0.95, 0.95, 1.0, 0.5)
	b.add_theme_stylebox_override("normal", sb)
	# centred on the screen, so y is an offset from the middle and not from the top
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.position = Vector2(-220, y)
	b.custom_minimum_size = Vector2(440, 130)
	b.pressed.connect(_on_pressed.bind(mode))
	_root.add_child(b)

func _on_pressed(mode: String) -> void :
	if mode == "online":
		# the account step is not in this build: say it here rather than walk him
		# into a screen that does not exist
		_note.text = "أونلاين لسه مش في النسخة دي. اختار أوفلاين وكل حاجة شغالة."
		return
	_picked = mode
	chosen.emit(mode)

## Waits for the pick. Returns "online" or "offline".
func pick() -> String:
	if _picked == "":
		await chosen
	visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return _picked

func show_now() -> void:
	visible = true
