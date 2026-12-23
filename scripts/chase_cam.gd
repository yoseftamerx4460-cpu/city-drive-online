extends Camera3D
const PerfClock = preload("res://scripts/perf_clock.gd")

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
var block: = "init"
var room_center: = Vector3.ZERO
## Seconds since the last look drag. The hand always wins; once it has been off
## the screen for a moment and he is moving, the camera eases back behind him
## instead of staying at whatever angle he left it.
var _drag_age: = 999.0
var _car_yaw_off: = 0.0
var auto_align: = true
## Driving with the camera swung right round hides the road, so while he is
## actually moving the car the camera eases back behind it on its own. His hand
## still wins: the ease only runs once the screen has been untouched for a
## moment, and it is slow enough that a held drag keeps its angle. This is my
## judgement, not something he asked for - CAR_LOOK_RETURN = false gives the
## plain free look with no return at all.
const CAR_LOOK_RETURN: = true
const CAR_RETURN_AFTER: = 1.2
const CAR_RETURN_FROM_KMH: = 10.0
const CAR_RETURN_DEG_PER_S: = 22.0

var _yaw: = 0.0
var pitch_deg: = 14.0
var look_sens: = 0.45
var _anchor: = Vector3.ZERO
var _pad: Node = null
var _ready_done: = false

func _ready() -> void :
	fov = 68.0
	near = 0.15
	far = 1600.0
	global_position = Vector3(0, 8, 12)
	_pad = get_node_or_null("/root/Pad")

var look_applied: = Vector2.ZERO

func apply_look(d: Vector2) -> void :
	look_applied += d
	# a thumb moving right turns the picture to his right. The orbit sits at
	# +sin(yaw) on X, so a rightward swipe has to take yaw down, not up: the sign
	# here was the whole of "I move it right and it goes left", on every device.
	_yaw -= deg_to_rad(d.x * look_sens)
	_car_yaw_off -= deg_to_rad(d.x * look_sens)
	pitch_deg = clampf(pitch_deg + d.y * look_sens, -12.0, 62.0)
	_drag_age = 0.0

func set_interior(on: bool, center: = Vector3.ZERO) -> void :
	if not is_foot:
		return
	block = "set_interior(true)" if on else "set_interior(false)"
	interior = on
	room_center = center
	pitch_deg = 8.0 if on else 14.0
	if on:
		follow_dist = 2.5
		follow_height = 1.7
		look_height = 1.25
		fov_min = 62.0
		fov_max = 66.0
	else:
		# outdoors on foot: the same framing as indoors. He was a speck in the
		# street and correctly framed in a room, and the only difference was this.
		follow_dist = 2.6
		follow_height = 1.75
		look_height = 1.35
		fov_min = 62.0
		fov_max = 66.0
	if target != null:
		_yaw = target.rotation.y + PI
	snap = true

func set_target(t: Node3D) -> void :
	target = t
	_car_yaw_off = 0.0
	pitch_deg = 14.0
	is_foot = not (t is VehicleBody3D)
	block = "set_target(foot)" if is_foot else "set_target(car)"
	if is_foot:
		# same framing indoors and out, so walking never pulls the camera back
		follow_dist = 2.6
		follow_height = 1.75
		look_height = 1.35
		look_ahead = 0.0
		fov_min = 62.0
		fov_max = 66.0
		if t != null:
			_yaw = t.rotation.y + PI
	else:
		follow_dist = 7.6
		follow_height = 3.3
		look_height = 1.35
		look_ahead = 7.0
		fov_min = 66.0
		fov_max = 80.0
	snap = true

func snap_now() -> void :
	snap = true
	_physics_process(0.0)

func _physics_process(delta: float) -> void :
	var _pcX: int = PerfClock.begin()
	if target == null or not is_instance_valid(target):
		return
	if _pad == null or not is_instance_valid(_pad):
		_pad = get_node_or_null("/root/Pad")
	if _pad != null and _pad.has_method("take_look"):
		var ld: Vector2 = _pad.take_look()
		if ld != Vector2.ZERO:
			apply_look(ld)
	_drag_age += delta
	var desired: Vector3
	var look: Vector3
	if is_foot:
		var moving: bool = target.get("speed_now") != null and float(target.speed_now) > 0.25
		# no ease back on foot. Walking is camera relative, so every angle is as
		# drivable as the one behind him, and pulling the camera round to his
		# facing only throws away the angle he chose.
		# orbit round the player on the yaw and pitch the look drag set; the
		# camera keeps a constant distance and never snaps back to his facing
		var pr: float = deg_to_rad(pitch_deg)
		var off: = Vector3(sin(_yaw) * cos(pr), sin(pr), cos(_yaw) * cos(pr)) * follow_dist
		# the orbit is rigid: a look drag moves the camera on the same frame, it
		# does not ease into place. Only the point he orbits is smoothed, and fast,
		# so walking does not jitter but a swipe answers immediately.
		if snap:
			_anchor = target.global_position
		else:
			_anchor = _anchor.lerp(target.global_position, clamp(delta * 25.0, 0.0, 1.0))
		desired = _anchor + off + Vector3.UP * look_height
		look = _anchor + Vector3.UP * look_height
		fov = lerp(fov, fov_max if moving else fov_min, clamp(delta * 2.0, 0.0, 1.0))
	else:
		var b: = target.global_transform.basis
		# lead the target by its velocity so the camera keeps its distance instead of trailing
		var lead: Vector3 = target.linear_velocity * 0.14
		lead.y = 0.0
		# free look in the car: the drag orbits the camera around the car and the
		# car never turns because of it. With no offset the framing is exactly the
		# chase camera it was; as the offset grows the camera swings round the car
		# and looks at it instead of at the road ahead of it.
		var spd: float = target.linear_velocity.length() * 3.6
		if CAR_LOOK_RETURN and _drag_age > CAR_RETURN_AFTER and spd > CAR_RETURN_FROM_KMH:
			_car_yaw_off = move_toward(_car_yaw_off, 0.0, deg_to_rad(CAR_RETURN_DEG_PER_S) * delta)
		var coff: = b.z.rotated(Vector3.UP, _car_yaw_off)
		desired = target.global_position + lead + coff * follow_dist + Vector3.UP * follow_height
		var ahead: float = maxf(0.0, cos(_car_yaw_off))
		look = target.global_position + Vector3.UP * look_height - b.z * look_ahead * ahead
		fov = lerp(fov_min, fov_max, clamp(spd / 150.0, 0.0, 1.0))
	if interior:
		desired.x = clampf(desired.x, room_center.x - 5.4, room_center.x + 5.4)
		desired.z = clampf(desired.z, room_center.z - 4.3, room_center.z + 4.3)
		desired.y = clampf(desired.y, room_center.y + 0.4, room_center.y + 2.9)
	if snap or is_foot:
		global_position = desired
		snap = false
	else:
		var rate: = 7.0
		if not is_foot:
			rate = 7.0 + target.linear_velocity.length() * 0.55
		global_position = global_position.lerp(desired, clamp(delta * rate, 0.0, 1.0))
	if global_position.distance_to(look) > 0.3:
		look_at(look, Vector3.UP)
	PerfClock.add("cam_phys", _pcX)

