extends SceneTree
func _initialize() -> void:
	var names: = ["Brick_Plain_3", "Brick_Window_Trim_Single", "Brick_Window_Square_Single", "Brick_BottomTrim", "Brick_TopTrim", "Cornice_Brick_Center", "Roof_4x4", "Roof_Slate_Center", "Floor_4x4", "Entrance_Concrete_2x1", "DoorFrame_Wooden", "Building_Small_1", "Building_Medium_2_001", "Building_Large_2"]
	for nm in names:
		var ps: PackedScene = load("res://assets/megakit/%s.gltf" % nm)
		if ps == null:
			print("P4 %s NULL" % nm)
			continue
		var inst: = ps.instantiate()
		get_root().add_child(inst)
		var aabb: = AABB()
		var first: = true
		var tris: = 0
		var mats: = {}
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: = m as MeshInstance3D
			if mi.mesh == null:
				continue
			var b: = mi.transform * mi.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
			for s in range(mi.mesh.get_surface_count()):
				var arr: = mi.mesh.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				var v = arr[Mesh.ARRAY_VERTEX]
				if idx != null:
					tris += int(idx.size() / 3)
				elif v != null:
					tris += int(v.size() / 3)
				var mat: = mi.mesh.surface_get_material(s)
				var key: = "null"
				if mat is StandardMaterial3D:
					var sm: = mat as StandardMaterial3D
					key = "%s|%s" % [sm.resource_name, str(sm.albedo_texture.resource_path.get_file() if sm.albedo_texture != null else "-")]
				elif mat != null:
					key = mat.resource_name
				mats[key] = true
		print("P4 %-26s size=%s pos=%s tris=%d mats=%d %s" % [nm, str(aabb.size.snapped(Vector3(0.01, 0.01, 0.01))), str(aabb.position.snapped(Vector3(0.01, 0.01, 0.01))), tris, mats.size(), str(mats.keys())])
		inst.queue_free()
	quit()
