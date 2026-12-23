extends VehicleBody3D
const PerfClock = preload("res://scripts/perf_clock.gd")

const Blob = preload("res://scripts/blob.gd")

const CarReg = preload("res://scripts/car_registry.gd")



const Spec = preload("res://scripts/spec.gd")
const HumanRig = preload("res://scripts/human.gd")

var speed_kmh: = 0.0
var auto_drive: = false
var auto_time: = 0.0
var auto_steer: = false
var wheels: Array = []
var vendor_node: Node3D = null
var vendor_wheels: Array = []
var vendor_extra_wheels: Array = []
# in progress: generated wheels for the six cars with no wheel nodes, and hiding
# baked shadow planes. Both are built but not right yet, so they stay off.
const GEN_WHEELS: bool = true
const HIDE_FLAT_PLANES: bool = false
var vendor_spin: = 0.0
var body_node: MeshInstance3D = null
## How long the body he is driving is, in metres. The camera needs it: a 12.4 m
## bus with the sedan's 7.6 m follow distance puts the camera inside the bus.
var body_len: = 4.3
var body_cs: CollisionShape3D = null
var driver_rig: Node3D
var player: Node = null
var has_driver: = false
var stats: Node = null
var distance_driven: = 0.0
var brake_decel_g: = 0.0

var _throttle: = 0.0
var _brake_axis: = 0.0
var _hand: = false
var _prev_speed: = 0.0

func _ready() -> void :
	mass = Spec.CAR_MASS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Spec.CAR_CENTRE_OF_MASS
	linear_damp = 0.0
	angular_damp = 0.35
	stats = get_node_or_null("/root/Stats")
	_build_body()
	_build_wheels()
	_build_driver()
	Blob.register(self, 2.2, 0.95)

func _mat(col: Color, rough: float, metal: float, alpha: = 1.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: = Vector3.ZERO) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_body() -> void :



	var tevy: ArrayMesh = load("res://assets/models/tevy/player_sedan_tevy.res")
	if tevy != null:
		var mi: = MeshInstance3D.new()
		mi.mesh = tevy


		mi.rotation_degrees = Vector3(0, 180, 0)
		mi.scale = Vector3(1.031, 1.019, 0.979)
		var ab: = tevy.get_aabb()
		mi.position = Vector3(0, -0.62 - ab.position.y * mi.scale.y, 0.027)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_fix_tevy_materials(mi)
		add_child(mi)
		body_node = mi
		_build_rear_dressing()
	else:
		_build_body_fallback()
	var cs: = CollisionShape3D.new()
	var shape: = BoxShape3D.new()
	shape.size = Vector3(1.82, 0.95, 4.3)
	cs.shape = shape
	cs.position = Vector3(0, 0.15, 0)
	add_child(cs)
	body_cs = cs


## A car he found parked in the street has to look like the one he walked up
## to, so the body becomes the same tevy mesh the city draws. That mesh carries
## its own wheels, so the game's wheels are hidden and the physics is fitted to
## the model's own box - a bus is 12.4 m long and cannot keep the sedan's
## wheels or its 4.3 m collision box.
func use_tevy_body(model: String) -> void :
	var mesh: Mesh = load("res://assets/models/tevy/flat_%s_lod2.res" % model)
	if mesh == null:
		return
	# the same painted mesh the city draws, or the car he stole looks brighter
	# than the one he walked up to
	mesh = (preload("res://scripts/meshflat.gd")).paint(mesh)
	var ab: = mesh.get_aabb()
	body_len = ab.size.z
	# a showroom car he bought is still standing here: the vendor body has to go
	# too, or the street car and the bought car draw on top of each other
	if vendor_node != null and is_instance_valid(vendor_node):
		vendor_node.visible = false
		vendor_node.queue_free()
		vendor_node = null
		vendor_wheels.clear()
		vendor_extra_wheels.clear()
	if body_node != null and is_instance_valid(body_node):
		body_node.queue_free()
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	# the parked instances are drawn facing the other way round from the driving
	# body, so the body keeps the 180 the player sedan uses
	mi.rotation_degrees = Vector3(0, 180, 0)
	mi.position = Vector3( - ab.get_center().x, - 0.62 - ab.position.y, - ab.get_center().z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_fix_tevy_materials(mi)
	add_child(mi)
	body_node = mi
	if body_cs != null and body_cs.shape is BoxShape3D:
		# the box must not reach below the wheels: a bus is 3.1 m tall, and sizing
		# the box from that put its floor under the road, so the bus sat on its
		# belly with the wheels in the air and would not move at all
		(body_cs.shape as BoxShape3D).size = Vector3(maxf(1.4, ab.size.x * 0.92), clampf(ab.size.y * 0.5, 0.8, 1.1), maxf(3.0, ab.size.z * 0.92))
		body_cs.position = Vector3(0, 0.15, 0)
	mass = Spec.CAR_MASS * clampf(ab.size.x * ab.size.y * ab.size.z / 11.3, 0.85, 2.0)
	# the driver sits where this vehicle's seat is, not where the sedan's is: in a
	# bus the seat is further back, higher off the road and further from the door
	if driver_rig != null:
		# measured from the sedan he already sat in: the seat keeps the sedan's own
		# place and only moves for a bigger body, forward for the length and up for
		# the height, so nothing changes in the cars that were already right
		var seat_y: float = - 0.95 + (ab.size.y - 1.44) * 0.30
		var seat_z: float = 0.12 - (ab.size.z - 4.85) * 0.10
		driver_rig.position = Vector3( - 0.36, seat_y, seat_z)
	var hl: float = ab.size.z * 0.5
	var hw: float = ab.size.x * 0.5
	var r: float = clampf(ab.size.y * 0.115, 0.26, 0.48)
	var wy: float = - 0.62 + r - 0.10
	var zf: float = - (hl - ab.size.z * 0.17)
	var zr: float = hl - ab.size.z * 0.17
	var xs: float = maxf(0.2, hw - 0.20)
	var spots: Array = [Vector3( - xs, wy, zf), Vector3(xs, wy, zf), Vector3( - xs, wy, zr), Vector3(xs, wy, zr)]
	for i in range(mini(4, wheels.size())):
		var w: VehicleWheel3D = wheels[i]
		w.position = spots[i]
		w.wheel_radius = r
		w.wheel_rest_length = 0.16
		# the model's wheels are baked into the one mesh and cannot turn, so the
		# game's own wheels are shown on top of them, a little larger, and they
		# cover the baked ones and turn with the car
		var s2: float = (r * 1.10) / Spec.CAR_WHEEL_RADIUS
		# a long vehicle keeps its own wheels: the game's wheels sit at the sedan's
		# corners, which on a 12.4 m bus is under the cabin, so they poked up
		# through the floor and doubled up with the bus's baked wheels. Hiding them
		# leaves the bus with the wheels it was modelled with.
		var show: bool = ab.size.z <= 7.0
		for ch in w.get_children():
			if ch is MeshInstance3D:
				var wm: MeshInstance3D = ch
				wm.visible = show
				wm.scale = Vector3.ONE * s2


func _fix_tevy_materials(mi: MeshInstance3D) -> void :
	var mesh: = mi.mesh
	for s in range(mesh.get_surface_count()):
		var mat: = mesh.surface_get_material(s)
		if mat == null or not (mat is StandardMaterial3D):
			continue
		var mnm: = mat.resource_name
		if mnm == "glass":
			var g: = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(0.09, 0.11, 0.13, 0.42)
			g.roughness = 0.08
			g.metallic = 0.25
			mi.set_surface_override_material(s, g)
		elif mnm == "lamp_red_body" or mnm == "lamp_red_inner_body":
			var d: = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			d.albedo_color = Color(0.08, 0.08, 0.09, 1.0)
			mi.set_surface_override_material(s, d)

## On a chase shot the rear plate is the most-read detail on the car, and the
## sedan had a dark recess where it should be with unlit tail lights. Both are
## drawn here as flat quads on the car itself, so they follow it exactly.
func _build_rear_dressing() -> void :
	var z_rear: float = 2.44
	var back: = MeshInstance3D.new()
	var bq: = QuadMesh.new()
	bq.size = Vector2(0.50, 0.15)
	back.mesh = bq
	back.position = Vector3(0, 0.07, z_rear - 0.010)
	back.material_override = _mat(Color(0.05, 0.05, 0.06), 0.85, 0.15)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	var pl: = MeshInstance3D.new()
	var pq: = QuadMesh.new()
	pq.size = Vector2(0.46, 0.12)
	pl.mesh = pq
	pl.position = Vector3(0, 0.07, z_rear)
	pl.material_override = _mat(Color(0.93, 0.92, 0.88), 0.65, 0.35)
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pl)
	# two dark characters on the plate: at this size a blank white bar reads as
	# a white bar, and a couple of dark blocks read as a plate
	for ci in range(2):
		var cq: = QuadMesh.new()
		cq.size = Vector2(0.11, 0.070)
		var cmi: = MeshInstance3D.new()
		cmi.mesh = cq
		cmi.position = Vector3( - 0.085 + 0.17 * float(ci), 0.07, z_rear + 0.004)
		cmi.material_override = _mat(Color(0.07, 0.07, 0.08), 0.8, 0.1)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cmi)
	for sx in [ - 1.0, 1.0]:
		var tl: = MeshInstance3D.new()
		var tq: = QuadMesh.new()
		tq.size = Vector2(0.36, 0.11)
		tl.mesh = tq
		tl.position = Vector3(0.54 * sx, 0.19, z_rear)
		var tm: = StandardMaterial3D.new()
		tm.albedo_color = Color(0.85, 0.10, 0.08)
		tm.emission_enabled = true
		tm.emission = Color(1.0, 0.12, 0.07)
		tm.emission_energy_multiplier = 1.8
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tl.material_override = tm
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tl)

func _build_body_fallback() -> void :
	var packed: PackedScene = load("res://assets/models/player_sedan.glb")
	if packed != null:
		var model: Node3D = packed.instantiate()

		model.scale = Vector3(1.21, 1.32, 1.69)
		model.position = Vector3(0, -0.62, 0.06)
		model.rotation_degrees = Vector3(0, 180, 0)
		for child in model.get_children():
			if String(child.name).begins_with("wheel"):
				child.queue_free()
		add_child(model)
	else:
		_simple_body()

func _simple_body() -> void :
	var paint: = _mat(Color(0.55, 0.06, 0.07), 0.32, 0.2)
	var dark: = _mat(Color(0.05, 0.05, 0.06), 0.7, 0.1)
	_box(self, Vector3(1.82, 0.52, 4.3), Vector3(0, -0.02, 0), paint)
	_box(self, Vector3(1.56, 0.5, 1.98), Vector3(0, 0.45, 0.2), paint)
	_box(self, Vector3(1.86, 0.16, 0.3), Vector3(0, -0.2, -2.15), dark)
	_box(self, Vector3(1.86, 0.16, 0.3), Vector3(0, -0.2, 2.15), dark)

func _build_driver() -> void :
	var av: = Avatar.make(false, 1)
	if av != null:
		driver_rig = av
		driver_rig.position = Vector3(-0.36, -0.95, 0.12)
		driver_rig.rotation_degrees = Vector3(0, 180, 0)
		add_child(driver_rig)
		var dap: = Avatar.player_of(av)
		if dap != null:
			dap.play("Driving")
	else:
		driver_rig = HumanRig.new()
		driver_rig.position = Vector3(-0.36, -1.07, 0.02)
		add_child(driver_rig)
		driver_rig.build()
		driver_rig.pose_seated()
	driver_rig.visible = false

func set_driver(on: bool) -> void :
	has_driver = on
	driver_rig.visible = on

func _wheel(pos: Vector3, steer: bool, drive: bool, front: bool) -> void :
	var w: = VehicleWheel3D.new()
	w.position = pos
	w.use_as_steering = steer
	w.use_as_traction = drive
	w.wheel_radius = Spec.CAR_WHEEL_RADIUS
	w.wheel_rest_length = Spec.CAR_WHEEL_REST
	w.wheel_friction_slip = Spec.CAR_FRONT_GRIP if front else Spec.CAR_REAR_GRIP
	w.suspension_stiffness = Spec.CAR_SUSPENSION_STIFFNESS
	w.suspension_travel = Spec.CAR_SUSPENSION_TRAVEL
	w.suspension_max_force = Spec.CAR_SUSPENSION_MAX_FORCE
	w.damping_compression = Spec.CAR_DAMP_COMPRESSION
	w.damping_relaxation = Spec.CAR_DAMP_RELAXATION
	w.wheel_roll_influence = Spec.CAR_ROLL_INFLUENCE
	var corner: = "fl"
	if pos.z > 0.0:
		corner = "rl" if pos.x > 0.0 else "rr"
	elif pos.x < 0.0:
		corner = "fr"
	var wmesh: ArrayMesh = load("res://assets/models/tevy/player_wheel_%s.res" % corner)
	if wmesh != null:
		var wmi: = MeshInstance3D.new()
		wmi.mesh = wmesh
		wmi.scale = Vector3.ONE * (Spec.CAR_WHEEL_RADIUS / 0.3335)
		wmi.rotation_degrees = Vector3(0, 180, 0)
		w.add_child(wmi)
	else:
		_wheel_primitives(w)
	add_child(w)
	wheels.append(w)

func _wheel_primitives(w: VehicleWheel3D) -> void :
	var tyre: = _mat(Color(0.045, 0.045, 0.05), 0.9, 0.0)
	var mi: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = Spec.CAR_WHEEL_RADIUS
	cyl.bottom_radius = Spec.CAR_WHEEL_RADIUS
	cyl.height = 0.26
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.material_override = tyre
	mi.rotation_degrees = Vector3(0, 0, 90)
	w.add_child(mi)
	var rim: = MeshInstance3D.new()
	var cyl2: = CylinderMesh.new()
	cyl2.top_radius = 0.19
	cyl2.bottom_radius = 0.19
	cyl2.height = 0.28
	cyl2.radial_segments = 10
	rim.mesh = cyl2
	rim.material_override = _mat(Color(0.62, 0.64, 0.68), 0.3, 0.85)
	rim.rotation_degrees = Vector3(0, 0, 90)
	w.add_child(rim)

func _build_wheels() -> void :
	_wheel(Vector3(-0.82, -0.3, -1.35), true, false, true)
	_wheel(Vector3(0.82, -0.3, -1.35), true, false, true)
	_wheel(Vector3(-0.82, -0.3, 1.42), false, true, false)
	_wheel(Vector3(0.82, -0.3, 1.42), false, true, false)

func drive_force(speed: float) -> float:

	var ratio: float = clamp(speed / Spec.CAR_TOP_SPEED, 0.0, 1.0)
	return Spec.CAR_PEAK_DRIVE_FORCE * max(0.0, 1.0 - pow(ratio, 6.0))

func _physics_process(delta: float) -> void :
	var _pcX: int = PerfClock.begin()
	_vendor_wheel_tick(delta)
	var pad: = get_node_or_null("/root/Pad")
	var steer_in: = Input.get_axis("steer_left", "steer_right")
	var thr_in: = Input.get_axis("brake", "accelerate")
	var hand: = Input.is_action_pressed("handbrake")
	if has_driver and pad != null:
		steer_in = clamp(steer_in + pad.steer, -1.0, 1.0)
		thr_in = clamp(thr_in + pad.throttle, -1.0, 1.0)
		hand = hand or pad.handbrake
	elif not has_driver:
		steer_in = 0.0
		thr_in = 0.0
		hand = false
	if auto_drive:
		auto_time += delta
		thr_in = 1.0
		steer_in = sin(auto_time * 0.6) * 0.25 if auto_steer else 0.0
		hand = false
	_throttle = thr_in
	_hand = hand

	var speed: = linear_velocity.length()
	var forward_speed: = linear_velocity.dot( - global_transform.basis.z)
	# Lock falls off faster than linearly with speed (curve, not constant) so the yaw rate
	# drops as the car gets faster instead of peaking in the middle of the range.
	var lock_ratio: float = clamp(speed / Spec.CAR_TOP_SPEED, 0.0, 1.0)
	var steer_lock: float = lerp(deg_to_rad(Spec.CAR_STEER_LOCK_DEG), deg_to_rad(Spec.CAR_STEER_HIGH_SPEED_DEG), pow(lock_ratio, 0.35))
	var steer_rate: float = Spec.CAR_STEER_RATE * (1.0 if stats == null else stats.steer_response_multiplier())


	steering = move_toward(steering, - steer_in * steer_lock, delta * steer_rate)

	var grip_mult: float = 1.0 if stats == null else stats.grip_multiplier()
	# Lateral grip falls off with speed so the car understeers instead of pivoting on its tyres.
	# Without this the yaw rate RISES with speed (measured 59 deg/s at 20 km/h, 87 deg/s at 95):
	# the steering lock scales down but the tyres still bite, so the car spins at speed.
	# A rear-only falloff was tried and made it worse (oversteer): symmetric falloff holds.
	var speed_ratio: float = clamp(speed / Spec.CAR_TOP_SPEED, 0.0, 1.0)
	var grip_speed: float = lerp(1.0, 0.32, speed_ratio)
	for w in wheels:
		(w as VehicleWheel3D).wheel_friction_slip = (Spec.CAR_FRONT_GRIP if w.use_as_steering else Spec.CAR_REAR_GRIP) * grip_mult * grip_speed

	if thr_in > 0.05:
		engine_force = - drive_force(speed) * thr_in
		_brake_axis = 0.0
	elif thr_in < -0.05:
		if forward_speed > 0.6:
			engine_force = 0.0
			_brake_axis = - thr_in
		else:
			engine_force = - Spec.CAR_PEAK_DRIVE_FORCE * 0.45 * thr_in
			_brake_axis = 0.0
	else:
		engine_force = 0.0
		_brake_axis = 0.06

	brake = _brake_axis * Spec.CAR_BRAKE_RAW


	if _brake_axis > 0.1 and speed > 0.5:
		apply_central_force( - linear_velocity.normalized() * Spec.CAR_BRAKE_G * 9.81 * Spec.CAR_MASS * _brake_axis)
	for i in range(wheels.size()):
		var w: VehicleWheel3D = wheels[i]
		w.brake = Spec.CAR_HANDBRAKE_RAW if (hand and i >= 2) else 0.0
		if hand and i >= 2:
			w.wheel_friction_slip = Spec.CAR_REAR_GRIP * Spec.CAR_HANDBRAKE_GRIP_FACTOR


	if delta > 0.0:
		var decel: = (_prev_speed - speed) / delta
		brake_decel_g = lerp(brake_decel_g, decel / 9.81, clamp(delta * 4.0, 0.0, 1.0))
	_prev_speed = speed
	speed_kmh = speed * 3.6
	distance_driven += speed * delta
	if has_driver and stats != null:
		stats.add_xp("driving", 0.06 * speed * delta)
	PerfClock.add("car_phys", _pcX)


## Swap the visual body for a vendor car and take over its own wheel nodes.
## The physics stays exactly as it is: same four VehicleWheel3D, same Spec values.

func use_registry_car(id: String) -> void :
	var c: Dictionary = CarReg.get_car(id)
	if c.is_empty():
		print("CARSWAP unknown id ", id)
		return
	for gw in vendor_extra_wheels:
		var gn: Node = gw["pivot"] as Node
		if is_instance_valid(gn):
			gn.queue_free()
	vendor_extra_wheels.clear()
	var ps: PackedScene = load(String(c["model"]))
	if ps == null:
		print("CARSWAP loadfail ", id)
		return
	var n: Node3D = ps.instantiate()
	n.scale = Vector3.ONE * float(c["scale"])
	if String(c["axis"]) == "x":
		n.rotation_degrees.y = 90.0
	# some of these GLBs carry their own physics bodies; a body inside a moving
	# car is simulated in world space and drifts out of the model, so swap each
	# one for a plain Node3D that keeps the same transform and children.
	for co in n.find_children("*", "CollisionObject3D", true, false):
		var body: Node = co
		var par: Node = body.get_parent()
		if par == null:
			continue
		var plain: Node3D = Node3D.new()
		plain.name = String(body.name) + "_vis"
		plain.transform = (body as Node3D).transform
		var idx: int = body.get_index()
		par.remove_child(body)
		par.add_child(plain)
		par.move_child(plain, idx)
		for ch3 in body.get_children():
			body.remove_child(ch3)
			plain.add_child(ch3)
		body.queue_free()
	add_child(n)
	vendor_node = n
	# hide the old body and its wheels: the vendor car replaces them
	for ch in get_children():
		if ch == n or ch == driver_rig:
			continue
		if ch is Node3D:
			(ch as Node3D).visible = false
	# drop the model so its lowest point sits where the physics wheels touch the road
	var box: = AABB()
	var first: = true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m2: MeshInstance3D = mi
		if m2.mesh == null:
			continue
		var g2: AABB = m2.global_transform * m2.mesh.get_aabb()
		if first:
			box = g2
			first = false
		else:
			box = box.merge(g2)
	var bottom: float = - 0.3 - Spec.CAR_WHEEL_RADIUS
	n.position.y += (global_position.y + bottom) - box.position.y
	# centre the model on the car: some GLBs carry their parts far off to one side
	var cinv: Transform3D = global_transform.affine_inverse()
	var bc: AABB = AABB()
	var bfirst: bool = true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m5: MeshInstance3D = mi
		if m5.mesh == null:
			continue
		var g5: AABB = cinv * (m5.global_transform * m5.mesh.get_aabb())
		if bfirst:
			bc = g5
			bfirst = false
		else:
			bc = bc.merge(g5)
	if not bfirst:
		n.position.x -= bc.get_center().x
		n.position.z -= bc.get_center().z
	vendor_wheels.clear()
	var pre: String = String(c["wheel"])
	if pre != "":
		var stack: Array = [n]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			var is_w: bool = x is Node3D and String(x.name).begins_with(pre)
			# only the topmost node of a wheel counts: the mesh children carry the
			# same prefix and would be rotated twice
			if is_w:
				var nd: Node3D = x
				# spin about the wheel's centre, not about whatever origin the
				# file uses: some wheels hang off a node with a non-uniform
				# scale, and rotating that shears the wheel into blades
				var wc: Vector3 = nd.global_position
				var wb: AABB = AABB()
				var wf: bool = true
				for wm in nd.find_children("*", "MeshInstance3D", true, false):
					var wmi2: MeshInstance3D = wm
					if wmi2.mesh == null:
						continue
					var wab: AABB = wmi2.global_transform * wmi2.mesh.get_aabb()
					if wf:
						wb = wab
						wf = false
					else:
						wb = wb.merge(wab)
				if not wf:
					wc = wb.get_center()
				var gp: Transform3D = nd.global_transform
				var wp: Node3D = Node3D.new()
				var par2: Node = nd.get_parent()
				par2.add_child(wp)
				wp.global_transform = Transform3D(Basis(), wc)
				par2.remove_child(nd)
				wp.add_child(nd)
				nd.transform = Transform3D(gp.basis, gp.origin - wc)
				var lp: Vector3 = n.to_local(wc)
				vendor_wheels.append({"n": wp, "base": Basis(), "front": lp.z < 0.0})
			else:
				for ch2 in x.get_children():
					stack.append(ch2)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m6: MeshInstance3D = mi
		if m6.mesh == null or not m6.visible:
			continue
		var ab6: AABB = m6.global_transform * m6.mesh.get_aabb()
		if HIDE_FLAT_PLANES and ab6.size.y < 0.06 and maxf(ab6.size.x, ab6.size.z) > 1.6:
			m6.visible = false
			print("CARSWAP flat_hidden ", id, " ", String(m6.name), " size=", ab6.size.snapped(Vector3(0.01, 0.01, 0.01)))
	if vendor_wheels.is_empty() and GEN_WHEELS:
		_vendor_wheels_from_geometry(id, n)
	print("CARSWAP ", id, " wheels=", vendor_wheels.size(), " extra=", vendor_extra_wheels.size(), " y=", n.position.y)

func _vendor_wheels_from_geometry(id: String, n: Node3D) -> void :
	# no named wheel nodes in this file, so find the wheels by shape and spin the
	# meshes the car already has: they are the right size and sit in the right
	# place, so nothing has to be guessed or replaced.
	var cands: Array = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.visible:
			continue
		var ab: AABB = global_transform.affine_inverse() * (m.global_transform * m.mesh.get_aabb())
		var d: Array = [ab.size.x, ab.size.y, ab.size.z]
		d.sort()
		if float(d[1]) < 0.30 or float(d[1]) > 1.40:
			continue
		if absf(float(d[2]) - float(d[1])) > 0.16 * float(d[1]):
			continue
		if float(d[0]) > 0.60 * float(d[1]):
			continue
		cands.append({"mi": m, "c": ab.get_center(), "r": float(d[1]) * 0.5, "w": float(d[0])})
	if cands.size() < 4:
		print("CARSWAP nogen ", id, " cands=", cands.size(), " -> physics wheels only")
		_build_wheels_on_physics(id)
		return
	var cx: float = 0.0
	var cz: float = 0.0
	for k in cands:
		cx += float((k["c"] as Vector3).x)
		cz += float((k["c"] as Vector3).z)
	cx /= float(cands.size())
	cz /= float(cands.size())
	var quads: Dictionary = {}
	for k in cands:
		var c: Vector3 = k["c"]
		var key: String = ("L" if c.x < cx else "R") + ("F" if c.z < cz else "B")
		if not quads.has(key) or float(quads[key]["r"]) < float(k["r"]):
			quads[key] = k
	if quads.size() < 4:
		print("CARSWAP nogen ", id, " quads=", quads.size(), " -> physics wheels only")
		_build_wheels_on_physics(id)
		return
	for key in quads.keys():
		var k2: Dictionary = quads[key]
		var mi2: MeshInstance3D = k2["mi"]
		var wc: Vector3 = global_transform * (k2["c"] as Vector3)
		var gp: Transform3D = mi2.global_transform
		var wp: Node3D = Node3D.new()
		var par2: Node = mi2.get_parent()
		par2.add_child(wp)
		wp.global_transform = Transform3D(Basis(), wc)
		par2.remove_child(mi2)
		wp.add_child(mi2)
		mi2.transform = Transform3D(gp.basis, gp.origin - wc)
		var is_front: bool = String(key).ends_with("F")
		vendor_wheels.append({"n": wp, "base": Basis(), "front": is_front})
	print("CARSWAP spun ", id, " n=", vendor_wheels.size())

func _build_wheels_on_physics(id: String, arch_r: float = -1.0, arch_w: float = 0.24, tyre_mat: Material = null) -> void :
	for w in wheels:
		var vw: VehicleWheel3D = w
		if vw == null:
			continue
		var r: float = arch_r if arch_r > 0.0 else Spec.CAR_WHEEL_RADIUS
		var pivot: Node3D = Node3D.new()
		add_child(pivot)
		var c: Vector3 = vw.global_position
		# sit slightly inboard so the wheel is under the arch, not outside it
		var cl: Vector3 = to_local(c)
		cl.x -= signf(cl.x) * 0.04
		pivot.global_position = global_transform * cl
		var spin: Node3D = Node3D.new()
		pivot.add_child(spin)
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = minf(arch_w, 0.20)
		cyl.radial_segments = 16
		cyl.rings = 1
		var wmi: MeshInstance3D = MeshInstance3D.new()
		wmi.mesh = cyl
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.07, 0.07, 0.08)
		mat.roughness = 0.9
		if tyre_mat is StandardMaterial3D:
			var sm2: StandardMaterial3D = tyre_mat
			if sm2.albedo_texture != null:
				mat.albedo_texture = sm2.albedo_texture
			else:
				mat.albedo_color = sm2.albedo_color
		wmi.material_override = mat
		wmi.rotation_degrees.z = 90.0
		spin.add_child(wmi)
		# a rim disc so it does not read as a black blob
		var rim: CylinderMesh = CylinderMesh.new()
		rim.top_radius = r * 0.62
		rim.bottom_radius = r * 0.62
		rim.height = minf(arch_w, 0.20) + 0.012
		rim.radial_segments = 16
		rim.rings = 1
		var rmi: MeshInstance3D = MeshInstance3D.new()
		rmi.mesh = rim
		var rmat: StandardMaterial3D = StandardMaterial3D.new()
		rmat.albedo_color = Color(0.62, 0.63, 0.65)
		rmat.metallic = 0.7
		rmat.roughness = 0.35
		rmi.material_override = rmat
		rmi.rotation_degrees.z = 90.0
		spin.add_child(rmi)
		var is_front: bool = vw.use_as_steering
		vendor_extra_wheels.append({"pivot": pivot, "spin": spin, "front": is_front, "r": r})
		vendor_wheels.append({"n": spin, "base": spin.transform.basis, "front": is_front, "generated": true})
	print("CARSWAP physics_wheels ", id, " n=", vendor_extra_wheels.size())

func _vendor_wheel_tick(delta: float) -> void :
	if vendor_wheels.is_empty():
		return
	var v: float = linear_velocity.length()
	vendor_spin += (v / 0.34) * delta
	var st: float = 0.0
	if wheels.size() > 0:
		st = (wheels[0] as VehicleWheel3D).steering
	var spin_b: = Basis(Vector3.RIGHT, vendor_spin)
	for w in vendor_wheels:
		var nd: Node3D = w["n"]
		var b: Basis = w["base"]
		var steer_b: = Basis(Vector3.UP, st) if bool(w["front"]) else Basis()
		nd.transform.basis = steer_b * b * spin_b
