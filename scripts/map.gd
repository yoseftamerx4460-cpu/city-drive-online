
extends CanvasLayer

const PerfClock = preload("res://scripts/perf_clock.gd")
# Light cartographic minimap, built to /downloads/citygame/docs/MINIMAP.md and
# to how a radar map is actually drawn: one land colour, roads with a hierarchy,
# built mass broken into footprints, heading up, range growing with speed, and
# nothing in the corner box but map, dots and the arrow.

var city: Node3D
var player: Node3D
var places: Node3D
var hud: CanvasLayer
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
var _hud_was_visible: = false
var _pad_was_visible: = false
var _drawn_rng: = 0.0

const MINI: = Vector2(210, 210)
const RANGE_REST: = 270.0
const RANGE_TOP: = 640.0
const SPEED_TOP: = 45.0
const TEX_SIZE: = 1024
const COVER: = 1.45
const CLUSTER_PX: = 17.0

const C_LAND: = Color("#EDE6D8")
const C_ARROW: = Color("#1E7A3C")
const C_SALE: = Color("#F2B01E")
const C_OWNED: = Color("#3FBF6A")
const C_WEAPONS: = Color("#8C6BC0")
const C_FOOD: = Color("#E05A3C")
const C_SHOWROOM: = Color("#E0A020")
const C_CLOTHES: = Color("#4FA98C")
const C_GOAL: = Color("#D8402C")
const C_INK: = Color("#2B2B28")
const C_PANEL: = Color("#F6F2EA")

func _ready() -> void :
	# keep drawing and listening for the tap that closes it while the world is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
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
		_c.size = s
		_c.position = Vector2.ZERO
	else:
		_c.size = MINI
		_c.position = Vector2(s.x - MINI.x - 22.0, 88.0)
	_c.queue_redraw()

func _on_gui(e: InputEvent) -> void :
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		full = not full
		_apply_pause()
		_place()

# The full map is a drawn layer over a running world, so a car could hit him
# while he read it. Opening it stops the world; the map keeps running so it can
# still be closed, and the game unpauses the moment it shuts.
func _apply_pause() -> void :
	if not is_inside_tree():
		return
	var want: bool = full and player != null and not places.inside()
	if get_tree().paused != want:
		get_tree().paused = want
	print("MAP full=", full, " paused=", get_tree().paused)


func _process(d: float) -> void :
	var _pc_t0: = Time.get_ticks_usec()
	visible = player != null and not places.inside()
	# the full map owns the whole screen, whatever opened it: the speed readout,
	# the stat bars, the buttons and the fps line over it are a defect
	if hud != null:
		if full and hud.visible:
			_hud_was_visible = true
			hud.visible = false
		elif not full and _hud_was_visible and not hud.visible:
			_hud_was_visible = false
			hud.visible = true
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

	PerfClock.add("map", _pc_t0)
func _ensure_texture() -> void :
	if _tex != null or city == null:
		return
	var img: = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	_tex_ppm = TEX_SIZE / city.map_span()
	city.paint_map(img, TEX_SIZE)
	_tex = ImageTexture.create_from_image(img)

func _w2m(p: Vector3, center: Vector3, scale: float, half: Vector2) -> Vector2:
	return half + Vector2(p.x - center.x, p.z - center.z) * scale

func _rot(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))

func _full_xy(p: Vector3, scale: float) -> Vector2:
	var org: Vector2 = city.map_origin()
	return Vector2((p.x + org.x) * scale, (p.z + org.y) * scale)

func _district_col(key: String) -> Color:
	match key:
		"dist_res":
			return Color("#C8A16E")
		"dist_down":
			return Color("#6E86A8")
		"dist_old":
			return Color("#C98F6A")
		"dist_com":
			return Color("#9DB6C9")
		"dist_park":
			return Color("#8FCB7A")
		"dist_river":
			return Color("#7FC4E8")
	return C_INK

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
		"apartment":
			return Color("#8A5A3C")
		"vipers":
			return Color("#6B4FA8")
		"marchetti":
			return Color("#2F6B3A")
		"scrap":
			return Color("#D9821F")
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
		# the map is the brightest thing on a dark frame and it sat on top of the
		# scene instead of in it: dim it and give it the menu button's rounded
		# corners, without touching what the map itself draws
		_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.05, 0.07, 0.30), true)
		var rnd: = StyleBoxFlat.new()
		rnd.bg_color = Color(0, 0, 0, 0)
		rnd.border_color = Color(0.06, 0.06, 0.08, 0.55)
		rnd.set_border_width_all(16)
		rnd.set_corner_radius_all(14)
		_c.draw_style_box(rnd, Rect2(Vector2(-8, -8), sz + Vector2(16, 16)))

# --- corner map -------------------------------------------------------------

func _draw_mini(sz: Vector2) -> void :
	if hud != null and _hud_was_visible and not hud.visible:
		_hud_was_visible = false
		hud.visible = true
	var padn2: = get_node_or_null("/root/Pad")
	if padn2 != null and _pad_was_visible and not padn2.visible:
		_pad_was_visible = false
		padn2.visible = true
	var half: = sz * 0.5
	var center: = player.global_position
	var scale: float = sz.x / (2.0 * _rng)
	var org: Vector2 = city.map_origin()
	var cx: float = (center.x + org.x) * _tex_ppm
	var cz: float = (center.z + org.y) * _tex_ppm
	var sh: float = _rng * COVER * _tex_ppm

	_c.draw_rect(Rect2(Vector2.ZERO, sz), C_LAND, true)
	if _tex != null:
		_c.draw_set_transform(half, _yaw, Vector2.ONE)
		_c.draw_texture_rect_region(_tex, Rect2( - half * COVER, sz * COVER), Rect2(cx - sh, cz - sh, sh * 2.0, sh * 2.0))
		_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# places, grouped when they would land on top of each other
	var pts: Array = []
	for id in places.places.keys():
		var p: Vector3 = places.places[id]["ext_door"]
		pts.append({"id": String(id), "m": half + _rot(Vector2(p.x - center.x, p.z - center.z) * scale, _yaw)})

	if places.props_owner != null:
		for d in places.props_owner.defs:
			var owned: bool = places.props_owner.owned.get(String(d["id"]), false)
			var pm: = d["pos"] as Vector3
			var mm: = half + _rot(Vector2(pm.x - center.x, pm.z - center.z) * scale, _yaw)
			_c.draw_circle(mm, 3.4, Color(1, 1, 1, 0.9))
			_c.draw_circle(mm, 2.6, C_OWNED if owned else C_SALE)

	var used: = {}
	for a in range(pts.size()):
		if used.has(a):
			continue
		var grp: = [a]
		used[a] = true
		for b in range(a + 1, pts.size()):
			if used.has(b):
				continue
			if (pts[a]["m"] as Vector2).distance_to(pts[b]["m"]) < CLUSTER_PX:
				grp.append(b)
				used[b] = true
		if grp.size() == 1:
			var m1: Vector2 = pts[a]["m"]
			_c.draw_circle(m1, 3.8, Color(1, 1, 1, 0.95))
			_c.draw_circle(m1, 2.7, _place_kind(String(pts[a]["id"])))
		else:
			var c: = Vector2.ZERO
			for k in grp:
				c += pts[k]["m"]
			c /= float(grp.size())
			_c.draw_circle(c, 9.2, Color(1, 1, 1, 0.95))
			_c.draw_circle(c, 7.6, C_INK)
			if _font != null:
				var s2: = str(grp.size())
				var tw: = _font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, - 1, 12).x
				_c.draw_string(_font, c + Vector2( - tw * 0.5, 4.5), s2, HORIZONTAL_ALIGNMENT_LEFT, - 1, 12, Color(1, 1, 1))

	var mw: Vector3 = places.marker_world()
	if mw.y > - 900.0:
		var mp: = half + _rot(Vector2(mw.x - center.x, mw.z - center.z) * scale, _yaw)
		mp = mp.clamp(Vector2(7, 7), sz - Vector2(7, 7))
		_c.draw_circle(mp, 6.5, Color(1, 1, 1, 0.95))
		_c.draw_circle(mp, 4.6, C_GOAL)

	var car2: Node3D = player.car if "car" in player and player.car != null else null
	if car2 != null and not ("in_car" in player and player.in_car):
		var cp: = half + _rot(Vector2(car2.global_position.x - center.x, car2.global_position.z - center.z) * scale, _yaw)
		if cp.x > 5.0 and cp.y > 5.0 and cp.x < sz.x - 5.0 and cp.y < sz.y - 5.0:
			_c.draw_rect(Rect2(cp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1, 1, 1, 0.9), true)
			_c.draw_rect(Rect2(cp - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.74, 0.15, 0.13), true)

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

# --- full map ---------------------------------------------------------------
# Everything sits outside a fixed map rect: no panel crosses the map, nothing
# overlaps anything else, and the HUD buttons and hint text keep their corners.

func _draw_full(sz: Vector2) -> void :
	# hide the HUD at draw time as well as in _process: the draw always runs when
	# the map paints, so the frame can never show the speed readout over the map
	if hud != null and hud.visible:
		_hud_was_visible = true
		hud.visible = false
	# the touch pad is its own node, so it has to be put away by name
	var padn: = get_node_or_null("/root/Pad")
	if padn != null and padn.visible:
		_pad_was_visible = true
		padn.visible = false
	_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.10, 0.10, 0.10, 0.62), true)
	var side: float = minf(sz.y - 150.0, sz.x - 330.0)
	var mr: = Rect2(238.0, 112.0, side, side)
	var scale: float = side / city.map_span()

	_c.draw_rect(mr.grow(5.0), C_LAND, true)
	if _tex != null:
		_c.draw_texture_rect(_tex, mr, false)
	_c.draw_rect(mr.grow(5.0), Color(0.18, 0.18, 0.17, 0.85), false, 2.0)

	if places.props_owner != null:
		for d in places.props_owner.defs:
			var owned: bool = places.props_owner.owned.get(String(d["id"]), false)
			var pm: = mr.position + _full_xy(d["pos"] as Vector3, scale)
			_c.draw_circle(pm, 5.5, Color(1, 1, 1, 0.9))
			_c.draw_circle(pm, 4.0, C_OWNED if owned else C_SALE)

	for id in places.places.keys():
		var p: Vector3 = places.places[id]["ext_door"]
		var m: = mr.position + _full_xy(p, scale)
		_c.draw_circle(m, 6.5, Color(1, 1, 1, 0.95))
		_c.draw_circle(m, 4.6, _place_kind(String(id)))

	var mw: Vector3 = places.marker_world()
	if mw.y > - 900.0:
		var gm: = mr.position + _full_xy(mw, scale)
		_c.draw_circle(gm, 8.0, Color(1, 1, 1, 0.95))
		_c.draw_circle(gm, 5.8, C_GOAL)

	if _font != null:
		for d in city.district_label_points():
			var dp: = mr.position + _full_xy(Vector3((d["p"] as Vector2).x, 0, (d["p"] as Vector2).y), scale)
			if not mr.has_point(dp):
				continue
			var nm: = Locale.t(String(d["key"]))
			var fsz: = 16
			var nw: = _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, - 1, fsz).x
			# a chip, not a word laid on the map: shadow, fill, a real border, the
			# district's own colour as a swatch, and the name set inside it
			var padx: = 9.0
			var hh: = 26.0
			var cw2: = nw + padx * 2.0 + 13.0
			var cr: = Rect2(dp - Vector2(cw2 * 0.5, hh * 0.5), Vector2(cw2, hh))
			_c.draw_rect(Rect2(cr.position + Vector2(0.0, 2.0), cr.size), Color(0.10, 0.10, 0.09, 0.20), true)
			_c.draw_rect(cr, Color(0.985, 0.972, 0.945, 0.97), true)
			_c.draw_rect(cr, Color(0.18, 0.18, 0.17, 0.55), false, 1.0)
			_c.draw_circle(Vector2(cr.position.x + padx, cr.get_center().y), 4.2, _district_col(String(d["key"])))
			_c.draw_string(_font, Vector2(cr.position.x + padx + 8.0, cr.get_center().y + fsz * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, - 1, fsz, C_INK)

	var car3: Node3D = player.car if "car" in player and player.car != null else null
	if car3 != null:
		var cp2: = mr.position + _full_xy(car3.global_position, scale)
		_c.draw_rect(Rect2(cp2 - Vector2(4, 4), Vector2(8, 8)), Color(0.74, 0.15, 0.13), true)

	var pp2: = mr.position + _full_xy(player.global_position, scale)
	var yaw: float = player.rotation.y
	if "in_car" in player and player.in_car and car3 != null:
		yaw = car3.rotation.y
		pp2 = mr.position + _full_xy(car3.global_position, scale)
	var f: = Vector2( - sin(yaw), - cos(yaw))
	var rgt: = Vector2( - f.y, f.x)
	var sz2: = 10.0
	_c.draw_colored_polygon(PackedVector2Array([pp2 + f * sz2, pp2 - f * sz2 * 0.7 + rgt * sz2 * 0.62, pp2 - f * sz2 * 0.7 - rgt * sz2 * 0.62]), C_ARROW)

	if _font == null:
		return
	# right-hand column: legend above, mission below, both clear of the map
	var colx: float = mr.end.x + 20.0
	var colw: float = sz.x - colx - 26.0
	var rows: int = places.places.size() + 2
	var lh: float = 18.0 + rows * 23.0
	# the panel used to take the whole right column, which on a wide screen left a
	# wide empty box beside nine short labels. Size it to the longest label instead.
	var lw: float = 0.0
	for id in places.places.keys():
		lw = maxf(lw, _font.get_string_size(Locale.t(String(places.places[id]["label"])), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15).x)
	lw = maxf(lw, _font.get_string_size(Locale.t("prop_for_sale"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15).x)
	lw = maxf(lw, _font.get_string_size(Locale.t("prop_owned"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15).x)
	var legend_w: float = minf(colw, lw + 34.0 + 18.0)
	_c.draw_rect(Rect2(Vector2(colx, mr.position.y), Vector2(legend_w, lh)), C_PANEL, true)
	_c.draw_rect(Rect2(Vector2(colx, mr.position.y), Vector2(legend_w, lh)), Color(0.18, 0.18, 0.17, 0.45), false, 1.5)
	var ly: = mr.position.y + 12.0
	for id in places.places.keys():
		_c.draw_circle(Vector2(colx + 18.0, ly + 8.0), 5.0, _place_kind(String(id)))
		_c.draw_string(_font, Vector2(colx + 34.0, ly + 14.0), Locale.t(String(places.places[id]["label"])), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
		ly += 23.0
	_c.draw_circle(Vector2(colx + 18.0, ly + 8.0), 5.0, C_SALE)
	_c.draw_string(_font, Vector2(colx + 34.0, ly + 14.0), Locale.t("prop_for_sale"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)
	ly += 23.0
	_c.draw_circle(Vector2(colx + 18.0, ly + 8.0), 5.0, C_OWNED)
	_c.draw_string(_font, Vector2(colx + 34.0, ly + 14.0), Locale.t("prop_owned"), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, C_INK)

	var my: float = mr.position.y + lh + 14.0
	# the card was a fixed 150 px and left a third of itself empty under the last
	# line; size it to what is actually written in it
	# the card width comes first now, because the description wraps inside the card:
	# measuring the height against the full column and then drawing into a narrower
	# card would overflow the bottom
	var mw2: float = 220.0
	if _font != null:
		mw2 = maxf(mw2, _font.get_string_size(Story.mission_title(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 18).x + 28.0)
		mw2 = maxf(mw2, _font.get_string_size(Story.objective_text(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15).x + 28.0)
		if Story.desc_text().length() > 0:
			mw2 = maxf(mw2, minf(colw, _font.get_string_size(Story.desc_text(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 15).x + 28.0))
	var card_w: float = minf(colw, mw2)
	var desc_h: float = 20.0
	if _font != null:
		desc_h = _font.get_multiline_string_size(Story.desc_text(), HORIZONTAL_ALIGNMENT_LEFT, card_w - 28.0, 15).y
	var want: float = 78.0 + desc_h
	var rw: = int(Story.current().get("reward", 0)) + int(Story.current().get("cost", 0))
	if rw > 0:
		want += 24.0
	var mh: float = minf(want, mr.end.y - my)
	if mh > 60.0:
		_c.draw_rect(Rect2(Vector2(colx, my), Vector2(card_w, mh)), C_PANEL, true)
		_c.draw_rect(Rect2(Vector2(colx, my), Vector2(card_w, mh)), Color(0.18, 0.18, 0.17, 0.45), false, 1.5)
		_c.draw_string(_font, Vector2(colx + 14.0, my + 26.0), Story.mission_title(), HORIZONTAL_ALIGNMENT_LEFT, - 1, 18, Color(0.52, 0.33, 0.05))
		_c.draw_string(_font, Vector2(colx + 14.0, my + 52.0), Story.desc_text(), HORIZONTAL_ALIGNMENT_LEFT, card_w - 28.0, 15, C_INK)
		_c.draw_string(_font, Vector2(colx + 14.0, my + 76.0), Story.objective_text(), HORIZONTAL_ALIGNMENT_LEFT, card_w - 28.0, 15, Color(0.30, 0.30, 0.28))
		var reward: = int(Story.current().get("reward", 0))
		var cost: = int(Story.current().get("cost", 0))
		var rl: = ""
		if reward > 0:
			rl = Locale.t("reward") % reward
		elif cost > 0:
			rl = Locale.t("cost") % cost
		if rl != "":
			_c.draw_string(_font, Vector2(colx + 14.0, my + 100.0), rl, HORIZONTAL_ALIGNMENT_LEFT, - 1, 15, Color(0.10, 0.45, 0.20))
