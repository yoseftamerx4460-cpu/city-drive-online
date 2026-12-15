extends CanvasLayer



var mode: = "foot"
var in_car: = false
var steer: = 0.0
var throttle: = 0.0
var handbrake: = false
var _exit_can: = true
## The exit button dims above 8 km/h. Speed changes every frame, so repaint only
## when the button's state actually flips, not on every frame.
var car_speed: = 0.0 :
	set(v):
		car_speed = v
		var can: = v < 8.0
		if can != _exit_can:
			_exit_can = can
			if _ctrl != null:
				_ctrl.queue_redraw()
var move_vec: = Vector2.ZERO
var run_held: = false
var jump_tapped: = false
var ui_enabled: = true

var _interact_available: = false
var _interact_tapped: = false
var _touches: = {}
var _ctrl: Control
var _font: Font
var _gas: = Vector2.ZERO
var _brake: = Vector2.ZERO
var _hand: = Vector2.ZERO
var _steer_rect: = Rect2()
var _exit: = Vector2.ZERO
var _fgas: = Vector2.ZERO
var _fbrake: = Vector2.ZERO
var _fhand: = Vector2.ZERO
var _stick_center: = Vector2.ZERO
var _stick_radius: = 96.0
var _stick_origin: = Vector2.ZERO
var _gas_r: = 74.0
var _brake_r: = 60.0
var _hand_r: = 48.0
var _steer_idx: = -1
var _look_idx: = -1
var _look_last: = Vector2.ZERO
var look_delta: = Vector2.ZERO
var look_px: = Vector2.ZERO
var dbg_down: = 0
var dbg_up: = 0
const STICK_DEADZONE: = 0.10
const STICK_MIN: = 0.34
const LOOK_STEP_CAP: = 90.0

func _ready() -> void :
	layer = 4
	_define_actions()
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_ctrl = Control.new()
	_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctrl.draw.connect(_draw_ui)
	add_child(_ctrl)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _define_actions() -> void :
	var defs: = {
		"accelerate": [KEY_W, KEY_UP], 
		"brake": [KEY_S, KEY_DOWN], 
		"steer_left": [KEY_A, KEY_LEFT], 
		"steer_right": [KEY_D, KEY_RIGHT], 
		"handbrake": [KEY_SPACE], 
		"sprint": [KEY_SHIFT], 
		"interact": [KEY_E], 
		"jump": [KEY_SPACE], 
	}
	for action in defs.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in defs[action]:
			var ev: = InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

func _layout() -> void :
	var s: = get_viewport().get_visible_rect().size
	# buttons live in a tight cluster in the bottom right corner so the rest of
	# the right half of the screen is free for the look drag
	# walking set: unchanged from before, so his foot controls do not move
	_fgas = Vector2(s.x - 84.0, s.y - 84.0)
	_fbrake = Vector2(s.x - 200.0, s.y - 84.0)
	_fhand = Vector2(s.x - 306.0, s.y - 84.0)
	_gas = Vector2(s.x - 88.0, s.y - 92.0)
	_brake = Vector2(s.x - 238.0, s.y - 84.0)
	_hand = Vector2(s.x - 120.0, s.y - 232.0)
	_steer_rect = Rect2(50.0, s.y - 230.0, 360.0, 200.0)
	_stick_center = Vector2(190.0, s.y - 165.0)
	_stick_origin = _stick_center
	_exit = Vector2(s.x - 268.0, s.y - 232.0)
	_ctrl.queue_redraw()

## The free strip along the bottom of the screen between the stick on the left
## and the buttons on the right, in canvas pixels, measured from where those
## controls are actually drawn. A subtitle panel belongs in here: it hugs the
## bottom edge and covers neither hand.
func subtitle_rect() -> Rect2:
	var s: = get_viewport().get_visible_rect().size
	var left: float = _steer_rect.position.x + _steer_rect.size.x + 12.0
	var right: float = s.x - 382.0
	var w: float = maxf(300.0, right - left)
	return Rect2(left, s.y - 200.0, w, 190.0)

func _input(event: InputEvent) -> void :
	if not ui_enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var zone: = _zone_at(event.position)
			_touches[event.index] = {"zone": zone, "pos": event.position, "start": event.position}
			dbg_down += 1
			if zone == "look" and _look_idx < 0:
				_look_idx = event.index
				_look_last = event.position
			if zone == "hand" and mode == "foot":
				_interact_tapped = true
			if zone == "exit" and mode == "drive":
				_interact_tapped = true
			if zone == "brake" and mode == "foot":
				jump_tapped = true
			if zone == "steer" and mode == "foot" and _steer_idx < 0:
				_steer_idx = event.index
				_stick_origin = event.position
		else:
			dbg_up += 1
			_touches.erase(event.index)
			if event.index == _look_idx:
				_look_idx = -1
			if event.index == _steer_idx:
				_steer_idx = -1
				_stick_origin = _stick_center
		_update()
	elif event is InputEventScreenDrag:
		if event.index == _look_idx:
			var step: Vector2 = (event as InputEventScreenDrag).position - _look_last
			_look_last = event.position
			look_delta += step.limit_length(LOOK_STEP_CAP)
			look_px += step
		if _touches.has(event.index):
			var t = _touches[event.index]
			t["pos"] = event.position
			t["zone"] = _zone_at(event.position) if mode == "drive" else t["zone"]
			_touches[event.index] = t
			_update()

func _zone_at(p: Vector2) -> String:
	var drive: = mode == "drive"
	var gp: = _gas if drive else _fgas
	var bp: = _brake if drive else _fbrake
	var hp: = _hand if drive else _fhand
	var gr: = (_gas_r if drive else 54.0) + 8.0
	var br: = (_brake_r if drive else 44.0) + 8.0
	var hr: = (_hand_r if drive else 40.0) + 8.0
	if p.distance_to(gp) < gr:
		return "gas"
	if p.distance_to(bp) < br:
		return "brake"
	if (drive or _interact_available) and p.distance_to(hp) < hr:
		return "hand"
	if mode == "drive" and p.distance_to(_exit) < 54.0:
		return "exit"
	# In the car only the bar he can see steers. The rest of the screen turns the
	# camera, the same as it does on foot, so the whole left half is not dead for
	# looking around.
	if mode == "drive":
		return "steer" if _steer_rect.has_point(p) else "look"
	if p.x < get_viewport().get_visible_rect().size.x * 0.5:
		return "steer"
	return "look"

## Switching mode has to repaint: the panel draws a different set of controls for
## walking and for driving, and without this the frame after getting in the car
## still showed the walking pad.
func set_mode(m: String) -> void :
	if mode == m:
		return
	mode = m
	_touches = {}
	_look_idx = -1
	_steer_idx = -1
	steer = 0.0
	throttle = 0.0
	handbrake = false
	run_held = false
	move_vec = Vector2.ZERO
	_stick_origin = _stick_center
	_ctrl.queue_redraw()

func take_look() -> Vector2:
	var d: = look_delta
	look_delta = Vector2.ZERO
	return d

func _process(_delta: float) -> void :
	# while a thumb is down the stick is recomputed every frame, so movement
	# never depends on how often the platform happens to send drag events
	if _steer_idx >= 0 and _touches.has(_steer_idx):
		_update()

func set_interact_available(available: bool) -> void:
	if _interact_available == available:
		return
	_interact_available = available
	if not available and mode == "foot":
		_interact_tapped = false
	_ctrl.queue_redraw()

func consume_interact() -> bool:
	var v: = _interact_tapped
	_interact_tapped = false
	return v

func _update() -> void :
	steer = 0.0
	throttle = 0.0
	handbrake = false
	run_held = false
	move_vec = Vector2.ZERO
	for idx in _touches.keys():
		var t = _touches[idx]
		match String(t["zone"]):
			"gas":
				if mode == "drive":
					throttle = 1.0
				else:
					run_held = true
			"brake":
				if mode == "drive":
					throttle = -1.0
			"hand":
				if mode == "drive":
					handbrake = true
			"steer":
				if mode == "drive":
					var cx: = _steer_rect.position.x + _steer_rect.size.x * 0.5
					steer = clamp((float(t["pos"].x) - cx) / (_steer_rect.size.x * 0.5), -1.0, 1.0)
				else:
					var raw: Vector2 = (t["pos"] - _stick_origin) / _stick_radius
					var mag: float = raw.length()
					if mag > 1.0:
						raw = raw.normalized()
						mag = 1.0
					if mag <= STICK_DEADZONE:
						move_vec = Vector2.ZERO
					else:
						var t01: float = clampf((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
						var out: float = maxf(STICK_MIN, pow(t01, 0.65))
						move_vec = raw.normalized() * out
						move_vec = Vector2(move_vec.x, - move_vec.y)
	_ctrl.queue_redraw()

func _btn(at: Vector2, r: float, fill: Color, ring: Color) -> void :
	_ctrl.draw_circle(at, r + 4.0, Color(0.0, 0.0, 0.0, 0.34))
	_ctrl.draw_circle(at, r, fill)
	_ctrl.draw_arc(at, r, 0, TAU, 40, ring, 3.5)

func _label(text: String, at: Vector2, size: int, col: Color) -> void :
	if _font == null:
		return
	var w: = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_ctrl.draw_string(_font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_ui() -> void :
	if not ui_enabled:
		return
	var white: = Color(1, 1, 1, 0.55)
	if mode == "drive":
		var r: = _steer_rect
		_ctrl.draw_rect(Rect2(r.position - Vector2(4, 4), r.size + Vector2(8, 8)), Color(0.0, 0.0, 0.0, 0.30), true)
		_ctrl.draw_rect(r, Color(1, 1, 1, 0.10), true)
		_ctrl.draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), Color(1, 1, 1, 0.25), true)
		_ctrl.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3.0), Vector2(r.size.x, 3.0)), Color(1, 1, 1, 0.25), true)
		var knob_at: = Vector2(r.position.x + r.size.x * 0.5 + steer * r.size.x * 0.5, r.position.y + r.size.y * 0.5)
		_ctrl.draw_circle(knob_at, 50.0, Color(0.0, 0.0, 0.0, 0.30))
		_ctrl.draw_circle(knob_at, 44.0, Color(0.85, 0.90, 1.0, 0.55))
		_ctrl.draw_arc(knob_at, 44.0, 0, TAU, 32, Color(1, 1, 1, 0.95), 4.0)
		# Driving controls, not the walking pad relabelled: a pedal for gas, a
		# stop block for the brake, a park ring for the handbrake, each drawn with
		# its own shape so it reads as a car control at a glance.
		_btn(_gas, _gas_r, Color(0.10, 0.45, 0.22, 0.50), Color(0.45, 1.0, 0.6, 0.95))
		var pedal: = Rect2(_gas + Vector2(-18.0, -44.0), Vector2(36.0, 40.0))
		_ctrl.draw_rect(pedal, Color(0.45, 1.0, 0.6, 0.92), true)
		_ctrl.draw_rect(Rect2(pedal.position + Vector2(4.0, 9.0), Vector2(28.0, 4.0)), Color(0.04, 0.18, 0.09, 0.9), true)
		_ctrl.draw_rect(Rect2(pedal.position + Vector2(4.0, 20.0), Vector2(28.0, 4.0)), Color(0.04, 0.18, 0.09, 0.9), true)
		_label(Locale.t("btn_gas"), _gas + Vector2(0.0, 44.0), 24, white)
		_btn(_brake, _brake_r, Color(0.45, 0.10, 0.10, 0.48), Color(1.0, 0.5, 0.5, 0.95))
		_ctrl.draw_rect(Rect2(_brake + Vector2(-16.0, -40.0), Vector2(32.0, 32.0)), Color(1.0, 0.55, 0.55, 0.92), true)
		_label(Locale.t("btn_brake"), _brake + Vector2(0.0, 38.0), 22, white)
		_btn(_hand, _hand_r, Color(0.42, 0.34, 0.06, 0.55), Color(1.0, 0.9, 0.4, 0.9))
		_ctrl.draw_arc(_hand + Vector2(0.0, -10.0), 13.0, 0, TAU, 24, Color(1.0, 0.92, 0.45, 0.95), 5.0)
		_ctrl.draw_line(_hand + Vector2(0.0, -10.0), _hand + Vector2(0.0, 10.0), Color(1.0, 0.92, 0.45, 0.95), 5.0)
		_label(Locale.t("btn_hand"), _hand + Vector2(0.0, 30.0), 18, white)
		# leaving the car is only allowed under 8 km/h. Say so on the button
		# instead of leaving it looking dead when he presses it at speed.
		var can_exit: = car_speed < 8.0
		_btn(_exit, 46.0, Color(0.42, 0.34, 0.06, 0.55 if can_exit else 0.18), Color(1.0, 0.9, 0.4, 0.9 if can_exit else 0.30))
		_label(Locale.t("btn_exit"), _exit, 20, white if can_exit else Color(1, 1, 1, 0.30))
		if not can_exit:
			_label("٨ كم/س", _exit + Vector2(0.0, 64.0), 15, Color(1.0, 0.9, 0.5, 0.75))
	else:

		var base: Vector2 = _stick_origin if _touches.size() > 0 else _stick_center
		_ctrl.draw_circle(base, _stick_radius + 4.0, Color(0.0, 0.0, 0.0, 0.30))
		_ctrl.draw_circle(base, _stick_radius, Color(1, 1, 1, 0.10))
		_ctrl.draw_arc(base, _stick_radius, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0)
		var knob: = base + Vector2(move_vec.x, - move_vec.y) * _stick_radius * 0.7
		_ctrl.draw_circle(knob, 46.0, Color(0.0, 0.0, 0.0, 0.30))
		_ctrl.draw_circle(knob, 40.0, Color(1, 1, 1, 0.45))
		_ctrl.draw_arc(knob, 40.0, 0, TAU, 32, Color(1, 1, 1, 0.9), 3.5)

		_btn(_fgas, 54.0, Color(0.10, 0.45, 0.22, 0.62 if run_held else 0.45), Color(0.45, 1.0, 0.6, 0.95))
		_label(Locale.t("btn_run"), _fgas, 26, white)

		_btn(_fbrake, 44.0, Color(0.14, 0.30, 0.55, 0.55), Color(0.55, 0.75, 1.0, 0.95))
		_label(Locale.t("btn_jump"), _fbrake, 22, white)

		if _interact_available:
			_btn(_fhand, 40.0, Color(0.45, 0.34, 0.06, 0.55), Color(1.0, 0.9, 0.4, 0.95))
			_label(Locale.t("btn_enter"), _fhand, 20, white)
