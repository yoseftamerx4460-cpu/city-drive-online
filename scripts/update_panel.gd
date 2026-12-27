extends CanvasLayer
## Three-row panel for the in-game update: what is available, how far the
## download is, and what to do next. Same look as the dialog layer, same font.
##
## Row count is deliberate. A crowded panel is ugly, so this is exactly three
## lines of information at most, and the third line is either the action or the
## reason nothing happened.

signal install_pressed

const BuildInfo = preload("res://scripts/build_info.gd")

var _font: Font
var _panel: Control
var _title: Label
var _bar: ProgressBar
var _line2: Label
var _line3: Label
var _cta: Panel
var _panel_w: float = 0.0
var client: Node

var _shown_bytes: int = 0
var _total_bytes: int = 0
var _t0: int = 0
var _speed_mb_s: float = 0.0
var _start_bytes: int = 0


func _ready() -> void:
	layer = 9
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_panel = Panel.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.9)
	sb.set_corner_radius_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	_title = _mk(20, Color(1.0, 0.85, 0.3))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.13)
	track.set_corner_radius_all(5)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.85, 0.3)
	fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.max_value = 100.0
	_bar.value = 0.0
	_panel.add_child(_bar)
	_line2 = _mk(16, Color(1, 1, 1))
	# the third row is the only control on the panel, so when it is actionable it
	# gets a pill behind it: a caption that looks like a caption cannot be pressed
	_cta = Panel.new()
	var csb: StyleBoxFlat = StyleBoxFlat.new()
	csb.bg_color = Color(1.0, 0.85, 0.3, 0.16)
	csb.border_color = Color(1.0, 0.85, 0.3, 0.9)
	csb.set_border_width_all(2)
	csb.set_corner_radius_all(10)
	_cta.add_theme_stylebox_override("panel", csb)
	_cta.visible = false
	_panel.add_child(_cta)
	_line3 = _mk(16, Color(1.0, 0.92, 0.72))
	_panel.visible = false
	Locale.changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)


func _mk(size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Locale.rtl() else HORIZONTAL_ALIGNMENT_LEFT
	_panel.add_child(l)
	return l


## 1600x720 is the phone. Keep the box to 60% of the width and 150 px tall, and
## never let a line grow past one row.
func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var w: float = minf(vp.x * 0.6, 900.0)
	var h: float = 150.0
	_panel_w = w
	_panel.size = Vector2(w, h)
	_panel.position = Vector2((vp.x - w) * 0.5, vp.y - h - 24.0)
	var pad: float = 18.0
	_title.position = Vector2(pad, 10)
	_title.size = Vector2(w - pad * 2, 26)
	_bar.position = Vector2(pad, 44)
	_bar.size = Vector2(w - pad * 2, 10)
	_line2.position = Vector2(pad, 58)
	_line2.size = Vector2(w - pad * 2, 22)
	_line3.position = Vector2(pad, 88)
	_line3.size = Vector2(w - pad * 2, 32)   # a 16px Arabic line needs the room or it clips
	_place_cta()
	for l in [_title, _line2, _line3]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Locale.rtl() else HORIZONTAL_ALIGNMENT_LEFT


## Row two in whichever shape the state needs: a stopped download must not show a
## speed, and 100% next to "99 من 99" only says the same thing twice.
func _row2(with_percent: bool, with_speed: bool) -> String:
	var done_mb: float = float(_shown_bytes) / 1048576.0
	var total_mb: float = float(_total_bytes) / 1048576.0
	var parts: Array = []
	if with_percent:
		# truncate, never round up: "66%" beside "65 من 99" reads as a bug
		parts.append("%d%%" % int(100.0 * float(_shown_bytes) / maxf(1.0, float(_total_bytes))))
	parts.append("%.0f %s %.0f %s" % [done_mb, Locale.t("update_of"), total_mb, Locale.t("mb")])
	if with_speed and _speed_mb_s > 0.05:
		parts.append("%.1f %s" % [_speed_mb_s, Locale.t("mb_s")])
	return "   ".join(parts)


## Give row three a pill hugging its text when it is something to press.
func _place_cta() -> void:
	var tappable: bool = _line3.text == Locale.t("update_waiting") or _line3.text == Locale.t("update_install")
	_cta.visible = tappable
	var pad: float = 18.0
	if not tappable:
		# put row three back where the layout wants it: it may have been moved into
		# the pill by an earlier state, and its old size would clip the new text
		_line3.position = Vector2(pad, 88)
		_line3.size = Vector2(_panel_w - pad * 2, 32)
		return
	var ms: Vector2 = _line3.get_combined_minimum_size()
	_cta.size = ms + Vector2(28, 10)
	var right: bool = Locale.rtl()
	_cta.position = Vector2((_panel_w - pad - _cta.size.x) if right else pad, 88.0)
	_line3.position = _cta.position + Vector2(14, 5)
	_line3.size = ms


func attach(c: Node) -> void:
	client = c
	client.update_available.connect(_on_available)
	client.progress.connect(_on_progress)
	client.ready_to_install.connect(_on_ready)
	client.failed.connect(_on_failed)


func _on_available(info: Dictionary) -> void:
	_panel.visible = true
	_layout()
	var mb: float = float(info.get("size", 0)) / (1024.0 * 1024.0)
	_title.text = "%s %s" % [Locale.t("update_available"), String(info.get("version_name", ""))]
	_line2.text = "%s %.0f %s" % [Locale.t("update_size"), mb, Locale.t("mb")]
	_bar.value = 0.0
	_line3.text = Locale.t("update_waiting")
	_place_cta()


func _on_progress(done: int, total: int) -> void:
	_shown_bytes = done
	_total_bytes = total
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
		_start_bytes = done
	_bar.value = 100.0 * float(done) / maxf(1.0, float(total))
	var secs: float = maxf(0.001, float(Time.get_ticks_msec() - _t0) / 1000.0)
	var kbs: float = float(done - _start_bytes) / 1024.0 / secs
	_speed_mb_s = kbs / 1024.0
	# a speed of zero while the bar moves is a contradiction on screen
	_line2.text = _row2(true, secs > 1.5 and kbs > 50.0)


func _on_ready(_path: String) -> void:
	_bar.value = 100.0
	_shown_bytes = _total_bytes   # the file is complete and verified at this point
	_line2.text = _row2(false, false)
	_line3.text = Locale.t("update_install")
	_place_cta()


## One short line in his language; the technical reason goes to the log, because
## a long English sentence in the panel would either clip or wrap into a fourth row.
func _short_reason(reason: String) -> String:
	if reason.contains("no-permission") or reason.contains("needs-permission"):
		return Locale.t("update_need_perm")
	if reason.contains("attempts"):
		return Locale.t("update_failed_retry")
	if reason.contains("checksum"):
		return Locale.t("update_bad_file")
	return Locale.t("update_failed")


func _on_failed(reason: String) -> void:
	print("update failed: ", reason)
	# the bar holds where it actually stopped, never at a full 100
	if _total_bytes > 0:
		_bar.value = minf(_bar.value, 100.0 * float(_shown_bytes) / float(_total_bytes))
	_line2.text = _row2(true, false)   # no speed: the download is not going anywhere
	_line3.text = _short_reason(reason)
	_title.text = Locale.t("update_stopped")
	_place_cta()


func _input(event: InputEvent) -> void:
	if not _panel.visible or not (event is InputEventScreenTouch):
		return
	var t: InputEventScreenTouch = event
	if t.pressed and _panel.get_global_rect().has_point(t.position) and _bar.value >= 100.0:
		install_pressed.emit()
