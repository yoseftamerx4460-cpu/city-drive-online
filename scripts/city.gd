extends Node3D
const PerfClock = preload("res://scripts/perf_clock.gd")

const Signals = preload("res://scripts/signals.gd")
const MeshFlat = preload("res://scripts/meshflat.gd")

const Blob = preload("res://scripts/blob.gd")

const PITCH: = 120.0
const ROAD_W: = 16.0
const BLOCK: = 104.0
const GRID: = 9
const SIDEWALK_W: = 3.0
const PARK_BAY_DEPTH: = 3.5
const PARK_BAY_X: = (BLOCK + 2.0 * SIDEWALK_W - PARK_BAY_DEPTH) * 0.5
var parking_bays: Dictionary = {}
var _parking_obstacles: Array = []
var parked_count: int = 0
var parking_min_lane_clearance: float = INF
var _parking_walls: Array[Rect2] = []
const FLOOR_H: = 3.4
const BAY_W: = 3.6
const RIVER_W: = 150.0
const MEDIAN_W: = 2.0
const SHOWROOM_I: = 6
const SHOWROOM_J: = 1
# One table of reserved lots. The city generator leaves these blocks clear and
# the place builder puts its building on them, so adding a lot later is a row.
const RESERVED_LOTS: = [
	{"i": 6, "j": 1, "who": "showroom"}, 
	{"i": 2, "j": 1, "who": "shop"}, 
	{"i": 7, "j": 6, "who": "cafe"}, 
	{"i": 7, "j": 7, "who": "marchetti"}, 
	{"i": 1, "j": 4, "who": "garage"}, 
	{"i": 4, "j": 1, "who": "scrap"}, 
	{"i": 6, "j": 7, "who": "vipers"}, 
	{"i": 3, "j": 2, "who": "hounds"}, 
	{"i": 5, "j": 5, "who": "hospital"}, 

]


const D_RES: = "res"
const D_DOWN: = "down"
const D_OLD: = "old"
const D_COM: = "com"
const D_PARK: = "park"
const D_PLAZA: = "plaza"

var total: = 0.0
var half: = 0.0
var rng: = RandomNumberGenerator.new()
var st: = {}



const REGION_N: = 3
const VIS_SMALL: = 100.0
const VIS_TREE: = 120.0
const VIS_PARKED: = 140.0

## Fine region: a MultiMesh cannot cull an individual instance - it picks one LOD
## for the whole batch from the AABB point nearest the camera. At the coarse region
## size every tree in a 430 m square drew at full detail whenever any part of that
## square was in view.
func _region_of_n(p: Vector3, n: int) -> int :
	var rs: float = total / float(n)
	var rx: int = clampi(int(floor((p.x + half) / rs)), 0, n - 1)
	var rz: int = clampi(int(floor((p.z + half) / rs)), 0, n - 1)
	return rz * n + rx

func _region_of(p: Vector3) -> int:
	var rs: float = total / float(REGION_N)
	var rx: int = clampi(int(floor((p.x + half) / rs)), 0, REGION_N - 1)
	var rz: int = clampi(int(floor((p.z + half) / rs)), 0, REGION_N - 1)
	return rz * REGION_N + rx

func _chunked(key: String, p: Vector3) -> String:
	if key_prefix != "":
		return "%s|%s@%d" % [key_prefix, key, _region_of(p)]
	return "%s@%d" % [key, _region_of(p)]
var mats: = {}
var map_footprints: = []
var building_bounds: Array = []
var texcache: = {}
var coll: StaticBody3D
var foliage_mm: MultiMeshInstance3D
var tree_body: StaticBody3D = null
var tree_colliders: int = 0
var extra_tree_spots: Array = []
var pole_spots: Array = []
var palm_spots: Array = []

const KitScript = preload("res://scripts/kit.gd")
var key_prefix: = ""          # set while a building is emitted, so its boxes land in its block group
var building_prefix: = ""     # block group the next _building() belongs to (LOD swap unit)
var lod_groups: = {}          # grp -> Node3D holding that block's far box meshes
## The far version of each near-ring block, built from the same kit data as the
## near version with the detail dropped, so the handover changes detail and not
## shape. The merged box mesh underneath it is kept only as a fallback.
var lod_coarse: = {}
var _kit_cache: Array = []       # recently hidden kits: grp, node
const KIT_CACHE_MAX: = 10
var lod_use_coarse: = true
var lod_specs: = {}           # grp -> Array of {c, w, d, f}
var lod_centres: = {}         # grp -> Vector3 block centre
var lod_kit: = {}             # grp -> Node3D holding the kit version (null until built)
var lod_queue: = {}           # grp -> Array of specs still to build
var lod_shown: = {}           # grp -> bool, kit visible
var lod_player: Node3D = null
var lod_enabled: = true
var kit_src: Node = null
const LOD_NEAR: = 80.0
const LOD_FAR: = 95.0
var building_sigs: Array = []
var building_boxes: Array = []  # {c: Vector3, w: float, d: float, h: float, district: String}
var district_counts: = {}
var dup_sigs: Array = []
var _used_sigs: = {}

func build(seed_value: int) -> void :
	total = GRID * PITCH + ROAD_W
	half = total * 0.5
	rng.seed = seed_value
	_step("materials", _make_materials)
	coll = StaticBody3D.new()
	coll.name = "CityCollision"
	add_child(coll)
	_step("ground", _ground)
	_step("west_edge", _west_edge)
	_step("city_edge", _city_edge)
	_step("roads", _roads)
	_step("markings", _markings)
	_step("medians", _medians)
	_step("blocks", _blocks)
	_step("park", _park)
	_step("mosque", _mosque)
	_step("streetlights", _streetlights)
	_step("trees", _trees)
	_step("parked_cars", _parked_cars)
	_step("sidewalks", _sidewalks)
	_step("props", _street_props)
	_step("signals", _signals)
	_step("shadows", _shadows)
	_step("commit", _commit)
	_step("coarse_far", build_coarse_far)

# Moving and parked instances can share this immutable render mesh. Flattening
# a fresh copy per region recalculates and uploads the same surfaces repeatedly.
var _vehicle_mesh_cache: Dictionary = {}

## Every car drawn parked on a street, one record each, so the player can walk
## up to any of them and drive it away: the model, where it stands, which
## MultiMesh instance draws it, and its own collider.
var parked_table: Array = []

## The nearest parked car he can still take, or -1. Measured on the ground
## plane, because the bay point sits a little above the pavement.
func street_car_near(p: Vector3, r: float) -> int:
	var best: = - 1
	var bd: float = r * r
	for i in range(parked_table.size()):
		var e: Dictionary = parked_table[i]
		if bool(e["taken"]) or not bool(e.get("enterable", true)):
			continue
		var ep: Vector3 = e["pos"]
		var d: float = Vector2(ep.x - p.x, ep.z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best

## Take the car out of the street: the instance stops being drawn and its
## collider stops blocking, so he can drive out of the bay.
func take_street_car(i: int) -> Dictionary:
	if i < 0 or i >= parked_table.size():
		return {}
	var e: Dictionary = parked_table[i]
	e["taken"] = true
	var mm: MultiMesh = e["mm"]
	var ep: Vector3 = e["pos"]
	mm.set_instance_transform(int(e["idx"]), Transform3D(Basis().scaled(Vector3.ZERO), Vector3(ep.x, 0.0, ep.z)))
	var cs: CollisionShape3D = e["cs"]
	if cs != null and is_instance_valid(cs):
		cs.set_deferred("disabled", true)
	return {"model": String(e["model"]), "pos": ep, "yaw": float(e["yaw"])}

func street_cars_left() -> int:
	var n: = 0
	for e in parked_table:
		if not bool(e["taken"]):
			n += 1
	return n

func street_cars_enterable() -> int:
	var n: = 0
	for e in parked_table:
		if not bool(e["taken"]) and bool(e.get("enterable", true)):
			n += 1
	return n

## A command line switch is passed with its dashes, so looking for "noflat"
## alone never matched and the switch silently did nothing.
## The vendor paint is shinier than this sun can carry: a metallic bonnet with a
## low roughness catches the sun and blows out to flat white, which reads as a
## broken body. Clamping roughness and metallic keeps the highlight on the panel
## instead of turning the panel into a white blob. Applied to the shared mesh, so
## the cars he walks past, the traffic and the one he drives all match.
func _clamp_paint(mesh: Mesh) -> Mesh:
	var out: Mesh = mesh
	for si in range(mesh.get_surface_count()):
		var m: = mesh.surface_get_material(si)
		if m == null or not (m is StandardMaterial3D):
			continue
		var sm: = m as StandardMaterial3D
		if sm.resource_name == "glass" or sm.resource_name.begins_with("lamp"):
			continue
		var d: = sm.duplicate() as StandardMaterial3D
		var r0: float = d.roughness
		var m0: float = d.metallic
		# the vendor ships a metallic and a roughness texture, so the scalar
		# values on the material do nothing: the maps decide, and they make the
		# bonnet a mirror. Dropping the maps and setting the paint by hand is the
		# only thing that actually changes what reaches the screen.
		d.metallic_texture = null
		d.roughness_texture = null
		d.metallic = 0.05
		d.roughness = 0.55
		d.metallic_specular = minf(d.metallic_specular, 0.28)
		if out == mesh:
			out = mesh.duplicate()
		out.surface_set_material(si, d)
		if si == 0:
			print("PAINTCLAMP ", mesh.resource_path.get_file(), " rough ", snappedf(r0, 0.01), "->", snappedf(d.roughness, 0.01), " metal ", snappedf(m0, 0.01), "->", snappedf(d.metallic, 0.01), " mt=", d.metallic_texture != null, " rt=", d.roughness_texture != null)
	return out

func _arg_on(name: String) -> bool:
	var a: = OS.get_cmdline_user_args()
	return a.has(name) or a.has("--" + name)

func _vehicle_mesh(model: String) -> Mesh:
	if not _vehicle_mesh_cache.has(model):
		var mesh: Mesh = load("res://assets/models/tevy/flat_%s_lod2.res" % model)
		if mesh != null and not _arg_on("noflat"):
			mesh = MeshFlat.flat(mesh)
		if mesh != null and not _arg_on("noclamp"):
			mesh = MeshFlat.paint(mesh)
		_vehicle_mesh_cache[model] = mesh
	return _vehicle_mesh_cache[model] as Mesh

func setup_life(p_player: Node3D, p_car: Node3D) -> void :
	var meshes: = {}
	for m in ["family-sedan", "city-taxi", "family-minivan", "estate-car", "delivery-van", "police-car_v1", "city-bus", "ambulance"]:
		var mesh: Mesh = _vehicle_mesh(m)
		if mesh != null:
			meshes[m] = mesh
	var LifeScript: = preload("res://scripts/life.gd")
	var life: Node3D = LifeScript.new()
	add_child(life)
	life.setup(half, p_player, p_car, meshes)
	lod_player = p_player

func spawn_point() -> Vector3:
	return Vector3(road_x(5) + 3.3, 1.2, - half + 200.0)

func road_x(k: int) -> float:
	return - half + ROAD_W * 0.5 + float(k) * PITCH

func district_of(i: int, j: int) -> String:
	if i == 5 and j == 1:
		return D_PLAZA
	if (i == 3 or i == 4) and (j == 3 or j == 4):
		return D_PARK
	if i >= 6 and j >= 6:
		return D_OLD
	if j == 1:
		return D_COM
	var cx: = road_x(i) + ROAD_W * 0.5 + BLOCK * 0.5
	var cz: = road_x(j) + ROAD_W * 0.5 + BLOCK * 0.5
	if Vector2(cx, cz).length() < 300.0:
		return D_DOWN
	return D_RES

func map_span() -> float:
	return float(total) + RIVER_W + 50.0

func map_origin() -> Vector2:
	return Vector2(half + RIVER_W + 30.0, half + 20.0 + (RIVER_W + 10.0) * 0.5)

func map_center_x() -> float:

	return - (RIVER_W + 10.0) * 0.5

func district_label_points() -> Array:
	return [
		{"p": Vector2(-60.0, -60.0), "key": "dist_park"}, 
		{"p": Vector2(-240.0, -120.0), "key": "dist_down"}, 
		{"p": Vector2(360.0, 420.0), "key": "dist_old"}, 
		{"p": Vector2(-240.0, -360.0), "key": "dist_com"}, 
		{"p": Vector2(-420.0, 180.0), "key": "dist_res"}, 
		{"p": Vector2( - (half + RIVER_W * 0.5), 60.0), "key": "dist_river"}, 
	]


func _tex(name: String) -> Texture2D:
	if not texcache.has(name):
		texcache[name] = load("res://assets/tex/%s.png" % name)
	return texcache[name]

func _mk(key: String, texname: String, rough: float, metal: float, tint: Color) -> void :
	var m: = StandardMaterial3D.new()
	m.albedo_texture = _tex(texname)
	m.roughness = rough
	m.metallic = metal
	m.albedo_color = tint
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	mats[key] = m

func _make_materials() -> void :
	_mk("asphalt", "asphalt", 0.92, 0.0, Color(1, 1, 1))
	_mk("sidewalk", "sidewalk", 0.82, 0.0, Color(0.60, 0.58, 0.55))
	_mk("roof", "roof", 0.95, 0.0, Color(1, 1, 1))
	_mk("metal", "metal", 0.45, 0.7, Color(0.75, 0.77, 0.8))
	_mk("paint", "paint", 0.6, 0.0, Color(1, 1, 1))
	_mk("facade_glass", "facade_glass", 0.5, 0.0, Color(1, 1, 1))
	_mk("facade_concrete", "facade_concrete", 0.75, 0.0, Color(1, 1, 1))
	_mk("facade_brick", "facade_brick", 0.85, 0.0, Color(1, 1, 1))
	_mk("shopfront", "shopfront", 0.7, 0.0, Color(1, 1, 1))

	_mk("facade_glass2", "facade_glass2", 0.5, 0.0, Color(1, 1, 1))
	_mk("facade_glass3", "facade_glass3", 0.5, 0.0, Color(1, 1, 1))
	_mk("facade_tower", "facade_tower", 0.7, 0.05, Color(1, 1, 1))
	_mk("facade_res1", "facade_res1", 0.8, 0.0, Color(1, 1, 1))
	_mk("facade_res1_base", "facade_res1_base", 0.8, 0.0, Color(1, 1, 1))
	_mk("facade_res2", "facade_res2", 0.8, 0.0, Color(1, 1, 1))
	_mk("facade_res3", "facade_res3", 0.85, 0.0, Color(1, 1, 1))
	_mk("facade_old1", "facade_old1", 0.9, 0.0, Color(1, 1, 1))
	_mk("facade_old2", "facade_old2", 0.9, 0.0, Color(1, 1, 1))
	_mk("facade_com1", "facade_com1", 0.55, 0.1, Color(1, 1, 1))
	_mk("grass", "grass", 0.95, 0.0, Color(1, 1, 1))
	_mk("paving", "paving", 0.88, 0.0, Color(0.50, 0.49, 0.47))
	var water: = StandardMaterial3D.new()
	water.albedo_texture = _tex("water")
	# a mirror sea picks up one long specular band from the sun and reads as a
	# grey pier running to the horizon; rougher and less metallic reads as water
	water.albedo_color = Color(0.42, 0.60, 0.72)
	water.roughness = 0.46
	water.metallic = 0.12
	mats["water"] = water
	var detail: = StandardMaterial3D.new()
	detail.albedo_color = Color(1, 1, 1)
	detail.roughness = 0.8
	detail.vertex_color_use_as_albedo = true
	mats["detail"] = detail
	var leaf: = StandardMaterial3D.new()
	leaf.albedo_color = Color(0.18, 0.32, 0.14)
	leaf.roughness = 0.9
	mats["leaf"] = leaf
	var trunk: = StandardMaterial3D.new()
	trunk.albedo_color = Color(0.24, 0.19, 0.15)
	trunk.roughness = 0.95
	mats["trunk"] = trunk


func _st(key: String) -> SurfaceTool:
	if not st.has(key):
		var t: = SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[key] = t
	return st[key]

func _quad(key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, uw: float, uh: float, col: = Color(1, 1, 1)) -> void :
	var t: = _st(_chunked(key, (p0 + p2) * 0.5))
	var uvs: = [Vector2(0, 0), Vector2(uw, 0), Vector2(uw, uh), Vector2(0, uh)]
	var pts: = [p0, p1, p2, p3]
	var order: = [0, 1, 2, 0, 2, 3]
	for i in order:
		t.set_normal(n)
		t.set_uv(uvs[i])
		t.set_color(col)
		t.add_vertex(pts[i])

func add_box(key: String, c: Vector3, s: Vector3, tile: float, skip_bottom: = false, col: = Color(1, 1, 1)) -> void :
	var h: = s * 0.5
	var x0: = c.x - h.x
	var x1: = c.x + h.x
	var y0: = c.y - h.y
	var y1: = c.y + h.y
	var z0: = c.z - h.z
	var z1: = c.z + h.z
	_quad(key, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP, s.x / tile, s.z / tile, col)
	if not skip_bottom:
		_quad(key, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3.DOWN, s.x / tile, s.z / tile, col)
	_quad(key, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 0, -1), s.x / tile, s.y / tile, col)
	_quad(key, Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(0, 0, 1), s.x / tile, s.y / tile, col)
	_quad(key, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(1, 0, 0), s.z / tile, s.y / tile, col)
	_quad(key, Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(-1, 0, 0), s.z / tile, s.y / tile, col)

func _sides(key: String, c: Vector3, s: Vector3, uw: float, uh: float, col: = Color(1, 1, 1)) -> void :
	var h: = s * 0.5
	var x0: = c.x - h.x
	var x1: = c.x + h.x
	var y0: = c.y - h.y
	var y1: = c.y + h.y
	var z0: = c.z - h.z
	var z1: = c.z + h.z
	_quad(key, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 0, -1), uw, uh, col)
	_quad(key, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 0, 1), uw, uh, col)
	_quad(key, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(1, 0, 0), uw, uh, col)
	_quad(key, Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(-1, 0, 0), uw, uh, col)

func _quadr(key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float, col: = Color(1, 1, 1)) -> void :
	var t: = _st(_chunked(key, (p0 + p2) * 0.5))
	var uvs: = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
	var pts: = [p0, p1, p2, p3]
	var order: = [0, 1, 2, 0, 2, 3]
	for i in order:
		t.set_normal(n)
		t.set_uv(uvs[i])
		t.set_color(col)
		t.add_vertex(pts[i])

# a band that samples a thin strip of the facade texture instead of a whole tile
func _band(key: String, c: Vector3, s: Vector3, col: Color) -> void :
	var h: = s * 0.5
	var x0: = c.x - h.x
	var x1: = c.x + h.x
	var y0: = c.y - h.y
	var y1: = c.y + h.y
	var z0: = c.z - h.z
	var z1: = c.z + h.z
	var v0: = 0.935
	var v1: = 0.995
	var ua: = 0.012
	var ub: = 0.092
	_quadr(key, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 0, -1), ua, ub, v0, v1, col)
	_quadr(key, Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(0, 0, 1), ua, ub, v0, v1, col)
	_quadr(key, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(1, 0, 0), ua, ub, v0, v1, col)
	_quadr(key, Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(-1, 0, 0), ua, ub, v0, v1, col)
	_quadr(key, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP, ua, ub, v0, v1, col)

func _add_collision(c: Vector3, s: Vector3) -> void :
	var cs: = CollisionShape3D.new()
	var shape: = BoxShape3D.new()
	shape.size = s
	cs.shape = shape
	cs.position = c
	coll.add_child(cs)


## The city's outer rectangle: the west column of blocks stands further out than
## the grid, so the edge follows it. Everything that has to sit on the city's own
## ground (the slab, the promenade, the waterline) is placed from these.
func edge_extents() -> Vector4:
	var west: = road_x( - 1) - ROAD_W * 0.5 - 8.0 - 60.0
	var xe: = half + 9.0
	return Vector4(west - 1.0, xe, - xe, xe)

func _ground() -> void :
	# the slab stops at the promenade now: past it is sea, so there is a real drop
	# at the waterfront instead of asphalt running out into the sky
	var ex: = edge_extents()
	var cxm: float = (ex.x + ex.y) * 0.5
	var czm: float = (ex.z + ex.w) * 0.5
	var sz: = Vector3(ex.y - ex.x + 20.0, 0.1, ex.w - ex.z + 20.0)
	add_box("asphalt", Vector3(cxm, -0.06, czm), sz, 6.0)
	_add_collision(Vector3(cxm, -0.06, czm), sz)

func _west_edge() -> void :
	# No water any more: the west strip becomes a real column of city blocks,
	# built by the same block builders as the rest of the map so it matches
	# instead of reading as a slab, with a road in front of it and a wall behind
	# it so nothing can drive off the map.
	var rx: = road_x(-1)
	add_box("asphalt", Vector3(rx, 0.02, 0), Vector3(ROAD_W, 0.08, total), 6.0)
	for j in range(GRID):
		_build_block(-1, j)
	add_box("sidewalk", Vector3(rx - ROAD_W * 0.5 - 4.0, 0.12, 0), Vector3(8.0, 0.24, total + 40.0), 1.6)
	_add_collision(Vector3(rx - ROAD_W * 0.5 - 4.0, 0.12, 0), Vector3(8.0, 0.24, total + 40.0))
	var wall_x: = rx - ROAD_W * 0.5 - 8.0 - 60.0
	add_box("metal", Vector3(wall_x, 6.0, 0), Vector3(1.0, 12.0, total + 40.0), 1.0, true, Color(0.52, 0.54, 0.58))
	_add_collision(Vector3(wall_x, 6.0, 0), Vector3(1.0, 12.0, total + 40.0))

## The city used to just stop: the ground slab ran on for another 450 m past the
## last road and ended in the sky, and only the west side had a wall. This gives
## all four sides the edge a city actually has: a parapet along the last road
## carrying the collision, scrub and a treeline beyond it, and a ridge on the
## horizon, so the limit is something you can see instead of an invisible wall.
func _city_edge() -> void :
	# The city ends at water on all four sides. He asked for sea rather than a
	# wall, so there is no concrete barrier anywhere: the last road runs along a
	# promenade, the promenade ends at a stone sea wall with a railing on it, and
	# past that the sea runs to the horizon. The railing carries the collision, so
	# a car stops at the shore because of something it can see. Nothing here
	# depends on shadows, so it holds up on the low preset.
	var ex: = edge_extents()
	var xs: float = ex.x
	var xe: float = ex.y
	var zs: float = ex.z
	var ze: float = ex.w
	var walk_w: = 10.0
	var sea_y: = - 1.20
	var prom: = Color(0.68, 0.65, 0.58)
	var stone: = Color(0.50, 0.48, 0.44)
	var rail_c: = Color(0.28, 0.30, 0.32)
	# the flag says "this run is long in X": the north and south edges run along X,
	# the east and west edges run along Z. Getting it the other way round built a
	# promenade 1.3 km long sticking out into the sea like a pier.
	var lines: = [[Vector3(0.0, 0.0, ze), xe - xs, true, 1.0], [Vector3(0.0, 0.0, zs), xe - xs, true, - 1.0], 
		[Vector3(xe, 0.0, 0.0), ze - zs, false, 1.0], [Vector3(xs, 0.0, 0.0), ze - zs, false, - 1.0]]
	for ln in lines:
		var c: Vector3 = ln[0]
		var len2: float = float(ln[1])
		var ns: bool = bool(ln[2])
		var out: float = float(ln[3])
		# the promenade: paving from the last road out to the waterline
		var pc: Vector3 = Vector3(c.x, 0.12, c.z + out * walk_w * 0.5) if ns else Vector3(c.x + out * walk_w * 0.5, 0.12, c.z)
		var psz: Vector3 = Vector3(len2, 0.24, walk_w) if ns else Vector3(walk_w, 0.24, len2)
		add_box("sidewalk", pc, psz, 1.6, true, prom)
		_add_collision(pc, psz)
		# the sea wall: the stone face from the promenade down to the water
		var wc: Vector3 = Vector3(c.x, (0.24 + sea_y) * 0.5, c.z + out * walk_w) if ns else Vector3(c.x + out * walk_w, (0.24 + sea_y) * 0.5, c.z)
		var wsz: Vector3 = Vector3(len2 + 1.0, 0.24 - sea_y, 0.70) if ns else Vector3(0.70, 0.24 - sea_y, len2 + 1.0)
		add_box("metal", wc, wsz, 1.0, true, stone)
		_add_collision(wc, wsz)
		# the railing on the wall: posts and two rails, and the collision that
		# actually stops a car at the shore
		var rl: Vector3 = Vector3(c.x, 0.0, c.z + out * walk_w) if ns else Vector3(c.x + out * walk_w, 0.0, c.z)
		var rcol: Vector3 = Vector3(len2, 1.10, 0.30) if ns else Vector3(0.30, 1.10, len2)
		_add_collision(rl + Vector3(0, 0.24 + 0.55, 0), rcol)
		for ry in [0.62, 1.06]:
			var rr: Vector3 = Vector3(len2, 0.08, 0.08) if ns else Vector3(0.08, 0.08, len2)
			add_box("metal", rl + Vector3(0, 0.24 + float(ry), 0), rr, 1.0, true, rail_c)
		var t2: = - len2 * 0.5
		while t2 <= len2 * 0.5:
			var pp: Vector3 = Vector3(c.x + t2, 0.24 + 0.55, rl.z) if ns else Vector3(rl.x, 0.24 + 0.55, c.z + t2)
			add_box("metal", pp, Vector3(0.12, 1.10, 0.12), 1.0, true, rail_c)
			t2 += 3.0
	# the sea: four slabs running out from the waterline to the horizon
	var sea: = 2600.0
	add_box("water", Vector3(xe + walk_w + sea * 0.5, sea_y, 0.0), Vector3(sea, 0.1, 2.0 * (xe + walk_w + sea)), 30.0, true)
	add_box("water", Vector3(xs - walk_w - sea * 0.5, sea_y, 0.0), Vector3(sea, 0.1, 2.0 * (xe + walk_w + sea)), 30.0, true)
	add_box("water", Vector3((xs + xe) * 0.5, sea_y, ze + walk_w + sea * 0.5), Vector3(xe - xs + 2.0 * (walk_w + sea), 0.1, sea), 30.0, true)
	add_box("water", Vector3((xs + xe) * 0.5, sea_y, zs - walk_w - sea * 0.5), Vector3(xe - xs + 2.0 * (walk_w + sea), 0.1, sea), 30.0, true)
	# a few mooring posts and bollards along the promenade so it is a waterfront
	# and not a car park with a view
	var walk: = xs + 6.0
	while walk <= xe - 6.0:
		for side in [ze + walk_w - 1.2, zs - walk_w + 1.2]:
			add_box("metal", Vector3(walk, 0.62, side), Vector3(0.26, 0.76, 0.26), 1.0, true, Color(0.24, 0.26, 0.28))
		for side in [xe + walk_w - 1.2, xs - walk_w + 1.2]:
			add_box("metal", Vector3(side, 0.62, walk), Vector3(0.26, 0.76, 0.26), 1.0, true, Color(0.24, 0.26, 0.28))
		walk += 18.0

func _roads() -> void :
	for k in range(GRID + 1):
		var x: = road_x(k)
		add_box("asphalt", Vector3(x, 0.02, 0), Vector3(ROAD_W, 0.08, total), 6.0)
		add_box("asphalt", Vector3(0, 0.02, x), Vector3(total, 0.08, ROAD_W), 6.0)

func _markings() -> void :
	var z: = - half + 20.0
	while z < half - 20.0:
		var at_junction: = false
		for k in range(GRID + 1):
			if absf(z - road_x(k)) < 14.0:
				at_junction = true
				break
		if not at_junction:
			for k in range(GRID + 1):
				var x: = road_x(k)
				add_box("paint", Vector3(x, 0.062, z), Vector3(0.16, 0.008, 4.0), 1.0, true)
				add_box("paint", Vector3(z, 0.062, x), Vector3(4.0, 0.008, 0.16), 1.0, true)
		z += 12.0

	for i in range(GRID + 1):
		for j in range(GRID + 1):
			var x: = road_x(i)
			var zz: = road_x(j)
			for s in range(-3, 4):
				add_box("paint", Vector3(x + float(s) * 1.9, 0.062, zz + ROAD_W * 0.5 + 2.0), Vector3(1.0, 0.008, 4.0), 1.0, true)
				add_box("paint", Vector3(x + float(s) * 1.9, 0.062, zz - ROAD_W * 0.5 - 2.0), Vector3(1.0, 0.008, 4.0), 1.0, true)

func _medians() -> void :


	_median_along(true, road_x(1))
	_median_along(false, road_x(5))

func _median_along(horizontal: bool, at: float) -> void :
	var t: = - half + 26.0
	while t < half - 26.0:

		var near_cross: = false
		for k in range(GRID + 1):
			if absf(t - road_x(k)) < 14.0:
				near_cross = true
				break
		if not near_cross:
			var c: = Vector3(t, 0.12, at) if horizontal else Vector3(at, 0.12, t)
			var s: = Vector3(10.0, 0.26, MEDIAN_W) if horizontal else Vector3(MEDIAN_W, 0.26, 10.0)
			add_box("sidewalk", c, s, 1.6)
			_add_collision(c, s)
			if horizontal:
				extra_tree_spots.append(Vector3(t, 0.25, at))
			else:
				extra_tree_spots.append(Vector3(at, 0.25, t))
		t += 16.0

func _blocks() -> void :
	for i in range(GRID):
		for j in range(GRID):
			_build_block(i, j)

func _build_block(i: int, j: int) -> void :
	var dist_name: = district_of(i, j)
	district_counts[dist_name] = int(district_counts.get(dist_name, 0)) + 1
	var cx: = road_x(i) + ROAD_W * 0.5 + BLOCK * 0.5
	var cz: = road_x(j) + ROAD_W * 0.5 + BLOCK * 0.5
	if dist_name == D_PLAZA or dist_name == D_PARK:
		return
	if is_reserved_lot(i, j):
		# reserved lot: the site has to be clear, not built over
		return
	match dist_name:
		D_DOWN:
			_block_downtown(i, j, cx, cz)
		D_RES:
			_block_residential(i, j, cx, cz)
		D_OLD:
			_block_oldtown(i, j, cx, cz)
		D_COM:
			_block_commercial(i, j, cx, cz)

func _block_rng(i: int, j: int, salt: int) -> RandomNumberGenerator:
	var r: = RandomNumberGenerator.new()
	r.seed = int(20261201) ^ int(i * 73856093) ^ int(j * 19349663) ^ int(salt * 83492791)
	return r


func _block_downtown(i: int, j: int, cx: float, cz: float) -> void :
	var r: = _block_rng(i, j, 1)
	var lot: = BLOCK - 6.0
	var k: = 1 if r.randf() < 0.7 else 2
	var cell: = lot / float(k)
	for a in range(k):
		for b in range(k):
			var bx: = cx - lot * 0.5 + cell * (float(a) + 0.5)
			var bz: = cz - lot * 0.5 + cell * (float(b) + 0.5)
			var w: = cell * r.randf_range(0.62, 0.9)
			var d: = cell * r.randf_range(0.62, 0.9)
			var floors: = r.randi_range(12, 24)
			var landmark: = (i == 5 and j == 5)
			if landmark:
				floors = 30
			_building(Vector3(bx, 0.12, bz), w, d, floors, D_DOWN, _block_rng(i, j, 100 + a * 10 + b), landmark, Vector2(cx, cz))


func _block_residential(i: int, j: int, cx: float, cz: float) -> void :
	var r: = _block_rng(i, j, 2)
	var lot: = BLOCK - 6.0
	var k: = 2
	var cell: = lot / float(k)
	for a in range(k):
		for b in range(k):
			if r.randf() < 0.06:
				continue
			var bx: = cx - lot * 0.5 + cell * (float(a) + 0.5)
			var bz: = cz - lot * 0.5 + cell * (float(b) + 0.5)
			var w: = cell * r.randf_range(0.6, 0.88)
			var d: = cell * r.randf_range(0.6, 0.88)
			var floors: = r.randi_range(4, 9)
			_building(Vector3(bx, 0.12, bz), w, d, floors, D_RES, _block_rng(i, j, 200 + a * 10 + b), false, Vector2(cx, cz))


func _block_oldtown(i: int, j: int, cx: float, cz: float) -> void :
	if i == 7 and j == 7:
		return
	var r: = _block_rng(i, j, 3)

	add_box("asphalt", Vector3(cx, 0.09, cz), Vector3(BLOCK, 0.06, 8.0), 6.0)
	add_box("asphalt", Vector3(cx, 0.09, cz), Vector3(8.0, 0.06, BLOCK), 6.0)
	var quad: = (BLOCK - 10.0) * 0.5
	for qa in range(2):
		for qb in range(2):
			var qx: = cx + (float(qa) - 0.5) * (quad + 10.0)
			var qz: = cz + (float(qb) - 0.5) * (quad + 10.0)
			var n: = r.randi_range(2, 3)
			for b in range(n):
				var w: = r.randf_range(11.0, 18.0)
				var d: = r.randf_range(11.0, 18.0)
				var bx: = qx + r.randf_range( - (quad - w) * 0.4, (quad - w) * 0.4)
				var bz: = qz + r.randf_range( - (quad - d) * 0.4, (quad - d) * 0.4)
				var floors: = r.randi_range(2, 4)
				var grp: = "old_%d_%d" % [i, j]
				lod_centres[grp] = Vector3(cx, 0, cz)
				building_prefix = grp
				_building(Vector3(bx, 0.12, bz), w, d, floors, D_OLD, _block_rng(i, j, 300 + qa * 40 + qb * 10 + b), false, Vector2(cx, cz))
				building_prefix = ""


func _block_commercial(i: int, j: int, cx: float, cz: float) -> void :
	var r: = _block_rng(i, j, 4)
	var w: = r.randf_range(52.0, 72.0)
	var d: = r.randf_range(40.0, 56.0)
	var floors: = r.randi_range(2, 3)

	var bz: = cz + (BLOCK * 0.5 - d * 0.5 - 8.0)
	var grp: = "com_%d_%d" % [i, j]
	lod_centres[grp] = Vector3(cx, 0, cz)
	building_prefix = grp
	_building(Vector3(cx, 0.12, bz), w, d, floors, D_COM, _block_rng(i, j, 400), false, Vector2(cx, cz))
	building_prefix = ""
	var front: = cz - BLOCK * 0.5 + 10.0
	var x: = cx - w * 0.4
	while x < cx + w * 0.4:
		add_box("paint", Vector3(x, 0.062, front), Vector3(0.18, 0.008, 5.0), 1.0, true)
		add_box("paint", Vector3(x, 0.062, front + 7.0), Vector3(0.18, 0.008, 5.0), 1.0, true)
		x += 3.4


func _palette(district: String) -> Array:
	match district:
		D_DOWN:
			return [Color(0.80, 0.84, 0.90), Color(0.74, 0.79, 0.86), Color(0.86, 0.82, 0.76), Color(0.72, 0.77, 0.83), Color(0.84, 0.80, 0.74), Color(0.76, 0.79, 0.85)]
		D_RES:
			return [Color(1, 1, 1), Color(1.07, 1.0, 0.90), Color(0.91, 0.96, 0.94), Color(1.0, 0.90, 0.90), Color(0.90, 0.94, 1.0), Color(1.05, 1.02, 0.86), Color(0.95, 0.90, 1.0), Color(1.02, 0.98, 0.82)]
		D_OLD:
			return [Color(1, 1, 1), Color(1.04, 0.94, 0.82), Color(0.94, 0.86, 0.72), Color(1.0, 0.9, 0.78), Color(0.9, 0.84, 0.74), Color(1.05, 1.0, 0.9)]
		_:
			return [Color(1, 1, 1), Color(1.0, 0.97, 0.92), Color(0.95, 0.98, 1.0), Color(1.02, 1.0, 0.95)]

func _facade_for(district: String, r: RandomNumberGenerator, _floors: int) -> String:
	match district:
		D_DOWN:
			var opts: Array = ["facade_glass", "facade_glass2", "facade_glass3", "facade_tower"]
			return String(opts[r.randi_range(0, opts.size() - 1)])
		D_RES:
			var opts: Array = ["facade_res1", "facade_res2", "facade_res3", "facade_res1"]
			return String(opts[r.randi_range(0, opts.size() - 1)])
		D_OLD:
			return "facade_old1" if r.randf() < 0.5 else "facade_old2"
		_:
			return "facade_com1"


func _cap(fcx: float, fcz: float, fw: float, fd: float, y0: float, th: float, col: Color, tex: String) -> void :

	_band(tex, Vector3(fcx, y0 + th - 0.34, fcz), Vector3(fw + 0.55, 0.78, fd + 0.55), col.darkened(0.06))

	add_box("detail", Vector3(fcx, y0 + th - 0.08, fcz), Vector3(fw + 0.1, 0.16, fd + 0.1), 1.0, false, Color(0.42, 0.41, 0.4))

	var pc: = col.lightened(0.05)
	var py: = y0 + th
	add_box("detail", Vector3(fcx, py + 0.5, fcz - fd * 0.5), Vector3(fw, 1.0, 0.16), 1.0, true, pc)
	add_box("detail", Vector3(fcx, py + 0.5, fcz + fd * 0.5), Vector3(fw, 1.0, 0.16), 1.0, true, pc)
	add_box("detail", Vector3(fcx - fw * 0.5, py + 0.5, fcz), Vector3(0.16, 1.0, fd), 1.0, true, pc)
	add_box("detail", Vector3(fcx + fw * 0.5, py + 0.5, fcz), Vector3(0.16, 1.0, fd), 1.0, true, pc)

func _building(base: Vector3, w: float, d: float, floors: int, district: String, r: RandomNumberGenerator, landmark: = false, block_c: = Vector2.ZERO) -> void :
	var prev_prefix: = key_prefix
	key_prefix = building_prefix
	if building_prefix != "":
		if not lod_specs.has(building_prefix):
			lod_specs[building_prefix] = []
		(lod_specs[building_prefix] as Array).append({"c": base, "w": w, "d": d, "f": floors, "dist": district})
	var h: = float(floors) * FLOOR_H
	map_footprints.append({"r": Rect2(base.x - w * 0.5, base.z - d * 0.5, w, d), "d": district})

	var footprint: = "rect"
	if district == D_DOWN:
		var fp: = r.randi_range(0, 2)
		footprint = "rect" if fp == 0 else ("L" if fp == 1 else "T")
	elif district == D_RES:
		footprint = "L" if r.randf() < 0.35 else "rect"
	var tiers: = 1
	if district == D_DOWN:
		tiers = r.randi_range(2, 3)
	elif district == D_RES:
		tiers = 2 if r.randf() < 0.35 else 1
	var tex: = _facade_for(district, r, floors)
	if landmark:
		tex = "facade_glass2"
		tiers = 3
		footprint = "T"
	building_bounds.append({"box": AABB(Vector3(base.x - w * 0.5, base.y, base.z - d * 0.5), Vector3(w, h, d)), "d": district, "f": floors, "tex": tex})
	var pal: Array = _palette(district)
	var pal_i: = r.randi_range(0, pal.size() - 1)
	var awnings: = (district == D_OLD or district == D_COM) and r.randf() < 0.8
	var balconies: = (district == D_RES and r.randf() < 0.85) or (district == D_OLD and r.randf() < 0.4)
	var awning_i: = r.randi_range(0, 5)

	var sig: = _sig(district, footprint, tiers, floors, tex, pal_i, awnings, balconies, awning_i)
	while _used_sigs.has(sig):
		pal_i = (pal_i + 1) % pal.size()
		if pal_i == r.randi_range(0, pal.size() - 1):
			awning_i = (awning_i + 1) % 6
		sig = _sig(district, footprint, tiers, floors, tex, pal_i, awnings, balconies, awning_i)
	_used_sigs[sig] = true
	building_sigs.append(sig)
	building_boxes.append({"c": base + Vector3(0, h * 0.5, 0), "w": w, "d": d, "h": h, "district": district})
	var col: Color = pal[pal_i]

	var floor_left: = floors
	var y0: = base.y
	var fw: = w
	var fd: = d
	var fcx: = base.x
	var fcz: = base.z
	for t in range(tiers):
		var tf: = int(ceil(float(floor_left) / float(tiers - t)))
		var th: = float(tf) * FLOOR_H
		_mass(tex, Vector3(fcx, y0, fcz), fw, fd, th, col)
		_cap(fcx, fcz, fw, fd, y0, th, col, tex)

		if t == 0 and footprint != "rect":
			var wing_w: = fw * (0.45 if footprint == "L" else 0.4)
			var wing_d: = fd * (0.45 if footprint == "L" else 0.4)
			var wx: = fcx + fw * 0.5 + wing_w * 0.5 - fw * 0.12
			var wz2: = fcz - fd * 0.5 - wing_d * 0.5 + fd * 0.12



			var wx0: = maxf(wx - wing_w * 0.5, block_c.x - BLOCK * 0.5 + 1.0)
			var wx1: = minf(wx + wing_w * 0.5, block_c.x + BLOCK * 0.5 - 1.0)
			var wz0: = maxf(wz2 - wing_d * 0.5, block_c.y - BLOCK * 0.5 + 1.0)
			var wz1: = minf(wz2 + wing_d * 0.5, block_c.y + BLOCK * 0.5 - 1.0)
			if wx1 - wx0 > 3.0 and wz1 - wz0 > 3.0:
				wx = (wx0 + wx1) * 0.5
				wz2 = (wz0 + wz1) * 0.5
				wing_w = wx1 - wx0
				wing_d = wz1 - wz0
				var wh: = th * (0.75 if footprint == "L" else 0.6)
				_mass(tex, Vector3(wx, y0, wz2), wing_w, wing_d, wh, col.darkened(0.06))
				_cap(wx, wz2, wing_w, wing_d, y0, wh, col.darkened(0.06), tex)
				_add_collision(Vector3(wx, y0 + wh * 0.5, wz2), Vector3(wing_w, wh, wing_d))

		var nac: = r.randi_range(2, 4)
		for aci in range(nac):
			var aw2: = r.randf_range(1.5, 3.5)
			var ad2: = r.randf_range(1.5, 3.5)
			var ax2: = fcx + r.randf_range( - fw * 0.32, fw * 0.32)
			var az2: = fcz + r.randf_range( - fd * 0.32, fd * 0.32)
			add_box("metal", Vector3(ax2, y0 + th + 0.5, az2), Vector3(aw2, 1.0, ad2), 3.0, true, Color(0.82, 0.84, 0.86))
		y0 += th
		floor_left -= tf


		var sx: = r.randf_range(-1.0, 1.0)
		var sz: = r.randf_range(-1.0, 1.0)
		var nfw: = fw * r.randf_range(0.78, 0.9)
		var nfd: = fd * r.randf_range(0.78, 0.9)
		fcx += sx * (fw - nfw) * 0.5
		fcz += sz * (fd - nfd) * 0.5
		fw = nfw
		fd = nfd

	if district == D_RES:
		_res_base(base, w, d, col, r, block_c)
	else:
		var band_key: = "facade_glass" if district == D_DOWN else "shopfront"
		var shop_h: = 4.2
		add_box(band_key, Vector3(base.x, base.y + shop_h * 0.5, base.z), Vector3(w + 0.5, shop_h, d + 0.5), 6.0, true, col.darkened(0.22))
	_add_collision(Vector3(base.x, base.y + h * 0.5, base.z), Vector3(w, h, d))

	if balconies:
		var fy: = base.y + FLOOR_H * 2.0
		var bcol: = col.darkened(0.12)
		while fy < base.y + h - 1.0:
			add_box("detail", Vector3(base.x, fy, base.z + d * 0.5 + 0.55), Vector3(w * 0.8, 0.14, 1.1), 1.0, true, bcol)
			add_box("detail", Vector3(base.x, fy + 0.45, base.z + d * 0.5 + 1.05), Vector3(w * 0.8, 0.9, 0.08), 1.0, true, bcol)
			fy += FLOOR_H * 2.0

	if awnings:
		var acols: = [Color(0.75, 0.2, 0.16), Color(0.16, 0.4, 0.6), Color(0.9, 0.75, 0.3), Color(0.2, 0.5, 0.3), Color(0.55, 0.3, 0.55), Color(0.85, 0.85, 0.85)]
		var acol: Color = acols[awning_i % acols.size()]
		var ax: = base.x - w * 0.5 + 2.0
		while ax < base.x + w * 0.5 - 2.0:
			add_box("detail", Vector3(ax, base.y + 3.3, base.z + d * 0.5 + 1.0), Vector3(2.8, 0.1, 1.6), 1.0, true, acol)
			add_box("detail", Vector3(ax, base.y + 3.05, base.z + d * 0.5 + 1.75), Vector3(2.8, 0.42, 0.08), 1.0, true, acol.darkened(0.15))
			ax += 3.4

	var n: = r.randi_range(1, 3)
	for i in range(n):
		var aw: = r.randf_range(1.5, 3.2)
		var ad: = r.randf_range(1.5, 3.2)
		var axx: = fcx + r.randf_range( - fw * 0.3, fw * 0.3)
		var azz: = fcz + r.randf_range( - fd * 0.3, fd * 0.3)
		add_box("metal", Vector3(axx, y0 + 0.8, azz), Vector3(aw, 1.6, ad), 3.0, true, Color(0.8, 0.82, 0.85))
	if (district == D_OLD or district == D_RES) and r.randf() < 0.7:
		add_box("detail", Vector3(fcx - fw * 0.25, y0 + 1.1, fcz + fd * 0.2), Vector3(2.2, 2.2, 2.2), 1.0, true, Color(0.7, 0.72, 0.75))
		add_box("detail", Vector3(fcx - fw * 0.25, y0 + 2.4, fcz + fd * 0.2), Vector3(1.6, 0.5, 1.6), 1.0, true, Color(0.62, 0.64, 0.68))
	if landmark:

		add_box("metal", Vector3(fcx, y0 + 6.0, fcz), Vector3(0.7, 12.0, 0.7), 2.0)
		var beacon: = MeshInstance3D.new()
		var bm: = BoxMesh.new()
		bm.size = Vector3(1.2, 1.2, 1.2)
		beacon.mesh = bm
		var em: = StandardMaterial3D.new()
		em.albedo_color = Color(1, 0.15, 0.1)
		em.emission_enabled = true
		em.emission = Color(1, 0.1, 0.08)
		em.emission_energy_multiplier = 2.5
		beacon.material_override = em
		beacon.position = Vector3(fcx, y0 + 12.6, fcz)
		add_child(beacon)
	key_prefix = prev_prefix


func _res_base(base: Vector3, w: float, d: float, col: Color, r: RandomNumberGenerator, block_c: Vector2) -> void :
	# a residential building does not sit on a shopfront skirt: it gets a plain
	# base wall and real entrances on the faces that look at the street
	var gh: = 4.2
	# (the base course itself is drawn by _mass for every building)
	var sides: Array = []
	if base.z - d * 0.5 <= block_c.y:
		sides.append(Vector3(0, 0, -1))
	if base.z + d * 0.5 >= block_c.y:
		sides.append(Vector3(0, 0, 1))
	if base.x - w * 0.5 <= block_c.x:
		sides.append(Vector3(-1, 0, 0))
	if base.x + w * 0.5 >= block_c.x:
		sides.append(Vector3(1, 0, 0))
	for sd in sides:
		var n: Vector3 = sd
		var along_z: = absf(n.z) > 0.5
		var span: float = w if along_z else d
		var depth: float = d if along_z else w
		var count: int = maxi(1, int(span / 9.0))
		for e in range(count):
			var t: float = (float(e) + 0.5) / float(count) - 0.5
			var off: float = t * span * 0.78
			var p: Vector3 = base + n * (depth * 0.5 + 0.36)
			if along_z:
				p.x += off
			else:
				p.z += off
			var door_sz: = Vector3(1.05, 2.25, 0.16) if along_z else Vector3(0.16, 2.25, 1.05)
			var step_sz: = Vector3(1.65, 0.18, 0.62) if along_z else Vector3(0.62, 0.18, 1.65)
			var can_sz: = Vector3(1.85, 0.14, 0.95) if along_z else Vector3(0.95, 0.14, 1.85)
			var plate_sz: = Vector3(0.30, 0.22, 0.07) if along_z else Vector3(0.07, 0.22, 0.30)
			add_box("detail", p + Vector3(0, 1.12, 0), door_sz, 1.0, true, Color(0.30, 0.24, 0.19).darkened(r.randf_range(0.0, 0.15)))
			add_box("detail", p + n * 0.34 + Vector3(0, 0.09, 0), step_sz, 1.0, true, Color(0.66, 0.64, 0.60))
			add_box("detail", p + n * 0.40 + Vector3(0, 2.42, 0), can_sz, 1.0, true, col.darkened(0.28))
			add_box("detail", p + n * 0.06 + Vector3(0, 1.95, 0) + (Vector3(0.78, 0, 0) if along_z else Vector3(0, 0, 0.78)), plate_sz, 1.0, true, Color(0.88, 0.86, 0.78))
			# a ground-floor window either side of the entrance, with a sill
			var win_sz: = Vector3(1.5, 1.35, 0.12) if along_z else Vector3(0.12, 1.35, 1.5)
			var sill_sz: = Vector3(1.66, 0.10, 0.24) if along_z else Vector3(0.24, 0.10, 1.66)
			for ws in [ - 1.0, 1.0]:
				var wp: Vector3 = p + (Vector3(ws * 2.05, 0, 0) if along_z else Vector3(0, 0, ws * 2.05))
				add_box("detail", wp + Vector3(0, 1.72, 0), win_sz, 1.0, true, Color(0.16, 0.18, 0.21))
				add_box("detail", wp + n * 0.06 + Vector3(0, 1.02, 0), sill_sz, 1.0, true, Color(0.74, 0.72, 0.68))

func _mass_details(tex: String, c: Vector3, w: float, d: float, h: float, col: Color) -> void :



	var dark: = col.darkened(0.14)
	var light: = col.lightened(0.08).lerp(Color(0.82, 0.8, 0.76), 0.5)
	var top: = c.y + h

	add_box("paint", Vector3(c.x, top + 0.45, c.z - d * 0.5 + 0.17), Vector3(w, 0.9, 0.34), 2.0, true, light)
	add_box("paint", Vector3(c.x, top + 0.45, c.z + d * 0.5 - 0.17), Vector3(w, 0.9, 0.34), 2.0, true, light)
	add_box("paint", Vector3(c.x - w * 0.5 + 0.17, top + 0.45, c.z), Vector3(0.34, 0.9, d - 0.68), 2.0, true, light)
	add_box("paint", Vector3(c.x + w * 0.5 - 0.17, top + 0.45, c.z), Vector3(0.34, 0.9, d - 0.68), 2.0, true, light)
	var glassy: = tex.begins_with("facade_glass") or tex == "facade_tower"
	if glassy:

		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				add_box("metal", Vector3(c.x + sx * (w * 0.5), c.y + h * 0.5, c.z + sz * (d * 0.5)), Vector3(0.5, h, 0.5), 2.0, true, Color(0.62, 0.64, 0.68))
		return

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box("paint", Vector3(c.x + sx * (w * 0.5), c.y + h * 0.5, c.z + sz * (d * 0.5)), Vector3(0.7, h, 0.7), 2.0, true, light)

	add_box("paint", Vector3(c.x, top - 0.2, c.z), Vector3(w + 0.7, 0.4, d + 0.7), 2.0, true, light)

	var fy: = c.y + 4.2 + FLOOR_H
	var ledges: = 0
	while fy < top - 1.0 and ledges < 8:
		add_box("paint", Vector3(c.x, fy, c.z + d * 0.5 + 0.08), Vector3(w, 0.18, 0.2), 2.0, true, dark)
		add_box("paint", Vector3(c.x, fy, c.z - d * 0.5 - 0.08), Vector3(w, 0.18, 0.2), 2.0, true, dark)
		fy += FLOOR_H * 2.0
		ledges += 1

func _sig(district: String, footprint: String, tiers: int, floors: int, tex: String, pal_i: int, awnings: bool, balconies: bool, awning_i: int) -> String:
	return "%s|%s|%d|%d|%s|%d|%d|%d|%d" % [district, footprint, tiers, floors, tex, pal_i, int(awnings), int(balconies), awning_i]

func _mass(tex: String, c: Vector3, w: float, d: float, h: float, col: Color) -> void :
	var cc: = Vector3(c.x, c.y + h * 0.5, c.z)
	# the wall meets the street through a base course: 4.2 m of its own texture, so
	# the plinth and the doorways stop at the pavement instead of tiling up the wall
	var gh: = 4.2
	if h > gh + 6.0:
		_sides("facade_res1_base", Vector3(c.x, c.y + gh * 0.5, c.z), Vector3(w, gh, d), w / 6.0, gh / 6.0, col.darkened(0.02))
		_sides(tex, Vector3(c.x, c.y + gh + (h - gh) * 0.5, c.z), Vector3(w, h - gh, d), w / (BAY_W * 2.0), (h - gh) / (FLOOR_H * 2.0), col)
	else:
		_sides(tex, cc, Vector3(w, h, d), w / (BAY_W * 2.0), h / (FLOOR_H * 2.0), col)
	_mass_details(tex, c, w, d, h, col)
	_quad("roof", Vector3(cc.x - w * 0.5, cc.y + h * 0.5, cc.z - d * 0.5), Vector3(cc.x + w * 0.5, cc.y + h * 0.5, cc.z - d * 0.5), Vector3(cc.x + w * 0.5, cc.y + h * 0.5, cc.z + d * 0.5), Vector3(cc.x - w * 0.5, cc.y + h * 0.5, cc.z + d * 0.5), Vector3.UP, w / 4.0, d / 4.0, col.lightened(0.12).lerp(Color(0.52, 0.5, 0.47), 0.75))

	var sy: = cc.y + h * 0.5 - 0.03
	_quad("roof", Vector3(sy * 0.0 + cc.x - w * 0.5, sy, cc.z - d * 0.5), Vector3(cc.x - w * 0.5, sy, cc.z + d * 0.5), Vector3(cc.x + w * 0.5, sy, cc.z + d * 0.5), Vector3(cc.x + w * 0.5, sy, cc.z - d * 0.5), Vector3.DOWN, w / 4.0, d / 4.0, Color(0.55, 0.53, 0.5))


func _park() -> void :

	var x0: = road_x(3) + ROAD_W * 0.5
	var x1: = road_x(4) + ROAD_W * 0.5 + BLOCK
	var z0: = x0
	var z1: = x1
	var cx: = (x0 + x1) * 0.5
	var cz: = (z0 + z1) * 0.5
	var size: = x1 - x0
	add_box("grass", Vector3(cx, 0.1, cz), Vector3(size, 0.22, size), 5.0)

	var mid: = cx
	add_box("paving", Vector3(cx, 0.16, mid), Vector3(size, 0.1, 5.0), 3.6)
	add_box("paving", Vector3(mid, 0.16, cz), Vector3(5.0, 0.1, size), 3.6)

	add_box("water", Vector3(cx + 52.0, 0.18, cz + 40.0), Vector3(46.0, 0.1, 30.0), 14.0)
	add_box("paving", Vector3(cx + 52.0, 0.16, cz + 40.0), Vector3(50.0, 0.08, 34.0), 3.6)

	var r: = _block_rng(3, 3, 77)
	for i in range(10):
		var on_x: = r.randf() < 0.5
		var t: = r.randf_range( - size * 0.42, size * 0.42)
		var side: = 4.6 if r.randf() < 0.5 else -4.6
		var bp: = Vector3(mid + t, 0.45, cz + side) if on_x else Vector3(cx + side, 0.45, mid + t)
		var bs: = Vector3(2.2, 0.12, 0.6) if on_x else Vector3(0.6, 0.12, 2.2)
		add_box("detail", bp, bs, 1.0, true, Color(0.4, 0.28, 0.18))
		add_box("detail", bp + Vector3(0, -0.2, 0), Vector3(bs.x * 0.8, 0.3, bs.z * 0.8), 1.0, true, Color(0.3, 0.22, 0.15))

	for i in range(90):
		var px: = cx + r.randf_range( - size * 0.44, size * 0.44)
		var pz: = cz + r.randf_range( - size * 0.44, size * 0.44)
		if absf(px - mid) < 5.5 or absf(pz - mid) < 5.5:
			continue
		if Vector2(px - (cx + 52.0), pz - (cz + 40.0)).length() < 30.0:
			continue
		extra_tree_spots.append(Vector3(px, 0.2, pz))


func _mosque() -> void :
	var cx: = road_x(7) + ROAD_W * 0.5 + BLOCK * 0.5
	var cz: = road_x(7) + ROAD_W * 0.5 + BLOCK * 0.5
	var stone: = Color(0.92, 0.88, 0.78)

	add_box("paving", Vector3(cx, 0.12, cz), Vector3(64.0, 0.14, 64.0), 3.6)

	add_box("detail", Vector3(cx, 4.0, cz - 14.0), Vector3(36.0, 8.0, 20.0), 4.0, false, stone)
	_add_collision(Vector3(cx, 4.0, cz - 14.0), Vector3(36.0, 8.0, 20.0))
	add_box("detail", Vector3(cx, 8.4, cz - 14.0), Vector3(37.0, 0.8, 21.0), 4.0, true, stone.darkened(0.1))

	for i in range(9):
		var ax3: = cx - 16.0 + float(i) * 4.0
		add_box("detail", Vector3(ax3, 2.6, cz - 3.5), Vector3(0.8, 5.2, 0.8), 2.0, false, stone.darkened(0.08))
	add_box("detail", Vector3(cx, 5.7, cz - 3.6), Vector3(34.5, 1.1, 1.1), 2.0, true, stone.darkened(0.18))

	for i in range(6):
		var wx3: = cx - 14.0 + float(i) * 5.6
		add_box("detail", Vector3(wx3, 5.2, cz - 24.05), Vector3(2.4, 2.6, 0.3), 1.0, true, Color(0.18, 0.2, 0.24))

	for i in range(13):
		var cx3: = cx - 18.0 + float(i) * 3.0
		add_box("detail", Vector3(cx3, 9.2, cz - 24.0), Vector3(1.2, 0.8, 0.5), 1.0, true, stone.darkened(0.15))
		add_box("detail", Vector3(cx3, 9.2, cz - 4.1), Vector3(1.2, 0.8, 0.5), 1.0, true, stone.darkened(0.15))

	var dome_y: = 8.8
	for t in range(3):
		var s: = 13.0 - float(t) * 3.4
		add_box("detail", Vector3(cx, dome_y + 1.0, cz - 14.0), Vector3(s, 2.0, s), 3.0, true, Color(0.35, 0.62, 0.5).darkened(0.05 * t))
		dome_y += 2.0
	var cap: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = 3.4
	sm.height = 6.8
	sm.radial_segments = 12
	sm.rings = 6
	cap.mesh = sm
	var dm: = StandardMaterial3D.new()
	dm.albedo_color = Color(0.3, 0.58, 0.46)
	dm.roughness = 0.5
	cap.material_override = dm
	cap.position = Vector3(cx, dome_y + 1.6, cz - 14.0)
	add_child(cap)

	for side in [-1, 1]:
		var mx: = cx + float(side) * 24.0
		var mz: = cz - 14.0

		add_box("detail", Vector3(mx, 1.5, mz), Vector3(4.0, 3.0, 4.0), 2.0, false, stone.darkened(0.06))
		add_box("detail", Vector3(mx, 8.0, mz), Vector3(2.8, 10.0, 2.8), 2.0, false, stone)
		add_box("detail", Vector3(mx, 16.0, mz), Vector3(2.2, 6.0, 2.2), 2.0, false, stone.lightened(0.03))

		add_box("detail", Vector3(mx, 13.2, mz), Vector3(3.6, 0.5, 3.6), 2.0, true, stone.darkened(0.15))
		# the balcony rails run along the edge of the balcony, all four sides. They
		# used to be one thin slab through the balcony's centre line, which stuck
		# out of the tower on both sides and read as a slab jutting out of the
		# minaret rather than as a railing.
		_minaret_rail(mx, mz, 13.8, 3.6, stone)
		add_box("detail", Vector3(mx, 19.2, mz), Vector3(3.0, 0.5, 3.0), 2.0, true, stone.darkened(0.15))
		_minaret_rail(mx, mz, 19.8, 3.0, stone)

		for wi in range(3):
			var wy: = 5.0 + float(wi) * 4.0
			add_box("detail", Vector3(mx, wy, mz - 1.45), Vector3(0.5, 1.4, 0.12), 1.0, true, Color(0.16, 0.18, 0.2))

		add_box("detail", Vector3(mx, 22.0, mz), Vector3(1.6, 5.0, 1.6), 2.0, true, stone)
		add_box("detail", Vector3(mx, 24.8, mz), Vector3(1.3, 0.6, 1.3), 1.0, true, stone.darkened(0.15))
		add_box("detail", Vector3(mx, 25.7, mz), Vector3(1.0, 1.2, 1.0), 1.0, true, Color(0.3, 0.58, 0.46))
		add_box("detail", Vector3(mx, 26.7, mz), Vector3(0.55, 0.9, 0.55), 1.0, true, Color(0.3, 0.58, 0.46))
		add_box("detail", Vector3(mx, 27.4, mz), Vector3(0.16, 0.7, 0.16), 1.0, true, Color(0.85, 0.8, 0.5))
		_add_collision(Vector3(mx, 13.0, mz), Vector3(2.8, 26.0, 2.8))

	var r: = _block_rng(7, 7, 55)
	for i in range(10):
		palm_spots.append(Vector3(cx + r.randf_range(-28.0, 28.0), 0.2, cz + r.randf_range(-2.0, 26.0)))

## A railing round one minaret balcony: four thin panels on the balcony's edges,
## set in from the slab by half their thickness so nothing hangs over the side.
func _minaret_rail(mx: float, mz: float, y: float, span: float, stone: Color) -> void :
	var e: float = span * 0.5 - 0.09
	var rail: = stone.darkened(0.25)
	add_box("detail", Vector3(mx, y, mz - e), Vector3(span, 0.6, 0.18), 1.0, true, rail)
	add_box("detail", Vector3(mx, y, mz + e), Vector3(span, 0.6, 0.18), 1.0, true, rail)
	add_box("detail", Vector3(mx - e, y, mz), Vector3(0.18, 0.6, span), 1.0, true, rail)
	add_box("detail", Vector3(mx + e, y, mz), Vector3(0.18, 0.6, span), 1.0, true, rail)

func _streetlights() -> void :
	var step: = 44.0
	var z: = - half + 30.0
	while z < half - 30.0:
		for k in range(GRID + 1):
			var x: = road_x(k)
			_pole(Vector3(x + ROAD_W * 0.5 + 1.2, 0.0, z), -1)
			_pole(Vector3(x - ROAD_W * 0.5 - 1.2, 0.0, z + step * 0.5), 1)
		z += step
	for k in range(GRID + 1):
		var x: = road_x(k)
		_pole(Vector3(x, 0.0, 0), 0)

## Street furniture along the pavement the player starts on.
func _street_props() -> void :
	var sp: = spawn_point()
	var x: float = sp.x - 4.6
	var g: float = 0.25
	var metal: = Color(0.32, 0.34, 0.36)
	var dark: = Color(0.17, 0.18, 0.19)
	var bz: float = sp.z + 9.0
	add_box("detail", Vector3(x + 0.4, g + 0.41, bz), Vector3(0.54, 0.82, 0.54), 1.0, true, Color(0.16, 0.28, 0.19))
	add_box("detail", Vector3(x + 0.4, g + 0.86, bz), Vector3(0.6, 0.07, 0.6), 1.0, true, dark)
	Blob.register_static(Vector3(x + 0.4, g, bz), 0.6, 0.6)
	for k in range(3):
		var pz: float = sp.z + 16.0 + float(k) * 2.4
		add_box("detail", Vector3(x - 0.9, g + 0.45, pz), Vector3(0.15, 0.9, 0.15), 1.0, true, metal)
		add_box("detail", Vector3(x - 0.9, g + 0.76, pz), Vector3(0.17, 0.1, 0.17), 1.0, true, Color(0.85, 0.84, 0.8))
		Blob.register_static(Vector3(x - 0.9, g, pz), 0.35, 0.35)
	var nz: float = sp.z + 26.0
	add_box("detail", Vector3(x + 0.6, g + 0.46, nz), Vector3(0.62, 0.1, 2.0), 1.0, true, Color(0.42, 0.29, 0.19))
	add_box("detail", Vector3(x + 0.9, g + 0.74, nz), Vector3(0.1, 0.46, 2.0), 1.0, true, Color(0.42, 0.29, 0.19))
	for lz in [-0.8, 0.8]:
		add_box("detail", Vector3(x + 0.6, g + 0.2, nz + lz), Vector3(0.5, 0.4, 0.09), 1.0, true, dark)
	Blob.register_static(Vector3(x + 0.7, g, nz), 0.9, 1.2)
	var sz3: float = sp.z + 38.0
	add_box("detail", Vector3(x - 0.6, g + 1.4, sz3), Vector3(0.09, 2.8, 0.09), 1.0, true, metal)
	add_box("detail", Vector3(x - 0.6, g + 2.45, sz3), Vector3(0.06, 0.5, 0.72), 1.0, true, Color(0.14, 0.3, 0.5))
	Blob.register_static(Vector3(x - 0.6, g, sz3), 0.4, 0.4)

func _shadows() -> void :
	var sh: Node3D = (load("res://scripts/shadows.gd") as GDScript).new()
	sh.name = "Shadows"
	add_child(sh)

## Street lights and trees keep clear of a shopfront. Seven metres was not enough:
## a pole eight metres out still stood between the camera and the frontage and
## read as a grey column down the frame, so the rule covers the whole frontage.
func in_frontage_keepout(v: Vector3) -> bool:
	var pts: Array = [Vector3(78.2, 0.0, -296.0)]
	for r in RESERVED_LOTS:
		var lc: = lot_center(int(r["i"]), int(r["j"]))
		pts.append(Vector3(lc.x - 50.0, 0.0, lc.z))
	for q in pts:
		if Vector2(v.x - (q as Vector3).x, v.z - (q as Vector3).z).length() < 16.0:
			return true
	return false

func _pole(p: Vector3, dir: int) -> void :
	pole_spots.append(p)
	if in_frontage_keepout(p):
		return
	_parking_obstacles.append(p)
	Blob.register_static(p, 0.55, 0.55)
	add_box("metal", Vector3(p.x, 3.4, p.z), Vector3(0.18, 6.8, 0.18), 2.0, true)
	if dir != 0:
		add_box("metal", Vector3(p.x + float(dir) * 0.9, 6.7, p.z), Vector3(1.8, 0.12, 0.12), 2.0, true)
		add_box("metal", Vector3(p.x + float(dir) * 1.7, 6.55, p.z), Vector3(0.7, 0.18, 0.3), 2.0, true)

func _glb_first_mesh(path: String) -> Mesh:
	# the source .glb files were lost with the Dec 6 wipe; the salvaged scenes
	# under models/_scn are the same meshes, so they are tried first and the
	# raw path is only a fallback for anything still shipping its source
	var alt: String = path.get_base_dir() + "/_scn/" + path.get_file().get_basename() + ".scn"
	var scene: PackedScene = null
	if ResourceLoader.exists(alt):
		scene = load(alt)
	if scene == null:
		scene = load(path)
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var m: Mesh = (n as MeshInstance3D).mesh
			inst.free()
			return m
		stack.append_array(n.get_children())
	inst.free()
	return null

func _tree_multimesh(mesh: Mesh, spots: Array, base_scale: float) -> void :
	if mesh == null or spots.is_empty():
		return

	var by_region: = {}
	for p in spots:
		var r: int = _region_of_n(p, 10)
		if not by_region.has(r):
			by_region[r] = []
		by_region[r].append(p)
	for r in by_region.keys():
		var chunk: Array = by_region[r]
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = chunk.size()
		for i in range(chunk.size()):
			var p: Vector3 = chunk[i]
			var sc: float = base_scale * rng.randf_range(0.9, 1.15)
			var b: = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			mm.set_instance_transform(i, Transform3D(b, p))
		var mmi: = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = VIS_TREE
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		for bi in range(chunk.size()):
			var bp: Vector3 = chunk[bi]
			var bsc: float = base_scale * rng.randf_range(0.9, 1.15)
			Blob.register_static(bp, 1.75 * bsc, 1.75 * bsc)
			# trunks near the roads and the plaza get a thin collider so a player
			# cannot walk into the inside of one; the rest of the city keeps none
			var dxr: float = absf(bp.x - roundf(bp.x / PITCH) * PITCH)
			var dzr: float = absf(bp.z - roundf(bp.z / PITCH) * PITCH)
			var near_plaza: bool = Vector2(bp.x, bp.z).length() < 55.0
			if near_plaza or minf(dxr, dzr) < 14.0:
				if tree_body == null:
					tree_body = StaticBody3D.new()
					tree_body.name = "TreeTrunks"
					add_child(tree_body)
				var cs: = CollisionShape3D.new()
				var cyl: = CylinderShape3D.new()
				cyl.radius = 0.42
				cyl.height = 4.2
				cs.shape = cyl
				cs.position = bp + Vector3(0, 2.1, 0)
				tree_body.add_child(cs)
				tree_colliders += 1
		if foliage_mm == null:
			foliage_mm = mmi

## The imported trees are a cone on a stick, which reads as a green triangle in
## the first frame the player ever sees. Build a trunk and overlapping spheres
## instead, combined into one mesh so the multi-instancing still works.
func _combine_parts(parts: Array) -> ArrayMesh :
	var vs: = PackedVector3Array()
	var ns: = PackedVector3Array()
	var cols: = PackedColorArray()
	var idx: = PackedInt32Array()
	for pt in parts:
		var mesh: PrimitiveMesh = pt[0]
		var xf: Transform3D = pt[1]
		var col: Color = pt[2]
		var a: Array = mesh.surface_get_arrays(0)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var pi: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base: int = vs.size()
		for k in pv.size():
			vs.append(xf * pv[k])
			ns.append((xf.basis * pn[k]).normalized())
			cols.append(col)
		if pi.size() == 0:
			for k in pv.size():
				idx.append(base + k)
		else:
			for k in pi.size():
				idx.append(base + pi[k])
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cols
	if idx.size() > 0:
		arr[Mesh.ARRAY_INDEX] = idx
	var m: = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	m.surface_set_material(0, mat)
	return m

func _gen_tree(h: float, spread: float, leaf: Color, leaf2: Color) -> ArrayMesh :
	var parts: Array = []
	var trunk: = CylinderMesh.new()
	trunk.top_radius = 0.035 * h
	trunk.bottom_radius = 0.055 * h
	trunk.height = h * 0.62
	trunk.radial_segments = 6
	parts.append([trunk, Transform3D(Basis(), Vector3(0, h * 0.31, 0)), Color(0.29, 0.2, 0.13)])
	var blobs: = [[Vector3(0.0, h * 0.68, 0.0), 0.55], [Vector3(0.30 * spread, h * 0.60, 0.12 * spread), 0.42], [Vector3(-0.28 * spread, h * 0.74, -0.16 * spread), 0.38], [Vector3(0.05 * spread, h * 0.84, 0.04 * spread), 0.28]]
	var cols: = [leaf, leaf2, leaf, leaf2]
	for j in blobs.size():
		var sp: = SphereMesh.new()
		sp.radius = float(blobs[j][1]) * spread
		sp.height = float(blobs[j][1]) * spread * 2.0
		sp.radial_segments = 9
		sp.rings = 6
		parts.append([sp, Transform3D(Basis(), blobs[j][0]), cols[j]])
	return _combine_parts(parts)

func _recolor_tree(mesh: Mesh, leaf: Color) -> Mesh:

	if mesh == null:
		return null
	var m: Mesh = mesh.duplicate() as Mesh
	for si in range(m.get_surface_count()):
		var mat: = m.surface_get_material(si)
		var nm: String = mat.resource_name if mat != null else ""
		var nmat: = StandardMaterial3D.new()
		nmat.roughness = 0.92
		nmat.albedo_color = Color(0.29, 0.2, 0.13) if nm.begins_with("wood") else leaf
		m.surface_set_material(si, nmat)
	return m

func lot_center(i: int, j: int) -> Vector3:
	return Vector3(road_x(i) + ROAD_W * 0.5 + BLOCK * 0.5, 0.0, road_x(j) + ROAD_W * 0.5 + BLOCK * 0.5)

func lot_of(who: String) -> Dictionary:
	for r in RESERVED_LOTS:
		if String(r["who"]) == who:
			return r
	return {}

func is_reserved_lot(i: int, j: int) -> bool:
	for r in RESERVED_LOTS:
		if int(r["i"]) == i and int(r["j"]) == j:
			return true
	return false

## A reserved lot has to stay clear: a tree planted inside a hall or on its
## forecourt reads as a bug, and one from the neighbouring block landed in the hall.
func in_showroom_site(p: Vector3) -> bool:
	for r in RESERVED_LOTS:
		var c: = lot_center(int(r["i"]), int(r["j"]))
		if absf(p.x - c.x) < 40.0 and absf(p.z - c.z) < 40.0:
			return true
	return false

func _trees() -> void :
	var leaf_mesh: Mesh = _gen_tree(6.2, 3.1, Color(0.15, 0.33, 0.11), Color(0.21, 0.41, 0.15))
	var fat_mesh: Mesh = _gen_tree(7.4, 3.9, Color(0.19, 0.38, 0.13), Color(0.25, 0.46, 0.17))
	var palm_mesh: Mesh = _recolor_tree(_glb_first_mesh("res://assets/models/tree_palmTall.glb"), Color(0.24, 0.45, 0.14))
	var spots: Array = []
	for i in range(GRID):
		for j in range(GRID):
			var dn: = district_of(i, j)
			if dn == D_PARK or dn == D_OLD:
				continue
			if rng.randf() < 0.45:
				continue
			var cx: = road_x(i) + ROAD_W * 0.5 + BLOCK * 0.5
			var cz: = road_x(j) + ROAD_W * 0.5 + BLOCK * 0.5
			var edge: = BLOCK * 0.5 + 1.4
			for t in range(2):
				spots.append(Vector3(cx + rng.randf_range( - edge, edge), 0.12, cz + (edge if t == 0 else - edge)))
				spots.append(Vector3(cx + (edge if t == 0 else - edge), 0.12, cz + rng.randf_range( - edge, edge)))
	spots.append_array(extra_tree_spots)

	var sp: = spawn_point()
	var clear: Array = []
	for sv in spots:
		var d2: = Vector2((sv as Vector3).x - sp.x, (sv as Vector3).z - sp.z).length()
		if d2 > 16.0 and not in_showroom_site(sv as Vector3) and not in_frontage_keepout(sv as Vector3):
			clear.append(sv)
	spots = clear
	_parking_obstacles.append_array(spots)
	_parking_obstacles.append_array(palm_spots)

	var spots_a: Array = []
	var spots_b: Array = []
	for i in range(spots.size()):
		if i % 3 == 2:
			spots_b.append(spots[i])
		else:
			spots_a.append(spots[i])
	_tree_multimesh(leaf_mesh, spots_a, 1.0)
	_tree_multimesh(fat_mesh, spots_b, 1.0)
	_tree_multimesh(palm_mesh, palm_spots, 4.0)


func _parking_point(cx: float, cz: float, side: int, depth: float, t: float, y: float) -> Vector3:
	var sg: float = 1.0 if side % 2 == 0 else -1.0
	return Vector3(cx + t, y, cz + sg * depth) if side < 2 else Vector3(cx + sg * depth, y, cz + t)

func _parking_size(side: int, span: float, depth: float, h: float) -> Vector3:
	return Vector3(span, h, depth) if side < 2 else Vector3(depth, h, span)

func _sidewalks() -> void:
	var outer: float = BLOCK * 0.5 + SIDEWALK_W
	var inner: float = outer - PARK_BAY_DEPTH
	for i in range(GRID):
		for j in range(GRID):
			var c: Vector3 = lot_center(i, j)
			var core: Vector3 = Vector3(inner * 2.0, 0.24, inner * 2.0)
			var key: Vector2i = Vector2i(i, j)
			if not parking_bays.has(key):
				core = Vector3(outer * 2.0, 0.24, outer * 2.0)
			var base: Vector3 = c + Vector3(0.0, 0.06, 0.0)
			add_box("sidewalk", base, core, 1.6)
			_add_collision(base, core)
			if not parking_bays.has(key):
				continue
			for side in range(4):
				var extent: float = outer if side < 2 else inner
				var row: Array = parking_bays[key].get(side, [])
				row.sort_custom(func(a, b): return a.x < b.x)
				var cursor: float = -extent
				for bay in row:
					_sidewalk_band(c, side, cursor, bay.x)
					cursor = bay.y
				_sidewalk_band(c, side, cursor, extent)

func _sidewalk_band(c: Vector3, side: int, start: float, end: float) -> void:
	if end - start < 0.05:
		return
	var pos: Vector3 = _parking_point(c.x, c.z, side, PARK_BAY_X, (start + end) * 0.5, 0.06)
	var size: Vector3 = _parking_size(side, end - start, PARK_BAY_DEPTH, 0.24)
	add_box("sidewalk", pos, size, 1.6)
	_add_collision(pos, size)

func _parking_clear(pos: Vector3, side: int, half_span: float) -> bool:
	# The bay cuts into the curb strip. Keep an unobstructed walk behind it.
	var back: Vector3 = pos
	var inward: float = (PARK_BAY_DEPTH + 1.8) * 0.5 * (-1.0 if side % 2 == 0 else 1.0)
	if side < 2:
		back.z += inward
	else:
		back.x += inward
	var path_size: Vector2 = Vector2(half_span * 2.0 + 0.5, 1.8) if side < 2 else Vector2(1.8, half_span * 2.0 + 0.5)
	var walking_strip: Rect2 = Rect2(Vector2(back.x, back.z) - path_size * 0.5, path_size)
	for wall in _parking_walls:
		if walking_strip.intersects(wall):
			return false
	var pocket_size: Vector2 = Vector2(half_span * 2.0, PARK_BAY_DEPTH) if side < 2 else Vector2(PARK_BAY_DEPTH, half_span * 2.0)
	var pocket: Rect2 = Rect2(Vector2(pos.x, pos.z) - pocket_size * 0.5, pocket_size)
	var clear_area: Rect2 = pocket.merge(walking_strip).grow(0.48)
	for item in _parking_obstacles:
		var obstacle: Vector3 = item
		if clear_area.has_point(Vector2(obstacle.x, obstacle.z)):
			return false
	return true

func _mark_bay(cx: float, cz: float, side: int, t: float, length: float) -> void:
	var ground: Vector3 = _parking_point(cx, cz, side, PARK_BAY_X, t, 0.001)
	var size: Vector3 = _parking_size(side, length, PARK_BAY_DEPTH, 0.09)
	add_box("asphalt", ground, size, 6.0, true)
	_add_collision(ground, size)
	var mark: Color = Color(0.81, 0.81, 0.71)
	for sign_t in [-1.0, 1.0]:
		add_box("paint", _parking_point(cx, cz, side, PARK_BAY_X, t + sign_t * (length * 0.5 - 0.15), 0.071), _parking_size(side, 0.09, PARK_BAY_DEPTH - 0.26, 0.008), 1.0, true, mark)
	add_box("paint", _parking_point(cx, cz, side, PARK_BAY_X + PARK_BAY_DEPTH * 0.5 - 0.15, t, 0.071), _parking_size(side, length - 0.24, 0.09, 0.008), 1.0, true, mark)

func _parked_cars() -> void :
	# Collect building footprints from the real box colliders, including wings.
	for node in coll.get_children():
		var cs: CollisionShape3D = node
		var box: BoxShape3D = cs.shape as BoxShape3D
		if box != null and box.size.y > 1.0:
			var width: Vector2 = Vector2(box.size.x, box.size.z)
			_parking_walls.append(Rect2(Vector2(cs.position.x, cs.position.z) - width * 0.5, width))
	var pools: = {
		D_OLD: ["estate-car", "delivery-van"], 
		D_RES: ["family-sedan", "family-minivan", "estate-car"], 
		D_DOWN: ["supercar_v2", "police-car_v1", "family-sedan", "city-taxi"], 
		D_COM: ["delivery-van", "ambulance", "city-bus"], 
	}
	var by_model: = {}
	var bodies: Array = []
	for i in range(GRID):
		for j in range(GRID):
			var dn: = district_of(i, j)
			if not pools.has(dn):
				continue
			var pool: Array = pools[dn]
			var cx: = road_x(i) + ROAD_W * 0.5 + BLOCK * 0.5
			var cz: = road_x(j) + ROAD_W * 0.5 + BLOCK * 0.5
			var count: = 2 + rng.randi_range(0, 2)
			for k in range(count):
				var model_name: String = pool[rng.randi() % pool.size()]
				var side: = rng.randi() % 4
				var t: float = rng.randf_range(-32.0, 32.0)
				if is_reserved_lot(i, j):
					continue
				var parked_mesh: Mesh = _vehicle_mesh(model_name)
				if parked_mesh == null:
					continue
				var bounds: AABB = parked_mesh.get_aabb()
				var length: float = maxf(6.2, bounds.size.z + 1.4)
				var key: Vector2i = Vector2i(i, j)
				var block: Dictionary = parking_bays.get(key, {})
				var row: Array = block.get(side, [])
				var chosen: bool = false
				for shift in [0.0, -13.0, 13.0, -26.0, 26.0]:
					var probe: float = clampf(t + shift, -34.0, 34.0)
					var ends: Vector2 = Vector2(probe - length * 0.5, probe + length * 0.5)
					var overlap: bool = false
					for prev in row:
						if ends.x < prev.y + 1.0 and ends.y > prev.x - 1.0:
							overlap = true
							break
					if overlap or not _parking_clear(_parking_point(cx, cz, side, PARK_BAY_X, probe, 0.0), side, length * 0.5):
						continue
					row.append(ends)
					block[side] = row
					parking_bays[key] = block
					t = probe
					chosen = true
					break
				if not chosen:
					continue
				var pos: Vector3 = _parking_point(cx, cz, side, PARK_BAY_X, t, 0.046)
				var yaw: float = [PI * 0.5, -PI * 0.5, 0.0, PI][side]
				var basis: Basis = Basis(Vector3.UP, yaw)
				var mid: Vector3 = bounds.get_center()
				var model_origin: Vector3 = pos - basis * Vector3(mid.x, 0.0, mid.z)
				var rkey: String = "%s@%d" % [model_name, _region_of(pos)]
				if not by_model.has(rkey):
					by_model[rkey] = []
				# one record per car, filled with its MultiMesh and instance when the
				# group is drawn, so the car he walks up to can be found and taken
				# a bus is scenery, not a car he can take: its glass is part of the
				# body mesh, so from the driver's seat there is no view out, and the
				# game's wheels cannot be moved to its axles once the physics has
				# them. Anything over seven metres stays where it is parked.
				var rec: Dictionary = {"tr": Transform3D(basis, model_origin), "model": model_name, "pos": pos, "yaw": yaw, "mm": null, "idx": - 1, "taken": false, "cs": null, "enterable": bounds.size.z <= 7.0}
				by_model[rkey].append(rec)
				parked_table.append(rec)
				bodies.append([pos + Vector3(0, bounds.size.y * 0.5, 0), yaw, _region_of(pos), bounds.size, rec])
				Blob.register_static(pos, bounds.size.z * 0.5, bounds.size.x * 0.5, yaw)
				_mark_bay(cx, cz, side, t, length)
				parked_count += 1
				parking_min_lane_clearance = minf(parking_min_lane_clearance, PITCH * 0.5 - PARK_BAY_X - bounds.size.x * 0.5 - 4.0)
	_parking_walls.clear()
	_parking_obstacles.clear()
	print("PARKBAYS cars=", parked_count, " blocks=", parking_bays.size(), " min_to_lane_center=", parking_min_lane_clearance)
	for rkey in by_model.keys():
		var model: String = String(rkey).split("@")[0]
		var mesh: Mesh = _vehicle_mesh(model)
		if mesh == null:
			continue

		var ground_y: = - mesh.get_aabb().position.y
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var arr: Array = by_model[rkey]
		mm.instance_count = arr.size()
		for k in range(arr.size()):
			var ent: Dictionary = arr[k]
			var tr: Transform3D = ent["tr"]
			mm.set_instance_transform(k, Transform3D(tr.basis, tr.origin + Vector3(0, ground_y, 0)))
			ent["mm"] = mm
			ent["idx"] = k
		var mmi: = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = VIS_PARKED
		mmi.visibility_range_end_margin = 25.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)

	var region_bodies: = {}
	for b in bodies:
		var pos: Vector3 = b[0]
		var yaw: float = b[1]
		var r: int = b[2]
		if not region_bodies.has(r):
			var sb: = StaticBody3D.new()
			sb.name = "ParkedColliders_%d" % r
			add_child(sb)
			region_bodies[r] = sb
		var cs: = CollisionShape3D.new()
		var bs: = BoxShape3D.new()
		bs.size = b[3]
		cs.shape = bs
		cs.position = pos
		cs.rotation.y = yaw
		(region_bodies[r] as StaticBody3D).add_child(cs)
		# one collider per car, kept with the car so stealing it clears its bay
		var rec: Dictionary = b[4]
		rec["cs"] = cs

## Traffic signals at every crossing. The masts are ordinary city geometry, so
## they merge into the city mesh and cost nothing; the lamps are one MultiMesh
## whose instance colours are rewritten when the phase changes, so every signal
## in the city is a single draw call.
var signal_lamps: Array = []
var _signal_mm: MultiMesh = null
var _signal_tick: int = - 1

func _signals() -> void :
	var h: float = ROAD_W * 0.5
	# A head is a dark housing with three lenses in it, one per aspect, and it
	# faces the traffic that has to obey it. The four heads of a crossing sit on
	# two opposite corners, one pair per corner: on one corner the two heads read
	# as a single broken light, and the driver has to be able to tell which light
	# belongs to his road.
	var lens_mesh: = BoxMesh.new()
	lens_mesh.size = Vector3(0.28, 0.28, 0.28)
	var lens_mat: = StandardMaterial3D.new()
	# unshaded: a lamp is a light source, not a surface the sun shades
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.vertex_color_use_as_albedo = true
	lens_mesh.material = lens_mat
	var reach: float = h + 1.2
	for i in range(GRID + 1):
		for j in range(GRID + 1):
			if not Signals.signalised(i, j):
				continue
			var cx: float = road_x(i)
			var cz: float = road_x(j)
			for s in [- 1.0, 1.0]:
				var pole: Vector3 = Vector3(cx - s * reach, 0.0, cz - s * reach)
				add_box("metal", pole + Vector3(0.0, 2.6, 0.0), Vector3(0.16, 5.2, 0.16), 2.0, true)
				# arm along x, hung over the z road
				add_box("metal", Vector3(pole.x + s * reach * 0.5, 5.0, pole.z), Vector3(reach, 0.12, 0.12), 2.0, true)
				# arm along z, hung over the x road
				add_box("metal", Vector3(pole.x, 5.0, pole.z + s * reach * 0.5), Vector3(0.12, 0.12, reach), 2.0, true)
				# axis 0 runs along x: its head hangs over that road, at this corner,
				# facing the traffic that comes at it from this side
				_head(Vector3(pole.x, 4.42, cz), 0, s, i, j)
				# axis 1 runs along z
				_head(Vector3(cx, 4.42, pole.z), 1, s, i, j)
	_signal_mm = MultiMesh.new()
	_signal_mm.transform_format = MultiMesh.TRANSFORM_3D
	_signal_mm.use_colors = true
	_signal_mm.mesh = lens_mesh
	_signal_mm.instance_count = signal_lamps.size()
	for k in range(signal_lamps.size()):
		_signal_mm.set_instance_transform(k, Transform3D(Basis(), signal_lamps[k]["pos"] as Vector3))
		_signal_mm.set_instance_color(k, Signals.dark(Signals.RED))
	var mmi: = MultiMeshInstance3D.new()
	mmi.name = "TrafficSignals"
	mmi.multimesh = _signal_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_update_signals()

## One head: housing plus its three lenses. `back` is which way the lenses look
## (0 = the -x / -z face, 1 = the +x / +z face). axis 0 heads face along z.
func _head(at: Vector3, axis: int, back: float, ix: int, iz: int) -> void :
	var facing: Vector3 = Vector3(1.0, 0.0, 0.0) if axis == 0 else Vector3(0.0, 0.0, 1.0)
	if back < 0.5:
		facing = - facing
	add_box("detail", at, Vector3(0.42, 1.10, 0.42), 2.0, true, Color(0.11, 0.11, 0.12))
	# red on top, amber, then green, the way a vertical head reads
	for lens in range(3):
		var y: float = at.y + 0.34 - float(lens) * 0.34
		var pos: Vector3 = Vector3(at.x, y, at.z) + facing * 0.19
		signal_lamps.append({"pos": pos, "axis": axis, "ix": ix, "iz": iz, "lens": lens})

## Rewrites the lens colours. Twice a second is enough: the fastest change in
## the cycle is a three second amber.
func _update_signals() -> void :
	if _signal_mm == null or signal_lamps.is_empty():
		return
	var t: float = Signals.now()
	for k in range(signal_lamps.size()):
		var l: Dictionary = signal_lamps[k]
		var lit: int = Signals.state(int(l["ix"]), int(l["iz"]), int(l["axis"]), t)
		var lens: int = int(l["lens"])
		_signal_mm.set_instance_color(k, Signals.colour(lens) if lens == lit else Signals.dark(lens))

func _commit() -> void :

	var no_shadow: = ["asphalt", "sidewalk", "paint", "water", "detail", "grass", "paving", "metal"]

	var small: = ["detail", "paint", "metal"]
	for ckey in st.keys():
		var tool: SurfaceTool = st[ckey]
		var mesh: ArrayMesh = tool.commit()
		if mesh == null:
			continue
		var raw: String = String(ckey)
		var grp: = ""
		if raw.contains("|"):
			var parts: = raw.split("|")
			grp = parts[0]
			raw = parts[1]
		var key: String = raw.split("@")[0]
		var mi: = MeshInstance3D.new()
		mi.name = "M_" + raw
		mi.mesh = mesh
		mi.material_override = mats[key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in no_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# NOTE: every merged mesh sits at the world origin, so a visibility range here
		# is measured from 0,0,0 and culls by how far the camera is from the origin.
		if key in small:
			mi.set_meta("small_key", true)
		if grp != "":
			if not lod_groups.has(grp):
				var gn: = Node3D.new()
				gn.name = "Far_" + grp
				add_child(gn)
				lod_groups[grp] = gn
				lod_shown[grp] = false
			(lod_groups[grp] as Node3D).add_child(mi)
		else:
			add_child(mi)


func paint_map(img: Image, tex_size: int) -> void :
	# light cartographic bake: one land colour everywhere, districts only hinted,
	# roads with a real hierarchy, and the real footprint of every building the
	# city made, at the position and size it actually has
	var ppm: = float(tex_size) / map_span()
	var org: = map_origin()
	var land: = Color("#CBC2AE")
	# 0.18 sat too close to the land tone and the blocks dissolved at corner
	# scale; 0.34 keeps the footprints readable without turning into zoning
	var mass: = land.darkened(0.34)
	var road: = Color("#FFFFFF")
	var casing: = Color("#CFC8B8")
	var water: = Color("#7FC4E8")
	var wedge: = Color("#5AA6CC")
	var park: = Color("#8FCB7A")
	var bound: = Color("#9C9484")
	var cols: = {
		D_RES: Color("#E4C49A"), 
		D_DOWN: Color("#6E86A8"), 
		D_OLD: Color("#C98F6A"), 
		D_COM: Color("#9DB6C9"), 
		D_PARK: park, 
		D_PLAZA: Color("#B9B2A4"), 
	}
	img.fill(land)

	var rx0: = int(( - half - RIVER_W - 2.0 + org.x) * ppm)
	var rx1: = int(( - half - 2.0 + org.x) * ppm)
	var coast: = maxi(1, int(1.4 * ppm))

	var bw: = int(BLOCK * ppm)
	for i in range(GRID):
		for j in range(GRID):
			var dn: String = district_of(i, j)
			var bx0: = int((road_x(i) + ROAD_W * 0.5 + org.x) * ppm)
			var bz0: = int((road_x(j) + ROAD_W * 0.5 + org.y) * ppm)
			var tint: = 0.55 if dn == D_PARK else 0.12
			img.fill_rect(Rect2i(bx0, bz0, bw, bw), land.lerp(cols[dn], tint))

	# built mass: the real footprint of every building the city made
	for f in map_footprints:
		var fr: Rect2 = f["r"]
		if not cols.has(String(f["d"])):
			continue
		var fx: = int((fr.position.x + org.x) * ppm)
		var fz: = int((fr.position.y + org.y) * ppm)
		# the built mass has to sit well clear of the land at corner scale, so it
		# is a real mid tone with its own edge, not a faint wash of the block tint
		var dm: = land.lerp(cols[String(f["d"])], 0.22).darkened(0.42)
		var fw: = maxi(2, int(fr.size.x * ppm))
		var fh: = maxi(2, int(fr.size.y * ppm))
		img.fill_rect(Rect2i(fx, fz, fw, fh), dm)
		var ec: = dm.darkened(0.18)
		img.fill_rect(Rect2i(fx, fz, fw, 1), ec)
		img.fill_rect(Rect2i(fx, fz + fh - 1, fw, 1), ec)
		img.fill_rect(Rect2i(fx, fz, 1, fh), ec)
		img.fill_rect(Rect2i(fx + fw - 1, fz, 1, fh), ec)

	# The map draws the buildings the city actually made and nothing else.
	# An earlier pass chopped every block with two jittered alleys and a
	# courtyard so a block would read as a dozen small buildings. Those gaps
	# were invented: they cut through real buildings and gave a commercial
	# block holding one 60 m shop the same lattice as an old-town block with
	# ten. A map that shows a street the player cannot walk down is worse than
	# a map with fewer details.

	# roads: two avenues and the two outer roads are visibly wider than the rest
	for k in range(GRID + 1):
		var w_m: = 14.0
		if k == 1 or k == 5:
			w_m = 30.0
		elif k == 0 or k == GRID:
			w_m = 22.0
		var rw: = maxi(2, int(w_m * ppm))
		var cw: = rw + maxi(2, int(2.6 * ppm))
		var c0: = int((road_x(k) + org.x) * ppm - cw * 0.5)
		img.fill_rect(Rect2i(c0, 0, cw, tex_size), casing)
		c0 = int((road_x(k) + org.y) * ppm - cw * 0.5)
		img.fill_rect(Rect2i(0, c0, tex_size, cw), casing)
	for k in range(GRID + 1):
		var w_m2: = 14.0
		if k == 1 or k == 5:
			w_m2 = 30.0
		elif k == 0 or k == GRID:
			w_m2 = 22.0
		var rw2: = maxi(2, int(w_m2 * ppm))
		var c1: = int((road_x(k) + org.x) * ppm - rw2 * 0.5)
		img.fill_rect(Rect2i(c1, 0, rw2, tex_size), road)
		c1 = int((road_x(k) + org.y) * ppm - rw2 * 0.5)
		img.fill_rect(Rect2i(0, c1, tex_size, rw2), road)

	# district boundaries last, so the road casing cannot eat them: a soft line
	# only where the district actually changes
	var blw: = maxi(3, int(4.0 * ppm))
	for i in range(GRID):
		for j in range(GRID):
			var d0: String = district_of(i, j)
			var bx2: = int((road_x(i) + ROAD_W * 0.5 + org.x) * ppm)
			var bz2: = int((road_x(j) + ROAD_W * 0.5 + org.y) * ppm)
			if i + 1 < GRID and district_of(i + 1, j) != d0:
				img.fill_rect(Rect2i(bx2 + bw - blw, bz2, blw, bw), bound)
			if j + 1 < GRID and district_of(i, j + 1) != d0:
				img.fill_rect(Rect2i(bx2, bz2 + bw - blw, bw, blw), bound)
	# There is no river in the world any more (the west strip is a column of real
	# city blocks since Dec 15), so the map must not paint one. It used to fill a
	# 150 m blue band down the whole bake, which showed a river that does not exist
	# and hid the blocks that are actually there.


# --- near-ring LOD: kit buildings inside LOD_NEAR, the box version outside ---------
var _lod_last: Vector3 = Vector3(1.0e9, 0.0, 0.0)

## True when he has moved far enough for the ring to be worth re-testing.
func _lod_moved(p: Vector3) -> bool:
	if Vector2(_lod_last.x - p.x, _lod_last.z - p.z).length_squared() > 2.25:
		_lod_last = p
		return true
	return false

func _process(_dt: float) -> void :
	var _pc0: int = PerfClock.begin()
	# the signals run on their own clock whether or not the LOD work is active
	var tick: int = int(Signals.now() * 2.0)
	if tick != _signal_tick:
		_signal_tick = tick
		_update_signals()
	if lod_player == null or not lod_enabled:
		PerfClock.add("city", _pc0)
		return
	var p: Vector3 = lod_player.global_position
	# the ring only changes when he moves. Re-evaluating every block every frame
	# cost the same whether he was driving or standing still, which is why the
	# city read as a constant 11 ms. One and a half metres of movement is well
	# under the LOD_NEAR and LOD_FAR margins, so nothing flips late.
	if _lod_moved(p):
		for grp in lod_groups.keys():
			var cen: Vector3 = lod_centres.get(grp, Vector3.ZERO)
			var d: = Vector2(cen.x - p.x, cen.z - p.z).length()
			var shown: bool = lod_shown.get(grp, false)
			if not shown and d < LOD_NEAR:
				_kit_request(grp)
			elif shown and d > LOD_FAR:
				lod_shown[grp] = false
				# the coarse kit version carries the window rows, the shopfronts, the
				# cornice and the parapet in its vertex colours, so it is what stands in
				# for the block outside the ring. The plain box is only a fallback for a
				# group that never got a coarse build - showing it over the coarse one is
				# what turned every mid-distance block into a blank slab.
				if lod_coarse.has(grp):
					(lod_coarse[grp] as Node3D).visible = true
				else:
					(lod_groups[grp] as Node3D).visible = true
				# Do not free the kit on the way out: driving back and forth over the
				# same line rebuilt every block, and a rebuild is a stutter. Hide it and
				# keep the last few in a cache, so a route driven twice does not pay for
				# the geometry twice. Bounded, so a long drive does not keep the city.
				if lod_kit.get(grp) != null:
					var kn_old: Node3D = lod_kit[grp]
					lod_kit.erase(grp)
					kn_old.visible = false
					_kit_cache.append([grp, kn_old])
					while _kit_cache.size() > KIT_CACHE_MAX:
						var ev: Array = _kit_cache.pop_front()
						(ev[1] as Node3D).queue_free()
	_pump_kit()
	PerfClock.add("city", _pc0)

## Build the far version of every near-ring block once, at load: the same kit
## buildings with their windows, cornice and parapet dropped, so what stands in
## for a block at 80 m is the same shape as what replaces it at 79 m.
func build_coarse_far() -> void :
	if not lod_use_coarse:
		return
	if kit_src == null:
		kit_src = KitScript.new()
		add_child(kit_src)
		kit_src._make_mats()
		kit_src.prewarm_pieces()
	var t0: = Time.get_ticks_msec()
	for grp in lod_groups.keys():
		var specs: Array = lod_specs.get(grp, [])
		if specs.is_empty():
			continue
		var cn: = Node3D.new()
		cn.name = "FarCoarse_" + String(grp)
		add_child(cn)
		# every building in the group merges into one surface, so the far version
		# costs one draw call per group instead of one per material per building
		var tool: = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var built: int = 0
		for sp in specs:
			var meshes: Array = kit_src.build_meshes(float(sp["w"]), float(sp["d"]), int(sp["f"]), int(sp["c"].x * 7.0 + sp["c"].z * 13.0), bool(String(sp["dist"]) != "res"), String(sp["dist"]), true)
			var m: Mesh = meshes[0] if meshes.size() > 0 else null
			if m == null:
				continue
			# append_from copies the surface in engine code; the old per-vertex
			# loop did the same work in GDScript and cost 372 ms of the load
			var pos: Vector3 = sp["c"]
			tool.append_from(m, 0, Transform3D(Basis(), pos))
			built += 1
		if built > 0:
			var mi: = MeshInstance3D.new()
			mi.mesh = tool.commit()
			mi.material_override = kit_src.mats[0]
			cn.add_child(mi)
		lod_coarse[grp] = cn
		(lod_groups[grp] as Node3D).visible = false
	print("COARSE groups=", lod_coarse.size(), " ms=", Time.get_ticks_msec() - t0)

func _kit_request(grp: String) -> void :
	if lod_queue.has(grp) or lod_shown.get(grp, false):
		return
	# a cached kit for this block can simply come back: no rebuild, no hitch
	for i in range(_kit_cache.size()):
		if String(_kit_cache[i][0]) == grp:
			var kn_c: Node3D = _kit_cache[i][1]
			_kit_cache.remove_at(i)
			kn_c.visible = true
			lod_kit[grp] = kn_c
			lod_shown[grp] = true
			if lod_coarse.has(grp):
				(lod_coarse[grp] as Node3D).visible = false
			if lod_groups.has(grp):
				(lod_groups[grp] as Node3D).visible = false
			return
	lod_queue[grp] = (lod_specs.get(grp, []) as Array).duplicate()
	if lod_kit.get(grp) == null:
		if kit_src == null:
			kit_src = KitScript.new()
			add_child(kit_src)
			# materials and every kit piece are prepared once on the main thread;
			# after this the worker only builds geometry
			kit_src._make_mats()
			kit_src.prewarm_pieces()
		var kn: = Node3D.new()
		kn.name = "Kit_" + grp
		add_child(kn)
		lod_kit[grp] = kn

# Building one kit building took 20 to 82 ms of main-thread GDScript, which is the
# stutter felt while driving. The geometry now runs on a worker thread; only the
# node wrapping and add_child happen on this thread.
var serial_kit: = false       # build on the main thread, for A/B measurement
var _kit_tasks: Array = []      # {grp, spec, tid, box}
var _kit_pending: = {}          # grp -> specs still building

## Time the main-thread part only: with the geometry on a worker this should be
## microseconds, where a serial build spent 20-165 ms per building.
var kit_pump_us_max: = 0
var kit_adds_skipped: = 0

func _pump_kit() -> void :
	var t_pump: = Time.get_ticks_usec()
	_pump_kit_inner()
	var used: = Time.get_ticks_usec() - t_pump
	if used > kit_pump_us_max:
		kit_pump_us_max = used
		if OS.has_environment("KIT_TIME") and used > 2000:
			print("KITPUMPMAIN us=", used)

## How long the main thread may spend turning finished worker geometry into nodes
## in one frame. Each block costs node creation and add_child, and doing every
## finished task in a single frame is a stutter when several land together.
var add_budget_us: int = 4000

func _pump_kit_inner() -> void :
	var t_budget: = Time.get_ticks_usec()
	for t in _kit_tasks.duplicate():
		if not WorkerThreadPool.is_task_completed(int(t["tid"])):
			continue
		# the budget used to be tested only before the next task, so a single task
		# could run past it with nothing to stop it. Test after each one as well:
		# whatever is left stays in _kit_tasks and lands next frame, and a group is
		# only marked shown once its last piece is in, so an interrupted frame can
		# never leave a block half dressed.
		if add_budget_us > 0 and Time.get_ticks_usec() - t_budget > add_budget_us:
			break
		WorkerThreadPool.wait_for_task_completion(int(t["tid"]))
		_kit_tasks.erase(t)
		var grp_done: = String(t["grp"])
		_kit_pending[grp_done] = maxi(0, int(_kit_pending.get(grp_done, 1)) - 1)
		var box: Dictionary = t["box"]
		var sp_done: Dictionary = t["spec"]
		var nodes: Array = kit_src.nodes_from(box["meshes"])
		if lod_kit.get(grp_done) != null:
			var kn_done: Node3D = lod_kit[grp_done]
			for n in nodes:
				if n == null:
					continue
				n.position = sp_done["c"]
				kn_done.add_child(n)
	for grp in lod_queue.keys():
		var q: Array = lod_queue[grp]
		if q.is_empty() and int(_kit_pending.get(grp, 0)) == 0:
			lod_queue.erase(grp)
			lod_shown[grp] = true
			if lod_groups.has(grp):
				(lod_groups[grp] as Node3D).visible = false
			if lod_coarse.has(grp):
				(lod_coarse[grp] as Node3D).visible = false
			if lod_kit.get(grp) != null:
				(lod_kit[grp] as Node3D).visible = true
			return
	if serial_kit:
		for grp_s in lod_queue.keys():
			var q_s: Array = lod_queue[grp_s]
			if q_s.is_empty():
				continue
			var sp_s: Dictionary = q_s.pop_back()
			var nodes_s: Array = kit_src.build(sp_s["w"], sp_s["d"], sp_s["f"], int(sp_s["c"].x * 7.0 + sp_s["c"].z * 13.0), sp_s["dist"] != "res", str(sp_s["dist"]))
			if lod_kit.get(grp_s) != null:
				var kn_s: Node3D = lod_kit[grp_s]
				for n_s in nodes_s:
					if n_s == null:
						continue
					n_s.position = sp_s["c"]
					kn_s.add_child(n_s)
			return
	if not _kit_tasks.is_empty():
		return
	for grp2 in lod_queue.keys():
		var q2: Array = lod_queue[grp2]
		if q2.is_empty():
			continue
		var sp2: Dictionary = q2.pop_back()
		var box2: Dictionary = {"meshes": []}
		var w2: = float(sp2["w"])
		var d2: = float(sp2["d"])
		var f2: = int(sp2["f"])
		var sd2: = int(sp2["c"].x * 7.0 + sp2["c"].z * 13.0)
		var shop2: = bool(sp2["dist"] != "res")
		var dist2: = String(sp2["dist"])
		var tid2: = WorkerThreadPool.add_task(func():
			box2["meshes"] = kit_src.build_meshes(w2, d2, f2, sd2, shop2, dist2), true, "kit_build")
		_kit_pending[grp2] = int(_kit_pending.get(grp2, 0)) + 1
		_kit_tasks.append({"grp": grp2, "spec": sp2, "tid": tid2, "box": box2})
		return

func lod_stats() -> Dictionary :
	var kit_tris: = 0
	var kit_nodes: = 0
	for grp in lod_kit.keys():
		var kn: Node3D = lod_kit[grp]
		if kn == null:
			continue
		kit_nodes += kn.get_child_count()
		for m in kn.get_children():
			if m is MeshInstance3D:
				var mi: = m as MeshInstance3D
				for si in range(mi.mesh.get_surface_count()):
					var arr: = mi.mesh.surface_get_arrays(si)
					var idx = arr[Mesh.ARRAY_INDEX]
					if idx != null:
						kit_tris += int(idx.size() / 3)
	return {"groups": lod_groups.size(), "kit_groups": lod_kit.size(), "kit_nodes": kit_nodes, "kit_tris": kit_tris, "shown": lod_shown.values().count(true)}


func _step(nm: String, f: Callable) -> void :
	var t: = Time.get_ticks_msec()
	f.call()
	print("CITY ", nm, " ms=", Time.get_ticks_msec() - t)
