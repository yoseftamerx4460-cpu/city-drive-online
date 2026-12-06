extends SceneTree

func _aabb(n: Node) -> AABB:
	var out: = AABB()
	var first: = true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: = mi.global_transform * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

func _tris(n: Node) -> int:
	var t: = 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += (idx.size() / 3) if (idx != null and idx.size() > 0) else (arr[Mesh.ARRAY_VERTEX].size() / 3)
	return t

func _initialize() -> void:
	for n in ["Floor_4x4", "Floor_2x2", "Metal_FirstFloor_Wall", "Metal_Window", "Metal_FirstFloor_Window", "Brick_Plain_1", "Brick_Inset_Window", "Roof_4x4", "Roof_2x2", "Cornice_Trim_Center", "Brick_TopTrim"]:
		var ps: PackedScene = load("res://assets/megakit/%s.gltf" % n)
		if ps == null:
			print("P2 FAIL ", n)
			continue
		var i: = ps.instantiate()
		var b: = _aabb(i)
		print("P2 %s size=%.2f,%.2f,%.2f tris=%d" % [n, b.size.x, b.size.y, b.size.z, _tris(i)])
		i.free()
	# assemble: 12 x 12 m footprint, 5 floors
	var root: = Node3D.new()
	var total: = 0
	var floors: = 5
	var bays: = 4
	var wall: = (load("res://assets/megakit/Metal_FirstFloor_Wall.gltf") as PackedScene)
	var win: = (load("res://assets/megakit/Metal_Window.gltf") as PackedScene)
	var fl: = (load("res://assets/megakit/Floor_4x4.gltf") as PackedScene)
	var rf: = (load("res://assets/megakit/Roof_4x4.gltf") as PackedScene)
	for f in range(floors):
		for side in range(4):
			for k in range(bays):
				var inst: = win.instantiate()
				root.add_child(inst)
				total += _tris(inst)
		var fi: = fl.instantiate()
		root.add_child(fi)
		total += _tris(fi)
	var ri: = rf.instantiate()
	root.add_child(ri)
	total += _tris(ri)
	print("P2 ASSEMBLY floors=%d bays=%d per_side tris=%d meshes=%d" % [floors, bays, total, root.get_child_count()])
	root.free()
	quit()
