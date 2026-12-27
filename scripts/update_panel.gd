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
var client: Node

var _shown_bytes: int = 0
var _total_bytes: int = 0
var _t0: int = 0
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
	_line3 = _mk(16, Color(1, 1, 1, 0.65))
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
	var h: float = 132.0
	_panel.size = Vector2(w, h)
	_panel.position = Vector2((vp.x - w) * 0.5, vp.y - h - 24.0)
	var pad: float = 18.0
	_title.position = Vector2(pad, 12)
	_title.size = Vector2(w - pad * 2, 26)
	_bar.position = Vector2(pad, 46)
	_bar.size = Vector2(w - pad * 2, 10)
	_line2.position = Vector2(pad, 62)
	_line2.size = Vector2(w - pad * 2, 24)
	_line3.position = Vector2(pad, 90)
	_line3.size = Vector2(w - pad * 2, 24)
	for l in [_title, _line2, _line3]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Locale.rtl() else HORIZONTAL_ALIGNMENT_LEFT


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


func _on_progress(done: int, total: int) -> void:
	_shown_bytes = done
	_total_bytes = total
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
		_start_bytes = done
	_bar.value = 100.0 * float(done) / maxf(1.0, float(total))
	var secs: float = maxf(0.001, float(Time.get_ticks_msec() - _t0) / 1000.0)
	var kbs: float = float(done - _start_bytes) / 1024.0 / secs
	_line2.text = "%d%%   %.0f / %.0f %s   %.0f %s" % [
		int(_bar.value), float(done) / 1048576.0, float(total) / 1048576.0,
		Locale.t("mb"), kbs, Locale.t("kb_s")]


func _on_ready(_path: String) -> void:
	_bar.value = 100.0
	_line2.text = "100%"
	_line3.text = Locale.t("update_install")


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
	_line3.text = _short_reason(reason)
	_title.text = Locale.t("update_stopped")


func _input(event: InputEvent) -> void:
	if not _panel.visible or not (event is InputEventScreenTouch):
		return
	var t: InputEventScreenTouch = event
	if t.pressed and _panel.get_global_rect().has_point(t.position) and _bar.value >= 100.0:
		install_pressed.emit()
