extends CanvasLayer
# Every render suspect on one panel, each row showing the frame cost while it is on.
# Built for the phone: one tap per suspect instead of a session of guessing. The same
# rows drive the headless matrix on the test box (`--perfmatrix`), so a number taken
# there and a number taken here are produced by identical code.

var main: Node = null
var on: Dictionary = {}
var rows: Array = [
	["kit", "hide kit"],
	["far", "hide far city"],
	["standin", "hide stand-ins"],
	["mm", "hide multimesh"],
	["cars", "hide cars"],
	["people", "hide people"],
	["res10", "scale 1.0"],
	["res04", "scale 0.4"],
	["res025", "scale 0.25"],
	["unshaded", "unshaded"],
	["lights", "lights off"],
	["sky", "solid sky"],
	["phys1", "physics steps 1"],
]
var _saved_mats: Dictionary = {}
var _sky_env: Environment = null
var _sky_bg: int = 0
var _sky_col: Color = Color.BLACK
var _lbl: Label = null
var _box: VBoxContainer = null
var _acc: float = 0.0
var _n: int = 0
var _ms: float = 0.0
var _cache: Dictionary = {}

func _ready() -> void :
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

func _nodes(prefix: String) -> Array :
	if _cache.has(prefix):
		return _cache[prefix]
	var out: Array = []
	for n in main.find_children("*", "Node3D", true, false):
		if String(n.name).begins_with(prefix):
			out.append(n)
	_cache[prefix] = out
	return out

func _by_script(part: String) -> Array :
	if _cache.has(part):
		return _cache[part]
	var out: Array = []
	for n in main.find_children("*", "", true, false):
		var sc: Object = n.get_script()
		if sc != null and String((sc as Script).resource_path).ends_with(part):
			out.append(n)
	_cache[part] = out
	return out

func apply() -> void :
	if main == null:
		return
	var kit_on: bool = not bool(on.get("kit", false))
	for n in _nodes("Kit_"):
		(n as Node3D).visible = kit_on
	var far_on: bool = not bool(on.get("far", false))
	for n in _nodes("Far_"):
		(n as Node3D).visible = far_on
	var st_on: bool = not bool(on.get("standin", false))
	for n in _nodes("FarCoarse_"):
		(n as Node3D).visible = st_on
	var mm_on: bool = not bool(on.get("mm", false))
	for n in main.find_children("*", "MultiMeshInstance3D", true, false):
		(n as Node3D).visible = mm_on
	var cars_on: bool = not bool(on.get("cars", false))
	for n in _by_script("car.gd"):
		(n as Node3D).visible = cars_on
	var ppl_on: bool = not bool(on.get("people", false))
	# the player's own fallback rig is a human.gd node too, and it is meant to be
	# hidden the moment the real character model loads. This loop turned it back on
	# at boot, so the blocky stand-in stood inside the Camper: a tan box for its
	# torso and a black box for its hair, which is what he saw on his own back.
	var prig: Node = null
	if main.get("player") != null:
		prig = (main.get("player") as Node).get("rig")
	for n in _by_script("human.gd"):
		if n == prig:
			continue
		(n as Node3D).visible = ppl_on
	var vp: Viewport = main.get_viewport()
	var base_scale: float = 1.0 if String(main.get("_quality")) == "high" else 0.8
	if bool(on.get("res10", false)):
		vp.scaling_3d_scale = 1.0
	elif bool(on.get("res04", false)):
		vp.scaling_3d_scale = 0.4
	elif bool(on.get("res025", false)):
		vp.scaling_3d_scale = 0.25
	else:
		vp.scaling_3d_scale = base_scale
	if bool(on.get("unshaded", false)):
		if _saved_mats.is_empty():
			var flat: StandardMaterial3D = StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.vertex_color_use_as_albedo = true
			for n in main.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = n as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				var keep: Array = []
				for si in range(mi.mesh.get_surface_count()):
					keep.append(mi.get_surface_override_material(si))
					mi.set_surface_override_material(si, flat)
				_saved_mats[mi] = keep
	elif not _saved_mats.is_empty():
		for mi in _saved_mats.keys():
			if not is_instance_valid(mi):
				continue
			var keep2: Array = _saved_mats[mi]
			for si in range(keep2.size()):
				(mi as MeshInstance3D).set_surface_override_material(si, keep2[si])
		_saved_mats.clear()
	if bool(on.get("phys1", false)):
		Engine.max_physics_steps_per_frame = 1
	else:
		# restore what the project is configured for, not a hardcoded 8: the cap
		# lives in project settings now and this used to undo it every startup
		Engine.max_physics_steps_per_frame = int(ProjectSettings.get_setting(
			"physics/common/max_physics_steps_per_frame", 8))
	var lights_on: bool = not bool(on.get("lights", false))
	for ln in main.find_children("*", "Light3D", true, false):
		(ln as Light3D).visible = lights_on
	if bool(on.get("sky", false)):
		for n in main.find_children("*", "WorldEnvironment", true, false):
			var we: WorldEnvironment = n as WorldEnvironment
			if we == null or we.environment == null:
				continue
			if _sky_env == null:
				_sky_env = we.environment
				_sky_bg = we.environment.background_mode
				_sky_col = we.environment.background_color
			we.environment.background_mode = Environment.BG_COLOR
			we.environment.background_color = Color(0.35, 0.45, 0.6)
	elif _sky_env != null:
		_sky_env.background_mode = _sky_bg
		_sky_env.background_color = _sky_col
		_sky_env = null

func _readout() -> String :
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return "%.0f ms  |  %d prims  |  %d draws  |  scale %.2f" % [_ms, prims, draws, main.get_viewport().scaling_3d_scale]

func _process(d: float) -> void :
	if main == null:
		return
	_acc += d
	_n += 1
	if _acc >= 0.25:
		_ms = _acc / float(maxi(_n, 1)) * 1000.0
		_acc = 0.0
		_n = 0
		if _lbl != null:
			_lbl.text = _readout()

func open() -> void :
	if _box != null:
		visible = not visible
		return
	_box = VBoxContainer.new()
	_box.position = Vector2(24, 110)
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 18)
	_lbl.add_theme_color_override("font_color", Color(1, 1, 0.6))
	_box.add_child(_lbl)
	var ab: Button = Button.new()
	ab.text = "AUTO"
	ab.custom_minimum_size = Vector2(120, 44)
	ab.pressed.connect( func() -> void : auto())
	_box.add_child(ab)
	# One tap answers "how much of the frame is the traffic": measures the pre-draw
	# segment with the traffic running, then with its per-frame work switched off,
	# and shows both numbers. The traffic stands still for about three seconds at
	# ten frames a second while it does it.
	var fb: Button = Button.new()
	fb.text = "PRE"
	fb.custom_minimum_size = Vector2(120, 44)
	fb.pressed.connect( func() -> void : pre_test())
	_box.add_child(fb)
	apply()


# One tap instead of twelve. Walks every state, returns to baseline between each,
# and measures the way a frame time has to be measured on a phone that throttles:
# throw the first 30 frames away, take 120, report median and 90th percentile.
var _auto_busy: bool = false
var _auto_log: Array = []
var _auto_lbl: Label = null

func pre_test() -> void :
	if _auto_busy:
		return
	_auto_busy = true
	var life: Node = main.call("_life_node")
	var fs: Node = main.get_node_or_null("FrameSplit")
	if life == null or fs == null:
		_auto_busy = false
		return
	var a: Array = []
	for i in range(40):
		await get_tree().process_frame
		a.append(float(fs.pre_ms))
	a.sort()
	var on_med: float = float(a[a.size() / 2])
	life.set_process(false)
	var b: Array = []
	for i in range(40):
		await get_tree().process_frame
		b.append(float(fs.pre_ms))
	b.sort()
	var off_med: float = float(b[b.size() / 2])
	life.set_process(true)
	_auto_busy = false
	var msg: String = "pre %.1f ms   traffic off %.1f ms" % [on_med, off_med]
	_auto_log.append(msg)
	if _lbl != null:
		_lbl.text = msg

func _sample(frames: int) -> Array :
	# delta is clamped by the physics step cap, so a slow frame cannot be measured
	# with it. Stamp the wall clock instead.
	var xs: Array = []
	var prev: int = Time.get_ticks_usec()
	for i in range(frames):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		xs.append(float(now - prev) / 1000.0)
		prev = now
	xs.sort()
	return xs

func _stats(xs: Array) -> Array :
	if xs.size() == 0:
		return [0.0, 0.0]
	var med: float = float(xs[int(floor(float(xs.size()) * 0.5))])
	var p90: float = float(xs[mini(int(floor(float(xs.size()) * 0.9)), xs.size() - 1)])
	return [med, p90]

func _line(tag: String, xs: Array) -> String :
	var st: Array = _stats(xs)
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return "%s  med %.0f ms  p90 %.0f ms  %d prims  %d draws" % [tag, float(st[0]), float(st[1]), prims, draws]

func auto() -> void :
	if _auto_busy or main == null:
		return
	_auto_busy = true
	Engine.max_fps = 0
	if _auto_lbl == null:
		_auto_lbl = Label.new()
		_auto_lbl.add_theme_font_size_override("font_size", 15)
		_auto_lbl.add_theme_color_override("font_color", Color(0.85, 1, 0.85))
		_auto_lbl.position = Vector2(200, 160)
		add_child(_auto_lbl)
	_auto_log.clear()
	var keys: Array = []
	for r in rows:
		keys.append(String(r[0]))
	on.clear()
	apply()
	await _sample(30)
	var base1: Array = await _sample(120)
	_auto_log.append(_line("baseline A", base1))
	_auto_lbl.text = "\n".join(_auto_log)
	for k in keys:
		on.clear()
		on[String(k)] = true
		apply()
		await _sample(30)
		var xs: Array = await _sample(120)
		_auto_log.append(_line(String(k), xs))
		_auto_lbl.text = "\n".join(_auto_log)
		on.clear()
		apply()
		await _sample(30)
	on.clear()
	apply()
	await _sample(30)
	var base2: Array = await _sample(120)
	_auto_log.append(_line("baseline B", base2))
	var s1: Array = _stats(base1)
	var s2: Array = _stats(base2)
	var drift: float = absf(float(s2[0]) - float(s1[0])) / maxf(float(s1[0]), 1.0)
	_auto_log.append("drift %.1f%% %s" % [drift * 100.0, "OK" if drift < 0.10 else "THROTTLED - redo cool"])
	_auto_lbl.text = "\n".join(_auto_log)
	var f: FileAccess = FileAccess.open("user://perfauto.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_auto_log))
		f.close()
	_auto_busy = false

func measure(keys: Array, frames: int) -> void :
	for k in keys:
		on.clear()
		if String(k) != "base":
			on[String(k)] = true
		apply()
		for i in range(6):
			await get_tree().process_frame
		var acc: float = 0.0
		var n: int = 0
		var prims: int = 0
		var draws: int = 0
		for i in range(frames):
			await get_tree().process_frame
			acc += get_process_delta_time()
			n += 1
			prims = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		print("MATRIX %s prims=%d draws=%d ms=%.1f" % [String(k), prims, draws, acc / float(maxi(n, 1)) * 1000.0])
	on.clear()
	apply()
