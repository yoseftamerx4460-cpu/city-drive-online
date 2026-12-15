extends Object
## Collapse a model whose surfaces all share one material into a single surface.
## The flat_*_lod2 vehicle models come out of the glb as 4-7 primitives that all point
## at the same palette texture with the same albedo colour, roughness, metallic and UV
## scale, so one surface draws the identical picture for one draw call instead of seven.
## Anything whose surfaces disagree is returned untouched.

static func _sig(m: Material) -> String:
	if m == null:
		return "null"
	if not (m is StandardMaterial3D):
		return "other:" + m.resource_path
	var sm: = m as StandardMaterial3D
	var tex: String = sm.albedo_texture.resource_path if sm.albedo_texture != null else "-"
	return "%s|%s|%.3f|%.3f|%s|%s|%s|%.3f|%d" % [
		tex, sm.albedo_color.to_html(true), sm.roughness, sm.metallic,
		str(sm.uv1_scale), str(sm.emission_enabled), sm.emission.to_html(true),
		sm.emission_energy_multiplier, int(sm.transparency)]

## The vendor paint is shinier than this sun can carry: its metallic and
## roughness maps turn a bonnet into a mirror that blows out to flat white, which
## reads as a broken body. Drop the maps, set the paint by hand. Shared so the
## cars he walks past, the traffic and the one he drives all look the same.
static func paint(mesh: Mesh) -> Mesh:
	if mesh == null:
		return mesh
	var out: Mesh = mesh
	for si in range(mesh.get_surface_count()):
		var m: = mesh.surface_get_material(si)
		if m == null or not (m is StandardMaterial3D):
			continue
		var sm: = m as StandardMaterial3D
		if sm.resource_name == "glass" or sm.resource_name.begins_with("lamp"):
			continue
		var d: = sm.duplicate() as StandardMaterial3D
		# the vendor ships emission on the paint: a lamp red painted over whole
		# panels, at twelve times energy, with no emission map to separate the
		# lamps from the paint. It clipped to flat white on the bonnet and the
		# roof whatever the light was doing, which reads as a broken body. It
		# comes off entirely and nothing else about the paint is touched, so the
		# metallic and roughness maps and the shine stay the vendor's own.
		d.emission_enabled = false
		if out == mesh:
			out = mesh.duplicate()
		out.surface_set_material(si, d)
	return out

static func flat(mesh: Mesh) -> Mesh:
	if mesh == null or mesh.get_surface_count() < 2:
		return mesh
	var order: Array = []
	var groups: Dictionary = {}
	for si in range(mesh.get_surface_count()):
		var sig: String = _sig(mesh.surface_get_material(si))
		if not groups.has(sig):
			groups[sig] = {"mat": mesh.surface_get_material(si), "idx": []}
			order.append(sig)
		(groups[sig]["idx"] as Array).append(si)
	if order.size() == mesh.get_surface_count():
		return mesh
	var out: = ArrayMesh.new()
	var kept: int = 0
	for sig2 in order:
		var g: Dictionary = groups[sig2]
		var verts: = PackedVector3Array()
		var norms: = PackedVector3Array()
		var uvs: = PackedVector2Array()
		var idx: = PackedInt32Array()
		var has_uv: = true
		for si2 in (g["idx"] as Array):
			var a: Array = mesh.surface_get_arrays(int(si2))
			if a.size() < Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null:
				return mesh
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n_raw = a[Mesh.ARRAY_NORMAL]
			var u_raw = a[Mesh.ARRAY_TEX_UV]
			var ix_raw = a[Mesh.ARRAY_INDEX]
			var n: PackedVector3Array = n_raw if n_raw != null else PackedVector3Array()
			var u: PackedVector2Array = u_raw if u_raw != null else PackedVector2Array()
			var ix: PackedInt32Array = ix_raw if ix_raw != null else PackedInt32Array()
			if u.size() != v.size():
				has_uv = false
			var base: int = verts.size()
			verts.append_array(v)
			norms.append_array(n)
			if u.size() > 0:
				uvs.append_array(u)
			if ix.size() == 0:
				for j in range(v.size()):
					idx.append(base + j)
			else:
				for j in range(ix.size()):
					idx.append(base + ix[j])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		if has_uv and uvs.size() == verts.size():
			arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(kept, g["mat"])
		kept += 1
	if kept >= mesh.get_surface_count():
		return mesh
	print("MESHFLAT ", mesh.resource_path.get_file(), " ", mesh.get_surface_count(), " -> ", kept, " surfaces")
	return out
