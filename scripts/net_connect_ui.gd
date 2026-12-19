extends CanvasLayer
## The connect screen. A drawn bar that only moves on real steps (dial,
## transport, welcome, world), and while it is only waiting the fill holds, a
## light runs along it and the seconds count up. No percentage anywhere.

var font: Font
var stage: String = "dial"
var value: float = 0.0
var wait_t: float = 0.0
var shown_t: float = 0.0
var closing: float = -1.0
var _bar: Control
var _glow: Control
var _stage_lbl: Label
var _time_lbl: Label
var _clock_lbl: Label

const BAR_W: float = 640.0
const BAR_H: float = 28.0
const BAR_Y: float = 360.0
const GOLD: Color = Color(1.0, 0.78, 0.28)
const GOLD_DEEP: Color = Color(0.93, 0.48, 0.10)
const STOPS: Array = [0.0, 0.35, 0.7, 1.0]

func _ready() -> void :
	layer = 18
	font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var bg: = ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.055, 0.93)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_glow = Control.new()
	_glow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_glow.position = Vector2(-320, 198)
	_glow.custom_minimum_size = Vector2(640, 220)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.draw.connect(_draw_glow)
	add_child(_glow)

	var title: = Label.new()
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", GOLD)
	title.text = "City Drive"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-320, 240)
	title.custom_minimum_size = Vector2(640, 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var tag: = Label.new()
	tag.add_theme_font_override("font", font)
	tag.add_theme_font_size_override("font_size", 23)
	tag.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28, 0.72))
	tag.text = "أون لاين"
	tag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tag.position = Vector2(-320, 308)
	tag.custom_minimum_size = Vector2(640, 30)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tag)

	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.position = Vector2(-BAR_W * 0.5, BAR_Y)
	_bar.custom_minimum_size = Vector2(BAR_W, BAR_H + 40.0)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)

	_stage_lbl = Label.new()
	_stage_lbl.add_theme_font_override("font", font)
	_stage_lbl.add_theme_font_size_override("font_size", 27)
	_stage_lbl.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	_stage_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stage_lbl.position = Vector2(-420, 422)
	_stage_lbl.custom_minimum_size = Vector2(840, 36)
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_stage_lbl)

	_time_lbl = Label.new()
	_time_lbl.add_theme_font_override("font", font)
	_time_lbl.add_theme_font_size_override("font_size", 22)
	_time_lbl.add_theme_color_override("font_color", Color(0.78, 0.81, 0.88))
	_time_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_time_lbl.position = Vector2(-420, 462)
	_time_lbl.custom_minimum_size = Vector2(840, 30)
	_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_time_lbl)

	_clock_lbl = Label.new()
	_clock_lbl.add_theme_font_override("font", font)
	_clock_lbl.add_theme_font_size_override("font_size", 19)
	_clock_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28, 0.9))
	_clock_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock_lbl.position = Vector2(-420, 498)
	_clock_lbl.custom_minimum_size = Vector2(840, 26)
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_clock_lbl)
	_set_stage(stage, value)

func set_stage(s: String, v: float) -> void :
	_set_stage(s, v)

func _set_stage(s: String, v: float) -> void :
	stage = s
	value = clampf(v, 0.0, 1.0)
	if _stage_lbl == null:
		return
	match s:
		"dial":
			_stage_lbl.text = "بنتصل بالسيرفر"
		"transport":
			_stage_lbl.text = "وصلنا للسيرفر"
		"welcome":
			_stage_lbl.text = "بندخل المدينة"
		"ready":
			_stage_lbl.text = "جاهز"
		"failed":
			_stage_lbl.text = "مش قادر أوصل"

func _process(delta: float) -> void :
	shown_t += delta
	if stage == "dial" or stage == "transport":
		wait_t += delta
	if stage == "ready":
		if closing < 0.0:
			closing = 0.0
		closing += delta
		if closing > 0.9:
			queue_free()
			return
	_bar.queue_redraw()
	_glow.queue_redraw()
	_time_lbl.text = _status_text()
	_clock_lbl.text = _clock_text()

func _status_text() -> String :
	if stage == "ready":
		return ""
	if stage == "failed":
		return "اتأكد إن السيرفر شغال وجرب تاني"
	if wait_t < 4.0:
		return "ثانية واحدة..."
	if wait_t < 70.0:
		return "بنجهز السيرفر، ممكن ياخد لحد دقيقة"
	return "السيرفر واخد وقت أطول من المتوقع"

func _clock_text() -> String :
	if stage == "ready" or stage == "failed" or wait_t < 4.0:
		return ""
	var secs: = int(wait_t)
	return "%d:%02d" % [secs / 60, secs % 60]

func _draw_glow() -> void :
	var c: = Vector2(320.0, 92.0)
	var pulse: float = 0.85 + 0.15 * sin(shown_t * 1.1)
	for i in range(16, 0, -1):
		var r: float = float(i) * 9.0
		var f: float = 1.0 - float(i) / 17.0
		var a: float = 0.026 * pulse * f * f
		_glow.draw_circle(c, r, Color(GOLD.r, GOLD.g, GOLD.b, a))

func _draw_bar() -> void :
	var w: = BAR_W
	var h: = BAR_H
	var y: = 6.0
	var inset: = 3.0
	var gap: = 10.0
	var inner_h: float = h - inset * 2.0
	var seg_w: float = (w - gap * 3.0) / 4.0
	var done_segs: int = 0
	if stage == "ready":
		done_segs = 4
	else:
		for k in range(1, STOPS.size()):
			if value >= float(STOPS[k]) - 0.001:
				done_segs = k
	for i in range(4):
		var sx: float = float(i) * (seg_w + gap)
		var box: = StyleBoxFlat.new()
		box.bg_color = Color(0.095, 0.105, 0.135, 1.0)
		box.set_corner_radius_all(int(h * 0.5))
		box.border_width_left = 1
		box.border_width_top = 1
		box.border_width_right = 1
		box.border_width_bottom = 1
		box.border_color = Color(1.0, 0.78, 0.28, 0.20)
		_bar.draw_style_box(box, Rect2(sx, y, seg_w, h))
		if i < done_segs:
			var fill: = StyleBoxFlat.new()
			fill.bg_color = GOLD.lerp(GOLD_DEEP, float(i) * 0.20)
			fill.set_corner_radius_all(int(inner_h * 0.5))
			_bar.draw_style_box(fill, Rect2(sx + inset, y + inset, seg_w - inset * 2.0, inner_h))
			var gloss: = StyleBoxFlat.new()
			gloss.bg_color = Color(1, 1, 1, 0.18)
			gloss.set_corner_radius_all(int(inner_h * 0.3))
			_bar.draw_style_box(gloss, Rect2(sx + inset + 2.0, y + inset + 2.0, maxf(seg_w - inset * 2.0 - 4.0, 1.0), inner_h * 0.26))
		elif i == done_segs:
			# the whole active segment carries one even tint, breathing; the light
			# is a thin line along its top edge, never a filled region
			var breathe: float = 0.30 + 0.10 * sin(shown_t * 2.2)
			var warm: = StyleBoxFlat.new()
			warm.bg_color = Color(GOLD.r, GOLD.g, GOLD.b, breathe)
			warm.set_corner_radius_all(int(inner_h * 0.5))
			_bar.draw_style_box(warm, Rect2(sx + inset, y + inset, seg_w - inset * 2.0, inner_h))
			if stage != "ready" and stage != "failed":
				var k: float = fmod(shown_t * 0.45, 1.0)
				var line_w: = 34.0
				var lx: float = sx + inset + k * maxf(seg_w - inset * 2.0 - line_w, 1.0)
				var lit: = StyleBoxFlat.new()
				lit.bg_color = Color(1.0, 0.95, 0.80, 0.75)
				lit.set_corner_radius_all(1)
				_bar.draw_style_box(lit, Rect2(lx, y + inset + 1.0, line_w, 2.0))
