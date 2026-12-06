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
	_skin(root, load("res://assets/models/people/tex_%s_%d.png" % ["female" if female else "male", variant % 6]) as Texture2D)
	return root

static func _skin(n: Node, tex: Texture2D) -> void :
	if n is MeshInstance3D and tex != null:
		var mi: = n as MeshInstance3D
		var mesh: = mi.mesh
		if mesh != null and (String(mi.name).to_lower().begins_with("superhero")):
			for s in range(mesh.get_surface_count()):
				var m: = mesh.surface_get_material(s)
				if m is StandardMaterial3D:
					var d: = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					d.albedo_texture = tex
					d.albedo_color = Color.WHITE
					mi.set_surface_override_material(s, d)
	for c in n.get_children():
		_skin(c, tex)

static func player_of(root: Node) -> AnimationPlayer:
	return root.get_node_or_null("AnimPlayer") as AnimationPlayer
