class_name Avatar
extends RefCounted



static var _lib: AnimationLibrary = null

static func make(female: bool, variant: int) -> Node3D:
	var ps: PackedScene = load("res://assets/models/people/person_%s.glb" % ("Female" if female else "Male"))
	if ps == null:
		return null
	var root: Node3D = ps.instantiate() as Node3D
	if root == null:
		return null
	if _lib == null:
		_lib = load("res://assets/models/people/anims.res") as AnimationLibrary
	var ap: = AnimationPlayer.new()
	ap.name = "AnimPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	if _lib != null:
		ap.add_animation_library("", _lib)
	_skin(root, load("res://assets/models/people/tex_%s_%d.png" % ["female" if female else "male", variant % 6]) as Texture2D, variant)
	return root

# the player is made with variant 1, so that one is the blue shirt from his video
const SHIRT_COLOURS: Array = [Color(0.55, 0.16, 0.16), Color(0.13, 0.26, 0.52), Color(0.20, 0.34, 0.22), Color(0.62, 0.55, 0.24), Color(0.28, 0.28, 0.31), Color(0.42, 0.22, 0.40)]

static func _skin(n: Node, tex: Texture2D, variant: int = 0) -> void :
	# the avatar textures in the project are placeholder stubs, so the body would
	# render as bare skin. Colour the body by height instead: shoes, trousers,
	# shirt, and skin above the collar and on the hands.
	if n is MeshInstance3D:
		var mi: = n as MeshInstance3D
		var mesh: = mi.mesh
		if mesh != null and (String(mi.name).to_lower().begins_with("superhero")):
			var ab: AABB = mesh.get_aabb()
			var h: float = maxf(ab.size.y, 0.001)
			var sh: = Shader.new()
			sh.code = CLOTH_SHADER
			var sm: = ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("y_feet", ab.position.y)
			sm.set_shader_parameter("y_h", h)
			sm.set_shader_parameter("x_half", maxf(ab.size.x, ab.size.z) * 0.5)
			sm.set_shader_parameter("c_shirt", SHIRT_COLOURS[variant % SHIRT_COLOURS.size()])
			sm.set_shader_parameter("hand_x", h * 0.133)
			mi.material_override = sm
	for c in n.get_children():
		_skin(c, tex, variant)


const CLOTH_SHADER: String = """
shader_type spatial;
render_mode cull_back;
uniform float y_feet = 0.0;
uniform float y_h = 1.8;
uniform float x_half = 0.3;
uniform float hand_x = 0.2;
uniform vec3 c_shirt : source_color = vec3(0.13, 0.26, 0.52);
uniform vec3 c_trousers : source_color = vec3(0.15, 0.16, 0.19);
uniform vec3 c_skin : source_color = vec3(0.72, 0.53, 0.40);
uniform vec3 c_shoes : source_color = vec3(0.05, 0.05, 0.06);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float y = (lp.y - y_feet) / max(y_h, 0.001);
	vec3 col = c_shirt;
	if (y < 0.075) {
		col = c_shoes;
	} else if (y < 0.52) {
		col = c_trousers;
	} else if (y > 0.82) {
		col = c_skin;
	}
	// hands hang at the sides below the shoulder line
	if (y > 0.36 && y < 0.68 && abs(lp.x) > hand_x) {
		col = c_skin;
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
"""

static func player_of(root: Node) -> AnimationPlayer:
	return root.get_node_or_null("AnimPlayer") as AnimationPlayer

static func _local_aabb(n: Node, acc: Transform3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var t: Transform3D = acc
	if n is Node3D:
		t = acc * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var a: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		box = a
		first = false
	for c in n.get_children():
		var b: AABB = _local_aabb(c, t)
		if b.size != Vector3.ZERO:
			box = b if first else box.merge(b)
			first = false
	return box

static func _still_pose(src: Animation) -> Animation:
	# the Camper ships Walk and Run only and player.gd wants an Idle. Averaging
	# the walk at the start and half a cycle in gives a standing pose with the
	# legs together instead of a frozen mid stride.
	var out: Animation = Animation.new()
	out.length = 0.5
	out.loop_mode = Animation.LOOP_LINEAR
	var half: float = src.length * 0.5
	for i in src.get_track_count():
		var tt: int = src.track_get_type(i)
		var ti: int = out.add_track(tt)
		out.track_set_path(ti, src.track_get_path(i))
		if tt == Animation.TYPE_ROTATION_3D:
			var q: Quaternion = src.rotation_track_interpolate(i, 0.0).slerp(src.rotation_track_interpolate(i, half), 0.5)
			out.rotation_track_insert_key(ti, 0.0, q)
			out.rotation_track_insert_key(ti, 0.5, q)
		elif tt == Animation.TYPE_POSITION_3D:
			var p: Vector3 = (src.position_track_interpolate(i, 0.0) + src.position_track_interpolate(i, half)) * 0.5
			out.position_track_insert_key(ti, 0.0, p)
			out.position_track_insert_key(ti, 0.5, p)
		elif tt == Animation.TYPE_SCALE_3D:
			var sc: Vector3 = (src.scale_track_interpolate(i, 0.0) + src.scale_track_interpolate(i, half)) * 0.5
			out.scale_track_insert_key(ti, 0.0, sc)
			out.scale_track_insert_key(ti, 0.5, sc)
		else:
			for k in src.track_get_key_count(i):
				out.track_insert_key(ti, src.track_get_key_time(i, k), src.track_get_key_value(i, k))
	return out

static func make_camper() -> Node3D:
	# the player model main chose: the Camper, 31k tris, its own Walk and Run.
	# player.gd wants clips named Idle, Walk and Jog_Fwd, so the clips are copied
	# across under those names.
	var ps: PackedScene = load("res://assets/models/people/camper.glb")
	if ps == null:
		return null
	var root: Node3D = ps.instantiate() as Node3D
	if root == null:
		return null
	var src: AnimationPlayer = null
	for ap0 in root.find_children("*", "AnimationPlayer", true, false):
		src = ap0 as AnimationPlayer
		break
	var ab: AABB = _local_aabb(root, Transform3D())
	# camper.glb is authored in metres (its mesh bounds are 1.78 m tall) but the
	# armature carries a 0.01 node scale that the skinned render does not use, so
	# the node-space AABB reads 100x small. Trust the mesh bounds when they are
	# already human sized.
	var raw: float = 0.0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m != null:
			raw = maxf(raw, m.get_aabb().size.y)
	if raw > 1.3 and raw < 2.3:
		root.scale = Vector3.ONE
	elif ab.size.y > 0.0001:
		root.scale = Vector3.ONE * (1.8 / ab.size.y)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "AnimPlayer"
	root.add_child(player)
	player.root_node = NodePath("..")
	var lib: AnimationLibrary = AnimationLibrary.new()
	player.add_animation_library("", lib)
	if src != null:
		for clip in src.get_animation_list():
			var anim: Animation = src.get_animation(clip).duplicate()
			var nm: String = String(clip)
			if nm == "Run":
				nm = "Jog_Fwd"
			lib.add_animation(nm, anim)
	if lib.has_animation("Walk") and not lib.has_animation("Idle"):
		lib.add_animation("Idle", _still_pose(lib.get_animation("Walk")))
	if lib.has_animation("Idle"):
		player.play("Idle")
	print("CAMPER clips=", lib.get_animation_list(), " scale=", snappedf(root.scale.y, 0.01), " raw_h=", snappedf(raw, 0.01), " node_ab=", snappedf(ab.size.y, 0.001), " src_clips=", src.get_animation_list() if src != null else [])
	return root
