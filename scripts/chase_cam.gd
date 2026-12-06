extends Camera3D

var target: Node3D
var is_foot: = false
var follow_dist: = 7.6
var follow_height: = 3.3
var look_height: = 1.35
var look_ahead: = 7.0
var fov_min: = 66.0
var fov_max: = 80.0
var snap: = false

var interior: = false
var room_center: = Vector3.ZERO

var _yaw: = 0.0
var _ready_done: = false

func _ready() -> void :
	fov = 68.0
	near = 0.15
	far = 1600.0
	global_position = Vector3(0, 8, 12)

func set_interior(on: bool, center: = Vector3.ZERO) -> void :
	if not is_foot:
		return
	interior = on
	room_center = center
	if on:
		follow_dist = 2.5
		follow_height = 1.7
		look_height = 1.25
		fov_min = 62.0
		fov_max = 66.0
	else:
		follow_dist = 3.9
		follow_height = 1.95
		look_height = 1.45
		fov_min = 60.0
		fov_max = 68.0
	if target != null:
		_yaw = target.rotation.y
	snap = true

func set_target(t: Node3D) -> void :
	target = t
	is_foot = not (t is VehicleBody3D)
	if is_foot:
		follow_dist = 3.9
		follow_height = 1.95
		look_height = 1.45
		look_ahead = 0.0
		fov_min = 60.0
		fov_max = 68.0
		if t != null:
			_yaw = t.rotation.y
	else:
		follow_dist = 7.6
		follow_height = 3.3
		look_height = 1.35
		look_ahead = 7.0
		fov_min = 66.0
		fov_max = 80.0
	snap = true

func _physics_process(delta: float) -> void :
	if target == null or not is_instance_valid(target):
		return
	var desired: Vector3
	var look: Vector3
	if is_foot:
		var moving: bool = target.get("speed_now") != null and float(target.speed_now) > 0.25
		if not moving:
			_yaw = lerp_angle(_yaw, target.rotation.y, clamp(delta * 2.2, 0.0, 1.0))
		var behind: = Vector3(sin(_yaw), 0.0, cos(_yaw))
		desired = target.global_position + behind * follow_dist + Vector3.UP * follow_height
		look = target.global_position + Vector3.UP * look_height
		fov = lerp(fov, fov_max if moving else fov_min, clamp(delta * 2.0, 0.0, 1.0))
	else:
		var b: = target.global_transform.basis
		# lead the target by its velocity so the camera keeps its distance instead of trailing
		var lead: Vector3 = target.linear_velocity * 0.14
		lead.y = 0.0
		desired = target.global_position + lead + b.z * follow_dist + Vector3.UP * follow_height
		look = target.global_position + Vector3.UP * look_height - b.z * look_ahead
		var spd: float = target.linear_velocity.length() * 3.6
		fov = lerp(fov_min, fov_max, clamp(spd / 150.0, 0.0, 1.0))
	if interior:
		desired.x = clampf(desired.x, room_center.x - 5.4, room_center.x + 5.4)
		desired.z = clampf(desired.z, room_center.z - 4.3, room_center.z + 4.3)
		desired.y = clampf(desired.y, room_center.y + 0.4, room_center.y + 2.9)
	if snap:
		global_position = desired
		snap = false
	else:
		var rate: = 7.0
		if not is_foot:
			rate = 7.0 + target.linear_velocity.length() * 0.55
		global_position = global_position.lerp(desired, clamp(delta * rate, 0.0, 1.0))
	if global_position.distance_to(look) > 0.3:
		look_at(look, Vector3.UP)
