extends CanvasLayer


signal finished

const Data = preload("res://scripts/story_data.gd")

var _font: Font
var _bg: ColorRect
var _label: Label
var _skip: Button
var _title: Label
var playing: = false
var _skipped: = false

func _ready() -> void :
	layer = 12
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_title = Label.new()
	_title.add_theme_font_override("font", _font)
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.position = Vector2(-400, 150)
	_title.custom_minimum_size = Vector2(800, 60)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bg.add_child(_title)
	_label = Label.new()
	_label.add_theme_font_override("font", _font)
	_label.add_theme_font_size_override("font_size", 32)
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.position = Vector2(-480, -40)
	_label.custom_minimum_size = Vector2(960, 100)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.modulate.a = 0.0
	_bg.add_child(_label)
	_skip = Button.new()
	_skip.add_theme_font_override("font", _font)
	_skip.add_theme_font_size_override("font_size", 22)
	_skip.custom_minimum_size = Vector2(120, 52)
	_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip.position = Vector2(-150, 24)
	_skip.pressed.connect( func(): _skipped = true)
	_bg.add_child(_skip)
	visible = false

func play() -> void :
	visible = true
	playing = true
	_skipped = false
	var d: = Control.TEXT_DIRECTION_RTL if Locale.rtl() else Control.TEXT_DIRECTION_LTR
	_label.text_direction = d
	_skip.text = Locale.t("skip")
	_title.text = String(Data.TITLE.get(Locale.lang, ""))
	_bg.color.a = 1.0
	_label.modulate.a = 0.0
	await _wait_or_skip(1.2)
	for l in Data.INTRO:
		if _skipped:
			break
		_label.text = String(l.get(Locale.lang, ""))
		var tw: = create_tween()
		tw.tween_property(_label, "modulate:a", 1.0, 0.7)
		await _wait_or_skip(0.7)
		if tw.is_running():
			tw.kill()
		if _skipped:
			break
		await _wait_or_skip(2.6)
		if _skipped:
			break
		var tw2: = create_tween()
		tw2.tween_property(_label, "modulate:a", 0.0, 0.5)
		await _wait_or_skip(0.5)
		if tw2.is_running():
			tw2.kill()
	if not _skipped:
		var tw3: = create_tween()
		tw3.tween_property(_bg, "color:a", 0.0, 0.9)
		_title.visible = false
		_label.visible = false
		_skip.visible = false
		await tw3.finished
	visible = false
	_title.visible = true
	_label.visible = true
	_skip.visible = true
	playing = false
	finished.emit()

func _wait_or_skip(seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds and not _skipped:
		await get_tree().process_frame
		_skipped = _skipped or Input.is_action_just_pressed("interact")
		elapsed += get_process_delta_time()
