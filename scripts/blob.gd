extends RefCounted
## Soft ground shadows. Directional shadows are off on the low preset, so
## everything needs a dark patch under it or it looks pasted onto the pavement.
## Built as flat geometry rather than an alpha texture: an alpha texture came
## out fully transparent on this render path, and vertex alpha did too. Two
## rings of decreasing opacity give a soft edge with plain blended materials.

## Everything that needs a ground shadow registers here; one manager node
## instances them into a handful of draws instead of one draw per prop.
static var dyn: Array = []
static var statics: Array = []

static func register(n: Node3D, rx: float, rz: float) -> void :
	dyn.append({"n": n, "rx": rx, "rz": rz})

static func register_static(p: Vector3, rx: float, rz: float, yaw: float = 0.0) -> void :
	statics.append({"p": p, "rx": rx, "rz": rz, "yaw": yaw})

static func _mat(alpha: float) -> StandardMaterial3D :
	var m: = StandardMaterial3D.new()
	m.albedo_color = Color(0.0, 0.0, 0.0, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _fan(m: ArrayMesh, rx: float, rz: float, alpha: float, segs: int) -> void :
	var vs: = PackedVector3Array()
	var idx: = PackedInt32Array()
	vs.append(Vector3.ZERO)
	for i in segs:
		var t: float = TAU * float(i) / float(segs)
		vs.append(Vector3(cos(t) * rx, 0.0, sin(t) * rz))
	for i in segs:
		idx.append(0)
		idx.append(1 + ((i + 1) % segs))
		idx.append(1 + i)
	_push(m, vs, idx, alpha)

static func _ring(m: ArrayMesh, rx: float, rz: float, irx: float, irz: float, alpha: float, segs: int) -> void :
	var vs: = PackedVector3Array()
	var idx: = PackedInt32Array()
	for i in segs:
		var t: float = TAU * float(i) / float(segs)
		vs.append(Vector3(cos(t) * rx, 0.0, sin(t) * rz))
		vs.append(Vector3(cos(t) * irx, 0.0, sin(t) * irz))
	for i in segs:
		var a: int = i * 2
		var b: int = ((i + 1) % segs) * 2
		idx.append(a)
		idx.append(a + 1)
		idx.append(b)
		idx.append(b)
		idx.append(a + 1)
		idx.append(b + 1)
	_push(m, vs, idx, alpha)

static func _push(m: ArrayMesh, vs: PackedVector3Array, idx: PackedInt32Array, alpha: float) -> void :
	var ns: = PackedVector3Array()
	ns.resize(vs.size())
	for i in ns.size():
		ns[i] = Vector3.UP
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, _mat(alpha))

## One band of the blob: an annulus of unit radius from inner to outer, so a
## single instance transform can stretch it to any ellipse.
static func band(inner: float, outer: float, alpha: float, segs: int = 28) -> ArrayMesh :
	var m: = ArrayMesh.new()
	if inner <= 0.001:
		_fan(m, outer, outer, alpha, segs)
	else:
		_ring(m, outer, outer, inner, inner, alpha, segs)
	return m

## A flat shadow blob: concentric bands of decreasing opacity, so the edge
## fades out instead of ending on a hard circle.
static func mesh(rx: float, rz: float, alpha: float = 0.4, segs: int = 24) -> ArrayMesh :
	var m: = ArrayMesh.new()
	_fan(m, rx, rz, alpha, segs)
	return m

static func ground_disc(rx: float, rz: float, alpha: float = 0.4) -> MeshInstance3D :
	var mi: = MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = mesh(rx, rz, alpha)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	return mi

## Drops the blob onto whatever surface is under the body: the pavement slabs
## are raised, so a fixed world height sinks under them.
static func pin_ground(mi: MeshInstance3D, at: Vector3, yaw: float = 0.0, exclude: RID = RID()) -> void :
	if mi == null:
		return
	var y: float = at.y
	var w3: = mi.get_world_3d()
	if w3 != null:
		var q: = PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at + Vector3(0, -2.0, 0))
		if exclude.is_valid():
			q.exclude = [exclude]
		var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
		if hit.has("position"):
			y = (hit["position"] as Vector3).y
	mi.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y + 0.03, at.z))
