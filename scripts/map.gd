extends CanvasLayer
# Light cartographic minimap, built to /downloads/citygame/docs/MINIMAP.md.
# The base image is baked once from the city's own block grid, district map and
# water; everything else is drawn per frame on top. Heading is always up, the
# visible range grows with speed, and nothing but map, dots and the arrow is
# drawn in the corner box.

var city: Node3D
var player: Node3D
var places: Node3D
var full: = false

var _c: Control
var _font: Font
var _tex: ImageTexture
var _tex_ppm: = 0.0
var _redraw_in: = 0.0
var _last_pos: = Vector3(1000000000.0, 0, 0)
var _yaw: = 0.0
var _rng: = RANGE_REST
var _drawn_yaw: = 999.0
var _drawn_rng: = 0.0

const MINI: = Vector2(210, 210)
const RANGE_REST: = 180.0
const RANGE_TOP: = 420.0
const SPEED_TOP: = 45.0
const TEX_SIZE: = 1024
const COVER: = 1.45

const C_LAND: = Color("#EDE6D8")
const C_ARROW: = Color("#1E7A3C")
const C_SALE: = Color("#F2B01E")
const C_OWNED: = Color("#3FBF6A")
const C_WEAPONS: = Color("#8C6BC0")
const C_FOOD: = Color("#E05A3C")
const C_SHOWROOM: = Color("#E0A020")
const C_CLOTHES: = Color("#4FA98C")
const C_GOAL: = Color("#F2B01E")
const C_INK: = Color("#2B2B28")

func _ready() -> void :
	layer = 5
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_c = Control.new()
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	_c.clip_contents = true
	_c.draw.connect(_draw_map)
	_c.gui_input.connect(_on_gui)
	add_child(_c)
	_place()
	get_viewport().size_changed.connect(_place)

func _place() -> void :
	var s: = get_viewport().get_visible_rect().size
	if full:
		var side: float = min(s.x, s.y) - 60.0
		_c.size = Vector2(side, side)
		_c.position = (s - _c.size) * 0.5
	else:
		_c.size = MINI
		_c.position = Vector2(s.x - MINI.x - 22.0, 88.0)
	_c.queue_redraw()

func _on_gui(e: InputEvent) -> void :
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		full = not full
		_place()

func _process(d: float) -> void :
	visible = player != null and not places.inside()
	if not visible:
		return

	var car: Node3D = player.car if "car" in player and player.car != null else null
	var yaw: float = player.rotation.y
	var sp: = 0.0
	if "in_car" in player and player.in_car and car != null:
		yaw = car.rotation.y
		if "velocity" in car:
			sp = (car.velocity as Vector3).length()
	elif "velocity" in player:
		sp = (player.velocity as Vector3).length()

	_yaw = lerp_angle(_yaw, yaw, 1.0 - exp( - d / 0.12))
	_rng = lerp(_rng, lerpf(RANGE_REST, RANGE_TOP, clampf(sp / SPEED_TOP, 0.0, 1.0)), 1.0 - exp( - d / 0.25))

	var moved: bool = player.global_position.distance_to(_last_pos) > 2.0
	var turning: bool = absf(wrapf(_yaw - _drawn_yaw, - PI, PI)) > 0.012 or absf(_rng - _drawn_rng) > 0.6
	_redraw_in -= d
	if _redraw_in <= 0.0 or moved or turning:
		_redraw_in = 0.1
		_last_pos = player.global_position
		_c.queue_redraw()

func _ensure_texture() -> void :
	if _tex != null or city == null:
		return
	var img: = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	_tex_ppm = TEX_SIZE / city.map_span()
	city.paint_map(img, TEX_SIZE)
	_tex = ImageTexture.create_from_image(img)

func _tex_rect(center: Vector3, range_m: float) -> Rect2:
	var w: = range_m * 2.0 * _tex_ppm
	var org: Vector2 = city.map_origin()
	var cx: float = (center.x + org.x) * _tex_ppm
	var cz: float = (center.z + org.y) * _tex_ppm
	return Rect2(cx - w * 0.5, cz - w * 0.5, w, w)

func _w2m(p: Vector3, center: Vector3, scale: float, half: Vector2) -> Vector2:
	return half + Vector2(p.x - center.x, p.z - center.z) * scale

func _rot(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))

func _full_xy(p: Vector3, scale: float) -> Vector2:
	var org: Vector2 = city.map_origin()
	return Vector2((p.x + org.x) * scale, (p.z + org.y) * scale)

func _place_kind(id: String) -> Color:
	match id:
		"shop":
			return C_WEAPONS
		"cafe":
			return C_FOOD
		"garage":
			return C_CLOTHES
		"showroom":
			return C_SHOWROOM
	return C_INK

func _draw_map() -> void :
	if player == null or city == null:
		return
	_ensure_texture()
	var sz: = _c.size
	_drawn_yaw = _yaw
	_drawn_rng = _rng
	if full:
		_draw_full(sz)
	else:
		_draw_mini(sz)

func _draw_mini(sz: Vector2) -> void :
	var half: = sz * 0.5
	var center: = player.global_position
	var scale: float = sz.x / (2.0 * _rng)
	var org: Vector2 = city.map_origin()
	var cx: float = (center.x + org.x) * _tex_ppm
	var cz: float = (center.z + org.y) * _tex_ppm
	var sh: float = _rng * COVER * _tex_ppm

	_c.draw_rect(Rect2(Vector2.ZERO, sz), C_LAND, true)
	_c.draw_set_transform(half, _yaw, Vector2.ONE)
	if _tex != null:
		_c.draw_texture_rect_region(_tex, Rect2( - half * COVER, sz * COVER), Rect2(cx - sh, cz - sh, sh * 2.0, sh * 2.0))

	if places.props_owner != null:
		for d in places.props_owner.defs:
			var owned: bool = places.props_owner.owned.get(String(d["id"]), false)
			var pm: = (d["pos"] as Vector3)
			_c.draw_circle(Vector2(pm.x - center.x, pm.z - center.z) * scale, 3.0, C_OWNED if owned else C_SALE)

	for id in places.places.keys():
		var p: Vector3 = places.places[id]["ext_door"]
		var m: = Vector2(p.x - center.x, p.z - center.z) * scale
		_c.draw_circle(m, 3.8, Color(1, 1, 1, 0.95))
		_c.draw_circle(m, 2.7, _place_kind(String(id)))
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var mw: Vector3 = places.marker_world()
	if mw.y > - 900.0:
		var mp: = half + _rot(Vector2(mw.x - center.x, mw.z - center.z) * scale, _yaw)
		mp = mp.clamp(Vector2(7, 7), sz - Vector2(7, 7))
		_c.draw_circle(mp, 6.5, Color(1, 1, 1, 0.95))
		_c.draw_circle(mp, 4.6, C_GOAL)

	var car2: Node3D = player.car if "car" in player and player.car != null else null
	if car2 != null and not ("in_car" in player and player.in_car):
		var cp: = half + _rot(Vector2(car2.global_position.x - center.x, car2.global_position.z - center.z) * scale, _yaw)
		if cp.x > 4.0 and cp.y > 4.0 and cp.x < sz.x - 4.0 and cp.y < sz.y - 4.0:
			_c.draw_rect(Rect2(cp - Vector2(3, 3), Vector2(6, 6)), Color(0.78, 0.16, 0.14), true)

	var tip: = 9.0
	_c.draw_colored_polygon(PackedVector2Array([
		half + Vector2(0, - tip), 
		half + Vector2( - tip * 0.62, tip * 0.72), 
		half + Vector2(0, tip * 0.34), 
		half + Vector2(tip * 0.62, tip * 0.72)]), C_ARROW)

	if _font != null:
		var nr: float = min(half.x, half.y) - 13.0
		var np: = half + _rot(Vector2(0, - 1), _yaw) * nr
		_c.draw_circle(np, 9.0, Color(1, 1, 1, 0.92))
		_c.draw_string(_font, np + Vector2( - 5.0, 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, - 1, 13, C_INK)

	_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.18, 0.18, 0.17, 0.9), false, 2.0)

func _draw_full(sz: Vector2) -> void :
	_c.draw_rect(Rect2(Vector2.ZERO, sz), C_LAND, true)
	var scale: float = sz.x / city.map_span()
	if _tex != null:
		_c.draw_texture_rect(_tex, Rect2(Vector2.ZERO, sz), false)

	if places.props_owner != null:
		for d in places.props_owner.defs:
			var owned: bool = places.props_owner.owned.get(String(d["id"]), false)
			var pm: = _full_xy(d["pos"] as Vector3, scale)
			_c.draw_circle(pm, 5.5, Color(1, 1, 1, 0.9))
			_c.draw_circle(pm, 4.0, C_OWNED if owned else C_SALE)

	for id in places.places.keys():
		var p: Vector3 = places.places[id]["ext_door"]
		var m: = _full_xy(p, scale)
		_c.draw_circle(m, 6.5, Color(1, 1, 1, 0.95))
		_c.draw_circle(m, 4.6, _place_kind(String(id)))

	var mw: Vector3 = places.marker_world()
	if mw.y > - 900.0:
		var gm: = _full_xy(mw, scale)
		_c.draw_circle(gm, 8.0, Color(1, 1, 1, 0.95))
		_c.draw_circle(gm, 5.8, C_GOAL)

	if _font != null:
		for d in city.district_label_points():
			var dp: = _full_xy(Vector3((d["p"] as Vector2).x, 0, (d["p"] as Vector2).y), scale)
			var nm: = Locale.t(String(d["key"]))
			var nw: = _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, - 1, 19).x
			_c.draw_rect(Rect2(dp - Vector2(nw * 0.5 + 8.0, 14.0), Vector2(nw + 16.0, 24.0)), Color(0.96, 0.94, 0.89, 0.94), true)
			_c.draw_string(_font, dp + Vector2( - nw * 0.5, 5.0), nm, HORIZONTAL_ALIGNMENT_LEFT, - 1, 19, C_INK)

	if _font != null:
		var rows: int = places.places.size() + 3
		var pw: = 186.0
		var ph: = 18.0 + rows * 22.0
		var pp: = Vector2(14, sz.y - 104.0 - 12.0 - ph - 12.0)
		_c.draw_rect(Rect2(pp, Vector2(pw, ph)), Color(0.97, 0.95, 0.91, 0.97), true)
		_c.draw_rect(Rect2(pp, Vector2(pw, ph)), Color(0.18, 0.18, 0.17, 0.5), false, 1.5)
		var ly: = pp.y + 10.0
		for id in places.places.keys():
			_c.draw_circle(Vector2(pp.x + 18.0, ly + 8.0), 5.0, _place_kind(String(id)))
			_c.draw_string(_font, Vector2(pp.x + 32.0, ly + 14.0), Locale.t(String(places.places[id]["label"])), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
			ly += 22.0
		_c.draw_circle(Vector2(pp.x + 18.0, ly + 8.0), 5.0, C_SALE)
		_c.draw_string(_font, Vector2(pp.x + 32.0, ly + 14.0), Locale.t("prop_for_sale"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
		ly += 22.0
		_c.draw_circle(Vector2(pp.x + 18.0, ly + 8.0), 5.0, C_OWNED)
		_c.draw_string(_font, Vector2(pp.x + 32.0, ly + 14.0), Locale.t("prop_owned"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
		ly += 22.0

	if _font != null:
		var ch: = 104.0
		var cy: float = sz.y - ch - 12.0
		_c.draw_rect(Rect2(Vector2(12, cy), Vector2(sz.x - 24.0, ch)), Color(0.97, 0.95, 0.91, 0.97), true)
		_c.draw_rect(Rect2(Vector2(12, cy), Vector2(sz.x - 24.0, ch)), Color(0.18, 0.18, 0.17, 0.5), false, 1.5)
		var tx: = 24.0
		_c.draw_string(_font, Vector2(tx, cy + 26.0), Story.mission_title(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 19, Color(0.55, 0.36, 0.05))
		_c.draw_string(_font, Vector2(tx, cy + 50.0), Story.desc_text(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
		_c.draw_string(_font, Vector2(tx, cy + 72.0), Story.objective_text(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, Color(0.30, 0.30, 0.28))
		var reward: = int(Story.current().get("reward", 0))
		var cost: = int(Story.current().get("cost", 0))
		var rl: = ""
		if reward > 0:
			rl = Locale.t("reward") % reward
		elif cost > 0:
			rl = Locale.t("cost") % cost
		if rl != "":
			_c.draw_string(_font, Vector2(tx, cy + 94.0), rl, HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, Color(0.10, 0.45, 0.20))

	var car3: Node3D = player.car if "car" in player and player.car != null else null
	if car3 != null:
		var cp2: = _full_xy(car3.global_position, scale)
		_c.draw_rect(Rect2(cp2 - Vector2(4, 4), Vector2(8, 8)), Color(0.78, 0.16, 0.14), true)

	var pp2: = _full_xy(player.global_position, scale)
	var yaw: float = player.rotation.y
	if "in_car" in player and player.in_car and car3 != null:
		yaw = car3.rotation.y
		pp2 = _full_xy(car3.global_position, scale)
	var f: = Vector2( - sin(yaw), - cos(yaw))
	var rgt: = Vector2( - f.y, f.x)
	var sz2: = 10.0
	_c.draw_colored_polygon(PackedVector2Array([pp2 + f * sz2, pp2 - f * sz2 * 0.7 + rgt * sz2 * 0.62, pp2 - f * sz2 * 0.7 - rgt * sz2 * 0.62]), C_ARROW)
