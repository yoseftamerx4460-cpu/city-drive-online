extends VehicleBody3D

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
var vendor_spin: = 0.0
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
	else:
		_build_body_fallback()
	var cs: = CollisionShape3D.new()
	var shape: = BoxShape3D.new()
	shape.size = Vector3(1.82, 0.95, 4.3)
	cs.shape = shape
	cs.position = Vector3(0, 0.15, 0)
	add_child(cs)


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


## Swap the visual body for a vendor car and take over its own wheel nodes.
## The physics stays exactly as it is: same four VehicleWheel3D, same Spec values.
func use_registry_car(id: String) -> void :
	var c: Dictionary = CarReg.get_car(id)
	if c.is_empty():
		print("CARSWAP unknown id ", id)
		return
	var ps: PackedScene = load(String(c["model"]))
	if ps == null:
		print("CARSWAP loadfail ", id)
		return
	var n: Node3D = ps.instantiate()
	n.scale = Vector3.ONE * float(c["scale"])
	if String(c["axis"]) == "x":
		n.rotation_degrees.y = 90.0
	add_child(n)
	vendor_node = n
	vendor_wheels.clear()
	var pre: String = String(c["wheel"])
	if pre != "":
		var stack: Array = [n]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			if x is Node3D and String(x.name).begins_with(pre):
				var nd: Node3D = x
				var lp: Vector3 = n.to_local(nd.global_position)
				vendor_wheels.append({"n": nd, "base": nd.transform.basis, "front": lp.z < 0.0})
			for ch in x.get_children():
				stack.append(ch)
	print("CARSWAP ", id, " wheels=", vendor_wheels.size())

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
