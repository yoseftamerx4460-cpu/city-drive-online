extends CanvasLayer
## The connect screen. A drawn bar that only moves on real steps (dial,
## transport, welcome, world), and while it is only waiting the fill holds, a
## light runs along it and the seconds count up. No percentage anywhere.
##
## Every measurement comes from the viewport it is drawn into, in fractions of
## the short side, so the same screen reads the same on a 16:9 phone, a 20:9
## phone and a tablet. Nothing here is a pixel of a 1280 canvas: that is how the
## first version ended up small and off to one corner on his phone.

var font: Font
var stage: String = "dial"
var value: float = 0.0
var wait_t: float = 0.0
var shown_t: float = 0.0
var closing: float = -1.0
var _bg: ColorRect
var _glow: Control
var _title: Label
var _tag: Label
var _bar: Control
var _stage_lbl: Label
var _time_lbl: Label
var _clock_lbl: Label
var _hud_hidden: bool = false
var _pad_hidden: bool = false
# the exact nodes this curtain hid, so it can put back those and only those,
# whether it leaves through the dismiss path or through the tree
var _hid_nodes: Array = []
var _hid_pad: CanvasLayer = null

## the drawn bar, recomputed on every resize
var bar_w: float = 640.0
var bar_h: float = 28.0
var bar_y: float = 0.0
var title_px: int = 52
var tag_px: int = 23
var stage_px: int = 30
var time_px: int = 24
var clock_px: int = 21

const GOLD: Color = Color(1.0, 0.78, 0.28)
const GOLD_DEEP: Color = Color(0.93, 0.48, 0.10)
const STOPS: Array = [0.0, 0.35, 0.7, 1.0]

func _ready() -> void :
	layer = 18
	font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_bg = ColorRect.new()
	_bg.color = Color(0.03, 0.04, 0.055, 0.93)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_glow = Control.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.draw.connect(_draw_glow)
	add_child(_glow)

	_title = _mk_label("City Drive", GOLD, 52)
	_tag = _mk_label("أون لاين", Color(1.0, 0.78, 0.28, 0.80), 23)

	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)

	_stage_lbl = _mk_label("", Color(0.94, 0.95, 0.98), 30)
	_time_lbl = _mk_label("", Color(0.80, 0.83, 0.90), 24)
	_clock_lbl = _mk_label("", Color(1.0, 0.78, 0.28, 0.95), 21)

	_layout()
	get_viewport().size_changed.connect(_layout)
	_set_stage(stage, value)
	_hide_game_hud()

## The screen exists to be read while waiting: the joystick and the buttons of
## the game behind it have no business showing through it. They come back when
## the city starts and this layer goes away.
func _hide_game_hud() -> void :
	for n in get_tree().get_nodes_in_group("game_hud"):
		var c: = n as CanvasLayer
		if c != null and c.visible:
			c.visible = false
			_hud_hidden = true
			_hid_nodes.append(c)
	# the on-screen stick and buttons live in their own autoload layer, not in
	# the HUD: they are the other thing that shows through this screen
	var pad: = get_node_or_null("/root/Pad") as CanvasLayer
	if pad != null and pad.visible:
		pad.visible = false
		_pad_hidden = true
		_hid_pad = pad

## Put the game back. Called from the dismiss path and from _exit_tree, because
## a curtain that goes away without this leaves a black screen with no HUD and
## no buttons on it, which is exactly what he saw.
func _restore_game_hud() -> void :
	for n in _hid_nodes:
		var c: = n as CanvasLayer
		if c != null and is_instance_valid(c):
			c.visible = true
	_hid_nodes.clear()
	_hud_hidden = false
	if _hid_pad != null and is_instance_valid(_hid_pad):
		_hid_pad.visible = true
	_hid_pad = null
	_pad_hidden = false

func _exit_tree() -> void :
	_restore_game_hud()

func _mk_label(text: String, col: Color, px: int) -> Label:
	var l: = Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

## The rule: everything is a fraction of the short side of the viewport, and the
## column is never wider than the viewport less a margin. The short side is the
## one that carries the reading size, so a 20:9 phone (720 short) and a 16:9
## tablet (1080 short) both get text sized to the height they actually have,
## while the bar takes the extra width a tall phone gives it.
func _layout() -> void :
	var vp: = get_viewport().get_visible_rect().size
	if vp.x < 32.0 or vp.y < 32.0:
		return
	var short: float = minf(vp.x, vp.y)
	var wide: float = maxf(vp.x, vp.y)

	title_px = int(clampf(short * 0.082, 26.0, 120.0))
	tag_px = int(clampf(short * 0.036, 15.0, 56.0))
	stage_px = int(clampf(short * 0.050, 18.0, 72.0))
	time_px = int(clampf(short * 0.040, 15.0, 60.0))
	clock_px = int(clampf(short * 0.034, 13.0, 52.0))

	bar_h = clampf(short * 0.046, 16.0, 64.0)
	bar_w = minf(wide * 0.80, short * 1.35)
	bar_w = maxf(bar_w, short * 0.55)

	_title.add_theme_font_size_override("font_size", title_px)
	_tag.add_theme_font_size_override("font_size", tag_px)
	_stage_lbl.add_theme_font_size_override("font_size", stage_px)
	_time_lbl.add_theme_font_size_override("font_size", time_px)
	_clock_lbl.add_theme_font_size_override("font_size", clock_px)

	var cx: float = vp.x * 0.5
	# the block is centred on the middle of the screen, and the bar sits a little
	# above it so the eye lands on the bar while the words explain it
	var block_h: float = short * 0.62
	var top: float = maxf(vp.y * 0.5 - block_h * 0.5, short * 0.05)

	var title_h: float = float(title_px) * 1.35
	var tag_h: float = float(tag_px) * 1.35
	var stage_h: float = float(stage_px) * 1.4
	var time_h: float = float(time_px) * 1.35
	var clock_h: float = float(clock_px) * 1.35

	_glow.size = Vector2(bar_w, bar_h * 6.0)
	_glow.position = Vector2(cx - bar_w * 0.5, top)

	_title.size = Vector2(bar_w * 1.2, title_h)
	_title.position = Vector2(cx - bar_w * 0.6, top + short * 0.06)

	_tag.size = Vector2(bar_w * 1.2, tag_h)
	_tag.position = Vector2(cx - bar_w * 0.6, _title.position.y + title_h)

	bar_y = _tag.position.y + tag_h + short * 0.06
	_bar.size = Vector2(bar_w, bar_h + bar_h * 0.6)
	_bar.position = Vector2(cx - bar_w * 0.5, bar_y)

	_stage_lbl.size = Vector2(minf(vp.x * 0.92, bar_w * 1.5), stage_h)
	_stage_lbl.position = Vector2(cx - _stage_lbl.size.x * 0.5, bar_y + bar_h + short * 0.045)

	_time_lbl.size = Vector2(minf(vp.x * 0.92, bar_w * 1.5), time_h)
	_time_lbl.position = Vector2(cx - _time_lbl.size.x * 0.5, _stage_lbl.position.y + stage_h)

	_clock_lbl.size = Vector2(minf(vp.x * 0.92, bar_w * 1.5), clock_h)
	_clock_lbl.position = Vector2(cx - _clock_lbl.size.x * 0.5, _time_lbl.position.y + time_h)

	_glow.queue_redraw()
	_bar.queue_redraw()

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
			_restore_game_hud()
			queue_free()
			return
	# nothing may leave him looking at a dead screen: if the connect has not got
	# through in 75 s, say so and give the game back
	if stage != "ready" and stage != "failed" and shown_t > 75.0:
		_set_stage("failed", 0.0)
		closing = 0.0
	if stage == "failed" and closing >= 0.0:
		closing += delta
		if closing > 2.5:
			_restore_game_hud()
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
	if wait_t < 70.0:
		return "بنجهز السيرفر، ممكن ياخد لحد دقيقة"
	return "السيرفر واخد وقت أطول من المتوقع"

func _clock_text() -> String :
	if stage == "ready" or stage == "failed":
		return ""
	var secs: = int(wait_t)
	return "%d:%02d" % [secs / 60, secs % 60]

func _draw_glow() -> void :
	var c: = Vector2(_glow.size.x * 0.5, bar_h * 2.4)
	var pulse: float = 0.85 + 0.15 * sin(shown_t * 1.1)
	var unit: float = bar_h * 0.62
	for i in range(16, 0, -1):
		var r: float = float(i) * unit
		var f: float = 1.0 - float(i) / 17.0
		var a: float = 0.026 * pulse * f * f
		_glow.draw_circle(c, r, Color(GOLD.r, GOLD.g, GOLD.b, a))

func _draw_bar() -> void :
	var w: = bar_w
	var h: = bar_h
	var y: = h * 0.2
	var inset: = h * 0.11
	var gap: = h * 0.36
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
				var line_w: float = maxf(seg_w * 0.22, 8.0)
				var lx: float = sx + inset + k * maxf(seg_w - inset * 2.0 - line_w, 1.0)
				var lit: = StyleBoxFlat.new()
				lit.bg_color = Color(1.0, 0.95, 0.80, 0.75)
				lit.set_corner_radius_all(1)
				_bar.draw_style_box(lit, Rect2(lx, y + inset + 1.0, line_w, maxf(h * 0.07, 2.0)))
