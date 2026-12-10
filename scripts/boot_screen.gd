extends CanvasLayer


var _font: Font
var _stage: Label
var _t0: int
var _log: FileAccess
var _last: = 0
var _phases: Label = null
var _phase_txt: = ""

func phase(label: String, ms: int) -> void :
	_phase_txt += "%s %.1fs   " % [label, float(ms) / 1000.0]
	if _phases != null:
		_phases.text = _phase_txt

func _read_last_ms() -> int:
	if not FileAccess.file_exists("user://boot.log"):
		return 0
	var f: = FileAccess.open("user://boot.log", FileAccess.READ)
	if f == null:
		return 0
	var txt: = f.get_as_text()
	f.close()
	var lines: = txt.strip_edges().split("\n")
	if lines.is_empty():
		return 0
	var parts: = String(lines[lines.size() - 1]).split(" ")
	return int(parts[0]) if parts.size() > 0 else 0

func _ready() -> void :
	layer = 20
	_t0 = 0
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var bg: = ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var title: = Label.new()
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.text = "City Drive"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-300, 180)
	title.custom_minimum_size = Vector2(600, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(title)
	_stage = Label.new()
	_stage.add_theme_font_override("font", _font)
	_stage.add_theme_font_size_override("font_size", 26)
	_stage.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	_stage.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage.position = Vector2(-400, 270)
	_stage.custom_minimum_size = Vector2(800, 40)
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_stage)
	_last = _read_last_ms()
	var prev: = Label.new()
	prev.add_theme_font_override("font", _font)
	prev.add_theme_font_size_override("font_size", 18)
	prev.add_theme_color_override("font_color", Color(0.6, 0.64, 0.72))
	prev.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prev.position = Vector2(-400, 330)
	prev.custom_minimum_size = Vector2(800, 30)
	prev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prev.text = "" if _last <= 0 else "Last start: %d.%d s" % [_last / 1000, (_last % 1000) / 100]
	bg.add_child(prev)
	_phases = Label.new()
	_phases.add_theme_font_override("font", _font)
	_phases.add_theme_font_size_override("font_size", 17)
	_phases.add_theme_color_override("font_color", Color(0.60, 0.64, 0.72))
	_phases.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_phases.position = Vector2(20, -34)
	_phases.custom_minimum_size = Vector2(760, 20)
	_phases.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bg.add_child(_phases)
	_log = FileAccess.open("user://boot.log", FileAccess.WRITE)
	if _log != null:
		_log.store_line("renderer=%s adapter=%s" % [ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"), RenderingServer.get_video_adapter_name()])
		_log.flush()

func step(name: String) -> void :
	var ms: = Time.get_ticks_msec() - _t0
	if _stage != null:
		_stage.text = "%s  %d.%d s" % [name, ms / 1000, (ms % 1000) / 100]
	if _log != null:
		_log.store_line("%d %s" % [ms, name])
		_log.flush()
	print("BOOTSTEP %d %s" % [ms, name])

func done() -> void :
	step("ready")
	if _log != null:
		_log.close()
		_log = null
	queue_free()
