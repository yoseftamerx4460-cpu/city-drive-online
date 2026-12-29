extends CharacterBody3D

const Blob = preload("res://scripts/blob.gd")


const Spec = preload("res://scripts/spec.gd")
const HumanRig = preload("res://scripts/human.gd")

signal wants_street(idx: int)
signal health_changed(hp: float)
signal died
signal entered_car
signal exited_car

var rig: Node3D
var car: Node3D = null
var cam: Camera3D = null
var stats: Node = null

var in_car: = false
## Out of 100. Falls and cars take it, the hospital gives it back.
var health: float = 100.0
var _hit_cooldown: float = 0.0
var stamina: = 100.0
var sprinting: = false
var speed_now: = 0.0
var distance_walked: = 0.0
var distance_sprinted: = 0.0
var jumps: = 0
var dbg: = ""
var places: Node = null
var dialog: Node = null
var frozen: = false
var near_label: = ""
var near_dyn: = ""
var properties: Node3D = null

var _phase: = 0.0
var _idle_t: = 0.0
var _regen_delay: = 0.0
var _exhausted: = false
var _jump_latch: = false
var _near_car: = false
## The parked street car he is standing next to, or -1. The city keeps one
## record per parked car; this is its index, and taking it is what the enter
## button does when there is no door and no car of his own in reach.
var street_idx: = - 1
var city: Node = null
## The frame he got in. The exit check must not fire on that same frame: the
## press that put him in the car is still "just pressed" for anything that runs
## later in the frame, which is how getting into a street car kicked him straight
## back out again.
var enter_frame: = - 1

## Take damage from anything: a fall, a car, whatever comes later. Clamped, and
## a death is a signal so the main scene decides what respawning means.
func damage(amount: float, why: String = "") -> void:
	if amount <= 0.0:
		return
	health = clampf(health - amount, 0.0, 100.0)
	print("HEALTH -%.1f (%s) -> %.1f" % [amount, why, health])
	health_changed.emit(health)
	if health <= 0.0:
		died.emit()


func heal_full() -> void:
	health = 100.0
	health_changed.emit(health)


func _ready() -> void :
	Blob.register(self, 0.6, 0.42)
	var shape: = CollisionShape3D.new()
	var cap: = CapsuleShape3D.new()
	cap.radius = Spec.PED_RADIUS
	cap.height = Spec.PED_HEIGHT
	shape.shape = cap
	shape.position = Vector3(0, Spec.PED_HEIGHT * 0.5, 0)
	add_child(shape)
	rig = HumanRig.new()
	add_child(rig)
	rig.build()
	_setup_ual_avatar()
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	stats = get_node_or_null("/root/Stats")

func set_car(c: Node3D) -> void :
	car = c

func _input_vec() -> Vector2:
	var v: = Input.get_vector("steer_left", "steer_right", "brake", "accelerate")
	var pad: = get_node_or_null("/root/Pad")
	if pad != null:
		v += pad.move_vec
	if v.length() > 1.0:
		v = v.normalized()
	return v

func _want_sprint() -> bool:
	if Input.is_action_pressed("sprint"):
		return true
	var pad: = get_node_or_null("/root/Pad")
	return pad != null and pad.run_held

func _interact_pressed() -> bool:
	if Input.is_action_just_pressed("interact"):
		return true
	var pad: = get_node_or_null("/root/Pad")
	return pad != null and pad.consume_interact()

func _physics_process(delta: float) -> void :
	if in_car:
		return
	var pad: = get_node_or_null("/root/Pad")
	if frozen or (dialog != null and dialog.active):
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= Spec.PED_GRAVITY * delta
		move_and_slide()
		speed_now = 0.0
		_animate(delta)
		if pad != null:
			pad.jump_tapped = false
			pad.set_interact_available(dialog != null and dialog.active)
		return
	var input: = _input_vec()


	var want_sprint: = _want_sprint() and input.length() > 0.3 and not _exhausted
	if _exhausted and stamina > 22.0:
		_exhausted = false
	if want_sprint and stamina > 0.0:
		sprinting = true
		var capacity: float = 12.0 if stats == null else stats.sprint_capacity()
		stamina = max(0.0, stamina - (100.0 / capacity) * delta)
		_regen_delay = 0.8
		if stamina <= 0.0:
			_exhausted = true
			sprinting = false
	else:
		sprinting = false
		if _regen_delay > 0.0:
			_regen_delay -= delta
		else:
			var regen: float = 12.0 if stats == null else stats.stamina_regen()
			stamina = min(100.0, stamina + regen * delta)


	var mag: = input.length()
	var walk: float = Spec.PED_WALK_SPEED
	var jog: float = Spec.PED_JOG_SPEED
	var sprint: float = Spec.PED_SPRINT_SPEED
	if stats != null:
		jog *= 1.0
	var target_speed: = 0.0
	if mag > 0.05:
		if sprinting:
			target_speed = sprint
		elif mag < 0.5:

			target_speed = walk * clamp((mag - 0.05) / 0.45, 0.25, 1.0)
		elif mag < 0.85:
			target_speed = lerp(walk, jog, (mag - 0.5) / 0.35)
		else:
			target_speed = jog


	var wish: = Vector3.ZERO
	if mag > 0.05:
		var fwd: = Vector3(0, 0, -1)
		var right: = Vector3(1, 0, 0)
		if cam != null and is_instance_valid(cam):
			var cb: = cam.global_transform.basis
			fwd = Vector3( - cb.z.x, 0, - cb.z.z)
			right = Vector3(cb.x.x, 0, cb.x.z)
			if fwd.length() < 0.01:
				fwd = Vector3(0, 0, -1)
			fwd = fwd.normalized()
			right = right.normalized()
		wish = (fwd * input.y + right * input.x)
		if wish.length() > 0.001:
			wish = wish.normalized()

			# the avatar faces +z at yaw 0 (measured, not assumed): this model is a
			# glTF import, so forward is +z and not Godot's -z. Getting this wrong
			# made him walk backwards and read as "the character does not turn".
			var want_yaw: = atan2(wish.x, wish.z)
			var turn_speed: = deg_to_rad(lerp(Spec.PED_TURN_WALK, Spec.PED_TURN_SPRINT, clamp((speed_now - 1.0) / 6.0, 0.0, 1.0)))
			rotation.y = rotate_toward(rotation.y, want_yaw, turn_speed * delta)

	var horiz: = Vector3(velocity.x, 0, velocity.z)
	var accel: float = Spec.PED_ACCEL if target_speed > horiz.length() else Spec.PED_DECEL
	if wish.length() > 0.001:
		horiz = horiz.move_toward(wish * target_speed, accel * delta)
	else:
		horiz = horiz.move_toward(Vector3.ZERO, Spec.PED_DECEL * delta)


	if not is_on_floor():
		velocity.y -= Spec.PED_GRAVITY * delta
	else:
		if velocity.y < 0.0:
			velocity.y = -0.1
	var jump_pressed: = Input.is_action_just_pressed("jump")
	if pad != null and pad.jump_tapped:
		jump_pressed = true
		pad.jump_tapped = false
	if jump_pressed and not _jump_latch and is_on_floor():
		velocity.y = Spec.PED_JUMP_VELOCITY
		jumps += 1
	_jump_latch = jump_pressed

	velocity.x = horiz.x
	velocity.z = horiz.z
	var was_air: = not is_on_floor()
	var fall_speed: = - velocity.y
	move_and_slide()

	# The fall damage was computed here and then only paid out as XP, so falling
	# has never hurt. It hurts now: same formula, applied to health.
	# 8 m/s is about a three and a half metre drop: below that a fall costs
	# nothing, which is what he asked for, and past it the damage climbs with the
	# speed he lands at
	if was_air and is_on_floor() and fall_speed > 8.0:
		var dmg: = (fall_speed - 8.0) * 5.0
		if stats != null:
			dmg *= stats.fall_damage_multiplier()
			stats.add_xp("strength", clamp(dmg * 1.6, 0.0, 30.0))
		damage(dmg, "fall %.1f m/s" % fall_speed)

	# Being hit by the car: he has to be on foot, the car has to be moving, and
	# the cooldown stops one bumper from charging him for the whole slide.
	if _hit_cooldown > 0.0:
		_hit_cooldown -= delta
	if not in_car and car != null and _hit_cooldown <= 0.0:
		var cs: float = float(car.get("speed_kmh")) if car.get("speed_kmh") != null else 0.0
		# a car creeping past him at walking pace is not a hit; a car doing forty is
		if cs > 15.0 and global_position.distance_to(car.global_position) < 3.2:
			_hit_cooldown = 0.8
			damage(clampf((cs - 10.0) * 0.9, 5.0, 60.0), "car %.0f km/h" % cs)
	dbg = "mag %.2f tgt %.2f wish %s acc %.1f" % [mag, target_speed, wish, accel]
	speed_now = Vector2(velocity.x, velocity.z).length()
	distance_walked += speed_now * delta
	if sprinting:
		distance_sprinted += speed_now * delta
		if stats != null:
			stats.add_xp("stamina", 0.35 * delta)
	elif speed_now > 0.3 and speed_now < 2.2:
		if stats != null:
			stats.add_xp("stealth", 0.12 * delta)

	_animate(delta)


	_near_car = car != null and is_instance_valid(car) and global_position.distance_to(car.global_position) < Spec.PED_ENTER_RANGE and global_position.y < 100.0
	street_idx = - 1
	if city != null and is_instance_valid(city) and city.has_method("street_car_near"):
		street_idx = int(city.street_car_near(global_position, Spec.PED_ENTER_RANGE + 1.2))
	var tgt: Dictionary = {}
	if places != null:
		tgt = places.target_near(global_position)
	near_label = String(tgt.get("label_key", "")) if not tgt.is_empty() else ""
	near_dyn = String(tgt.get("label_dyn", "")) if not tgt.is_empty() else ""
	# standing next to a parked street car says what the button will do, unless
	# a door or his own car has the button first
	if tgt.is_empty() and not _near_car and street_idx >= 0:
		near_label = "prompt_enter"
	if pad != null:
		pad.set_interact_available(_near_car or not tgt.is_empty() or street_idx >= 0)
	if _interact_pressed():
		if not tgt.is_empty():
			_use_target(tgt)
		elif _near_car:
			enter_car()
		elif street_idx >= 0:
			wants_street.emit(street_idx)

func _use_target(tgt: Dictionary) -> void :
	if String(tgt["kind"]) == "door":
		if bool(tgt.get("locked", false)):
			return
		places.use_door(tgt["door"])
	elif String(tgt["kind"]) == "property":
		if properties != null:
			properties.use(String(tgt["id"]))
	else:
		var id: = String(tgt["prop"]["id"])
		if Jobs.offers(id):
			Jobs.offer(id)
			return
		var lines: Array = Story.lines_for(id)
		dialog.show_lines(Story.speaker(id), lines)
		await dialog.finished
		Story.talk_done(id)

var ual: Node3D = null
var ual_ap: AnimationPlayer = null
var ual_idle: = ""
var ual_walk: = ""
var ual_jog: = ""

func _setup_ual_avatar() -> void :


	var av: = Avatar.make_camper()
	if av == null:
		return
	ual = av
	add_child(ual)
	ual_ap = Avatar.player_of(av)
	if ual_ap == null or not ual_ap.has_animation("Idle"):
		ual.queue_free()
		ual = null
		ual_ap = null
		return
	ual_idle = "Idle"
	ual_walk = "Walk"
	ual_jog = "Jog_Fwd"
	rig.visible = false
	ual_ap.play(ual_idle)

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var ap: = _find_ap(c)
		if ap != null:
			return ap
	return null

func _animate(delta: float) -> void :
	if ual_ap != null:
		var want: = ual_idle
		var rate: = 1.0
		if is_on_floor() and speed_now > 0.12:
			if speed_now > 2.4:
				want = ual_jog
				rate = clamp(speed_now / 4.2, 0.55, 1.8)
			else:
				want = ual_walk
				rate = clamp(speed_now / 1.6, 0.5, 1.3)
		if ual_ap.current_animation != want:
			ual_ap.play(want, 0.15)
		ual_ap.speed_scale = rate
		return
	if rig == null:
		return
	var stride: float = lerp(Spec.PED_STRIDE_WALK, Spec.PED_STRIDE_SPRINT, clamp((speed_now - 1.5) / 5.5, 0.0, 1.0))
	var amp: float = clamp(speed_now / 5.0, 0.0, 1.0) * 0.9
	if is_on_floor() and speed_now > 0.12:
		_phase += delta * (speed_now / (stride * 2.0)) * TAU
		var s: = sin(_phase)
		rig.leg_l.rotation.x = s * amp
		rig.leg_r.rotation.x = - s * amp
		rig.knee_l.rotation.x = max(0.0, - s) * amp * 1.5
		rig.knee_r.rotation.x = max(0.0, s) * amp * 1.5
		rig.arm_l.rotation.x = - s * amp * 0.65
		rig.arm_r.rotation.x = s * amp * 0.65
		rig.pelvis.position.y = HumanRig.HIP_Y + abs(s) * 0.035 - 0.012
		rig.rotation.x = - clamp(speed_now / 8.0, 0.0, 1.0) * 0.13
		rig.rotation.z = 0.0
	elif not is_on_floor():
		rig.leg_l.rotation.x = -0.45
		rig.leg_r.rotation.x = 0.25
		rig.knee_l.rotation.x = 0.9
		rig.knee_r.rotation.x = 0.35
		rig.arm_l.rotation.x = -0.8
		rig.arm_r.rotation.x = -0.8
		rig.pelvis.position.y = HumanRig.HIP_Y
		rig.rotation.x = 0.0
	else:

		_idle_t += delta
		_phase = lerp(_phase, 0.0, clamp(delta * 6.0, 0.0, 1.0))
		rig.leg_l.rotation.x = lerp(rig.leg_l.rotation.x, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		rig.leg_r.rotation.x = lerp(rig.leg_r.rotation.x, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		rig.knee_l.rotation.x = lerp(rig.knee_l.rotation.x, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		rig.knee_r.rotation.x = lerp(rig.knee_r.rotation.x, 0.0, clamp(delta * 8.0, 0.0, 1.0))
		rig.arm_l.rotation.x = sin(_idle_t * 1.4) * 0.03
		rig.arm_r.rotation.x = - sin(_idle_t * 1.4) * 0.03
		rig.pelvis.position.y = HumanRig.HIP_Y + sin(_idle_t * 1.4) * 0.006
		rig.rotation.x = 0.0

func enter_car() -> void :
	if in_car or car == null:
		return
	in_car = true
	enter_frame = Engine.get_process_frames()
	visible = false
	set_physics_process(false)
	velocity = Vector3.ZERO
	if car.has_method("set_driver"):
		car.set_driver(true)
	entered_car.emit()

func exit_car() -> void :
	if not in_car:
		return
	in_car = false
	if car != null and car.has_method("set_driver"):
		car.set_driver(false)
	var side: = car.global_transform.basis.x * -1.25
	var p: Vector3 = car.global_position + side
	global_position = Vector3(p.x, car.global_position.y - 0.55, p.z)
	rotation.y = car.rotation.y + PI * 0.5
	reset_physics_interpolation()
	visible = true
	set_physics_process(true)
	velocity = Vector3.ZERO
	exited_car.emit()
