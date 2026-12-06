extends SceneTree
func _initialize() -> void:
	for c in ["sedan", "taxi"]:
		var ps: PackedScene = load("res://assets/models/_scn/%s.scn" % c)
		if ps == null:
			print("P3 ", c, " NULL")
			continue
		var inst: = ps.instantiate()
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: = m as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: = mi.mesh.surface_get_material(s)
				var desc: = "null"
				if mat is StandardMaterial3D:
					var sm: = mat as StandardMaterial3D
					desc = "albedo=%s tex=%s" % [sm.albedo_color.to_html(false), str(sm.albedo_texture != null)]
				elif mat != null:
					desc = mat.get_class()
				print("P3 %s node=%s surf=%d mat=%s override=%s" % [c, mi.name, s, desc, str(mi.material_override)])
		inst.free()
	var tm: Mesh = load("res://assets/models/tevy/player_sedan_tevy.res")
	if tm == null:
		print("P3 tevy NULL")
	else:
		for s in range(tm.get_surface_count()):
			var mat: = tm.surface_get_material(s)
			print("P3 tevy surf=%d mat=%s" % [s, "null" if mat == null else mat.get_class()])
	quit()
