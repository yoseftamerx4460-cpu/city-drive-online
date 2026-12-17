extends Node3D




const HIP_Y: = 0.98
const THIGH: = 0.46
const SHIN: = 0.45
const UPPER_ARM: = 0.3
const FOREARM: = 0.28

var pelvis: Node3D
var torso: MeshInstance3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D

var _skin: = Color(0.76, 0.58, 0.44)
var _jacket: = Color(0.1, 0.28, 0.42)
var _jeans: = Color(0.16, 0.2, 0.3)
var _shoe: = Color(0.88, 0.88, 0.86)
var _hair: = Color(0.06, 0.05, 0.05)

func _mat(c: Color, rough: = 0.85, metal: = 0.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _capsule(parent: Node3D, r: float, h: float, y: float, m: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var cm: = CapsuleMesh.new()
	cm.radius = r
	cm.height = max(h, r * 2.0 + 0.001)
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = m
	mi.position = Vector3(0, y, 0)
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func set_look(look: Dictionary) -> void :
	if look.has("skin"):
		_skin = Color.html(str(look["skin"]))
	if look.has("jacket"):
		_jacket = Color.html(str(look["jacket"]))
	if look.has("jeans"):
		_jeans = Color.html(str(look["jeans"]))
	if look.has("shoe"):
		_shoe = Color.html(str(look["shoe"]))
	if look.has("hair"):
		_hair = Color.html(str(look["hair"]))
	build()

func current_look() -> Dictionary:
	return {"skin": _skin.to_html(), "jacket": _jacket.to_html(), "jeans": _jeans.to_html(), "shoe": _shoe.to_html(), "hair": _hair.to_html()}

func build() -> void :
	for c in get_children():
		remove_child(c)
		c.free()
	var skin_m: = _mat(_skin, 0.75)
	var jacket_m: = _mat(_jacket, 0.7)
	var jeans_m: = _mat(_jeans, 0.85)
	var shoe_m: = _mat(_shoe, 0.6)
	var hair_m: = _mat(_hair, 0.55)

	pelvis = Node3D.new()
	pelvis.position = Vector3(0, HIP_Y, 0)
	add_child(pelvis)


	_capsule(pelvis, 0.2, 0.62, 0.31, jacket_m)
	_box(pelvis, Vector3(0.4, 0.2, 0.24), Vector3(0, 0.5, 0), jacket_m)
	_box(pelvis, Vector3(0.34, 0.16, 0.22), Vector3(0, 0.04, 0), jeans_m)
	_box(pelvis, Vector3(0.13, 0.18, 0.06), Vector3(0, 0.36, -0.2), _mat(Color(0.9, 0.9, 0.92), 0.8))


	head = Node3D.new()
	head.position = Vector3(0, 0.66, 0)
	pelvis.add_child(head)
	_capsule(head, 0.055, 0.1, 0.02, skin_m)
	_sphere(head, 0.115, Vector3(0, 0.13, 0), skin_m)
	# the hair follows the skull: a flattened sphere, not a box. A box on a round
	# head reads as a slab or a brim the moment a camera gets close to it.
	var hcap: = _sphere(head, 0.121, Vector3(0, 0.162, 0.022), hair_m)
	hcap.scale = Vector3(1.0, 0.78, 1.0)
	_box(head, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.11, -0.12), skin_m)
	# a face, not a pale egg: two eyes under two brows. Both sit a few millimetres
	# proud of the skull so they never fight the sphere for depth, and the brows
	# take the hair colour so every character's brows match his own hair.
	var eye_m: = _mat(Color(0.10, 0.09, 0.11), 0.5)
	var brow_m: = _mat(_hair.lightened(0.10), 0.6)
	for ex in [-0.043, 0.043]:
		_box(head, Vector3(0.032, 0.026, 0.018), Vector3(float(ex), 0.146, -0.098), eye_m)
		_box(head, Vector3(0.042, 0.016, 0.018), Vector3(float(ex), 0.176, -0.094), brow_m)


	arm_l = Node3D.new()
	arm_l.position = Vector3(0.245, 0.52, 0)
	pelvis.add_child(arm_l)
	_capsule(arm_l, 0.058, UPPER_ARM, - UPPER_ARM * 0.5, jacket_m)
	elbow_l = Node3D.new()
	elbow_l.position = Vector3(0, - UPPER_ARM, 0)
	arm_l.add_child(elbow_l)
	_capsule(elbow_l, 0.05, FOREARM, - FOREARM * 0.5, jacket_m)
	_sphere(elbow_l, 0.055, Vector3(0, - FOREARM - 0.02, 0), skin_m)

	arm_r = Node3D.new()
	arm_r.position = Vector3(-0.245, 0.52, 0)
	pelvis.add_child(arm_r)
	_capsule(arm_r, 0.058, UPPER_ARM, - UPPER_ARM * 0.5, jacket_m)
	elbow_r = Node3D.new()
	elbow_r.position = Vector3(0, - UPPER_ARM, 0)
	arm_r.add_child(elbow_r)
	_capsule(elbow_r, 0.05, FOREARM, - FOREARM * 0.5, jacket_m)
	_sphere(elbow_r, 0.055, Vector3(0, - FOREARM - 0.02, 0), skin_m)


	leg_l = Node3D.new()
	leg_l.position = Vector3(0.105, 0, 0)
	pelvis.add_child(leg_l)
	_capsule(leg_l, 0.088, THIGH, - THIGH * 0.5, jeans_m)
	knee_l = Node3D.new()
	knee_l.position = Vector3(0, - THIGH, 0)
	leg_l.add_child(knee_l)
	_capsule(knee_l, 0.068, SHIN, - SHIN * 0.5, jeans_m)
	_box(knee_l, Vector3(0.11, 0.08, 0.26), Vector3(0, - SHIN - 0.02, -0.05), shoe_m)

	leg_r = Node3D.new()
	leg_r.position = Vector3(-0.105, 0, 0)
	pelvis.add_child(leg_r)
	_capsule(leg_r, 0.088, THIGH, - THIGH * 0.5, jeans_m)
	knee_r = Node3D.new()
	knee_r.position = Vector3(0, - THIGH, 0)
	leg_r.add_child(knee_r)
	_capsule(knee_r, 0.068, SHIN, - SHIN * 0.5, jeans_m)
	_box(knee_r, Vector3(0.11, 0.08, 0.26), Vector3(0, - SHIN - 0.02, -0.05), shoe_m)

	pose_stand()

func pose_stand() -> void :
	arm_l.rotation = Vector3(0, 0, 0.06)
	arm_r.rotation = Vector3(0, 0, -0.06)
	elbow_l.rotation = Vector3(0, 0, 0)
	elbow_r.rotation = Vector3(0, 0, 0)
	leg_l.rotation = Vector3.ZERO
	leg_r.rotation = Vector3.ZERO
	knee_l.rotation = Vector3.ZERO
	knee_r.rotation = Vector3.ZERO
	pelvis.position.y = HIP_Y


func pose_seated() -> void :
	pelvis.position.y = HIP_Y
	leg_l.rotation = Vector3(-1.32, 0, 0.04)
	leg_r.rotation = Vector3(-1.32, 0, -0.04)
	knee_l.rotation = Vector3(1.3, 0, 0)
	knee_r.rotation = Vector3(1.3, 0, 0)
	arm_l.rotation = Vector3(-0.95, 0, 0.22)
	arm_r.rotation = Vector3(-0.95, 0, -0.22)
	elbow_l.rotation = Vector3(-0.55, 0, 0)
	elbow_r.rotation = Vector3(-0.55, 0, 0)
