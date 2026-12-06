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
