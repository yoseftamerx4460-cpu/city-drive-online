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

var _bar_bg: ColorRect = null
var _bar_fill: ColorRect = null
var _pct: Label = null
var _done: int = 0
const STEPS: = 8
const STEP_KEYS: = {
	"world": "boot_world", 
	"city": "boot_city", 
	"places": "boot_places", 
	"properties": "boot_properties", 
	"cars and people": "boot_cars", 
	"map": "boot_map", 
	"rooms": "boot_rooms", 
	"ready": "boot_ready", 
}

func _ready() -> void :
	layer = 20
	_t0 = Time.get_ticks_msec()
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var bg: = ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var title: = Label.new()
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.text = "City Drive"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -300
	title.offset_right = 300
	title.offset_top = 240
	title.offset_bottom = 320
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(title)
	_stage = Label.new()
	_stage.add_theme_font_override("font", _font)
	_stage.add_theme_font_size_override("font_size", 24)
	_stage.add_theme_color_override("font_color", Color(0.86, 0.89, 0.95))
	_stage.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage.offset_left = -400
	_stage.offset_right = 400
	_stage.offset_top = 340
	_stage.offset_bottom = 380
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_stage)
	# a real bar under the words: it only moves when a build step actually finished,
	# so it never sits at 90 percent pretending to be nearly done
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(1, 1, 1, 0.13)
	_bar_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar_bg.offset_left = -220
	_bar_bg.offset_right = 220
	_bar_bg.offset_top = 408
	_bar_bg.offset_bottom = 414
	bg.add_child(_bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(1.0, 0.85, 0.3, 0.95)
	_bar_fill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar_fill.offset_left = -220
	_bar_fill.offset_right = -220
	_bar_fill.offset_top = 408
	_bar_fill.offset_bottom = 414
	bg.add_child(_bar_fill)
	_pct = Label.new()
	_pct.add_theme_font_override("font", _font)
	_pct.add_theme_font_size_override("font_size", 17)
	_pct.add_theme_color_override("font_color", Color(0.55, 0.59, 0.68))
	_pct.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pct.offset_left = -400
	_pct.offset_right = 400
	_pct.offset_top = 428
	_pct.offset_bottom = 456
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bg.add_child(_pct)
	_log = FileAccess.open("user://boot.log", FileAccess.WRITE)
	if _log != null:
		_log.store_line("renderer=%s adapter=%s" % [ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"), RenderingServer.get_video_adapter_name()])
		_log.flush()
	_refresh_bar()

func _refresh_bar() -> void :
	if _bar_fill == null:
		return
	var f: = clampf(float(_done) / float(STEPS), 0.0, 1.0)
	_bar_fill.offset_right = -220.0 + 440.0 * f
	if _pct != null:
		_pct.text = "%d%%" % int(round(f * 100.0))

func step(name: String) -> void :
	var ms: = Time.get_ticks_msec() - _t0
	if name != "ready":
		_done += 1
	if _stage != null:
		var key: String = STEP_KEYS.get(name, "")
		_stage.text = Locale.t(key) if key != "" else name
	_refresh_bar()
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
