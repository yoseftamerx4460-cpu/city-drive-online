class_name WeaponHand
extends RefCounted

# Puts a bought gun in the player's right hand. The gun hangs off a
# BoneAttachment3D on the hand bone, so it follows the walk and run clips
# without any per frame code.

const ATT_NAME: String = "GunHand"

static func skeleton_of(player: Node3D) -> Skeleton3D:
	if player == null:
		return null
	for s in player.find_children("*", "Skeleton3D", true, false):
		return s as Skeleton3D
	return null

static func held_id(player: Node3D) -> String:
	var sk: Skeleton3D = skeleton_of(player)
	if sk == null:
		return ""
	var att: Node3D = sk.get_node_or_null(ATT_NAME)
	if att == null:
		return ""
	return String(att.get_meta("gun_id", ""))

static func release(player: Node3D) -> void :
	var sk: Skeleton3D = skeleton_of(player)
	if sk == null:
		return
	var old: Node = sk.get_node_or_null(ATT_NAME)
	if old != null:
		sk.remove_child(old)
		old.queue_free()

static func hold(player: Node3D, gun_id: String) -> bool:
	var g: Dictionary = WeaponReg.get_gun(gun_id)
	if g.is_empty():
		return false
	var sk: Skeleton3D = skeleton_of(player)
	if sk == null:
		return false
	var bi: int = sk.find_bone("RightHand")
	if bi < 0:
		return false
	var mesh: Mesh = load(String(g["model"])) as Mesh
	if mesh == null:
		return false
	release(player)
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = ATT_NAME
	att.set_meta("gun_id", gun_id)
	sk.add_child(att)
	att.bone_name = "RightHand"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = - mesh.get_aabb().get_center()
	var pivot: Node3D = Node3D.new()
	# a child of a bone inherits the armature's node scale (0.01 on the Camper),
	# so the gun scale is compensated by the skeleton's world scale
	var comp: float = 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.000001)
	pivot.scale = Vector3.ONE * float(g["scale"]) * comp
	pivot.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	# the bone's Y runs out towards the fingers, so this pushes the grip into the
	# palm instead of leaving it sitting behind the hand
	pivot.position = Vector3(0.0, 3.0, 0.0)
	pivot.add_child(mi)
	att.add_child(pivot)
	return true
