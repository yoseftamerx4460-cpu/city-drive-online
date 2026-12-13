extends CanvasLayer
## Temporary diagnostics panel: everything we can measure honestly about why a
## frame is slow, on one screen he can record. It comes out in the beta build;
## only the frame lines stay.

const PerfClock = preload("res://scripts/perf_clock.gd")

var _font: Font
var _bg: ColorRect
var _label: Label
var _acc: = 0.0
var _n: = 0
var _frame_ms_sum: = 0.0
var _worst: = 0.0
var _script_sum: = 0.0
var _parts_sum: Dictionary = {}
var _t: = 0.0
var main: Node = null

func _ready() -> void:
	layer = 15
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.03, 0.05, 0.72)
	_bg.position = Vector2(8, 130)
	_bg.size = Vector2(560, 40)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_label = Label.new()
	_label.add_theme_font_override("font", _font)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_label.position = Vector2(8, 6)
	_label.custom_minimum_size = Vector2(548, 0)
	_label.size = Vector2(548, 0)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.text = "diag"
	_bg.add_child(_label)

func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	_n += 1
	var frame_ms: = delta * 1000.0
	_frame_ms_sum += frame_ms
	_worst = maxf(_worst, frame_ms)
	_script_sum += float(PerfClock.script_us) / 1000.0
	PerfClock.script_us = 0
	for k in PerfClock.parts.keys():
		_parts_sum[k] = float(_parts_sum.get(k, 0.0)) + float(PerfClock.parts[k]) / 1000.0
	PerfClock.parts = {}
	if _acc < 0.5:
		return
	var n: = maxf(float(_n), 1.0)
	var frame: = _frame_ms_sum / n
	var script: = _script_sum / n
	var lines: Array = []
	lines.append("frame %.0f ms (worst %.0f)  fps %.1f" % [frame, _worst, Engine.get_frames_per_second()])
	lines.append("script %.1f ms   rest %.0f ms" % [script, maxf(0.0, frame - script)])
	var sys_txt: = "sys:"
	for k in ["hud", "life", "places", "shadows", "map"]:
		sys_txt += " %s %.1f" % [k, float(_parts_sum.get(k, 0.0)) / n]
	lines.append(sys_txt)
	lines.append("draws %d  prims %d  objs %d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
	var vp: = get_viewport()
	var vs: = vp.get_visible_rect().size
	var win: = Vector2i(get_window().size)
	var scr: = Vector2i(DisplayServer.screen_get_size())
	lines.append("3d %.2f  msaa %d  vp %dx%d  orient %d" % [
		vp.scaling_3d_scale, int(vp.msaa_3d), int(vs.x), int(vs.y), int(DisplayServer.screen_get_orientation())])
	lines.append("win %dx%d  screen %dx%d  dpi %d" % [win.x, win.y, scr.x, scr.y, int(DisplayServer.screen_get_dpi())])
	if main != null:
		var camfar: = -1.0
		if main.get("cam") != null:
			camfar = float(main.cam.far)
		var shadows: = 0
		for dl in main.find_children("*", "DirectionalLight3D", true, false):
			if (dl as DirectionalLight3D).shadow_enabled:
				shadows += 1
		lines.append("quality %s  far %.0f  sun shadows %d" % [String(main.get("_quality")), camfar, shadows])
		var cam: Node = main.get("cam")
		var pl: Node = main.get("player")
		if cam != null:
			lines.append("cam %s  d %.2f  h %.2f  fov %.0f  int %s" % [
				String(cam.get("block")), float(cam.get("follow_dist")),
				float(cam.get("follow_height")), (cam as Camera3D).fov, str(cam.get("interior"))])
			if pl != null:
				lines.append("cam real d %.2f  fov %.1f  foot %s" % [
					(cam as Camera3D).global_position.distance_to((pl as Node3D).global_position),
					(cam as Camera3D).fov, str(cam.get("is_foot"))])
		var city: Node = main.get("city")
		var plc: Node = main.get("places")
		var life_n: Node = null
		if city != null:
			for cc in city.get_children():
				if cc is Node3D and cc.get_script() != null and String(cc.get_script().resource_path).ends_with("life.gd"):
					life_n = cc
		lines.append("peds %d  cars %d  rooms %d" % [
			life_n.peds.size() if life_n != null else -1,
			life_n.cars.size() if life_n != null else -1,
			plc.places.size() if plc != null else -1])
		if pl != null:
			lines.append("pos %.0f %.0f %.0f  in_car %s" % [pl.global_position.x, pl.global_position.y, pl.global_position.z, str(pl.get("in_car"))])
	_label.text = "\n".join(lines)
	# Every line has to fit in the band above the joystick, so the step between
	# lines is fixed and the font's own leading is trimmed to match it.
	var lh: = float(_font.get_height(16))
	var step: = 26.0
	_label.add_theme_constant_override("line_spacing", int(round(step - lh)))
	var n_lines: = float(lines.size())
	var h: = lh + (n_lines - 1.0) * step
	_label.size = Vector2(548, h)
	_bg.size = Vector2(564, h + 14)
	_acc = 0.0
	_n = 0
	_frame_ms_sum = 0.0
	_script_sum = 0.0
	_worst = 0.0
	_parts_sum = {}
