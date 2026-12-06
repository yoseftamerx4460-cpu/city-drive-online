extends SceneTree




func _init() -> void :
	var dir: = DirAccess.open("res://assets/models/tevy")
	for f in dir.get_files():
		if f.begins_with("flat_") and f.ends_with(".glb"):
			var out: = ArrayMesh.new()
			_walk_collect(_load("res://assets/models/tevy/" + f), Transform3D.IDENTITY, out, "", 0, true)
			_save(_merge_by_material(out), "res://assets/models/tevy/" + f.trim_suffix(".glb") + ".res")

	var sim: = _load("res://assets/models/tevy/family-sedan_lod1_sim.glb")
	if sim != null:
		var body: = ArrayMesh.new()
		_walk_collect(sim, Transform3D.IDENTITY, body, "PLAYER", 0, true)
		_save(_merge_by_material(body), "res://assets/models/tevy/player_sedan_tevy.res")
		_bake_wheels(sim)
	print("BAKE done")
	quit()

func _load(p: String) -> Node3D:
	var gltf: = GLTFDocument.new()
	var state: = GLTFState.new()
	if gltf.append_from_file(ProjectSettings.globalize_path(p), state) != OK:
		print("BAKE fail ", p)
		return null
	return gltf.generate_scene(state)

func _is_skip(n: String) -> bool:
	return n.begins_with("wheel_") or n.contains("caliper") or n.contains("brake") or n.contains("rotor") or n.contains("disc_")

func _walk_collect(n: Node, xf: Transform3D, out: ArrayMesh, skip_prefix: String, depth: int, strip: bool) -> void :
	var local: = xf
	if n is Node3D:
		local = xf * (n as Node3D).transform
	var nm: = String(n.name).to_lower()
	if skip_prefix == "PLAYER" and _is_skip(nm):
		return
	if n is MeshInstance3D:
		_add_surface(n as MeshInstance3D, local, out, strip)
	for c in n.get_children():
		_walk_collect(c, local, out, skip_prefix, depth + 1, strip)

func _add_surface(mi: MeshInstance3D, xf: Transform3D, out: ArrayMesh, strip: bool) -> void :
	var mesh: = mi.mesh
	if mesh == null:
		return
	for s in range(mesh.get_surface_count()):
		var arrays: = mesh.surface_get_arrays(s)
		var kept: Array = _strip_junk(arrays, xf) if strip else arrays
		if kept.is_empty():
			continue
		var verts: PackedVector3Array = kept[Mesh.ARRAY_VERTEX]
		for i in range(verts.size()):
			verts[i] = xf * verts[i]
		kept[Mesh.ARRAY_VERTEX] = verts
		if kept[Mesh.ARRAY_NORMAL] != null:
			var normals: PackedVector3Array = kept[Mesh.ARRAY_NORMAL]
			var ns: = xf.basis.inverse().transposed()
			for i in range(normals.size()):
				normals[i] = (ns * normals[i]).normalized()
			kept[Mesh.ARRAY_NORMAL] = normals
		var mat: Material = mi.get_surface_override_material(s)
		if mat == null:
			mat = mesh.surface_get_material(s)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kept)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)




func _strip_junk(arrays: Array, xf: Transform3D) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ntri: int = idx.size() / 3 if idx.size() > 0 else verts.size() / 3
	var world: = PackedVector3Array()
	world.resize(verts.size())
	var canon: = {}
	var remap: = []
	remap.resize(verts.size())
	var next_id: = 0
	for i in range(verts.size()):
		var tv: Vector3 = verts[i]
		world[i] = tv
		var key: = "%d,%d,%d" % [int(round(tv.x * 5000.0)), int(round(tv.y * 5000.0)), int(round(tv.z * 5000.0))]
		if canon.has(key):
			remap[i] = canon[key]
		else:
			canon[key] = next_id
			remap[i] = next_id
			next_id += 1
	var parent: = []
	parent.resize(next_id)
	for i in range(next_id):
		parent[i] = i
	var tri_idx: = func(t: int, k: int) -> int:
		return idx[t * 3 + k] if idx.size() > 0 else t * 3 + k
	for t in range(ntri):
		var ra: = _uf(parent, remap[tri_idx.call(t, 0)])
		var rb: = _uf(parent, remap[tri_idx.call(t, 1)])
		if ra != rb:
			parent[ra] = rb
		var rc: = _uf(parent, remap[tri_idx.call(t, 2)])
		if rb != rc:
			parent[rb] = rc
	var comp_tris: = {}
	var comp_aabb: = {}
	for t in range(ntri):
		var r: = _uf(parent, remap[tri_idx.call(t, 0)])
		comp_tris[r] = int(comp_tris.get(r, 0)) + 1
		for k in range(3):
			var vi: int = tri_idx.call(t, k)
			var tv: Vector3 = world[vi]
			if comp_aabb.has(r):
				comp_aabb[r] = (comp_aabb[r] as AABB).expand(tv)
			else:
				comp_aabb[r] = AABB(tv, Vector3.ZERO)
	var drop: = {}
	for r in comp_tris:
		var ab: AABB = comp_aabb[r]
		var md: float = max(ab.size.x, max(ab.size.y, ab.size.z))
		var maxy: float = ab.position.y + ab.size.y
		if int(comp_tris[r]) < 120 and maxy < 0.12 and md < 1.0:
			drop[r] = true
	if drop.is_empty():
		return arrays
	var attr_ids: = [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]
	var out_arrays: = []
	out_arrays.resize(Mesh.ARRAY_MAX)
	var sinks: = {}
	for a in attr_ids:
		if arrays[a] != null:
			sinks[a] = []
	for t in range(ntri):
		var r: = _uf(parent, remap[tri_idx.call(t, 0)])
		if drop.has(r):
			continue
		for k in range(3):
			var vi: int = tri_idx.call(t, k)
			for a in sinks:
				match a:
					Mesh.ARRAY_VERTEX:
						(sinks[a] as Array).append(verts[vi])
					Mesh.ARRAY_NORMAL:
						(sinks[a] as Array).append((arrays[a] as PackedVector3Array)[vi])
					Mesh.ARRAY_TANGENT:
						var src: PackedFloat32Array = arrays[a]
						(sinks[a] as Array).append_array([src[vi * 4], src[vi * 4 + 1], src[vi * 4 + 2], src[vi * 4 + 3]])
					Mesh.ARRAY_COLOR:
						(sinks[a] as Array).append((arrays[a] as PackedColorArray)[vi])
					_:
						(sinks[a] as Array).append((arrays[a] as PackedVector2Array)[vi])
	for a in sinks:
		match a:
			Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL:
				out_arrays[a] = PackedVector3Array(sinks[a])
			Mesh.ARRAY_TANGENT:
				out_arrays[a] = PackedFloat32Array(sinks[a])
			Mesh.ARRAY_COLOR:
				out_arrays[a] = PackedColorArray(sinks[a])
			_:
				out_arrays[a] = PackedVector2Array(sinks[a])
	return out_arrays

func _uf(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

func _bake_wheels(root: Node) -> void :
	_bake_wheels_rec(root, Transform3D.IDENTITY)

func _bake_wheels_rec(n: Node, xf: Transform3D) -> void :
	var local: = xf
	if n is Node3D:
		local = xf * (n as Node3D).transform
	var nm: = String(n.name).to_lower()
	if nm.begins_with("wheel_") and (nm.ends_with("_fl") or nm.ends_with("_fr") or nm.ends_with("_rl") or nm.ends_with("_rr")):
		var center: Vector3 = local.origin
		var base: = Transform3D(Basis(), - center)
		var out: = ArrayMesh.new()
		if n is MeshInstance3D:
			_add_surface(n as MeshInstance3D, base * local, out, false)
		for c0 in n.get_children():
			_collect_meshes(c0, local, base, out)
		var ab: = out.get_aabb()
		print("WHEEL ", n.name, " center=(%.3f,%.3f,%.3f)" % [center.x, center.y, center.z], " aabb_pos=(%.3f,%.3f,%.3f)" % [ab.position.x, ab.position.y, ab.position.z], " aabb_size=(%.3f,%.3f,%.3f)" % [ab.size.x, ab.size.y, ab.size.z])
		_save(out, "res://assets/models/tevy/player_" + nm + ".res")
		return
	for c in n.get_children():
		_bake_wheels_rec(c, local)

func _collect_meshes(n: Node, xf: Transform3D, base: Transform3D, out: ArrayMesh) -> void :
	var local: = xf
	if n is Node3D:
		local = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		_add_surface(n as MeshInstance3D, base * local, out, false)
	for c in n.get_children():
		_collect_meshes(c, local, base, out)


func _merge_by_material(m: ArrayMesh) -> ArrayMesh:
	var buckets: = {}
	var order: = []
	for s in range(m.get_surface_count()):
		var mat: = m.surface_get_material(s)
		var arrs: = m.surface_get_arrays(s)
		var sig: = ""
		for a in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			sig += "1" if arrs[a] != null else "0"
		var mk: = mat.resource_path + "|" + mat.resource_name if mat != null else "none"
		var key: = mk + "|" + sig
		if not buckets.has(key):
			buckets[key] = {"mat": mat, "arrays_list": []}
			order.append(key)
		(buckets[key]["arrays_list"] as Array).append(_deindex(arrs))
	var out: = ArrayMesh.new()
	for key in order:
		var b: Dictionary = buckets[key]
		var merged: = []
		merged.resize(Mesh.ARRAY_MAX)
		for a in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			var acc: = PackedVector3Array()
			for ar in b["arrays_list"]:
				var v = (ar as Array)[a]
				if v != null:
					acc.append_array(v)
			if acc.size() > 0:
				merged[a] = acc
		for a in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			var acc2: = PackedVector2Array()
			for ar in b["arrays_list"]:
				var v = (ar as Array)[a]
				if v != null:
					acc2.append_array(v)
			if acc2.size() > 0:
				merged[a] = acc2
		var acc3: = PackedColorArray()
		for ar in b["arrays_list"]:
			var v = (ar as Array)[Mesh.ARRAY_COLOR]
			if v != null:
				acc3.append_array(v)
		if acc3.size() > 0:
			merged[Mesh.ARRAY_COLOR] = acc3
		var acc4: = PackedFloat32Array()
		for ar in b["arrays_list"]:
			var v = (ar as Array)[Mesh.ARRAY_TANGENT]
			if v != null:
				acc4.append_array(v)
		if acc4.size() > 0:
			merged[Mesh.ARRAY_TANGENT] = acc4
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged)
		if b["mat"] != null:
			out.surface_set_material(out.get_surface_count() - 1, b["mat"])
	return out

func _deindex(arrs: Array) -> Array:
	var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX] if arrs[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.size() == 0:
		return arrs
	var out: = []
	out.resize(Mesh.ARRAY_MAX)
	for a in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if arrs[a] != null:
			var src: PackedVector3Array = arrs[a]
			var acc: = PackedVector3Array()
			for i in idx:
				acc.append(src[i])
			out[a] = acc
	for a in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arrs[a] != null:
			var src2: PackedVector2Array = arrs[a]
			var acc2: = PackedVector2Array()
			for i in idx:
				acc2.append(src2[i])
			out[a] = acc2
	if arrs[Mesh.ARRAY_COLOR] != null:
		var src3: PackedColorArray = arrs[Mesh.ARRAY_COLOR]
		var acc3: = PackedColorArray()
		for i in idx:
			acc3.append(src3[i])
		out[Mesh.ARRAY_COLOR] = acc3
	if arrs[Mesh.ARRAY_TANGENT] != null:
		var src4: PackedFloat32Array = arrs[Mesh.ARRAY_TANGENT]
		var acc4: = PackedFloat32Array()
		for i in idx:
			for k in range(4):
				acc4.append(src4[i * 4 + k])
		out[Mesh.ARRAY_TANGENT] = acc4
	return out

func _save(out: ArrayMesh, path: String) -> void :
	if out.get_surface_count() == 0:
		print("BAKE empty ", path.get_file())
		return
	ResourceSaver.save(out, path)
	print("BAKE ok ", path.get_file(), " surfaces=", out.get_surface_count())
