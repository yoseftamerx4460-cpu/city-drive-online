extends Node

## The money loop: take a run from the barman, drive the parcel to the drop,
## get paid, wait for the next one. State lives here, the numbers live in
## jobs_data.gd, and main owns the per-frame completion check and the save.
##
## Not gated by the story: the loop is takeable on a fresh save, so the game
## still has something to do after the last story stage.

const Data = preload("res://scripts/jobs_data.gd")

signal changed

var active: = false
## "run" takes a parcel to a door, "car" brings a marked car back to the bay
var kind: = "run"
var spot: = ""
var car_idx: = - 1
var car_pos: = Vector3.ZERO
## the marked car is his: the marker moves to the bay once he is driving
var taken: = false
var done_count: = 0
## wall clock, so a cooldown survives closing the app
var next_ready_at: = 0.0
var places_ref: Node3D = null
var city_ref: Node = null
var font: Font = null
var hud: Node = null

var _layer: CanvasLayer
var _panel: Panel
var _head: Label
var _body: Label
var _take: Button
var _no: Button

func _ready() -> void :
	_build_strip()
	Locale.changed.connect(_relabel)

func offers(id: String) -> bool:
	return id == Data.BARMAN or id == Data.LIFTMAN

func pay() -> int:
	return Data.CAR_PAY if kind == "car" else Data.PAY

func ready_now() -> bool:
	return Time.get_unix_time_from_system() >= next_ready_at

func spot_name() -> String:
	if places_ref == null or spot == "" or not places_ref.places.has(spot):
		return spot
	return Locale.t(String((places_ref.places[spot] as Dictionary).get("label", spot)))

func target_pos() -> Vector3:
	if places_ref == null:
		return Vector3(0, - 999, 0)
	if kind == "car":
		# first the car, then the pad he has to park it on
		return places_ref.pad_center() if taken else car_pos
	if spot == "":
		return Vector3(0, - 999, 0)
	return places_ref.drop_point(spot)

func objective_text(from: Vector3) -> String:
	var t: = target_pos()
	if t.y < - 900.0:
		return ""
	if kind == "car":
		if taken:
			return Locale.t("job_car_back") % int(from.distance_to(t))
		return Locale.t("job_car_take") % int(from.distance_to(t))
	return Locale.t("job_todo") % [spot_name(), int(from.distance_to(t))]

## Called every frame while a car job is live: once he is driving, the marker
## leaves the car and goes to the bay.
func set_taken(v: bool) -> void:
	# it latches: once he has had the car the marker belongs to the bay, even if
	# he steps out to open something
	if kind == "car" and v and not taken:
		taken = true
		changed.emit()

## The barman's side of the counter: offer the work, or say why not.
func offer(from_id: = "") -> void:
	if active:
		return
	if from_id != "":
		kind = "car" if from_id == Data.LIFTMAN else "run"
	if not ready_now():
		if hud != null and hud.has_method("show_text_toast"):
			hud.show_text_toast(Locale.t("job_not_yet"))
		return
	_relabel()
	_layer.visible = true

func accept() -> void:
	if active or not ready_now():
		_hide()
		return
	if kind == "car":
		if not _pick_car():
			_hide()
			return
	else:
		var pool: Array = Data.SPOTS.duplicate()
		pool.erase(spot)
		spot = String(pool[randi() % pool.size()])
	active = true
	_hide()
	changed.emit()

## A parked car near the bay that nobody has taken, marked for him to fetch.
func _pick_car() -> bool:
	if city_ref == null:
		return false
	var table: Array = city_ref.parked_table
	var centre: Vector3 = places_ref.pad_center() if places_ref != null else Vector3.ZERO
	var best: = - 1
	var bd: = Data.CAR_SEARCH_M
	for i in range(table.size()):
		var e: Dictionary = table[i]
		if bool(e.get("taken", false)):
			continue
		if not bool(e.get("enterable", true)):
			continue
		var d: float = (e["pos"] as Vector3).distance_to(centre)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return false
	car_idx = best
	car_pos = table[best]["pos"]
	taken = false
	return true

func decline() -> void:
	_hide()

## Called every frame from main while a job is live. Pays once.
func try_complete(p: Vector3, in_car: bool, kmh: = 0.0) -> bool:
	if not active:
		return false
	var t: = target_pos()
	if t.y < - 900.0:
		return false
	if kind == "car":
		# the car itself has to be on the pad and stopped, not the man
		if not in_car or taken == false:
			return false
		if kmh > Data.BAY_STOP_KMH:
			return false
		if places_ref != null and not places_ref.on_pad(p):
			return false
	else:
		var d: = Vector2(p.x - t.x, p.z - t.z).length()
		var r: = Data.DONE_RADIUS_CAR if in_car else Data.DONE_RADIUS_FOOT
		if d > r:
			return false
	active = false
	done_count += 1
	next_ready_at = Time.get_unix_time_from_system() + Data.COOLDOWN_SEC
	Story.money += pay()
	Story.money_changed.emit()
	changed.emit()
	return true

func serialize() -> Dictionary:
	return {"active": active, "kind": kind, "spot": spot, "car": car_idx, 
		"car_pos": [car_pos.x, car_pos.y, car_pos.z], "taken": taken, 
		"done": done_count, "next": next_ready_at}

func restore(d: Dictionary) -> void:
	if d.is_empty():
		return
	active = bool(d.get("active", false))
	kind = String(d.get("kind", "run"))
	car_idx = int(d.get("car", - 1))
	var cp = d.get("car_pos", null)
	if cp is Array and (cp as Array).size() >= 3:
		car_pos = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	taken = bool(d.get("taken", false))
	spot = String(d.get("spot", ""))
	done_count = int(d.get("done", 0))
	next_ready_at = float(d.get("next", 0.0))

func status() -> String:
	return "jobs active=%s kind=%s spot=%s car=%d taken=%s done=%d ready_in=%d money=%d" % [
		str(active), kind, spot, car_idx, str(taken), done_count, int(max(0.0, next_ready_at - Time.get_unix_time_from_system())), Story.money]

func _hide() -> void:
	if _layer != null:
		_layer.visible = false

func _relabel() -> void:
	if _panel == null:
		return
	var dir: = Control.TEXT_DIRECTION_RTL if Locale.rtl() else Control.TEXT_DIRECTION_LTR
	_head.text = Locale.t("job_car_head") if kind == "car" else Locale.t("job_offer_head")
	_body.text = (Locale.t("job_car_offer") % Data.CAR_PAY) if kind == "car" else (Locale.t("job_offer") % Data.PAY)
	_take.text = Locale.t("job_take")
	_no.text = Locale.t("job_no")
	for l in [_head, _body]:
		(l as Label).text_direction = dir
	for b in [_take, _no]:
		(b as Button).text_direction = dir

func _build_strip() -> void :
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	_panel = Panel.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.09, 0.94)
	sb.border_color = Color(0.95, 0.75, 0.2, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_left = 0.06
	_panel.anchor_right = 0.94
	_panel.anchor_top = 0.56
	_panel.anchor_bottom = 0.84
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0
	_layer.add_child(_panel)
	_head = Label.new()
	_head.anchor_left = 0.03
	_head.anchor_right = 0.97
	_head.anchor_top = 0.08
	_head.anchor_bottom = 0.08
	_head.offset_bottom = 30.0
	_head.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_head.add_theme_font_size_override("font_size", 22)
	if font != null:
		_head.add_theme_font_override("font", font)
	_panel.add_child(_head)
	_body = Label.new()
	_body.anchor_left = 0.03
	_body.anchor_right = 0.97
	_body.anchor_top = 0.30
	_body.anchor_bottom = 0.62
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92))
	_body.add_theme_font_size_override("font_size", 20)
	if font != null:
		_body.add_theme_font_override("font", font)
	_panel.add_child(_body)
	_take = _button(0.03, 0.52, Color(0.95, 0.75, 0.2), Color(0.12, 0.09, 0.02))
	_no = _button(0.53, 0.52, Color(0.35, 0.35, 0.40), Color(0.95, 0.95, 0.95))
	_take.pressed.connect(accept)
	_no.pressed.connect(decline)
	_relabel()

func _button(left: float, top: float, bg: Color, fg: Color) -> Button:
	var b: = Button.new()
	b.anchor_left = left
	b.anchor_right = left + 0.44
	b.anchor_top = top
	b.anchor_bottom = top
	b.offset_bottom = 64.0
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_font_size_override("font_size", 20)
	if font != null:
		b.add_theme_font_override("font", font)
	_panel.add_child(b)
	return b
