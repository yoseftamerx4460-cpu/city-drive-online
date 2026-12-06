extends SceneTree
# Measures what the kit costs: triangles and draw calls for the pre-made buildings and
# for a building assembled from kit pieces at 5 floors.

func _tri_count(n: Node) -> Array:
	var tris: = 0
	var meshes: = 0
	var mats: = {}
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null:
			continue
		meshes += 1
		for s in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx != null and idx.size() > 0:
				tris += idx.size() / 3
			else:
				tris += arr[Mesh.ARRAY_VERTEX].size() / 3
			var mm: = mi.mesh.surface_get_material(s)
			mats[str(mm)] = true
	return [tris, meshes, mats.size()]

func _initialize() -> void:
	for n in ["Building_Small_1", "Building_Medium_2_001", "Building_Large_2"]:
		var ps: PackedScene = load("res://assets/megakit/%s.gltf" % n)
		if ps == null:
			print("PROBE FAIL ", n)
			continue
		var inst: = ps.instantiate()
		var r: = _tri_count(inst)
		print("PROBE premade %s tris=%d meshes=%d materials=%d" % [n, r[0], r[1], r[2]])
		inst.free()
	# pieces that make one floor of a 12 x 12 m building: 4 walls + floor + roof
	for n in ["Floor_4x4", "Metal_FirstFloor_Wall", "Metal_Window", "Roof_4x4", "Brick_Plain_1", "Brick_Inset_Window"]:
		var ps: PackedScene = load("res://assets/megakit/%s.gltf" % n)
		if ps == null:
			print("PROBE FAIL piece ", n)
			continue
		var inst: = ps.instantiate()
		var r: = _tri_count(inst)
		print("PROBE piece %s tris=%d meshes=%d materials=%d" % [n, r[0], r[1], r[2]])
		inst.free()
	# car scenes
	for c in ["sedan", "taxi", "player_sedan"]:
		var ps: PackedScene = load("res://assets/models/_scn/%s.scn" % c)
		print("PROBE car %s -> %s" % [c, "null" if ps == null else "ok"])
		if ps != null:
			var inst: = ps.instantiate()
			var r: = _tri_count(inst)
			print("PROBE car %s tris=%d meshes=%d" % [c, r[0], r[1]])
			inst.free()
	quit()
