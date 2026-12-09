extends Node3D
## The car showroom, built in the world at ground level: a glazed hall with a real
## doorway you walk through. Rules come from docs/SHOWROOM.md, which exists because
## every version without them was rejected.

const Spec = preload("res://scripts/spec.gd")

const HALL_H: = 8.6          # two storeys to the roof
const GLASS_H: = 7.2         # glazing stops under the sign band
const DOOR_W: = 3.1          # the only way in
const DOOR_H: = 3.2
const SETBACK: = 14.0        # forecourt depth, from pavement to frontage
const DEPTH: = 20.0          # 28 m when the tier has more than four cars
const PLINTH_H: = 0.15

var _mats: = {}

func _mat(c: Color, rough: float, metal := 0.0, alpha := 1.0, emit := 0.0) -> StandardMaterial3D:
	var key: = "%s|%.2f|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, alpha, emit]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

## A box that may or may not be solid. Everything here is solid unless it is glass
## (glass gets its own call so the doorway can be left open).
func _box(size: Vector3, pos: Vector3, mat: Material, solid := true) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if solid:
		var sb: = StaticBody3D.new()
		var cs: = CollisionShape3D.new()
		var sh: = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## Build the showroom. `c` is the block centre, `front_z` the z of the street face,
## `width` the frontage. Cars are placed by `cars`, one model scene per display car.
func build(c: Vector3, front_z: float, width: float, cars: Array) -> void:
	var w: = width
	var half_w: = w * 0.5
	var back_z: = front_z - DEPTH
	var y0: = 0.20

	# --- the hall -----------------------------------------------------------
	var floor_mat: = _mat(Color(0.48, 0.48, 0.49), 0.5)
	var floor_mi: = _box(Vector3(w, 0.24, DEPTH), Vector3(c.x, y0 - 0.12, front_z - DEPTH * 0.5), floor_mat, false)
	floor_mi.name = "HallFloor"
	_box(Vector3(w + 0.6, 0.3, DEPTH + 0.6), Vector3(c.x, y0 - 0.30, front_z - DEPTH * 0.5), _mat(Color(0.20, 0.20, 0.21), 0.8), false)

	# back wall: darker inside finish, lit band at 3.2 m, dark skirting
	var back_mat: = _mat(Color(0.36, 0.37, 0.39), 0.8)
	_box(Vector3(w, HALL_H, 0.4), Vector3(c.x, y0 + HALL_H * 0.5, back_z - 0.2), back_mat)
	_box(Vector3(w - 0.4, 0.12, 0.12), Vector3(c.x, y0 + 3.2, back_z + 0.04), _mat(Color(1.0, 0.94, 0.78), 0.4, 0.0, 1.0, 1.4), false)
	# a lit panel on the back wall: the straight-through view from the door must land on
	# something deliberate, and the hall has to read as a room from the pavement
	_box(Vector3(14.0, 3.4, 0.10), Vector3(c.x, y0 + 4.6, back_z + 0.02), _mat(Color(0.16, 0.18, 0.22), 0.5, 0.2), false)
	_box(Vector3(13.6, 0.10, 0.14), Vector3(c.x, y0 + 6.25, back_z + 0.05), _mat(Color(1.0, 0.95, 0.80), 0.4, 0.0, 1.0, 1.8), false)
	_box(Vector3(13.6, 0.10, 0.14), Vector3(c.x, y0 + 2.95, back_z + 0.05), _mat(Color(1.0, 0.95, 0.80), 0.4, 0.0, 1.0, 1.8), false)
	_box(Vector3(w, 0.35, 0.10), Vector3(c.x, y0 + 0.175, back_z + 0.05), _mat(Color(0.12, 0.12, 0.13), 0.9), false)

	# side walls, end elevations get a plinth and a lit band rather than a blank slab
	for sx in [-1.0, 1.0]:
		var side_x: float = c.x + float(sx) * (half_w + 0.2)
		_box(Vector3(0.4, HALL_H, DEPTH), Vector3(side_x, y0 + HALL_H * 0.5, front_z - DEPTH * 0.5), _mat(Color(0.34, 0.35, 0.37), 0.75))
		_box(Vector3(0.5, 0.9, DEPTH + 0.2), Vector3(side_x, y0 + 0.45, front_z - DEPTH * 0.5), _mat(Color(0.16, 0.17, 0.19), 0.85), false)
		_box(Vector3(0.46, 0.14, DEPTH), Vector3(side_x, y0 + 5.6, front_z - DEPTH * 0.5), _mat(Color(0.95, 0.88, 0.66), 0.5, 0.0, 1.0, 1.1), false)
		# fins on the end elevation
		for k in range(5):
			var fz: float = front_z - 1.6 - float(k) * 4.2
			_box(Vector3(0.9, HALL_H - 0.6, 0.28), Vector3(side_x + float(sx) * 0.3, y0 + (HALL_H - 0.6) * 0.5, fz), _mat(Color(0.28, 0.29, 0.31), 0.7), false)

	# ceiling: dark and real, with a soffit, so light falls off instead of washing the glass
	_box(Vector3(w, 0.3, DEPTH), Vector3(c.x, y0 + GLASS_H + 0.15, front_z - DEPTH * 0.5), _mat(Color(0.24, 0.24, 0.25), 0.9), false)
	_box(Vector3(w - 1.2, 0.5, DEPTH - 1.2), Vector3(c.x, y0 + GLASS_H - 0.25, front_z - DEPTH * 0.5), _mat(Color(0.20, 0.20, 0.21), 0.9), false)
	# perimeter: a dropped band around the edge of the ceiling
	for sz2 in [-1.0, 1.0]:
		_box(Vector3(w - 0.6, 0.45, 0.7), Vector3(c.x, y0 + GLASS_H - 0.30, front_z - DEPTH * 0.5 + float(sz2) * (DEPTH * 0.5 - 0.35)), _mat(Color(0.17, 0.17, 0.18), 0.85), false)
	for sx2 in [-1.0, 1.0]:
		_box(Vector3(0.7, 0.45, DEPTH - 0.6), Vector3(c.x + float(sx2) * (w * 0.5 - 0.35), y0 + GLASS_H - 0.30, front_z - DEPTH * 0.5), _mat(Color(0.17, 0.17, 0.18), 0.85), false)
	for k in range(5):
		var lx: float = c.x + (float(k) - 2.0) * (w * 0.19)
		_box(Vector3(3.6, 0.22, 0.8), Vector3(lx, y0 + GLASS_H - 0.42, front_z - DEPTH * 0.45), _mat(Color(0.13, 0.13, 0.14), 0.7), false)
		# unshaded so the omni beside it cannot blow the panel out to white; the glow is the panel, not a white shape
		var panel_mat: = StandardMaterial3D.new()
		panel_mat.albedo_color = Color(0.03, 0.03, 0.03)
		panel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		panel_mat.emission_enabled = true
		panel_mat.emission = Color(1.0, 0.93, 0.80)
		panel_mat.emission_energy_multiplier = 0.55
		var lamp: = _box(Vector3(3.2, 0.10, 0.5), Vector3(lx, y0 + GLASS_H - 0.55, front_z - DEPTH * 0.45), panel_mat, false)
		lamp.name = "HallLamp%d" % k
		var ol: = OmniLight3D.new()
		ol.light_color = Color(1.0, 0.95, 0.86)
		ol.light_energy = 8.0
		ol.omni_range = 24.0
		ol.omni_attenuation = 1.2
		ol.position = Vector3(lx, y0 + GLASS_H - 0.7, front_z - DEPTH * 0.45)
		add_child(ol)
		var ol2: = OmniLight3D.new()
		ol2.light_color = Color(1.0, 0.95, 0.88)
		ol2.light_energy = 4.0
		ol2.omni_range = 20.0
		ol2.omni_attenuation = 1.2
		ol2.position = Vector3(lx, y0 + GLASS_H - 1.0, front_z - DEPTH * 0.85)
		add_child(ol2)

	# --- the street face: glass with one doorway ----------------------------
	var glass: = _mat(Color(0.13, 0.17, 0.21), 0.22, 0.0, 0.62)
	var frame: = _mat(Color(0.11, 0.12, 0.13), 0.5, 0.6)
	var door_l: float = c.x - DOOR_W * 0.5
	var door_r: float = c.x + DOOR_W * 0.5
	# glazing either side of the door, full height, solid: the only way in is the door
	_box(Vector3(door_l - (c.x - half_w), GLASS_H, 0.12), Vector3((c.x - half_w + door_l) * 0.5, y0 + GLASS_H * 0.5, front_z), glass)
	_box(Vector3((c.x + half_w) - door_r, GLASS_H, 0.12), Vector3((door_r + c.x + half_w) * 0.5, y0 + GLASS_H * 0.5, front_z), glass)
	# transom over the doorway
	_box(Vector3(DOOR_W, GLASS_H - DOOR_H, 0.12), Vector3(c.x, y0 + DOOR_H + (GLASS_H - DOOR_H) * 0.5, front_z), glass, false)
	# mullions: thin, only a few, they break up the view of the cars
	var bays: int = maxi(2, int(round(w / 9.0)))
	for k in range(bays + 1):
		var mx: float = c.x - half_w + float(k) * (w / float(bays))
		if absf(mx - c.x) < DOOR_W * 0.5 + 0.4:
			continue
		_box(Vector3(0.16, GLASS_H, 0.22), Vector3(mx, y0 + GLASS_H * 0.5, front_z), frame, false)
	# two thin structural posts, both at the door end
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.24, GLASS_H, 0.24), Vector3(c.x + float(sx) * (DOOR_W * 0.5 + 0.6), y0 + GLASS_H * 0.5, front_z - 1.2), frame)

	# doorway: dark frame, lit lintel, jamb handles, flush threshold, dark mat inside
	_box(Vector3(0.18, DOOR_H, 0.30), Vector3(door_l - 0.09, y0 + DOOR_H * 0.5, front_z), frame, false)
	_box(Vector3(0.18, DOOR_H, 0.30), Vector3(door_r + 0.09, y0 + DOOR_H * 0.5, front_z), frame, false)
	_box(Vector3(DOOR_W + 0.36, 0.20, 0.30), Vector3(c.x, y0 + DOOR_H + 0.10, front_z), frame, false)
	_box(Vector3(DOOR_W - 0.1, 0.06, 0.10), Vector3(c.x, y0 + DOOR_H - 0.05, front_z + 0.06), _mat(Color(1.0, 0.95, 0.80), 0.4, 0.0, 1.0, 1.6), false)
	_box(Vector3(0.05, 0.9, 0.05), Vector3(door_l + 0.12, y0 + 1.1, front_z + 0.10), _mat(Color(0.85, 0.80, 0.60), 0.3, 0.8), false)
	_box(Vector3(0.05, 0.9, 0.05), Vector3(door_r - 0.12, y0 + 1.1, front_z + 0.10), _mat(Color(0.85, 0.80, 0.60), 0.3, 0.8), false)
	_box(Vector3(DOOR_W, 0.02, 0.5), Vector3(c.x, y0 + 0.01, front_z), _mat(Color(0.55, 0.56, 0.58), 0.35, 0.7), false)
	_box(Vector3(DOOR_W - 0.2, 0.02, 1.6), Vector3(c.x, y0 + 0.02, front_z - 0.9), _mat(Color(0.10, 0.10, 0.11), 0.95), false)

	# --- sign band, canopy, roof -------------------------------------------
	_box(Vector3(w, HALL_H - GLASS_H, 0.5), Vector3(c.x, y0 + GLASS_H + (HALL_H - GLASS_H) * 0.5, front_z - 0.1), _mat(Color(0.09, 0.09, 0.10), 0.7))
	_box(Vector3(w - 6.0, 0.10, 0.06), Vector3(c.x, y0 + GLASS_H + 0.18, front_z + 0.32), _mat(Color(1.0, 0.92, 0.72), 0.4, 0.0, 1.0, 1.6), false)
	var sign: = Label3D.new()
	sign.text = "CITY DRIVE"
	sign.font_size = 150
	sign.pixel_size = 0.0085
	sign.modulate = Color(1.0, 0.93, 0.72)
	sign.outline_size = 0
	sign.position = Vector3(c.x, y0 + GLASS_H + 0.68, front_z + 0.30)
	add_child(sign)
	# canopy: below the sign band, clear of it
	_box(Vector3(w - 2.0, 0.22, 2.6), Vector3(c.x, y0 + GLASS_H - 0.55, front_z + 1.3), _mat(Color(0.15, 0.16, 0.18), 0.6), false)
	_box(Vector3(w - 2.0, 0.10, 0.14), Vector3(c.x, y0 + GLASS_H - 0.66, front_z + 2.55), _mat(Color(1.0, 0.92, 0.70), 0.4, 0.0, 1.0, 1.2), false)
	# roof: not a black slab: parapet, band and a plant box
	_box(Vector3(w + 0.8, 0.5, DEPTH + 0.8), Vector3(c.x, y0 + HALL_H + 0.25, front_z - DEPTH * 0.5), _mat(Color(0.30, 0.31, 0.33), 0.85))
	_box(Vector3(w + 0.9, 0.16, DEPTH + 0.9), Vector3(c.x, y0 + HALL_H + 0.55, front_z - DEPTH * 0.5), _mat(Color(0.52, 0.53, 0.55), 0.6), false)
	_box(Vector3(4.0, 1.2, 3.0), Vector3(c.x + half_w * 0.4, y0 + HALL_H + 1.1, back_z + 5.0), _mat(Color(0.38, 0.39, 0.41), 0.8), false)

	# --- display cars: one row just behind the glass, angled alternately ----
	var plinth_mat: = _mat(Color(0.26, 0.26, 0.27), 0.6)
	var n: int = cars.size()
	var row_z: float = front_z - 5.0
	for i in range(n):
		# first car dead centre behind the doorway, the rest spread out and set back
		var px: float = c.x if i == 0 else c.x + (1.0 if i % 2 == 1 else -1.0) * (5.0 + float(i / 2) * 6.0)
		var pz: float = row_z if i < 3 else row_z - 7.0
		_box(Vector3(6.0, PLINTH_H, 3.2), Vector3(px, y0 + PLINTH_H * 0.5, pz), plinth_mat, false)
		# A display car is either a packed scene or a bare mesh (the tevy ArrayMesh), so a
		# car whose scene will not load can still stand in the hall.
		var item = cars[i]
		var node: Node3D = null
		if item is PackedScene:
			node = (item as PackedScene).instantiate() as Node3D
		elif item is Mesh:
			var mi2: = MeshInstance3D.new()
			mi2.mesh = item as Mesh
			node = mi2
		elif item is Node3D:
			node = item as Node3D
		if node == null:
			continue
		# a vendor car brings its own materials; do not paint over them
		if node.has_meta("vendor"):
			var sc: float = float(node.get_meta("car_scale", 1.0))
			node.scale = Vector3.ONE * sc
			if String(node.get_meta("car_axis", "z")) == "x":
				node.rotation_degrees.y = 90.0
			node.position = Vector3(px, y0 + PLINTH_H, pz)
			add_child(node)
			continue
		var paint: Array = [Color(0.55, 0.09, 0.10), Color(0.62, 0.64, 0.67), Color(0.10, 0.18, 0.38)]
		var body_mat: = _mat(paint[i % paint.size()], 0.32, 0.55)
		var tyre_mat: = _mat(Color(0.05, 0.05, 0.06), 0.9)
		for m in node.find_children("*", "MeshInstance3D", true, false):
			var mi: = m as MeshInstance3D
			var nm: = String(mi.name).to_lower()
			if nm.contains("body"):
				mi.material_override = body_mat
			elif nm.contains("wheel"):
				mi.material_override = tyre_mat
		add_child(node)
		node.position = Vector3(px, y0 + PLINTH_H, pz)
		node.rotation.y = PI + (0.0 if i == 0 else (0.24 if i % 2 == 1 else -0.24))

	# --- outside: forecourt, bays, light poles, planters, lawn --------------
	var fore_z: float = front_z + SETBACK * 0.5
	_box(Vector3(100.0, 0.12, SETBACK + 4.0), Vector3(c.x, y0 - 0.04, front_z + SETBACK * 0.5 - 1.0), _mat(Color(0.20, 0.20, 0.21), 0.85), false)
	var paint: = _mat(Color(0.90, 0.90, 0.88), 0.6)
	for k in range(5):
		var bx: float = c.x - half_w + 1.0 + float(k) * 8.0
		_box(Vector3(0.12, 0.02, 5.0), Vector3(bx, y0 + 0.02, front_z + 6.0), paint, false)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.22, 6.0, 0.22), Vector3(c.x + float(sx) * (half_w + 4.0), y0 + 3.0, front_z + 9.0), _mat(Color(0.22, 0.22, 0.24), 0.6))
		_box(Vector3(1.1, 0.14, 0.5), Vector3(c.x + float(sx) * (half_w + 4.0), y0 + 6.0, front_z + 9.0), _mat(Color(1.0, 0.94, 0.76), 0.4, 0.0, 1.0, 1.6), false)
		var px: float = c.x + float(sx) * (DOOR_W * 0.5 + 2.9)
		_box(Vector3(2.6, 0.10, 2.6), Vector3(px, y0 + 0.05, front_z + 2.8), _mat(Color(0.24, 0.24, 0.25), 0.85), false)
		_box(Vector3(2.2, 0.75, 2.2), Vector3(px, y0 + 0.45, front_z + 2.8), _mat(Color(0.32, 0.32, 0.34), 0.8))
		_box(Vector3(2.0, 0.10, 2.0), Vector3(px, y0 + 0.85, front_z + 2.8), _mat(Color(0.14, 0.12, 0.10), 0.95), false)
		for b in range(3):
			var ox: float = (float(b) - 1.0) * 0.55
			var oz: float = 0.35 if b % 2 == 0 else -0.35
			var h: float = 0.75 + 0.25 * float(b % 2)
			_box(Vector3(0.85, h, 0.85), Vector3(px + ox, y0 + 0.9 + h * 0.5, front_z + 2.8 + oz), _mat(Color(0.13, 0.26, 0.13), 0.95), false)
	# lawn strips down both block edges so the site is not one grey apron
	for sx in [-1.0, 1.0]:
		_box(Vector3(7.0, 0.12, 34.0), Vector3(c.x + float(sx) * (half_w + 13.0), y0 - 0.06, front_z + 3.0), _mat(Color(0.20, 0.36, 0.18), 0.95), false)
		_box(Vector3(1.6, 1.1, 34.0), Vector3(c.x + float(sx) * (half_w + 10.0), y0 + 0.55, front_z + 3.0), _mat(Color(0.14, 0.28, 0.14), 0.95), false)
		_box(Vector3(1.7, 0.14, 34.0), Vector3(c.x + float(sx) * (half_w + 10.0), y0 + 1.12, front_z + 3.0), _mat(Color(0.18, 0.34, 0.17), 0.95), false)
	# pylon sign at the kerb
	_box(Vector3(0.4, 7.0, 0.4), Vector3(c.x + half_w + 8.0, y0 + 3.5, front_z + 12.0), _mat(Color(0.20, 0.20, 0.22), 0.6))
	var pylon: = Label3D.new()
	pylon.text = "CITY DRIVE"
	pylon.font_size = 96
	pylon.pixel_size = 0.008
	pylon.modulate = Color(1.0, 0.93, 0.72)
	pylon.position = Vector3(c.x + half_w + 8.0, y0 + 7.6, front_z + 12.0)
	add_child(pylon)

## Merge the hall's boxes by material instance: every box here shares a material from
## the _mat cache, so all boxes of one material can go into a single surface and cost
## one draw call instead of one each. Boxes with a collider keep their node and their
## collider; only the mesh is cleared. Glass (transparent) and anything textured stays out.
func merge_boxes() -> void :
	if "nosrmerge" in OS.get_cmdline_user_args():
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var groups: Dictionary = {}
	var sources: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is BoxMesh):
			continue
		var mo: Material = mi.material_override
		if mo == null or not (mo is StandardMaterial3D):
			continue
		var sm: = mo as StandardMaterial3D
		if sm.albedo_texture != null:
			continue
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key: int = mo.get_instance_id()
		if not groups.has(key):
			groups[key] = {"mat": mo, "st": null}
		var g: Dictionary = groups[key]
		if g["st"] == null:
			var st: = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			g["st"] = st
		(g["st"] as SurfaceTool).append_from(mi.mesh, 0, inv * mi.global_transform)
		sources.append(mi)
	var made: = 0
	var consumed: = 0
	for k in groups.keys():
		var g2: Dictionary = groups[k]
		if g2["st"] == null:
			continue
		var arr: Array = (g2["st"] as SurfaceTool).commit_to_arrays()
		if arr.size() < Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var am: = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out: = MeshInstance3D.new()
		out.name = "SrMerged%d" % made
		out.mesh = am
		out.material_override = g2["mat"]
		add_child(out)
		made += 1
	for src in sources:
		var smi: = src as MeshInstance3D
		if smi == null or not is_instance_valid(smi):
			continue
		smi.mesh = null
		consumed += 1
	print("SRMERGE consumed=", consumed, " merged_nodes=", made)
