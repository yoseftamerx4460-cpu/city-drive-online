extends CanvasLayer

## Login or create an account, then pick a character. Runs the same way the mode
## screen does: show_now(), then a signal when the player is done or backs out.

signal closed(ok: bool)

const BG: Color = Color(0.07, 0.07, 0.09, 1.0)
const PANEL: Color = Color(0.13, 0.13, 0.16, 1.0)
const EDGE: Color = Color(0.30, 0.30, 0.36, 1.0)
const INK: Color = Color(0.94, 0.94, 0.96, 1.0)
const DIM: Color = Color(0.62, 0.63, 0.70, 1.0)
const ACCENT: Color = Color(0.98, 0.72, 0.20, 1.0)
const BAD: Color = Color(0.98, 0.42, 0.38, 1.0)

## The jackets the game already draws, one per character slot.
const CHARACTERS: Array = [
	{"slug": "red", "label": "أحمر", "col": Color(0.72, 0.22, 0.20)},
	{"slug": "blue", "label": "أزرق", "col": Color(0.20, 0.34, 0.70)},
	{"slug": "green", "label": "أخضر", "col": Color(0.20, 0.52, 0.34)},
	{"slug": "black", "label": "أسود", "col": Color(0.16, 0.16, 0.18)},
]

var net: Node
var _font: Font
var _user: LineEdit
var _pass: LineEdit
var _msg: Label
var _title: Label
var _busy: bool = false
var _chars: HBoxContainer
var _pick: int = 0
var _chosen: bool = false
var _box: VBoxContainer
var _retry: Button
var _row: HBoxContainer
var _what: String = ""
var _wait_t: float = 0.0
var _deadline_ms: int = 0
## Which request the busy line belongs to. A token check and a form submit can be
## in flight in the same breath, and the older one's callback used to clear the
## busy flag and write its own message under the newer one, which is how a login
## could end with no message at all. Every request takes a number; a reply that
## does not carry the current number is ignored.
var _req_id: int = 0
## How long the screen will wait before it gives up on its own. The request has a
## 30 s timeout of its own, but Godot's HTTPRequest timeout does not cover DNS, so
## a stalled lookup left this screen spinning with no way out and no message.
const WAIT_LIMIT_MS: int = 20000

func _ready() -> void :
	# above the HUD (6) and the mode screen (19): a full-screen form, not an overlay
	layer = 20
	visible = false
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var root: = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg: = ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box: = VBoxContainer.new()
	_box = box
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	_title = _label(box, "حسابك في سيتي درايف", 30, INK)
	_user = _field(box, "اسم المستخدم")
	_pass = _field(box, "كلمة السر")
	_pass.secret = true
	_msg = _label(box, "", 18, DIM)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row: = HBoxContainer.new()
	_row = row
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	# Arabic reads right to left: the primary action sits rightmost
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	box.add_child(row)
	_button(row, "دخول", ACCENT, func() -> void : _go("login"))
	_button(row, "حساب جديد", PANEL, func() -> void : _go("signup"))
	_button(row, "رجوع", PANEL, func() -> void : _back())
	# shown only when a request has really failed: the same action, one press away
	_retry = _button(box, "جرّب تاني", ACCENT, func() -> void : _retry_now())
	_retry.visible = false
	_chars = HBoxContainer.new()
	_chars.add_theme_constant_override("separation", 10)
	_chars.alignment = BoxContainer.ALIGNMENT_CENTER
	_chars.visible = false
	box.add_child(_chars)
	_layout()
	get_viewport().size_changed.connect(_layout)

## The form is the first thing he has to fill in, so it is centred on whatever
## the screen actually is and never wider than it. A fixed position works on one
## resolution and clips on the next, which is how it shipped to his phone.
func _layout() -> void :
	if _box == null:
		return
	var vp: = get_viewport().get_visible_rect().size
	var w: = minf(520.0, maxf(260.0, vp.x - 48.0))
	_box.custom_minimum_size = Vector2(w, 0)
	var h: = _box.get_combined_minimum_size().y
	if h <= 1.0:
		h = 380.0
	_box.size = Vector2(w, h)
	_box.position = Vector2((vp.x - w) * 0.5, maxf(16.0, (vp.y - h) * 0.5))

func show_now() -> void :
	visible = true
	_busy = false
	_chosen = false
	_chars.visible = false
	_title.text = "حسابك في سيتي درايف"
	_msg.text = ""
	_busy = false
	_user.visible = true
	_pass.visible = true
	_row.visible = true
	_retry.visible = false
	_pass.text = ""
	if net != null and net.signed_in():
		_user.text = net.username
		_whoami()
	else:
		_user.text = ""
		_user.grab_focus()

func _label(parent: Node, text: String, size: int, col: Color) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _field(parent: Node, hint: String) -> LineEdit:
	var f: = LineEdit.new()
	f.placeholder_text = hint
	f.add_theme_font_override("font", _font)
	f.custom_minimum_size = Vector2(0, 54)
	f.add_theme_font_size_override("font_size", 22)
	f.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# one border for both fields, whether or not it has focus
	var box_n: = StyleBoxFlat.new()
	box_n.bg_color = Color(0.10, 0.11, 0.13)
	box_n.border_color = EDGE
	box_n.set_border_width_all(1)
	box_n.corner_radius_top_left = 6
	box_n.corner_radius_top_right = 6
	box_n.corner_radius_bottom_left = 6
	box_n.corner_radius_bottom_right = 6
	f.add_theme_stylebox_override("normal", box_n)
	f.add_theme_stylebox_override("focus", box_n)
	f.add_theme_stylebox_override("read_only", box_n)
	# an empty field shows no caret: it would otherwise draw through the placeholder
	f.caret_blink = false
	f.add_theme_color_override("caret_color", Color(1, 1, 1, 0))
	f.text_changed.connect(func(tx: String) -> void :
		f.add_theme_color_override("caret_color", Color(1, 1, 1, 0.9) if not tx.is_empty() else Color(1, 1, 1, 0)))
	parent.add_child(f)
	return f

func _button(parent: Node, text: String, col: Color, cb: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.add_theme_font_override("font", _font)
	b.custom_minimum_size = Vector2(96, 56)
	b.add_theme_font_size_override("font_size", 22)
	var sb: = StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", sb)
	var hv: StyleBoxFlat = sb.duplicate()
	hv.bg_color = col.lightened(0.12)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08) if col == ACCENT else INK)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _go(what: String) -> void :
	if net == null:
		return
	# busy with a form submit means a second tap, which is ignored. Busy with the
	# token check is not: he typed his name and pressed the button, so his submit
	# takes the screen from the check instead of doing nothing at all.
	if _busy and _what != "":
		return
	var u: String = _user.text.strip_edges()
	var p: String = _pass.text
	if u.length() < 4:
		_msg.text = "الاسم لازم ٤ حروف على الأقل."
		_msg.add_theme_color_override("font_color", BAD)
		return
	if p.length() < 6:
		_msg.text = "كلمة السر لازم ٦ حروف على الأقل."
		_msg.add_theme_color_override("font_color", BAD)
		return
	_busy = true
	_what = what
	_wait_t = 0.0
	_deadline_ms = Time.get_ticks_msec() + WAIT_LIMIT_MS
	_retry.visible = false
	_msg.add_theme_color_override("font_color", DIM)
	_msg.text = "بنتصل بالسيرفر"
	# submitting the form is a decision: drop whatever check was still out and let
	# this request own the screen
	_req_id += 1
	var mine: int = _req_id
	if net != null:
		net.cancel()
	var cb: Callable = func(r: Dictionary) -> void : _if_current(mine, r, what)
	if what == "login":
		net.login(u, p, cb)
	else:
		net.signup(u, p, cb)

## While a request is out the line keeps moving, so a slow reply never looks like
## a dead screen. It stops the moment the reply lands.
func _process(delta: float) -> void :
	if not _busy:
		return
	_wait_t += delta
	# the deadline is wall clock, not delta: delta is clamped by the physics step
	# cap, so on a slow frame twenty seconds of delta can take a minute of real time
	if _deadline_ms > 0 and Time.get_ticks_msec() >= _deadline_ms:
		_busy = false
		if net != null:
			net.cancel()
		_msg.text = "السيرفر مبيردش. اتأكد من النت وجرّب تاني."
		_msg.add_theme_color_override("font_color", BAD)
		_retry.visible = true
		return
	var n: int = int(_wait_t * 2.0) % 4
	_msg.text = "بنتصل بالسيرفر" + ".".repeat(n)

func _retry_now() -> void :
	if _busy:
		return
	_retry.visible = false
	# a failed token check is not a form submit: it repeats the check, and never
	# asks for a password he does not have to type again
	if _what == "":
		_whoami()
		return
	_go(_what)

func _whoami() -> void :
	if net == null:
		return
	_what = ""
	_busy = true
	_wait_t = 0.0
	_deadline_ms = Time.get_ticks_msec() + WAIT_LIMIT_MS
	_req_id += 1
	var mine: int = _req_id
	_msg.text = "بنتأكد من الحساب..."
	net.me(func(r: Dictionary) -> void :
		if mine != _req_id:
			return
		if bool(r.get("ok", false)):
			_answered(r, "login")
			return
		_busy = false
		# a reply that never arrived is not a refusal: the token stays and he can
		# press again. Only the server saying the account is closed wipes it.
		if int(r.get("code", 0)) == 0:
			_msg.text = "مفيش رد من السيرفر. جرّب تاني."
			_msg.add_theme_color_override("font_color", BAD)
			_retry.visible = true
			return
		net.forget()
		_msg.text = "الحساب مش مفتوح. دخل تاني."
		_msg.add_theme_color_override("font_color", DIM)
		_retry.visible = true)

## Only the newest request may speak. A stale reply is dropped on the floor.
func _if_current(mine: int, r: Dictionary, what: String) -> void :
	if mine != _req_id:
		return
	_answered(r, what)

func _answered(r: Dictionary, what: String) -> void :
	_busy = false
	if not bool(r.get("ok", false)):
		_msg.text = str(r.get("error", "حصلت مشكلة. جرّب تاني."))
		_msg.add_theme_color_override("font_color", BAD)
		_retry.visible = true
		return
	_pass.text = ""
	_msg.add_theme_color_override("font_color", DIM)
	_msg.text = "أهلاً " + net.username
	if net.character != "":
		_enter()
		return
	_ask_character(what)

func _ask_character(what: String) -> void :
	_title.text = "اختار شخصيتك"
	# the account form is done with: it leaves the screen instead of sitting
	# underneath the character step, where it reads as a screen that never closed
	_user.visible = false
	_pass.visible = false
	_row.visible = false
	_retry.visible = false
	_chars.visible = true
	for c in _chars.get_children():
		c.queue_free()
	for i in CHARACTERS.size():
		var c: Dictionary = CHARACTERS[i]
		var b: = Button.new()
		b.custom_minimum_size = Vector2(84, 84)
		var sb: = StyleBoxFlat.new()
		sb.bg_color = c["col"]
		sb.corner_radius_top_left = 10
		sb.corner_radius_top_right = 10
		sb.corner_radius_bottom_left = 10
		sb.corner_radius_bottom_right = 10
		sb.border_color = ACCENT if i == _pick else EDGE
		sb.set_border_width_all(3 if i == _pick else 1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		var idx: int = i
		b.pressed.connect(func() -> void :
			_pick = idx
			_ask_character(what))
		_chars.add_child(b)
	# the row is rebuilt from scratch on every pick, so تمام is added every time:
	# guarding it with a flag left the player with no way to confirm after choosing
	_chosen = true
	_button(_chars, "تمام", ACCENT, func() -> void : _commit_character(what))
	_layout()

func _commit_character(what: String) -> void :
	if _busy or net == null:
		return
	_busy = true
	_msg.text = "بنحفظ شخصيتك..."
	var slug: String = String(CHARACTERS[_pick]["slug"])
	net.set_character(slug, func(r: Dictionary) -> void :
		_busy = false
		if not bool(r.get("ok", false)):
			_msg.text = str(r.get("error", "مش قادر أحفظ الشخصية."))
			_msg.add_theme_color_override("font_color", BAD)
			return
		_enter())

func _enter() -> void :
	visible = false
	closed.emit(true)

func _back() -> void :
	visible = false
	closed.emit(false)
