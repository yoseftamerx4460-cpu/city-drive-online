extends CanvasLayer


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

const MINI: = Vector2(210, 210)
const MINI_RANGE: = 230.0
const TEX_SIZE: = 1024

func _ready() -> void :
	layer = 5
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	_c = Control.new()
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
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

	_redraw_in -= d
	var moved: bool = player != null and player.global_position.distance_to(_last_pos) > 2.0
	if _redraw_in <= 0.0 or moved:
		_redraw_in = 0.15
		if player != null:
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

func _draw_map() -> void :
	if player == null or city == null:
		return
	var sz: = _c.size
	var half: = sz * 0.5
	_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.08, 0.1, 0.78), true)
	var center: = player.global_position
	var scale: float
	if full:
		center = Vector3(city.map_center_x(), 0, 0)
		scale = sz.x / city.map_span()
	else:
		scale = (sz.x * 0.5) / MINI_RANGE


	_ensure_texture()
	if _tex != null:
		if full:
			_c.draw_texture_rect(_tex, Rect2(Vector2.ZERO, sz), false)
		else:
			_c.draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, sz), _tex_rect(center, MINI_RANGE))

	var tid: = Story.target_id()
	for id in places.places.keys():
		var p: Vector3 = places.places[id]["ext_door"]
		var m: = _w2m(p, center, scale, half)
		var col: = Color(0.4, 0.8, 1.0) if Story.is_unlocked(String(id)) else Color(0.6, 0.6, 0.6)
		var r: = 6.0 if full else 4.0
		_c.draw_rect(Rect2(m - Vector2(r, r), Vector2(r * 2, r * 2)), col, true)

	if places.props_owner != null:
		for d in places.props_owner.defs:
			var owned: bool = places.props_owner.owned.get(String(d["id"]), false)
			var pm: = _w2m(d["pos"] as Vector3, center, scale, half)
			_c.draw_circle(pm, 5.0 if full else 3.5, Color(0.3, 0.85, 0.4) if owned else Color(0.95, 0.75, 0.2))

	if full and _font != null:
		_c.draw_rect(Rect2(Vector2(6, 6), Vector2(150, 26.0 + (places.places.size() + 2) * 24.0)), Color(0.04, 0.05, 0.07, 0.8), true)
		var ly: = 14.0
		for id in places.places.keys():
			var lcol: = Color(0.4, 0.8, 1.0) if Story.is_unlocked(String(id)) else Color(0.6, 0.6, 0.6)
			_c.draw_rect(Rect2(Vector2(14, ly + 3), Vector2(12, 12)), lcol, true)
			_c.draw_string(_font, Vector2(34, ly + 14), Locale.t(String(places.places[id]["label"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
			ly += 24.0
		_c.draw_circle(Vector2(20, ly + 9), 6.0, Color(0.95, 0.75, 0.2))
		_c.draw_string(_font, Vector2(34, ly + 14), Locale.t("prop_for_sale"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
		ly += 24.0
		_c.draw_circle(Vector2(20, ly + 9), 6.0, Color(0.3, 0.85, 0.4))
		_c.draw_string(_font, Vector2(34, ly + 14), Locale.t("prop_owned"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))

	if full and _font != null:
		for d in city.district_label_points():
			var dp: = _w2m(Vector3((d["p"] as Vector2).x, 0, (d["p"] as Vector2).y), center, scale, half)
			var name: = Locale.t(String(d["key"]))
			var nw: = _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			_c.draw_rect(Rect2(dp - Vector2(nw * 0.5 + 7.0, 15.0), Vector2(nw + 14.0, 26.0)), Color(0.03, 0.04, 0.06, 0.72), true)
			_c.draw_string(_font, dp + Vector2( - nw * 0.5, 6.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.95, 0.75))

	if full and _font != null:
		var ch: = 116.0
		var cy: float = sz.y - ch - 12.0
		_c.draw_rect(Rect2(Vector2(12, cy), Vector2(sz.x - 24.0, ch)), Color(0.04, 0.05, 0.07, 0.85), true)
		var tx: = 22.0
		_c.draw_string(_font, Vector2(tx, cy + 26.0), Story.mission_title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.88, 0.4))
		_c.draw_string(_font, Vector2(tx, cy + 52.0), Story.desc_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))
		_c.draw_string(_font, Vector2(tx, cy + 76.0), Story.objective_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.72))
		var reward: = int(Story.current().get("reward", 0))
		var cost: = int(Story.current().get("cost", 0))
		var rl: = ""
		if reward > 0:
			rl = Locale.t("reward") % reward
		elif cost > 0:
			rl = Locale.t("cost") % cost
		if rl != "":
			_c.draw_string(_font, Vector2(tx, cy + 100.0), rl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 1.0, 0.6))

	var mw: Vector3 = places.marker_world()
	if mw.y > -900.0:
		var mp: = _w2m(mw, center, scale, half)
		mp = mp.clamp(Vector2(6, 6), sz - Vector2(6, 6))
		_c.draw_circle(mp, 7.0 if full else 5.0, Color(1.0, 0.85, 0.2))

	var car: Node3D = player.car if "car" in player and player.car != null else null
	if car != null:
		var cp: = _w2m(car.global_position, center, scale, half).clamp(Vector2(4, 4), sz - Vector2(4, 4))
		_c.draw_rect(Rect2(cp - Vector2(3, 3), Vector2(6, 6)), Color(0.9, 0.2, 0.2), true)

	var pp: = _w2m(player.global_position, center, scale, half)
	var yaw: float = player.rotation.y
	if player.in_car and car != null:
		yaw = car.rotation.y
		pp = _w2m(car.global_position, center, scale, half)
	var f: = Vector2( - sin(yaw), - cos(yaw))
	var rgt: = Vector2( - f.y, f.x)
	var sz2: = 9.0 if full else 7.0
	_c.draw_colored_polygon(PackedVector2Array([pp + f * sz2, pp - f * sz2 * 0.7 + rgt * sz2 * 0.6, pp - f * sz2 * 0.7 - rgt * sz2 * 0.6]), Color(0.3, 1.0, 0.5))
	_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.5), false, 2.0)
