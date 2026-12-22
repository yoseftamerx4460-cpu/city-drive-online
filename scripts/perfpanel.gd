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
	for n in _by_script("human.gd"):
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
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 20)
	_lbl.add_theme_color_override("font_color", Color(1, 1, 0.6))
	_box.add_child(_lbl)
	for r in rows:
		var b: Button = Button.new()
		b.text = String(r[1])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(230, 42)
		var key: String = String(r[0])
		b.toggled.connect( func(t: bool) -> void :
			on[key] = t
			apply())
		_box.add_child(b)
	var cl: Button = Button.new()
	cl.text = "reset"
	cl.custom_minimum_size = Vector2(230, 42)
	cl.pressed.connect( func() -> void :
		on.clear()
		apply())
	_box.add_child(cl)
	apply()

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
