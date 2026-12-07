extends Node3D

const Blob = preload("res://scripts/blob.gd")

const PITCH: = 120.0
const ROAD_W: = 16.0
const BLOCK: = 104.0
const GRID: = 9
const SIDEWALK_W: = 3.0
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
const VIS_SMALL: = 170.0
const VIS_TREE: = 260.0
const VIS_PARKED: = 300.0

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
var extra_tree_spots: Array = []
var palm_spots: Array = []

const KitScript = preload("res://scripts/kit.gd")
var key_prefix: = ""          # set while a building is emitted, so its boxes land in its block group
var building_prefix: = ""     # block group the next _building() belongs to (LOD swap unit)
var lod_groups: = {}          # grp -> Node3D holding that block's far box meshes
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
	_step("river", _river)
	_step("roads", _roads)
	_step("markings", _markings)
	_step("medians", _medians)
	_step("blocks", _blocks)
	_step("park", _park)
	_step("mosque", _mosque)
	_step("streetlights", _streetlights)
	_step("trees", _trees)
	_step("parked_cars", _parked_cars)
	_step("props", _street_props)
	_step("shadows", _shadows)
	_step("commit", _commit)

func paint_map(img: Image, tex_size: int) -> void :
	# light cartographic bake: one land colour everywhere, districts only hinted,
	# roads with a real hierarchy, and the built mass broken into many small
	# footprints by alleys and courtyards instead of one tile per block
	var ppm: = float(tex_size) / map_span()
	var org: = map_origin()
	var land: = Color("#EDE6D8")
	var mass: = land.darkened(0.18)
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
	img.fill_rect(Rect2i(rx0, 0, maxi(2, rx1 - rx0), tex_size), water)
	img.fill_rect(Rect2i(rx0, 0, coast, tex_size), wedge)
	img.fill_rect(Rect2i(rx1 - coast, 0, coast, tex_size), wedge)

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
		var dm: = land.lerp(cols[String(f["d"])], 0.18).darkened(0.15)
		img.fill_rect(Rect2i(fx, fz, maxi(2, int(fr.size.x * ppm)), maxi(2, int(fr.size.y * ppm))), dm)

	# break that mass up: two jittered alleys and a courtyard per block, so a
	# block reads as a dozen buildings with gaps rather than one square tile
	var gut: = maxi(2, int(4.0 * ppm))
	var inset: = int(5.0 * ppm)
	for i in range(GRID):
		for j in range(GRID):
			var dn2: String = district_of(i, j)
			if dn2 == D_PARK or dn2 == D_PLAZA:
				continue
			var bx1: = int((road_x(i) + ROAD_W * 0.5 + org.x) * ppm)
			var bz1: = int((road_x(j) + ROAD_W * 0.5 + org.y) * ppm)
			var r: = _block_rng(i, j, 7)
			for fx2 in [0.34, 0.67]:
				var ax: = bx1 + int(float(bw) * (fx2 + r.randf_range( - 0.05, 0.05)))
				img.fill_rect(Rect2i(ax, bz1 + inset, gut, bw - inset * 2), land)
			var az2: = bz1 + int(float(bw) * (0.46 + r.randf_range( - 0.07, 0.07)))
			img.fill_rect(Rect2i(bx1 + inset, az2, bw - inset * 2, gut), land)
			var cwid: = int(float(bw) * r.randf_range(0.13, 0.2))
			var cx2: = bx1 + int(float(bw) * r.randf_range(0.08, 0.45))
			var cz2: = bz1 + int(float(bw) * r.randf_range(0.55, 0.78))
			img.fill_rect(Rect2i(cx2, cz2, cwid, cwid), land)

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


# --- near-ring LOD: kit buildings inside LOD_NEAR, the box version outside ---------
func _process(_dt: float) -> void :
	if lod_player == null or not lod_enabled:
		return
	var p: Vector3 = lod_player.global_position
	for grp in lod_groups.keys():
		var cen: Vector3 = lod_centres.get(grp, Vector3.ZERO)
		var d: = Vector2(cen.x - p.x, cen.z - p.z).length()
		var shown: bool = lod_shown.get(grp, false)
		if not shown and d < LOD_NEAR:
			_kit_request(grp)
		elif shown and d > LOD_FAR:
			lod_shown[grp] = false
			(lod_groups[grp] as Node3D).visible = true
			if lod_kit.get(grp) != null:
				(lod_kit[grp] as Node3D).visible = false
	_pump_kit()

func _kit_request(grp: String) -> void :
	if lod_queue.has(grp) or lod_shown.get(grp, false):
		return
	lod_queue[grp] = (lod_specs.get(grp, []) as Array).duplicate()
	if lod_kit.get(grp) == null:
		if kit_src == null:
			kit_src = KitScript.new()
			add_child(kit_src)
		var kn: = Node3D.new()
		kn.name = "Kit_" + grp
		add_child(kn)
		lod_kit[grp] = kn

# one kit building per frame, so the approach never stalls on a whole block
func _pump_kit() -> void :
	for grp in lod_queue.keys():
		var q: Array = lod_queue[grp]
		if q.is_empty():
			lod_queue.erase(grp)
			lod_shown[grp] = true
			if lod_groups.has(grp):
				(lod_groups[grp] as Node3D).visible = false
			if lod_kit.get(grp) != null:
				(lod_kit[grp] as Node3D).visible = true
			return
		var sp: Dictionary = q.pop_back()
		var nodes: Array = kit_src.build(sp["w"], sp["d"], sp["f"], int(sp["c"].x * 7.0 + sp["c"].z * 13.0), sp["dist"] != "res", str(sp["dist"]))
		var kn: Node3D = lod_kit[grp]
		for n in nodes:
			if n == null:
				continue
			n.position = sp["c"]
			kn.add_child(n)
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
