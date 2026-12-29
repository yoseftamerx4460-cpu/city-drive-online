extends CanvasLayer
const FS = preload("res://scripts/framesplit.gd")

const PerfClock = preload("res://scripts/perf_clock.gd")
const BuildInfo = preload("res://scripts/build_info.gd")

signal save_requested
signal quality_requested
signal perf_requested
signal look_requested

var car: Node
var player: Node
var _font: Font
var _speed: Label
var _unit: Label
var _hint: Label
var _menu_btn: Button
var _menu_panel: Control
var _menu_open: = false
var _close_btn: Button
var _lang_btn: Button
var _stage: Label
var _mode: Label
var _prompt: Label
var _obj: Label
# trailer capture: the HUD keeps its driving elements but loses the mission line,
# which belongs to a place the shot is not in. A one-time hide does not work
# because the line is redrawn from this label every frame.
var trailer_mode: bool = false
var _money: Label
var _save_btn: Button
var _quality_btn: Button
var _look_btn: Button
var _fps_btn: Button
var _perf_btn: Button
var _net_btn: Button
var _fps_lbl: Label
var _frame_lbl: Label
var _frame_lbl2: Label
var show_fps: = false
var quality_high: = false
## capture mode: the speed readout and the mode line come off the screen, so a
## clip or a still never carries a number nobody asked for
var clean_capture: = false
var _fps_acc: = 0.0
var _phys_prev: = 0
var _steps: = 0
var _fps_n: = 0
var _toast: Label
var _banner: Label
var _toast_t: = 0.0
var _banner_t: = 0.0
var _stamina_bg: ColorRect
var _stamina_fill: ColorRect
var _health_bg: ColorRect
var _health_fill: ColorRect
var _health_lbl: Label
var _bars: = {}
var _hint_time: = 0.0
var _hint_jobbed: = false
## measurement switch: the plates can be turned off from the command line so the
## cost of the scrim and the chips can be measured against the same frame
var plates: = true
var _row: HBoxContainer
var _root: Control
var _left_col: Control
var _left_sig: String = ""
var _pad_left: = 0.0

func _ready() -> void :
	plates = not ("--noplates" in OS.get_cmdline_user_args())
	layer = 6
	var root: = Control.new()
	add_child(root)
	_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	if _font is FontFile:
		var fb: Font = load("res://assets/fonts/NotoSans-Regular.ttf")
		(_font as FontFile).fallbacks = [fb]

	_speed = _label(root, 64, Color(1, 1, 1, 0.95), Vector2(40, 22))
	_unit = _label(root, 20, Color(1, 1, 1, 0.8), Vector2(44, 94))
	_mode = _label(root, 17, Color(0.75, 0.9, 1.0, 0.85), Vector2(44, 120))
	_stage = _label(root, 14, Color(1, 1, 1, 0.55), Vector2(44, 144))
	# the left column is right-aligned Arabic: pin each label to a real box that
	# starts inside the screen so nothing can drift off the left edge
	for l in [_speed, _unit, _mode, _stage]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		(l as Label).size = Vector2(300, (l as Label).size.y)

	_stamina_bg = ColorRect.new()
	_stamina_bg.color = Color(0, 0, 0, 0.35)
	_stamina_bg.size = Vector2(150, 7)
	_stamina_bg.position = Vector2(176, 221)
	root.add_child(_stamina_bg)
	_stamina_fill = ColorRect.new()
	_stamina_fill.color = Color(0.35, 0.85, 1.0, 0.85)
	_stamina_fill.size = Vector2(150, 7)
	_stamina_fill.position = Vector2(176, 221)
	root.add_child(_stamina_fill)

	# health sits directly above stamina, same width and height, so the two read
	# as one column: he asked for a bar, not a second panel
	_health_bg = ColorRect.new()
	_health_bg.color = Color(0, 0, 0, 0.35)
	_health_bg.size = Vector2(150, 9)
	_health_bg.position = Vector2(176, 208)
	root.add_child(_health_bg)
	_health_fill = ColorRect.new()
	_health_fill.color = Color(0.45, 0.85, 0.45, 0.9)
	_health_fill.size = Vector2(150, 9)
	_health_fill.position = Vector2(176, 208)
	root.add_child(_health_fill)
	_health_lbl = _label(root, 13, Color(1, 1, 1, 0.9), Vector2(332, 201))

	# one plate behind the whole group, labels and bars together: with a plate per
	# bar the labels sat on the building and vanished over pale blocks
	var panel: = Panel.new()
	var pstyle: = StyleBoxFlat.new()
	pstyle.bg_color = Color(0, 0, 0, 0.42)
	pstyle.corner_radius_top_left = 10
	pstyle.corner_radius_top_right = 10
	pstyle.corner_radius_bottom_left = 10
	pstyle.corner_radius_bottom_right = 10
	panel.add_theme_stylebox_override("panel", pstyle)
	panel.size = Vector2(252, 96)
	panel.position = Vector2(20, 232)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	# three rows: stamina, strength, driving. The fourth entry had no label of its
	# own and duplicated the first, which drew an unnamed bar on top of the group
	var names: = ["stamina", "strength", "driving"]
	for i in range(names.size()):
		var y: = 238.0 + i * 29.0
		var lab: = _label(root, 15, Color(1, 1, 1, 0.85), Vector2(38, y))
		lab.name = "lab_" + names[i]
		lab.size = Vector2(120, 22)
		# a dark trough with the fill inset inside it, so an empty bar and a full
		# bar read differently instead of merging into one yellow shape
		var bg: = ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.03, 0.55)
		bg.size = Vector2(90, 10)
		bg.position = Vector2(158, y + 6)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg)
		var fill: = ColorRect.new()
		fill.color = Color(0.95, 0.82, 0.35, 0.95)
		fill.size = Vector2(86, 6)
		fill.position = Vector2(160, y + 8)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(fill)
		_bars[names[i]] = {"label": lab, "fill": fill}

	_obj = _label(root, 22, Color(1.0, 0.88, 0.4, 0.96), Vector2(40, 76))
	_obj.custom_minimum_size = Vector2(780, 36)
	_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money = _label(root, 19, Color(1.0, 0.88, 0.4, 0.95), Vector2(44, 194))
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_money.size = Vector2(300, _money.size.y)
	# The left column is painted directly at explicit pixels instead of being laid
	# out by Control: those five labels kept drawing outside their own rect on the
	# phone-shaped canvas, and the pixels are the only thing the player sees.
	for l in [_speed, _unit, _mode, _stage, _money]:
		(l as Label).visible = false
	_left_col = Control.new()
	_left_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_left_col)
	_left_col.draw.connect(_draw_left_col)
	_hint = _label(root, 20, Color(1, 1, 1, 0.9), Vector2(40, 20))
	_hint.custom_minimum_size = Vector2(780, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_prompt = _label(root, 22, Color(1, 0.95, 0.7, 0.95), Vector2(340, 392))
	_prompt.custom_minimum_size = Vector2(600, 40)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_row = HBoxContainer.new()
	_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_row.offset_right = -22
	_row.offset_top = 20
	_row.add_theme_constant_override("separation", 10)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(_row)

	# one button where five used to be. The five dev controls live inside the menu.
	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(64, 52)
	_menu_btn.pressed.connect(_toggle_menu)
	_row.add_child(_menu_btn)
	_net_btn = Button.new()
	_net_btn.add_theme_font_override("font", _font)
	_net_btn.add_theme_font_size_override("font_size", 22)
	_net_btn.custom_minimum_size = Vector2(96, 52)
	_net_btn.text = "أون لاين"
	_net_btn.pressed.connect(_on_net)
	_row.add_child(_net_btn)
	for i in range(3):
		var bar: = ColorRect.new()
		bar.color = Color(1, 1, 1, 0.92)
		bar.size = Vector2(28, 3)
		bar.position = Vector2(18, 19 + i * 8)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_btn.add_child(bar)

	_menu_panel = Control.new()
	_menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_menu_panel.offset_left = -324
	_menu_panel.offset_right = -22
	_menu_panel.offset_top = 84
	_menu_panel.offset_bottom = 84 + 372
	_menu_panel.visible = false
	root.add_child(_menu_panel)

	var menu_bg: = ColorRect.new()
	menu_bg.color = Color(0.05, 0.06, 0.08, 0.95)
	menu_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_panel.add_child(menu_bg)

	var vb: = VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_right = -14
	vb.offset_top = 14
	vb.offset_bottom = -14
	vb.add_theme_constant_override("separation", 9)
	_menu_panel.add_child(vb)

	_lang_btn = _menu_button(vb)
	_lang_btn.pressed.connect(_on_lang)
	_save_btn = _menu_button(vb)
	_save_btn.pressed.connect( func() -> void :
		save_requested.emit()
		_close_menu())
	_quality_btn = _menu_button(vb)
	_quality_btn.pressed.connect( func() -> void : quality_requested.emit())
	_perf_btn = _menu_button(vb)
	_perf_btn.pressed.connect( func() -> void :
		perf_requested.emit()
		_close_menu())
	_look_btn = _menu_button(vb)
	_look_btn.pressed.connect( func() -> void :
		look_requested.emit()
		_close_menu())
	_fps_btn = _menu_button(vb)
	_fps_btn.pressed.connect( func() -> void :
		show_fps = not show_fps
		_fps_lbl.visible = show_fps
		_frame_lbl.visible = show_fps
		if _frame_lbl2 != null:
			_frame_lbl2.visible = show_fps
		_refresh())
	_close_btn = _menu_button(vb)
	_close_btn.pressed.connect(_close_menu)

	_fps_lbl = _label(root, 18, Color(1, 1, 1, 0.8), Vector2(560, 668))
	_fps_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_fps_lbl.offset_left = -520
	_fps_lbl.offset_right = 520
	_fps_lbl.offset_top = -52
	_fps_lbl.offset_bottom = -22
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_lbl.text = "-- fps"
	_fps_lbl.visible = show_fps
	# the frame split he can read off a phone recording: whole frame, our scripts,
	# and the rest (engine + render + present). GL Compatibility exposes no GPU
	# timer, so "rest" is a remainder and is labelled as one.
	_frame_lbl = _label(root, 18, Color(1, 0.85, 0.4, 0.9), Vector2(560, 690))
	_frame_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# the box used to be 440 px wide, so anything longer was clipped at the right
	# edge on a 1600 px phone. Two rows, each nearly the full width, short enough
	# that they cannot reach the edge at this font size.
	_frame_lbl.offset_left = -780
	_frame_lbl.offset_right = 780
	_frame_lbl.offset_top = -104
	_frame_lbl.offset_bottom = -76
	_frame_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame_lbl.text = "frame -- ms   prims --   draws --"
	_frame_lbl.visible = show_fps
	_frame_lbl2 = _label(root, 18, Color(1, 0.85, 0.4, 0.9), Vector2(560, 690))
	_frame_lbl2.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_frame_lbl2.offset_left = -780
	_frame_lbl2.offset_right = 780
	_frame_lbl2.offset_top = -76
	_frame_lbl2.offset_bottom = -48
	_frame_lbl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame_lbl2.text = "phys --  proc --  pre --  draw --  steps --  scale --"
	_frame_lbl2.visible = show_fps

	_banner = _label(root, 20, Color(1.0, 0.95, 0.7, 0.98), Vector2(240, 100))
	_banner.custom_minimum_size = Vector2(800, 30)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.visible = false
	_toast = _label(root, 20, Color(0.6, 1.0, 0.6, 0.98), Vector2(240, 136))
	_toast.custom_minimum_size = Vector2(800, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.visible = false

	_hint.visible = false
	_obj.visible = false
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	Story.stage_changed.connect(_on_stage_changed)
	var netn: = get_node_or_null("/root/Net")
	if netn != null and netn.has_signal("net_status"):
		netn.net_status.connect(_on_net_status)
	Locale.changed.connect(_refresh)
	_refresh()

func _menu_button(parent: Node) -> Button:
	var b: = Button.new()
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 21)
	b.custom_minimum_size = Vector2(272, 52)
	parent.add_child(b)
	return b

func _toggle_menu() -> void:
	_menu_open = not _menu_open
	_menu_panel.visible = _menu_open
	if _menu_open:
		_refresh()

func _close_menu() -> void:
	_menu_open = false
	if _menu_panel != null:
		_menu_panel.visible = false

func _label(root: Control, size: int, col: Color, pos: Vector2) -> Label:
	var l: = Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	# the shop fronts are near white, and white text with only a drop shadow
	# vanished on them; an outline holds every line against any backdrop
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.position = pos
	l.size = Vector2(520, float(size) + 14)
	root.add_child(l)
	return l

func _on_lang() -> void :
	Locale.toggle()

func _on_stage_changed() -> void :
	_banner.text = Locale.t("new_mission") + ": " + Story.mission_title()
	_banner.visible = true
	_banner_t = 5.0

func show_toast() -> void :
	show_text_toast(Locale.t("saved"))

func show_text_toast(t: String) -> void :
	_toast.text = t
	_toast.visible = true
	_toast_t = 2.0

## A live run owns the objective line while it lasts, with the distance to
## the drop, because that is the only thing the player needs from it.
func _objective_line() -> String:
	if Jobs.active and player != null:
		return Jobs.objective_text(player.global_position)
	if not Story.finished():
		return Story.mission_title() + ": " + Story.objective_text()
	return Story.objective_text()

func _refresh() -> void :
	_unit.text = Locale.t("speed_unit")
	if trailer_mode:
		# the objective is redrawn here as well as in _process, and this path ran
		# second, which is why clearing it in _process alone left it on screen
		_obj.text = ""
		_money.text = Locale.t("money") % Story.money
		return
	_stage.text = Locale.t("stage")
	_obj.text = _objective_line()
	_lang_btn.text = Locale.t("language") + ": " + Locale.t("lang")
	for k in _bars.keys():
		(_bars[k]["label"] as Label).text = Locale.t("stat_" + String(k))
	_save_btn.text = Locale.t("save")
	_perf_btn.text = Locale.t("perf")
	_quality_btn.text = Locale.t("quality") + ": " + Locale.t("quality_high" if quality_high else "quality_low")
	_look_btn.text = Locale.t("look")
	_fps_btn.text = Locale.t("fps_counter") + ": " + (Locale.t("on") if show_fps else Locale.t("off"))
	_close_btn.text = Locale.t("close")
	var dir: = Control.TEXT_DIRECTION_RTL if Locale.rtl() else Control.TEXT_DIRECTION_LTR
	for b in [_lang_btn, _save_btn, _quality_btn, _look_btn, _perf_btn, _fps_btn, _close_btn]:
		(b as Button).text_direction = dir
	for l in [_unit, _stage, _mode, _prompt, _hint, _obj, _banner, _toast, _money]:
		(l as Label).text_direction = dir
	for k in _bars.keys():
		(_bars[k]["label"] as Label).text_direction = dir

func _draw_left_col() -> void :
	if _font == null or _left_col == null:
		return
	var ci: = _left_col.get_canvas_item()
	var x: = 26.0 + _pad_left
	var w: = 300.0
	var rows: = [
		[_speed.text, 78.0, 64, Color(1, 1, 1, 0.95), false],
		[_unit.text, 116.0, 20, Color(1, 1, 1, 0.8), true],
		[_mode.text, 144.0, 17, Color(0.75, 0.9, 1.0, 0.85), true],
		[_stage.text, 168.0, 14, Color(1, 1, 1, 0.55), true],
		[_money.text, 200.0, 19, Color(1.0, 0.88, 0.4, 0.95), true],
	]
	var centred: = [
		# read as one block of text when they sat 54 px apart on the phone shape
		[_hint.text, 44.0, 20, Color(1, 1, 1, 0.95), false],
		[_obj.text, 100.0, 22, Color(1.0, 0.88, 0.4, 0.98), true],
	]
	var mid: = _left_col.size.x * 0.5
	# room the centred lines actually have: the top line sits beside the button
	# row, so it is centred in the band between the left column and those buttons
	var row_w: = _row.size.x if _row != null else 320.0
	var right_lim: = _left_col.size.x - 22.0 - row_w - 18.0
	var left_lim: = 26.0 + _pad_left + 300.0 + 18.0
	var band_mid: = (left_lim + right_lim) * 0.5
	for r in centred:
		var txt: = String(r[0])
		if txt == "":
			continue
		var fs: = int(r[2])
		var col: Color = r[3]
		var y: = float(r[1])
		var wide: = y < 60.0
		var room: = (right_lim - left_lim) if wide else (_left_col.size.x - 40.0)
		var centre: = band_mid if wide else mid
		while fs > 13 and _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		var tw: = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var px: = clampf(centre - tw * 0.5, 8.0, _left_col.size.x - tw - 8.0)
		if plates and bool(r[4]):
			# the city is full of gold shop lettering and the line cannot win
			# against it on its own, so it carries a dark plate behind it. Same
			# size, same place, only a backing added
			RenderingServer.canvas_item_add_rect(ci,
				Rect2(Vector2(px - 12.0, y - float(fs) - 1.0), Vector2(tw + 24.0, float(fs) + 8.0)),
				Color(0.02, 0.02, 0.03, 0.82))
		_font.draw_string(ci, Vector2(px + 2, y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6))
		_font.draw_string(ci, Vector2(px, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	for r in rows:
		var txt: = String(r[0])
		if txt == "":
			continue
		var base: = Vector2(x, float(r[1]))
		var fs: = int(r[2])
		var col: Color = r[3]
		if plates and bool(r[4]):
			var rtw: = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			RenderingServer.canvas_item_add_rect(ci,
				Rect2(Vector2(x + w - rtw - 12.0, base.y - float(fs) - 1.0), Vector2(rtw + 24.0, float(fs) + 8.0)),
				Color(0.02, 0.02, 0.03, 0.82))
		_font.draw_string(ci, base + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_RIGHT, w, fs, Color(0, 0, 0, 0.6))
		_font.draw_string(ci, base, txt, HORIZONTAL_ALIGNMENT_RIGHT, w, fs, col)

func _apply_safe_area() -> void :
	# Android cutouts and rounded corners eat into the edges of the screen. Inset
	# the whole HUD by whatever the system says is unsafe, converted to canvas units.
	if _root == null:
		return
	var scr: = DisplayServer.screen_get_size()
	var safe: = DisplayServer.get_display_safe_area()
	if scr.x <= 0 or scr.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var canvas: = get_viewport().get_visible_rect().size
	var sx: = canvas.x / float(scr.x)
	var sy: = canvas.y / float(scr.y)
	_root.offset_left = maxf(float(safe.position.x) * sx, 0.0)
	_pad_left = _root.offset_left
	_root.offset_top = maxf(float(safe.position.y) * sy, 0.0)
	_root.offset_right = -maxf(float(scr.x - safe.position.x - safe.size.x) * sx, 0.0)
	_root.offset_bottom = -maxf(float(scr.y - safe.position.y - safe.size.y) * sy, 0.0)

## Health bar: full width at 100, and red the moment it drops under 25.
func _update_health() -> void:
	if _health_fill == null:
		return
	var hp: float = 100.0
	if player != null:
		hp = clampf(float(player.health), 0.0, 100.0)
	_health_fill.size.x = 150.0 * hp / 100.0
	_health_fill.position.x = 326.0 - _health_fill.size.x
	_health_fill.color = Color(0.86, 0.2, 0.18, 0.95) if hp < 25.0 else Color(0.45, 0.85, 0.45, 0.9)
	if _health_lbl != null:
		_health_lbl.text = "%d" % int(round(hp))


func _process(delta: float) -> void :
	var pf: int = Engine.get_physics_frames()
	_steps = pf - _phys_prev
	_phys_prev = pf
	var _hud_t0: = Time.get_ticks_usec()
	if _left_col != null:
		var sig: String = _speed.text + "|" + _unit.text + "|" + _mode.text + "|" + _stage.text + "|" + _money.text + "|" + _hint.text + "|" + _obj.text + "|" + str(_pad_left) + "|" + str(_left_col.size)
		if sig != _left_sig:
			_left_sig = sig
			_left_col.queue_redraw()
	_update_health()
	if show_fps and _fps_lbl != null:
		_fps_acc += delta
		_fps_n += 1
		if _fps_acc >= 0.25:
			var avg: float = _fps_acc / maxf(float(_fps_n), 1.0)
			# one measurement, one number: the frame rate is derived from the same
			# average frame time printed beside it, so the line can never show two
			# figures that disagree. The engine counter is a one-second average and
			# this is a quarter-second one; printing both read as a contradiction.
			var ms: float = avg * 1000.0
			_fps_lbl.text = "%d fps  %.1f ms   build %s (%d)   signed cert %s" % [int(round(1000.0 / maxf(ms, 0.1))), ms, BuildInfo.NAME, BuildInfo.CODE, BuildInfo.CERT]
			if _frame_lbl != null:
				var frame_ms: = avg * 1000.0
				var script_ms: = float(PerfClock.script_us) / 1000.0
				PerfClock.script_us = 0
				_frame_lbl.text = "frame %.0f ms   prims %d   draws %d" % [frame_ms, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]
				if _frame_lbl2 != null:
					var _bodies: int = int(preload("res://scripts/life.gd").bodies_now)
					# pairs is what the broadphase and narrowphase are actually being
					# asked to do; islands told us nothing
					var _isl: int = int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
					var _lp: float = float(PerfClock.parts.get("life_phys", 0)) / 1000.0
					var _cp: float = float(PerfClock.parts.get("car_phys", 0)) / 1000.0
					_frame_lbl2.text = "phys %.0f  proc %.0f  pre %.0f  draw %.0f  steps %d  bodies %d  pairs %d  lphys %.1f  cphys %.1f  scale %.2f" % [FS.phys_ms, FS.proc_ms, FS.pre_ms, FS.draw_ms, FS.steps, _bodies, _isl, _lp, _cp, get_viewport().scaling_3d_scale]
			_fps_acc = 0.0
			_fps_n = 0
	if clean_capture:
		_speed.text = ""
		_unit.text = ""
		_mode.text = ""
		_stage.text = ""
		_stamina_fill.size.x = 0.0
		return
	var on_foot: bool = player != null and not player.in_car
	if on_foot:
		_speed.text = str(int(round(player.speed_now * 3.6)))
		_mode.text = Locale.t("mode_foot")
		_unit.text = Locale.t("speed_unit")
	else:
		if car != null:
			_speed.text = str(int(round(car.speed_kmh)))
		_mode.text = Locale.t("mode_drive")
		_unit.text = Locale.t("speed_unit")
	_stamina_fill.size.x = 150.0 * clamp(player.stamina / 100.0, 0.0, 1.0) if player != null else 0.0
	_stamina_fill.position.x = 326.0 - _stamina_fill.size.x
	_stamina_fill.color = Color(0.35, 0.85, 1.0, 0.85) if (player == null or player.stamina > 25.0) else Color(1.0, 0.45, 0.35, 0.9)
	var stats: = get_node_or_null("/root/Stats")
	if stats != null:
		for k in _bars.keys():
			var v: float = stats.percent(String(k))
			(_bars[k]["fill"] as ColorRect).size.x = 86.0 * clamp(v / 100.0, 0.0, 1.0)
			(_bars[k]["label"] as Label).text = "%s %d" % [Locale.t("stat_" + String(k)), int(round(v))]
	if on_foot:
		var near: bool = player._near_car or player.near_label != "" or player.near_dyn != ""
		_prompt.visible = near
		if near:
			if player.near_dyn != "":
				_prompt.text = player.near_dyn
			else:
				_prompt.text = Locale.t(player.near_label if player.near_label != "" else "prompt_enter")
	else:
		_prompt.visible = false
	if trailer_mode:
		_obj.text = ""
	else:
		_obj.text = _objective_line()
	_money.text = Locale.t("money") % Story.money
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			_banner.visible = false
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast.visible = false
	_hint_time += delta
	var in_room: bool = on_foot and player.places != null and player.places.current != ""
	_hint.text = Locale.t("hint_room" if in_room else ("hint_foot" if on_foot else "hint"))
	# a live job owns the screen: the tutorial line must never tell him to get in
	# a car while the objective under it is telling him to bring one back
	if Jobs.active:
		_hint.text = ""
		_hint.modulate.a = 0.0
		_hint_jobbed = true
	elif _hint_jobbed:
		# the job is done: give the tutorial line back, still inside its 9 s
		_hint_jobbed = false
		_hint.modulate.a = 1.0 if _hint_time <= 9.0 else 0.0
	elif _hint_time > 9.0:
		_hint.modulate.a = max(0.0, _hint.modulate.a - delta * 0.6)

	PerfClock.add("hud", _hud_t0)

func _on_net() -> void :
	var net: = get_node_or_null("/root/Net")
	if net == null:
		return
	var r: String = net.join_default()
	if r == "joining":
		show_text_toast("بنتصل بالسيرفر...")
	elif r == "left":
		show_text_toast("خرجت من الأون لاين")
	else:
		show_text_toast("السيرفر مش متظبط")

func _on_net_status(kind: String) -> void :
	if kind == "connected":
		show_text_toast("متصل بالسيرفر")
