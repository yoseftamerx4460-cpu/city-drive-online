
extends Node3D

const PerfClock = preload("res://scripts/perf_clock.gd")



const HumanRig = preload("res://scripts/human.gd")
const Data = preload("res://scripts/story_data.gd")

var font: Font
var player: Node3D
var cam: Camera3D
var fade: ColorRect
var places: = {}
var doors: = []
var door_leaves: = []
var outdoor: = []
var props_owner: Node3D
## the bay floor a brought-back car has to stand on, in world coords
var pad_rect: Dictionary = {}
var props: = []
var gun_spots: = []
var leaf_pivot: Node3D = null
var texts: = []
var marker: MeshInstance3D
var marker_beam: MeshInstance3D
## The garage pieces at vipers, by name, for the probe that builds the bay one
## piece at a time and measures each step.
var bay_parts: Dictionary = {}
var busy: = false
var current: = ""
var _mats: = {}
var _room_ms: = 0
var _t: = 0.0

const WeaponRegScript = preload("res://scripts/weapon_registry.gd")

const ROOM_X: = 12.0
const ROOM_Z: = 10.0
const ROOM_H: = 3.2
# the block sidewalks are drawn with their top at 0.22, above a room floor, so a
# room is set this far up and its entry points move with it
const ROOM_LIFT: = 0.30
const IY: = 500.0

func _m(c: Color, emissive: = 0.0) -> StandardMaterial3D:
	var key: = "%s_%s" % [c.to_html(), emissive]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m

var _boxmeshes: Dictionary = {}

func _bmesh(size: Vector3) -> BoxMesh:
	var k: Vector3 = size
	if _boxmeshes.has(k):
		return _boxmeshes[k]
	var bm: = BoxMesh.new()
	bm.size = size
	_boxmeshes[k] = bm
	return bm

func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, solid: = true, emissive: = 0.0) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	mi.mesh = _bmesh(size)
	mi.material_override = _m(c, emissive)
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb: = StaticBody3D.new()
		var cs: = CollisionShape3D.new()
		var sh: = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _label(parent: Node3D, key: String, pos: Vector3, yaw_deg: float, size: int, col: Color) -> void :
	var l: = Label3D.new()
	l.font = font
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = col
	l.outline_size = 8
	l.position = pos
	l.rotation_degrees = Vector3(0, yaw_deg, 0)
	l.double_sided = false
	parent.add_child(l)
	texts.append({"node": l, "key": key})
	l.text = Locale.t(key)

var city: Node3D

func build(font_in: Font) -> void :
	font = font_in
	_room_ms = 0
	var _tb: = Time.get_ticks_msec()
	var defs: = [
		{"id": "apartment", "z": -395.0, "col": Color(0.74, 0.62, 0.48), "key": "place_apartment", "fac": "facade_res1"}, 
		{"id": "garage", "z": -372.0, "col": Color(0.42, 0.45, 0.5), "key": "place_garage", "fac": "facade_res3", "lot": "garage"}, 
		{"id": "shop", "z": -348.0, "col": Color(0.78, 0.35, 0.28), "key": "place_shop", "fac": "facade_com1", "lot": "shop"}, 
		{"id": "cafe", "z": -325.0, "col": Color(0.3, 0.5, 0.45), "key": "place_cafe", "fac": "facade_old1", "lot": "cafe"}, 
		{"id": "vipers", "z": -296.0, "col": Color(0.42, 0.16, 0.55), "key": "place_vipers", "gang": true, "fac": "facade_old1", "lot": "vipers"}, 
		{"id": "marchetti", "z": -320.0, "col": Color(0.16, 0.34, 0.2), "key": "place_marchetti", "gang": true, "fac": "facade_old1", "lot": "marchetti"}, 
		{"id": "hounds", "z": -296.0, "col": Color(0.10, 0.015, 0.02), "key": "place_hounds", "gang": true, "fac": "facade_com1", "lot": "hounds"}, 
		{"id": "hospital", "z": -340.0, "col": Color(0.86, 0.87, 0.88), "key": "place_hospital", "fac": "facade_com1", "lot": "hospital"}, 
		{"id": "scrap", "z": -320.0, "col": Color(0.80, 0.56, 0.12), "key": "place_scrap", "gang": true, "fac": "facade_com1", "lot": "scrap", "yard": true}, 
	]
	var idx: = 0
	for d in defs:
		if d.get("yard", false):
			if "noyard" in OS.get_cmdline_user_args():
				continue
			var yl: Dictionary = city.lot_of(String(d["lot"]))
			if not yl.is_empty():
				var yc: Vector3 = city.lot_center(int(yl["i"]), int(yl["j"]))
				_build_yard(yc, d["col"], String(d["key"]), String(d["id"]))
				# the counting room behind the yard office: same machinery as the
				# other four, so the office door opens into a room and not a wall
				var yox: float = yc.x + 19.0
				var yoz: float = yc.z - 24.0
				# the room is turned a half turn so the doorway the builder cuts into
				# it lands on the yard office door, and shifted across so the two line
				# up: he walks at the office door and steps straight into the room
				var yorigin: = Vector3(yox + 6.0, 0.14, yoz + 7.8)
				var _tq2: = Time.get_ticks_msec()
				_build_room("scrap", yorigin, d["col"], PI)
				_room_ms += Time.get_ticks_msec() - _tq2
				places[String(d["id"])] = {"origin": yorigin, "label": String(d["key"]), 
					"ext_door": Vector3(yox + 2.9, 0.2, yoz - 2.3)}
				doors.append({"place": String(d["id"]), "inside": false, 
					"pos": Vector3(yox + 2.9, 0.2, yoz - 2.9), 
					"dest": Vector3(yorigin.x, 0.25 + ROOM_LIFT, yorigin.z - 2.9), 
					"yaw": PI, "gang": true, "leaf": null})
				doors.append({"place": String(d["id"]), "inside": true, 
					"pos": Vector3(yorigin.x, 0.2 + ROOM_LIFT, yorigin.z - 4.0), 
					"dest": Vector3(yox + 2.9, 0.2, yoz - 3.4), 
					"yaw": 0.0, "gang": true, "leaf": null})
			continue
		var zc: float = d["z"]
		# every place can be moved to any lot: the whole exterior hangs off this
		# node, and the room, the outside door and the door leaf are offset to match
		var ox: = 0.0
		var oz: = 0.0
		if city != null and d.has("lot"):
			var lot: Dictionary = city.lot_of(String(d["lot"]))
			if not lot.is_empty():
				var lc: Vector3 = city.lot_center(int(lot["i"]), int(lot["j"]))
				ox = (lc.x - 52.0 + 4.0) - 80.2
				oz = lc.z - zc
		var ext: = Node3D.new()
		ext.position = Vector3(ox, 0.0, oz)
		add_child(ext)

		var col: Color = d["col"]
		var dark: = col.darkened(0.5)
		var cream: = Color(0.93, 0.9, 0.84)

		# the building is a shell, not a solid block: the doorway leads into a real
		# room standing inside the same building, at the same coordinates
		var dw: = 0.78
		var fac: String = String(d["fac"])
		# 0.8 toward white made every front the same near white building, whatever
		# district it stood in; the tint is what carries the district colour
		var ftint: Color = col.lerp(Color(1, 1, 1), 0.42)
		# The Hounds are red and black, and a 42% lift toward white turns any red
		# into mauve: this one front is tinted from its own colour instead.
		if String(d["id"]) == "hounds":
			ftint = Color(0.40, 0.08, 0.09)
		_tbox(ext, Vector3(0.4, 7, 8.0 - dw), Vector3(80.2, 3.5, zc - (8.0 + dw) * 0.5), fac, 0.34, ftint)
		_tbox(ext, Vector3(0.4, 7, 8.0 - dw), Vector3(80.2, 3.5, zc + (8.0 + dw) * 0.5), fac, 0.34, ftint)
		_tbox(ext, Vector3(0.4, 7.0 - 2.36, dw * 2.0), Vector3(80.2, 2.36 + (7.0 - 2.36) * 0.5, zc), fac, 0.34, ftint)
		_tbox(ext, Vector3(20, 7, 0.4), Vector3(90, 3.5, zc - 7.8), fac, 0.34, ftint)
		_tbox(ext, Vector3(20, 7, 0.4), Vector3(90, 3.5, zc + 7.8), fac, 0.34, ftint)
		_tbox(ext, Vector3(0.4, 7, 16), Vector3(99.8, 3.5, zc), fac, 0.34, ftint)
		_box(ext, Vector3(21, 0.5, 17), Vector3(90, 7.25, zc), Color(0.18, 0.18, 0.2))

		_box(ext, Vector3(20.6, 0.7, 16.6), Vector3(90, -0.44, zc), Color(0.25, 0.24, 0.26), false)
		_box(ext, Vector3(20.5, 0.35, 16.5), Vector3(90, 6.62, zc), cream, false)

		# the pavement was a bright hard edged card on the darker road: a darker
		# tone that sits with the asphalt, and a kerb line along its outer edge
		_box(ext, Vector3(6.0, 0.14, 17.0), Vector3(77.2, 0.07, zc), Color(0.47, 0.46, 0.45), false)
		_box(ext, Vector3(0.35, 0.2, 17.0), Vector3(74.35, 0.1, zc), Color(0.56, 0.55, 0.53), false)

		_box(ext, Vector3(0.35, 1.6, 12.4), Vector3(79.85, 5.55, zc), dark, false)
		_box(ext, Vector3(0.2, 1.15, 11.6), Vector3(79.68, 5.55, zc), cream, false, 0.35)
		if String(d["id"]) != "marchetti":
			_label(ext, d["key"], Vector3(79.5, 5.55, zc), -90.0, 92, dark)

		# every front is built from its own recipe. One shared box with one shared
		# window rhythm made the old town cafe, the commercial shop and the
		# residential garage read as the same building with three signs on it.
		match String(d["id"]):
			"shop":
				_front_shop(ext, zc, col, cream, dark)
			"cafe":
				_front_cafe(ext, zc, col, cream, dark)
			"garage":
				_front_garage(ext, zc, col, cream, dark)
			"hospital":
				_front_hospital(ext, zc, col, cream, dark)
			"vipers", "marchetti":
				pass
			_:
				_front_plain(ext, zc, col, cream, dark)

		# a real doorway: a hole in the facade with jambs and a lintel round it,
		# a frame, a dark recess behind so it reads as depth, and a hinged leaf
		var vipers_bay: bool = String(d["id"]) == "vipers"
		if vipers_bay:
			# the lintel spans the doorway only: 2 m of it ran south past the workshop
			# bay's north wall and stood in the bay as a lilac block at 2.3 m
			_tbox(ext, Vector3(0.35, 0.9, 1.44), Vector3(79.85, 2.75, zc + 0.30), "mg:Trim", 1.1, ftint)
		else:
			_tbox(ext, Vector3(0.35, 0.9, 2.9), Vector3(79.85, 2.75, zc), "mg:Trim", 1.1, ftint)
		for side in [-1.0, 1.0]:
			var toff: float = 1.02
			if vipers_bay and side > 0.0:
				toff = 0.42
			# at vipers the workshop bay's pier is the south reveal of the door, so
			# the architrave on that side only ever stood inside the bay as a
			# purple pillar: the north one and the lintel carry the door now
			if vipers_bay and side < 0.0:
				continue
			_tbox(ext, Vector3(0.35, 2.3, 0.85), Vector3(79.85, 1.15, zc + side * toff), "mg:Trim", 1.1, ftint)
			_box(ext, Vector3(0.75, 2.35, 0.10), Vector3(79.75, 1.18, zc + side * 0.72), Color(0.32, 0.30, 0.28), true)
		_box(ext, Vector3(0.75, 0.05, 1.5), Vector3(79.75, 0.02, zc), Color(0.42, 0.40, 0.38), false)
		_box(ext, Vector3(0.75, 0.06, 1.5), Vector3(79.75, 2.33, zc), Color(0.42, 0.40, 0.38), false)
		for side in [-1.0, 1.0]:
			_box(ext, Vector3(0.10, 2.36, 0.09), Vector3(79.62, 1.18, zc + side * 0.70), Color(0.55, 0.52, 0.48), false)
		_box(ext, Vector3(0.10, 0.09, 1.49), Vector3(79.62, 2.36, zc), Color(0.55, 0.52, 0.48), false)
		leaf_pivot = Node3D.new()
		leaf_pivot.position = Vector3(79.60, 0.0, zc + 0.66)
		ext.add_child(leaf_pivot)
		var leaf: = MeshInstance3D.new()
		var lmesh: = BoxMesh.new()
		lmesh.size = Vector3(0.07, 2.26, 1.28)
		leaf.mesh = lmesh
		leaf.material_override = _m(Color(0.19, 0.26, 0.24))
		leaf.position = Vector3(0.0, 1.15, -0.66)
		leaf_pivot.add_child(leaf)
		var handle: = MeshInstance3D.new()
		var hmesh: = BoxMesh.new()
		hmesh.size = Vector3(0.10, 0.06, 0.20)
		handle.mesh = hmesh
		handle.material_override = _m(Color(0.85, 0.72, 0.35))
		handle.position = Vector3(-0.06, 1.08, -1.16)
		leaf_pivot.add_child(handle)
		_box(ext, Vector3(1.4, 0.16, 3.2), Vector3(79.1, 0.08, zc), Color(0.7, 0.68, 0.64), false)

		for side in [-1.0, 1.0]:
			var lz: float = zc + side * 6.3
			# bracket and shade over the bulb: without them the bulb read as a
			# yellow cube hanging in the air at roof height
			_box(ext, Vector3(0.8, 0.08, 0.08), Vector3(79.45, 6.66, lz), Color(0.2, 0.2, 0.22), false)
			_box(ext, Vector3(0.56, 0.30, 0.56), Vector3(79.30, 6.44, lz), Color(0.2, 0.2, 0.22), false)
			_box(ext, Vector3(0.16, 0.12, 0.16), Vector3(79.30, 6.24, lz), Color(1.0, 0.85, 0.5), false, 1.4)

		for side in [-1.0, 1.0]:
			var pz: float = zc + side * 7.3
			_box(ext, Vector3(0.9, 0.55, 1.3), Vector3(78.7, 0.415, pz), Color(0.42, 0.3, 0.22), false)
			_box(ext, Vector3(0.78, 0.3, 1.15), Vector3(78.7, 0.84, pz), Color(0.25, 0.5, 0.26), false)
		if String(d["id"]) == "vipers":
			_dress_vipers(ext, zc)
		if String(d["id"]) == "marchetti":
			_dress_marchetti(ext, zc)
		if String(d["id"]) == "hounds":
			_dress_hounds(ext, zc)
		if String(d["id"]) == "hounds":
			for side in [-1.0, 1.0]:
				_box(ext, Vector3(0.14, 0.92, 6.6), Vector3(79.94, 0.46, zc + side * 4.4), Color(0.06, 0.06, 0.07), false)
		# the room lives inside this building, its front wall right behind the doorway
		var origin: = Vector3(85.6 + ox, 0.14, zc + oz)
		places[d["id"]] = {"origin": origin, "label": d["key"], "ext_door": Vector3(78.2 + ox, 0.2, zc + oz)}
		door_leaves.append({"leaf": leaf_pivot, "pos": Vector3(79.6 + ox, 1.2, zc + oz), "open": false})
		# the door the prompt and the interact key can see: one on the street side
		# to go in, one just inside to come back out. The room stands behind the
		# doorway, so going in is a step through it, never a screen change.
		doors.append({"place": String(d["id"]), "inside": false, 
			"pos": Vector3(78.9 + ox, 0.2, zc + oz), 
			"dest": Vector3(origin.x - 3.6, 0.25 + ROOM_LIFT, origin.z), "yaw": - PI * 0.5, 
			"gang": bool(d.get("gang", false)), "leaf": leaf_pivot})
		doors.append({"place": String(d["id"]), "inside": true, 
			"pos": Vector3(origin.x - 4.3, 0.2 + ROOM_LIFT, origin.z), 
			"dest": Vector3(78.9 + ox - 1.4, 0.2, zc + oz), "yaw": PI * 0.5, 
			"gang": bool(d.get("gang", false)), "leaf": leaf_pivot})
		var _tq: = Time.get_ticks_msec()
		_build_room(d["id"], origin, d["col"], - PI * 0.5)
		_room_ms += Time.get_ticks_msec() - _tq
		idx += 1

	# the waypoint is a lit disc on the pavement where he has to stand, with a thin
	# shaft over it. It used to be a 40 m slab that cut through the shopfront and
	# swallowed the sign, which reads as a rendering fault, not as a marker.
	marker = MeshInstance3D.new()
	var dm: = CylinderMesh.new()
	dm.top_radius = 1.15
	dm.bottom_radius = 1.15
	dm.height = 0.06
	marker.mesh = dm
	marker.material_override = _marker_mat(0.55)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	marker_beam = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = Vector3(0.16, 6.0, 0.16)
	marker_beam.mesh = bm
	marker_beam.material_override = _marker_mat(0.16)
	marker_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker_beam)
	Locale.changed.connect(_relabel)

	print("PLACES build total=", Time.get_ticks_msec() - _tb, " rooms=", _room_ms)

func _marker_mat(alpha: float) -> StandardMaterial3D:
	var mm: = StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.85, 0.2, alpha)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.emission_enabled = true
	mm.emission = Color(1.0, 0.85, 0.2)
	return mm

func _relabel() -> void :
	for t in texts:
		(t["node"] as Label3D).text = Locale.t(String(t["key"]))


var _texcache: = {}

func _loadtex(key: String) -> Texture2D:
	if not _texcache.has(key):
		var path: = "res://assets/tex/%s.png" % key
		if key.begins_with("mg:"):
			path = "res://assets/megakit/T_%s_BaseColor.png" % key.substr(3)
		_texcache[key] = load(path)
	return _texcache[key]

func _texmat(key: String, uv: float, tint: Color) -> StandardMaterial3D:
	var k: = "t_%s_%s_%s" % [key, uv, tint.to_html()]
	if _mats.has(k):
		return _mats[k]
	var m: = StandardMaterial3D.new()
	m.albedo_texture = _loadtex(key)
	m.albedo_color = tint
	m.roughness = 0.88
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv, uv, uv)
	_mats[k] = m
	return m

func _tbox(parent: Node3D, size: Vector3, pos: Vector3, key: String, uv: float, tint: Color, solid: = true) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	mi.mesh = _bmesh(size)
	mi.material_override = _texmat(key, uv, tint)
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb: = StaticBody3D.new()
		var cs: = CollisionShape3D.new()
		var sh: = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _embermat() -> StandardMaterial3D :
	var m: = StandardMaterial3D.new()
	var tex: Texture2D = load("res://assets/tex/paint.png")
	m.albedo_texture = tex
	m.uv1_scale = Vector3(2.6, 2.6, 2.6)
	m.albedo_color = Color(0.42, 0.1, 0.03)
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(1.0, 0.36, 0.08)
	m.emission_energy_multiplier = 0.75
	m.roughness = 1.0
	return m

func _disc(parent: Node3D, radius: float, height: float, pos: Vector3, col: Color, top_r: = - 1.0) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var cm: = CylinderMesh.new()
	cm.top_radius = radius if top_r < 0.0 else top_r
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = _m(col)
	mi.position = pos
	parent.add_child(mi)
	return mi

func _pendant(r: Node3D, pos: Vector3, energy: float) -> void :
	_box(r, Vector3(0.035, 0.55, 0.035), pos + Vector3(0, 0.42, 0), Color(0.12, 0.12, 0.13), false)
	_disc(r, 0.26, 0.22, pos + Vector3(0, 0.12, 0), Color(0.14, 0.15, 0.16), 0.07)
	_disc(r, 0.075, 0.1, pos + Vector3(0, 0.0, 0), Color(1.0, 0.9, 0.68), 0.075)
	var b: = _box(r, Vector3(0.1, 0.08, 0.1), pos + Vector3(0, 0.0, 0), Color(1.0, 0.92, 0.72), false, 2.4)
	b.visible = true
	var ol: = OmniLight3D.new()
	ol.position = pos - Vector3(0, 0.25, 0)
	ol.light_color = Color(1.0, 0.87, 0.68)
	ol.light_energy = energy
	ol.omni_range = 6.5
	r.add_child(ol)

func _board(r: Node3D, pos: Vector3, size: Vector3, key: String, uv: float, tint: Color, yaw: float, lines: int) -> void :
	_box(r, size, pos, Color(0.2, 0.16, 0.12), false)
	var face: = _tbox(r, Vector3(size.x - 0.06, size.y - 0.06, 0.03), pos + Vector3(0, 0, 0.03), key, uv, tint, false)
	face.rotation.y = yaw
	for i in range(lines):
		var ly: float = pos.y + size.y * 0.5 - 0.22 - float(i) * 0.2
		var w: float = size.x * (0.55 - 0.06 * float(i % 3))
		var ln: = _box(r, Vector3(w, 0.035, 0.02), Vector3(pos.x, ly, pos.z + 0.06), Color(0.95, 0.93, 0.86), false)
		ln.rotation.y = yaw

func _clock(r: Node3D, pos: Vector3) -> void :
	var c1: = _disc(r, 0.22, 0.06, pos, Color(0.15, 0.15, 0.16))
	c1.rotation.x = PI * 0.5
	var c2: = _disc(r, 0.19, 0.03, pos + Vector3(0, 0, 0.04), Color(0.96, 0.95, 0.9))
	c2.rotation.x = PI * 0.5
	_box(r, Vector3(0.02, 0.13, 0.01), pos + Vector3(0, 0.05, 0.06), Color(0.1, 0.1, 0.1), false)
	_box(r, Vector3(0.09, 0.02, 0.01), pos + Vector3(0.04, 0.0, 0.06), Color(0.1, 0.1, 0.1), false)

func _text3d(parent: Node3D, txt: String, pos: Vector3, yaw_deg: float, px: int, col: Color) -> void :
	var l: = Label3D.new()
	l.text = txt
	l.font_size = px
	l.pixel_size = 0.0042
	l.modulate = col
	l.outline_size = 0
	l.no_depth_test = false
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.double_sided = false
	l.position = pos
	l.rotation_degrees = Vector3(0, yaw_deg, 0)
	parent.add_child(l)

func _win(ext: Node3D, wz: float, w: float, h: float, sill: float, frame_col: Color, glass: = Color(0.5, 0.68, 0.85)) -> void :
	_box(ext, Vector3(0.32, h, w), Vector3(79.85, sill + h * 0.5, wz), frame_col, false)
	_box(ext, Vector3(0.18, h - 0.28, w - 0.34), Vector3(79.72, sill + h * 0.5, wz), glass, false, 0.35)
	_box(ext, Vector3(0.2, 0.08, w - 0.34), Vector3(79.7, sill + h * 0.5, wz), frame_col, false)
	_box(ext, Vector3(0.2, h - 0.28, 0.08), Vector3(79.7, sill + h * 0.5, wz), frame_col, false)

func _front_shop(ext: Node3D, zc: float, col: Color, cream: Color, dark: Color) -> void :
	# commercial: one long low glazed shopfront either side of the door, striped
	# awning the full width, and a plinth under the glass
	for seg in range(6):
		var scol: Color = col if seg % 2 == 0 else cream
		var awn: = _box(ext, Vector3(2.4, 0.1, 2.0), Vector3(79.1, 4.15, zc - 5.0 + seg * 2.0), scol, false)
		awn.rotation.z = 0.42
		_box(ext, Vector3(0.08, 0.42, 2.0), Vector3(78.15, 3.7, zc - 5.0 + seg * 2.0), scol, false)
	for side in [ - 1.0, 1.0]:
		var wz: float = zc + side * 4.9
		_win(ext, wz, 5.2, 2.7, 0.22, Color(0.16, 0.15, 0.17))
		_box(ext, Vector3(0.55, 0.34, 5.4), Vector3(79.6, 0.17, wz), dark, false)
	# roof line: a cornice with a raised centre parapet, the commercial look
	_box(ext, Vector3(0.62, 0.34, 13.2), Vector3(79.68, 6.92, zc), dark, false)
	_box(ext, Vector3(0.52, 0.95, 5.4), Vector3(79.78, 7.45, zc), col.darkened(0.25), false)

func _front_cafe(ext: Node3D, zc: float, col: Color, cream: Color, dark: Color) -> void :
	# old town: two tall narrow windows with louvred shutters, window boxes under
	# the sills, and a small striped canopy over the doorway only
	for side in [ - 1.0, 1.0]:
		var wz: float = zc + side * 4.4
		_win(ext, wz, 1.8, 3.0, 0.68, cream)
		for sh in [ - 1.0, 1.0]:
			var sz: float = wz + sh * 1.25
			_box(ext, Vector3(0.12, 3.0, 0.6), Vector3(79.55, 2.18, sz), col.darkened(0.18), false)
			for k in range(7):
				_box(ext, Vector3(0.14, 0.07, 0.56), Vector3(79.50, 0.80 + float(k) * 0.42, sz), cream, false)
		_box(ext, Vector3(0.75, 0.4, 2.5), Vector3(79.2, 0.52, wz), Color(0.42, 0.3, 0.22), false)
		_box(ext, Vector3(0.65, 0.24, 2.4), Vector3(79.2, 0.80, wz), Color(0.25, 0.5, 0.26), false)
	for seg in range(3):
		var csc: Color = cream if seg % 2 == 0 else col
		var cw: = _box(ext, Vector3(1.5, 0.09, 1.1), Vector3(78.95, 3.15, zc - 1.15 + float(seg) * 1.15), csc, false)
		cw.rotation.z = 0.5
	# roof line: a tiled eave that overhangs the pavement, old town
	var eave: = _box(ext, Vector3(1.5, 0.2, 13.2), Vector3(79.35, 6.95, zc), Color(0.55, 0.29, 0.22), false)
	eave.rotation.z = 0.16
	_box(ext, Vector3(0.5, 0.42, 13.2), Vector3(79.95, 7.18, zc), Color(0.48, 0.25, 0.19), false)

func _front_hospital(ext: Node3D, zc: float, col: Color, cream: Color, dark: Color) -> void :
	# A hospital does not look like a shop with a different sign. The shape is the
	# message: a taller block sitting above the street front, a floor line across
	# it, a canopy carried out over the pavement on two square columns, a flight of
	# steps up to the door, and a red cross over the entrance.
	var glass: = Color(0.12, 0.17, 0.2)
	# the upper block: set back a little, three and a half metres taller
	_box(ext, Vector3(17.0, 3.5, 14.0), Vector3(90.0, 8.75, zc), col.darkened(0.06))
	_box(ext, Vector3(17.4, 0.28, 14.4), Vector3(90.0, 10.55, zc), cream, false)
	# a floor line across the whole front, which the other places do not have
	_box(ext, Vector3(0.5, 0.34, 16.0), Vector3(79.9, 3.62, zc), cream, false)
	# upper windows in a regular rhythm: six across, tall and narrow
	for k in range(6):
		var wz: float = zc - 6.25 + float(k) * 2.5
		_box(ext, Vector3(0.12, 1.9, 1.1), Vector3(79.55, 7.9, wz), glass, false, 0.25)
		_box(ext, Vector3(0.16, 0.14, 1.3), Vector3(79.5, 6.9, wz), cream, false)
	# glazed panels either side of the entrance
	for side in [ - 1.0, 1.0]:
		_box(ext, Vector3(0.14, 2.3, 2.6), Vector3(79.6, 1.35, zc + side * 3.1), glass, false, 0.3)
		_box(ext, Vector3(0.2, 0.18, 2.8), Vector3(79.5, 2.6, zc + side * 3.1), cream, false)
	# the canopy, out over the pavement, on two columns
	_box(ext, Vector3(3.4, 0.26, 8.2), Vector3(78.3, 3.32, zc), col.darkened(0.12), false)
	_box(ext, Vector3(3.4, 0.1, 8.2), Vector3(78.3, 3.48, zc), cream, false)
	for side in [ - 1.0, 1.0]:
		var cz: float = zc + side * 3.6
		_box(ext, Vector3(0.32, 3.2, 0.32), Vector3(77.0, 1.6, cz), cream)
		_box(ext, Vector3(0.44, 0.16, 0.44), Vector3(77.0, 0.08, cz), col.darkened(0.2), false)
	# three steps up to the door
	for st in range(3):
		var sh: float = 0.16 * float(st + 1)
		_box(ext, Vector3(2.6 - float(st) * 0.5, sh, 4.4 - float(st) * 0.6), Vector3(78.0 - float(st) * 0.25, sh * 0.5, zc), Color(0.72, 0.72, 0.71), false)
	# the cross: two boxes, one on top of the other, standing proud of the wall
	var red: = Color(0.78, 0.14, 0.13)
	# it sits at the end of the sign band, not on top of the name: centred it
	# covered the middle of the word and read as a mistake
	var xz: float = zc + 4.55
	_box(ext, Vector3(0.22, 0.34, 1.5), Vector3(79.4, 5.55, xz), red, false, 0.55)
	_box(ext, Vector3(0.22, 1.5, 0.34), Vector3(79.4, 5.55, xz), red, false, 0.55)
	# an emergency bay marking on the pavement in front of the door
	_box(ext, Vector3(1.6, 0.03, 3.0), Vector3(76.6, 0.16, zc), Color(0.72, 0.2, 0.18), false)
	_box(ext, Vector3(1.6, 0.03, 0.14), Vector3(76.6, 0.17, zc - 1.4), Color(0.95, 0.95, 0.93), false)
	_box(ext, Vector3(1.6, 0.03, 0.14), Vector3(76.6, 0.17, zc + 1.4), Color(0.95, 0.95, 0.93), false)


func _front_garage(ext: Node3D, zc: float, col: Color, cream: Color, dark: Color) -> void :
	# residential workshop, not a shopfront: a wide ribbed roller door on one
	# side, one small window high on the other, a plain canopy over the way in
	var gz: float = zc + 4.5
	_box(ext, Vector3(0.3, 3.4, 4.9), Vector3(79.85, 1.7, gz), Color(0.20, 0.20, 0.22), false)
	for k in range(11):
		_box(ext, Vector3(0.2, 0.11, 4.7), Vector3(79.70, 0.20 + float(k) * 0.31, gz), Color(0.34, 0.35, 0.38), false)
	_box(ext, Vector3(0.36, 0.3, 5.1), Vector3(79.80, 3.50, gz), dark, false)
	_win(ext, zc - 4.7, 1.7, 1.15, 2.35, Color(0.16, 0.15, 0.17))
	var can: = _box(ext, Vector3(1.3, 0.09, 2.9), Vector3(79.0, 2.98, zc), cream, false)
	can.rotation.z = 0.40
	_box(ext, Vector3(0.06, 0.34, 2.9), Vector3(78.42, 2.74, zc), cream, false)
	# roof line: a low flat parapet that steps up over the roller door, workshop
	_box(ext, Vector3(0.55, 0.45, 13.2), Vector3(79.78, 6.98, zc), dark, false)
	_box(ext, Vector3(0.62, 1.05, 5.2), Vector3(79.82, 7.28, gz), col.darkened(0.22), false)

func _front_plain(ext: Node3D, zc: float, col: Color, cream: Color, dark: Color) -> void :
	for side in [ - 1.0, 1.0]:
		var wz: float = zc + side * 4.9
		_win(ext, wz, 4.4, 2.2, 0.8, Color(0.16, 0.15, 0.17))
		_box(ext, Vector3(0.45, 0.18, 4.6), Vector3(79.7, 0.72, wz), cream, false)

func _workshop_bay(ext: Node3D, bz0: float, bz1: float) -> void :
	# one bay over the whole run, built to the same recipe as the bay that was
	# already there: same mouth line, same depth, same concrete back, same pad
	var bm: float = 76.60
	var bb: float = 79.92
	var bzc: float = (bz0 + bz1) * 0.5
	var bw: float = bz1 - bz0
	var steel: = Color(0.26, 0.26, 0.27)
	var galv: = Color(0.80, 0.82, 0.80)
	# solid at both ends: the walls run right back to the building, so nothing
	# shows through the bay from the road
	for wz in [bz0, bz1]:
		_box(ext, Vector3(80.20 - bm, 3.15, 0.16), Vector3((bm + 80.20) * 0.5, 1.575, wz), Color(0.58, 0.52, 0.46), true)
	_box(ext, Vector3(bb - bm, 0.16, bw), Vector3((bm + bb) * 0.5, 2.80, bzc), Color(0.20, 0.19, 0.20), true)
	# the back wall: warm painted concrete, a dark dado, a pale line where the two
	# paints meet
	_tbox(ext, Vector3(0.12, 2.80, bw), Vector3(bb, 1.40, bzc), "mg:Concrete", 1.5, Color(0.62, 0.55, 0.45), true)
	_tbox(ext, Vector3(0.12, 4.60 - 2.80, bw), Vector3(bb, (4.60 + 2.80) * 0.5, bzc), "mg:Concrete", 1.5, Color(0.62, 0.55, 0.45), true)
	_box(ext, Vector3(0.05, 0.75, bw), Vector3(bb - 0.09, 0.575, bzc), Color(0.38, 0.35, 0.31), false)
	_box(ext, Vector3(0.06, 0.04, bw - 0.30), Vector3(bb - 0.09, 0.97, bzc), Color(0.70, 0.66, 0.56), false)
	# the floor stands a step above the road: a painted pad with a kerb round it
	# and two guide lines, the same size as the pad next door
	_tbox(ext, Vector3(bb - bm, 0.06, bw), Vector3((bm + bb) * 0.5, 0.17, bzc), "mg:Concrete", 1.1, Color(0.54, 0.52, 0.48), false)
	_tbox(ext, Vector3(2.84, 0.03, 5.10), Vector3(78.28, 0.215, bzc), "mg:Concrete", 0.7, Color(0.25, 0.245, 0.235), false)
	_box(ext, Vector3(0.09, 0.04, 5.10), Vector3(76.82, 0.222, bzc), Color(0.66, 0.63, 0.58), false)
	for pz in [bzc - 2.59, bzc + 2.59]:
		_box(ext, Vector3(2.84, 0.04, 0.09), Vector3(78.28, 0.222, pz), Color(0.66, 0.63, 0.58), false)
	for pz in [bzc - 0.85, bzc + 0.85]:
		_box(ext, Vector3(2.66, 0.011, 0.11), Vector3(78.28, 0.2455, pz), Color(0.46, 0.45, 0.41), false)
	var oil: = _disc(ext, 0.34, 0.006, Vector3(78.14, 0.233, bzc - 1.20), Color(0.20, 0.19, 0.18))
	oil.scale = Vector3(1.0, 1.0, 1.4)
	# the mouth: steel jambs and a header
	for wz in [bz0, bz1]:
		_box(ext, Vector3(0.18, 2.94, 0.18), Vector3(bm, 1.47, wz), steel, false)
	_box(ext, Vector3(0.20, 0.22, bw + 0.30), Vector3(bm, 2.86, bzc), steel, false)
	# the roller shutter, rolled up in its housing, rails on the jambs
	for wz in [bz0 + 0.22, bz1 - 0.22]:
		_box(ext, Vector3(0.16, 2.46, 0.18), Vector3(76.22, 1.42, wz), galv, false)
		_box(ext, Vector3(0.06, 2.46, 0.06), Vector3(76.33, 1.42, wz), Color(0.20, 0.21, 0.22), false)
	_box(ext, Vector3(0.40, 0.30, bw - 0.50), Vector3(76.52, 2.60, bzc), Color(0.34, 0.35, 0.36), false)
	_box(ext, Vector3(0.42, 0.05, bw - 0.50), Vector3(76.52, 2.445, bzc), Color(0.16, 0.16, 0.17), false)
	# two strips under the ceiling, dimmer than they were: the bay is lit, not a
	# lightbox
	for lz in [bzc - 1.30, bzc + 1.30]:
		_box(ext, Vector3(2.60, 0.10, 0.32), Vector3(78.30, 2.72, lz), Color(0.18, 0.18, 0.19), false)
		_box(ext, Vector3(2.44, 0.03, 0.20), Vector3(78.30, 2.66, lz), Color(0.98, 0.94, 0.84), false, 0.40)
	var bl2: = OmniLight3D.new()
	bl2.position = Vector3(78.10, 2.48, bzc)
	bl2.light_color = Color(1.0, 0.94, 0.84)
	bl2.light_energy = 1.25
	bl2.omni_range = 5.4
	ext.add_child(bl2)
	# the bench and the pegboard against the back wall, where a man works
	# the bench is a frame, not a slab: four legs of the same section, so the two
	# ends look the same from every camera, and a shelf under it for the tools
	_tbox(ext, Vector3(0.62, 0.06, 1.40), Vector3(79.35, 0.88, bzc + 0.60), "shopfront", 1.2, Color(0.42, 0.32, 0.24))
	for lx in [79.12, 79.58]:
		for lz in [bzc + 0.00, bzc + 1.20]:
			_box(ext, Vector3(0.07, 0.83, 0.07), Vector3(lx, 0.435, lz), Color(0.28, 0.29, 0.31), false)
	_box(ext, Vector3(0.56, 0.04, 1.30), Vector3(79.35, 0.22, bzc + 0.60), Color(0.30, 0.31, 0.33), false)
	_box(ext, Vector3(0.05, 0.12, 1.28), Vector3(79.63, 0.79, bzc + 0.60), Color(0.33, 0.24, 0.17), false)
	_box(ext, Vector3(0.44, 0.10, 0.22), Vector3(79.38, 0.29, bzc + 0.35), Color(0.36, 0.30, 0.20), false)
	# a toolbox on the bench, so the bench has something on it
	_box(ext, Vector3(0.30, 0.14, 0.44), Vector3(79.40, 0.98, bzc + 1.12), Color(0.46, 0.15, 0.13), false)
	_box(ext, Vector3(0.06, 0.05, 0.20), Vector3(79.40, 1.075, bzc + 1.12), Color(0.22, 0.22, 0.24), false)
	# the pegboard: hardboard with a steel frame, and tools hanging off it. Three
	# pale slivers on a grey plate read as a small window with blinds, so every
	# tool here has its own silhouette: two spanners, a hammer, screwdrivers and
	# a pair of pliers
	_tbox(ext, Vector3(0.05, 0.95, 1.34), Vector3(79.83, 1.62, bzc + 0.60), "paint", 1.8, Color(0.60, 0.48, 0.33))
	for fy in [1.125, 2.115]:
		_box(ext, Vector3(0.06, 0.04, 1.40), Vector3(79.83, fy, bzc + 0.60), Color(0.27, 0.28, 0.30), false)
	for fz in [bzc - 0.08, bzc + 1.28]:
		_box(ext, Vector3(0.06, 0.99, 0.04), Vector3(79.83, 1.62, fz), Color(0.27, 0.28, 0.30), false)
	var steel_t: = Color(0.58, 0.60, 0.62)
	# two open ended spanners, hanging head up
	for sp in [[bzc + 0.22, 0.34, 0.10], [bzc + 0.44, 0.28, 0.085]]:
		var sph: float = float(sp[1])
		var spw: float = float(sp[2])
		var scy: float = 1.56
		_box(ext, Vector3(0.020, sph, 0.048), Vector3(79.77, scy, float(sp[0])), steel_t, false)
		for sgn in [-1.0, 1.0]:
			# a jaw at each end: a shoulder across, then two prongs standing off it,
			# so it reads as an open ended spanner and not as a white stick
			_box(ext, Vector3(0.024, 0.030, spw), Vector3(79.77, scy + sgn * (sph * 0.5 + 0.015), float(sp[0])), steel_t, false)
			for jz in [-1.0, 1.0]:
				_box(ext, Vector3(0.024, 0.044, 0.020), Vector3(79.77, scy + sgn * (sph * 0.5 + 0.052), float(sp[0]) + jz * (spw * 0.5 - 0.011)), steel_t, false)
	# a hammer, head up
	_box(ext, Vector3(0.022, 0.32, 0.032), Vector3(79.77, 1.44, bzc + 0.64), Color(0.56, 0.40, 0.24), false)
	_box(ext, Vector3(0.050, 0.075, 0.18), Vector3(79.77, 1.62, bzc + 0.64), Color(0.34, 0.35, 0.37), false)
	# three screwdrivers, handles up in their own colours
	for sd in [[bzc + 0.86, Color(0.62, 0.16, 0.14)], [bzc + 0.97, Color(0.16, 0.26, 0.52)], [bzc + 1.08, Color(0.66, 0.52, 0.14)]]:
		_box(ext, Vector3(0.034, 0.11, 0.034), Vector3(79.77, 1.66, float(sd[0])), sd[1], false)
		_box(ext, Vector3(0.013, 0.20, 0.013), Vector3(79.77, 1.50, float(sd[0])), steel_t, false)
	# pliers, splayed
	for pg in [-0.13, 0.13]:
		var pb: = _box(ext, Vector3(0.020, 0.22, 0.030), Vector3(79.77, 1.44, bzc + 0.08), steel_t, false)
		pb.rotation.x = float(pg)
		var ph: = _box(ext, Vector3(0.022, 0.10, 0.032), Vector3(79.77, 1.30, bzc + 0.08 - float(pg) * 0.55), Color(0.52, 0.16, 0.14), false)
		ph.rotation.x = float(pg)
	# a tyre stack in the other half of the bay
	for ty in range(3):
		var tm: = CylinderMesh.new()
		tm.top_radius = 0.32
		tm.bottom_radius = 0.32
		tm.height = 0.21
		tm.radial_segments = 14
		var tmi: = MeshInstance3D.new()
		tmi.mesh = tm
		tmi.material_override = _m(Color(0.13, 0.13, 0.14))
		tmi.position = Vector3(79.25, 0.32 + float(ty) * 0.21, bzc - 1.35)
		tmi.rotation.z = 0.09 * float(ty % 2)
		ext.add_child(tmi)

func _dress_vipers(ext: Node3D, zc: float) -> void :
	# The Vipers corner: a closed purple iron shutter, the name on the wall with a
	# rival's name struck through, graffiti, two purple cars parked on the pavement
	# at an angle, a burned car blocking the end of the street, crates and drums.
	var purple: = Color(0.44, 0.16, 0.58)
	var deep: = Color(0.24, 0.08, 0.32)
	var pale: = Color(0.72, 0.55, 0.82)
	# the mezzanine: the rear of the hall only goes up, so the street elevation
	# the road already has stays exactly as it is
	var MEZ_TOP: float = 2.35
	var MEZ_FRONT: float = 78.46
	var MEZ_UP: float = 4.60
	var MEZ_ST_X0: float = 76.95
	var MEZ_ST_Z: float = 0.0
	# the whole frontage is shut: one roller shutter, wall to wall, no glass
	# the shutter is up at the side door: a purple panel either side of the way in
	# and the roll drum over it. A wall to wall shutter left him standing at a
	# solid front with an enter prompt on it.
	var gap: = 0.95
	var panel: = 6.5 - gap
	# both halves of the front are workshop bays now, so the shutter that was
	# wall to wall across the left half has gone with the wall it hung on
	_box(ext, Vector3(0.32, 0.34, 1.50), Vector3(79.42, 2.86, zc + 0.30), deep, false)
	_box(ext, Vector3(0.16, 0.22, 13.2), Vector3(79.40, 0.11, zc), Color(0.3, 0.28, 0.3), false)
	# name on the wall, and the rival's name struck out next to it
	# the name goes on a cream plate with real contrast. Pale lilac on purple was
	# unreadable from the street, and the strike bar through MARABOUT read as a
	# beam running through the word rather than as a crossed out rival
	# the name plate that used to stand off the front wall above the old shutter is
	# gone: with the workshop bay carved out under it, the plate and its strike bars
	# hung in the bay's air space at mezzanine head height, and on the deck's back
	# wall they only ever showed edge on as a pale slab. The parapet above the canopy
	# carries the name for the street, and the trade lettering carries the workshop
	# neon over the door
	_box(ext, Vector3(0.10, 0.34, 2.2), Vector3(79.35, 4.35, zc), purple, false, 2.2)
	_box(ext, Vector3(0.14, 0.10, 2.4), Vector3(79.42, 4.55, zc), Color(0.12, 0.1, 0.14), false)
	# graffiti: this is a gang still fighting for the block, so it is everywhere
	# only the two panels south of the bay mouth stay: the bay is cut out of this
	# wall now, so the pair at +5.4 and +6.6 hung in the bay's air space above
	# the deck with nothing behind them
	var gz: = [-6.6, -5.4]
	for k in range(gz.size()):
		_box(ext, Vector3(0.06, 0.62 + 0.2 * (k % 2), 1.0 + 0.25 * (k % 2)), 
			Vector3(79.74, 3.25 + 0.28 * (k % 2), zc + float(gz[k])), pale if k % 2 == 0 else purple, false)
	# two of their cars, parked at an angle on the road edge, not on the pavement
	for side in [-1.0, 1.0]:
		var cz: float = zc + side * 5.6
		var yaw: float = side * 0.30
		var rig: = Node3D.new()
		rig.position = Vector3(67.6, 0.0, cz)
		rig.rotation.y = yaw
		ext.add_child(rig)
		_box(rig, Vector3(1.86, 0.52, 4.20), Vector3(0, 0.62, 0), purple, true)
		_box(rig, Vector3(1.72, 0.10, 4.10), Vector3(0, 0.90, 0), deep, false)
		_box(rig, Vector3(1.62, 0.50, 2.00), Vector3(0, 1.10, 0.10), deep, true)
		_box(rig, Vector3(1.54, 0.34, 1.86), Vector3(0, 1.13, 0.10), Color(0.10, 0.12, 0.16), false)
		_box(rig, Vector3(0.52, 0.16, 0.06), Vector3(0, 0.50, -2.12), Color(0.9, 0.88, 0.8), false, 0.5)
		_box(rig, Vector3(0.52, 0.16, 0.06), Vector3(0, 0.50, 2.12), Color(0.9, 0.88, 0.8), false, 0.5)
		for s in [-1.0, 1.0]:
			_box(rig, Vector3(0.34, 0.16, 0.06), Vector3(s * 0.62, 0.66, -2.12), Color(1.0, 0.95, 0.8), false, 1.2)
		for w in [[-0.94, -1.42], [0.94, -1.42], [-0.94, 1.42], [0.94, 1.42]]:
			var tyre: = CylinderMesh.new()
			tyre.top_radius = 0.34
			tyre.bottom_radius = 0.34
			tyre.height = 0.24
			var wm: = MeshInstance3D.new()
			wm.mesh = tyre
			wm.material_override = _m(Color(0.07, 0.07, 0.08))
			wm.position = Vector3(float(w[0]), 0.34, float(w[1]))
			wm.rotation.z = PI * 0.5
			rig.add_child(wm)
	# a burned car at the end of the street: the boundary of the block. Two dark
	# boxes on their own read as a bench, so it gets wheels, a collapsed roof and
	# ash on the panels that burned through
	var bz: float = zc - 9.6
	var charred: = Color(0.15, 0.14, 0.13)
	var ash: = Color(0.46, 0.44, 0.41)
	_box(ext, Vector3(1.8, 0.58, 3.9), Vector3(73.0, 0.42, bz), charred, true)
	_box(ext, Vector3(1.62, 0.34, 1.9), Vector3(73.0, 0.86, bz - 0.25), Color(0.10, 0.10, 0.10), true)
	_box(ext, Vector3(1.5, 0.05, 1.5), Vector3(73.0, 1.03, bz - 0.25), ash, false)
	_box(ext, Vector3(1.2, 0.04, 0.9), Vector3(73.0, 0.72, bz + 1.1), ash, false)
	for wz2 in [bz - 1.35, bz + 1.35]:
		for sx in [ - 0.86, 0.86]:
			var wheel: = CylinderMesh.new()
			wheel.top_radius = 0.3
			wheel.bottom_radius = 0.3
			wheel.height = 0.2
			var wmi: = MeshInstance3D.new()
			wmi.mesh = wheel
			wmi.material_override = _m(Color(0.08, 0.08, 0.08))
			wmi.rotation.z = PI * 0.5
			wmi.position = Vector3(73.0 + float(sx), 0.30, float(wz2))
			ext.add_child(wmi)
	# crates, drums, a table and a plastic chair
	_box(ext, Vector3(0.8, 0.8, 0.8), Vector3(78.6, 0.54, zc - 7.15), Color(0.45, 0.33, 0.2), true)
	_box(ext, Vector3(0.7, 0.7, 0.7), Vector3(78.7, 1.29, zc - 7.25), Color(0.42, 0.3, 0.18), true)
	_box(ext, Vector3(0.8, 0.8, 0.8), Vector3(78.5, 0.54, zc - 8.00), Color(0.45, 0.33, 0.2), true)
	var drum: = CylinderMesh.new()
	drum.top_radius = 0.32
	drum.bottom_radius = 0.32
	drum.height = 0.92
	var dm: = MeshInstance3D.new()
	dm.mesh = drum
	dm.material_override = _m(Color(0.34, 0.3, 0.28))
	dm.position = Vector3(78.9, 0.60, zc - 8.55)
	ext.add_child(dm)
	_box(ext, Vector3(0.8, 0.06, 0.8), Vector3(78.2, 0.72, zc - 7.05), Color(0.55, 0.5, 0.45), false)
	_box(ext, Vector3(0.06, 0.7, 0.06), Vector3(78.2, 0.36, zc - 7.05), Color(0.3, 0.3, 0.3), false)
	_box(ext, Vector3(0.5, 0.08, 0.5), Vector3(78.2, 0.45, zc - 7.75), Color(0.7, 0.7, 0.72), false)
	_box(ext, Vector3(0.5, 0.5, 0.06), Vector3(78.2, 0.7, zc - 8.00), Color(0.7, 0.7, 0.72), false)
	# --- the workshop: this is where work happens, so the street has to say so
	# before anyone walks up to it. The bay is a recess cut back into the frontage
	# with the trade named in Arabic over the mouth, and the canopy covers the
	# forecourt in front of it, its back edge meeting the wall.
	var steel: = Color(0.30, 0.32, 0.34)
	var rust: = Color(0.52, 0.33, 0.20)
	var amber: = Color(0.95, 0.68, 0.18)
	var bay_z0: float = zc + 1.0
	var bay_z1: float = zc + 7.0
	var bay_zc: float = zc + 4.0
	# the stair lands at the south end of the deck it serves
	MEZ_ST_Z = bay_z0 + 0.55
	var bay_mouth: float = 76.60
	var bay_back: float = 79.92
	var bay_mid: float = (bay_mouth + bay_back) * 0.5
	# the recess itself: two side walls, a ceiling, a dark back against the
	# building, and a concrete floor a step up from the pavement
	for wz in [bay_z0, bay_z1]:
		_box(ext, Vector3(bay_back - bay_mouth, 2.80, 0.18), Vector3(bay_mid, 1.40, wz), Color(0.50, 0.45, 0.41), true)
	_box(ext, Vector3(bay_back - 76.90, 4.52 - 2.80, 0.18), Vector3((76.90 + bay_back) * 0.5, (4.52 + 2.80) * 0.5, bay_z0), Color(0.50, 0.45, 0.41), true)
	_box(ext, Vector3(bay_back - 77.10, 4.52 - 2.80, 0.18), Vector3((77.10 + bay_back) * 0.5, (4.52 + 2.80) * 0.5, bay_z1), Color(0.50, 0.45, 0.41), true)
	_box(ext, Vector3(77.10 - bay_mouth, 0.16, bay_z1 - bay_z0 - 0.10), Vector3((bay_mouth + 77.10) * 0.5, 2.80, (bay_z0 + 0.10 + bay_z1) * 0.5), Color(0.20, 0.19, 0.20), true)
	_box(ext, Vector3(76.90 - bay_mouth, 0.16, 1.00), Vector3((bay_mouth + 76.90) * 0.5, 2.80, 361.50), Color(0.20, 0.19, 0.20), true)
	# the raised rear roof and the stairwell roof over it
	var mez_slope: float = atan2(MEZ_UP - 4.30, bay_back - 77.10)
	var mez_rl: float = sqrt(pow(bay_back - 77.10, 2.0) + pow(MEZ_UP - 4.30, 2.0))
	var blk_z0: float = bay_z0
	var blk_z1: float = zc + 7.8
	var blk_zc: float = (blk_z0 + blk_z1) * 0.5
	var mez_roof: = _box(ext, Vector3(mez_rl, 0.16, blk_z1 - blk_z0), Vector3((77.10 + bay_back) * 0.5, (4.30 + MEZ_UP) * 0.5 - 0.08, blk_zc), Color(0.24, 0.23, 0.24), true)
	mez_roof.rotation.z = mez_slope
	mez_roof.name = "mezroof"
	_box(ext, Vector3(77.10 - 76.90, 0.16, 1.00), Vector3((76.90 + 77.10) * 0.5, 4.30 - 0.08, MEZ_ST_Z), Color(0.24, 0.23, 0.24), true)
	# the void between the low ceiling and the canopy is filled solid: it was open
	# to the sky over the mouth and daylight showed through it from inside
	_box(ext, Vector3(77.10 - bay_mouth, 3.54 - 2.88, blk_z1 - blk_z0), Vector3((bay_mouth + 77.10) * 0.5, (3.54 + 2.88) * 0.5, blk_zc), Color(0.20, 0.19, 0.20), true)
	# the step face over the low ceiling: from the floor this is the change in
	# height, and it is the only place the roof reads as stepped
	_box(ext, Vector3(77.10 - 76.90, MEZ_UP - 2.88, 0.12), Vector3((76.90 + 77.10) * 0.5, (MEZ_UP + 2.88) * 0.5, bay_z0 + 0.10), Color(0.30, 0.30, 0.31), true)
	# and the face of the step over the low ceiling, all the way across
	# the face of the extension: dark fascia returning down to meet the canopy,
	# with a pale coping line along the top so it reads as built, not broken
	_box(ext, Vector3(0.16, 4.30 - 3.54, blk_z1 - blk_z0), Vector3(77.10, (4.30 + 3.54) * 0.5, blk_zc), Color(0.13, 0.13, 0.14), true)
	_box(ext, Vector3(0.26, 0.07, blk_z1 - blk_z0), Vector3(77.10, 4.33, blk_zc), Color(0.33, 0.34, 0.36), false)
	# the back wall is a wall, not a lightbox: warm painted concrete with a dark
	# dado band along the bottom and a pale line where the two paints meet
	_tbox(ext, Vector3(0.12, 2.80, blk_z1 - blk_z0), Vector3(bay_back, 1.40, blk_zc), "mg:Concrete", 1.5, Color(0.62, 0.55, 0.45), true)
	_tbox(ext, Vector3(0.12, MEZ_UP - 2.80, blk_z1 - blk_z0), Vector3(bay_back, (MEZ_UP + 2.80) * 0.5, blk_zc), "mg:Concrete", 1.5, Color(0.62, 0.55, 0.45), true)
	_box(ext, Vector3(0.05, 0.75, blk_z1 - blk_z0), Vector3(bay_back - 0.09, 0.575, blk_zc), Color(0.38, 0.35, 0.31), false)
	_box(ext, Vector3(0.06, 0.04, 6.20), Vector3(bay_back - 0.09, 0.97, bay_zc), Color(0.70, 0.66, 0.56), false)
	# the wall under the deck was a flat colour and read as a slab, so it is a
	# store now: a parts shelf on brackets, loaded, along the back of the bay
	_box(ext, Vector3(0.30, 0.05, 2.60), Vector3(79.71, 1.55, bay_zc + 0.90), Color(0.34, 0.35, 0.37), false)
	for sb in [bay_zc - 0.20, bay_zc + 2.00]:
		_box(ext, Vector3(0.28, 0.04, 0.05), Vector3(79.71, 1.48, float(sb)), Color(0.30, 0.31, 0.33), false)
	for pt in [[bay_zc + 0.10, Vector3(0.24, 0.12, 0.30), Color(0.26, 0.27, 0.29)], [bay_zc + 0.70, Vector3(0.20, 0.10, 0.22), Color(0.18, 0.26, 0.40)], [bay_zc + 1.35, Vector3(0.22, 0.18, 0.26), Color(0.42, 0.18, 0.15)], [bay_zc + 2.00, Vector3(0.24, 0.10, 0.30), Color(0.58, 0.55, 0.46)]]:
		var pv: Vector3 = pt[1]
		_box(ext, pv, Vector3(79.70, 1.575 + pv.y * 0.5, float(pt[0])), pt[2], false)
	_tbox(ext, Vector3(bay_back - bay_mouth, 0.06, 6.20), Vector3(bay_mid, 0.17, bay_zc), "mg:Concrete", 1.1, Color(0.54, 0.52, 0.48), false)
	# the mouth: a steel frame round the opening, so it reads as a way in
	for wz in [bay_z0, bay_z1]:
		_box(ext, Vector3(0.18, 2.94, 0.20), Vector3(bay_mouth, 1.47, wz), Color(0.26, 0.26, 0.27), false)
	_box(ext, Vector3(0.20, 0.22, 6.30), Vector3(bay_mouth, 2.86, bay_zc), Color(0.26, 0.26, 0.27), false)
	# the canopy over the forecourt, back edge on the wall. It is wider than the
	# opening so both posts stand clear of the bay and never cross the car
	var cn_z0: float = zc - 6.90
	var cn_z1: float = bay_z1 + 0.55
	var cn_zc: float = (cn_z0 + cn_z1) * 0.5
	var cn_len: float = cn_z1 - cn_z0
	_box(ext, Vector3(5.10, 0.16, cn_len), Vector3(77.45, 3.62, cn_zc), Color(0.22, 0.21, 0.22), true)
	for wz in [cn_z0 + 0.14, bay_z0 - 0.55, bay_z1 + 0.55, zc - 3.60]:
		_box(ext, Vector3(0.14, 3.56, 0.14), Vector3(75.05, 1.78, wz), Color(0.26, 0.26, 0.27), false)
	# the trade on the canopy edge, one band across both mouths, so from the kerb
	# it is one roof over two bays
	_box(ext, Vector3(0.16, 0.70, cn_len), Vector3(74.95, 3.28, cn_zc), Color(0.10, 0.10, 0.11), true)
	_text3d(ext, "ورشة وكهرباء سيارات", Vector3(74.85, 3.28, cn_zc), -90.0, 86, amber)
	# a lamp under the canopy over the mouth, so the shutter and its rails have
	# light on the face the street sees
	_box(ext, Vector3(0.40, 0.05, 0.40), Vector3(75.95, 3.50, bay_zc), Color(0.18, 0.18, 0.19), false)
	var mouthlamp: = _box(ext, Vector3(0.26, 0.12, 0.26), Vector3(75.95, 3.44, bay_zc), Color(1.0, 0.92, 0.74), false, 1.3)
	mouthlamp.name = "bayshut"
	_keep("shutter", mouthlamp)
	var mouth_light: = OmniLight3D.new()
	mouth_light.position = Vector3(75.95, 3.28, bay_zc)
	mouth_light.light_color = Color(1.0, 0.90, 0.74)
	mouth_light.light_energy = 1.3
	mouth_light.omni_range = 6.5
	mouth_light.name = "bayshut"
	_keep("shutter", mouth_light)
	ext.add_child(mouth_light)
	# two strips under the ceiling: the bay is lit, not a hole
	# the strips read as cream beams from below, so they sit in a dark housing and
	# burn lower: the light on the floor is the point, not the fitting
	for lz in [bay_zc - 1.60, bay_zc + 1.60]:
		_box(ext, Vector3(2.96, 0.10, 0.36), Vector3(78.30, 2.72, lz), Color(0.18, 0.18, 0.19), false)
		_box(ext, Vector3(2.80, 0.03, 0.22), Vector3(78.30, 2.66, lz), Color(0.98, 0.94, 0.84), false, 0.45)
	var bay_light: = OmniLight3D.new()
	bay_light.position = Vector3(78.20, 2.55, bay_zc)
	bay_light.light_color = Color(1.0, 0.94, 0.84)
	bay_light.light_energy = 1.5
	bay_light.omni_range = 6.0
	ext.add_child(bay_light)
	# the bay is empty: no car of ours standing in it. What is left is the garage
	# itself, ready for the car he drives in.
	# a painted pad on the floor with two guide lines, the way a real bay is marked
	var pad: = _tbox(ext, Vector3(2.84, 0.03, 5.10), Vector3(78.28, 0.215, bay_zc), "mg:Concrete", 0.7, Color(0.25, 0.245, 0.235), false)
	pad.name = "baypad"
	_keep("pad", pad)
	# a pale kerb round the pad: the value step alone did not read at street distance
	for padx in [76.82]:
		var kx: = _box(ext, Vector3(0.09, 0.04, 5.10), Vector3(float(padx), 0.222, bay_zc), Color(0.66, 0.63, 0.58), false)
		kx.name = "baypad"
		_keep("pad", kx)
	for padz in [bay_zc - 2.59, bay_zc + 2.59]:
		var kz: = _box(ext, Vector3(2.84, 0.04, 0.09), Vector3(78.28, 0.222, float(padz)), Color(0.66, 0.63, 0.58), false)
		kz.name = "baypad"
		_keep("pad", kz)
	# oil where the last car sat, and scuffs from tyres: a clean floor is a floor
	# nobody has worked on
	var oil_a: = _disc(ext, 0.42, 0.006, Vector3(78.10, 0.233, bay_zc - 0.95), Color(0.20, 0.19, 0.18))
	oil_a.scale = Vector3(1.0, 1.0, 1.5)
	var oil_d: = _disc(ext, 0.16, 0.006, Vector3(78.42, 0.233, bay_zc - 0.62), Color(0.19, 0.18, 0.17))
	oil_d.name = "baypad"
	_keep("pad", oil_d)
	var oil_e: = _disc(ext, 0.13, 0.006, Vector3(77.72, 0.233, bay_zc + 0.92), Color(0.20, 0.19, 0.18))
	oil_e.name = "baypad"
	_keep("pad", oil_e)
	oil_a.name = "baypad"
	_keep("pad", oil_a)
	var oil_b: = _disc(ext, 0.30, 0.006, Vector3(78.52, 0.233, bay_zc + 1.30), Color(0.19, 0.18, 0.17))
	oil_b.scale = Vector3(1.0, 1.0, 1.3)
	oil_b.name = "baypad"
	_keep("pad", oil_b)
	var oil_c: = _disc(ext, 0.26, 0.006, Vector3(77.86, 0.233, bay_zc + 0.60), Color(0.20, 0.19, 0.18))
	oil_c.scale = Vector3(1.6, 1.0, 1.0)
	oil_c.name = "baypad"
	_keep("pad", oil_c)
	for padz in [bay_zc - 0.85, bay_zc + 0.85]:
		var gline: = _box(ext, Vector3(2.66, 0.011, 0.11), Vector3(78.28, 0.2455, float(padz)), Color(0.46, 0.45, 0.41), false)
		gline.name = "baypad"
		_keep("pad", gline)
	# the apron: a ramp up from the road to the bay floor, which stands 0.20 proud
	# of it, and a line across the mouth so the edge reads
	var ramp: = _box(ext, Vector3(1.34, 0.05, 5.60), Vector3(75.95, 0.105, bay_zc), Color(0.46, 0.44, 0.42), false)
	ramp.rotation.z = 0.150
	ramp.name = "bayramp"
	_keep("ramp", ramp)
	var lip: = _box(ext, Vector3(0.16, 0.02, 5.60), Vector3(76.58, 0.240, bay_zc), Color(0.80, 0.78, 0.71), false)
	lip.name = "bayramp"
	_keep("ramp", lip)
	# --- the extra bay, on the same wall line, over what was the purple shutter
	# --- run: one mouth, wide enough for a car, not two alcoves
	var nb0: float = zc - 6.50
	var nb1: float = zc - 0.95
	_workshop_bay(ext, nb0, nb1)
	# a lamp under the canopy over the new mouth, same as the one next door
	_box(ext, Vector3(0.40, 0.05, 0.40), Vector3(75.95, 3.50, (nb0 + nb1) * 0.5), Color(0.18, 0.18, 0.19), false)
	_box(ext, Vector3(0.26, 0.12, 0.26), Vector3(75.95, 3.44, (nb0 + nb1) * 0.5), Color(1.0, 0.92, 0.74), false, 1.3)
	var cl: = OmniLight3D.new()
	cl.position = Vector3(75.95, 3.24, (nb0 + nb1) * 0.5)
	cl.light_color = Color(1.0, 0.90, 0.74)
	cl.light_energy = 1.3
	cl.omni_range = 6.0
	ext.add_child(cl)
	# one man working in the bay, at the bench
	_gang_member(ext, Vector3(78.85, 0.20, nb0 + 1.55), PI * 0.52, Color(0.17, 0.15, 0.19))
	# the roller shutter, rolled up in its housing: the bay is open, and it reads as
	# a garage door rather than as a hole in the wall
	# the rails stand in front of the frame in galvanised steel: the old ones sat
	# inside the opening and vanished, so the mouth read as a plain grey frame
	var galv: = Color(0.80, 0.82, 0.80)
	var shut_rail_l: = _box(ext, Vector3(0.16, 2.46, 0.20), Vector3(76.22, 1.42, bay_z0 + 0.22), galv, false)
	shut_rail_l.name = "bayshut"
	_keep("shutter", shut_rail_l)
	var shut_rail_r: = _box(ext, Vector3(0.16, 2.46, 0.20), Vector3(76.22, 1.42, bay_z1 - 0.22), galv, false)
	shut_rail_r.name = "bayshut"
	_keep("shutter", shut_rail_r)
	for rz in [bay_z0 + 0.22, bay_z1 - 0.22]:
		var ch: = _box(ext, Vector3(0.06, 2.46, 0.07), Vector3(76.33, 1.42, float(rz)), Color(0.20, 0.21, 0.22), false)
		ch.name = "bayshut"
		_keep("shutter", ch)
	var shut_box: = _box(ext, Vector3(0.40, 0.30, 6.20), Vector3(76.52, 2.60, bay_zc), Color(0.34, 0.35, 0.36), false)
	_box(ext, Vector3(0.42, 0.05, 6.20), Vector3(76.52, 2.445, bay_zc), Color(0.16, 0.16, 0.17), false)
	shut_box.name = "bayshut"
	_keep("shutter", shut_box)
	var shut_roll: = _disc(ext, 0.18, 5.86, Vector3(76.56, 2.20, bay_zc), Color(0.52, 0.53, 0.51), -1.0)
	shut_roll.rotation.x = PI * 0.5
	shut_roll.name = "bayshut"
	_keep("shutter", shut_roll)
	# the door itself, open a hand's width and hanging off the roll: a rolled up
	# drum on its own never read as a door from the street
	var shut_curt: = _box(ext, Vector3(0.07, 0.10, 5.86), Vector3(76.53, 2.39, bay_zc), Color(0.40, 0.41, 0.40), false)
	shut_curt.name = "bayshut"
	_keep("shutter", shut_curt)
	for sy in [2.36, 2.42]:
		var slat: = _box(ext, Vector3(0.09, 0.02, 5.86), Vector3(76.53, sy, bay_zc), Color(0.30, 0.31, 0.32), false)
		slat.name = "bayshut"
		_keep("shutter", slat)
	var shut_bar: = _box(ext, Vector3(0.10, 0.05, 5.86), Vector3(76.53, 2.335, bay_zc), Color(0.66, 0.68, 0.66), false)
	shut_bar.name = "bayshut"
	_keep("shutter", shut_bar)
	# one bright thing inside, against a street that stays darker: a lit panel on
	# the back wall and a lamp under the ceiling, both warm
	for bz2 in [bay_zc - 1.05, bay_zc + 1.05]:
		var br: = _box(ext, Vector3(0.10, 0.10, 0.12), Vector3(79.80, 2.10, float(bz2)), Color(0.24, 0.24, 0.25), false)
		br.name = "bayglow"
		_keep("glow", br)
	var glow: = _box(ext, Vector3(0.09, 0.09, 2.20), Vector3(79.78, 2.10, bay_zc), Color(0.96, 0.94, 0.86), false, 0.9)
	glow.name = "bayglow"
	_keep("glow", glow)
	var inner: = OmniLight3D.new()
	inner.position = Vector3(78.95, 2.30, bay_zc)
	inner.light_color = Color(1.0, 0.94, 0.84)
	inner.light_energy = 1.7
	inner.omni_range = 7.5
	inner.name = "bayglow"
	_keep("glow", inner)
	ext.add_child(inner)
	# the two post lift, empty and waiting, arms down so a car drives straight over
	for lz in [bay_zc - 1.46, bay_zc + 1.46]:
		var post: = _box(ext, Vector3(0.26, 2.03, 0.26), Vector3(78.30, 1.245, float(lz)), Color(0.30, 0.32, 0.34), false)
		post.name = "baylift"
		_keep("lift", post)
		# the carriage is a collar that wraps the post on three sides, open to the
		# wall, so the post is seen above it and the yellow reads as a slider on a
		# post rather than a bucket with the post cut off at its rim
		var carr_f: = _box(ext, Vector3(0.07, 0.46, 0.44), Vector3(78.30 - 0.165, 0.43, float(lz)), Color(0.92, 0.72, 0.18), false)
		carr_f.name = "baylift"
		_keep("lift", carr_f)
		for cz in [ - 0.19, 0.19]:
			var carr_s: = _box(ext, Vector3(0.30, 0.46, 0.06), Vector3(78.30 - 0.05, 0.43, float(lz) + cz), Color(0.86, 0.67, 0.17), false)
			carr_s.name = "baylift"
			_keep("lift", carr_s)
	var lift_beam: = _box(ext, Vector3(0.28, 0.20, 3.34), Vector3(78.30, 2.36, bay_zc), Color(0.20, 0.22, 0.26), false)
	lift_beam.name = "baylift"
	_keep("lift", lift_beam)
	# a light edge along the top of the bar so it stands on its own against the
	# shutter housing instead of merging into it
	var beam_edge: = _box(ext, Vector3(0.03, 0.06, 3.34), Vector3(78.30 - 0.145, 2.40, bay_zc), Color(0.80, 0.82, 0.80), false)
	beam_edge.name = "baylift"
	_keep("lift", beam_edge)
	# the four arms: a two post lift with no arms is a yellow box on a post. Two
	# arms off each carriage, reaching in under the sills, with a flat pad on the
	# tip of each one, flush with the arm's end and no wider than the arm
	var lift_arms: = [[77.80, bay_zc + 1.24, - 0.4156], [78.80, bay_zc + 1.24, 0.4156], 
			[77.80, bay_zc - 1.24, 0.4156], [78.80, bay_zc - 1.24, - 0.4156]]
	for a in lift_arms:
		var ax: float = float(a[0])
		var az: float = float(a[1])
		var ay: float = float(a[2])
		# the shadow the arm throws on the pad, kept below the painted line so the
		# two never share a surface and fight over the pixels
		var arm_sh: = _box(ext, Vector3(1.08, 0.005, 0.24), Vector3(ax, 0.2345, az), Color(0.11, 0.10, 0.09), false)
		arm_sh.rotation.y = ay
		arm_sh.name = "baylift"
		_keep("lift", arm_sh)
		var arm: = _box(ext, Vector3(1.0925, 0.13, 0.18), Vector3(ax, 0.44, az), Color(0.48, 0.50, 0.52), false)
		arm.rotation.y = ay
		arm.name = "baylift"
		_keep("lift", arm)
		# which end of the arm is the far one, away from its own post
		var half: Vector3 = Vector3(cos(ay), 0.0, - sin(ay)) * 0.546
		var e1: Vector3 = Vector3(ax, 0.0, az) + half
		var e2: Vector3 = Vector3(ax, 0.0, az) - half
		var post_pt: Vector3 = Vector3(78.30, 0.0, bay_zc + (1.46 if az > bay_zc else - 1.46))
		var tip: Vector3 = e1 if e1.distance_to(post_pt) > e2.distance_to(post_pt) else e2
		var dir: Vector3 = (tip - post_pt).normalized()
		var pad_at: Vector3 = tip - dir * 0.12
		var lpad: = _box(ext, Vector3(0.24, 0.045, 0.17), Vector3(pad_at.x, 0.5275, pad_at.z), Color(0.88, 0.68, 0.16), false)
		lpad.rotation.y = ay
		lpad.name = "baylift"
		_keep("lift", lpad)
	# --- the mezzanine: the hangout half, over the back of the hall -----------
	# The street is not touched: only the rear of the hall goes up, the deck sits
	# on that raised section, and it looks down over the edge of the low ceiling
	# onto the bay floor and the lift. Steel plate on a beam frame, carried on two
	# posts at the front edge and a ledger on the back wall.
	var mez_steel: = Color(0.30, 0.31, 0.33)
	var mez_dark: = Color(0.22, 0.22, 0.24)
	var mez_rail: = Color(0.34, 0.35, 0.37)
	var mez_half: float = (MEZ_FRONT + bay_back) * 0.5
	var mez_len: float = bay_z1 - bay_z0 - 0.20
	var mz_slab: = _tbox(ext, Vector3(bay_back - MEZ_FRONT - 0.04, 0.12, mez_len), Vector3(mez_half, MEZ_TOP - 0.06, bay_zc), "metal", 1.8, Color(0.33, 0.34, 0.36), true)
	mz_slab.name = "mezdeck"
	_keep("mezz", mz_slab)
	var mz_beam: = _box(ext, Vector3(0.12, 0.20, mez_len), Vector3(MEZ_FRONT + 0.06, MEZ_TOP - 0.24, bay_zc), mez_dark, true)
	mz_beam.name = "mezdeck"
	_keep("mezz", mz_beam)
	_box(ext, Vector3(0.10, 0.20, mez_len), Vector3(bay_back - 0.06, MEZ_TOP - 0.24, bay_zc), mez_dark, false)
	for mz_p in [bay_zc - 2.55, bay_zc + 2.55]:
		var mz_post: = _box(ext, Vector3(0.10, MEZ_TOP - 0.34, 0.10), Vector3(MEZ_FRONT + 0.06, (MEZ_TOP - 0.34) * 0.5, float(mz_p)), mez_steel, true)
		mz_post.name = "mezdeck"
		_keep("mezz", mz_post)
		_box(ext, Vector3(0.20, 0.03, 0.20), Vector3(MEZ_FRONT + 0.06, 0.245, float(mz_p)), mez_dark, false)
	for mz_j in range(6):
		_box(ext, Vector3(bay_back - MEZ_FRONT - 0.10, 0.08, 0.09), Vector3(mez_half, MEZ_TOP - 0.16, bay_z0 + 0.55 + float(mz_j) * 0.94), mez_steel, false)
	# the rail along the front edge, and a rail across each end of the deck
	for mz_r in range(6):
		var mz_rp: = _box(ext, Vector3(0.06, 1.02, 0.06), Vector3(MEZ_FRONT + 0.06, MEZ_TOP + 0.51, bay_z0 + 0.30 + float(mz_r) * 1.06), mez_rail, true)
		mz_rp.name = "mezrail"
		_keep("mezz", mz_rp)
	_box(ext, Vector3(0.08, 0.06, mez_len), Vector3(MEZ_FRONT + 0.06, MEZ_TOP + 1.00, bay_zc), mez_rail, true)
	_box(ext, Vector3(0.06, 0.05, mez_len), Vector3(MEZ_FRONT + 0.06, MEZ_TOP + 0.54, bay_zc), mez_rail, false)
	_box(ext, Vector3(0.05, 0.12, mez_len), Vector3(MEZ_FRONT + 0.06, MEZ_TOP + 0.08, bay_zc), mez_rail, false)
	for mz_e in [bay_z0 + 0.14, bay_z1 - 0.14]:
		_box(ext, Vector3(bay_back - MEZ_FRONT - 0.14, 0.06, 0.06), Vector3(mez_half, MEZ_TOP + 1.00, float(mz_e)), mez_rail, false)
		_box(ext, Vector3(0.06, 0.06, 0.06), Vector3(bay_back - 0.10, MEZ_TOP + 0.51, float(mz_e)), mez_rail, false)
	# the stair: steep, against the south wall, so it takes no floor out of the bay
	var st_x1: float = MEZ_FRONT + 0.06
	var st_n: int = 10
	var st_dx: float = (st_x1 - MEZ_ST_X0) / float(st_n)
	var st_dy: float = (MEZ_TOP - 0.23) / float(st_n)
	for st_i in range(st_n):
		var st_tr: = _box(ext, Vector3(st_dx + 0.03, 0.05, 0.80), Vector3(MEZ_ST_X0 + st_dx * (float(st_i) + 0.5), 0.23 + st_dy * (float(st_i) + 1.0) - 0.02, MEZ_ST_Z), mez_steel, true)
		st_tr.name = "mezstair"
		_keep("mezz", st_tr)
	var st_len: float = sqrt(pow(st_x1 - MEZ_ST_X0, 2.0) + pow(MEZ_TOP - 0.23, 2.0))
	var st_ang: float = atan2(MEZ_TOP - 0.23, st_x1 - MEZ_ST_X0)
	for st_z in [MEZ_ST_Z - 0.42, MEZ_ST_Z + 0.42]:
		var st_st: = _box(ext, Vector3(st_len, 0.16, 0.05), Vector3((MEZ_ST_X0 + st_x1) * 0.5, (0.23 + MEZ_TOP) * 0.5 - 0.09, float(st_z)), mez_dark, true)
		st_st.rotation.z = st_ang
	var st_hr: = _box(ext, Vector3(st_len, 0.05, 0.05), Vector3((MEZ_ST_X0 + st_x1) * 0.5, (0.23 + MEZ_TOP) * 0.5 + 0.92, MEZ_ST_Z + 0.42), mez_rail, true)
	st_hr.rotation.z = st_ang
	_box(ext, Vector3(0.05, 1.00, 0.05), Vector3(MEZ_ST_X0 + 0.06, 0.73, MEZ_ST_Z + 0.42), mez_rail, false)
	_box(ext, Vector3(0.05, 1.00, 0.05), Vector3(st_x1 - 0.06, MEZ_TOP + 0.50, MEZ_ST_Z + 0.42), mez_rail, false)
	# up there: a rug, a couch on the back wall, a crate table with two bottles, a
	# crate to sit on, the poster, a bulb over it. Someone uses this, it is not a
	# shelf with a rail round it.
	_tbox(ext, Vector3(0.98, 0.012, 3.30), Vector3(79.24, MEZ_TOP + 0.008, bay_zc + 0.30), "paint", 1.3, Color(0.32, 0.15, 0.38), false)
	# the couch: a plinth, two seat cushions with real depth, a back that stands
	# above the arms, two arms, and two back cushions. Three blocks in a row read
	# as three boxes, so every part has its own height and its own tone
	_box(ext, Vector3(0.70, 0.12, 1.90), Vector3(79.50, MEZ_TOP + 0.06, bay_zc + 0.60), Color(0.22, 0.09, 0.26), true)
	for sc in [bay_zc + 0.16, bay_zc + 1.04]:
		_box(ext, Vector3(0.56, 0.16, 0.86), Vector3(79.44, MEZ_TOP + 0.20, float(sc)), Color(0.40, 0.20, 0.46), false)
	_box(ext, Vector3(0.16, 0.72, 1.90), Vector3(79.80, MEZ_TOP + 0.42, bay_zc + 0.60), Color(0.30, 0.13, 0.36), true)
	for bc in [bay_zc + 0.16, bay_zc + 1.04]:
		_box(ext, Vector3(0.14, 0.36, 0.84), Vector3(79.70, MEZ_TOP + 0.42, float(bc)), Color(0.44, 0.24, 0.50), false)
	for ac in [bay_zc - 0.38, bay_zc + 1.58]:
		_box(ext, Vector3(0.70, 0.32, 0.18), Vector3(79.50, MEZ_TOP + 0.26, float(ac)), Color(0.28, 0.12, 0.34), false)
	_box(ext, Vector3(0.46, 0.24, 0.58), Vector3(78.86, MEZ_TOP + 0.12, bay_zc - 1.10), Color(0.40, 0.29, 0.18), true)
	_box(ext, Vector3(0.44, 0.02, 0.56), Vector3(78.86, MEZ_TOP + 0.25, bay_zc - 1.10), Color(0.52, 0.40, 0.26), false)
	for mz_b in [[-0.14, 0.10], [0.12, -0.08]]:
		var mz_bot: = CylinderMesh.new()
		mz_bot.top_radius = 0.035
		mz_bot.bottom_radius = 0.045
		mz_bot.height = 0.24
		var mz_bm: = MeshInstance3D.new()
		mz_bm.mesh = mz_bot
		mz_bm.material_override = _m(Color(0.22, 0.36, 0.20))
		mz_bm.position = Vector3(78.86 + float(mz_b[0]), MEZ_TOP + 0.37, bay_zc - 1.10 + float(mz_b[1]))
		ext.add_child(mz_bm)
	_box(ext, Vector3(0.44, 0.42, 0.44), Vector3(78.92, MEZ_TOP + 0.21, bay_zc + 2.30), Color(0.42, 0.31, 0.19), true)
	_box(ext, Vector3(0.40, 0.36, 0.40), Vector3(79.02, MEZ_TOP + 0.18, bay_zc + 2.55), Color(0.46, 0.35, 0.22), true)
	_box(ext, Vector3(0.03, 0.70, 0.03), Vector3(78.95, MEZ_UP - 0.35, bay_zc + 0.10), Color(0.14, 0.14, 0.15), false)
	var mz_shade: = CylinderMesh.new()
	mz_shade.top_radius = 0.06
	mz_shade.bottom_radius = 0.22
	mz_shade.height = 0.16
	var mz_sm: = MeshInstance3D.new()
	mz_sm.mesh = mz_shade
	mz_sm.material_override = _texmat("metal", 1.2, Color(0.42, 0.38, 0.34))
	mz_sm.position = Vector3(78.95, MEZ_UP - 0.78, bay_zc + 0.10)
	ext.add_child(mz_sm)
	var mz_bulb: = _box(ext, Vector3(0.10, 0.10, 0.10), Vector3(78.95, MEZ_UP - 0.90, bay_zc + 0.10), Color(1.0, 0.88, 0.62), false, 2.4)
	mz_bulb.name = "mezlight"
	var mz_light: = OmniLight3D.new()
	mz_light.position = Vector3(78.95, MEZ_TOP + 1.20, bay_zc + 0.10)
	mz_light.light_color = Color(1.0, 0.88, 0.66)
	mz_light.light_energy = 2.4
	mz_light.omni_range = 8.5
	mz_light.name = "mezlight"
	_keep("mezz", mz_light)
	ext.add_child(mz_light)
	var mz_under: = _box(ext, Vector3(1.10, 0.05, 0.10), Vector3(79.20, MEZ_TOP - 0.16, bay_zc + 0.30), Color(1.0, 0.92, 0.72), false, 0.8)
	mz_under.name = "mezlight"
	# a second, dimmer pool at the south end of the deck, where the stair arrives:
	# the pendant only lit the middle and that corner went to black
	var mz_slight: = OmniLight3D.new()
	mz_slight.position = Vector3(78.90, MEZ_TOP + 0.85, bay_zc - 2.10)
	mz_slight.light_color = Color(1.0, 0.90, 0.72)
	mz_slight.light_energy = 0.75
	mz_slight.omni_range = 3.8
	mz_slight.name = "mezlight"
	_keep("mezz", mz_slight)
	ext.add_child(mz_slight)
	var mz_ulight: = OmniLight3D.new()
	mz_ulight.position = Vector3(79.20, MEZ_TOP - 0.45, bay_zc + 0.30)
	mz_ulight.light_color = Color(1.0, 0.92, 0.78)
	mz_ulight.light_energy = 0.75
	mz_ulight.omni_range = 3.2
	ext.add_child(mz_ulight)
	# nobody stands on the deck: at 1.46 m deep with a 1 m rail, any man up here
	# fills the frame from every angle and the couch behind him is lost, so the
	# mezzanine is read through what is on it, not who is on it
	var body_col: = Color(0.46, 0.19, 0.16)
	# the engine, out on the floor of the bay in front of the car
	# a stack of tyres in the corner of the bay, in front of the car's rear wheel:
	# on the workshop floor, where they belong, and out of the walk
	for h in range(3):
		var ty: = CylinderMesh.new()
		ty.top_radius = 0.40
		ty.bottom_radius = 0.40
		ty.height = 0.22
		var tm: = MeshInstance3D.new()
		tm.mesh = ty
		tm.material_override = _m(Color(0.09, 0.09, 0.10))
		tm.position = Vector3(77.05, 0.34 + 0.22 * float(h), bay_zc + 2.25)
		ext.add_child(tm)
	var hub2: = CylinderMesh.new()
	hub2.top_radius = 0.16
	hub2.bottom_radius = 0.16
	hub2.height = 0.70
	var hm2: = MeshInstance3D.new()
	hm2.mesh = hub2
	hm2.material_override = _m(Color(0.55, 0.55, 0.53))
	hm2.position = Vector3(77.05, 0.58, bay_zc + 2.25)
	ext.add_child(hm2)
	# tool chest and a shelf at the back of the bay, clear of the car
	# a dark patch under each of them: without one they float over the floor, and
	# the chest was sunk 3 cm into the pad as well
	var csh: = _box(ext, Vector3(0.62, 0.006, 0.98), Vector3(79.55, 0.234, bay_zc - 2.35), Color(0.06, 0.055, 0.05), false)
	csh.name = "baypad"
	_keep("pad", csh)
	_box(ext, Vector3(0.55, 0.92, 0.90), Vector3(79.55, 0.69, bay_zc - 2.35), Color(0.62, 0.12, 0.10), true)
	for d in range(3):
		_box(ext, Vector3(0.59, 0.03, 0.82), Vector3(79.55, 0.51 + 0.24 * float(d), bay_zc - 2.35), Color(0.10, 0.10, 0.11), false)
	# the shelf was hanging on nothing: two brackets down to the floor
	for bz3 in [bay_zc - 2.80, bay_zc - 1.90]:
		_box(ext, Vector3(0.20, 0.06, 0.06), Vector3(79.82, 1.50, float(bz3)), Color(0.26, 0.27, 0.28), false)
		_box(ext, Vector3(0.06, 0.24, 0.06), Vector3(79.87, 1.38, float(bz3)), Color(0.26, 0.27, 0.28), false)
	_box(ext, Vector3(0.40, 0.07, 1.10), Vector3(79.74, 1.55, bay_zc - 2.35), Color(0.40, 0.28, 0.18), false)
	_box(ext, Vector3(0.20, 0.20, 0.30), Vector3(79.72, 1.69, bay_zc - 2.60), steel, false)
	var ssh: = _box(ext, Vector3(0.34, 0.006, 0.40), Vector3(79.72, 1.512, bay_zc - 2.60), Color(0.06, 0.055, 0.05), false)
	ssh.name = "baypad"
	_keep("pad", ssh)
	# engine hoist against the wall, left of the bay
	_box(ext, Vector3(0.90, 0.10, 0.10), Vector3(78.30, 0.10, zc - 1.00), rust, false)
	_box(ext, Vector3(0.10, 1.70, 0.10), Vector3(78.30, 0.85, zc - 1.00), rust, false)
	_box(ext, Vector3(1.40, 0.10, 0.10), Vector3(77.70, 1.62, zc - 1.00), rust, false)
	_box(ext, Vector3(0.04, 0.52, 0.04), Vector3(78.42, 1.36, zc - 1.00), Color(0.35, 0.35, 0.36), false)
	# the crew is out front, standing, watching the street
	# the pavement stands 0.14 proud and the pad 0.23: at y 0 every one of them was
	# sunk into the ground to the ankles
	for m in [[Vector3(77.0, 0.14, zc - 3.4), - PI * 0.5, Color(0.24, 0.13, 0.36)],
			[Vector3(76.4, 0.14, zc - 1.2), - PI * 0.5 + 0.5, Color(0.34, 0.2, 0.46)],
			[Vector3(77.20, 0.23, bay_zc + 1.85), - PI * 0.5 + 0.42, Color(0.18, 0.16, 0.2)],
			[Vector3(75.35, 0.14, bay_zc + 2.90), - PI * 0.5 + 0.9, Color(0.3, 0.18, 0.4)]]:
		_gang_member(ext, m[0], float(m[1]), m[2])
	# the crates against the frontage float without a patch under them
	for pz2 in [zc - 7.3, zc + 7.3]:
		var psh: = _box(ext, Vector3(0.98, 0.006, 1.38), Vector3(78.7, 0.144, float(pz2)), Color(0.06, 0.055, 0.05), false)
		psh.name = "baypad"
		_keep("pad", psh)
	# a bulb strung between two posts, the place has a face at night too
	# a lamp on each post instead of a cable strung between them: the cable ran
	# across the frontage at head height and read as a black slab in the sky
	for pz in [zc - 7.4, zc + 9.2]:
		_box(ext, Vector3(0.10, 2.9, 0.10), Vector3(74.6, 1.45, float(pz)), Color(0.25, 0.25, 0.26), false)
		_box(ext, Vector3(0.36, 0.14, 0.36), Vector3(74.6, 2.96, float(pz)), Color(0.2, 0.2, 0.22), false)
		_box(ext, Vector3(0.18, 0.16, 0.18), Vector3(74.6, 2.80, float(pz)), Color(1.0, 0.85, 0.5), false, 1.6)
	# the bay floor a brought-back car has to stand on, in world coords, so the
	# job check does not care how the building is turned
	var pa: Vector3 = ext.to_global(Vector3(bay_mouth + 0.30, 0.0, bay_z0 + 0.70))
	var pb: Vector3 = ext.to_global(Vector3(bay_back - 0.30, 0.0, bay_z1 - 0.70))
	pad_rect = {"min": Vector3(minf(pa.x, pb.x), 0.0, minf(pa.z, pb.z)), 
		"max": Vector3(maxf(pa.x, pb.x), 3.2, maxf(pa.z, pb.z))}
	# the man working in the bay hands out the car work: his prompt sits on the
	# floor of the pad, a step inside the mouth
	# the man himself stands at the mouth end of the bay (see the crew list above),
	# so the prompt is at his feet and not in the middle of the pad a car has to
	# stand on
	_prop(ext, "vipers", "liftman", Vector3(77.20, 0.0, bay_zc + 1.85), Color(1.0, 0.85, 0.2), 1.0, "prop_liftman")
	props[props.size() - 1]["outdoor"] = true

func _dress_marchetti(ext: Node3D, zc: float) -> void :
	# Marchetti: a restaurant on the corner, clean, money, and the only gang here
	# that does not write its name anywhere. Dark green and gold, nothing broken,
	# a long black car at the kerb and one man beside it who does not move.
	var green: = Color(0.13, 0.27, 0.17)
	var deep: = Color(0.08, 0.17, 0.11)
	var gold: = Color(0.62, 0.48, 0.16)
	var cream: = Color(0.78, 0.72, 0.6)
	# the fascia: painted board, gold lines top and bottom, the name small on brass
	_box(ext, Vector3(0.16, 0.86, 12.6), Vector3(79.48, 3.16, zc), green, true)
	_box(ext, Vector3(0.18, 0.06, 12.7), Vector3(79.46, 3.62, zc), gold, false)
	_box(ext, Vector3(0.18, 0.05, 12.7), Vector3(79.46, 2.70, zc), gold, false)
	_box(ext, Vector3(0.07, 0.40, 2.10), Vector3(79.34, 2.46, zc), Color(0.5, 0.39, 0.13), false, 0.25)
	_text3d(ext, "MARCHETTI", Vector3(79.28, 2.46, zc), -90.0, 58, Color(0.85, 0.72, 0.34))
	# the name up on the facade: dark green board, gold rules, gold letters
	_box(ext, Vector3(0.16, 1.06, 7.4), Vector3(79.50, 5.30, zc), deep, true)
	_box(ext, Vector3(0.18, 0.07, 7.5), Vector3(79.48, 5.86, zc), gold, false)
	_box(ext, Vector3(0.18, 0.06, 7.5), Vector3(79.48, 4.74, zc), gold, false)
	_text3d(ext, "MARCHETTI", Vector3(79.36, 5.30, zc), -90.0, 120, Color(0.84, 0.70, 0.32))
	# two big windows, lit warm from inside, with curtains at the ends
	for side in [-1.0, 1.0]:
		var wz: float = zc + side * 3.6
		_box(ext, Vector3(0.10, 1.95, 4.0), Vector3(79.52, 1.55, wz), Color(0.06, 0.07, 0.06), false)
		# the light inside is not one flat yellow: three bands, brightest at the
		# bottom, plus the shape of a table and a lamp behind the glass
		_box(ext, Vector3(0.05, 0.78, 3.7), Vector3(79.46, 0.99, wz), Color(0.99, 0.76, 0.42), false, 0.60)
		_box(ext, Vector3(0.05, 0.54, 3.7), Vector3(79.46, 1.64, wz), Color(0.90, 0.60, 0.28), false, 0.38)
		_box(ext, Vector3(0.05, 0.44, 3.7), Vector3(79.46, 2.12, wz), Color(0.76, 0.46, 0.21), false, 0.20)
		_box(ext, Vector3(0.04, 0.44, 1.45), Vector3(79.42, 0.98, wz - 0.62), Color(0.15, 0.11, 0.08), false)
		_box(ext, Vector3(0.04, 0.15, 0.48), Vector3(79.42, 1.30, wz - 0.62), Color(0.34, 0.24, 0.12), false, 0.45)
		_box(ext, Vector3(0.04, 0.52, 0.46), Vector3(79.42, 1.14, wz + 1.12), Color(0.17, 0.12, 0.09), false)
		for mz in [-1.35, -0.45, 0.45, 1.35]:
			_box(ext, Vector3(0.07, 1.95, 0.07), Vector3(79.44, 1.55, wz + mz), deep, false)
		_box(ext, Vector3(0.08, 0.10, 4.0), Vector3(79.44, 2.52, wz), deep, false)
		_box(ext, Vector3(0.08, 0.12, 4.0), Vector3(79.44, 0.58, wz), deep, false)
		for cz3 in [-1.62, 1.62]:
			_box(ext, Vector3(0.09, 1.7, 0.62), Vector3(79.40, 1.55, wz + cz3), cream, false)
		# a wall lamp each side of the door line
		_box(ext, Vector3(0.14, 0.26, 0.14), Vector3(79.36, 2.98, zc + side * 1.9), Color(0.35, 0.3, 0.2), false)
		_box(ext, Vector3(0.08, 0.16, 0.10), Vector3(79.30, 2.94, zc + side * 1.9), Color(1.0, 0.82, 0.5), false, 1.5)
	# the door: dark wood with a glass panel, a brass handle, a step
	_box(ext, Vector3(0.12, 2.30, 1.70), Vector3(79.50, 1.15, zc), Color(0.19, 0.12, 0.07), true)
	_box(ext, Vector3(0.06, 1.30, 1.05), Vector3(79.43, 1.62, zc), Color(0.90, 0.78, 0.58), false, 0.18)
	_box(ext, Vector3(0.10, 0.10, 0.10), Vector3(79.40, 1.06, zc - 0.62), gold, false)
	_box(ext, Vector3(0.9, 0.10, 2.2), Vector3(78.95, 0.05, zc), Color(0.55, 0.53, 0.5), false)
	_box(ext, Vector3(0.06, 0.03, 1.5), Vector3(79.10, 0.12, zc), Color(0.30, 0.10, 0.10), false)
	# two planters, nothing broken, nothing written
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(0.42, 0.46, 0.42), Vector3(78.9, 0.23, zc + side * 1.7), Color(0.24, 0.22, 0.2), false)
		_box(ext, Vector3(0.36, 0.55, 0.36), Vector3(78.9, 0.72, zc + side * 1.7), Color(0.16, 0.3, 0.18), false)
	# the long black car at the kerb, and the man beside it
	var rig: = Node3D.new()
	rig.position = Vector3(68.4, 0.0, zc + 5.0)
	rig.rotation.y = 0.04
	ext.add_child(rig)
	_box(rig, Vector3(1.94, 0.60, 5.30), Vector3(0, 0.66, 0), Color(0.06, 0.06, 0.07), true)
	_box(rig, Vector3(1.80, 0.10, 5.20), Vector3(0, 0.98, 0), Color(0.09, 0.09, 0.1), false)
	_box(rig, Vector3(1.70, 0.56, 2.60), Vector3(0, 1.24, 0.10), Color(0.07, 0.07, 0.08), true)
	_box(rig, Vector3(1.62, 0.40, 2.44), Vector3(0, 1.26, 0.10), Color(0.09, 0.11, 0.14), false)
	for gz2 in [-2.66, 2.66]:
		_box(rig, Vector3(1.90, 0.10, 0.10), Vector3(0, 0.62, gz2), Color(0.7, 0.66, 0.5), false)
	for w in [[-0.98, -1.75], [0.98, -1.75], [-0.98, 1.75], [0.98, 1.75]]:
		var tyre: = CylinderMesh.new()
		tyre.top_radius = 0.36
		tyre.bottom_radius = 0.36
		tyre.height = 0.26
		var wm: = MeshInstance3D.new()
		wm.mesh = tyre
		wm.material_override = _m(Color(0.06, 0.06, 0.07))
		wm.position = Vector3(float(w[0]), 0.36, float(w[1]))
		wm.rotation.z = PI * 0.5
		rig.add_child(wm)
	# the service side: a steel door at the far end with the day's delivery on the
	# step beside it and a hand truck against the wall, so the place has a back of
	# house and not just a pretty front
	_box(ext, Vector3(0.14, 2.20, 1.16), Vector3(79.52, 1.10, zc - 6.90), Color(0.18, 0.23, 0.19), true)
	for dz in [zc - 7.56, zc - 6.24]:
		_box(ext, Vector3(0.16, 2.34, 0.12), Vector3(79.46, 1.17, dz), green, false)
	_box(ext, Vector3(0.16, 0.12, 1.46), Vector3(79.46, 2.40, zc - 6.90), green, false)
	_box(ext, Vector3(0.06, 0.16, 0.20), Vector3(79.44, 1.08, zc - 7.34), gold, false)
	_box(ext, Vector3(0.60, 0.12, 1.40), Vector3(79.68, 0.20, zc - 6.90), Color(0.52, 0.51, 0.48), false)
	_box(ext, Vector3(0.14, 0.18, 0.14), Vector3(79.34, 2.52, zc - 6.90), Color(0.30, 0.28, 0.22), false)
	_box(ext, Vector3(0.08, 0.14, 0.10), Vector3(79.28, 2.48, zc - 6.90), Color(1.0, 0.84, 0.52), false, 1.4)
	# the delivery, stacked on the pavement by the door
	_box(ext, Vector3(0.56, 0.44, 0.62), Vector3(79.58, 0.36, zc - 5.85), Color(0.56, 0.42, 0.24), true)
	_box(ext, Vector3(0.50, 0.38, 0.56), Vector3(79.60, 0.77, zc - 5.82), Color(0.52, 0.38, 0.21), true)
	_box(ext, Vector3(0.52, 0.40, 0.58), Vector3(79.56, 0.34, zc - 5.15), Color(0.48, 0.36, 0.22), true)
	for cy in [0.30, 0.52]:
		_box(ext, Vector3(0.58, 0.03, 0.64), Vector3(79.58, float(cy), zc - 5.85), Color(0.30, 0.24, 0.14), false)
	# a hand truck against the wall beside them: one upright, a base plate and a
	# pair of wheels, so it reads as a truck and not as a ladder
	_box(ext, Vector3(0.09, 1.14, 0.09), Vector3(79.30, 0.71, zc - 4.42), Color(0.42, 0.20, 0.12), false)
	_box(ext, Vector3(0.34, 0.07, 0.60), Vector3(79.30, 0.18, zc - 4.42), Color(0.42, 0.20, 0.12), false)
	for tz in [zc - 4.68, zc - 4.16]:
		var tw: = CylinderMesh.new()
		tw.top_radius = 0.15
		tw.bottom_radius = 0.15
		tw.height = 0.08
		var twm: = MeshInstance3D.new()
		twm.mesh = tw
		twm.material_override = _m(Color(0.10, 0.10, 0.11))
		twm.rotation.z = PI * 0.5
		twm.position = Vector3(79.30, 0.15, float(tz))
		ext.add_child(twm)
	# the menu on its stand, out from the door frame and wide enough to read as a
	# menu and not as a crate
	_box(ext, Vector3(0.09, 1.10, 0.94), Vector3(78.10, 0.72, zc - 1.30), deep, true)
	_box(ext, Vector3(0.10, 0.05, 0.90), Vector3(78.04, 1.22, zc - 1.30), gold, false)
	for i in range(4):
		_box(ext, Vector3(0.10, 0.04, 0.70 - 0.08 * float(i)), Vector3(78.04, 1.06 - 0.18 * float(i), zc - 1.30), cream, false)
	_box(ext, Vector3(0.08, 0.62, 0.08), Vector3(78.10, 0.31, zc - 1.30), Color(0.22, 0.22, 0.24), false)
	# he stands out on the pavement, clear of the doorway and clear of the glass,
	# so he is a man in a dark suit and not a hole in the window
	# he stands at the kerb beside the long black car, which is where the place put
	# him to begin with: out of the doorway, out of the glass, and in the open where
	# the sky lights him instead of the room behind
	_gang_member(ext, Vector3(74.95, 0.0, zc + 5.85), - PI * 0.5 + 0.9, Color(0.12, 0.12, 0.14))
	# the side elevation: green and gold carry round the building, with a lit
	# window and a service door, so it reads from the side as well as the front
	for sz in [-1.0, 1.0]:
		var sz2: float = zc + sz * 7.75
		_box(ext, Vector3(6.0, 0.62, 0.14), Vector3(84.0, 3.10, sz2), green, false)
		_box(ext, Vector3(6.1, 0.05, 0.16), Vector3(84.0, 3.44, sz2), gold, false)
		_box(ext, Vector3(6.1, 0.05, 0.16), Vector3(84.0, 2.76, sz2), gold, false)
		_box(ext, Vector3(2.9, 1.55, 0.10), Vector3(83.4, 1.45, sz2), Color(0.06, 0.07, 0.06), false)
		_box(ext, Vector3(2.6, 1.35, 0.06), Vector3(83.4, 1.45, sz2), Color(0.92, 0.66, 0.34), false, 0.45)
		_box(ext, Vector3(2.6, 0.42, 0.05), Vector3(83.4, 1.88, sz2), Color(0.74, 0.45, 0.20), false, 0.16)
		for mx2 in [-0.85, 0.0, 0.85]:
			_box(ext, Vector3(0.08, 1.55, 0.09), Vector3(83.4 + mx2, 1.45, sz2), deep, false)
		_box(ext, Vector3(1.0, 2.2, 0.12), Vector3(85.6, 1.10, sz2), Color(0.19, 0.12, 0.07), false)
		_box(ext, Vector3(0.9, 0.12, 0.55), Vector3(85.6, 0.06, sz2), Color(0.55, 0.53, 0.5), false)
		_text3d(ext, "MARCHETTI", Vector3(84.0, 3.10, sz2 + sz * 0.12), 0.0 if sz > 0.0 else 180.0, 60, Color(0.84, 0.70, 0.32))
	# the street under the frontage: a granite kerb at the road edge and joint
	# lines across the paving, so the ground is a street and not a grey plane
	for jz in range(-7, 8):
		_box(ext, Vector3(9.8, 0.02, 0.05), Vector3(73.9, 0.215, zc + float(jz) * 1.0), Color(0.36, 0.35, 0.33), false)
	# the entrance glows: a warm lamp inside the doorway and a spill onto the step
	var dl: = OmniLight3D.new()
	dl.position = Vector3(79.0, 1.9, zc)
	dl.omni_range = 4.6
	dl.light_energy = 0.85
	dl.light_color = Color(1.0, 0.80, 0.52)
	ext.add_child(dl)
	# (the door glass is the one panel built with the door above; a second copy
	# here fought with it in the depth buffer and combed the top edge of the glass)
	# warm light coming out of the windows onto the clean pavement
	for side in [-1.0, 1.0]:
		var wl: = OmniLight3D.new()
		wl.position = Vector3(78.7, 2.2, zc + side * 3.6)
		wl.omni_range = 6.0
		wl.light_energy = 0.45
		wl.light_color = Color(1.0, 0.78, 0.5)
		ext.add_child(wl)

## The Hounds: a narrow alley behind the commercial street, red and black, and a
## car standing in the air on a two-post lift. Nothing else in the city has a car
## off the ground, and that is what makes the alley read from the street mouth
## before anything else in it does.
func _wheel_at(parent: Node3D, pos: Vector3, radius: float, width: float, col: Color) -> void :
	var w: = CylinderMesh.new()
	w.top_radius = radius
	w.bottom_radius = radius
	w.height = width
	var wm: = MeshInstance3D.new()
	wm.mesh = w
	wm.material_override = _m(col)
	wm.position = pos
	wm.rotation.z = PI * 0.5
	parent.add_child(wm)

func _dress_hounds(ext: Node3D, zc: float) -> void :
	var red: = Color(0.60, 0.09, 0.10)
	var dark: = Color(0.10, 0.10, 0.11)
	var steel: = Color(0.40, 0.42, 0.45)
	var cream: = Color(0.88, 0.86, 0.80)
	# the mouth: a roller shutter rolled up over the doorway with its guides down
	# both sides, so it reads as a garage door and not as another shop door
	_box(ext, Vector3(0.34, 0.62, 3.5), Vector3(79.58, 2.98, zc), steel, true)
	_box(ext, Vector3(0.10, 0.34, 3.3), Vector3(79.50, 2.50, zc), Color(0.34, 0.36, 0.39), false)
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(0.16, 2.9, 0.16), Vector3(79.44, 1.45, zc + side * 1.66), dark, true)
	# the two shop windows on this frontage are shuttered down: a garage with its
	# bays closed, and the shutters are what carry the steel down the wall
	for side in [-1.0, 1.0]:
		var sz3: float = zc + side * 4.9
		_box(ext, Vector3(0.12, 2.62, 4.50), Vector3(79.44, 1.86, sz3), Color(0.30, 0.32, 0.35), false)
		for sy2 in range(7):
			_box(ext, Vector3(0.14, 0.05, 4.50), Vector3(79.42, 0.66 + 0.36 * float(sy2), sz3), Color(0.20, 0.21, 0.23), false)
		_box(ext, Vector3(0.16, 0.22, 4.56), Vector3(79.42, 3.22, sz3), dark, false)
		_box(ext, Vector3(0.14, 0.16, 0.30), Vector3(79.36, 0.10, sz3), Color(0.55, 0.16, 0.12), false)
	# the band over the doorway was left the pale trim colour, which read as a
	# pink patch on a red wall: painted out in the same red as the piers
	_box(ext, Vector3(0.16, 0.62, 3.30), Vector3(79.44, 2.74, zc), Color(0.20, 0.04, 0.05), false)
	# the red lamp over the mouth: the alley's only colour from the street
	_box(ext, Vector3(0.12, 0.18, 0.62), Vector3(79.38, 2.78, zc), Color(1.0, 0.22, 0.16), false, 1.8)
	var rl: = OmniLight3D.new()
	rl.position = Vector3(78.5, 2.6, zc)
	rl.omni_range = 9.0
	rl.light_energy = 1.1
	rl.light_color = Color(1.0, 0.24, 0.18)
	ext.add_child(rl)
	# the sign: a dark board with a dog's head on it, ears and muzzle and two eyes,
	# and under it the names of the ones who won
	_box(ext, Vector3(0.14, 1.36, 4.8), Vector3(79.50, 4.06, zc), Color(0.07, 0.07, 0.08), true)
	_box(ext, Vector3(0.12, 0.10, 4.84), Vector3(79.46, 4.74, zc), red, false)
	_box(ext, Vector3(0.10, 0.90, 0.92), Vector3(79.40, 4.10, zc), cream, false)
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(0.10, 0.46, 0.22), Vector3(79.40, 4.66, zc + side * 0.40), cream, false)
		_box(ext, Vector3(0.12, 0.13, 0.15), Vector3(79.33, 4.18, zc + side * 0.24), Color(0.05, 0.05, 0.06), false)
	_box(ext, Vector3(0.12, 0.40, 0.48), Vector3(79.33, 3.86, zc), cream, false)
	_box(ext, Vector3(0.14, 0.14, 0.18), Vector3(79.26, 3.94, zc), Color(0.05, 0.05, 0.06), false)
	# the winners' names: a board on the pier beside the door, six lines and a
	# number against each, because the wall is the prize here
	_box(ext, Vector3(0.10, 1.42, 2.30), Vector3(79.30, 1.86, zc + 4.5), Color(0.07, 0.07, 0.08), true)
	_box(ext, Vector3(0.11, 0.06, 2.34), Vector3(79.28, 2.60, zc + 4.5), red, false)
	for i in range(6):
		_box(ext, Vector3(0.08, 0.06, 1.30 - 0.10 * float(i % 3)), Vector3(79.24, 2.34 - 0.22 * float(i), zc + 4.24), cream, false)
		_box(ext, Vector3(0.08, 0.06, 0.22), Vector3(79.24, 2.34 - 0.22 * float(i), zc + 5.42), red, false)
	# the lift bay out in the alley: two posts, a crossbar, the arms, and a car up
	# in the air with its wheels hanging
	var lz: float = zc - 5.6
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(0.24, 3.30, 0.24), Vector3(77.0, 1.65, lz + side * 1.95), steel, true)
		_box(ext, Vector3(0.40, 0.16, 0.40), Vector3(77.0, 0.08, lz + side * 1.95), dark, false)
	_box(ext, Vector3(0.28, 0.24, 4.30), Vector3(77.0, 3.34, lz), steel, false)
	_box(ext, Vector3(2.10, 0.14, 3.90), Vector3(77.45, 1.58, lz), steel, false)
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(1.30, 0.10, 0.26), Vector3(77.60, 1.50, lz + side * 1.10), steel, false)
	# the car on the lift: low, wide, dark red with a black bonnet
	_box(ext, Vector3(1.88, 0.50, 4.10), Vector3(77.45, 2.02, lz), Color(0.34, 0.07, 0.08), true)
	_box(ext, Vector3(1.80, 0.10, 1.50), Vector3(77.45, 2.30, lz - 1.20), Color(0.08, 0.08, 0.09), false)
	_box(ext, Vector3(1.70, 0.42, 1.90), Vector3(77.45, 2.48, lz + 0.30), Color(0.10, 0.09, 0.10), false)
	_box(ext, Vector3(1.62, 0.34, 1.40), Vector3(77.45, 2.52, lz + 0.34), Color(0.16, 0.18, 0.22), false)
	_box(ext, Vector3(1.74, 0.07, 0.34), Vector3(77.45, 2.36, lz + 2.06), Color(0.09, 0.09, 0.10), false)
	for wz in [lz - 1.35, lz + 1.35]:
		for wx in [76.62, 78.28]:
			_wheel_at(ext, Vector3(wx, 1.82, wz), 0.34, 0.24, Color(0.07, 0.07, 0.08))
	# the canopy over the bay, so the car is not standing in the open sky
	_box(ext, Vector3(4.60, 0.14, 5.40), Vector3(77.4, 3.90, lz), Color(0.30, 0.31, 0.34), true)
	for side in [-1.0, 1.0]:
		_box(ext, Vector3(0.16, 3.90, 0.16), Vector3(75.3, 1.95, lz + side * 2.60), dark, true)
	# two of their cars at the kerb: low, wide, modified, all of them sitting on
	# the ground with no daylight under the sills
	for spec in [[zc + 2.6, Color(0.13, 0.13, 0.15)], [zc + 6.9, Color(0.30, 0.08, 0.09)]]:
		var cz2: float = float(spec[0])
		var cc: Color = spec[1] as Color
		_box(ext, Vector3(1.98, 0.42, 4.30), Vector3(76.5, 0.34, cz2), cc, true)
		_box(ext, Vector3(1.88, 0.09, 1.40), Vector3(76.5, 0.58, cz2 - 1.10), Color(0.08, 0.08, 0.09), false)
		_box(ext, Vector3(1.74, 0.34, 1.90), Vector3(76.5, 0.72, cz2 + 0.30), cc.darkened(0.25), false)
		_box(ext, Vector3(1.66, 0.28, 1.40), Vector3(76.5, 0.76, cz2 + 0.34), Color(0.14, 0.15, 0.18), false)
		_box(ext, Vector3(1.80, 0.08, 0.36), Vector3(76.5, 0.62, cz2 + 2.10), Color(0.09, 0.09, 0.10), false)
		for wz in [cz2 - 1.40, cz2 + 1.40]:
			for wx in [75.68, 77.32]:
				_wheel_at(ext, Vector3(wx, 0.32, wz), 0.31, 0.22, Color(0.06, 0.06, 0.07))
	# the barrel with a fire in it, for the nights, and tyres against the pier
	_disc(ext, 0.34, 0.86, Vector3(76.4, 0.43, zc + 8.6), Color(0.24, 0.22, 0.20))
	_box(ext, Vector3(0.30, 0.16, 0.30), Vector3(76.4, 0.92, zc + 8.6), Color(1.0, 0.45, 0.12), false, 1.7)
	var fl: = OmniLight3D.new()
	fl.position = Vector3(76.4, 1.35, zc + 8.6)
	fl.omni_range = 6.5
	fl.light_energy = 1.3
	fl.light_color = Color(1.0, 0.48, 0.16)
	ext.add_child(fl)
	for i in range(3):
		_disc(ext, 0.36, 0.24, Vector3(78.9, 0.12 + 0.24 * float(i), zc + 2.9), Color(0.09, 0.09, 0.10))
	_box(ext, Vector3(0.5, 0.34, 0.42), Vector3(78.8, 0.17, zc + 3.7), Color(0.20, 0.19, 0.17), false)
	# one of them on the pavement by the mouth, arms down, watching the street
	_gang_member(ext, Vector3(77.9, 0.0, zc + 2.0), - PI * 0.5 + 0.35, Color(0.20, 0.10, 0.11))

var rooms: = {}
var yard_roots: = {}

func _build_room(id: String, o: Vector3, tint: Color, yaw: = 0.0) -> void :
	var r: = Node3D.new()
	rooms[id] = r
	r.position = o + Vector3(0.0, ROOM_LIFT, 0.0)
	r.rotation.y = yaw
	add_child(r)
	var hx: = ROOM_X * 0.5
	var hz: = ROOM_Z * 0.5
	# surfaces per room: floor and wall textures come from the project's own sets
	var floor_tex: = "paving"
	var floor_uv: = 0.5
	var floor_tint: = Color(0.95, 0.93, 0.9)
	var wall_tex: = "paint"
	var wall_uv: = 0.3
	var wall_tint: = Color(0.88, 0.85, 0.8).lerp(tint, 0.14)
	var wains: = ""
	var wains_tint: = Color(1, 1, 1)
	match id:
		"apartment":
			floor_tex = "mg:MarbleFloor"
			floor_uv = 0.42
			floor_tint = Color(0.60, 0.53, 0.45)
			wall_tint = Color(0.80, 0.74, 0.65)
			wains = "mg:Trim"
		"garage", "hounds":
			floor_tex = "mg:Concrete_Asphalt"
			floor_uv = 0.3
			floor_tint = Color(0.36, 0.35, 0.34)
			wall_tex = "mg:Concrete"
			wall_uv = 0.28
			wall_tint = Color(0.60, 0.58, 0.56)
		"vipers":
			floor_tex = "mg:Concrete"
			floor_uv = 0.34
			floor_tint = Color(0.44, 0.42, 0.40)
			wall_tint = Color(0.5, 0.45, 0.42)
			wains = "mg:RedBrick"
			wains_tint = Color(0.72, 0.66, 0.64)
		"shop":
			floor_tex = "mg:Concrete"
			floor_uv = 0.34
			floor_tint = Color(0.34, 0.33, 0.31)
			wall_tint = Color(0.86, 0.79, 0.68)
			wains = "mg:RedBrick"
			wains_tint = Color(0.58, 0.50, 0.44)
		"marchetti":
			floor_tex = "mg:WoodFloor"
			floor_uv = 0.55
			floor_tint = Color(0.40, 0.28, 0.18)
			wall_tint = Color(0.82, 0.76, 0.64)
			wains = "mg:WoodFloor"
			wains_tint = Color(0.34, 0.22, 0.14)
		"hospital":
			# reception: a counter across the back left, a monitor on it
			_box(r, Vector3(3.4, 1.0, 0.7), Vector3(-3.4, 0.5, - hz + 1.0), Color(0.78, 0.80, 0.82))
			_box(r, Vector3(3.5, 0.08, 0.8), Vector3(-3.4, 1.04, - hz + 1.0), Color(0.34, 0.38, 0.42), false)
			_box(r, Vector3(0.5, 0.34, 0.08), Vector3(-4.0, 1.28, - hz + 1.0), Color(0.10, 0.11, 0.13), false, 0.4)
			# two beds, each with a screen beside it
			for bi in range(2):
				var bz: float = -1.2 + float(bi) * 3.4
				_box(r, Vector3(1.0, 0.42, 2.1), Vector3(3.6, 0.21, bz), Color(0.55, 0.58, 0.62))
				_box(r, Vector3(0.94, 0.18, 2.0), Vector3(3.6, 0.51, bz), Color(0.95, 0.96, 0.97), false)
				_box(r, Vector3(0.6, 0.12, 0.5), Vector3(3.6, 0.62, bz - 0.75), Color(0.98, 0.98, 0.98), false)
				_box(r, Vector3(0.06, 1.5, 1.5), Vector3(2.5, 0.75, bz), Color(0.60, 0.76, 0.74), false)
				_box(r, Vector3(0.05, 0.06, 1.5), Vector3(2.47, 1.5, bz), Color(0.72, 0.74, 0.75), false)
			# a cross on the back wall, and the pendant over reception
			_box(r, Vector3(0.9, 0.24, 0.06), Vector3(0, 2.3, - hz + 0.1), Color(0.78, 0.14, 0.13), false, 0.5)
			_box(r, Vector3(0.24, 0.9, 0.06), Vector3(0, 2.3, - hz + 0.1), Color(0.78, 0.14, 0.13), false, 0.5)
			_pendant(r, Vector3(-3.4, ROOM_H - 0.62, - hz + 1.4), 2.6)
			_pendant(r, Vector3(3.4, ROOM_H - 0.62, 0.5), 2.2)
			_box(r, Vector3(0.6, 0.9, 0.4), Vector3(-5.6, 0.45, 3.4), Color(0.70, 0.74, 0.78))
			_box(r, Vector3(0.5, 0.5, 0.3), Vector3(-5.6, 1.15, 3.4), Color(0.90, 0.91, 0.92), false)
		"scrap":
			floor_tex = "mg:Concrete_Asphalt"
			floor_uv = 0.28
			floor_tint = Color(0.40, 0.37, 0.33)
			wall_tex = "mg:Concrete"
			wall_uv = 0.30
			wall_tint = Color(0.56, 0.52, 0.45)
			wains = "mg:Concrete"
			wains_tint = Color(0.40, 0.37, 0.33)
		"hospital":
			floor_tex = "mg:MarbleFloor"
			floor_uv = 0.36
			floor_tint = Color(0.78, 0.80, 0.81)
			wall_tex = "paint"
			wall_uv = 0.32
			wall_tint = Color(0.90, 0.92, 0.93)
			wains = "mg:Trim"
			wains_tint = Color(0.62, 0.70, 0.74)
		"cafe":
			floor_tex = "paving"
			floor_uv = 0.45
			floor_tint = Color(0.66, 0.54, 0.43)
			wall_tint = Color(0.94, 0.9, 0.84)
			wains = "mg:RedBrick"
			wains_tint = Color(0.92, 0.88, 0.86)
	# the floor is laid in slabs with joints and a tone that moves slab to slab.
	# one quad carrying a tile texture reads as a default tile and an unfinished
	# level, which is what every room looked like.
	var fscols: int = 6
	var fsrows: int = 5
	var fsw: float = (ROOM_X + 0.6) / float(fscols)
	var fsd: float = (ROOM_Z + 0.6) / float(fsrows)
	for fsx in range(fscols):
		for fsz in range(fsrows):
			# 2 percent, not 5.5: on a warm floor the bigger spread read as a
			# checkerboard of light and dark slabs
			# 0.8 percent, not 4: at 4 the tone steps between slabs read from the
			# floor as pale wedges lying across the room, because the joints between
			# slabs are flush and invisible, so only the steps showed
			var fsv: float = 1.0 + 0.008 * float(((fsx * 7 + fsz * 13) % 5) - 2)
			var fscol: Color = Color(floor_tint.r * fsv, floor_tint.g * fsv, floor_tint.b * fsv)
			# slabs overlap by a centimetre: the old 3 cm joint showed the dark void
			# under the room as a seam across the floor
			_box(r, Vector3(fsw + 0.01, 0.06, fsd + 0.01), Vector3( - (ROOM_X + 0.6) * 0.5 + fsw * (float(fsx) + 0.5), - 0.02, - (ROOM_Z + 0.6) * 0.5 + fsd * (float(fsz) + 0.5)), fscol, false)
	# the floor needs a collider of its own: the room stands above the city ground,
	# so without this he walks through the slabs and stands on the street below them
	var fsb: = StaticBody3D.new()
	var fcs: = CollisionShape3D.new()
	var fsh: = BoxShape3D.new()
	fsh.size = Vector3(ROOM_X + 0.6, 0.2, ROOM_Z + 0.6)
	fcs.shape = fsh
	fcs.position = Vector3(0.0, - 0.09, 0.0)
	fsb.add_child(fcs)
	r.add_child(fsb)
	_box(r, Vector3(ROOM_X + 0.6, 0.3, ROOM_Z + 0.6), Vector3(0, ROOM_H + 0.15, 0), Color(0.9, 0.89, 0.86))
	_tbox(r, Vector3(ROOM_X + 0.6, ROOM_H, 0.3), Vector3(0, ROOM_H * 0.5, - hz - 0.15), wall_tex, wall_uv, wall_tint)
	# the front wall of the room is the wall the doorway opens through, so it is
	# built in three pieces round the same 1.56 m gap as the facade
	var gap: = 0.78
	var side_w: = hx + 0.3 - gap
	_tbox(r, Vector3(side_w, ROOM_H, 0.3), Vector3( - (gap + side_w * 0.5), ROOM_H * 0.5, hz + 0.15), wall_tex, wall_uv, wall_tint)
	_tbox(r, Vector3(side_w, ROOM_H, 0.3), Vector3(gap + side_w * 0.5, ROOM_H * 0.5, hz + 0.15), wall_tex, wall_uv, wall_tint)
	_tbox(r, Vector3(gap * 2.0, ROOM_H - 2.36, 0.3), Vector3(0, 2.36 + (ROOM_H - 2.36) * 0.5, hz + 0.15), wall_tex, wall_uv, wall_tint)
	_tbox(r, Vector3(0.3, ROOM_H, ROOM_Z), Vector3( - hx - 0.15, ROOM_H * 0.5, 0), wall_tex, wall_uv, wall_tint)
	_tbox(r, Vector3(0.3, ROOM_H, ROOM_Z), Vector3(hx + 0.15, ROOM_H * 0.5, 0), wall_tex, wall_uv, wall_tint)
	# a wainscot band and a skirting give the walls a bottom edge to read against
	if wains != "":
		_tbox(r, Vector3(ROOM_X, 0.95, 0.06), Vector3(0, 0.5, - hz + 0.02), wains, 0.6, wains_tint, false)
		_tbox(r, Vector3(0.06, 0.95, ROOM_Z - 0.1), Vector3( - hx + 0.02, 0.5, 0), wains, 0.6, wains_tint, false)
		_tbox(r, Vector3(0.06, 0.95, ROOM_Z - 0.1), Vector3(hx - 0.02, 0.5, 0), wains, 0.6, wains_tint, false)
	_box(r, Vector3(ROOM_X, 0.12, 0.05), Vector3(0, 0.06, - hz + 0.03), Color(0.24, 0.2, 0.17), false)
	_box(r, Vector3(0.05, 0.12, ROOM_Z - 0.1), Vector3( - hx + 0.03, 0.06, 0), Color(0.24, 0.2, 0.17), false)
	_box(r, Vector3(0.05, 0.12, ROOM_Z - 0.1), Vector3(hx - 0.03, 0.06, 0), Color(0.24, 0.2, 0.17), false)

	# the sign over the door stays lit; the ceiling fill comes down so the
	# pendant lamps are what shape the room
	if String(id) != "vipers" and String(id) != "marchetti":
		_box(r, Vector3(1.8, 0.5, 0.1), Vector3(0, 2.78, hz - 0.06), Color(1.0, 0.82, 0.35), false, 0.9)
	for lx in [-3.6, 0.0, 3.6, 0.0]:
		var near_door: bool = absf(lx) < 0.01
		var ol: = OmniLight3D.new()
		ol.position = Vector3(lx, ROOM_H - 0.35, 3.2 if near_door else 0.0)
		ol.omni_range = 19.0 if near_door else 17.0
		ol.light_energy = 1.05 if near_door else 0.62
		ol.light_color = Color(1.0, 0.95, 0.85)
		r.add_child(ol)
	match id:
		"apartment":
			_box(r, Vector3(7.9, ROOM_H, 0.25), Vector3(-2.2, ROOM_H * 0.5, -1.0), Color(0.84, 0.8, 0.74))
			_box(r, Vector3(2.9, ROOM_H, 0.25), Vector3(4.7, ROOM_H * 0.5, -1.0), Color(0.84, 0.8, 0.74))
			_box(r, Vector3(1.5, 1.1, 0.25), Vector3(2.5, ROOM_H - 0.55, -1.0), Color(0.84, 0.8, 0.74))
			_box(r, Vector3(0.45, 0.42, 1.9), Vector3(-5.7, 0.21, 1.6), Color(0.22, 0.2, 0.19))
			_box(r, Vector3(0.07, 0.85, 1.5), Vector3(-5.75, 1.06, 1.6), Color(0.06, 0.07, 0.09), false, 0.4)
			_box(r, Vector3(3.42, 0.004, 2.62), Vector3(0.2, 0.011, 1.6), Color(0.05, 0.045, 0.04), false)
			_tbox(r, Vector3(3.2, 0.02, 2.4), Vector3(0.2, 0.02, 1.6), "mg:Ornaments", 1.7, Color(0.30, 0.17, 0.14), false)
			for rb in [[Vector3(3.2, 0.022, 0.16), Vector3(0.2, 0.021, 0.48)], [Vector3(3.2, 0.022, 0.16), Vector3(0.2, 0.021, 2.72)], [Vector3(0.16, 0.022, 2.24), Vector3(-1.32, 0.021, 1.6)], [Vector3(0.16, 0.022, 2.24), Vector3(1.72, 0.021, 1.6)]]:
				_box(r, rb[0], rb[1], Color(0.16, 0.10, 0.08), false)
			_box(r, Vector3(0.95, 0.42, 2.3), Vector3(2.9, 0.21, 1.6), Color(0.36, 0.42, 0.5))
			_box(r, Vector3(0.24, 0.66, 2.3), Vector3(3.32, 0.56, 1.6), Color(0.32, 0.38, 0.46))
			for az in [0.45, 2.75]:
				_box(r, Vector3(0.95, 0.56, 0.24), Vector3(2.9, 0.42, az), Color(0.32, 0.38, 0.46))
			for cz2 in [1.05, 2.15]:
				_box(r, Vector3(0.7, 0.12, 0.6), Vector3(2.86, 0.5, cz2), Color(0.9, 0.88, 0.84), false)
			_box(r, Vector3(0.6, 0.08, 1.1), Vector3(0.4, 0.42, 1.6), Color(0.42, 0.3, 0.2))
			for lg in [Vector2(0.22, 0.45), Vector2(-0.22, 0.45), Vector2(0.22, -0.45), Vector2(-0.22, -0.45)]:
				_box(r, Vector3(0.06, 0.4, 0.06), Vector3(0.4 + lg.x, 0.2, 1.6 + lg.y), Color(0.3, 0.2, 0.14), false)
			# kitchen: panelled base units, a metal top and wall cabinets
			_tbox(r, Vector3(0.6, 0.86, 2.6), Vector3(4.72, 0.43, 2.2), "shopfront", 0.8, Color(0.9, 0.9, 0.95))
			_box(r, Vector3(0.66, 0.07, 2.66), Vector3(4.7, 0.9, 2.2), Color(0.62, 0.63, 0.65))
			_box(r, Vector3(0.36, 0.7, 2.4), Vector3(4.84, 1.9, 2.2), Color(0.78, 0.76, 0.7))
			_box(r, Vector3(0.4, 0.04, 2.44), Vector3(4.84, 1.53, 2.2), Color(0.4, 0.36, 0.3), false)
			_box(r, Vector3(0.75, 1.9, 0.85), Vector3(4.6, 0.95, 4.0), Color(0.86, 0.87, 0.89))
			_box(r, Vector3(0.78, 0.05, 0.87), Vector3(4.6, 1.92, 4.0), Color(0.2, 0.2, 0.22), false)
			_box(r, Vector3(0.02, 1.2, 0.03), Vector3(4.22, 1.0, 3.75), Color(0.35, 0.35, 0.37), false)
			_box(r, Vector3(0.5, 0.35, 0.4), Vector3(4.7, 1.14, 1.2), Color(0.5, 0.52, 0.55), false)
			_box(r, Vector3(1.7, 0.08, 1.05), Vector3(-3.6, 0.74, 2.4), Color(0.5, 0.33, 0.2))
			for lg2 in [Vector2(0.75, 0.42), Vector2(-0.75, 0.42), Vector2(0.75, -0.42), Vector2(-0.75, -0.42)]:
				_box(r, Vector3(0.08, 0.72, 0.08), Vector3(-3.6 + lg2.x, 0.36, 2.4 + lg2.y), Color(0.35, 0.22, 0.14), false)
			for cs in [Vector3(-3.6, 0.0, 1.35), Vector3(-3.6, 0.0, 3.45), Vector3(-4.7, 0.0, 2.4), Vector3(-2.5, 0.0, 2.4)]:
				_box(r, Vector3(0.46, 0.06, 0.46), Vector3(cs.x, 0.45, cs.z), Color(0.42, 0.3, 0.2), false)
				_box(r, Vector3(0.46, 0.5, 0.06), Vector3(cs.x, 0.72, cs.z + (0.2 if cs.z > 2.4 else -0.2)), Color(0.42, 0.3, 0.2), false)
				for lgc2 in [Vector2(0.19, 0.19), Vector2(-0.19, 0.19), Vector2(0.19, -0.19), Vector2(-0.19, -0.19)]:
					_box(r, Vector3(0.05, 0.42, 0.05), Vector3(cs.x + lgc2.x, 0.21, cs.z + lgc2.y), Color(0.36, 0.26, 0.17), false)
			# pictures and a clock on the walls
			_box(r, Vector3(0.9, 0.66, 0.05), Vector3(-5.9, 1.9, 3.2), Color(0.28, 0.22, 0.16), false)
			_tbox(r, Vector3(0.76, 0.52, 0.02), Vector3(-5.87, 1.9, 3.2), "mg:Ornaments", 1.4, Color(0.9, 0.8, 0.6), false)
			_box(r, Vector3(0.9, 0.66, 0.05), Vector3(-5.9, 1.9, 0.2), Color(0.28, 0.22, 0.16), false)
			_tbox(r, Vector3(0.76, 0.52, 0.02), Vector3(-5.87, 1.9, 0.2), "mg:RedBrick", 1.6, Color(0.85, 0.8, 0.78), false)
			_clock(r, Vector3(2.2, 2.3, -0.86))
			# an open shelf: back panel, two sides, boards, then books standing on
			# the boards. A solid box read as a brown panel with nothing in it.
			_box(r, Vector3(1.7, 1.95, 0.06), Vector3(-4.55, 0.97, - hz + 0.06), Color(0.30, 0.20, 0.13), false)
			for sx2 in [-5.36, -3.74]:
				_box(r, Vector3(0.07, 1.95, 0.34), Vector3(sx2, 0.97, - hz + 0.21), Color(0.38, 0.26, 0.17), false)
			for sh in [0.02, 0.55, 1.0, 1.45, 1.9]:
				_box(r, Vector3(1.7, 0.05, 0.34), Vector3(-4.55, sh, - hz + 0.21), Color(0.38, 0.26, 0.17), false)
			var book_cols: = [Color(0.55, 0.2, 0.18), Color(0.2, 0.3, 0.45), Color(0.6, 0.5, 0.2), Color(0.25, 0.4, 0.3)]
			for bi in range(9):
				var bx: = -5.28 + float(bi) * 0.17
				_box(r, Vector3(0.10, 0.34, 0.24), Vector3(bx, 0.24, - hz + 0.22), book_cols[bi % 4], false)
				_box(r, Vector3(0.10, 0.34, 0.24), Vector3(bx, 0.78, - hz + 0.22), book_cols[(bi + 2) % 4], false)
				_box(r, Vector3(0.10, 0.34, 0.24), Vector3(bx, 1.23, - hz + 0.22), book_cols[(bi + 1) % 4], false)
			_box(r, Vector3(0.42, 0.44, 0.42), Vector3(-5.3, 0.22, -3.3), Color(0.34, 0.21, 0.14))
			_box(r, Vector3(0.06, 0.5, 0.06), Vector3(-5.3, 0.62, -3.3), Color(0.22, 0.3, 0.16), false)
			_box(r, Vector3(0.62, 0.34, 0.5), Vector3(-5.3, 0.95, -3.3), Color(0.20, 0.36, 0.20), false)
			_box(r, Vector3(0.46, 0.3, 0.62), Vector3(-5.3, 1.18, -3.3), Color(0.24, 0.42, 0.23), false)
			_box(r, Vector3(0.3, 0.04, 0.3), Vector3(4.2, 0.03, 3.6), Color(0.2, 0.2, 0.22), false)
			_box(r, Vector3(0.05, 1.5, 0.05), Vector3(4.2, 0.78, 3.6), Color(0.24, 0.24, 0.26), false)
			_box(r, Vector3(0.42, 0.34, 0.42), Vector3(4.2, 1.62, 3.6), Color(0.95, 0.88, 0.68), false, 0.5)
			_box(r, Vector3(0.16, 0.42, 0.42), Vector3(3.42, 0.62, 1.0), Color(0.62, 0.5, 0.32), false)
			_box(r, Vector3(0.16, 0.42, 0.42), Vector3(3.42, 0.62, 2.2), Color(0.42, 0.44, 0.52), false)
			_box(r, Vector3(0.44, 0.05, 0.44), Vector3(1.9, 0.46, 0.6), Color(0.35, 0.24, 0.16))
			_box(r, Vector3(0.07, 0.44, 0.07), Vector3(1.9, 0.24, 0.6), Color(0.28, 0.19, 0.12), false)
			_box(r, Vector3(0.09, 0.1, 0.09), Vector3(1.9, 0.54, 0.6), Color(0.86, 0.84, 0.8), false)
			# bedroom: bed with an overhanging duvet and a folded throw
			_box(r, Vector3(2.0, 0.45, 1.7), Vector3(3.4, 0.22, -3.6), Color(0.32, 0.24, 0.18))
			_box(r, Vector3(1.9, 0.22, 1.6), Vector3(3.4, 0.55, -3.6), Color(0.92, 0.92, 0.9), false)
			_box(r, Vector3(1.98, 0.1, 1.72), Vector3(3.4, 0.68, -3.58), Color(0.35, 0.45, 0.62), false)
			_box(r, Vector3(1.98, 0.34, 0.22), Vector3(3.4, 0.5, -2.78), Color(0.35, 0.45, 0.62), false)
			for pz2 in [-0.42, 0.42]:
				_box(r, Vector3(0.5, 0.14, 0.7), Vector3(2.8, 0.78, -3.6 + pz2), Color(0.96, 0.96, 0.94), false)
			_box(r, Vector3(2.0, 0.95, 0.1), Vector3(3.4, 0.5, -4.5), Color(0.28, 0.2, 0.15))
			_tbox(r, Vector3(2.6, 0.02, 1.8), Vector3(3.4, 0.02, -2.5), "mg:Ornaments", 0.9, Color(0.55, 0.45, 0.5), false)
			_box(r, Vector3(0.5, 0.5, 0.45), Vector3(1.9, 0.25, -4.6), Color(0.3, 0.22, 0.16))
			_box(r, Vector3(0.2, 0.3, 0.2), Vector3(1.9, 0.65, -4.6), Color(0.95, 0.9, 0.7), false, 0.8)
			_box(r, Vector3(0.6, 2.0, 1.8), Vector3(-5.75, 1.0, -3.2), Color(0.4, 0.3, 0.22))
			_box(r, Vector3(0.62, 0.04, 1.82), Vector3(-5.75, 2.02, -3.2), Color(0.22, 0.18, 0.14), false)
			_box(r, Vector3(0.03, 1.2, 0.03), Vector3(-5.44, 1.0, -3.2), Color(0.6, 0.58, 0.54), false)
			_pendant(r, Vector3(-3.6, ROOM_H - 0.62, 2.4), 2.1)
			_pendant(r, Vector3(0.2, ROOM_H - 0.62, 1.6), 2.4)
			_pendant(r, Vector3(3.4, ROOM_H - 0.62, -3.5), 1.8)
			_prop(r, id, "note", Vector3(-3.6, 0.78, 2.4), Color(1, 1, 1), 0.7, "prop_note")
		"scrap":
			# the counting room, laid out for the way in: the doorway is on the +z
			# wall, so the desk, the safe, the photographs and the parts are all
			# across the room where he sees them the moment he steps through
			_tbox(r, Vector3(3.4, 0.08, 1.1), Vector3(1.5, 0.78, -4.3), "metal", 1.1, Color(0.46, 0.44, 0.40))
			for lx in [0.2, 2.8]:
				for lz in [-4.65, -3.95]:
					_box(r, Vector3(0.16, 0.78, 0.16), Vector3(lx, 0.39, lz), Color(0.22, 0.22, 0.23))
			# the day's cash, counted into stacks, and the ledger open on it
			_box(r, Vector3(0.62, 0.22, 0.44), Vector3(2.4, 0.93, -4.35), Color(0.30, 0.26, 0.18))
			_box(r, Vector3(0.5, 0.10, 0.34), Vector3(2.4, 1.09, -4.35), Color(0.72, 0.66, 0.50), false)
			for cn in range(3):
				_disc(r, 0.07, 0.03, Vector3(0.9 + float(cn) * 0.28, 0.84, -4.4), Color(0.80, 0.66, 0.22))
			_tbox(r, Vector3(0.9, 0.02, 0.7), Vector3(0.2, 0.83, -4.35), "paint", 1.0, Color(0.92, 0.90, 0.84), false)
			# a chair pushed back from the desk
			_box(r, Vector3(0.55, 0.08, 0.55), Vector3(1.5, 0.46, -3.2), Color(0.24, 0.22, 0.20))
			_box(r, Vector3(0.55, 0.62, 0.08), Vector3(1.5, 0.80, -2.94), Color(0.24, 0.22, 0.20))
			for cx in [1.28, 1.72]:
				for cz in [-3.42, -2.98]:
					_box(r, Vector3(0.06, 0.44, 0.06), Vector3(cx, 0.22, cz), Color(0.18, 0.17, 0.16))
			# the safe, in the far corner behind the desk
			_box(r, Vector3(1.2, 1.5, 1.0), Vector3(-4.9, 0.75, -4.4), Color(0.26, 0.27, 0.29))
			_box(r, Vector3(1.0, 1.1, 0.06), Vector3(-4.9, 0.85, -3.88), Color(0.40, 0.42, 0.45), false)
			_disc(r, 0.13, 0.10, Vector3(-4.9, 0.85, -3.82), Color(0.72, 0.74, 0.78))
			# crates of parts waiting to be weighed, along the left wall
			for ck in range(4):
				_box(r, Vector3(0.9, 0.55, 0.7), Vector3(-4.9, 0.28 + float(ck / 2) * 0.56, -1.7 - float(ck % 2) * 1.0), Color(0.52, 0.40, 0.24))
			_box(r, Vector3(0.7, 0.5, 0.6), Vector3(-5.0, 0.25, -3.1), Color(0.46, 0.35, 0.22))
			# the wall of photographs, on the wall he faces
			for px in [-1.5, -0.4, 0.7]:
				_box(r, Vector3(0.52, 0.66, 0.06), Vector3(px, 1.9, -4.9), Color(0.30, 0.22, 0.14), false)
				_box(r, Vector3(0.40, 0.52, 0.03), Vector3(px, 1.9, -4.85), Color(0.80, 0.74, 0.58), false)
			_box(r, Vector3(0.7, 0.5, 0.06), Vector3(-3.5, 2.1, -4.9), Color(0.86, 0.80, 0.58), false)
			# a filing cabinet and the yard's radio
			_box(r, Vector3(0.8, 1.35, 0.7), Vector3(4.3, 0.68, -4.5), Color(0.34, 0.35, 0.37))
			for fy in [0.35, 0.72, 1.09]:
				_box(r, Vector3(0.7, 0.05, 0.06), Vector3(4.3, fy, -4.14), Color(0.5, 0.51, 0.54), false)
			_box(r, Vector3(0.4, 0.3, 0.3), Vector3(4.3, 1.5, -4.6), Color(0.2, 0.2, 0.22), false)
			_pendant(r, Vector3(1.4, ROOM_H - 0.7, -3.4), 2.2)
			_pendant(r, Vector3(-2.0, ROOM_H - 0.7, -1.2), 1.7)
			_prop(r, id, "note", Vector3(0.2, 0.86, -4.35), Color(1, 1, 1), 0.7, "prop_note")
			# the outside of the room: the street sees its east wall, so that wall gets
			# a roller shutter, the yard's sign over it, vents and a downpipe, and the
			# roofline gets a coping, so it reads as the workshop it is and not a slab
			var fx: float = - ROOM_X * 0.5 - 0.36
			var steel2: = Color(0.34, 0.36, 0.38)
			_tbox(r, Vector3(0.10, 2.30, 2.70), Vector3(fx, 1.15, 0.6), "metal", 1.1, Color(0.50, 0.52, 0.55), false)
			for sb in range(9):
				_box(r, Vector3(0.12, 0.06, 2.70), Vector3(fx - 0.02, 0.14 + float(sb) * 0.27, 0.6), Color(0.30, 0.32, 0.34), false)
			_box(r, Vector3(0.14, 0.24, 2.90), Vector3(fx, 2.42, 0.6), steel2, false)
			_tbox(r, Vector3(0.08, 0.85, 3.30), Vector3(fx, 2.98, 0.6), "paint", 1.0, Color(0.86, 0.72, 0.20), false)
			_text3d(r, "SCRAP KINGS", Vector3(fx - 0.06, 3.02, 0.6), - 90.0, 60, Color(0.12, 0.10, 0.08))
			for vz in [-3.2, -1.4]:
				_box(r, Vector3(0.10, 0.55, 0.75), Vector3(fx, 2.55, vz), Color(0.22, 0.23, 0.24), false)
				for vf in range(4):
					_box(r, Vector3(0.13, 0.05, 0.65), Vector3(fx - 0.01, 2.34 + float(vf) * 0.13, vz), Color(0.42, 0.43, 0.45), false)
			_box(r, Vector3(0.12, ROOM_H, 0.12), Vector3(fx + 0.02, ROOM_H * 0.5, 3.4), Color(0.30, 0.30, 0.28), false)
			var fz2: float = ROOM_Z * 0.5 + 0.36
			_tbox(r, Vector3(2.70, 2.30, 0.10), Vector3(3.6, 1.15, fz2), "metal", 1.1, Color(0.50, 0.52, 0.55), false)
			for sb2 in range(9):
				_box(r, Vector3(2.70, 0.06, 0.12), Vector3(3.6, 0.14 + float(sb2) * 0.27, fz2 + 0.02), Color(0.30, 0.32, 0.34), false)
			_box(r, Vector3(2.90, 0.24, 0.14), Vector3(3.6, 2.42, fz2), steel2, false)
			_tbox(r, Vector3(3.30, 0.85, 0.08), Vector3(0.0, 2.98, fz2), "paint", 1.0, Color(0.86, 0.72, 0.20), false)
			_text3d(r, "SCRAP KINGS", Vector3(0.0, 3.02, fz2 + 0.06), 0.0, 60, Color(0.12, 0.10, 0.08))
			for vx2 in [-3.2, -1.4]:
				_box(r, Vector3(0.75, 0.55, 0.10), Vector3(vx2, 2.55, fz2), Color(0.22, 0.23, 0.24), false)
			_box(r, Vector3(0.12, ROOM_H, 0.12), Vector3(5.4, ROOM_H * 0.5, fz2 + 0.02), Color(0.30, 0.30, 0.28), false)
			_tbox(r, Vector3(ROOM_X + 1.0, 0.20, ROOM_Z + 1.0), Vector3(0, ROOM_H + 0.42, 0), "mg:Concrete", 0.4, Color(0.44, 0.43, 0.41), false)
		"garage", "hounds":
			_tbox(r, Vector3(3.4, 0.06, 0.9), Vector3(-2.6, 0.94, -4.3), "metal", 1.2, Color(0.8, 0.82, 0.85), false)
			_box(r, Vector3(3.4, 0.9, 0.85), Vector3(-2.6, 0.45, -4.3), Color(0.3, 0.3, 0.33))
			_box(r, Vector3(3.4, 0.06, 0.9), Vector3(-2.6, 0.02, -4.3), Color(0.22, 0.22, 0.24), false)
			_tbox(r, Vector3(2.6, 1.3, 0.06), Vector3(-2.6, 1.75, -4.85), "shopfront", 0.8, Color(0.7, 0.7, 0.72), false)
			for tx in [-3.6, -3.0, -2.4, -1.8]:
				_box(r, Vector3(0.07, 0.44, 0.07), Vector3(tx, 1.9, -4.8), Color(0.75, 0.76, 0.78), false)
			for ty in range(4):
				_disc(r, 0.34, 0.22, Vector3(3.6, 0.12 + ty * 0.23, -3.6), Color(0.12, 0.12, 0.13))
			_tbox(r, Vector3(0.7, 2.0, 2.6), Vector3(4.7, 1.0, -0.6), "metal", 1.1, Color(0.52, 0.53, 0.56))
			_box(r, Vector3(0.74, 0.08, 2.66), Vector3(4.7, 2.02, -0.6), Color(0.36, 0.37, 0.39), false)
			for sz5 in [-1.28, 1.28]:
				_box(r, Vector3(0.72, 2.0, 0.07), Vector3(4.7, 1.0, -0.6 + sz5), Color(0.40, 0.41, 0.43), false)
			for sy5 in [0.55, 1.15, 1.75]:
				_tbox(r, Vector3(0.66, 0.05, 2.52), Vector3(4.36, sy5, -0.6), "metal", 1.6, Color(0.44, 0.45, 0.48), false)
				_box(r, Vector3(0.05, 0.10, 2.52), Vector3(4.05, sy5 + 0.07, -0.6), Color(0.30, 0.31, 0.33), false)
			for bin in [[-1.15, 0.72, Color(0.30, 0.26, 0.18)], [-0.35, 0.72, Color(0.22, 0.26, 0.24)], [0.55, 1.32, Color(0.34, 0.22, 0.16)], [1.05, 0.72, Color(0.24, 0.24, 0.27)], [-0.95, 1.32, Color(0.28, 0.30, 0.26)]]:
				_tbox(r, Vector3(0.30, 0.24, 0.34), Vector3(4.34, float(bin[1]) + 0.14, float(bin[0])), "paint", 2.0, bin[2])
			for sy in [0.6, 1.2, 1.8]:
				_box(r, Vector3(0.62, 0.05, 2.4), Vector3(4.7, sy, -0.6), Color(0.5, 0.5, 0.52), false)
			for bx in [0.75, 1.35, 1.65]:
				_box(r, Vector3(0.4, 0.35, 0.5), Vector3(4.65, bx + 0.2, -1.2), Color(0.55, 0.42, 0.26), false)
			_disc(r, 0.28, 0.88, Vector3(-4.4, 0.44, 0.9), Color(0.55, 0.18, 0.14))
			_disc(r, 0.28, 0.03, Vector3(-4.4, 0.89, 0.9), Color(0.3, 0.1, 0.08))
			_board(r, Vector3(0.0, 2.1, -4.9), Vector3(1.3, 0.9, 0.06), "paint", 1.0, Color(0.9, 0.88, 0.8), 0.0, 3)
			_clock(r, Vector3(4.0, 2.4, -4.9))
			for px2 in [-3.5, 0.6]:
				_box(r, Vector3(1.4, 0.06, 0.3), Vector3(px2, ROOM_H - 0.1, 0.6), Color(0.9, 0.9, 0.88), false, 1.0)
				var gol: = OmniLight3D.new()
				gol.position = Vector3(px2, ROOM_H - 0.4, 0.6)
				gol.light_color = Color(0.95, 0.96, 1.0)
				gol.light_energy = 2.0
				gol.omni_range = 7.0
				r.add_child(gol)
			# crates, a toolbox, a jack, an oil stain, a poster and a lamp over the bench
			_box(r, Vector3(0.6, 0.5, 0.6), Vector3(2.0, 0.25, -2.0), Color(0.52, 0.4, 0.26))
			_box(r, Vector3(0.5, 0.4, 0.5), Vector3(2.3, 0.7, -1.85), Color(0.46, 0.35, 0.22), false)
			_box(r, Vector3(0.5, 0.25, 0.3), Vector3(-1.5, 1.06, -4.2), Color(0.6, 0.16, 0.14), false)
			_box(r, Vector3(0.18, 0.22, 0.16), Vector3(-3.6, 1.08, -4.2), Color(0.35, 0.36, 0.4), false)
			_box(r, Vector3(0.06, 0.06, 0.7), Vector3(-0.9, 0.1, -2.8), Color(0.3, 0.3, 0.32), false)
			_box(r, Vector3(0.4, 0.12, 0.24), Vector3(-1.15, 0.12, -2.8), Color(0.35, 0.35, 0.38), false)
			_disc(r, 0.7, 0.02, Vector3(1.1, 0.02, -3.0), Color(0.09, 0.09, 0.1))
			_board(r, Vector3(-3.6, 2.2, -4.9), Vector3(1.0, 0.7, 0.06), "mg:RedBrick", 1.2, Color(0.9, 0.86, 0.8), 0.0, 2)
			# a car up on a two-post lift, set back from the doorway so you do not
			# walk in underneath it
			var lift_z: float = -0.8
			for lx in [-2.5, 2.5]:
				_box(r, Vector3(0.18, 2.5, 0.18), Vector3(lx, 1.25, lift_z), Color(0.30, 0.31, 0.34))
				_box(r, Vector3(0.52, 0.12, 0.52), Vector3(lx, 0.06, lift_z), Color(0.3, 0.31, 0.34), false)
			_tbox(r, Vector3(4.4, 0.14, 1.42), Vector3(0.0, 1.6, lift_z), "metal", 1.0, Color(0.34, 0.35, 0.37))
			_box(r, Vector3(5.4, 0.12, 0.2), Vector3(0.0, 2.54, lift_z), Color(0.32, 0.33, 0.35), false)
			# a car, not a box: wheels first, then the body built above the axle line so
			# they stay visible, a bonnet and a boot lower than the cabin, glass set
			# into the cabin, lamps at both ends. The lift deck is at 1.67.
			var body_c: = Color(0.46, 0.13, 0.12)
			var body_d: = Color(0.32, 0.09, 0.08)
			var glass_c: = Color(0.12, 0.15, 0.18)
			var deck: float = 1.67
			for wx2 in [-1.30, 1.30]:
				for wz3 in [lift_z - 0.68, lift_z + 0.68]:
					var wh: = _disc(r, 0.33, 0.22, Vector3(wx2, deck + 0.33, wz3), Color(0.09, 0.09, 0.10))
					wh.rotation.x = PI * 0.5
					var hub: = _disc(r, 0.14, 0.04, Vector3(wx2, deck + 0.33, wz3 + (0.12 if wz3 < lift_z else - 0.12)), Color(0.58, 0.60, 0.63))
					hub.rotation.x = PI * 0.5
			_tbox(r, Vector3(3.90, 0.10, 1.46), Vector3(0.0, deck + 0.48, lift_z), "paint", 1.1, body_d)
			_tbox(r, Vector3(4.00, 0.34, 1.70), Vector3(0.0, deck + 0.70, lift_z), "paint", 1.2, body_c)
			_tbox(r, Vector3(1.25, 0.14, 1.62), Vector3(1.32, deck + 0.94, lift_z), "paint", 1.4, body_c.lightened(0.07))
			_tbox(r, Vector3(1.10, 0.16, 1.62), Vector3( - 1.42, deck + 0.95, lift_z), "paint", 1.4, body_c.darkened(0.05))
			_tbox(r, Vector3(1.90, 0.44, 1.52), Vector3( - 0.12, deck + 1.09, lift_z), "paint", 1.4, body_c)
			for wz2 in [lift_z - 0.75, lift_z + 0.75]:
				_box(r, Vector3(1.58, 0.30, 0.04), Vector3( - 0.12, deck + 1.11, wz2), glass_c, false)
			_box(r, Vector3(0.04, 0.28, 1.28), Vector3(0.84, deck + 1.11, lift_z), glass_c, false)
			_box(r, Vector3(0.04, 0.26, 1.28), Vector3( - 1.08, deck + 1.11, lift_z), glass_c, false)
			_tbox(r, Vector3(1.70, 0.07, 1.44), Vector3( - 0.12, deck + 1.34, lift_z), "paint", 1.6, body_c.lightened(0.10))
			for lz in [lift_z - 0.6, lift_z + 0.6]:
				_box(r, Vector3(0.06, 0.15, 0.32), Vector3(1.99, deck + 0.72, lz), Color(0.92, 0.90, 0.62), false, 0.6)
				_box(r, Vector3(0.06, 0.13, 0.28), Vector3( - 1.99, deck + 0.74, lz), Color(0.62, 0.10, 0.10), false)
			_box(r, Vector3(0.04, 0.15, 0.42), Vector3( - 2.01, deck + 0.56, lift_z), Color(0.90, 0.90, 0.88), false)
			# a second tyre stack, and parts on the wall by the bench
			for ty2 in range(6):
				_disc(r, 0.33, 0.21, Vector3(-4.3, 0.11 + ty2 * 0.22, -1.6), Color(0.11, 0.11, 0.12))
			for py in [1.12, 1.52]:
				_tbox(r, Vector3(1.7, 0.06, 0.42), Vector3(2.7, py, -4.8), "metal", 1.4, Color(0.7, 0.72, 0.75), false)
			for px3 in [2.15, 2.6, 3.05]:
				_box(r, Vector3(0.26, 0.22, 0.24), Vector3(px3, 1.6, -4.8), Color(0.5, 0.42, 0.3), false)
			_box(r, Vector3(0.3, 0.36, 0.28), Vector3(2.2, 1.33, -4.8), Color(0.62, 0.2, 0.16), false)
			_pendant(r, Vector3(-2.6, ROOM_H - 0.85, -3.5), 2.3)
			_box(r, Vector3(0.6, 0.45, 0.5), Vector3(4.1, 0.22, -0.2), Color(0.5, 0.38, 0.24))
			_box(r, Vector3(0.5, 0.35, 0.45), Vector3(4.2, 0.62, -0.1), Color(0.46, 0.34, 0.2), false)
			_prop(r, id, "box", Vector3(0.0, 1.05, -3.4), Color(1.0, 0.85, 0.2), 1.0, "prop_box")
		"vipers":
			# dark ceiling: the only light in here is one pendant over the middle
			_tbox(r, Vector3(ROOM_X - 0.1, 0.08, ROOM_Z - 0.1), Vector3(0, ROOM_H - 0.06, 0), "mg:Concrete", 0.2, Color(0.40, 0.37, 0.40))
			_box(r, Vector3(0.04, 0.55, 0.04), Vector3(0, ROOM_H - 0.30, 1.2), Color(0.12, 0.12, 0.13), false)
			var shade: = CylinderMesh.new()
			shade.top_radius = 0.08
			shade.bottom_radius = 0.30
			shade.height = 0.24
			var sm: = MeshInstance3D.new()
			sm.mesh = shade
			sm.material_override = _texmat("metal", 1.2, Color(0.5, 0.44, 0.4))
			sm.position = Vector3(0, ROOM_H - 0.60, 1.2)
			r.add_child(sm)
			var bulb: = SphereMesh.new()
			bulb.radius = 0.07
			bulb.height = 0.14
			var bmi: = MeshInstance3D.new()
			bmi.mesh = bulb
			bmi.material_override = _m(Color(1.0, 0.88, 0.62), 2.6)
			bmi.position = Vector3(0, ROOM_H - 0.70, 1.2)
			r.add_child(bmi)
			# the counter is a barricade now: panelled front, metal top, cash on it
			_tbox(r, Vector3(6.4, 0.98, 0.9), Vector3(0.0, 0.49, -2.6), "shopfront", 0.7, Color(0.44, 0.26, 0.56))
			_box(r, Vector3(6.4, 0.10, 0.92), Vector3(0.0, 0.05, -2.6), Color(0.15, 0.13, 0.17), false)
			for px5 in [-2.4, -1.2, 0.0, 1.2, 2.4]:
				_box(r, Vector3(1.02, 0.62, 0.04), Vector3(px5, 0.52, -2.14), Color(0.33, 0.18, 0.43), false)
				_box(r, Vector3(1.02, 0.05, 0.06), Vector3(px5, 0.86, -2.13), Color(0.58, 0.50, 0.64), false)
			_tbox(r, Vector3(6.5, 0.07, 1.0), Vector3(0.0, 1.01, -2.6), "metal", 0.9, Color(0.72, 0.72, 0.74))
			_box(r, Vector3(6.2, 0.08, 0.06), Vector3(0.0, 0.94, -2.14), Color(0.5, 0.42, 0.55), false)
			_tbox(r, Vector3(6.3, 0.14, 0.06), Vector3(0.0, 0.10, -2.14), "metal", 1.0, Color(0.4, 0.4, 0.42), false)
			# the takings are being counted on the counter. Four plain tan blocks read
			# as cardboard cartons, so the money is banded note stacks in a cash box
			var note_c: = Color(0.66, 0.68, 0.56)
			var band_c: = Color(0.26, 0.21, 0.15)
			for st in [[-1.32, -2.78, 3], [-1.02, -2.62, 3], [-1.18, -2.42, 2]]:
				for nb in range(int(st[2])):
					var by: float = 1.076 + 0.056 * float(nb)
					_box(r, Vector3(0.26, 0.052, 0.17), Vector3(float(st[0]), by, float(st[1])), note_c, false)
					_box(r, Vector3(0.262, 0.054, 0.04), Vector3(float(st[0]), by, float(st[1])), band_c, false)
			# an open steel cash box, notes standing in it
			_box(r, Vector3(0.36, 0.03, 0.26), Vector3(0.30, 1.06, -2.72), Color(0.20, 0.24, 0.21), false)
			for cz2 in [-2.85, -2.59]:
				_box(r, Vector3(0.36, 0.10, 0.02), Vector3(0.30, 1.10, cz2), Color(0.20, 0.24, 0.21), false)
			for cx2 in [0.13, 0.47]:
				_box(r, Vector3(0.02, 0.10, 0.26), Vector3(cx2, 1.10, -2.72), Color(0.20, 0.24, 0.21), false)
			_box(r, Vector3(0.30, 0.07, 0.20), Vector3(0.30, 1.095, -2.72), note_c, false)
			# --- the bar in the back-left corner: counter along the left wall,
			# --- the working side behind it, bottles on the wall behind that
			var bar_wood: = Color(0.20, 0.12, 0.15)
			var bar_trim: = Color(0.42, 0.28, 0.33)
			_box(r, Vector3(0.52, 0.09, 3.6), Vector3(-4.62, 0.045, -2.8), Color(0.11, 0.09, 0.12), false)
			_tbox(r, Vector3(0.55, 0.90, 3.6), Vector3(-4.62, 0.53, -2.8), "shopfront", 0.55, bar_wood)
			# four recessed panels and a rail between them
			for pz in [-4.15, -3.25, -2.35, -1.45]:
				_box(r, Vector3(0.04, 0.50, 0.70), Vector3(-4.335, 0.55, pz), bar_wood.darkened(0.30), false)
				_box(r, Vector3(0.03, 0.03, 0.78), Vector3(-4.34, 0.88, pz), bar_wood.lightened(0.10), false)
			# the top: a dark stone slab overhanging the front
			_tbox(r, Vector3(0.74, 0.07, 3.74), Vector3(-4.60, 1.015, -2.8), "metal", 0.35, Color(0.20, 0.18, 0.21))
			_box(r, Vector3(0.76, 0.02, 3.76), Vector3(-4.60, 1.055, -2.8), Color(0.27, 0.24, 0.27), false)
			# brass foot rail on two brackets
			_box(r, Vector3(0.045, 0.045, 3.4), Vector3(-4.24, 0.26, -2.8), Color(0.34, 0.26, 0.13), false)
			for pz in [-4.20, -1.40]:
				_box(r, Vector3(0.12, 0.035, 0.035), Vector3(-4.31, 0.26, pz), Color(0.28, 0.22, 0.12), false)
			# back bar: dark panel, a mirror, three shelves
			_tbox(r, Vector3(0.08, 2.00, 3.60), Vector3(-5.84, 1.45, -2.8), "shopfront", 0.45, Color(0.19, 0.12, 0.16))
			_box(r, Vector3(0.03, 0.58, 2.30), Vector3(-5.79, 1.74, -2.8), Color(0.29, 0.30, 0.32), false)
			# two shelf bays with a gap where the man stands, so no board is ever
			# behind his head from any camera
			for sy in [1.42, 1.96, 2.50]:
				_tbox(r, Vector3(0.30, 0.05, 1.40), Vector3(-5.68, sy, -3.90), "shopfront", 0.8, Color(0.29, 0.20, 0.14))
				_tbox(r, Vector3(0.30, 0.05, 1.00), Vector3(-5.68, sy, -1.50), "shopfront", 0.8, Color(0.29, 0.20, 0.14))
			# bottles, all of them in one draw call: three shelves, mixed heights
			var bxs: = []
			for sy in [1.42, 1.96, 2.50]:
				for bz in [-4.30, -4.06, -3.82, -3.58, -3.34, -1.94, -1.70, -1.46]:
					bxs.append([sy, bz])
			var bcol: = [Color(0.22, 0.15, 0.06), Color(0.08, 0.13, 0.08), Color(0.17, 0.18, 0.17)]
			var bmesh: = CylinderMesh.new()
			bmesh.top_radius = 0.048
			bmesh.bottom_radius = 0.050
			bmesh.height = 1.0
			bmesh.radial_segments = 8
			bmesh.rings = 1
			var bmat: = StandardMaterial3D.new()
			bmat.vertex_color_use_as_albedo = true
			bmat.roughness = 0.20
			bmat.metallic = 0.12
			bmesh.surface_set_material(0, bmat)
			var bmm: = MultiMesh.new()
			bmm.transform_format = MultiMesh.TRANSFORM_3D
			bmm.use_colors = true
			bmm.mesh = bmesh
			bmm.instance_count = bxs.size()
			for ii in range(bxs.size()):
				var bh: float = 0.24 + 0.055 * float(ii % 3)
				var btr: = Transform3D(Basis().scaled(Vector3(1.0, bh, 1.0)), Vector3(-5.66, float(bxs[ii][0]) + 0.03 + bh * 0.5, float(bxs[ii][1])))
				bmm.set_instance_transform(ii, btr)
				bmm.set_instance_color(ii, bcol[ii % 3].lightened(0.05 * float(ii % 2)))
			var bmmi: = MultiMeshInstance3D.new()
			bmmi.multimesh = bmm
			r.add_child(bmmi)
			# necks, so a bottle reads as a bottle and not as a coloured stick
			var nmesh: = CylinderMesh.new()
			nmesh.top_radius = 0.016
			nmesh.bottom_radius = 0.030
			nmesh.height = 0.13
			nmesh.radial_segments = 8
			nmesh.rings = 1
			var nmat: = StandardMaterial3D.new()
			nmat.vertex_color_use_as_albedo = true
			nmat.roughness = 0.20
			nmat.metallic = 0.12
			nmesh.surface_set_material(0, nmat)
			var nmm: = MultiMesh.new()
			nmm.transform_format = MultiMesh.TRANSFORM_3D
			nmm.use_colors = true
			nmm.mesh = nmesh
			nmm.instance_count = bxs.size()
			for ii in range(bxs.size()):
				var bh2: float = 0.24 + 0.055 * float(ii % 3)
				nmm.set_instance_transform(ii, Transform3D(Basis(), Vector3(-5.66, float(bxs[ii][0]) + 0.03 + bh2 + 0.055, float(bxs[ii][1]))))
				nmm.set_instance_color(ii, bcol[ii % 3].lightened(0.05 * float(ii % 2)))
			var nmmi: = MultiMeshInstance3D.new()
			nmmi.multimesh = nmm
			r.add_child(nmmi)
			# glasses on the counter, and the tap
			var gxs: = [[-3.10, 0.9], [-2.98, 1.5], [-3.16, 2.3], [-2.90, 3.1]]
			var gmesh: = CylinderMesh.new()
			gmesh.top_radius = 0.044
			gmesh.bottom_radius = 0.034
			gmesh.height = 0.10
			gmesh.radial_segments = 8
			gmesh.rings = 1
			var gmat: = StandardMaterial3D.new()
			gmat.albedo_color = Color(0.30, 0.31, 0.29)
			gmat.roughness = 0.45
			gmat.metallic = 0.15
			gmesh.surface_set_material(0, gmat)
			var gmm: = MultiMesh.new()
			gmm.transform_format = MultiMesh.TRANSFORM_3D
			gmm.mesh = gmesh
			gmm.instance_count = gxs.size()
			for ii in range(gxs.size()):
				gmm.set_instance_transform(ii, Transform3D(Basis(), Vector3(-4.72, 1.115, float(gxs[ii][0]))))
			var gmmi: = MultiMeshInstance3D.new()
			gmmi.multimesh = gmm
			r.add_child(gmmi)
			# a keg under the counter end, the tap block on the top
			_tbox(r, Vector3(0.34, 0.46, 0.34), Vector3(-4.72, 0.28, -1.30), "metal", 1.2, Color(0.44, 0.45, 0.47))
			_box(r, Vector3(0.12, 0.18, 0.14), Vector3(-4.66, 1.15, -1.62), Color(0.26, 0.26, 0.28), false)
			for tz in [-1.68, -1.56]:
				_box(r, Vector3(0.025, 0.11, 0.025), Vector3(-4.66, 1.29, tz), Color(0.32, 0.24, 0.11), false)
			# three stools on the working side of the rail
			var stoolmat: = StandardMaterial3D.new()
			stoolmat.albedo_color = Color(0.17, 0.16, 0.17)
			stoolmat.roughness = 0.55
			stoolmat.metallic = 0.35
			for sz in [-3.90, -2.80, -1.70]:
				var seat: = CylinderMesh.new()
				seat.top_radius = 0.19
				seat.bottom_radius = 0.17
				seat.height = 0.07
				seat.radial_segments = 12
				var smi: = MeshInstance3D.new()
				smi.mesh = seat
				smi.material_override = stoolmat
				smi.position = Vector3(-3.85, 0.66, sz)
				r.add_child(smi)
				var col: = CylinderMesh.new()
				col.top_radius = 0.035
				col.bottom_radius = 0.045
				col.height = 0.60
				col.radial_segments = 8
				var cmi2: = MeshInstance3D.new()
				cmi2.mesh = col
				cmi2.material_override = stoolmat
				cmi2.position = Vector3(-3.85, 0.32, sz)
				r.add_child(cmi2)
				var bs: = CylinderMesh.new()
				bs.top_radius = 0.22
				bs.bottom_radius = 0.24
				bs.height = 0.03
				bs.radial_segments = 12
				var bsi: = MeshInstance3D.new()
				bsi.mesh = bs
				bsi.material_override = stoolmat
				bsi.position = Vector3(-3.85, 0.015, sz)
				r.add_child(bsi)
			# one warm light over the bar, and a dim one inside the bottles
			_gang_member(r, Vector3(-5.04, 0.0, -2.60), -PI * 0.5, Color(0.15, 0.14, 0.16))
			# the man behind the counter is the one who hands out runs: the prompt
			# sits on the customer side of the bar top, where a man actually stands
			_prop(r, id, "barman", Vector3(-4.15, 0.80, -2.60), Color(1.0, 0.85, 0.2), 1.0, "prop_barman")
			_pendant(r, Vector3(-4.30, ROOM_H - 0.78, -2.80), 1.9)
			var bl: = OmniLight3D.new()
			bl.position = Vector3(-5.25, 1.85, -2.80)
			bl.omni_range = 4.2
			bl.light_energy = 0.42
			bl.light_color = Color(1.0, 0.76, 0.48)
			r.add_child(bl)
			# bare shelves on the back wall, on real brackets, one leaning out
			for sy in [1.15, 1.75, 2.35]:
				_tbox(r, Vector3(5.4, 0.06, 0.55), Vector3(-0.6, sy, -4.55), "shopfront", 1.1, Color(0.58, 0.46, 0.32))
				_tbox(r, Vector3(5.4, 0.5, 0.05), Vector3(-0.6, sy + 0.28, -4.8), "shopfront", 1.4, Color(0.5, 0.43, 0.33), false)
				for bxx in [-3.1, -0.6, 1.9]:
					_box(r, Vector3(0.05, 0.30, 0.42), Vector3(bxx, sy - 0.16, -4.7), Color(0.28, 0.28, 0.3), false)
			var lean: = _tbox(r, Vector3(0.9, 0.05, 0.45), Vector3(2.7, 1.55, -4.42), "shopfront", 1.4, Color(0.5, 0.4, 0.28), false)
			lean.rotation.z = 0.26
			_tbox(r, Vector3(0.34, 0.3, 0.3), Vector3(-2.6, 1.33, -4.5), "shopfront", 2.2, Color(0.66, 0.54, 0.4), false)
			_tbox(r, Vector3(0.42, 0.14, 0.3), Vector3(-1.1, 1.25, -4.5), "paint", 1.2, Color(0.5, 0.46, 0.42), false)
			_tbox(r, Vector3(0.5, 0.36, 0.34), Vector3(1.2, 1.9, -4.5), "shopfront", 2.0, Color(0.6, 0.48, 0.34), false)
			# the safe, out where the room can see it, beside the counter
			_tbox(r, Vector3(1.0, 0.10, 0.9), Vector3(4.35, 0.05, 0.55), "metal", 1.6, Color(0.2, 0.21, 0.23))
			_tbox(r, Vector3(0.94, 0.94, 0.84), Vector3(4.35, 0.57, 0.55), "metal", 1.1, Color(0.40, 0.42, 0.45))
			_box(r, Vector3(0.84, 0.84, 0.03), Vector3(4.35, 0.58, 0.975), Color(0.28, 0.29, 0.31), false)
			for fr in [[0.0, 0.84, 0.88, 0.05], [0.0, 0.32, 0.88, 0.05], [0.42, 0.58, 0.05, 0.56], [-0.42, 0.58, 0.05, 0.56]]:
				_box(r, Vector3(float(fr[2]), float(fr[3]), 0.04), Vector3(4.35 + float(fr[0]), float(fr[1]), 0.99), Color(0.50, 0.51, 0.54), false)
			var dial: = CylinderMesh.new()
			dial.top_radius = 0.11
			dial.bottom_radius = 0.11
			dial.height = 0.06
			dial.radial_segments = 18
			var dmi: = MeshInstance3D.new()
			dmi.mesh = dial
			dmi.material_override = _texmat("metal", 3.0, Color(0.62, 0.63, 0.66))
			dmi.rotation.x = PI * 0.5
			dmi.position = Vector3(4.02, 0.62, 1.01)
			r.add_child(dmi)
			_box(r, Vector3(0.05, 0.26, 0.05), Vector3(4.02, 0.30, 1.00), Color(0.20, 0.20, 0.22), false)
			_box(r, Vector3(0.34, 0.12, 0.02), Vector3(4.52, 0.30, 0.99), Color(0.72, 0.70, 0.60), false)
			_box(r, Vector3(0.84, 0.04, 0.05), Vector3(4.35, 0.98, 0.97), Color(0.52, 0.53, 0.56), false)
			_tbox(r, Vector3(1.0, 0.06, 0.9), Vector3(4.35, 1.07, 0.55), "metal", 1.8, Color(0.38, 0.4, 0.44))
			_tbox(r, Vector3(0.86, 0.80, 0.04), Vector3(4.35, 0.58, 0.968), "metal", 2.2, Color(0.58, 0.6, 0.64), false)
			_box(r, Vector3(0.94, 0.90, 0.02), Vector3(4.35, 0.58, 0.947), Color(0.08, 0.08, 0.09), false)
			_box(r, Vector3(0.05, 0.80, 0.05), Vector3(3.98, 0.56, 0.985), Color(0.2, 0.2, 0.22), false)
			for hy in [0.20, 0.92]:
				_box(r, Vector3(0.10, 0.07, 0.06), Vector3(3.98, hy, 0.99), Color(0.24, 0.24, 0.26), false)
			var dl5: = CylinderMesh.new()
			dl5.top_radius = 0.11
			dl5.bottom_radius = 0.11
			dl5.height = 0.06
			var dm: = MeshInstance3D.new()
			dm.mesh = dial
			dm.material_override = _texmat("metal", 2.6, Color(0.72, 0.74, 0.78))
			dm.position = Vector3(4.52, 0.62, 1.00)
			dm.rotation.x = PI * 0.5
			r.add_child(dm)
			_box(r, Vector3(0.16, 0.09, 0.05), Vector3(4.52, 0.34, 0.99), Color(0.9, 0.86, 0.4), false, 0.5)
			_box(r, Vector3(0.12, 0.12, 0.05), Vector3(4.16, 0.86, 0.99), Color(0.66, 0.16, 0.14), false, 0.7)
			for ch in [[4.20, 0.98], [4.44, 0.30], [4.28, 0.20]]:
				_box(r, Vector3(0.10, 0.07, 0.03), Vector3(float(ch[0]), float(ch[1]), 0.99), Color(0.34, 0.35, 0.37), false)
			_tbox(r, Vector3(0.9, 0.9, 0.9), Vector3(3.3, 0.45, -4.0), "shopfront", 1.2, Color(0.6, 0.48, 0.34))
			_tbox(r, Vector3(0.8, 0.8, 0.8), Vector3(3.4, 1.3, -4.1), "shopfront", 1.4, Color(0.54, 0.42, 0.3))
			_tbox(r, Vector3(0.7, 0.7, 0.7), Vector3(3.25, 2.0, -4.05), "shopfront", 1.6, Color(0.58, 0.46, 0.32))
			# the mattress corner, a heater, a chair on its side, cables
			_tbox(r, Vector3(0.9, 0.16, 1.9), Vector3(4.0, 0.08, -2.6), "paint", 0.9, Color(0.5, 0.48, 0.52))
			_tbox(r, Vector3(0.84, 0.07, 1.82), Vector3(4.0, 0.19, -2.6), "paint", 1.3, Color(0.72, 0.68, 0.58))
			_tbox(r, Vector3(0.40, 0.16, 0.60), Vector3(4.0, 0.30, -3.3), "paint", 1.6, Color(0.78, 0.76, 0.7), false)
			var blk: = _tbox(r, Vector3(0.78, 0.13, 0.85), Vector3(4.0, 0.27, -2.0), "paint", 1.5, Color(0.34, 0.3, 0.42), false)
			blk.rotation.x = 0.05
			var chair: = Node3D.new()
			chair.position = Vector3(-1.4, 0.24, 1.9)
			chair.rotation = Vector3(0, 0.7, PI * 0.5)
			r.add_child(chair)
			_tbox(chair, Vector3(0.46, 0.06, 0.46), Vector3(0, 0, 0), "shopfront", 2.0, Color(0.5, 0.42, 0.3), false)
			_tbox(chair, Vector3(0.06, 0.46, 0.46), Vector3(-0.2, 0.24, 0), "shopfront", 2.0, Color(0.46, 0.38, 0.28), false)
			# a coil of cable on the floor by the barrel, not a straight run
			for cy in [0.02, 0.045]:
				var coil: = TorusMesh.new()
				coil.inner_radius = 0.28
				coil.outer_radius = 0.36
				var cmi: = MeshInstance3D.new()
				cmi.mesh = coil
				cmi.material_override = _texmat("metal", 3.0, Color(0.16, 0.15, 0.14))
				cmi.position = Vector3(3.3, cy, 2.6)
				r.add_child(cmi)
			var coatcols: = [Color(0.22, 0.24, 0.16), Color(0.14, 0.16, 0.26), Color(0.28, 0.2, 0.14), Color(0.3, 0.16, 0.4)]
			var ci: = 0
			for jx in [-3.4, -2.7, -2.0, -1.3]:
				var cc: Color = coatcols[ci]
				ci += 1
				_tbox(r, Vector3(0.40, 0.86, 0.15), Vector3(jx, 1.62, -4.62), "paint", 1.4, cc, false)
				_tbox(r, Vector3(0.50, 0.12, 0.17), Vector3(jx, 2.02, -4.62), "paint", 1.6, cc.darkened(0.15), false)
				_tbox(r, Vector3(0.22, 0.18, 0.16), Vector3(jx, 2.14, -4.60), "paint", 1.8, cc.darkened(0.3), false)
				for sgn in [-1.0, 1.0]:
					var sl: = _tbox(r, Vector3(0.11, 0.62, 0.13), Vector3(jx + sgn * 0.245, 1.72, -4.60), "paint", 1.8, cc.darkened(0.08), false)
					sl.rotation.z = sgn * 0.10
				_box(r, Vector3(0.05, 0.10, 0.05), Vector3(jx, 2.24, -4.76), Color(0.42, 0.42, 0.44), false)
			_tbox(r, Vector3(0.8, 0.3, 0.45), Vector3(0.9, 0.15, -1.2), "paint", 1.4, Color(0.24, 0.2, 0.26))
			# the fire barrel: charred rim, burning inside, a warm glow on the wall
			var barrel: = CylinderMesh.new()
			barrel.top_radius = 0.34
			barrel.bottom_radius = 0.34
			barrel.height = 0.9
			barrel.radial_segments = 20
			var bm: = MeshInstance3D.new()
			bm.mesh = barrel
			bm.material_override = _texmat("metal", 2.2, Color(0.34, 0.31, 0.3))
			bm.position = Vector3(4.1, 0.45, 1.9)
			r.add_child(bm)
			var rim: = TorusMesh.new()
			rim.inner_radius = 0.27
			rim.outer_radius = 0.35
			var rmi: = MeshInstance3D.new()
			rmi.mesh = rim
			rmi.material_override = _texmat("metal", 2.4, Color(0.14, 0.12, 0.11))
			rmi.position = Vector3(4.1, 0.93, 1.9)
			r.add_child(rmi)
			var embers: = CylinderMesh.new()
			embers.top_radius = 0.29
			embers.bottom_radius = 0.29
			embers.height = 0.05
			embers.radial_segments = 20
			var em: = MeshInstance3D.new()
			em.mesh = embers
			em.material_override = _m(Color(1.0, 0.42, 0.1), 0.55)
			em.position = Vector3(4.1, 0.915, 1.9)
			r.add_child(em)
			for ch in [Vector3(3.95, 0.94, 1.78), Vector3(4.24, 0.94, 2.0), Vector3(4.02, 0.94, 2.04), Vector3(4.18, 0.94, 1.8), Vector3(3.98, 0.94, 1.98)]:
				var chb: = _box(r, Vector3(0.11, 0.045, 0.10), ch, Color(0.1, 0.08, 0.07), false)
				chb.rotation.y = float(ch.x) * 3.0
			var fl_light: = OmniLight3D.new()
			fl_light.position = Vector3(4.1, 1.55, 1.9)
			fl_light.omni_range = 6.5
			fl_light.light_energy = 0.5
			fl_light.light_color = Color(1.0, 0.55, 0.22)
			r.add_child(fl_light)
			# a dim fill over the counter so the back of the room is not black
			var fill: = OmniLight3D.new()
			fill.position = Vector3(-0.4, 2.7, -2.6)
			fill.omni_range = 8.5
			fill.light_energy = 0.55
			fill.light_color = Color(0.95, 0.9, 0.82)
			r.add_child(fill)
			# framed boards on the wall: backing, frame, a plate inside with its own tone
			for bd in [[Vector3(4.86, 1.85, -3.0), Color(0.42, 0.2, 0.54), Color(0.62, 0.42, 0.72)],
					[Vector3(4.86, 1.85, -0.5), Color(0.3, 0.34, 0.5), Color(0.55, 0.6, 0.72)],
					[Vector3(4.86, 1.85, 2.0), Color(0.5, 0.24, 0.3), Color(0.68, 0.45, 0.42)],
					[Vector3(4.86, 1.85, 3.8), Color(0.32, 0.3, 0.34), Color(0.6, 0.56, 0.5)]]:
				var bp: Vector3 = bd[0]
				_box(r, Vector3(0.03, 0.98, 0.72), Vector3(bp.x + 0.02, bp.y, bp.z), Color(0.1, 0.09, 0.12), false)
				_tbox(r, Vector3(0.05, 0.86, 0.60), Vector3(bp.x, bp.y, bp.z), "paint", 1.1, bd[1], false)
				_tbox(r, Vector3(0.03, 0.5, 0.34), Vector3(bp.x - 0.04, bp.y + 0.05, bp.z), "paint", 2.0, bd[2], false)
			# the wall the door is set in, the first thing you see walking in
			_box(r, Vector3(2.6, 0.07, 0.07), Vector3(3.0, 2.05, hz - 0.14), Color(0.32, 0.3, 0.28), false)
			var coatcols2: = [Color(0.24, 0.26, 0.18), Color(0.13, 0.15, 0.25), Color(0.3, 0.21, 0.14), Color(0.3, 0.16, 0.4)]
			var ci2: = 0
			for cx in [2.0, 2.7, 3.4, 4.1]:
				var cc2: Color = coatcols2[ci2]
				ci2 += 1
				# a coat on a hook: body, shoulders, two sleeves, a hood, and the hook
				_tbox(r, Vector3(0.40, 0.84, 0.15), Vector3(cx, 1.60, hz - 0.30), "paint", 1.4, cc2, false)
				_tbox(r, Vector3(0.50, 0.12, 0.17), Vector3(cx, 1.99, hz - 0.30), "paint", 1.6, cc2.darkened(0.18), false)
				_tbox(r, Vector3(0.22, 0.17, 0.16), Vector3(cx, 2.11, hz - 0.28), "paint", 1.8, cc2.darkened(0.34), false)
				for sgn2 in [-1.0, 1.0]:
					var sl2: = _tbox(r, Vector3(0.11, 0.60, 0.13), Vector3(cx + sgn2 * 0.245, 1.70, hz - 0.28), "paint", 1.8, cc2.darkened(0.1), false)
					sl2.rotation.z = sgn2 * 0.10
				_box(r, Vector3(0.05, 0.10, 0.05), Vector3(cx, 2.22, hz - 0.16), Color(0.42, 0.42, 0.44), false)
			_tbox(r, Vector3(0.9, 1.1, 0.05), Vector3(1.1, 1.9, hz - 0.16), "paint", 1.3, Color(0.66, 0.6, 0.44), false)
			_box(r, Vector3(0.5, 0.7, 0.02), Vector3(1.25, 1.7, hz - 0.19), Color(0.5, 0.46, 0.36), false)
			for ty in [0.18, 0.52, 0.86]:
				var tyre: = CylinderMesh.new()
				tyre.top_radius = 0.34
				tyre.bottom_radius = 0.34
				tyre.height = 0.22
				var tm: = MeshInstance3D.new()
				tm.mesh = tyre
				tm.material_override = _texmat("metal", 3.0, Color(0.14, 0.14, 0.15))
				tm.position = Vector3(5.0, ty, hz - 0.7)
				r.add_child(tm)
			_tbox(r, Vector3(1.3, 1.1, 0.06), Vector3(-3.0, 1.95, hz - 0.16), "shopfront", 1.2, Color(0.42, 0.38, 0.34), false)
			for pl in [[1.85, 0.1], [2.05, -0.14], [2.2, 0.06]]:
				var plank: = _box(r, Vector3(1.4, 0.14, 0.05), Vector3(-3.0, float(pl[0]), hz - 0.20), Color(0.36, 0.3, 0.24), false)
				plank.rotation.z = float(pl[1])
			# the wall the door faces: a map, a table and two chairs, a duffel
			_tbox(r, Vector3(2.2, 1.2, 0.06), Vector3(1.6, 1.95, -4.86), "paint", 0.9, Color(0.66, 0.62, 0.5), false)
			_box(r, Vector3(2.34, 1.34, 0.03), Vector3(1.6, 1.95, -4.9), Color(0.14, 0.12, 0.12), false)
			_tbox(r, Vector3(1.3, 0.07, 0.9), Vector3(-2.8, 0.74, -1.2), "shopfront", 1.4, Color(0.5, 0.4, 0.3), false)
			for lx in [-3.3, -2.3]:
				_box(r, Vector3(0.07, 0.72, 0.07), Vector3(lx, 0.36, -1.2), Color(0.28, 0.26, 0.24), false)
			_tbox(r, Vector3(0.5, 0.5, 0.5), Vector3(-3.6, 0.25, -1.6), "shopfront", 2.0, Color(0.44, 0.36, 0.26), false)
			_tbox(r, Vector3(0.5, 0.5, 0.5), Vector3(-2.0, 0.25, -0.7), "shopfront", 2.0, Color(0.44, 0.36, 0.26), false)
			_tbox(r, Vector3(0.7, 0.32, 0.36), Vector3(2.6, 0.16, 0.9), "paint", 1.2, Color(0.22, 0.2, 0.24))
		"shop":
			# counter: panelled front, metal top, a lip and a till
			# the floor is worn concrete, not a default tile: patches, a rubber mat
			# behind the counter and a scuff where the door swings
			for pch in [Vector2(-3.4, 1.2), Vector2(2.6, 2.9), Vector2(0.6, -1.2), Vector2(-1.8, 3.4)]:
				_box(r, Vector3(2.4 + 0.6 * float(int(pch.y) % 3), 0.02, 1.7 + 0.5 * float(int(pch.x) % 2)), Vector3(pch.x, 0.02, pch.y), Color(0.26, 0.25, 0.24), false)
			_box(r, Vector3(5.2, 0.04, 1.6), Vector3(0.0, 0.03, -3.6), Color(0.14, 0.14, 0.14), false)
			_box(r, Vector3(1.7, 0.02, 1.3), Vector3(0.0, 0.03, 4.2), Color(0.28, 0.27, 0.25), false)
			# counter: wood front on a kick board, a dark stone top, a register and a
			# felt tray of pistols out where a customer can see them
			_tbox(r, Vector3(6.0, 0.86, 0.85), Vector3(0.0, 0.47, -2.8), "mg:WoodFloor", 0.7, Color(0.44, 0.29, 0.17))
			_box(r, Vector3(6.0, 0.10, 0.85), Vector3(0.0, 0.05, -2.8), Color(0.16, 0.15, 0.14), false)
			_box(r, Vector3(6.14, 0.09, 0.99), Vector3(0.0, 0.95, -2.8), Color(0.19, 0.18, 0.17))
			_box(r, Vector3(6.0, 0.07, 0.07), Vector3(0.0, 0.90, -2.33), Color(0.30, 0.20, 0.12), false)
			_box(r, Vector3(0.46, 0.30, 0.40), Vector3(1.7, 1.15, -2.86), Color(0.24, 0.25, 0.27))
			_box(r, Vector3(0.52, 0.06, 0.44), Vector3(1.7, 1.00, -2.86), Color(0.34, 0.35, 0.37), false)
			_box(r, Vector3(0.30, 0.20, 0.04), Vector3(1.7, 1.34, -3.03), Color(0.52, 0.60, 0.58), false)
			_box(r, Vector3(0.16, 0.10, 0.22), Vector3(2.2, 1.03, -2.70), Color(0.30, 0.31, 0.33), false)
			_box(r, Vector3(1.5, 0.05, 0.55), Vector3(-1.3, 1.02, -2.80), Color(0.15, 0.21, 0.17), false)
			for gi in range(3):
				var gp: Array = WeaponRegScript.by_kind("pistol")
				if gi < gp.size():
					var gpp: Dictionary = gp[gi]
					_gun_mesh(r, gpp, Vector3(-1.85 + 0.55 * float(gi), 1.09, -2.80), _gun_mult(gpp, 0.27), 90.0)
			_tbox(r, Vector3(5.0, 2.0, 0.5), Vector3(0.0, 1.2, -4.7), "mg:WoodFloor", 0.6, Color(0.34, 0.24, 0.15))
			_board(r, Vector3(-3.2, 2.2, -4.9), Vector3(1.2, 0.8, 0.06), "paint", 1.0, Color(0.95, 0.93, 0.85), 0.0, 3)
			_clock(r, Vector3(3.0, 2.3, -4.9))
			# shelving either side of the door: boxes, ammo tins, cleaning kits
			for sx4 in [-4.6, 4.6]:
				_box(r, Vector3(1.5, 2.1, 0.45), Vector3(sx4, 1.05, 3.9), Color(0.32, 0.24, 0.16))
				for sy4 in [0.45, 0.95, 1.45, 1.95]:
					_box(r, Vector3(1.42, 0.05, 0.40), Vector3(sx4, sy4, 3.9), Color(0.24, 0.18, 0.12), false)
					for bi4 in range(3):
						var bx4: float = - 0.45 + 0.45 * float(bi4)
						_box(r, Vector3(0.34, 0.26, 0.30), Vector3(sx4 + bx4, sy4 + 0.16, 3.9), Color(0.38, 0.31, 0.20).lerp(Color(0.20, 0.27, 0.19), float(bi4) * 0.5), false)
			# light falls on the counter itself, not just the ceiling
			for lx4 in [-2.2, 0.0, 2.2]:
				var cl: = OmniLight3D.new()
				cl.position = Vector3(lx4, 2.45, -2.8)
				cl.light_color = Color(1.0, 0.94, 0.82)
				cl.light_energy = 1.5
				cl.omni_range = 4.2
				r.add_child(cl)
			_npc(r, id, "hassan", Vector3(0.0, 0.0, -3.9), Color(0.55, 0.28, 0.12), "prop_hassan")
			_build_gun_racks(r, o)
			for px3 in [-2.4, 2.4]:
				_pendant(r, Vector3(px3, ROOM_H - 0.75, -2.6), 2.2)
		"cafe":
			# counter with a panelled front and a metal top
			_tbox(r, Vector3(5.0, 0.95, 0.8), Vector3(3.0, 0.48, -4.2), "mg:WoodFloor", 0.7, Color(0.46, 0.30, 0.19))
			_box(r, Vector3(5.1, 0.07, 0.9), Vector3(3.0, 0.98, -4.2), Color(0.5, 0.42, 0.34))
			_box(r, Vector3(4.9, 0.06, 0.05), Vector3(3.0, 0.9, -3.78), Color(0.28, 0.24, 0.2), false)
			# espresso machine: body, group head, steam wand, cup rail
			_box(r, Vector3(0.85, 0.55, 0.5), Vector3(2.1, 1.29, -4.2), Color(0.55, 0.57, 0.6))
			_box(r, Vector3(0.85, 0.06, 0.5), Vector3(2.1, 1.58, -4.2), Color(0.35, 0.36, 0.38), false)
			_disc(r, 0.09, 0.14, Vector3(1.9, 1.0, -3.95), Color(0.3, 0.3, 0.32))
			_disc(r, 0.09, 0.14, Vector3(2.3, 1.0, -3.95), Color(0.3, 0.3, 0.32))
			_box(r, Vector3(0.04, 0.3, 0.04), Vector3(2.52, 1.15, -3.98), Color(0.7, 0.7, 0.72), false)
			for tz in range(4):
				_disc(r, 0.05, 0.08, Vector3(3.4 + float(tz) * 0.14, 1.05, -4.2), Color(0.95, 0.94, 0.9))
			_box(r, Vector3(0.90, 0.05, 0.55), Vector3(2.1, 1.02, -4.2), Color(0.30, 0.31, 0.33), false)
			_box(r, Vector3(0.20, 0.10, 0.20), Vector3(1.85, 1.06, -4.05), Color(0.86, 0.87, 0.89), false)
			_box(r, Vector3(0.20, 0.10, 0.20), Vector3(2.35, 1.06, -4.05), Color(0.86, 0.87, 0.89), false)
			_box(r, Vector3(0.84, 0.05, 0.05), Vector3(2.1, 1.32, -3.97), Color(0.74, 0.76, 0.80), false)
			# tables: top, column, base
			for tp in [Vector2(-3.5, -1.5), Vector2(-3.5, 1.0), Vector2(0.5, 1.0)]:
				_disc(r, 0.52, 0.06, Vector3(tp.x, 0.74, tp.y), Color(0.55, 0.38, 0.24))
				_disc(r, 0.07, 0.7, Vector3(tp.x, 0.36, tp.y), Color(0.3, 0.3, 0.32))
				_disc(r, 0.3, 0.05, Vector3(tp.x, 0.03, tp.y), Color(0.3, 0.3, 0.32))
				var sb: = StaticBody3D.new()
				var cs: = CollisionShape3D.new()
				var sh: = CylinderShape3D.new()
				sh.radius = 0.52
				sh.height = 0.8
				cs.shape = sh
				cs.position = Vector3(tp.x, 0.4, tp.y)
				sb.add_child(cs)
				r.add_child(sb)
			for tp2 in [Vector2(-3.5, -1.5), Vector2(-3.5, 1.0), Vector2(0.5, 1.0)]:
				for off in [Vector2(0.78, 0.0), Vector2(-0.78, 0.0), Vector2(0.0, 0.78), Vector2(0.0, -0.78)]:
					var cx2: float = tp2.x + off.x
					var cz2: float = tp2.y + off.y
					_box(r, Vector3(0.42, 0.06, 0.42), Vector3(cx2, 0.44, cz2), Color(0.45, 0.3, 0.2), false)
					for lgc in [Vector2(0.17, 0.17), Vector2(-0.17, 0.17), Vector2(0.17, -0.17), Vector2(-0.17, -0.17)]:
						_box(r, Vector3(0.05, 0.42, 0.05), Vector3(cx2 + lgc.x, 0.22, cz2 + lgc.y), Color(0.4, 0.27, 0.18), false)
					_box(r, Vector3(0.42, 0.5, 0.06), Vector3(cx2 + off.x * 0.46, 0.7, cz2 + off.y * 0.46), Color(0.45, 0.3, 0.2), false)
			# menu board with lines of text, a clock, a poster
			_board(r, Vector3(3.0, 2.35, -4.9), Vector3(2.2, 0.95, 0.06), "paint", 1.0, Color(0.16, 0.14, 0.13), 0.0, 4)
			var menu: = [["قهوة", "١٠"], ["شاي", "٥"], ["عصير", "١٥"], ["ساندوتش", "٢٥"]]
			for mi2 in range(menu.size()):
				var mrow: Array = menu[mi2]
				_text3d(r, String(mrow[0]), Vector3(2.42, 2.64 - float(mi2) * 0.20, -4.84), 0.0, 34, Color(0.96, 0.94, 0.86))
				_text3d(r, String(mrow[1]) + " ج", Vector3(3.52, 2.64 - float(mi2) * 0.20, -4.84), 0.0, 34, Color(0.96, 0.94, 0.86))
			_clock(r, Vector3(-1.4, 2.5, -4.9))
			_box(r, Vector3(1.10, 0.80, 0.05), Vector3(-3.6, 2.1, -4.92), Color(0.22, 0.17, 0.12), false)
			_tbox(r, Vector3(0.96, 0.66, 0.03), Vector3(-3.6, 2.1, -4.88), "mg:Ornaments", 1.2, Color(0.86, 0.66, 0.46), false)
			for pl in [Vector2(-5.3, -4.4), Vector2(-5.3, 4.2)]:
				_box(r, Vector3(0.42, 0.50, 0.42), Vector3(pl.x, 0.25, pl.y), Color(0.40, 0.26, 0.17), false)
				_box(r, Vector3(0.46, 0.06, 0.46), Vector3(pl.x, 0.52, pl.y), Color(0.34, 0.21, 0.13), false)
				for lf in range(4):
					var fa: float = TAU * 0.25 * float(lf)
					_box(r, Vector3(0.28, 0.32, 0.28), Vector3(pl.x + cos(fa) * 0.15, 0.72 + 0.09 * float(lf % 2), pl.y + sin(fa) * 0.15), Color(0.24, 0.44, 0.22).lightened(0.05 * float(lf % 3)), false)
				_box(r, Vector3(0.22, 0.26, 0.22), Vector3(pl.x, 1.00, pl.y), Color(0.30, 0.50, 0.26), false)
			for px4 in [1.4, 3.0, 4.6]:
				_pendant(r, Vector3(px4, ROOM_H - 0.7, -3.7), 2.3)
			_npc(r, id, "waiter", Vector3(3.0, 0.0, -3.4), Color(0.92, 0.92, 0.9), "prop_waiter")

		"marchetti":
			# a restaurant that is doing well: cloths on the tables, warm light,
			# the leader at the back, and an office behind a curtain
			# a boarded floor: the project's floor textures fall back to grey
			# tile in this render path, so the boards are laid as geometry
			var fw: = (ROOM_X - 0.06) / 9.0
			for bi in range(9):
				var bx: = - (ROOM_X - 0.06) * 0.5 + fw * (float(bi) + 0.5)
				var btx: = 0.255 + float(bi % 4) * 0.052 + float(bi % 3) * 0.022
				_box(r, Vector3(fw - 0.014, 0.06, ROOM_Z - 0.06), Vector3(bx, 0.04, 0), Color(btx, btx * 0.62, btx * 0.38), false)
				# the boards run the length of the room; the only cross joints are
				# short end joins, staggered so no two boards break on the same line
				for jj in range(2):
					var jz: = - (ROOM_Z - 0.06) * 0.5 + (ROOM_Z - 0.06) * (0.24 + 0.30 * float(jj) + 0.085 * float(bi % 4))
					_box(r, Vector3(fw - 0.024, 0.006, 0.024), Vector3(bx, 0.071, jz), Color(0.15, 0.095, 0.055), false)
			# a dark ceiling: the pendants shape this room, the slab does not
			_tbox(r, Vector3(ROOM_X - 0.1, 0.09, ROOM_Z - 0.1), Vector3(0, ROOM_H - 0.07, 0), "mg:Concrete", 0.2, Color(0.52, 0.46, 0.40))
			var cloth: = Color(0.9, 0.88, 0.82)
			var wood: = Color(0.4, 0.26, 0.15)
			var tps: = [Vector2(-2.6, 2.4), Vector2(1.9, 2.4), Vector2(-2.6, -0.4), Vector2(1.9, -0.4)]
			for tp in tps:
				# the cloth: a skirt that flares to the floor, a hem where it
				# breaks, and a top that sits down inside the overhanging edge
				_disc(r, 0.63, 0.70, Vector3(tp.x, 0.36, tp.y), cloth.darkened(0.16), 0.50)
				_disc(r, 0.66, 0.07, Vector3(tp.x, 0.045, tp.y), cloth.darkened(0.26))
				_disc(r, 0.83, 0.07, Vector3(tp.x, 0.735, tp.y), cloth.darkened(0.22))
				_disc(r, 0.79, 0.025, Vector3(tp.x, 0.777, tp.y), cloth.lightened(0.05))
				# laid: two plates and a folded napkin
				for pl2 in [Vector2(0.24, 0.05), Vector2(-0.22, -0.1)]:
					_disc(r, 0.135, 0.018, Vector3(tp.x + pl2.x, 0.80, tp.y + pl2.y), Color(0.94, 0.93, 0.89))
					_disc(r, 0.09, 0.01, Vector3(tp.x + pl2.x, 0.81, tp.y + pl2.y), Color(0.86, 0.84, 0.79))
				_box(r, Vector3(0.12, 0.02, 0.16), Vector3(tp.x + 0.06, 0.80, tp.y + 0.34), Color(0.88, 0.85, 0.78), false)
				# a bottle and two glasses, so the tables read as in use
				_disc(r, 0.05, 0.26, Vector3(tp.x + 0.1, 0.9, tp.y - 0.12), Color(0.16, 0.24, 0.16))
				for gp in [Vector2(0.26, 0.1), Vector2(-0.2, 0.22)]:
					_disc(r, 0.045, 0.13, Vector3(tp.x + gp.x, 0.83, tp.y + gp.y), Color(0.86, 0.86, 0.8))
				var sb: = StaticBody3D.new()
				var cs: = CollisionShape3D.new()
				var sh: = CylinderShape3D.new()
				sh.radius = 0.62
				sh.height = 0.8
				cs.shape = sh
				cs.position = Vector3(tp.x, 0.4, tp.y)
				sb.add_child(cs)
				r.add_child(sb)
				var ci: int = 0
				for off in [Vector2(0.86, 0.0), Vector2(-0.86, 0.0), Vector2(0.0, 0.86), Vector2(0.0, -0.86)]:
					# chairs are pushed in, one is pulled out, one is turned
					var cw: = Color(0.50, 0.33, 0.20)
					var pull: float = 0.0
					if ci == 1:
						pull = 0.24
					elif ci == 3:
						pull = -0.16
					var cx3: float = tp.x + off.x * (1.0 + pull)
					var cz3: float = tp.y + off.y * (1.0 + pull)
					_box(r, Vector3(0.46, 0.09, 0.46), Vector3(cx3, 0.46, cz3), cw, false)
					for lgc in [Vector2(0.18, 0.18), Vector2(-0.18, 0.18), Vector2(0.18, -0.18), Vector2(-0.18, -0.18)]:
						_box(r, Vector3(0.07, 0.45, 0.07), Vector3(cx3 + lgc.x, 0.22, cz3 + lgc.y), cw.darkened(0.24), false)
					var bk: = _box(r, Vector3(0.44, 0.52, 0.06), Vector3(cx3 + off.x * 0.48, 0.73, cz3 + off.y * 0.48), cw, false)
					if absf(off.x) > 0.1:
						bk.rotation.z = - signf(off.x) * 0.10
					else:
						bk.rotation.x = signf(off.y) * 0.10
					_box(r, Vector3(0.34, 0.05, 0.04), Vector3(cx3 + off.x * 0.48, 0.60, cz3 + off.y * 0.48), cw.darkened(0.3), false)
					ci += 1
			# the leader's table at the back, laid for four, with one man standing over it
			_box(r, Vector3(1.96, 0.07, 1.16), Vector3(3.6, 0.755, -3.3), cloth)
			_box(r, Vector3(1.86, 0.60, 1.06), Vector3(3.6, 0.45, -3.3), cloth.darkened(0.05))
			_box(r, Vector3(1.94, 0.14, 1.14), Vector3(3.6, 0.07, -3.3), cloth.darkened(0.24))
			_box(r, Vector3(1.90, 0.05, 1.10), Vector3(3.6, 0.10, -3.3), cloth.darkened(0.2))
			for pl3 in [Vector2(3.05, -3.05), Vector2(4.15, -3.05), Vector2(3.6, -3.62)]:
				_disc(r, 0.135, 0.018, Vector3(pl3.x, 0.80, pl3.y), Color(0.94, 0.93, 0.89))
			for lp in [Vector2(3.6, -2.55), Vector2(2.6, -3.3), Vector2(4.6, -3.3)]:
				_box(r, Vector3(0.44, 0.06, 0.44), Vector3(lp.x, 0.45, lp.y), wood, false)
				for lgc2 in [Vector2(0.18, 0.18), Vector2(-0.18, 0.18), Vector2(0.18, -0.18), Vector2(-0.18, -0.18)]:
					_box(r, Vector3(0.05, 0.45, 0.05), Vector3(lp.x + lgc2.x, 0.22, lp.y + lgc2.y), wood.darkened(0.15), false)
			_disc(r, 0.06, 0.3, Vector3(3.6, 0.95, -3.45), Color(0.14, 0.2, 0.14))
			for gp2 in [Vector2(3.2, -3.1), Vector2(4.0, -3.1), Vector2(3.6, -3.6)]:
				_disc(r, 0.045, 0.13, Vector3(gp2.x, 0.87, gp2.y), Color(0.86, 0.86, 0.8))
			_gang_member(r, Vector3(2.35, 0.0, -3.55), PI * 0.42, Color(0.13, 0.13, 0.15))
			# framed photographs down the long wall, gold frames, dark mats
			for fz2 in [3.5, 2.5, 1.5, 0.5]:
				_box(r, Vector3(0.04, 0.86, 1.08), Vector3( - hx + 0.05, 1.98, fz2), Color(0.52, 0.40, 0.15), false)
				_tbox(r, Vector3(0.05, 0.70, 0.92), Vector3( - hx + 0.08, 1.98, fz2), "paint", 1.1, Color(0.34, 0.29, 0.24), false)
			# the wine rack: three rails of bottle ends on the same wall
			for wr in range(3):
				_box(r, Vector3(0.12, 0.05, 2.5), Vector3( - hx + 0.16, 1.24 + float(wr) * 0.44, -1.3), Color(0.26, 0.18, 0.11), false)
				for wb in range(7):
					var bd: = _disc(r, 0.055, 0.34, Vector3( - hx + 0.26, 1.30 + float(wr) * 0.44, -2.4 + float(wb) * 0.36), Color(0.11, 0.19, 0.12))
					bd.rotation.z = PI * 0.5
			# a mirror on the other wall, and the specials on a chalkboard
			_box(r, Vector3(0.04, 1.36, 1.06), Vector3(hx - 0.05, 1.85, 2.4), Color(0.52, 0.40, 0.15), false)
			_box(r, Vector3(0.05, 1.18, 0.88), Vector3(hx - 0.08, 1.85, 2.4), Color(0.20, 0.24, 0.23), false)
			_box(r, Vector3(0.03, 1.18, 0.20), Vector3(hx - 0.10, 1.85, 2.16), Color(0.44, 0.50, 0.48), false)
			_box(r, Vector3(0.03, 0.16, 0.62), Vector3(hx - 0.10, 2.28, 2.52), Color(0.36, 0.41, 0.40), false)
			_board(r, Vector3(hx - 0.10, 1.75, -0.6), Vector3(1.5, 0.9, 0.06), "paint", 1.0, Color(0.13, 0.16, 0.13), 90.0, 4)
			# a frame around the specials board, so it reads as hung and not floating
			for fy2 in [1.75 + 0.48, 1.75 - 0.48]:
				_box(r, Vector3(0.05, 0.07, 1.64), Vector3(hx - 0.055, fy2, -0.6), Color(0.40, 0.27, 0.15), false)
			for fz2 in [-0.6 + 0.79, -0.6 - 0.79]:
				_box(r, Vector3(0.05, 1.03, 0.07), Vector3(hx - 0.055, 1.75, fz2), Color(0.40, 0.27, 0.15), false)
			# the long wall past the door: two framed photographs and a wall lamp
			for wz in [-1.5, 0.5]:
				_box(r, Vector3(0.76, 0.60, 0.05), Vector3(wz, 1.95, 4.945), Color(0.24, 0.17, 0.11), false)
				_box(r, Vector3(0.64, 0.48, 0.03), Vector3(wz, 1.95, 4.915), Color(0.60, 0.55, 0.44), false)
				_box(r, Vector3(0.44, 0.12, 0.02), Vector3(wz - 0.02, 1.85, 4.905), Color(0.34, 0.42, 0.30), false)
				_box(r, Vector3(0.30, 0.16, 0.02), Vector3(wz + 0.06, 2.06, 4.905), Color(0.50, 0.45, 0.36), false)
			_box(r, Vector3(0.10, 0.16, 0.10), Vector3(2.6, 2.20, 4.92), Color(0.26, 0.20, 0.13), false)
			_box(r, Vector3(0.34, 0.30, 0.34), Vector3(2.6, 2.02, 4.84), Color(0.62, 0.52, 0.36), false)
			_box(r, Vector3(0.26, 0.06, 0.26), Vector3(2.6, 1.90, 4.84), Color(0.92, 0.82, 0.58), false)
			_box(r, Vector3(0.18, 0.03, 0.18), Vector3(2.6, 1.865, 4.84), Color(1.0, 0.92, 0.70), false)
			# the office behind a curtain: big table, the neighbourhood on the wall, the safe
			for fx in [-5.6, -5.2, -3.6, -3.2]:
				_tbox(r, Vector3(0.36, 2.5, 0.1), Vector3(fx, 1.25, -2.1), "paint", 1.6, Color(0.36, 0.12, 0.14), false)
			for fx in [-5.75, -5.15, -3.65, -3.05]:
				_box(r, Vector3(0.10, 2.5, 0.13), Vector3(fx, 1.25, -2.1), Color(0.24, 0.08, 0.10), false)
			_box(r, Vector3(2.8, 0.08, 0.08), Vector3(-4.4, 2.55, -2.1), Color(0.3, 0.24, 0.14), false)
			_tbox(r, Vector3(2.4, 0.09, 1.2), Vector3(-4.4, 0.77, -4.0), "shopfront", 1.2, Color(0.52, 0.34, 0.18))
			# an apron under the edge and plank seams on top, so the biggest
			# object in the room has thickness and grain instead of reading flat
			_box(r, Vector3(2.28, 0.15, 1.08), Vector3(-4.4, 0.655, -4.0), Color(0.24, 0.15, 0.08), false)
			for gz in [-0.34, 0.0, 0.34]:
				_box(r, Vector3(2.36, 0.006, 0.022), Vector3(-4.4, 0.818, -4.0 + float(gz)), Color(0.34, 0.21, 0.11), false)
			for lx2 in [-5.4, -3.4]:
				_box(r, Vector3(0.08, 0.74, 0.08), Vector3(lx2, 0.38, -3.4), Color(0.26, 0.18, 0.11), false)
				_box(r, Vector3(0.08, 0.74, 0.08), Vector3(lx2, 0.38, -4.6), Color(0.26, 0.18, 0.11), false)
			# the neighbourhood on the wall: pale ground, dark streets, tan blocks,
			# the pin on the corner the family holds
			_tbox(r, Vector3(1.9, 1.25, 0.05), Vector3(-4.4, 1.95, -4.86), "paint", 0.8, Color(0.85, 0.82, 0.73), false)
			_box(r, Vector3(2.04, 1.39, 0.03), Vector3(-4.4, 1.95, -4.9), Color(0.18, 0.13, 0.09), false)
			for gy in [-0.36, -0.12, 0.12, 0.36]:
				_box(r, Vector3(1.66, 0.06, 0.02), Vector3(-4.4, 1.95 + float(gy), -4.826), Color(0.34, 0.32, 0.29), false)
			for gx in [-0.62, -0.2, 0.22, 0.62]:
				_box(r, Vector3(0.06, 1.12, 0.02), Vector3(-4.4 + float(gx), 1.95, -4.826), Color(0.34, 0.32, 0.29), false)
			for blk in [Vector2(-0.41, 0.24), Vector2(0.01, 0.24), Vector2(0.42, 0.24), Vector2(-0.41, -0.24), Vector2(0.01, -0.24), Vector2(0.42, -0.24)]:
				var bp: Vector2 = blk
				_box(r, Vector3(0.26, 0.26, 0.02), Vector3(-4.4 + bp.x, 1.95 + bp.y, -4.834), Color(0.46, 0.41, 0.33), false)
				_box(r, Vector3(0.22, 0.22, 0.02), Vector3(-4.4 + bp.x, 1.95 + bp.y, -4.824), Color(0.68, 0.62, 0.50), false)
			_box(r, Vector3(0.11, 0.11, 0.04), Vector3(-4.52, 2.09, -4.81), Color(0.84, 0.12, 0.09), false)
			_tbox(r, Vector3(0.66, 0.78, 0.6), Vector3(-5.5, 0.39, -4.5), "metal", 1.2, Color(0.4, 0.42, 0.45))
			_box(r, Vector3(0.56, 0.62, 0.03), Vector3(-5.5, 0.4, -4.19), Color(0.3, 0.3, 0.32), false)
			_disc(r, 0.11, 0.05, Vector3(-5.5, 0.52, -4.16), Color(0.72, 0.74, 0.78))
			_box(r, Vector3(0.05, 0.05, 0.34), Vector3(-5.36, 0.3, -4.18), Color(0.64, 0.66, 0.7), false)
			# the desk: a lamp, papers, an ashtray, two chairs pulled out
			_box(r, Vector3(0.24, 0.035, 0.24), Vector3(-5.25, 0.82, -4.25), Color(0.22, 0.19, 0.14), false)
			_box(r, Vector3(0.05, 0.44, 0.05), Vector3(-5.25, 1.02, -4.25), Color(0.3, 0.26, 0.18), false)
			var shade: = MeshInstance3D.new()
			var cm: = CylinderMesh.new()
			cm.top_radius = 0.07
			cm.bottom_radius = 0.18
			cm.height = 0.17
			cm.radial_segments = 12
			shade.mesh = cm
			var smat: = StandardMaterial3D.new()
			smat.albedo_color = Color(0.86, 0.74, 0.5)
			smat.emission_enabled = true
			smat.emission = Color(1.0, 0.82, 0.5)
			smat.emission_energy_multiplier = 0.7
			shade.material_override = smat
			shade.position = Vector3(-5.25, 1.28, -4.25)
			r.add_child(shade)
			for pp in [Vector2(-4.3, -4.3), Vector2(-4.16, -4.14)]:
				var pq: Vector2 = pp
				_box(r, Vector3(0.32, 0.012, 0.42), Vector3(pq.x, 0.822, pq.y), Color(0.86, 0.84, 0.78), false)
			_disc(r, 0.09, 0.03, Vector3(-3.7, 0.82, -3.7), Color(0.55, 0.55, 0.58))
			for cp in [Vector2(-5.0, -3.35), Vector2(-3.85, -4.62)]:
				var cq: Vector2 = cp
				_box(r, Vector3(0.42, 0.05, 0.42), Vector3(cq.x, 0.45, cq.y), Color(0.28, 0.19, 0.12), false)
				_box(r, Vector3(0.42, 0.5, 0.05), Vector3(cq.x, 0.7, cq.y - 0.19), Color(0.28, 0.19, 0.12), false)
			# a coat stand by the door and framed photographs along the wall
			_box(r, Vector3(0.08, 1.9, 0.08), Vector3(1.35, 0.95, 4.55), Color(0.24, 0.18, 0.12), false)
			for hy2 in [1.72, 1.55]:
				_box(r, Vector3(0.42, 0.05, 0.05), Vector3(1.35, hy2, 4.55), Color(0.3, 0.24, 0.16), false)
			for fr in [[Vector3(-1.2, 2.2, -4.86), Color(0.6, 0.54, 0.4)], [Vector3(0.4, 2.2, -4.86), Color(0.52, 0.46, 0.36)], [Vector3(-6 + 0.14, 2.2, -3.2), Color(0.58, 0.5, 0.38)]]:
				var fp: Vector3 = fr[0]
				if absf(fp.x) > 5.9:
					_box(r, Vector3(0.04, 0.62, 0.5), Vector3(-5.86, fp.y, fp.z), Color(0.2, 0.15, 0.1), false)
					_tbox(r, Vector3(0.03, 0.5, 0.4), Vector3(-5.835, fp.y, fp.z), "paint", 1.4, fr[1], false)
					_box(r, Vector3(0.02, 0.2, 0.32), Vector3(-5.828, fp.y + 0.1, fp.z), Color(0.45, 0.56, 0.64), false)
					_box(r, Vector3(0.02, 0.14, 0.32), Vector3(-5.828, fp.y - 0.11, fp.z), Color(0.3, 0.38, 0.22), false)
				else:
					_box(r, Vector3(0.62, 0.5, 0.04), Vector3(fp.x, fp.y, -4.88), Color(0.2, 0.15, 0.1), false)
					_tbox(r, Vector3(0.5, 0.4, 0.03), Vector3(fp.x, fp.y, -4.855), "paint", 1.4, fr[1], false)
					_box(r, Vector3(0.34, 0.13, 0.02), Vector3(fp.x - 0.02, fp.y - 0.07, -4.848), Color(0.34, 0.40, 0.30), false)
					_box(r, Vector3(0.22, 0.12, 0.02), Vector3(fp.x + 0.03, fp.y + 0.08, -4.848), Color(0.52, 0.47, 0.38), false)
			# skirting so the wall meets the floor on a line instead of a flat band
			_box(r, Vector3(3.0, 0.15, 0.05), Vector3(-4.4, 0.075, -4.845), Color(0.22, 0.15, 0.10), false)
			_box(r, Vector3(0.05, 0.15, 2.8), Vector3(-5.845, 0.075, -3.45), Color(0.22, 0.15, 0.10), false)
			for px5 in [-2.6, 1.9]:
				_pendant(r, Vector3(px5, ROOM_H - 0.7, 1.0), 2.4)
			_pendant(r, Vector3(3.6, ROOM_H - 0.7, -3.3), 2.2)
			_pendant(r, Vector3(-4.4, ROOM_H - 0.7, -4.0), 1.6)
	if String(id) == "hounds":
		_dress_hounds_room(r)

## The Hounds' front of house: the café that watches the garage. It is the same
## room as the workshop for now (there is no upper floor), so the counter, the
## chairs, the television and the jukebox stand at the door end of the room and
## the lift and the shelves keep the back.
func _dress_hounds_room(r: Node3D) -> void :
	var red: = Color(0.52, 0.10, 0.11)
	var cream: = Color(0.90, 0.88, 0.82)
	var dark: = Color(0.09, 0.09, 0.10)
	var wood: = Color(0.20, 0.14, 0.11)
	# the counter along the right wall, its working side behind it, and the
	# cupboard behind that with a red band across the top
	_tbox(r, Vector3(0.60, 0.94, 3.10), Vector3(3.30, 0.47, 2.10), "shopfront", 0.6, wood)
	_box(r, Vector3(0.66, 0.07, 3.16), Vector3(3.30, 0.98, 2.10), Color(0.36, 0.37, 0.39), false)
	_box(r, Vector3(0.10, 0.10, 3.00), Vector3(3.02, 0.78, 2.10), red, false)
	for cz3 in [1.10, 2.10, 3.10]:
		_box(r, Vector3(0.05, 0.60, 0.62), Vector3(3.60, 0.48, cz3), wood.darkened(0.25), false)
	_box(r, Vector3(0.52, 1.90, 2.60), Vector3(4.62, 0.95, 2.10), Color(0.16, 0.12, 0.10), true)
	_box(r, Vector3(0.56, 0.14, 2.66), Vector3(4.60, 1.92, 2.10), red, false)
	for dz2 in [1.44, 2.76]:
		_box(r, Vector3(0.05, 1.60, 1.16), Vector3(4.34, 0.95, dz2), Color(0.22, 0.16, 0.13), false)
		_box(r, Vector3(0.06, 0.06, 0.16), Vector3(4.30, 0.95, dz2 + 0.44), Color(0.72, 0.62, 0.30), false)
	# the television on the right wall, on and showing a race, with a shelf under
	_box(r, Vector3(0.10, 0.80, 1.34), Vector3(5.80, 2.24, 0.10), dark, false)
	_box(r, Vector3(0.05, 0.66, 1.18), Vector3(5.74, 2.24, 0.10), Color(0.55, 0.72, 0.82), false, 0.55)
	_box(r, Vector3(0.05, 0.10, 1.18), Vector3(5.72, 2.44, 0.10), Color(0.30, 0.44, 0.52), false, 0.4)
	_box(r, Vector3(0.30, 0.06, 1.60), Vector3(5.70, 1.76, 0.10), Color(0.30, 0.30, 0.32), false)
	for bx2 in [-0.45, 0.10, 0.62]:
		_box(r, Vector3(0.22, 0.26, 0.18), Vector3(5.70, 1.92, 0.10 + bx2), Color(0.42, 0.36, 0.28), false)
	# the jukebox: red body, a lit arch, a speaker grille, and it is the only thing
	# in the room that glows other than the television
	_box(r, Vector3(0.72, 1.26, 0.58), Vector3(4.75, 0.63, -1.55), red, true)
	_box(r, Vector3(0.62, 0.34, 0.50), Vector3(4.72, 1.06, -1.55), Color(1.0, 0.78, 0.40), false, 0.7)
	_box(r, Vector3(0.60, 0.44, 0.46), Vector3(4.72, 0.56, -1.55), Color(0.12, 0.11, 0.12), false)
	for gy in range(4):
		_box(r, Vector3(0.04, 0.05, 0.42), Vector3(4.44, 0.36 + 0.10 * float(gy), -1.55), Color(0.44, 0.42, 0.40), false)
	_box(r, Vector3(0.66, 0.08, 0.54), Vector3(4.75, 1.30, -1.55), dark, false)
	# a table and three chairs, low, mismatched, close to the counter
	_box(r, Vector3(0.94, 0.06, 0.94), Vector3(1.85, 0.74, 3.30), Color(0.28, 0.22, 0.17), false)
	_box(r, Vector3(0.10, 0.72, 0.10), Vector3(1.85, 0.36, 3.30), dark, false)
	_box(r, Vector3(0.60, 0.04, 0.60), Vector3(1.85, 0.05, 3.30), dark, false)
	for ch in [[Vector3(1.35, 0.0, 2.62), 0.0], [Vector3(2.45, 0.0, 2.62), 0.0], [Vector3(1.85, 0.0, 3.98), 0.0]]:
		var cp3: Vector3 = ch[0]
		_box(r, Vector3(0.46, 0.06, 0.46), Vector3(cp3.x, 0.44, cp3.z), Color(0.26, 0.20, 0.16), false)
		_box(r, Vector3(0.46, 0.52, 0.06), Vector3(cp3.x, 0.70, cp3.z - 0.20), Color(0.26, 0.20, 0.16), false)
		for lx3 in [-0.18, 0.18]:
			_box(r, Vector3(0.05, 0.44, 0.05), Vector3(cp3.x + lx3, 0.22, cp3.z - 0.18), dark, false)
			_box(r, Vector3(0.05, 0.44, 0.05), Vector3(cp3.x + lx3, 0.22, cp3.z + 0.18), dark, false)
	# the wall of names again, inside, in the same red and cream
	_box(r, Vector3(0.05, 1.10, 1.70), Vector3(5.84, 2.10, -3.10), dark, false)
	for i in range(5):
		_box(r, Vector3(0.04, 0.05, 1.10 - 0.12 * float(i % 3)), Vector3(5.80, 2.44 - 0.18 * float(i), -3.20), cream, false)
		_box(r, Vector3(0.04, 0.05, 0.16), Vector3(5.80, 2.44 - 0.18 * float(i), -2.44), red, false)
	_pendant(r, Vector3(3.10, ROOM_H - 0.75, 2.10), 2.2)
	_pendant(r, Vector3(1.85, ROOM_H - 0.85, 3.30), 1.8)
	var cl: = OmniLight3D.new()
	cl.position = Vector3(4.70, 1.35, -1.55)
	cl.omni_range = 4.0
	cl.light_energy = 0.8
	cl.light_color = Color(1.0, 0.72, 0.36)
	r.add_child(cl)

func _build_yard(c: Vector3, col: Color, key: String, id: String) -> void :
	# everything the yard builds hangs off one node, so the counting room can put
	# the yard away while he is inside it, the same way a room puts the city away
	var yr: = Node3D.new()
	yr.name = "yard_root"
	add_child(yr)
	yard_roots[id] = yr
	# Scrap Kings: a yard in the industrial belt, not a room with a sign on it.
	# Sand underfoot, a high fence, crushed bodies in a pile, a crane that never
	# stops, and the office counting in the corner. Yellow and orange.
	var sand: = Color(0.58, 0.51, 0.38)
	var rust: = Color(0.52, 0.30, 0.17)
	var steel: = Color(0.40, 0.42, 0.44)
	var dark: = Color(0.15, 0.15, 0.16)
	var yellow: = Color(0.82, 0.58, 0.12)
	var orange: = Color(0.76, 0.38, 0.10)
	var H: = 34.0
	var body_cols: = [Color(0.52, 0.30, 0.17), Color(0.24, 0.26, 0.30), Color(0.46, 0.44, 0.40), Color(0.40, 0.22, 0.14), Color(0.30, 0.34, 0.36), Color(0.58, 0.46, 0.26)]
	print("YARD at=", c, " id=", id)
	# the ground: sand, not asphalt. This is what the yard shows from a distance
	_box(yr, Vector3(H * 2.0 + 2.0, 0.34, H * 2.0 + 2.0), Vector3(c.x, 0.06, c.z), sand, false)
	# a chain-link fence: posts, two rails, and bars on the side the street sees
	var bars: = true
	for side in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var along: Vector3 = Vector3(side.z, 0.0, side.x)
		for t in range(0, 21):
			var p: Vector3 = c + side * H + along * ( - H + float(t) * (H * 0.1))
			_box(yr, Vector3(0.14, 3.1, 0.14), Vector3(p.x, 1.55, p.z), steel, true)
		_box(yr, Vector3(0.07, 0.07, H * 2.0), Vector3(c.x + side.x * H, 2.95, c.z + side.z * H), steel, false).rotation.y = 0.0 if side.x != 0.0 else PI * 0.5
		_box(yr, Vector3(0.07, 0.07, H * 2.0), Vector3(c.x + side.x * H, 1.45, c.z + side.z * H), steel, false).rotation.y = 0.0 if side.x != 0.0 else PI * 0.5
		if bars:
			var n: = 80
			for t in range(n):
				var p2: Vector3 = c + side * H + along * ( - H + float(t) * (H * 2.0 / float(n)))
				_box(yr, Vector3(0.035, 2.9, 0.035), Vector3(p2.x, 1.5, p2.z), steel, false)
	# the back wall is corrugated steel, so the yard has a dark end to it
	_box(yr, Vector3(0.5, 4.2, H * 2.0), Vector3(c.x + H, 2.1, c.z), Color(0.33, 0.30, 0.26), true)
	for rb in range(26):
		_box(yr, Vector3(0.16, 4.1, 0.34), Vector3(c.x + H - 0.28, 2.1, c.z - H + 1.4 + float(rb) * (H * 2.0 - 2.8) / 25.0), Color(0.40, 0.36, 0.31), false)
	_box(yr, Vector3(0.7, 0.3, H * 2.0), Vector3(c.x + H - 0.2, 4.35, c.z), Color(0.24, 0.22, 0.20), true)
	# the gate: two leaves swung open, and a rusty plate over them
	for side in [-1.0, 1.0]:
		var gl: = Node3D.new()
		gl.position = Vector3(c.x - H + 0.2, 0.0, c.z + side * 6.0)
		add_child(gl)
		gl.rotation.y = side * deg_to_rad(96.0)
		for gy in [0.35, 1.6, 2.95]:
			_box(gl, Vector3(0.09, 0.09, 6.0), Vector3(0.0, gy, 3.0), steel, false)
		for gz in [0.1, 3.0, 5.9]:
			_box(gl, Vector3(0.09, 3.0, 0.09), Vector3(0.0, 1.55, gz), steel, false)
		for gb in range(14):
			_box(gl, Vector3(0.035, 2.85, 0.035), Vector3(0.0, 1.55, 0.2 + float(gb) * 0.42), steel, false)
		for gh in range(7):
			_box(gl, Vector3(0.035, 0.035, 5.8), Vector3(0.0, 0.45 + float(gh) * 0.42, 3.0), steel, false)
		var br: = _box(gl, Vector3(0.05, 0.05, 7.1), Vector3(0.0, 1.6, 3.0), steel, false)
		br.rotation.x = 0.38
	# the sign is carried on two posts, so it does not float over the gate
	for sp in [-6.9, 6.9]:
		_box(yr, Vector3(0.26, 4.3, 0.26), Vector3(c.x - H + 0.1, 2.15, c.z + sp), steel, true)
		_box(yr, Vector3(0.7, 0.18, 0.7), Vector3(c.x - H + 0.1, 0.12, c.z + sp), dark, false)
	_box(yr, Vector3(0.34, 0.2, 14.4), Vector3(c.x - H + 0.1, 5.28, c.z), steel, false)
	_box(yr, Vector3(0.20, 1.9, 14.0), Vector3(c.x - H + 0.1, 4.25, c.z), rust, true)
	_text3d(yr, "SCRAP KINGS", Vector3(c.x - H - 0.06, 4.25, c.z), -90.0, 220, yellow)
	# the pile: crushed bodies stacked, three under two
	var pile: = [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1], [0, 2], [1, 2]]
	for bi in range(pile.size()):
		var pc: Array = pile[bi]
		var row: int = int(pc[1])
		var bx: float = c.x + 7.0 + float(int(pc[0])) * 5.0 - float(row) * 2.5
		var bz: float = c.z + 11.0 + float(bi % 2) * 1.5
		var by: float = 0.55 + float(row) * 0.86
		_crushed_body(yr, Vector3(bx, by, bz), 0.13 * float(bi % 5) - 0.26, body_cols[bi % body_cols.size()], 4.4 + 0.25 * float(bi % 3), dark, rust)
	# loose bodies tipped against the back wall
	for hi in range(4):
		var hx: float = c.x + 17.0 + float(hi % 2) * 3.4
		var hz: float = c.z + 23.0 + float(int(hi / 2)) * 2.8
		_crushed_body(yr, Vector3(hx, 0.35 + float(int(hi / 2)) * 0.86, hz), 0.3 * float(hi - 1), rust.darkened(0.14), 4.4, dark, rust)
	# the crane: a mast, a jib over the pile, and a car hanging off it
	var mx: = c.x + 22.0
	var mz: = c.z + 15.0
	_box(yr, Vector3(1.0, 15.0, 1.0), Vector3(mx, 7.5, mz), yellow, true)
	_box(yr, Vector3(2.4, 0.8, 2.4), Vector3(mx, 0.4, mz), dark, true)
	_box(yr, Vector3(1.2, 0.9, 12.0), Vector3(mx, 14.6, mz - 6.0), yellow, true)
	_box(yr, Vector3(1.6, 1.4, 2.2), Vector3(mx, 14.4, mz + 2.6), dark, true)
	for cab in [-0.25, 0.25]:
		_box(yr, Vector3(0.05, 6.4, 0.05), Vector3(mx + cab, 11.2, mz - 11.4), dark, false)
	_box(yr, Vector3(0.9, 0.7, 0.9), Vector3(mx, 7.6, mz - 11.4), orange, false)
	var hung: = _box(yr, Vector3(3.6, 0.8, 1.6), Vector3(mx, 6.7, mz - 11.4), rust, false)
	hung.rotation.z = 0.12
	# the press: a body with a hopper, a ram, and a conveyor feeding it
	_box(yr, Vector3(7.0, 4.6, 6.0), Vector3(c.x + 16.0, 2.3, c.z - 14.0), steel.darkened(0.25), true)
	for lx in [-3.0, 3.0]:
		for lz in [-2.5, 2.5]:
			_box(yr, Vector3(0.5, 8.4, 0.5), Vector3(c.x + 16.0 + lx, 4.2, c.z - 14.0 + lz), steel, true)
	_box(yr, Vector3(7.2, 0.7, 6.2), Vector3(c.x + 16.0, 8.5, c.z - 14.0), steel.darkened(0.2), true)
	_box(yr, Vector3(6.4, 2.6, 5.4), Vector3(c.x + 16.0, 10.1, c.z - 14.0), steel.darkened(0.38), true)
	_box(yr, Vector3(4.8, 0.6, 3.8), Vector3(c.x + 16.0, 11.7, c.z - 14.0), yellow.darkened(0.15), true)
	_box(yr, Vector3(1.8, 3.6, 1.3), Vector3(c.x + 16.0, 6.6, c.z - 14.0), steel.darkened(0.1), true)
	_box(yr, Vector3(4.4, 1.2, 4.0), Vector3(c.x + 16.0, 5.0, c.z - 14.0), dark, false)
	_box(yr, Vector3(1.4, 2.6, 1.4), Vector3(c.x + 16.0, 2.6, c.z - 17.4), orange, true)
	_box(yr, Vector3(3.0, 0.5, 9.0), Vector3(c.x + 11.5, 1.6, c.z - 14.0), dark, false).rotation.z = 0.22
	# the weighbridge: a plate in the sand with a kiosk beside it
	_box(yr, Vector3(12.0, 0.22, 3.6), Vector3(c.x - 13.0, 0.18, c.z - 9.0), steel, true)
	for wz in [-2.0, 2.0]:
		_box(yr, Vector3(12.4, 0.16, 0.22), Vector3(c.x - 13.0, 0.30, c.z - 9.0 + wz), yellow, false)
	_box(yr, Vector3(2.4, 2.6, 2.2), Vector3(c.x - 13.0, 1.3, c.z - 13.2), Color(0.55, 0.52, 0.46), true)
	_box(yr, Vector3(1.4, 0.9, 0.08), Vector3(c.x - 13.0, 1.9, c.z - 12.1), dark, false)
	_box(yr, Vector3(0.5, 0.4, 0.06), Vector3(c.x - 13.0, 1.2, c.z - 12.1), orange, false, 0.5)
	# oil drums, a few tipped over
	for dp in [Vector2(10.6, -19.4), Vector2(11.6, -20.8), Vector2(13.0, -19.0), Vector2(11.2, -22.0), Vector2(14.2, -20.6)]:
		var dq: Vector2 = dp
		var dpos: = Vector3(c.x + dq.x, 0.46, c.z + dq.y)
		_disc(yr, 0.32, 0.92, dpos, rust.darkened(0.05))
		for hy in [-0.26, 0.26]:
			_disc(yr, 0.345, 0.07, dpos + Vector3(0.0, hy, 0.0), rust.darkened(0.28))
		_disc(yr, 0.34, 0.05, dpos + Vector3(0.0, 0.46, 0.0), rust.darkened(0.2))
	for dp2 in [Vector2(12.0, -23.2), Vector2(13.2, -24.4)]:
		var dq2: Vector2 = dp2
		var td: = _disc(yr, 0.32, 0.92, Vector3(c.x + dq2.x, 0.32, c.z + dq2.y), rust.darkened(0.12))
		td.rotation.z = PI * 0.5
	# tyre towers
	for tp in [Vector2(14.0, 26.0), Vector2(16.4, 27.2), Vector2(12.4, 28.4)]:
		var tq: Vector2 = tp
		for ti in range(7):
			var ty: = _disc(yr, 0.36, 0.24, Vector3(c.x + tq.x + 0.03 * float(ti % 3), 0.14 + float(ti) * 0.25, c.z + tq.y), dark)
			ty.rotation.y = 0.3 * float(ti)
	# the edges are where a yard reads from the street: bodies stacked along the
	# fence so their rooflines break above it, drums three high against the mesh,
	# sheet steel leaning in bundles, tyres just inside the gate.
	var edge_spots: = [Vector2( - H + 5.0, - 14.0), Vector2( - H + 5.0, 14.0), Vector2( - H + 5.0, - 23.0), Vector2( - H + 5.0, 23.0)]
	for ei in range(edge_spots.size()):
		var ep: Vector2 = edge_spots[ei]
		for er in range(3):
			for ec in range(2):
				var ex: float = c.x + ep.x + float(ec) * 4.7 + 0.4 * float((er + ei) % 3) - 0.4
				var ez: float = c.z + ep.y + float(ec) * 0.5 + 0.35 * float((er + ec + ei) % 3) - 0.35
				var ey: float = 0.75 + float(er) * 1.42
				var bcol: Color = body_cols[(er * 2 + ec + ei) % body_cols.size()]
				var eb: = _box(yr, Vector3(4.1 + 0.5 * float((er + ei) % 3), 0.95 + 0.15 * float((er + ec) % 3), 1.85 + 0.25 * float(ec)), Vector3(ex, ey, ez), bcol, true)
				eb.rotation = Vector3(0.0, 0.17 * float(((er + ec + ei) % 4) - 1.5), 0.07 * float((er + ec) % 3) - 0.07)
				if (er + ec) % 2 == 0:
					var lid: = _box(yr, Vector3(1.5, 0.10, 1.78), Vector3(ex - 1.05, ey + 0.60, ez), rust.darkened(0.26), false)
					lid.rotation = Vector3(0.0, eb.rotation.y, 0.20)
					var lid2: = _box(yr, Vector3(1.6, 0.10, 1.74), Vector3(ex + 0.30, ey + 0.50, ez), rust.darkened(0.22), false)
					lid2.rotation = Vector3(0.0, eb.rotation.y, - 0.14)
				else:
					for wz2 in [-0.82, 0.82]:
						_box(yr, Vector3(1.1, 0.55, 0.3), Vector3(ex + 1.6, ey - 0.28, ez + wz2), dark, false)
	# drums stacked three high against the mesh
	for dcl in [Vector2( - H + 4.0, - 30.0), Vector2( - H + 4.0, 30.0), Vector2( - H + 7.0, - 31.5)]:
		var dq3: Vector2 = dcl
		for dr in range(3):
			var dp3: = Vector3(c.x + dq3.x, 0.46 + float(dr) * 0.92, c.z + dq3.y)
			_disc(yr, 0.32, 0.92, dp3, rust.darkened(0.06 * float(dr)))
			for hy2 in [-0.26, 0.26]:
				_disc(yr, 0.345, 0.07, dp3 + Vector3(0.0, hy2, 0.0), rust.darkened(0.3))
	# sheet steel leaning in bundles against the fence
	for lb in range(3):
		var lx2: float = c.x - H + 1.9
		var lz2: float = c.z - 27.0 + float(lb) * 4.6
		_box(yr, Vector3(2.10, 0.16, 2.00), Vector3(lx2, 0.30, lz2), Color(0.26, 0.22, 0.18), false)
		for pl in range(5):
			var sh3: = _box(yr, Vector3(0.05, 2.30, 1.72), Vector3(lx2 + 0.09 * float(pl), 1.40, lz2), steel.darkened(0.05 * float(pl)), true)
			sh3.rotation.z = 0.42
			sh3.rotation.y = 0.02 * float(pl) + 0.14 * float(lb) - 0.14
		# the sheet on the outside of the bundle is rusted, so the face of the
		# stack is not one flat panel of the same steel
		var sh4: = _box(yr, Vector3(0.05, 1.80, 1.16), Vector3(lx2 + 0.45, 1.34, lz2 - 0.10), rust.darkened(0.18), true)
		sh4.rotation.z = 0.42
		sh4.rotation.y = 0.03 * float(lb)
		# two straps round the bundle
		for sy in [0.55, 1.75]:
			var st: = _box(yr, Vector3(0.60, 0.07, 0.07), Vector3(lx2 + 0.22, sy, lz2 + 0.86), Color(0.18, 0.18, 0.19), false)
			st.rotation.z = 0.42
		_box(yr, Vector3(0.12, 0.10, 1.78), Vector3(lx2 - 0.16, 0.34, lz2), rust.darkened(0.3), false)
	# a tyre wall just inside the gate
	for tw in range(8):
		for th in range(2):
			_box(yr, Vector3(1.05, 0.42, 1.05), Vector3(c.x - H + 3.2 + float(th) * 1.0, 0.44 + float(th) * 0.44, c.z + 7.0 + float(tw) * 1.1), dark, false)
	# stacked sheet steel and panels, so the sand is not a bare field
	for si in range(3):
		var sx: float = c.x - 4.0 + float(si) * 1.3
		var sz: float = c.z - 1.0 + float(si) * 3.2
		_box(yr, Vector3(5.2, 0.24, 2.8), Vector3(sx, 0.30, sz), rust.darkened(0.35), false)
		for sh2 in range(4):
			var slab: = _box(yr, Vector3(5.0, 0.22, 2.6), Vector3(sx, 0.52 + float(sh2) * 0.24, sz), steel.darkened(0.07 * float(sh2)), true)
			slab.rotation.y = 0.06 * float(si)
	# a tyre wall along the side fence
	for ti in range(9):
		_box(yr, Vector3(1.05, 0.42, 1.05), Vector3(c.x - 7.0 + float(ti) * 1.15, 0.44, c.z + 26.0), dark, false)
		if ti % 2 == 0:
			_box(yr, Vector3(1.05, 0.42, 1.05), Vector3(c.x - 6.4 + float(ti) * 1.15, 0.86, c.z + 26.0), dark, false)
	# oil worked into the sand
	for oi in range(6):
		_box(yr, Vector3(3.4 + float(oi % 3), 0.03, 2.2 + float(oi % 2)), Vector3(c.x - 12.0 + float(oi) * 5.4, 0.245, c.z + 4.0 - float(oi % 3) * 7.0), sand.darkened(0.45), false)
	# a skip of loose iron by the gate, ribbed so it does not read as a plain box
	_box(yr, Vector3(3.2, 1.3, 2.0), Vector3(c.x - 16.0, 0.9, c.z + 13.0), rust.darkened(0.3), true)
	for kr in range(4):
		_box(yr, Vector3(0.16, 1.3, 2.06), Vector3(c.x - 17.2 + float(kr) * 0.8, 0.9, c.z + 13.0), rust.darkened(0.05), false)
	for ki in range(4):
		var kb: = _box(yr, Vector3(1.2, 0.28, 0.45), Vector3(c.x - 16.8 + float(ki) * 0.6, 1.62 + float(ki % 2) * 0.26, c.z + 13.0), steel, false)
		kb.rotation.y = 0.6 * float(ki)
	# a fire in a drum, the one warm thing in the yard
	_disc(yr, 0.34, 0.95, Vector3(c.x - 8.0, 0.47, c.z + 14.0), rust.darkened(0.2))
	_disc(yr, 0.30, 0.06, Vector3(c.x - 8.0, 0.92, c.z + 14.0), Color(1.0, 0.55, 0.15), -1.0).set_meta("ember", true)
	_box(yr, Vector3(0.5, 0.35, 0.5), Vector3(c.x - 8.0, 1.05, c.z + 14.0), Color(1.0, 0.62, 0.22), false, 1.6)
	# the office: a portacabin with a window, warm inside, a man counting
	var ox: = c.x + 19.0
	var oz: = c.z - 24.0
	_box(yr, Vector3(9.0, 0.5, 3.6), Vector3(ox, 0.25, oz), dark, true)
	_box(yr, Vector3(9.0, 2.9, 3.4), Vector3(ox, 1.95, oz), Color(0.45, 0.42, 0.36), true)
	_box(yr, Vector3(9.1, 0.55, 3.45), Vector3(ox, 0.66, oz), Color(0.30, 0.28, 0.25), true)
	_box(yr, Vector3(9.4, 0.22, 3.8), Vector3(ox, 3.45, oz), Color(0.26, 0.25, 0.23), true)
	for wx in [-2.6, 0.2]:
		_box(yr, Vector3(2.4, 1.2, 0.10), Vector3(ox + wx, 2.30, oz - 1.68), Color(1.0, 0.80, 0.46), false)
		_box(yr, Vector3(2.6, 0.14, 0.16), Vector3(ox + wx, 1.62, oz - 1.70), Color(0.30, 0.28, 0.25), false)
		_box(yr, Vector3(0.12, 1.2, 0.16), Vector3(ox + wx, 2.30, oz - 1.70), Color(0.30, 0.28, 0.25), false)
	# the end of the office that faces the street reads as a plain slab from a
	# distance, so it gets its own treatment: a steel side door, vents, a sign, a
	# downpipe and a roof edge band
	var owx: float = ox - 4.62
	# a door, not a cabinet: frame and jambs round the leaf, a threshold and a step
	# at the base, hinges on one side, a lever bar at hand height, a kick plate
	_box(yr, Vector3(0.14, 2.22, 0.10), Vector3(owx, 1.11, oz - 0.97), Color(0.24, 0.25, 0.26), false)
	_box(yr, Vector3(0.14, 2.22, 0.10), Vector3(owx, 1.11, oz - 0.03), Color(0.24, 0.25, 0.26), false)
	_box(yr, Vector3(0.14, 0.12, 1.04), Vector3(owx, 2.24, oz - 0.5), Color(0.24, 0.25, 0.26), false)
	_tbox(yr, Vector3(0.10, 2.05, 0.86), Vector3(owx + 0.01, 1.02, oz - 0.5), "metal", 1.1, Color(0.34, 0.36, 0.38), false)
	_box(yr, Vector3(0.16, 0.07, 1.00), Vector3(owx - 0.02, 0.03, oz - 0.5), Color(0.20, 0.20, 0.21), false)
	_box(yr, Vector3(0.34, 0.14, 1.10), Vector3(owx - 0.16, 0.07, oz - 0.5), Color(0.42, 0.41, 0.39), false)
	_box(yr, Vector3(0.12, 0.10, 0.28), Vector3(owx - 0.02, 0.30, oz - 0.5), Color(0.24, 0.25, 0.26), false)
	for hg in [0.45, 1.70]:
		_box(yr, Vector3(0.13, 0.16, 0.07), Vector3(owx - 0.01, hg, oz - 0.06), Color(0.52, 0.52, 0.50), false)
	_box(yr, Vector3(0.13, 0.34, 0.06), Vector3(owx - 0.03, 1.06, oz - 0.16), Color(0.66, 0.66, 0.62), false)
	_box(yr, Vector3(0.13, 0.06, 0.16), Vector3(owx - 0.03, 1.06, oz - 0.22), Color(0.66, 0.66, 0.62), false)
	# the right flank gets a pipe run and a service box so it is not a blank face
	_box(yr, Vector3(0.10, 2.90, 0.10), Vector3(ox + 4.30, 1.45, oz - 1.80), Color(0.32, 0.33, 0.32), false)
	_box(yr, Vector3(0.10, 0.10, 0.30), Vector3(ox + 4.30, 2.86, oz - 1.94), Color(0.32, 0.33, 0.32), false)
	_box(yr, Vector3(0.42, 0.52, 0.26), Vector3(ox + 3.55, 1.32, oz - 1.88), Color(0.46, 0.47, 0.45), false)
	_box(yr, Vector3(0.46, 0.05, 0.30), Vector3(ox + 3.55, 1.60, oz - 1.88), Color(0.28, 0.29, 0.28), false)
	_box(yr, Vector3(0.30, 0.06, 0.06), Vector3(ox + 3.55, 1.32, oz - 2.02), Color(0.62, 0.62, 0.58), false)
	for vv in [-1.05, 0.55]:
		_box(yr, Vector3(0.10, 0.38, 0.58), Vector3(owx, 2.55, oz + vv), Color(0.24, 0.25, 0.26), false)
		for vf2 in range(3):
			_box(yr, Vector3(0.13, 0.05, 0.60), Vector3(owx - 0.01, 2.40 + float(vf2) * 0.14, oz + vv), Color(0.44, 0.45, 0.47), false)
	_tbox(yr, Vector3(0.08, 0.55, 2.10), Vector3(owx, 2.92, oz - 0.4), "paint", 1.0, Color(0.86, 0.72, 0.20), false)
	_text3d(yr, "SCRAP KINGS", Vector3(owx - 0.06, 2.95, oz - 0.4), - 90.0, 44, Color(0.12, 0.10, 0.08))
	_box(yr, Vector3(0.10, 2.9, 0.10), Vector3(owx - 0.02, 1.45, oz + 1.62), Color(0.30, 0.30, 0.28), false)
	# the band of the street-facing end between the last vent and the corner
	# downpipe is the blank strip: give it depth, a meter cabinet with its conduit,
	# pallets leaning on the wall and tyres stacked on the ground
	var bz: float = oz + 1.02
	_box(yr, Vector3(0.22, 0.80, 0.56), Vector3(owx - 0.04, 1.77, bz + 0.18), Color(0.13, 0.13, 0.14), false)
	_box(yr, Vector3(0.20, 0.05, 0.50), Vector3(owx - 0.10, 1.36, bz + 0.18), Color(0.11, 0.11, 0.12), false)
	_box(yr, Vector3(0.18, 0.72, 0.46), Vector3(owx - 0.10, 1.78, bz + 0.18), Color(0.42, 0.43, 0.41), false)
	_box(yr, Vector3(0.05, 0.60, 0.36), Vector3(owx - 0.19, 1.78, bz + 0.18), Color(0.50, 0.51, 0.48), false)
	_box(yr, Vector3(0.06, 0.05, 0.10), Vector3(owx - 0.22, 1.62, bz + 0.30), Color(0.14, 0.14, 0.15), false)
	_box(yr, Vector3(0.07, 0.80, 0.07), Vector3(owx - 0.09, 2.52, bz + 0.18), Color(0.34, 0.35, 0.33), false)
	_box(yr, Vector3(0.07, 0.07, 0.22), Vector3(owx - 0.09, 2.90, bz + 0.10), Color(0.34, 0.35, 0.33), false)
	for ck in range(3):
		_box(yr, Vector3(0.09, 0.05, 0.12), Vector3(owx - 0.08, 2.28 + float(ck) * 0.30, bz + 0.18), Color(0.30, 0.31, 0.30), false)
	# pallets leaning on the wall, tall enough to clear the on-screen buttons, and
	# one spare tyre hung flat on the wall above them
	for pn2 in range(2):
		var px2: float = owx - 0.18 - float(pn2) * 0.12
		var pz2: float = bz - 0.60 + float(pn2) * 0.03
		for sb2 in range(5):
			_box(yr, Vector3(0.05, 1.40, 0.13), Vector3(px2, 0.70, pz2 - 0.28 + float(sb2) * 0.15), Color(0.48, 0.39, 0.26).darkened(0.05 * float(pn2)), false)
		for bt2 in range(3):
			_box(yr, Vector3(0.06, 0.10, 0.74), Vector3(px2 - 0.02, 0.30 + float(bt2) * 0.52, pz2 + 0.02), Color(0.40, 0.32, 0.21), false)
	var tyr: = _disc(yr, 0.30, 0.17, Vector3(owx - 0.14, 1.62, bz - 0.60), Color(0.15, 0.15, 0.16))
	tyr.rotation.z = PI * 0.5
	var tyh: = _disc(yr, 0.14, 0.18, Vector3(owx - 0.16, 1.62, bz - 0.60), Color(0.09, 0.09, 0.10))
	tyh.rotation.z = PI * 0.5
	# the door, with a lamp over it
	_box(yr, Vector3(1.1, 2.1, 0.10), Vector3(ox + 2.9, 1.60, oz - 1.68), Color(0.34, 0.31, 0.27), false)
	_box(yr, Vector3(0.8, 0.5, 0.06), Vector3(ox + 2.9, 2.05, oz - 1.74), Color(1.0, 0.78, 0.42), false)
	_box(yr, Vector3(0.5, 0.18, 0.3), Vector3(ox + 2.9, 3.05, oz - 1.86), Color(1.0, 0.86, 0.55), false)
	_box(yr, Vector3(1.4, 0.9, 0.08), Vector3(ox, 2.30, oz + 1.72), Color(1.0, 0.80, 0.46), false)
	_box(yr, Vector3(1.0, 2.2, 0.12), Vector3(ox + 3.9, 1.55, oz - 1.68), Color(0.28, 0.26, 0.24), false)
	_box(yr, Vector3(1.1, 0.12, 0.6), Vector3(ox + 3.9, 0.36, oz - 1.9), steel, false)
	_box(yr, Vector3(1.2, 0.9, 0.8), Vector3(ox - 3.6, 3.9, oz + 0.6), steel, false)
	_text3d(yr, "OFFICE", Vector3(ox - 1.0, 3.05, oz - 1.72), 0.0, 90, yellow)
	_box(yr, Vector3(0.10, 1.0, 1.9), Vector3(ox - 4.52, 2.35, oz + 0.2), Color(0.86, 0.78, 0.60), false, 0.55)
	_box(yr, Vector3(0.14, 1.2, 2.1), Vector3(ox - 4.56, 2.35, oz + 0.2), Color(0.35, 0.32, 0.28), false)
	_box(yr, Vector3(0.12, 1.0, 0.12), Vector3(ox - 4.50, 2.35, oz + 0.2), Color(0.35, 0.32, 0.28), false)
	# spray-painted prices on the inside of the fence, by the gate
	for pr in [["CAR", "4000"], ["TRUCK", "9000"], ["VAN", "5500"]]:
		var pn: Array = pr
		_text3d(yr, String(pn[0]) + "  " + String(pn[1]), Vector3(c.x - H + 0.3, 2.3 - 0.0, c.z - 14.0 - 3.2 * float(pr.find(pn))), 90.0, 110, Color(0.95, 0.88, 0.72))
	# two cars in the yard with parts out of them
	for cp in [Vector2(-6.0, -20.0), Vector2(-1.0, -22.0)]:
		var cq: Vector2 = cp
		var cb: = _box(yr, Vector3(4.2, 0.8, 1.8), Vector3(c.x + cq.x, 0.62, c.z + cq.y), Color(0.30, 0.36, 0.40), true)
		cb.rotation.y = 0.2
		_box(yr, Vector3(2.0, 0.6, 1.6), Vector3(c.x + cq.x - 0.2, 1.25, c.z + cq.y), Color(0.34, 0.40, 0.44), false)
		for wz in [-0.7, 0.7]:
			for wx in [-1.3, 1.3]:
				_box(yr, Vector3(0.7, 0.55, 0.2), Vector3(c.x + cq.x + wx, 0.3, c.z + cq.y + wz), dark, false)
	_box(yr, Vector3(1.2, 0.6, 1.0), Vector3(c.x - 3.6, 0.35, c.z - 21.0), steel, false)
	# --- the working part of the yard. Everything above lines the fence; the middle
	# of the sand was empty, and a yard with nothing being worked on is a car park.
	# Placed against the camera's own projection: the street camera looks along +z
	# from the gate, and only x 9..33, z -393..-370 is inside the frame.
	var gnd: float = 0.23
	var body_col: = Color(0.44, 0.23, 0.14)
	var roof_col: = Color(0.50, 0.28, 0.18)
	var inside_col: = Color(0.09, 0.09, 0.10)
	var well_col: = Color(0.05, 0.05, 0.06)
	var tarp: = Color(0.32, 0.36, 0.44)
	# a car stripped and up on axle stands. The silhouette has to say car from the
	# street: a sloping bonnet, a cabin narrower than the body, a roof on its own
	# tone, four empty wheel wells you can see into, and no glass in the frames.
	var bc: = Node3D.new()
	bc.position = Vector3(c.x + 26.5, 0.0, c.z - 32.0)
	bc.rotation.y = 0.06
	yr.add_child(bc)
	for wx in [-1.32, 1.32]:
		for wz in [-0.74, 0.74]:
			_box(bc, Vector3(0.48, 0.08, 0.46), Vector3(float(wx), gnd + 0.04, float(wz)), Color(0.24, 0.21, 0.18), true)
			_box(bc, Vector3(0.18, 0.32, 0.18), Vector3(float(wx), gnd + 0.22, float(wz)), Color(0.30, 0.27, 0.22), true)
			_box(bc, Vector3(0.36, 0.08, 0.28), Vector3(float(wx), gnd + 0.40, float(wz)), Color(0.20, 0.18, 0.16), true)
	# floor pan, then the wheel wells cut in as dark recesses at each corner
	_box(bc, Vector3(3.90, 0.26, 1.76), Vector3(0, gnd + 0.53, 0), body_col.darkened(0.22), true)
	for wx in [-1.28, 1.28]:
		for wz in [-0.70, 0.70]:
			_box(bc, Vector3(0.94, 0.46, 0.34), Vector3(float(wx), gnd + 0.46, float(wz)), well_col, false)
	# the body sides, with the door apertures open so it reads as stripped
	_box(bc, Vector3(1.10, 0.34, 1.86), Vector3(1.55, gnd + 0.72, 0), body_col, true)
	_box(bc, Vector3(0.90, 0.34, 1.86), Vector3(-1.45, gnd + 0.72, 0), body_col, true)
	_box(bc, Vector3(0.30, 0.34, 1.86), Vector3(0.05, gnd + 0.72, 0), body_col.darkened(0.12), true)
	# the sloping bonnet: a panel tipped down at the front, a shade lighter
	var bon: = _box(bc, Vector3(1.36, 0.10, 1.80), Vector3(-1.62, gnd + 1.00, 0), body_col.lightened(0.10), true)
	bon.rotation.z = - 0.17
	_box(bc, Vector3(0.92, 0.22, 1.74), Vector3(1.40, gnd + 0.96, 0), body_col.darkened(0.06), true)
	# the cabin: four pillars and a roof, so you see the dark inside, not a box
	_box(bc, Vector3(1.46, 0.50, 1.50), Vector3(0, gnd + 1.30, 0), inside_col, false)
	for px in [-0.76, 0.76]:
		for pz in [-0.78, 0.78]:
			_box(bc, Vector3(0.12, 0.56, 0.12), Vector3(float(px), gnd + 1.30, float(pz)), body_col.darkened(0.10), false)
	_box(bc, Vector3(1.62, 0.10, 1.64), Vector3(0, gnd + 1.58, 0), roof_col, true)
	_box(bc, Vector3(1.50, 0.05, 1.52), Vector3(0, gnd + 1.63, 0), roof_col.lightened(0.12), false)
	# a seat frame and a wheel on the floor beside it
	_box(bc, Vector3(0.46, 0.40, 0.46), Vector3(-0.30, gnd + 1.02, 0), Color(0.16, 0.14, 0.13), false)
	_box(bc, Vector3(0.46, 0.42, 0.16), Vector3(-0.48, gnd + 1.22, 0), Color(0.16, 0.14, 0.13), false)
	var lw: = CylinderMesh.new()
	lw.top_radius = 0.34
	lw.bottom_radius = 0.34
	lw.height = 0.24
	var lwm: = MeshInstance3D.new()
	lwm.mesh = lw
	lwm.material_override = _m(Color(0.07, 0.07, 0.08))
	lwm.rotation.x = PI * 0.5
	lwm.position = Vector3(c.x + 25.2, gnd + 0.12, c.z - 30.6)
	yr.add_child(lwm)
	# the doors, off the wreck and stood against the back fence in a row: a flat
	# panel with a frame, a dark window, a handle and a lean, each in its own door
	# colour so the row reads as three doors and not as one brown slab
	var door_cols: = [Color(0.52, 0.30, 0.17), Color(0.46, 0.44, 0.40), Color(0.26, 0.28, 0.32)]
	for di in range(3):
		var dc: Color = door_cols[di]
		var dx: float = c.x + 20.0 + 1.14 * float(di)
		var dz: float = c.z - 33.2
		var dy: float = gnd + 0.55
		_box(yr, Vector3(0.95, 1.02, 0.06), Vector3(dx, dy, dz), dc, true).rotation.x = - 0.14
		for fz in [-0.44, 0.44]:
			_box(yr, Vector3(0.07, 1.06, 0.07), Vector3(dx + fz, dy, dz + 0.02), dc.darkened(0.3), false).rotation.x = - 0.14
		_box(yr, Vector3(0.94, 0.07, 0.07), Vector3(dx, dy + 0.49, dz + 0.02), dc.darkened(0.3), false).rotation.x = - 0.14
		_box(yr, Vector3(0.94, 0.09, 0.07), Vector3(dx, dy - 0.47, dz + 0.02), dc.darkened(0.34), false).rotation.x = - 0.14
		_box(yr, Vector3(0.72, 0.34, 0.04), Vector3(dx, dy + 0.27, dz + 0.05), Color(0.09, 0.10, 0.11), false).rotation.x = - 0.14
		_box(yr, Vector3(0.90, 0.05, 0.05), Vector3(dx, dy + 0.08, dz + 0.05), dc.darkened(0.22), false).rotation.x = - 0.14
		_box(yr, Vector3(0.17, 0.05, 0.05), Vector3(dx + 0.28, dy - 0.11, dz + 0.09), Color(0.62, 0.62, 0.60), false).rotation.x = - 0.14
		_box(yr, Vector3(1.08, 0.02, 0.32), Vector3(dx, gnd + 0.032, dz + 0.13), Color(0.30, 0.26, 0.20), false)
	# the two post lift, close enough to the fence to stand clear of the office, and
	# a car in the air on its arms where the street can see it
	var lx: float = c.x + 32.5
	var lz: float = c.z - 28.5
	for lz2 in [lz - 1.80, lz + 1.80]:
		_box(yr, Vector3(0.34, 4.40, 0.34), Vector3(lx, gnd + 2.20, float(lz2)), Color(0.22, 0.26, 0.32), true)
	_box(yr, Vector3(0.28, 0.26, 3.96), Vector3(lx, gnd + 4.32, lz), Color(0.22, 0.26, 0.32), false)
	for lz3 in [lz - 1.28, lz + 1.28]:
		_box(yr, Vector3(0.60, 0.15, 0.26), Vector3(lx, gnd + 2.51, float(lz3)), Color(0.22, 0.26, 0.32), false)
	# the car in the air, built like the wreck below: bonnet, body, cabin narrower
	# than the body, roof in its own colour, dark wheel arches, no pale lid
	var lift_car: = Node3D.new()
	lift_car.position = Vector3(lx, gnd + 2.59, lz)
	yr.add_child(lift_car)
	var lc: Color = Color(0.50, 0.28, 0.16)
	_box(lift_car, Vector3(2.90, 0.56, 1.76), Vector3(0.40, 0.28, 0), lc, true)
	# the nose sits lower than the cabin and the bonnet slopes down to it, so the
	# front end reads as a car's front and not as a slab of the same height
	_box(lift_car, Vector3(1.26, 0.40, 1.70), Vector3(-1.28, 0.20, 0), lc.darkened(0.04), true)
	var lbon: = _box(lift_car, Vector3(1.14, 0.09, 1.66), Vector3(-1.02, 0.44, 0), lc.lightened(0.05), true)
	lbon.rotation.z = 0.30
	_box(lift_car, Vector3(0.10, 0.24, 1.58), Vector3(-1.87, 0.22, 0), Color(0.06, 0.06, 0.07), false)
	_box(lift_car, Vector3(0.92, 0.20, 1.72), Vector3(1.36, 0.62, 0), lc.darkened(0.08), true)
	_box(lift_car, Vector3(1.44, 0.46, 1.46), Vector3(0.05, 0.79, 0), inside_col, false)
	for px2 in [-0.62, 0.72]:
		for pz2 in [-0.72, 0.72]:
			_box(lift_car, Vector3(0.11, 0.50, 0.11), Vector3(float(px2), 0.79, float(pz2)), lc.darkened(0.12), false)
	# the waistline under the glass, so the dark band is framed by body colour and
	# the roof does not read as a lid laid over a hole
	_box(lift_car, Vector3(1.52, 0.07, 1.54), Vector3(0.05, 0.545, 0), lc.darkened(0.16), false)
	_box(lift_car, Vector3(1.56, 0.08, 1.58), Vector3(0.05, 1.05, 0), lc.lightened(0.04), true)
	# the wheels are round and black, hanging clear of the arms
	var wmesh: = CylinderMesh.new()
	wmesh.top_radius = 0.30
	wmesh.bottom_radius = 0.30
	wmesh.height = 0.24
	for wx3 in [-1.44, 1.24]:
		for wz3 in [-0.84, 0.84]:
			var wm: = MeshInstance3D.new()
			wm.mesh = wmesh
			wm.material_override = _m(Color(0.07, 0.07, 0.08))
			wm.rotation.x = PI * 0.5
			wm.position = Vector3(float(wx3), 0.24, float(wz3))
			lift_car.add_child(wm)
	# a bumper at each end, so neither end of the body reads as a black hole
	_box(lift_car, Vector3(0.12, 0.15, 1.74), Vector3(1.90, 0.22, 0), Color(0.42, 0.42, 0.40), false)
	_box(lift_car, Vector3(0.12, 0.15, 1.66), Vector3(-1.94, 0.18, 0), Color(0.42, 0.42, 0.40), false)
	# a project under a tarp: a car under fabric. The canvas follows a car's
	# shape instead of sitting on it as a box: a bonnet that slopes, a rake up
	# the windscreen, a roof hump, a drop over the boot, the arches pushing the
	# cloth out at the corners, a hem that stops above the ground, and ropes
	# tied down across it.
	var tx: float = c.x + 10.0
	var tz: float = c.z - 16.0
	var fab: Color = tarp.lightened(0.08)
	var fabd: Color = tarp.darkened(0.06)
	var rope: Color = Color(0.20, 0.18, 0.14)
	# the wheels, half hidden under the hem
	var twm: = CylinderMesh.new()
	twm.top_radius = 0.33
	twm.bottom_radius = 0.33
	twm.height = 0.22
	for twx in [ - 1.26, 1.26]:
		for twz in [ - 0.80, 0.80]:
			var twh: = MeshInstance3D.new()
			twh.mesh = twm
			twh.material_override = _m(Color(0.07, 0.07, 0.08))
			twh.rotation.x = PI * 0.5
			twh.position = Vector3(tx + float(twx), gnd + 0.30, tz + float(twz))
			yr.add_child(twh)
	# the cloth over the flanks, the hem stopping at the axle line
	_box(yr, Vector3(3.50, 0.66, 1.90), Vector3(tx, gnd + 0.66, tz), fab, true)
	# the arches push the cloth out over each wheel
	for twx in [ - 1.26, 1.26]:
		for twz in [ - 0.92, 0.92]:
			_box(yr, Vector3(0.96, 0.52, 0.16), Vector3(tx + float(twx), gnd + 0.56, tz + float(twz)), fabd, false)
	# the bonnet slopes down to the nose
	var tb: = _box(yr, Vector3(1.34, 0.10, 1.86), Vector3(tx - 1.02, gnd + 1.02, tz), fab.lightened(0.03), true)
	tb.rotation.z = 0.26
	# the rake up the windscreen
	var tr: = _box(yr, Vector3(1.02, 0.10, 1.74), Vector3(tx - 0.36, gnd + 1.30, tz), fab, true)
	tr.rotation.z = 0.52
	# the roof hump: two panels over the cabin, the cloth sagging between them
	var tr1: = _box(yr, Vector3(0.88, 0.10, 1.66), Vector3(tx + 0.22, gnd + 1.56, tz), fab.lightened(0.06), true)
	tr1.rotation.z = - 0.05
	var tr2: = _box(yr, Vector3(0.82, 0.10, 1.62), Vector3(tx + 0.96, gnd + 1.50, tz), fab.lightened(0.02), true)
	tr2.rotation.z = - 0.11
	# the drop over the boot, and the tail
	var td: = _box(yr, Vector3(0.82, 0.10, 1.62), Vector3(tx + 1.52, gnd + 1.26, tz), fab, true)
	td.rotation.z = - 0.60
	_box(yr, Vector3(0.44, 0.62, 1.86), Vector3(tx + 1.90, gnd + 0.66, tz), fabd, true)
	# creases where the cloth is pulled over the shape
	_box(yr, Vector3(0.06, 0.03, 1.70), Vector3(tx - 0.62, gnd + 1.20, tz), fabd, false)
	_box(yr, Vector3(0.06, 0.03, 1.72), Vector3(tx + 0.62, gnd + 1.46, tz), fabd, false)
	# three ropes over the top and a rope round the hem
	_box(yr, Vector3(0.11, 0.09, 1.96), Vector3(tx - 1.12, gnd + 1.14, tz), rope, false)
	_box(yr, Vector3(0.11, 0.09, 1.72), Vector3(tx + 0.14, gnd + 1.63, tz), rope, false)
	_box(yr, Vector3(0.11, 0.09, 1.68), Vector3(tx + 1.28, gnd + 1.56, tz), rope, false)
	for rz in [ - 0.95, 0.95]:
		_box(yr, Vector3(3.52, 0.06, 0.06), Vector3(tx, gnd + 0.36, tz + float(rz)), rope, false)
	# the rope ends tied off at the hem, so it reads as tied down
	for kx in [ - 1.30, 1.30]:
		_box(yr, Vector3(0.13, 0.22, 0.13), Vector3(tx + float(kx), gnd + 0.44, tz + 0.98), rope, false)
		_box(yr, Vector3(0.13, 0.22, 0.13), Vector3(tx + float(kx), gnd + 0.44, tz - 0.98), rope, false)
	# the crew, in their colours, where a crew actually stands
	if not ("noyardcrew" in OS.get_cmdline_user_args()):
		_gang_member(yr, Vector3(c.x - H + 4.0, 0.0, c.z + 8.5), deg_to_rad(90.0), yellow)
		_gang_member(yr, Vector3(c.x - H + 6.5, 0.0, c.z - 6.0), deg_to_rad(70.0), orange)
		_gang_member(yr, Vector3(c.x + 16.0, 0.0, c.z - 14.0), deg_to_rad(-40.0), yellow)
	places[id] = {"origin": c + Vector3(0.0, 0.14, 0.0), "label": key, "ext_door": c + Vector3( - H + 1.6, 0.2, 0.0)}

func _prop(parent: Node3D, place: String, id: String, local: Vector3, _col: Color, _glow: float, key: String) -> void :
	var gem: = _box(parent, Vector3(0.18, 0.18, 0.18), local + Vector3(0, 0.55, 0), Color(1.0, 0.85, 0.2), false, 2.0)
	gem.rotation = Vector3(0.6, 0.0, 0.6)
	props.append({"id": id, "place": place, "pos": parent.to_global(local), "label": key, "gem": gem})

func _keep(group: String, n: Node3D) -> void :
	if not bay_parts.has(group):
		bay_parts[group] = []
	(bay_parts[group] as Array).append(n)

func _gang_member(parent: Node3D, local: Vector3, yaw: float, jacket: Color, seated: = false) -> void :
	var h: = HumanRig.new()
	h._jacket = jacket
	h._jeans = Color(0.14, 0.14, 0.17)
	h._hair = Color(0.19, 0.14, 0.10)
	h._skin = Color(0.74, 0.57, 0.44)
	h.position = local
	h.rotation.y = yaw
	parent.add_child(h)
	h.build()
	# the rig's white chest patch reads as a price label on a suited man: turn it
	# into a narrow shirt placket, and give the shoes a shine
	for c in h.pelvis.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh:
			var bm2: BoxMesh = c.mesh
			if bm2.size.y > 0.15 and bm2.size.y < 0.21 and bm2.size.x < 0.15:
				bm2.size = Vector3(0.06, 0.19, 0.02)
				c.position = Vector3(0, 0.40, -0.206)
				var plm: = StandardMaterial3D.new()
				plm.albedo_color = Color(0.30, 0.30, 0.32)
				plm.roughness = 0.75
				c.material_override = plm
	if seated:
		h.pose_seated()
		# hands down on the table instead of one arm out sideways
		h.arm_l.rotation = Vector3(-0.62, 0, -0.10)
		h.arm_r.rotation = Vector3(-0.62, 0, 0.10)
		h.elbow_l.rotation = Vector3(-0.75, 0, 0)
		h.elbow_r.rotation = Vector3(-0.75, 0, 0)
	else:
		h.pose_stand()
		# arms down at the sides: a man standing over the table, not a plank
		h.arm_l.rotation = Vector3(0.06, 0, -0.14)
		h.arm_r.rotation = Vector3(0.06, 0, 0.14)
		h.elbow_l.rotation = Vector3(-0.18, 0, 0)
		h.elbow_r.rotation = Vector3(-0.18, 0, 0)

func _npc(parent: Node3D, place: String, id: String, local: Vector3, jacket: Color, key: String) -> void :
	var h: = HumanRig.new()
	h._jacket = jacket
	h.position = local
	h.rotation.y = 0.0
	parent.add_child(h)
	h.build()
	var sb: = StaticBody3D.new()
	var cs: = CollisionShape3D.new()
	var sh: = CylinderShape3D.new()
	sh.radius = 0.4
	sh.height = 1.8
	cs.shape = sh
	cs.position = Vector3(0, 0.9, 0)
	sb.add_child(cs)
	h.add_child(sb)
	var gem: = _box(parent, Vector3(0.14, 0.14, 0.14), local + Vector3(0, 2.25, 0), Color(1.0, 0.85, 0.2), false, 2.0)
	gem.rotation = Vector3(PI * 0.25, PI * 0.25, 0.0)
	props.append({"id": id, "place": place, "pos": parent.to_global(local + Vector3(0, 0, 1.0)), "label": key, "gem": gem})


var _visited_last: = ""

func _place_at(p: Vector3) -> String:
	for id in places.keys():
		var o: Vector3 = (places[id] as Dictionary)["origin"]
		if absf(p.x - o.x) < 5.0 and absf(p.z - o.z) < 6.0 and p.y < ROOM_H + 0.6:
			return String(id)
	return ""

func inside() -> bool:
	return player != null and _place_at(player.global_position) != ""

func sync_camera_at_position() -> void:
	current = _place_at(player.global_position)
	_sync_interior_camera()

func target_near(p: Vector3) -> Dictionary:
	if busy:
		return {}
	# rooms stand at ground level, so being inside is a state the place tracks,
	# not a height: the y test here meant no prop prompt inside a room ever fired
	var here_in: bool = current != "" or p.y > 100.0
	var best: = {}
	var best_d: = 99.0
	for d in doors:
		if bool(d["inside"]) != here_in:
			continue
		var dd: = Vector2(p.x - d["pos"].x, p.z - d["pos"].z).length()
		# the way out only shows up when he is at the door: standing in the middle
		# of the room is not standing at a door
		if dd < (1.6 if here_in else 2.6) and dd < best_d:
			best_d = dd
			best = {"kind": "door", "door": d}
	if not here_in:
		for o in outdoor:
			var ddo: = Vector2(p.x - (o["pos"] as Vector3).x, p.z - (o["pos"] as Vector3).z).length()
			if ddo < 2.6 and ddo < best_d:
				best_d = ddo
				best = o.duplicate()
	if not here_in:
		for pr in props:
			if not bool(pr.get("outdoor", false)):
				continue
			var ddo2: = Vector2(p.x - pr["pos"].x, p.z - pr["pos"].z).length()
			if ddo2 < 2.4 and ddo2 < best_d:
				best_d = ddo2
				best = {"kind": "prop", "prop": pr}
	if here_in:
		for pr in props:
			var dd2: = Vector2(p.x - pr["pos"].x, p.z - pr["pos"].z).length()
			if dd2 < 2.0 and dd2 < best_d and absf(p.y - (pr["pos"].y)) < 4.0 and String(pr["place"]) == current:
				best_d = dd2
				best = {"kind": "prop", "prop": pr}
	if here_in:
		for gs in gun_spots:
			if String(gs["place"]) != current:
				continue
			var dg: = Vector2(p.x - (gs["pos"] as Vector3).x, p.z - (gs["pos"] as Vector3).z).length()
			if dg < 2.0 and dg < best_d and absf(p.y - (gs["pos"] as Vector3).y) < 4.0:
				best_d = dg
				best = {"kind": "property", "id": String(gs["id"]), "pos": gs["pos"]}
	if best.is_empty():
		return {}
	if best["kind"] == "property":
		best["label_key"] = ""
		best["label_dyn"] = props_owner.prompt_for(String(best["id"])) if props_owner != null else ""
		return best
	if best["kind"] == "door":
		var d2: Dictionary = best["door"]
		# a gang owns its place: the crew is home and the door opens. The story
		# gate stays for the shops the missions are supposed to hand him.
		# the hospital never closes: he respawns at its door, and a locked door
		# there would read as a bug on the one screen that follows a death
		var locked: bool = not bool(d2["inside"]) and not bool(d2.get("gang", false)) and String(d2["place"]) != "hospital" and not Story.is_unlocked(String(d2["place"]))
		best["locked"] = locked
		best["label_key"] = "prompt_locked" if locked else ("prompt_leave" if bool(d2["inside"]) else "prompt_door")
	else:
		best["label_key"] = "prompt_talk"
	return best

func use_door(d: Dictionary) -> void :
	if busy:
		return
	busy = true
	if player != null and "frozen" in player:
		player.frozen = true
	var leaf: Node3D = d.get("leaf", null)
	if leaf != null and not bool(d["inside"]):
		var twl: = create_tween()
		twl.tween_property(leaf, "rotation:y", deg_to_rad(104.0), 0.35)
		await twl.finished
	# no fade to black: he asked to walk through a door and find a room, so the
	# leaf swings and he steps through the doorway while the room is on screen
	_teleport(d)
	await get_tree().create_timer(0.1).timeout
	if leaf != null and not bool(d["inside"]):
		leaf.rotation.y = 0.0
	if player != null and "frozen" in player:
		player.frozen = false
	busy = false

func _teleport(d: Dictionary) -> void :
	player.global_position = d["dest"]
	player.rotation.y = float(d["yaw"])
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	current = String(d["place"]) if not bool(d["inside"]) else ""
	_sync_interior_camera()

func _sync_interior_camera() -> void:
	if cam != null:
		if current != "":
			cam.set_interior(true, (places[current] as Dictionary)["origin"] + Vector3(0.0, ROOM_LIFT, 0.0))
		else:
			cam.set_interior(false)

func enter_instant(place_id: String) -> void :
	if not places.has(place_id):
		return
	var o: Vector3 = (places[place_id] as Dictionary)["origin"]
	if place_id == "apartment":
		# Start in the living room, with the orbit behind the player and
		# clear of the full-height bedroom partition.
		player.global_position = Vector3(o.x - 2.7, 0.25 + ROOM_LIFT, o.z + 1.5)
		player.rotation.y = PI
	else:
		player.global_position = Vector3(o.x + 1.0, 0.25 + ROOM_LIFT, o.z)
		player.rotation.y = - PI * 0.5
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	current = place_id
	_sync_interior_camera()

func _process(delta: float) -> void :
	var _pc_t0: = Time.get_ticks_usec()
	_t += delta
	if player != null:
		var p: Vector3 = player.global_position
		current = _place_at(p)
		if city != null:
			var want_city: bool = current == ""
			if city.visible != want_city:
				city.visible = want_city
		for yid in yard_roots.keys():
			var yr2: Node3D = yard_roots[yid]
			var want_yard: bool = current != String(yid)
			if yr2.visible != want_yard:
				yr2.visible = want_yard
		if current != "" and current != _visited_last:
			Story.mark_visited(current)
		_visited_last = current
		for dl in door_leaves:
			var want: bool = Vector2(p.x - (dl["pos"] as Vector3).x, p.z - (dl["pos"] as Vector3).z).length() < 2.8
			if want != bool(dl["open"]):
				dl["open"] = want
				var lf: Node3D = dl["leaf"]
				if lf != null:
					var tw: = create_tween()
					tw.tween_property(lf, "rotation:y", deg_to_rad(104.0) if want else 0.0, 0.35)
	for pr in props:
		var g: Node3D = pr["gem"]
		g.rotation.y += delta * 1.6
		g.position.y += sin(_t * 3.0) * delta * 0.12
	_update_marker()

	PerfClock.add("places", _pc_t0)
## Where a run drops: the pavement in front of a place's door, the same spot
## the story marker uses for a place target.
func drop_point(place_id: String) -> Vector3:
	if not places.has(place_id):
		return Vector3(0, - 999, 0)
	var pl: Dictionary = places[place_id]
	var d: Vector3 = pl["ext_door"]
	var o: Vector3 = pl["origin"]
	var out: = Vector3(d.x - o.x, 0.0, d.z - o.z)
	if out.length() < 0.01:
		out = Vector3( - 1.0, 0.0, 0.0)
	return d + out.normalized() * 2.9 + Vector3(0.0, 0.05, 0.0)

## The middle of the bay's pad, where a brought-back car has to end up.
func pad_center() -> Vector3:
	if pad_rect.is_empty():
		return Vector3(0, - 999, 0)
	var mn: Vector3 = pad_rect["min"]
	var mx: Vector3 = pad_rect["max"]
	return Vector3((mn.x + mx.x) * 0.5, 0.2, (mn.z + mx.z) * 0.5)

func on_pad(p: Vector3) -> bool:
	if pad_rect.is_empty():
		return false
	var mn: Vector3 = pad_rect["min"]
	var mx: Vector3 = pad_rect["max"]
	return p.x > mn.x and p.x < mx.x and p.z > mn.z and p.z < mx.z

func marker_world() -> Vector3:
	# a live run outranks the story: while he is carrying a parcel the marker
	# is the drop, and the story marker comes back when the run is paid
	if Jobs.active:
		return Jobs.target_pos()
	var tid: = Story.target_id()
	if tid == "":
		if current == "":
			var tp = Story.target_pos()
			if tp != null:
				return tp as Vector3
		return Vector3(0, -999, 0)
	var place_id: = ""
	var ppos: = Vector3.ZERO
	for pr in props:
		if String(pr["id"]) == tid:
			place_id = String(pr["place"])
			ppos = pr["pos"]
	if place_id == "":
		return Vector3(0, -999, 0)
	if current == place_id:
		return ppos
	if current == "":
		var pl: Dictionary = places[place_id]
		var d: Vector3 = pl["ext_door"]
		var o: Vector3 = pl["origin"]
		var out: = Vector3(d.x - o.x, 0.0, d.z - o.z)
		if out.length() < 0.01:
			out = Vector3( - 1.0, 0.0, 0.0)
		# on the pavement in front of the door, along the way the door faces,
		# instead of 2.9 m off to the side of it
		return d + out.normalized() * 2.9 + Vector3(0.0, 0.05, 0.0)
	return Vector3(0, -999, 0)

func _update_marker() -> void :
	var w: = marker_world()
	var vis: = w.y > -900.0
	var inside_room: = current != ""
	marker.visible = vis
	marker_beam.visible = vis
	if vis:
		var r: = 0.9 if inside_room else 1.15
		marker.scale = Vector3(r / 1.15, 1.0, r / 1.15)
		marker.global_position = w + Vector3(0, 0.03, 0)
		var bh: = 2.4 if inside_room else 6.0
		marker_beam.scale = Vector3(1.0, bh / 6.0, 1.0)
		marker_beam.global_position = w + Vector3(0, bh * 0.5, 0)


# --- weapon shop -------------------------------------------------------------
# The guns on the wall are the real models from the pack, mounted side on
# against the back panel with their price under each one. Every one of them is
# a buyable spot: standing in front of it and pressing interact asks for the
# price, and the purchase takes the money and puts that gun in his hand.

var gun_labels: = []

func _gun_picks() -> Array:
	var out: Array = []
	out.append_array(WeaponRegScript.by_kind("pistol").slice(0, 2))
	out.append_array(WeaponRegScript.by_kind("smg").slice(0, 2))
	out.append_array(WeaponRegScript.by_kind("rifle").slice(0, 4))
	return out

func _gun_aabb(g: Dictionary) -> AABB:
	var mesh: Mesh = load(String(g["model"])) as Mesh
	if mesh == null:
		return AABB(Vector3.ZERO, Vector3.ONE * 0.01)
	return mesh.get_aabb()

# the length a gun of this kind actually is on a wall, so a pistol does not hang
# as long as a rifle
func _gun_len(kind: String) -> float:
	match kind:
		"pistol":
			return 0.27
		"smg":
			return 0.58
		"shotgun":
			return 0.88
		"sniper":
			return 1.02
	return 0.92

func _gun_mult(g: Dictionary, want_len: float) -> float:
	var ga: AABB = _gun_aabb(g)
	var gx: float = ga.size.x * float(g["scale"])
	var gz: float = ga.size.z * float(g["scale"])
	return want_len / maxf(maxf(gx, gz), 0.001)

func _gun_mesh(parent: Node3D, g: Dictionary, local: Vector3, size_mult: float, yaw_deg: float) -> MeshInstance3D:
	var mesh: Mesh = load(String(g["model"])) as Mesh
	if mesh == null:
		return null
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	var basis: = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	mi.transform = Transform3D(basis.scaled(Vector3.ONE * float(g["scale"]) * size_mult), local - basis * (mesh.get_aabb().get_center() * float(g["scale"]) * size_mult))
	var gun_mat: = StandardMaterial3D.new()
	gun_mat.albedo_color = Color(0.26, 0.27, 0.30)
	gun_mat.metallic = 0.15
	gun_mat.roughness = 0.55
	mi.material_override = gun_mat
	parent.add_child(mi)
	return mi

func _build_gun_racks(r: Node3D, origin: Vector3) -> void :
	# every gun in the pack hangs on a wall of this room: eight on the back wall
	# above the counter, sixteen on each side wall, each with its price under it
	var all: Array = WeaponRegScript.GUNS.duplicate()
	_rack_run(r, origin, all.slice(0, 8), "back")
	_rack_run(r, origin, all.slice(8, 24), "left")
	_rack_run(r, origin, all.slice(24, 40), "right")
	# two framed cases with one pistol each, on pedestals: no glass box, because
	# an alpha surface renders as a solid bright block in this path
	var pistols: Array = WeaponRegScript.by_kind("pistol")
	var cases: Array = [pistols[1] if pistols.size() > 1 else all[0], pistols[4] if pistols.size() > 4 else all[0]]
	for ci in range(cases.size()):
		var side: float = -1.0 if ci == 0 else 1.0
		var cx: float = side * 3.2
		var cz: float = -1.9
		_box(r, Vector3(1.0, 0.85, 1.0), Vector3(cx, 0.43, cz), Color(0.34, 0.24, 0.17))
		_box(r, Vector3(1.06, 0.05, 1.06), Vector3(cx, 0.88, cz), Color(0.24, 0.18, 0.12), false)
		var g2: Dictionary = cases[ci]
		_gun_mesh(r, g2, Vector3(cx, 1.02, cz), _gun_mult(g2, 0.27), 0.0)
		for pcx in [-0.47, 0.47]:
			for pcz in [-0.47, 0.47]:
				_box(r, Vector3(0.05, 0.64, 0.05), Vector3(cx + pcx, 1.22, cz + pcz), Color(0.26, 0.26, 0.28), false)
		_box(r, Vector3(1.04, 0.05, 1.04), Vector3(cx, 1.55, cz), Color(0.30, 0.30, 0.32), false)
		var l2: = Label3D.new()
		l2.font = font
		l2.font_size = 34
		l2.pixel_size = 0.0044
		l2.outline_size = 8
		l2.modulate = Color(1.0, 0.97, 0.88)
		l2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l2.position = Vector3(cx, 1.78, cz)
		l2.text = "%s  %d ج" % [String(g2["name_ar"]), int(g2["price"])]
		r.add_child(l2)
		gun_labels.append({"id": String(g2["id"]), "node": l2})
		gun_spots.append({"id": "gun:" + String(g2["id"]), "place": "shop", "pos": r.to_global(Vector3(cx, 1.0, cz + 1.0))})

# one run of wall: two rows of guns, a price tag under each, and a buyable spot
# on the floor in front of it
func _rack_run(r: Node3D, origin: Vector3, guns: Array, wall: String) -> void :
	var n: int = guns.size()
	var per_row: int = int(ceil(float(n) / 2.0))
	var yaw: float = 0.0
	var panel_pos: Vector3 = Vector3.ZERO
	var panel_size: Vector3 = Vector3.ZERO
	if wall == "back":
		panel_pos = Vector3(0.0, 1.66, -4.40)
		panel_size = Vector3(5.6, 2.0, 0.06)
		_box(r, Vector3(panel_size.x + 0.14, panel_size.y + 0.14, 0.05), panel_pos + Vector3(0, 0, -0.03), Color(0.22, 0.2, 0.18), false)
		_box(r, panel_size, panel_pos, Color(0.40, 0.29, 0.18), false)
		_box(r, Vector3(5.3, 0.05, 0.05), Vector3(0.0, 2.32, -4.36), Color(0.22, 0.22, 0.24), false)
		_box(r, Vector3(5.3, 0.05, 0.05), Vector3(0.0, 1.74, -4.36), Color(0.22, 0.22, 0.24), false)
	else:
		var sx: float = -5.94 if wall == "left" else 5.94
		yaw = 90.0 if wall == "left" else -90.0
		_box(r, Vector3(0.05, 2.14, 9.54), Vector3(sx - (0.02 if wall == "left" else -0.02), 1.66, 0.0), Color(0.22, 0.2, 0.18), false)
		_box(r, Vector3(0.06, 2.0, 9.4), Vector3(sx, 1.66, 0.0), Color(0.40, 0.29, 0.18), false)
		for ry in [2.32, 1.74]:
			_box(r, Vector3(0.05, 0.05, 9.2), Vector3(sx + (0.04 if wall == "left" else -0.04), ry, 0.0), Color(0.22, 0.22, 0.24), false)
	for i in range(n):
		var g: Dictionary = guns[i]
		var row: int = i / per_row
		var col: int = i % per_row
		var y: float = 2.06 if row == 0 else 1.50
		# a gun hangs about the length it really is and lies flat on the wall: its
		# long axis runs along the wall and nothing points into the room, so a
		# pistol reads as a pistol instead of a rifle-sized slab
		var want_len: float = _gun_len(String(g.get("kind", "")))
		var ga: AABB = _gun_aabb(g)
		var gx: float = ga.size.x * float(g["scale"])
		var gz: float = ga.size.z * float(g["scale"])
		var along_x: bool = gx >= gz
		var want_yaw: float = 0.0
		if wall == "back":
			want_yaw = 0.0 if along_x else 90.0
		else:
			want_yaw = 90.0 if along_x else 0.0
		var mult: float = want_len / maxf(maxf(gx, gz), 0.001)
		var gun_pos: Vector3
		var tag_pos: Vector3
		var spot: Vector3
		if wall == "back":
			var span: float = 3.1
			var x: float = - span * 0.5 + span * (float(col) / maxf(float(maxi(per_row - 1, 1)), 1.0))
			gun_pos = Vector3(x, y, -4.19)
			tag_pos = Vector3(x, y - 0.34, -4.12)
			spot = Vector3(x, 1.0, -3.95)
		else:
			var span2: float = 6.2
			var z: float = - span2 * 0.5 + span2 * (float(col) / maxf(float(maxi(per_row - 1, 1)), 1.0))
			var sx2: float = -5.74 if wall == "left" else 5.74
			gun_pos = Vector3(sx2, y, z)
			tag_pos = Vector3(sx2 + (0.16 if wall == "left" else -0.16), y - 0.34, z)
			spot = Vector3(sx2 + (0.30 if wall == "left" else -0.30), 1.0, z)
		_gun_mesh(r, g, gun_pos, mult, want_yaw)
		var l: = Label3D.new()
		l.font = font
		l.font_size = 26
		l.pixel_size = 0.0038
		l.outline_size = 8
		l.modulate = Color(1.0, 0.97, 0.88)
		l.position = tag_pos
		# the price turns to face him and stays the right way up on every wall
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.text = "%d ج" % int(g["price"])
		l.double_sided = true
		r.add_child(l)
		gun_labels.append({"id": String(g["id"]), "node": l})
		gun_spots.append({"id": "gun:" + String(g["id"]), "place": "shop", "pos": r.to_global(spot)})

func gun_label_for(gun_id: String) -> Label3D:
	for gl in gun_labels:
		if String(gl["id"]) == gun_id:
			return gl["node"] as Label3D
	return null

# --- static box merge -------------------------------------------------------
# The city is built from one box primitive per object, each with its own
# material: at spawn that is 878 visible meshes and 424 materials, and the
# phone pays a draw call for every one. Merge the static boxes into one
# vertex-coloured mesh per spatial cell (50 m) so frustum culling still works,
# and drop the source meshes. Collision bodies are children of those nodes, so
# they stay exactly where they are.
var MERGE_CELL: = 50.0
var ONEMAT: bool = false
var PSCELL: float = 50.0

func merge_static_boxes() -> void :
	for a3 in OS.get_cmdline_user_args():
		if a3.begins_with("cell="):
			MERGE_CELL = float(a3.substr(5))
		if a3 == "onemat":
			ONEMAT = true
	var inv: Transform3D = global_transform.affine_inverse()
	var bad: = ["door", "rig", "player", "car", "ped", "npc", "dyn", "wheel", "prop"]
	var cells: = {}
	var slist: = []
	var src: = 0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi == marker:
			continue
		if mi.mesh == null or not (mi.mesh is PrimitiveMesh):
			continue
		var mo: = mi.material_override
		if mo == null or not (mo is StandardMaterial3D):
			continue
		var sm: = mo as StandardMaterial3D
		var skip: = false
		var p: = mi.get_parent()
		while p != null and p != self:
			var pn2: String = String(p.name).to_lower()
			for b in bad:
				if pn2.contains(b):
					skip = true
					break
			if skip:
				break
			if p is CharacterBody3D or p is VehicleBody3D or p is RigidBody3D or p is AnimatableBody3D:
				skip = true
				break
			p = p.get_parent()
		if skip:
			continue
		var a: Array = (mi.mesh as PrimitiveMesh).surface_get_arrays(0)
		if a.size() < Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null:
			continue
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var xf: Transform3D = inv * mi.global_transform
		var col: Color = sm.albedo_color
		var glow: bool = sm.emission_enabled
		var gp: Vector3 = mi.global_position
		var key: String = "%d_%d_%s" % [floori(gp.x / MERGE_CELL), floori(gp.z / MERGE_CELL), "g" if glow else "p"]
		if not cells.has(key):
			cells[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "glow": glow}
		var cd: Dictionary = cells[key]
		var cv: PackedVector3Array = cd["v"]
		var cn: PackedVector3Array = cd["n"]
		var cc: PackedColorArray = cd["c"]
		var ci: PackedInt32Array = cd["i"]
		var base: int = cv.size()
		for j in vs.size():
			cv.append(xf * vs[j])
			cn.append((xf.basis * ns[j]).normalized())
			cc.append(col)
		if ix.size() == 0:
			for j in vs.size():
				ci.append(base + j)
		else:
			for j in ix.size():
				ci.append(base + ix[j])
		cd["v"] = cv
		cd["n"] = cn
		cd["c"] = cc
		cd["i"] = ci
		slist.append(mi)
		src += 1
	var made: = 0
	var tris: = 0
	for k in cells.keys():
		var cd2: Dictionary = cells[k]
		var vv: PackedVector3Array = cd2["v"]
		if vv.size() == 0:
			continue
		_add_merged(cd2["v"], cd2["n"], cd2["c"], cd2["i"], bool(cd2["glow"]))
		made += 1
		tris += vv.size() / 3
	for m2 in slist:
		(m2 as MeshInstance3D).mesh = null
	print("MERGED static_boxes=", src, " cell_meshes=", made, " tris=", tris)

func _add_merged(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, glow: bool) -> void :
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	if i.size() > 0:
		arr[Mesh.ARRAY_INDEX] = i
	var am: = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat: = StandardMaterial3D.new()
	var ua: = OS.get_cmdline_user_args()
	if "--mergeflat" in ua:
		mat.albedo_color = Color(0.62, 0.6, 0.56)
	else:
		mat.vertex_color_use_as_albedo = true
	if "--mergepv" in ua:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.roughness = 0.9
	if glow:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.86, 0.6)
		mat.emission_energy_multiplier = 1.6
	am.surface_set_material(0, mat)
	var out: = MeshInstance3D.new()
	out.name = "MergedCellGlow" if glow else "MergedCell"
	out.mesh = am
	add_child(out)

# The city surface (roads, pavement, kerbs, markings) is not a primitive: it is
# one crushed car for the pile: a long low body, a roof bent over a ridge
# instead of a flat lid, a raked windscreen frame, a wheel arch at each corner
# and folded metal at the front, so a stack of them is a heap of cars and not a
# stack of boxes
func _crushed_body(yr: Node3D, base: Vector3, yaw: float, col: Color, wid: float, dark: Color, rust: Color) -> void :
	var g: = Node3D.new()
	g.position = base
	g.rotation.y = yaw
	yr.add_child(g)
	var half: float = wid * 0.5
	_box(g, Vector3(wid, 0.48, 1.90), Vector3(0.0, 0.24, 0.0), col, true)
	# the roofline: two plates at different angles meeting at a ridge, the front
	# one flatter than the back, so it bends instead of running straight
	var rf: = _box(g, Vector3(half * 0.74, 0.09, 1.42), Vector3(half * 0.30, 0.60, 0.0), col.lightened(0.05), true)
	rf.rotation.z = - 0.17
	var rb: = _box(g, Vector3(half * 0.80, 0.09, 1.40), Vector3( - half * 0.34, 0.63, 0.0), col.lightened(0.02), true)
	rb.rotation.z = 0.23
	# the dark glasshouse under it, and the pillars that hold the roof up
	_box(g, Vector3(half * 1.00, 0.30, 1.34), Vector3(0.0, 0.48, 0.0), Color(0.07, 0.07, 0.08), false)
	for px in [ - half * 0.52, half * 0.50]:
		for pz in [ - 0.63, 0.63]:
			_box(g, Vector3(0.09, 0.36, 0.09), Vector3(float(px), 0.46, float(pz)), col.darkened(0.16), false)
	# the windscreen frame, raked back off the bonnet, with a bar across its top
	var ws: = _box(g, Vector3(0.09, 0.40, 1.36), Vector3(half * 0.62, 0.48, 0.0), Color(0.09, 0.09, 0.10), false)
	ws.rotation.z = 0.46
	_box(g, Vector3(0.08, 0.07, 1.40), Vector3(half * 0.78, 0.66, 0.0), col.darkened(0.24), false).rotation.z = 0.46
	# a wheel arch at each corner: dark under the sill, with a lip over it
	for ax in [ - half * 0.58, half * 0.56]:
		for az in [ - 0.86, 0.86]:
			_box(g, Vector3(1.02, 0.34, 0.15), Vector3(float(ax), 0.13, float(az)), dark, false)
			_box(g, Vector3(1.12, 0.08, 0.19), Vector3(float(ax), 0.38, float(az)), col.darkened(0.24), false)
	# the crumple: three wedges of folded metal, each at its own angle, so the
	# front edge is a torn line and not a straight one
	for cw in range(3):
		var wb: = _box(g, Vector3(0.42, 0.26 + 0.09 * float(cw), 0.94), Vector3( - half - 0.08 + 0.15 * float(cw), 0.26 + 0.09 * float(cw % 2), - 0.34 + 0.34 * float(cw)), rust.darkened(0.10 + 0.09 * float(cw)), false)
		wb.rotation.z = 0.36 - 0.24 * float(cw)
		wb.rotation.x = 0.20 * float(cw) - 0.20

# a pile of small ArrayMesh chunks, each with one surface and its own material,
# and at spawn they are the largest single owner of draw calls. Merge them per
# material per cell, keeping UVs so the asphalt does not smear.
# Only the nearest few lamps stay real lights. The heads keep their emissive
# material, so the street still reads lit, but a city of 54 pixel lights is not
# paid for at a camera where none of them is near.
const LIGHT_BUDGET: = 8

## The light list is rebuilt only when the scene's node count changes, which is the
## one cheap signal that lights have been added or removed. It used to run
## find_children over the whole tree every 30 frames whether anything had changed
## or not; the culling rule itself is untouched.
var _light_cache: Array = []
var _light_cache_nodes: int = - 1

func _light_list() -> Array :
	var n: int = get_tree().get_node_count()
	if _light_cache.is_empty() or n != _light_cache_nodes:
		_light_cache = find_children("*", "OmniLight3D", true, false)
		_light_cache_nodes = n
	return _light_cache

func cull_lights(eye: Vector3) -> void :
	var ls: = []
	for n in _light_list():
		var ol: = n as OmniLight3D
		if ol == null or not is_instance_valid(ol):
			continue
		ls.append([ol.global_position.distance_to(eye), ol])
	ls.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for i in range(ls.size()):
		var l2: = ls[i][1] as OmniLight3D
		var want: bool = i < LIGHT_BUDGET
		if l2.visible != want:
			l2.visible = want

func _matkey(m: Material) -> String:
	if m is StandardMaterial3D:
		var sm: = m as StandardMaterial3D
		var tx: String = sm.albedo_texture.resource_path if sm.albedo_texture != null else "-"
		return "%s|%s|%s" % [tx, sm.albedo_color.to_html(false), str(sm.uv1_scale)]
	return "res:" + m.resource_path

# Multi-surface models (a car with eight materials, a prop with three) are refused
# by merge_static_surfaces, so every one of their surfaces is a draw call at every
# cell. This pass merges surface by surface instead: a surface joins the group of
# surfaces that share its material in the same cell. A mesh is only consumed when
# every one of its surfaces finds at least one partner, so nothing is left half
# merged and no geometry is drawn twice.
func merge_surfaces_per_surface() -> void :
	if "nops" in OS.get_cmdline_user_args():
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var bad: = ["door", "rig", "player", "car", "ped", "npc", "dyn", "wheel"]
	var cands: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh):
			continue
		if String(mi.name).begins_with("Merged"):
			continue
		var sc: int = mi.mesh.get_surface_count()
		if sc == 0:
			continue
		var skip: = false
		var p: = mi.get_parent()
		while p != null and p != self:
			var pn: String = String(p.name).to_lower()
			for b in bad:
				if pn.contains(b):
					skip = true
					break
			if skip:
				break
			if p is CharacterBody3D or p is VehicleBody3D or p is RigidBody3D or p is AnimatableBody3D:
				skip = true
				break
			p = p.get_parent()
		if skip:
			continue
		var mats: Array = []
		var ok: = true
		for si in range(sc):
			var m: Material = mi.material_override
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m == null or not (m is StandardMaterial3D):
				ok = false
				break
			mats.append(m)
		if not ok:
			continue
		var ctr: Vector3 = inv * (mi.global_transform * mi.get_aabb().get_center())
		var cell: String = "%d_%d" % [floori(ctr.x / PSCELL), floori(ctr.z / PSCELL)]
		cands.append({"mi": mi, "mats": mats, "cell": cell, "keys": []})
	var groups: Dictionary = {}
	for c in cands:
		var keys: Array = []
		for si in range((c["mats"] as Array).size()):
			var k: String = _matkey(c["mats"][si] as Material) + "_" + String(c["cell"])
			keys.append(k)
			if not groups.has(k):
				groups[k] = {"mat": c["mats"][si], "n": 0}
			groups[k]["n"] = int(groups[k]["n"]) + 1
		c["keys"] = keys
	var alive: Array = []
	for c in cands:
		var all_ok: bool = true
		for k in (c["keys"] as Array):
			if int((groups[k] as Dictionary)["n"]) < 2:
				all_ok = false
				break
		if all_ok:
			alive.append(c)
	var consumed: Array = []
	for c in alive:
		var mi2: MeshInstance3D = c["mi"]
		var sc2: int = mi2.mesh.get_surface_count()
		var key0: String = String((c["keys"] as Array)[0])
		var g0: Dictionary = groups[key0]
		if not g0.has("st"):
			g0["st"] = SurfaceTool.new()
			(g0["st"] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		for si in range(sc2):
			var k2: String = String((c["keys"] as Array)[si])
			var g2: Dictionary = groups[k2]
			if not g2.has("st"):
				g2["st"] = SurfaceTool.new()
				(g2["st"] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(g2["st"] as SurfaceTool).append_from(mi2.mesh, si, inv * mi2.global_transform)
		consumed.append(mi2)
	var made: int = 0
	for k3 in groups.keys():
		var g3: Dictionary = groups[k3]
		if not g3.has("st"):
			continue
		var am: = (g3["st"] as SurfaceTool).commit()
		if am == null or am.get_surface_count() == 0:
			continue
		am.surface_set_material(0, g3["mat"] as Material)
		var out: = MeshInstance3D.new()
		out.name = "MergedSurface"
		out.mesh = am
		out.visibility_range_end = 110.0
		out.visibility_range_end_margin = 15.0
		out.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(out)
		made += 1
	for m4 in consumed:
		(m4 as MeshInstance3D).mesh = null
	print("MERGED per_surface consumed=", consumed.size(), " groups_made=", made)

func merge_static_surfaces() -> void :
	var inv: Transform3D = global_transform.affine_inverse()
	var groups: = {}
	var src: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh):
			continue
		if String(mi.name).begins_with("Merged"):
			continue
		if mi.mesh.get_surface_count() != 1:
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			continue
		var ctr: Vector3 = inv * (mi.global_transform * mi.get_aabb().get_center())
		var msig: String = mat.resource_path
		if msig == "" and mat is StandardMaterial3D:
			var sm2: = mat as StandardMaterial3D
			msig = "tex:" + (sm2.albedo_texture.resource_path if sm2.albedo_texture != null else "-") + "|col:" + sm2.albedo_color.to_html(false) + "|uv:" + str(sm2.uv1_scale)
		if ONEMAT:
			msig = "one"
		var key: String = "%s_%d_%d" % [msig, floori(ctr.x / MERGE_CELL), floori(ctr.z / MERGE_CELL)]
		if not groups.has(key):
			groups[key] = {"mat": mat, "items": []}
		(groups[key]["items"] as Array).append(mi)
	var made: = 0
	for k in groups.keys():
		var g: Dictionary = groups[k]
		var items: Array = g["items"]
		if items.size() < 2:
			continue
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in items:
			var m2: = it as MeshInstance3D
			st.append_from(m2.mesh, 0, inv * m2.global_transform)
			src.append(m2)
		var am: = st.commit()
		if am == null or am.get_surface_count() == 0:
			continue
		am.surface_set_material(0, g["mat"] as Material)
		var out: = MeshInstance3D.new()
		out.name = "MergedGround"
		out.mesh = am
		add_child(out)
		made += 1
	for m3 in src:
		(m3 as MeshInstance3D).mesh = null
	print("MERGED ground_sources=", src.size(), " ground_meshes=", made, " groups=", groups.size())
