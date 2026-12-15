extends CanvasLayer


signal finished

var _font: Font
var _panel: Control
var _who: Label
var _text: Label
var _hint: Label
var _lines: Array = []
var _i: = 0
var active: = false
var _guard: = 0.0

func _ready() -> void :
	layer = 8
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_panel = Panel.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.86)
	sb.set_corner_radius_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_gui)
	add_child(_panel)
	_who = _mk(22, Color(1.0, 0.85, 0.3), Vector2(24, 12))
	_text = _mk(26, Color(1, 1, 1), Vector2(24, 52))
	_text.custom_minimum_size = Vector2(1060, 80)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = _mk(16, Color(1, 1, 1, 0.5), Vector2(24, 120))
	_panel.visible = false
	Locale.changed.connect(_dir)
	_dir()
	get_viewport().size_changed.connect(_place)
	_place()

## The panel is a subtitle: it sits in the free strip between the stick and the
## buttons, measured from where the pad actually draws them, so it hugs the
## bottom of the screen without covering either hand - the same in landscape and
## in portrait, on any screen size.
func _place() -> void :
	var s: Vector2 = get_viewport().get_visible_rect().size
	var r: = Rect2(60.0, s.y - 194.0, maxf(300.0, s.x - 120.0), 170.0)
	var pad: = get_node_or_null("/root/Pad")
	if pad != null and pad.has_method("subtitle_rect"):
		r = pad.subtitle_rect()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = r.position
	_panel.size = r.size
	# a minimum size left over from the first layout would win over the anchors and
	# push the line out over the buttons, so it goes to nothing here
	_who.custom_minimum_size = Vector2.ZERO
	_text.custom_minimum_size = Vector2.ZERO
	_hint.custom_minimum_size = Vector2.ZERO
	# the labels are anchored to the panel's own width, not given a size, so a long
	# line wraps inside the panel instead of running out over the buttons
	_who.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_who.offset_left = 20.0
	_who.offset_right = - 20.0
	_who.offset_top = 12.0
	_who.offset_bottom = 42.0
	_text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_text.offset_left = 20.0
	_text.offset_right = - 20.0
	_text.offset_top = 46.0
	_text.offset_bottom = r.size.y - 46.0
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_left = 20.0
	_hint.offset_right = - 20.0
	_hint.offset_top = - 30.0
	_hint.offset_bottom = - 6.0

func _mk(size: int, col: Color, pos: Vector2) -> Label:
	var l: = Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = Vector2(1060, 40)
	_panel.add_child(l)
	return l

func _dir() -> void :
	var d: = Control.TEXT_DIRECTION_RTL if Locale.rtl() else Control.TEXT_DIRECTION_LTR
	for l in [_who, _text, _hint]:
		(l as Label).text_direction = d
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Locale.rtl() else HORIZONTAL_ALIGNMENT_LEFT
	_hint.text = Locale.t("dialog_next")

func show_lines(who: String, lines: Array) -> void :
	if lines.is_empty():
		finished.emit()
		return
	_lines = lines
	_i = 0
	_who.text = who
	_text.text = String(_lines[0])
	_hint.text = Locale.t("dialog_next")
	_panel.visible = true
	active = true
	_guard = 0.25

func _advance() -> void :
	if not active or _guard > 0.0:
		return
	_i += 1
	if _i >= _lines.size():
		active = false
		_panel.visible = false
		finished.emit()
	else:
		_text.text = String(_lines[_i])

func _on_gui(e: InputEvent) -> void :
	if e is InputEventMouseButton and e.pressed:
		_advance()
	elif e is InputEventScreenTouch and e.pressed:
		_advance()

func _process(delta: float) -> void :
	if _guard > 0.0:
		_guard -= delta
	if active:
		if Input.is_action_just_pressed("interact"):
			_advance()
		else:
			var pad: = get_node_or_null("/root/Pad")
			if pad != null and pad.consume_interact():
				_advance()
