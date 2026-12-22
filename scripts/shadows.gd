
extends Node3D

const PerfClock = preload("res://scripts/perf_clock.gd")
## One place that draws every ground shadow in the city. Each prop registers
## itself in Blob.dyn or Blob.statics; this node instances the whole lot into
## four draws (one per opacity band) instead of one draw per prop.

const Blob = preload("res://scripts/blob.gd")

# Two bands instead of four: the outer two were alpha 0.11 and 0.04, so they
# spent 112 of the 196 triangles per blob painting the faintest quarter of the
# shadow. 16 segments keeps the rim smooth; the fan plus one ring is
# 36 triangles per blob against 196.
const BANDS: = [0.60, 1.0]
const ALPHAS: = [0.34, 0.11]
const SEGS: = 16

var _mm: Array = []
var _slots: int = 0
var _n_static: int = 0
var _dyn_seen: int = -1

func _ready() -> void :
	set_process(true)
	_build()

func _build() -> void :
	for mm in _mm:
		if mm != null and is_instance_valid(mm):
			pass
	for c in get_children():
		c.queue_free()
	_mm.clear()
	_n_static = Blob.statics.size()
	_dyn_seen = Blob.dyn.size()
	_slots = _n_static + _dyn_seen
	if _slots <= 0:
		return
	for b in BANDS.size():
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Blob.band(0.0 if b == 0 else BANDS[b - 1], BANDS[b], ALPHAS[b], SEGS)
		mm.instance_count = _slots
		mm.visible_instance_count = _slots
		Perfwatch.mark("mm_shadow band=" + str(b) + " n=" + str(_slots))
		var mi: = MultiMeshInstance3D.new()
		mi.name = "ShadowBand%d" % b
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3( - 3000, - 60, - 3000), Vector3(6000, 200, 6000))
		add_child(mi)
		_mm.append(mm)
	var i: int = 0
	for s in Blob.statics:
		var p: Vector3 = s["p"]
		var y: float = _ground(p, RID())
		_write(i, Vector3(p.x, y, p.z), float(s["rx"]), float(s["rz"]), float(s["yaw"]))
		i += 1
	_place_dyn()

func _place_dyn() -> void :
	var i: int = _n_static
	for e in Blob.dyn:
		var nd: Node3D = e["n"]
		if is_instance_valid(nd) and is_instance_valid(nd.get_parent()):
			var p: Vector3 = nd.global_position
			var ex: RID = RID()
			if nd is CollisionObject3D:
				ex = (nd as CollisionObject3D).get_rid()
			var y: float = _ground(p, ex)
			_write(i, Vector3(p.x, y, p.z), float(e["rx"]), float(e["rz"]), nd.global_rotation.y)
		i += 1

func _process(_delta: float) -> void :
	var _pc_t0: = Time.get_ticks_usec()
	if Blob.dyn.size() != _dyn_seen:
		_build()
		return
	_place_dyn()

	PerfClock.add("shadows", _pc_t0)
func _write(i: int, at: Vector3, rx: float, rz: float, yaw: float) -> void :
	if i >= _slots:
		return
	var b: = Basis(Vector3.UP, yaw).scaled(Vector3(rx, 1.0, rz))
	var t: = Transform3D(b, at + Vector3(0, 0.03, 0))
	for mm in _mm:
		(mm as MultiMesh).set_instance_transform(i, t)

## The pavement slabs are raised, so the blob is dropped onto whatever surface
## is under the prop rather than a fixed world height.
func _ground(at: Vector3, exclude: RID) -> float :
	var y: float = at.y
	var w3: = get_world_3d()
	if w3 == null:
		return y
	var q: = PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at + Vector3(0, -2.0, 0))
	if exclude.is_valid():
		q.exclude = [exclude]
	var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
	if hit.has("position"):
		y = (hit["position"] as Vector3).y
	return y
