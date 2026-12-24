
extends Node3D

const PerfClock = preload("res://scripts/perf_clock.gd")
const Signals = preload("res://scripts/signals.gd")





const ROAD_W: = 16.0
const BLOCK: = 104.0
const GRID: = 9

var rng: = RandomNumberGenerator.new()
var half: = 0.0
var pitch: = ROAD_W + BLOCK


var ped_body_mm: MultiMesh
var ped_head_mm: MultiMesh
var ped_leg_l_mm: MultiMesh
var ped_leg_r_mm: MultiMesh
var ped_arm_l_mm: MultiMesh
var ped_arm_r_mm: MultiMesh
var peds: Array = []


var car_mms: = {}
var cars: Array = []
var _car_lanes: Dictionary = {}

# --- traffic collision ---------------------------------------------------
## A traffic car is a MultiMesh instance and had no body of its own, so the car
## he drives went straight through it (measured before this: 86 frames of
## overlap, out the far side at 67 km/h). Every traffic car within COLLIDE_R of
## the car he is driving now gets a real box body, taken from a small pool and
## moved onto the car in the physics step; outside that radius the body goes
## back to the pool and the car is a picture again. Fourteen bodies cover the
## street around him, and the rest of the traffic costs the physics nothing.
const COLLIDE_R: float = 45.0
## How far around the car traffic gets a collider. Only a diagnostic override:
## CAR_POOL_R exists so the cost of a full pool can be measured against a quiet one.
var _collide_r: float = COLLIDE_R
const POOL_MAX: int = 14
var _pool: Array = []
var _body_of: Dictionary = {}

var player: Node3D = null
var _t: = 0.0
var car: Node3D = null

func setup(p_half: float, p_player: Node3D, p_car: Node3D, car_meshes: Dictionary) -> void :
	half = p_half
	player = p_player
	car = p_car
	rng.seed = 4242
	_build_peds()
	if OS.has_environment("CAR_HYST"):
		_car_hyst = float(OS.get_environment("CAR_HYST"))
	if OS.has_environment("CAR_POOL_R"):
		_collide_r = float(OS.get_environment("CAR_POOL_R"))
	_build_avatars(26)
	_build_traffic(car_meshes)



var av_nodes: Array = []
var av_assign: Array = []
var _assign_t: = 0.0

func _build_avatars(n: int) -> void :
	var cloth: = [Color(0.95, 0.5, 0.45), Color(0.5, 0.75, 0.95), Color(0.6, 0.9, 0.6), Color(0.95, 0.85, 0.45), Color(0.8, 0.6, 0.9), Color(0.9, 0.9, 0.9)]
	for i in range(n):
		var av: = Avatar.make_crowd(i)
		if av == null:
			return
		av.visible = false
		add_child(av)
		var ap: = Avatar.player_of(av)
		if ap != null:
			ap.play("Walk")
			ap.seek(rng.randf() * 1.0, true)
		av_nodes.append(av)
		av_assign.append(-1)

func _hide_ped(i: int, pos: Vector3) -> void :
	var z: = Transform3D(Basis().scaled(Vector3.ZERO), pos)
	ped_body_mm.set_instance_transform(i, z)
	ped_head_mm.set_instance_transform(i, z)
	ped_leg_l_mm.set_instance_transform(i, z)
	ped_leg_r_mm.set_instance_transform(i, z)
	ped_arm_l_mm.set_instance_transform(i, z)
	ped_arm_r_mm.set_instance_transform(i, z)

func _update_avatars(dt: float) -> void :
	if av_nodes.is_empty() or player == null:
		return
	_assign_t -= dt
	if _assign_t <= 0.0:
		_assign_t = 0.5
		var ref: = player.global_position
		if car != null and player.has_method("is_on_floor") == false:
			ref = car.global_position
		var order: Array = []
		for i in range(peds.size()):
			var p: Dictionary = peds[i]
			var x: float
			var z: float
			if p["axis"] == 0:
				x = p["pos"];z = p["line"]
			else:
				x = p["line"];z = p["pos"]
			order.append([Vector2(x - ref.x, z - ref.z).length(), i])
		order.sort_custom( func(a, b): return a[0] < b[0])
		for k in range(av_nodes.size()):
			av_assign[k] = int(order[k][1]) if float(order[k][0]) < 70.0 else -1
	for k in range(av_nodes.size()):
		var av: Node3D = av_nodes[k]
		var pi: int = int(av_assign[k])
		if pi < 0:
			av.visible = false
			continue
		var p: Dictionary = peds[pi]
		var x: float
		var z: float
		var yaw: float
		if p["axis"] == 0:
			x = p["pos"];z = p["line"]
			yaw = PI * 0.5 if p["dir"] > 0.0 else - PI * 0.5
		else:
			x = p["line"];z = p["pos"]
			yaw = 0.0 if p["dir"] > 0.0 else PI
		av.visible = true
		av.global_position = Vector3(x, 0.12, z)
		av.rotation = Vector3(0, yaw + AV_YAW_FIX, 0)
		var ap: = Avatar.player_of(av)
		if ap != null:
			ap.speed_scale = float(p["speed"]) / 1.4
		_hide_ped(pi, Vector3(x, 0, z))

const AV_YAW_FIX: = 0.0

func _road_c(k: int) -> float:
	return - half + ROAD_W * 0.5 + float(k) * pitch

func _build_peds() -> void :

	var capsule: = CapsuleMesh.new()
	capsule.radius = 0.2
	capsule.height = 0.75
	capsule.radial_segments = 8
	capsule.rings = 3
	var sphere: = SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	sphere.radial_segments = 8
	sphere.rings = 4
	var limb: = CapsuleMesh.new()
	limb.radius = 0.07
	limb.height = 0.68
	limb.radial_segments = 6
	limb.rings = 2
	var count: = 64
	ped_body_mm = _ped_mm(capsule, count, true)
	ped_head_mm = _ped_mm(sphere, count, true)
	ped_leg_l_mm = _ped_mm(limb, count, true)
	ped_leg_r_mm = _ped_mm(limb, count, true)
	ped_arm_l_mm = _ped_mm(limb, count, true)
	ped_arm_r_mm = _ped_mm(limb, count, true)
	var cloth: = [Color(0.7, 0.25, 0.2), Color(0.2, 0.35, 0.65), Color(0.85, 0.75, 0.4), Color(0.3, 0.55, 0.35), Color(0.55, 0.4, 0.6), Color(0.85, 0.85, 0.82), Color(0.25, 0.25, 0.3), Color(0.75, 0.45, 0.25)]
	var skin: = [Color(0.85, 0.65, 0.5), Color(0.65, 0.45, 0.3), Color(0.45, 0.3, 0.2), Color(0.92, 0.75, 0.6)]
	var pants: = [Color(0.2, 0.22, 0.3), Color(0.3, 0.28, 0.25), Color(0.15, 0.15, 0.18), Color(0.35, 0.3, 0.35)]
	for i in range(count):

		var axis: = rng.randi() % 2
		var line: = rng.randi_range(0, GRID - 1)
		var off: = (ROAD_W * 0.5 - 1.6) * (1 if rng.randi() % 2 == 0 else -1)
		var p: = {
			"axis": axis, 
			"line": _road_c(line) + off if rng.randi() % 2 == 0 else _road_c(line) + off, 
			"pos": rng.randf_range( - half, half), 
			"dir": 1.0 if rng.randi() % 2 == 0 else -1.0, 
			"speed": rng.randf_range(1.1, 1.8), 
			"phase": rng.randf() * TAU, 
		}
		p["far"] = false
		p["far"] = false
		peds.append(p)
		var cc: Color = cloth[rng.randi() % cloth.size()]
		ped_body_mm.set_instance_color(i, cc)
		ped_arm_l_mm.set_instance_color(i, cc.darkened(0.1))
		ped_arm_r_mm.set_instance_color(i, cc.darkened(0.1))
		ped_head_mm.set_instance_color(i, skin[rng.randi() % skin.size()])
		var pc: Color = pants[rng.randi() % pants.size()]
		ped_leg_l_mm.set_instance_color(i, pc)
		ped_leg_r_mm.set_instance_color(i, pc)
	_update_ped(0, 0.0)

func _ped_mm(mesh: Mesh, count: int, colored: bool) -> MultiMesh:

	if colored:
		var mat: = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.85
		mesh.material = mat
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if colored:
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi: = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm

func _update_ped(i: int, _dt: float) -> void :
	var p: Dictionary = peds[i]

	var spd: float = float(p["speed"])
	var ph: float = _t * 5.0 * spd + float(p["phase"])
	var swing: float = sin(ph) * 0.55
	var bob: float = absf(sin(ph)) * 0.05
	var x: float
	var z: float
	var yaw: float
	if p["axis"] == 0:
		x = p["pos"]
		z = p["line"]
		yaw = PI * 0.5 if p["dir"] > 0.0 else - PI * 0.5
	else:
		x = p["line"]
		z = p["pos"]
		yaw = 0.0 if p["dir"] > 0.0 else PI
	var yb: = Basis(Vector3.UP, yaw)
	var base: = Vector3(x, bob, z)
	ped_body_mm.set_instance_transform(i, Transform3D(yb, base + yb * Vector3(0, 1.12, 0)))
	ped_head_mm.set_instance_transform(i, Transform3D(yb, base + yb * Vector3(0, 1.66, 0)))

	var leg_sw_l: = Basis(Vector3.RIGHT, swing)
	var leg_sw_r: = Basis(Vector3.RIGHT, - swing)
	var arm_sw_l: = Basis(Vector3.RIGHT, - swing * 0.7)
	var arm_sw_r: = Basis(Vector3.RIGHT, swing * 0.7)
	var hip_l: = Vector3(0.11, 0.78, 0)
	var hip_r: = Vector3(-0.11, 0.78, 0)
	var sh_l: = Vector3(0.26, 1.42, 0)
	var sh_r: = Vector3(-0.26, 1.42, 0)
	var hang: = Vector3(0, -0.34, 0)
	ped_leg_l_mm.set_instance_transform(i, Transform3D(yb * leg_sw_l, base + yb * hip_l + yb * leg_sw_l * hang))
	ped_leg_r_mm.set_instance_transform(i, Transform3D(yb * leg_sw_r, base + yb * hip_r + yb * leg_sw_r * hang))
	ped_arm_l_mm.set_instance_transform(i, Transform3D(yb * arm_sw_l, base + yb * sh_l + yb * arm_sw_l * hang))
	ped_arm_r_mm.set_instance_transform(i, Transform3D(yb * arm_sw_r, base + yb * sh_r + yb * arm_sw_r * hang))

## A background car: two boxes and four eight-sided wheels, 152 triangles, no
## interior, no badges, no separate glass. Everything past LOD_CAR uses this, so
## a car he is not looking at costs a fifth of what the model costs.
const LOD_CAR: = 40.0
var far_mm: MultiMesh = null
var _car_mm: Dictionary = {}     # model -> its multimesh
var _near_n: Dictionary = {}   # model -> near instances written this frame
var _car_hyst: float = 1.25
var _car_flips: int = 0
var _flip_t: float = 0.0
var _far_n: = 0                # far instances written this frame
static var bodies_now: int = 0  # traffic bodies live this step, for the frame line
var _sim_i: int = 0            # frame counter for the distance-band stagger
var _pool_i: int = 0           # physics steps since the body pool was re-scanned
var _pool_at: Vector3 = Vector3(1.0e9, 0.0, 0.0)

func _fm_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void :
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(c)

func _fm_box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void :
	var h: = sz * 0.5
	var p: Array = []
	for i in range(8):
		p.append(Vector3(c.x + (h.x if i & 1 else - h.x), c.y + (h.y if i & 2 else - h.y), c.z + (h.z if i & 4 else - h.z)))
	var faces: = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	var norms: = [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.BACK, Vector3.FORWARD]
	for k in range(6):
		var f: Array = faces[k]
		var n: Vector3 = norms[k]
		_fm_tri(st, p[f[0]], p[f[1]], p[f[2]], n, col)
		_fm_tri(st, p[f[0]], p[f[2]], p[f[3]], n, col)

func _fm_wheel(st: SurfaceTool, c: Vector3, r: float, w: float, sides: int, col: Color) -> void :
	var xl: = c.x - w * 0.5
	var xr: = c.x + w * 0.5
	for i in range(sides):
		var a0: = TAU * float(i) / float(sides)
		var a1: = TAU * float(i + 1) / float(sides)
		var y0: = c.y + r * cos(a0)
		var z0: = c.z + r * sin(a0)
		var y1: = c.y + r * cos(a1)
		var z1: = c.z + r * sin(a1)
		var n: = Vector3(0.0, cos(a0), sin(a0))
		_fm_tri(st, Vector3(xl, y0, z0), Vector3(xl, y1, z1), Vector3(xr, y1, z1), n, col)
		_fm_tri(st, Vector3(xl, y0, z0), Vector3(xr, y1, z1), Vector3(xr, y0, z0), n, col)
		_fm_tri(st, Vector3(xl, c.y, c.z), Vector3(xl, y0, z0), Vector3(xl, y1, z1), Vector3.LEFT, col)
		_fm_tri(st, Vector3(xr, c.y, c.z), Vector3(xr, y1, z1), Vector3(xr, y0, z0), Vector3.RIGHT, col)

func _far_car_mesh() -> ArrayMesh :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# length along Z, because the far instance uses the same facing basis as the
	# model: built along X it stood broadside at 40 m and the car seemed to turn
	# 90 degrees and turn grey the frame it crossed LOD_CAR.
	_fm_box(st, Vector3(0.0, 0.62, 0.0), Vector3(1.84, 0.78, 4.30), Color(0.88, 0.88, 0.92))
	_fm_box(st, Vector3(0.0, 1.22, -0.10), Vector3(1.66, 0.62, 2.20), Color(0.70, 0.73, 0.80))
	for sz in [ - 1.34, 1.34]:
		for sx in [ - 0.82, 0.82]:
			_fm_wheel(st, Vector3(sx, 0.36, sz), 0.36, 0.24, 8, Color(0.10, 0.10, 0.11))
	st.index()
	return st.commit()

## The colour the far box is drawn in, per model. These are not guesses: each one
## is the albedo that makes the box render at the mean colour of that model's own
## painted mesh, measured from a render of both at the same distance under the
## same sun. A flat grey box at 40 m next to a dark blue sedan was the visible
## half of the flicker: the car turned pale the frame it crossed LOD_CAR.
## The colour the far box is drawn in, per model. Not guesses: each albedo is the
## value that makes the box render at the mean colour of that model's own painted
## mesh, found by rendering the box through ten albedos at the LOD distance and
## inverting that response per channel. A flat grey box beside a dark blue sedan
## was half of the flicker: the car turned pale the frame it crossed LOD_CAR.
func _far_colour(model: String) -> Color :
	match model:
		"city-taxi":
			return Color(0.243, 0.267, 0.290)
		"police-car_v1":
			return Color(0.319, 0.329, 0.335)
		"ambulance":
			return Color(0.556, 0.552, 0.410)
		"city-bus":
			return Color(0.167, 0.418, 0.420)
		"delivery-van":
			return Color(0.575, 0.572, 0.533)
		"estate-car":
			return Color(0.239, 0.288, 0.341)
		"family-minivan":
			return Color(0.348, 0.367, 0.381)
		"family-sedan":
			return Color(0.040, 0.094, 0.205)
		_:
			return Color(0.25, 0.28, 0.33)

func _build_traffic(car_meshes: Dictionary) -> void :
	var models: = ["family-sedan", "city-taxi", "family-minivan", "estate-car", "delivery-van", "police-car_v1", "city-bus", "ambulance"]
	# 9 per model over eight models was 72 cars for the whole grid, which read as an
	# empty city from the driver's seat. Same eight MultiMeshInstances, more
	# instances in each, so the extra cars cost triangles and not draw calls.
	var per_model: = 24
	var ground_offsets: = {}
	for m in models:
		if not car_meshes.has(m):
			continue
		ground_offsets[m] = - (car_meshes[m] as Mesh).get_aabb().position.y
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = car_meshes[m]
		mm.instance_count = per_model
		_car_mm[m] = mm
		var mmi: = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		# the box body this car gets when it is close enough to be hit: taken from
		# the model's own bounds, so a bus blocks as a bus and not as a sedan
		var cab: AABB = (car_meshes[m] as Mesh).get_aabb()
		var half_box: Vector3 = Vector3(cab.size.x * 0.5, cab.size.y * 0.5, cab.size.z * 0.5)
		car_meshes[m] = mm
		mm.set_meta("ground_y", float(ground_offsets[m]))
		for i in range(per_model):
			var axis: = rng.randi() % 2
			var line: = _road_c(rng.randi_range(0, GRID))
			var lane: = 2.6 * (1 if rng.randi() % 2 == 0 else -1)
			cars.append({
				"mm": mm, "idx": i, "model": m, 
				"axis": axis, "line": line, "lane": lane, 
				"pos": rng.randf_range( - half, half), 
				"dir": 1.0 if lane > 0.0 else -1.0, 
				"speed": rng.randf_range(7.0, 11.0), 
				"last_turn": -9999.0, 
				"far": false, 
				"half": half_box, 
			})
	# one more multimesh for every background car: one draw call for all of them
	far_mm = MultiMesh.new()
	far_mm.transform_format = MultiMesh.TRANSFORM_3D
	far_mm.use_colors = true
	far_mm.mesh = _far_car_mesh()
	far_mm.instance_count = cars.size()
	var far_mat: = StandardMaterial3D.new()
	far_mat.vertex_color_use_as_albedo = true
	far_mat.roughness = 0.85
	far_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fmi: = MultiMeshInstance3D.new()
	fmi.multimesh = far_mm
	fmi.material_override = far_mat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fmi)
	for i in range(cars.size()):
		cars[i]["far_idx"] = i
		far_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		far_mm.set_instance_color(i, _far_colour(String(cars[i]["model"])))
	for i in range(cars.size()):
		_add_to_lane(i, _lane_key(cars[i]))
	if not cars.is_empty():
		_update_car(cars.size() - 1, 0.0)

func _lane_key(c: Dictionary) -> Vector3i:
	# The traffic generator and turns both choose exact grid lines and ±2.6 lanes.
	return Vector3i(int(c["axis"]), roundi((float(c["line"]) - _road_c(0)) / pitch), 1 if float(c["lane"]) > 0.0 else -1)

func _add_to_lane(i: int, key: Vector3i) -> void:
	if not _car_lanes.has(key):
		_car_lanes[key] = []
	(_car_lanes[key] as Array).append(i)


func _update_car(i: int, _dt: float) -> void :
	var c: Dictionary = cars[i]
	var x: float
	var z: float
	var yaw: float
	if c["axis"] == 0:
		x = c["pos"]
		z = c["line"] + c["lane"]
	else:
		x = c["line"] + c["lane"]
		z = c["pos"]
	yaw = _face_yaw(c)
	var b: = Basis(Vector3.UP, yaw + PI)
	var gy: float = float((c["mm"] as MultiMesh).get_meta("ground_y"))
	var ref: Vector3 = _ref_pos()
	var near: = true
	if ref != Vector3.ZERO:
		# A single distance test makes a car sitting on the boundary flip in and out
		# every frame, which is the flicker at distance: it is drawn, then its slot is
		# cut, then drawn again. Once a car is near it stays near until it is clearly
		# further away, so the set only changes when a car really arrives or leaves.
		var was: bool = bool(c.get("vis", false))
		var lim: float = LOD_CAR * (_car_hyst if was else 1.0)
		near = Vector2(x - ref.x, z - ref.z).length_squared() <= lim * lim
		if near != was:
			_car_flips += 1
		c["vis"] = near
	# instances are packed to the front of each multimesh and the draw is cut with
	# visible_instance_count: a hidden instance costs nothing, where a zero-scaled
	# one still had its triangles submitted every frame
	var mm_c: MultiMesh = c["mm"] as MultiMesh
	if near:
		var model: String = String(c["model"])
		var k: int = int(_near_n.get(model, 0))
		mm_c.set_instance_transform(k, Transform3D(b, Vector3(x, gy, z)))
		_near_n[model] = k + 1
	elif far_mm != null:
		far_mm.set_instance_transform(_far_n, Transform3D(b, Vector3(x, 0.02, z)))
		_far_n += 1


## How fast this car may still be going because of the light ahead. It looks at
## the next crossing in the direction it is travelling and, if that light is red
## or amber, brakes so it stops at the line rather than in the middle of the
## junction.
func _signal_speed(c: Dictionary, cx: float, cz: float) -> float:
	var dir: float = float(c["dir"])
	var axis: int = int(c["axis"])
	var along: float = cx if axis == 0 else cz
	var across: float = cz if axis == 0 else cx
	var g0: float = _road_c(0)
	var k: int = roundi((along - g0) / pitch)
	var centre: float = g0 + float(k) * pitch
	if dir > 0.0 and centre < along:
		k += 1
	elif dir < 0.0 and centre > along:
		k -= 1
	if k < 0 or k > GRID:
		return 999.0
	var other: int = roundi((across - g0) / pitch)
	if other < 0 or other > GRID:
		return 999.0
	var ix: int = k if axis == 0 else other
	var iz: int = other if axis == 0 else k
	var lit: int = Signals.state(ix, iz, axis, Signals.now())
	if lit == Signals.GREEN:
		return 999.0
	# the zebra sits 8 to 12 m out from the crossing centre, so the line the car
	# must stop behind is the far edge of the stripes plus its own nose: a car
	# that stops at the junction edge stands on the crossing
	var half_len: float = float((c["half"] as Vector3).z)
	var stop: float = (g0 + float(k) * pitch) - dir * (ROAD_W * 0.5 + 4.0 + half_len + 0.6)
	var dist: float = (stop - along) * dir
	if dist < 0.0:
		return 999.0
	if dist < 0.6:
		return 0.0
	# v = sqrt(2 a d) with a comfortable 4 m/s^2, so it rolls to the line
	return sqrt(8.0 * dist)

const PED_FAR: = 150.0
const CAR_FAR: = 320.0

## The yaw the mesh is drawn at. The meshes are built nose-at-+Z, and this is the
## one place that decides which way a traffic car faces: on the X axis the sign
## cancels out of the old formula, on the Z axis it did not, so every car on a
## north-south road was drawn facing backwards.
func _face_yaw(c: Dictionary) -> float:
	if int(c["axis"]) == 0:
		return - PI * 0.5 * float(c["dir"])
	return PI if float(c["dir"]) > 0.0 else 0.0

func _car_yaw(c: Dictionary) -> float:
	if int(c["axis"]) == 0:
		return - PI * 0.5 * float(c["dir"])
	return 0.0 if float(c["dir"]) > 0.0 else PI

func _touching_car(c: Dictionary, cx: float, cz: float) -> bool:
	if car == null:
		return false
	var h: Vector3 = c["half"]
	var cp: Vector3 = car.global_position
	var d: Vector3 = Vector3(cp.x - cx, 0.0, cp.z - cz).rotated(Vector3.UP, - (_car_yaw(c) + PI))
	var q: Vector3 = Vector3(clampf(d.x, - h.x, h.x), 0.0, clampf(d.z, - h.z, h.z))
	# the car he drives is 4.3 m long, so a 2.15 m circle at its centre stands in
	# for contact; it is only asked of cars that already have a body
	return (d - q).length() < 2.15

func _take_body() -> AnimatableBody3D:
	if not _pool.is_empty():
		return _pool.pop_back()
	var b: = AnimatableBody3D.new()
	# sync_to_physics: the box is moved in the physics step, so the vehicle
	# physics sees a body that is where it is drawn, not a frame behind
	b.sync_to_physics = true
	b.collision_layer = 1
	b.collision_mask = 0
	var cs: = CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	b.add_child(cs)
	add_child(b)
	return b

func _park_body(b: AnimatableBody3D) -> void:
	# far under the city: kept for the next car that comes close, and out of
	# everything's way while it waits
	b.global_transform = Transform3D(Basis(), Vector3(0.0, - 500.0, 0.0))
	_pool.append(b)

## How many traffic cars currently have a body: the number the pool is spending.
func collider_count() -> int:
	return _body_of.size()

## Bodies only exist for the traffic near the car he is driving, and the pool is
## the whole budget: fourteen boxes, however much traffic the city draws.
func _physics_process(_dt: float) -> void :
	var _pcX: int = PerfClock.begin()
	# the switch the before/after frames are taken with: same drive, same
	# camera, only the traffic bodies off
	if "--nocarcollide" in OS.get_cmdline_user_args():
		return
	# only while he is driving: on foot the traffic is left exactly as it was
	if car == null:
		for i in _body_of.keys():
			_park_body(_body_of[i])
			_body_of.erase(i)
		return
	var ref: Node3D = car
	if ref == null:
		return
	var rp: Vector3 = ref.global_position
	# the scan over every car is the expensive half of this step, and it only needs
	# to run when the car has moved far enough to change which traffic is in range,
	# or now and then so a car driving into range is picked up. Between scans the
	# bodies that already exist are still moved with their car every step, which is
	# two to fourteen entries, not two hundred.
	_pool_i += 1
	if _pool_at.distance_squared_to(rp) < 4.0 and _pool_i % 10 != 0:
		for i in _body_of.keys():
			var cb: Dictionary = cars[i]
			var bx: float
			var bz: float
			if int(cb["axis"]) == 0:
				bx = float(cb["pos"])
				bz = float(cb["line"]) + float(cb["lane"])
			else:
				bx = float(cb["line"]) + float(cb["lane"])
				bz = float(cb["pos"])
			var bb: AnimatableBody3D = _body_of[i]
			var hh: Vector3 = cb["half"]
			bb.global_transform = Transform3D(Basis(Vector3.UP, _car_yaw(cb) + PI), Vector3(bx, hh.y, bz))
		PerfClock.add("life_phys", _pcX)
		return
	_pool_at = rp
	# nearest first, and no more than POOL_MAX of them: the pool used to grow to
	# every car inside the radius, and a dense junction put nineteen kinematic
	# bodies plus his vehicle into the solver, which is where a physics step went
	# from four milliseconds to twelve and he felt it as a hitch.
	var cand: Array = []
	for i in range(cars.size()):
		var c0: Dictionary = cars[i]
		if bool(c0["far"]):
			continue
		var c0x: float
		var c0z: float
		if int(c0["axis"]) == 0:
			c0x = float(c0["pos"])
			c0z = float(c0["line"]) + float(c0["lane"])
		else:
			c0x = float(c0["line"]) + float(c0["lane"])
			c0z = float(c0["pos"])
		var d0: float = (c0x - rp.x) * (c0x - rp.x) + (c0z - rp.z) * (c0z - rp.z)
		if d0 > _collide_r * _collide_r:
			continue
		cand.append([d0, i])
	cand.sort()
	if cand.size() > POOL_MAX:
		cand.resize(POOL_MAX)
	var wanted: Dictionary = {}
	for pr in cand:
		var i: int = int(pr[1])
		var c: Dictionary = cars[i]
		var cx: float
		var cz: float
		if int(c["axis"]) == 0:
			cx = float(c["pos"])
			cz = float(c["line"]) + float(c["lane"])
		else:
			cx = float(c["line"]) + float(c["lane"])
			cz = float(c["pos"])
		var b: AnimatableBody3D = _body_of.get(i)
		if b == null:
			b = _take_body()
			_body_of[i] = b
		var h: Vector3 = c["half"]
		var cs: CollisionShape3D = b.get_child(0)
		var box: BoxShape3D = cs.shape
		if absf(box.size.x - h.x * 2.0) > 0.01 or absf(box.size.z - h.z * 2.0) > 0.01:
			box.size = Vector3(h.x * 2.0, h.y * 2.0, h.z * 2.0)
		b.global_transform = Transform3D(Basis(Vector3.UP, _car_yaw(c) + PI), Vector3(cx, h.y, cz))
		wanted[i] = true
	for i in _body_of.keys():
		if not wanted.has(i):
			_park_body(_body_of[i])
			_body_of.erase(i)
	bodies_now = _body_of.size()
	PerfClock.add("life_phys", _pcX)


func _ref_pos() -> Vector3:
	if player != null:
		return player.global_position
	if car != null:
		return car.global_position
	return Vector3.ZERO

func _process(dt: float) -> void :
	var _pcX: int = PerfClock.begin()
	var _pc_t0: = Time.get_ticks_usec()
	_t += dt
	var ref: = _ref_pos()
	for i in range(peds.size()):
		var p: Dictionary = peds[i]
		p["pos"] = fmod(float(p["pos"]) + float(p["dir"]) * float(p["speed"]) * dt + half, half * 2.0) - half
		var px: float
		var pz: float
		if p["axis"] == 0:
			px = p["pos"];pz = p["line"]
		else:
			px = p["line"];pz = p["pos"]
		var d2: = Vector2(px - ref.x, pz - ref.z).length_squared()
		if d2 > PED_FAR * PED_FAR:
			if not p["far"]:
				p["far"] = true
				_hide_ped(i, Vector3(px, 0, pz))
			continue
		if p["far"]:
			p["far"] = false
		_update_ped(i, dt)
	_update_avatars(dt)
	var _t_sig: int = 0
	var _t_pack: int = 0
	_near_n.clear()
	_far_n = 0
	_sim_i += 1
	for i in range(cars.size()):
		var c: Dictionary = cars[i]

		var speed: float = float(c["speed"])
		var cx: float
		var cz: float
		if c["axis"] == 0:
			cx = c["pos"];cz = float(c["line"]) + float(c["lane"])
		else:
			cx = float(c["line"]) + float(c["lane"]);cz = c["pos"]

		var cd2: = Vector2(cx - ref.x, cz - ref.z).length_squared()
		if cd2 > CAR_FAR * CAR_FAR:
			if not c["far"]:
				c["far"] = true
		elif c["far"]:
			c["far"] = false
		# distance bands: a car 200 m away does not need the same work as the one
		# in front of him. Below 120 m every frame; 120 to 240 every third frame;
		# beyond that every sixth. The skipped frames are not lost, the step uses
		# dt times the stride, so a distant car covers the same ground in the same
		# time and only its update rate drops. Cars are staggered by index so a
		# whole band does not land on the same frame.
		var stride: int = 1
		if cd2 > 57600.0:
			stride = 6
		elif cd2 > 14400.0:
			stride = 3
		if stride > 1 and (_sim_i + i) % stride != 0:
			continue
		var dte: float = dt * float(stride)
		if car != null:
			var cp: = car.global_position
			var dx: = cp.x - cx
			var dz: = cp.z - cz
			var ahead: float = (dx * float(c["dir"])) if c["axis"] == 0 else (dz * float(c["dir"]))
			var side: float = absf(dz) if c["axis"] == 0 else absf(dx)
			if ahead > 0.0 and ahead < 14.0 and side < 3.0:
				speed = maxf(0.0, speed * (ahead / 14.0))
			# touching the car he is driving: a hit stops the traffic car instead of
			# shoving him down the street with it. Re-checked every frame, so it pulls
			# away again as soon as he does.
			if _body_of.has(i) and _touching_car(c, cx, cz):
				speed = 0.0

		# signals: a red or an amber at the crossing ahead is a stop, and the car
		# brakes for the line instead of driving through it
		if speed > 0.0:
			var _ts: int = Time.get_ticks_usec()
			speed = minf(speed, _signal_speed(c, cx, cz))
			_t_sig += Time.get_ticks_usec() - _ts
		var lane_key: Vector3i = _lane_key(c)
		for j in _car_lanes[lane_key]:
			if j == i:
				continue
			var o: Dictionary = cars[j]
			var gap: float = (float(o["pos"]) - float(c["pos"])) * float(c["dir"])
			if gap > 0.0 and gap < 10.0:
				speed = minf(speed, maxf(0.0, float(c["speed"]) * (gap / 10.0) * 0.8))
		var step: float = float(c["dir"]) * speed * dte
		# a traffic car may not step into the car he is driving, whatever the frame
		# time was: the move is clamped so the two bumpers stop a hand's width
		# apart. The body below is the backstop; this is what keeps the solver
		# from ever having to push a car out of another one.
		if car != null and step != 0.0:
			var cp: Vector3 = car.global_position
			var lateral: float = absf(cp.z - cz) if int(c["axis"]) == 0 else absf(cp.x - cx)
			if lateral < 2.6:
				var along: float = ((cp.x - cx) if int(c["axis"]) == 0 else (cp.z - cz)) * float(c["dir"])
				var clear: float = float((c["half"] as Vector3).z) + 2.15 + 0.35
				if along > 0.0 and along < clear + absf(step):
					var room: float = maxf(0.0, along - clear)
					step = minf(step, room) if step > 0.0 else maxf(step, - room)
		var before: float = float(c["pos"])
		c["pos"] = fmod(float(c["pos"]) + step + half, half * 2.0) - half
		if c["far"]:
			continue

		var posf: = float(c["pos"])
		if posf - float(c["last_turn"]) > 60.0 or float(c["last_turn"]) - posf > 60.0:
			# the crossing this step actually drove over, not a window the car has
			# to be standing inside: at 3 fps a car was inside the old 2.5 m window
			# for one frame and got one roll of the dice, where at 60 fps it got
			# fourteen, so on a slow phone the traffic stopped turning at junctions
			var g0: float = - half + ROAD_W * 0.5
			var dirf: float = float(c["dir"])
			var cross: float = g0 + ceil((before - g0) / pitch) * pitch if dirf > 0.0 else g0 + floor((before - g0) / pitch) * pitch
			var dist: float = (cross - before) * dirf
			var step_len: float = absf(posf - before)
			var passed: bool = dist >= -0.001 and dist <= step_len + 0.001
			# one roll per junction crossed, at the rate a 60 fps client has always
			# had (sixteen frames inside the old window made the roll a near
			# certainty there), so a slow phone sees the same traffic a fast one does
			if passed and absf(cross) < half - 1.0 and rng.randf() < 0.99:
				var old_perp: float = float(c["line"]) + float(c["lane"])
				c["axis"] = 1 - int(c["axis"])
				c["line"] = cross
				c["lane"] = 2.6 * (1 if rng.randi() % 2 == 0 else -1)
				c["dir"] = 1.0 if float(c["lane"]) > 0.0 else -1.0
				c["pos"] = old_perp
				c["last_turn"] = old_perp
				(_car_lanes[lane_key] as Array).erase(i)
				_add_to_lane(i, _lane_key(c))
		var _tp: int = Time.get_ticks_usec()
		_update_car(i, dte)
		_t_pack += Time.get_ticks_usec() - _tp

	PerfClock.add_us("life_sig", _t_sig)
	PerfClock.add_us("life_pack", _t_pack)
	if OS.has_environment("CAR_TRACE"):
		_flip_t += dt
		if _flip_t >= 1.0:
			print("CARTRACE hyst=", _car_hyst, " flips_last_s=", _car_flips, " near=", _near_n)
			_car_flips = 0
			_flip_t = 0.0
	# only the instances written this frame are drawn. Assigning the same count
	# again is not free: the server marks the multimesh dirty on the call, so a
	# frame where nothing changed still rebuilt every buffer. Write only on change.
	for m in _car_mm.keys():
		var mmv: MultiMesh = _car_mm[m] as MultiMesh
		var nv: int = int(_near_n.get(m, 0))
		if mmv.visible_instance_count != nv:
			mmv.visible_instance_count = nv
	if far_mm != null and far_mm.visible_instance_count != _far_n:
		far_mm.visible_instance_count = _far_n

	PerfClock.add("life", _pc_t0)
	PerfClock.add("life_proc", _pcX)

