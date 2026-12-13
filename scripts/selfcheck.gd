extends Node






var m: Node3D
var _null_by_parent: Dictionary = {}
var fails: int = 0
var rng: = RandomNumberGenerator.new()

func _chk(name: String, ok: bool, detail: String = "") -> void :
	if not ok:
		fails += 1
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", " ", detail)

func _frames(n: int) -> void :
	for i in range(n):
		await get_tree().physics_frame

func _arg(key: String, dflt: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.substr(key.length() + 1))
	return dflt

func run(main: Node3D) -> void :
	m = main
	var seed_v: int = _arg("seed", 1234)
	var secs: int = _arg("secs", 20)
	rng.seed = seed_v
	print("SELFCHECK seed=", seed_v, " secs=", secs)
	await _frames(30)
	_scene_audit()
	_null_refs()
	_ground_under_spawns()
	var orphans0: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes0: int = get_tree().get_node_count()
	await _settle_car()
	await _highspeed_wall()
	await _fuzz_car(secs)
	await _fuzz_foot(secs)
	await _frames(60)
	var orphans1: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes1: int = get_tree().get_node_count()
	_chk("orphan_nodes_stable", orphans1 <= orphans0 + 2, "before=%d after=%d" % [orphans0, orphans1])
	_chk("node_count_stable", nodes1 <= nodes0 + 40, "before=%d after=%d" % [nodes0, nodes1])
	print("SELFCHECK RESULT n_fail=", fails)
	get_tree().quit(1 if fails > 0 else 0)

func _scene_audit() -> void :
	var bad_xf: int = 0
	var null_mesh: int = 0
	var null_shape: int = 0
	var meshes: int = 0
	var total: int = 0
	var stack: Array[Node] = [m]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		total += 1
		for c in n.get_children():
			stack.append(c)
		if n is Node3D:
			var g: Vector3 = (n as Node3D).global_position
			if not (is_finite(g.x) and is_finite(g.y) and is_finite(g.z)):
				bad_xf += 1
		if n is MeshInstance3D:
			meshes += 1
			if (n as MeshInstance3D).mesh == null:
				null_mesh += 1
				var pn: String = "?" if n.get_parent() == null else String(n.get_parent().name)
				_null_by_parent[pn] = int(_null_by_parent.get(pn, 0)) + 1
		if n is CollisionShape3D and (n as CollisionShape3D).shape == null:
			null_shape += 1
	_chk("scene_transforms_finite", bad_xf == 0, "bad=%d of %d nodes" % [bad_xf, total])
	_chk("no_null_meshes", null_mesh == 0, "null=%d of %d meshes" % [null_mesh, meshes])
	if not _null_by_parent.is_empty():
		var pairs: Array = _null_by_parent.keys()
		pairs.sort_custom(func(a, b): return int(_null_by_parent[a]) > int(_null_by_parent[b]))
		for k in pairs.slice(0, 8):
			print("NULLMESH parent=", k, " count=", _null_by_parent[k])
	_chk("no_null_collision_shapes", null_shape == 0, "null=%d" % null_shape)

func _null_refs() -> void :
	var req: Array[String] = ["city", "car", "player", "cam", "hud", "places", "props", "dialog", "map"]
	var missing: Array[String] = []
	for k in req:
		if m.get(k) == null:
			missing.append(k)
	_chk("main_refs_set", missing.is_empty(), str(missing))
	_chk("player_car_link", m.player.car == m.car and m.car.player == m.player)
	_chk("autoloads_present", get_node_or_null("/root/Story") != null and get_node_or_null("/root/Pad") != null and get_node_or_null("/root/Locale") != null)

func _ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var q: = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = exclude
	return m.get_world_3d().direct_space_state.intersect_ray(q)

func _ground_under_spawns() -> void :
	for nm in ["car", "player"]:
		var node: Node3D = m.get(nm)
		var p: Vector3 = node.global_position
		var ex: Array[RID] = []
		if node is CollisionObject3D:
			ex.append((node as CollisionObject3D).get_rid())
		var h: Dictionary = _ray(p + Vector3(0, 3, 0), p + Vector3(0, -30, 0), ex)
		_chk("ground_under_" + nm, not h.is_empty() and absf((h["position"] as Vector3).y - p.y) < 3.0, "y=%.2f" % p.y)

func _settle_car() -> void :
	var c: RigidBody3D = m.car
	var y0: float = c.global_position.y
	await _frames(120)
	var p: Vector3 = c.global_position
	_chk("car_settles", is_finite(p.y) and absf(p.y - y0) < 1.5 and c.linear_velocity.length() < 3.0, "dy=%.2f v=%.2f" % [p.y - y0, c.linear_velocity.length()])

func _highspeed_wall() -> void :

	var c: RigidBody3D = m.car
	var origin: Vector3 = c.global_position + Vector3(0, 0.7, 0)
	var best_d: float = 1000000000.0
	var best_dir: Vector3 = Vector3.ZERO
	for ang in range(0, 360, 15):
		var dir: Vector3 = Vector3(sin(deg_to_rad(float(ang))), 0, cos(deg_to_rad(float(ang))))
		var h: Dictionary = _ray(origin, origin + dir * 80.0, [c.get_rid()])
		if not h.is_empty() and (h["normal"] as Vector3).y < 0.3:
			var d: float = origin.distance_to(h["position"])
			if d < best_d and d > 25.0:
				best_d = d
				best_dir = dir
	if best_dir == Vector3.ZERO:
		print("INFO highspeed_wall: no wall 25-80 m away, skipped")
		return
	var wall_pt: Vector3 = origin + best_dir * best_d
	if "negctl" in OS.get_cmdline_user_args():
		c.collision_mask = 0
	c.linear_velocity = best_dir * 45.0
	c.look_at(c.global_position + best_dir, Vector3.UP)
	c.linear_velocity = best_dir * 45.0
	var prev: Vector3 = c.global_position + Vector3(0, 0.7, 0)
	var crossings: int = 0
	var passed: bool = false
	for i in range(150):
		await get_tree().physics_frame
		var cur: Vector3 = c.global_position + Vector3(0, 0.7, 0)
		if _swept_hit(c.get_rid(), prev, cur):
			crossings += 1
		prev = cur
		if (cur - origin).dot(best_dir) > best_d + 3.0:
			passed = true
	_chk("highspeed_wall_no_tunneling", crossings == 0 and not passed, "wall_at=%.0fm crossings=%d passed=%s" % [best_d, crossings, str(passed)])
	c.collision_mask = 1
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	var sp: Vector3 = m.city.spawn_point()
	c.global_position = sp
	c.reset_physics_interpolation()
	await _frames(60)
	wall_pt = wall_pt

func _swept_hit(body_rid: RID, a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < 0.05:
		return false
	var h: Dictionary = _ray(a, b, [body_rid])
	if h.is_empty():
		return false
	var nrm: Vector3 = h["normal"]
	return nrm.y < 0.5

func _fuzz_car(secs: int) -> void :
	var pad: Node = get_node("/root/Pad")
	var c: RigidBody3D = m.car
	m.game_active = true
	m.player.enter_car()
	await _frames(10)
	var tunnels: int = 0
	var nan_frames: int = 0
	var underground: int = 0
	var flips: int = 0
	var vmax: float = 0.0
	var prev: Vector3 = c.global_position + Vector3(0, 0.5, 0)
	var steer: float = 0.0
	var thr: float = 1.0
	var hand: bool = false
	for i in range(secs * 60):
		if i % 30 == 0:
			steer = rng.randf_range(-1.0, 1.0)
			thr = [1.0, 1.0, 1.0, -1.0, 0.0][rng.randi() % 5]
			hand = rng.randf() < 0.1
		pad.steer = steer
		pad.throttle = thr
		pad.handbrake = hand
		await get_tree().physics_frame
		var p: Vector3 = c.global_position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			nan_frames += 1
			continue
		var cur: Vector3 = p + Vector3(0, 0.5, 0)
		if _swept_hit(c.get_rid(), prev, cur):
			tunnels += 1
		prev = cur
		if p.y < -5.0:
			underground += 1
		if c.global_transform.basis.y.y < 0.0:
			flips += 1
		vmax = maxf(vmax, c.linear_velocity.length())
	pad.steer = 0.0
	pad.throttle = 0.0
	pad.handbrake = false
	_chk("car_fuzz_finite", nan_frames == 0, "nan_frames=%d" % nan_frames)
	_chk("car_fuzz_no_tunneling", tunnels == 0, "swept_wall_crossings=%d" % tunnels)
	_chk("car_fuzz_stays_above_ground", underground == 0, "frames_below=%d" % underground)
	_chk("car_fuzz_speed_sane", vmax < 90.0, "vmax=%.1f m/s" % vmax)
	print("INFO car_fuzz flipped_frames=", flips, " end=", c.global_position)
	m.player.exit_car()
	await _frames(30)

func _fuzz_foot(secs: int) -> void :
	var pad: Node = get_node("/root/Pad")
	var pl: CharacterBody3D = m.player
	m.game_active = true
	pl.frozen = false
	var tunnels: int = 0
	var nan_frames: int = 0
	var underground: int = 0
	var prev: Vector3 = pl.global_position + Vector3(0, 0.9, 0)
	var vec: Vector2 = Vector2.ZERO
	for i in range(secs * 60):
		if i % 20 == 0:
			vec = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).limit_length(1.0)
			pad.run_held = rng.randf() < 0.4
			if rng.randf() < 0.15:
				pad.jump_tapped = true
		pad.move_vec = vec
		await get_tree().physics_frame
		var p: Vector3 = pl.global_position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			nan_frames += 1
			continue
		var cur: Vector3 = p + Vector3(0, 0.9, 0)
		if _swept_hit(pl.get_rid(), prev, cur):
			tunnels += 1
		prev = cur
		if p.y < -5.0:
			underground += 1
	pad.move_vec = Vector2.ZERO
	pad.run_held = false
	_chk("foot_fuzz_finite", nan_frames == 0, "nan_frames=%d" % nan_frames)
	_chk("foot_fuzz_no_tunneling", tunnels == 0, "swept_wall_crossings=%d" % tunnels)
	_chk("foot_fuzz_stays_above_ground", underground == 0, "frames_below=%d" % underground)
