extends SceneTree



func _initialize() -> void :
	var fails: int = 0
	var count: int = 0
	var stack: Array[String] = ["res://"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(d):
			if sub.begins_with(".") or sub in ["build", "keys"]:
				continue
			stack.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			var path: String = d.path_join(f)
			if not (f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".res") or f.ends_with(".tres")):
				continue
			if path == "res://tools/audit.gd":
				continue
			count += 1
			var r: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
			if r == null:
				fails += 1
				print("AUDIT FAIL load ", path)
			elif r is GDScript:
				var gs: GDScript = r as GDScript
				if not gs.can_instantiate():
					fails += 1
					print("AUDIT FAIL cannot instantiate ", path)
	print("AUDIT checked=", count, " fails=", fails)
	quit(1 if fails > 0 else 0)
