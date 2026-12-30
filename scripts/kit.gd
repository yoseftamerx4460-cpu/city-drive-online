extends Node
## Assembles a building out of Downtown MegaKit pieces and merges everything by
## material, so one kit building is 4 draw calls (brick, trim, glass, roof) instead
## of 5 materials per piece x 70 pieces.
##
## Pieces are 2 m wide, 3 m tall wall modules whose front face sits at z = 0 and
## whose body runs back to z = -0.2. Storey height in the city is 3.4 m, so a
## building of N storeys is 3.4 * N tall and the wall modules are stretched in Y
## to fill each storey exactly.

const PIECE_DIR: = "res://assets/megakit/"
const SLOT_BRICK: = 0
const SLOT_TRIM: = 1
const SLOT_GLASS: = 2
const SLOT_ROOF: = 3
# the shop glazing is see-through, so the interior behind it can be seen; the
# upper windows keep the opaque glass slot because they have wall behind them
const SLOT_SHOP: = 4
const STOREY: = 3.4
const PIECE_W: = {"Metal_Window": 4.0, "Brick_RedWhite_DoubleWindow": 4.0, "Brick_Inset_Window": 4.0}

var mats: Array = []
var piece_counts: = {}
var district: = "old"
var tint: Array = [Color(1, 1, 1), Color(1, 1, 1), Color(1, 1, 1), Color(1, 1, 1), Color(1, 1, 1)]
var _pieces: = {}          # name -> Array of 4 slot dicts {v: PackedVector3Array, n: ..., uv: ...}
var _tex: = {}             # slot -> Texture2D

func _slot_of(mat_name: String) -> int:
	if mat_name.contains("Glass"):
		return SLOT_GLASS
	if mat_name.contains("Asphalt") or mat_name.contains("Roof"):
		return SLOT_ROOF
	if mat_name.contains("Trim") or mat_name.contains("Metal") or mat_name.contains("Concrete"):
		return SLOT_TRIM
	if mat_name.contains("Brick"):
		return SLOT_BRICK
	return -1     # interior wall / fake interior: never seen from outside, dropped

func _load_piece(name: String) -> Array:
	if _pieces.has(name):
		return _pieces[name]
	var slots: Array = []
	for s in range(4):
		slots.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()})
	var ps: PackedScene = load(PIECE_DIR + name + ".gltf")
	if ps == null:
		push_warning("kit: missing piece %s" % name)
		_pieces[name] = slots
		return slots
	# never parented: this only reads the piece's meshes, and keeping it out of the
	# tree is what lets the geometry be built on a worker thread later
	var inst: = ps.instantiate()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var mat: = mi.mesh.surface_get_material(si)
			var mname: = ""
			if mat is StandardMaterial3D:
				var sm: = mat as StandardMaterial3D
				mname = sm.resource_name
				if sm.albedo_texture != null:
					var sl: = _slot_of(mname)
					if sl >= 0 and not _tex.has(sl):
						_tex[sl] = sm.albedo_texture
			elif mat != null:
				mname = mat.resource_name
			var slot: = _slot_of(mname)
			if slot < 0:
				continue
			var arr: = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx = arr[Mesh.ARRAY_INDEX]
			var dst: Dictionary = slots[slot]
			var xf: = mi.transform
			if idx != null:
				var ia: PackedInt32Array = idx
				for k in range(ia.size()):
					var vi: int = ia[k]
					dst["v"].append(xf * verts[vi])
					dst["n"].append((xf.basis * norms[vi]).normalized())
					dst["uv"].append(uvs[vi])
			else:
				for vi in range(verts.size()):
					dst["v"].append(xf * verts[vi])
					dst["n"].append((xf.basis * norms[vi]).normalized())
					dst["uv"].append(uvs[vi])
	inst.free()
	_pieces[name] = slots
	return slots

## A solid roof slab: the kit Roof_4x4 piece is a single flat quad, which leaves the
## building open to the sky when it faces down, so the roof is built as real geometry.
func _slab(st: Array, c: Vector3, sx: float, sz: float, th: float, tile: float, slot: int = SLOT_ROOF) -> void:
	var h: = th * 0.5
	var x0: = c.x - sx * 0.5
	var x1: = c.x + sx * 0.5
	var z0: = c.z - sz * 0.5
	var z1: = c.z + sz * 0.5
	var y0: = c.y - h
	var y1: = c.y + h
	var dst: Dictionary = st[slot]
	var col: Color = tint[slot]
	_q(dst, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.UP, tile, false, col)
	_q(dst, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.DOWN, tile, false, col)
	_q(dst, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1), tile, true, col)
	_q(dst, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1), tile, true, col)
	_q(dst, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(1, 0, 0), tile, true, col)
	_q(dst, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(-1, 0, 0), tile, true, col)

func _q(dst: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tile: float, vert: bool, col: Color) -> void:
	var vs: = [a, b, c, d]
	var uv: Array = []
	for v in vs:
		if vert:
			uv.append(Vector2((v.x + v.z) / tile, v.y / tile))
		else:
			uv.append(Vector2(v.x / tile, v.z / tile))
	for i in [0, 1, 2, 0, 2, 3]:
		dst["v"].append(vs[i])
		dst["n"].append(n)
		dst["uv"].append(uv[i])
		dst["c"].append(col)

## Street level shopfront: glass from 0.35 m to 2.8 m with a trim plinth, header,
## a mullion, a projecting awning and a signage band above it. Front wall only, so
## everything here is axis aligned with the facade at +z.
func _shopfront(st: Array, p: Vector3, mw: float, door: bool) -> void:
	var z: = p.z + 0.34
	var yb: = p.y + 0.35
	var yt: = p.y + 2.80
	var hgt: = yt - yb
	var deep: = 1.05 if district != "com" else 1.45
	var hv: int = int(absf(p.x) * 7.0 + absf(p.z) * 13.0)
	var style: int = hv % 4
	var shutter: bool = style == 2 and not door
	var warm: bool = style != 3
	var keep_t: Color = tint[SLOT_TRIM]
	var keep_r: Color = tint[SLOT_ROOF]
	# one shade per bay, so a row of shopfronts is not one flat sheet of glass.
	# It is folded into keep_g, because the pane loop resets the tint to keep_g
	# after its band variation and would otherwise drop the bay shade.
	var bay_tint: float = [0.78, 0.95, 1.12, 0.86, 1.0, 0.9][hv % 6]
	var keep_g: Color = tint[SLOT_SHOP] * bay_tint
	tint[SLOT_SHOP] = keep_g
	# frames: pale, dark or warm brown per unit, so the row is not one beige value
	var frame_c: Color = [Color(0.92, 0.90, 0.86), Color(0.40, 0.40, 0.42), Color(0.66, 0.54, 0.42), Color(0.80, 0.82, 0.85)][hv % 4]
	# plinth: one line under every bay, door or not
	_slab(st, Vector3(p.x, p.y + 0.17, p.z + 0.34), mw - 0.24, 0.26, 0.34, 1.0, SLOT_TRIM)
	if shutter:
		# a shut unit is still metal catching the street, not a hole: a higher value
		# than before, with vertical breaks so the corrugation reads
		tint[SLOT_TRIM] = Color(0.80, 0.82, 0.84)
		_slab(st, Vector3(p.x, (yb + yt) * 0.5, z), mw - 0.26, 0.06, hgt - 0.04, 1.0, SLOT_TRIM)
		for vb in range(4):
			var vx: float = p.x - (mw - 0.60) * 0.5 + float(vb) * ((mw - 0.60) / 3.0)
			tint[SLOT_TRIM] = Color(0.62, 0.64, 0.66) if vb % 2 == 0 else Color(0.92, 0.94, 0.96)
			_slab(st, Vector3(vx, (yb + yt) * 0.5, z + 0.035), 0.07, 0.03, hgt - 0.06, 1.0, SLOT_TRIM)
		tint[SLOT_TRIM] = keep_t
		# A roller shutter reads by its bottom rail and a few deep grooves, not by an
		# even ladder of thin lines: at 20 m the even ribs turned into stripes.
		tint[SLOT_ROOF] = Color(0.52, 0.54, 0.57)
		var ribs: int = 5
		for r in range(ribs):
			var ry: float = yb + 0.30 + float(r) * ((hgt - 0.70) / float(ribs - 1))
			tint[SLOT_ROOF] = Color(0.36, 0.38, 0.41) if r % 2 == 0 else Color(0.44, 0.46, 0.49)
			_slab(st, Vector3(p.x, ry, z + 0.04), mw - 0.30, 0.035, 0.06, 1.0, SLOT_ROOF)
		tint[SLOT_ROOF] = Color(0.30, 0.31, 0.33)
		_slab(st, Vector3(p.x, yb + 0.12, z + 0.045), mw - 0.28, 0.045, 0.16, 1.0, SLOT_ROOF)
		tint[SLOT_ROOF] = Color(0.22, 0.23, 0.25)
		_slab(st, Vector3(p.x, yt - 0.12, z + 0.045), mw - 0.30, 0.05, 0.24, 1.0, SLOT_ROOF)
		tint[SLOT_ROOF] = keep_r
		tint[SLOT_TRIM] = keep_t
	else:
		# The interior has to read as a room with cues, not as paint: a much darker
		# floor strip at the bottom of the opening, a back wall that stops short of
		# the ceiling so a dark band shows above it, shelves behind, and a counter
		# as a solid mass in front of them, overlapping what is behind it.
		if warm:
			tint[SLOT_TRIM] = Color(1.0, 0.90, 0.74)
		else:
			tint[SLOT_TRIM] = Color(0.82, 0.90, 1.0)
		if style == 1:
			tint[SLOT_TRIM] = tint[SLOT_TRIM] * 0.48
		_slab(st, Vector3(p.x, (yb + 0.12 + yt - 0.34) * 0.5, z - 0.15), mw - 0.24, 0.04, (yt - 0.34) - (yb + 0.12), 1.0, SLOT_TRIM)
		tint[SLOT_TRIM] = keep_t
		# dark ceiling band above the back wall, and the floor strip below it
		tint[SLOT_ROOF] = Color(0.07, 0.07, 0.08)
		_slab(st, Vector3(p.x, yt - 0.16, z - 0.10), mw - 0.24, 0.10, 0.32, 1.0, SLOT_ROOF)
		_slab(st, Vector3(p.x, yb + 0.07, z - 0.06), mw - 0.28, 0.16, 0.14, 1.0, SLOT_ROOF)
		# shelves behind, with stock
		tint[SLOT_ROOF] = Color(0.26, 0.25, 0.24)
		for sh in range(2):
			var sy: float = yb + 1.30 + float(sh) * 0.42
			_slab(st, Vector3(p.x, sy, z - 0.11), mw * 0.66, 0.06, 0.05, 1.0, SLOT_ROOF)
			var kx: float = p.x - mw * 0.26
			for k2 in range(4):
				var kw: float = 0.09 + 0.04 * float((k2 + sh + hv) % 3)
				_slab(st, Vector3(kx + float(k2) * 0.17, sy + 0.10, z - 0.11), kw, 0.05, 0.15, 1.0, SLOT_ROOF)
		# What sits at the base of the opening is the strongest repeating shape on
		# the whole facade, so it is not the same block in every unit: a lit counter
		# face, a low display plinth, or nothing but the floor, at four widths and
		# off-centre, so no two neighbours match.
		var base_kind: int = int(hv / 3) % 4
		var base_w: float = mw * [0.40, 0.52, 0.62, 0.34][base_kind]
		var base_x: float = p.x + ([-0.14, 0.10, -0.06, 0.16][base_kind]) * mw
		if base_kind == 0:
			tint[SLOT_ROOF] = (Color(0.72, 0.62, 0.46) if warm else Color(0.50, 0.58, 0.70))
			_slab(st, Vector3(base_x, yb + 0.50, z - 0.02), base_w, 0.10, 1.00, 1.0, SLOT_ROOF)
			tint[SLOT_ROOF] = Color(0.92, 0.90, 0.82)
			_slab(st, Vector3(base_x, yb + 1.02, z - 0.02), base_w + 0.03, 0.11, 0.06, 1.0, SLOT_ROOF)
		elif base_kind == 1:
			tint[SLOT_ROOF] = Color(0.22, 0.21, 0.20)
			_slab(st, Vector3(base_x, yb + 0.30, z - 0.02), base_w, 0.14, 0.60, 1.0, SLOT_ROOF)
			tint[SLOT_ROOF] = Color(0.80, 0.78, 0.72)
			_slab(st, Vector3(base_x, yb + 0.62, z - 0.02), base_w + 0.02, 0.15, 0.05, 1.0, SLOT_ROOF)
			tint[SLOT_ROOF] = Color(0.30, 0.29, 0.28)
			for pb in range(3):
				_slab(st, Vector3(base_x - base_w * 0.30 + float(pb) * base_w * 0.30, yb + 0.80, z - 0.02), 0.10, 0.06, 0.22, 1.0, SLOT_ROOF)
		elif base_kind == 2:
			tint[SLOT_ROOF] = Color(0.16, 0.16, 0.17)
			_slab(st, Vector3(base_x, yb + 0.46, z - 0.02), base_w, 0.10, 0.92, 1.0, SLOT_ROOF)
			tint[SLOT_ROOF] = Color(0.62, 0.60, 0.55)
			_slab(st, Vector3(base_x, yb + 0.94, z - 0.02), base_w + 0.02, 0.11, 0.05, 1.0, SLOT_ROOF)
		tint[SLOT_ROOF] = keep_r
		# glazing: three stacked bands of slightly different tint, which reads as a
		# pane catching light instead of a hole in the wall
		var bands: Array = [Color(0.92, 0.95, 1.0), Color(1.0, 1.0, 1.0), Color(1.06, 1.08, 1.12)]
		var bh: float = hgt / 3.0
		var gw: float = mw - 0.30
		var gx: float = p.x
		if door:
			var pane: = maxf(0.55, (mw - 1.64) * 0.5)
			_slab(st, Vector3(p.x - 0.72 - pane * 0.5, (yb + yt) * 0.5, z), pane, 0.05, hgt, 2.0, SLOT_SHOP)
			_slab(st, Vector3(p.x + 0.72 + pane * 0.5, (yb + yt) * 0.5, z), pane, 0.05, hgt, 2.0, SLOT_SHOP)
			_slab(st, Vector3(p.x - 0.72 - pane * 0.5, yt - 0.02, z + 0.01), pane, 0.07, 0.05, 1.0, SLOT_TRIM)
			_slab(st, Vector3(p.x + 0.72 + pane * 0.5, yt - 0.02, z + 0.01), pane, 0.07, 0.05, 1.0, SLOT_TRIM)
		else:
			for bi2 in range(3):
				tint[SLOT_SHOP] = keep_g * bands[bi2]
				_slab(st, Vector3(gx, yb + bh * (float(bi2) + 0.5), z), gw, 0.05, bh + 0.01, 2.0, SLOT_SHOP)
			tint[SLOT_SHOP] = keep_g
			# edge thickness where the pane meets the frame
			_slab(st, Vector3(gx, yt - 0.02, z + 0.01), gw, 0.07, 0.05, 1.0, SLOT_TRIM)
			_slab(st, Vector3(gx, yb + 0.02, z + 0.01), gw, 0.07, 0.05, 1.0, SLOT_TRIM)
	# mullions on one even module across the bay, so neighbouring bays line up
	tint[SLOT_TRIM] = frame_c
	var nb: int = maxi(1, int(round((mw - 0.60) / 1.25)))
	var step: float = (mw - 0.60) / float(nb)
	for i in range(nb + 1):
		var bx: = p.x - (mw - 0.60) * 0.5 + float(i) * step
		if door and absf(bx - p.x) < 0.80:
			continue
		_slab(st, Vector3(bx, (yb + yt) * 0.5, z + 0.02), 0.06, 0.10, hgt, 1.0, SLOT_TRIM)
	_slab(st, Vector3(p.x, yb + 2.02, z + 0.02), mw - 0.24, 0.10, 0.06, 1.0, SLOT_TRIM)
	tint[SLOT_TRIM] = keep_t
	if not door:
		_slab(st, Vector3(p.x, (yb + yt) * 0.5, p.z + 0.36), 0.09, 0.14, hgt, 1.0, SLOT_TRIM)
	else:
		_slab(st, Vector3(p.x, (yb + yt) * 0.5, p.z + 0.24), 1.36, 0.04, hgt - 0.06, 1.0, SLOT_ROOF)
		tint[SLOT_TRIM] = frame_c
		_slab(st, Vector3(p.x - 0.66, (yb + yt) * 0.5, p.z + 0.37), 0.10, 0.16, hgt, 1.0, SLOT_TRIM)
		_slab(st, Vector3(p.x + 0.66, (yb + yt) * 0.5, p.z + 0.37), 0.10, 0.16, hgt, 1.0, SLOT_TRIM)
		tint[SLOT_TRIM] = Color(0.58, 0.44, 0.33)
		_slab(st, Vector3(p.x, yb + 1.02, p.z + 0.30), 1.18, 0.05, 2.02, 1.0, SLOT_TRIM)
		tint[SLOT_TRIM] = keep_t
		_slab(st, Vector3(p.x, p.y + 0.22, p.z + 0.44), 1.34, 0.34, 0.16, 1.0, SLOT_TRIM)
		_slab(st, Vector3(p.x, yb + 2.10, p.z + 0.35), 1.38, 0.12, 0.10, 1.0, SLOT_TRIM)
		tint[SLOT_ROOF] = Color(0.35, 0.33, 0.30)
		_slab(st, Vector3(p.x + 0.40, yb + 1.02, p.z + 0.34), 0.07, 0.06, 0.34, 1.0, SLOT_ROOF)
		tint[SLOT_ROOF] = keep_r
	# canopy: slab, a recessed soffit that is lighter than its border, a fascia line
	# at the front edge, and a spill of light under it from a lit unit
	_slab(st, Vector3(p.x, p.y + 3.00, p.z + 0.37 + deep * 0.5), mw, deep, 0.14, 1.0, SLOT_TRIM)
	tint[SLOT_ROOF] = Color(0.16, 0.16, 0.18)
	_slab(st, Vector3(p.x, p.y + 2.90, p.z + 0.37 + deep * 0.5), mw - 0.06, deep - 0.04, 0.06, 1.0, SLOT_ROOF)
	tint[SLOT_ROOF] = Color(0.34, 0.33, 0.32)
	_slab(st, Vector3(p.x, p.y + 2.90, p.z + 0.37 + deep * 0.5), mw - 0.42, deep - 0.34, 0.04, 1.0, SLOT_ROOF)
	# the light under the canopy: three nested patches, each narrower and warmer than
	# the one around it, so it falls away toward the frames instead of ending on a
	# hard edge the way a single bright band did
	if not style == 1:
		var spill: Array = ([Color(0.50, 0.44, 0.34), Color(0.66, 0.58, 0.44), Color(0.80, 0.72, 0.56)] if warm else [Color(0.36, 0.40, 0.46), Color(0.46, 0.51, 0.58), Color(0.56, 0.62, 0.70)])
		for sg2 in range(3):
			tint[SLOT_ROOF] = spill[sg2]
			var sw2: float = (mw - 0.70) * (1.0 - 0.22 * float(sg2))
			var sz2: float = (deep - 0.46) * (1.0 - 0.18 * float(sg2))
			_slab(st, Vector3(p.x + (0.05 if sg2 == 1 else 0.0), p.y + 2.88 + 0.002 * float(sg2), p.z + 0.37 + deep * 0.52), sw2, sz2, 0.02, 1.0, SLOT_ROOF)
	tint[SLOT_ROOF] = keep_r
	_slab(st, Vector3(p.x, p.y + 2.82, p.z + 0.35), mw, 0.06, 0.08, 1.0, SLOT_TRIM)
	# the name board: framed panel, ground varies per unit, blocks grouped into
	# words with a wider gap between groups and uneven widths, and one unit gets a
	# taller block as a logo mark
	var ground_a: Array = [Color(0.34, 0.12, 0.11), Color(0.12, 0.28, 0.20), Color(0.42, 0.32, 0.12), Color(0.16, 0.26, 0.34)]
	var block_a: Array = [Color(1.0, 0.96, 0.86), Color(0.86, 0.93, 1.0), Color(0.98, 0.90, 0.70)]
	var gi: int = hv % 4
	var bi: int = int(hv / 4) % 3
	var logo: bool = hv % 5 == 0
	tint[SLOT_TRIM] = frame_c
	_slab(st, Vector3(p.x, p.y + 3.22, p.z + 0.37 + deep), mw - 0.14, 0.09, 0.48, 1.0, SLOT_TRIM)
	tint[SLOT_TRIM] = keep_t
	tint[SLOT_ROOF] = ground_a[gi]
	_slab(st, Vector3(p.x, p.y + 3.22, p.z + 0.37 + deep + 0.03), mw - 0.30, 0.06, 0.34, 1.0, SLOT_ROOF)
	tint[SLOT_ROOF] = keep_r
	# lay out word groups inside the board
	var words: int = 1 + hv % 3
	var widths: Array = []
	var total: float = 0.0
	for w3 in range(words):
		var nblk: int = 2 + int((hv + w3 * 3) / 2) % 3
		var gw3: float = 0.0
		for b3 in range(nblk):
			var bw3: float = [0.09, 0.13, 0.17, 0.22][(hv + w3 + b3) % 4]
			widths.append(bw3)
			gw3 += bw3 + 0.055
		gw3 -= 0.055
		widths.append(-1.0)
		widths.append(gw3)
		total += gw3 + 0.20
	total -= 0.20
	var x0: float = p.x - total * 0.5
	var cursor: float = x0
	var tall_done: bool = false
	tint[SLOT_TRIM] = block_a[bi]
	for it in widths:
		if it is float and float(it) < 0.0:
			continue
		if it is float and float(it) > 0.30:
			cursor += 0.20
			continue
		var bw4: float = float(it)
		var th4: float = 0.19
		if logo and not tall_done:
			th4 = 0.27
			tall_done = true
		_slab(st, Vector3(cursor + bw4 * 0.5, p.y + 3.22, p.z + 0.37 + deep + 0.07), bw4, 0.04, th4, 1.0, SLOT_TRIM)
		cursor += bw4 + 0.055
	tint[SLOT_TRIM] = keep_t
	# the wall band above the canopy
	tint[SLOT_TRIM] = ground_a[(gi + 1) % 4] * 1.25
	_slab(st, Vector3(p.x, p.y + 3.62, p.z + 0.36), mw - 0.24, 0.06, 0.30, 1.0, SLOT_TRIM)
	tint[SLOT_TRIM] = block_a[bi] * 0.9
	var wb: int = 2 + hv % 2
	for w2 in range(wb):
		var wxx: float = p.x - 0.45 + float(w2) * 0.45
		_slab(st, Vector3(wxx, p.y + 3.62, p.z + 0.40), 0.24, 0.04, 0.13, 1.0, SLOT_TRIM)
	tint[SLOT_TRIM] = keep_t

func _make_mats() -> void:
	if not mats.is_empty():
		return
	var brick: = StandardMaterial3D.new()
	brick.albedo_texture = _tex.get(SLOT_BRICK, null)
	brick.vertex_color_use_as_albedo = true
	brick.roughness = 0.85
	var trim: = StandardMaterial3D.new()
	trim.albedo_texture = _tex.get(SLOT_TRIM, null)
	trim.vertex_color_use_as_albedo = true
	trim.roughness = 0.7
	var glass: = StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.13, 0.16)
	glass.vertex_color_use_as_albedo = true
	glass.roughness = 0.12
	glass.metallic = 0.6
	var roof: = StandardMaterial3D.new()
	roof.albedo_texture = _tex.get(SLOT_ROOF, null)
	roof.vertex_color_use_as_albedo = true
	roof.roughness = 0.95
	var shop: = StandardMaterial3D.new()
	# it read as a white panel in several bays: too pale, too see-through, and
	# every bay the same value. Darker, less transparent, and the vertex colours
	# now reach it so each bay can sit at its own shade.
	shop.albedo_color = Color(0.11, 0.14, 0.17, 0.62)
	shop.vertex_color_use_as_albedo = true
	shop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shop.roughness = 0.10
	shop.metallic = 0.45
	shop.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats = [brick, trim, glass, roof, shop]

## Append one piece, scaled to `mw` wide and `mh` tall, yawed by `yaw` and placed at `pos`.
func _emit(st: Array, piece: String, pos: Vector3, mw: float, mh: float, yaw: float, dz: float = 1.0) -> void:
	piece_counts[piece] = piece_counts.get(piece, 0) + 1
	var slots: = _load_piece(piece)
	var pw: float = PIECE_W.get(piece, 2.0)
	var sx: float = mw / pw
	var sy: float = mh / 3.0
	var b: = Basis(Vector3.UP, yaw)
	for slot in range(4):
		var src: Dictionary = slots[slot]
		var vv: PackedVector3Array = src["v"]
		if vv.is_empty():
			continue
		var nn: PackedVector3Array = src["n"]
		var uu: PackedVector2Array = src["uv"]
		var dst: Dictionary = st[slot]
		for i in range(vv.size()):
			var v: Vector3 = vv[i]
			v.x *= sx
			v.y *= mh / 3.0
			v.z *= dz
			dst["v"].append(pos + b * v)
			var n: Vector3 = nn[i]
			n.x /= maxf(sx, 0.001)
			n.y /= maxf(sy, 0.001)
			n.z /= maxf(dz, 0.001)
			dst["n"].append((b * n).normalized())
			dst["uv"].append(Vector2(uu[i].x * sx, uu[i].y * sy))
			dst["c"].append(tint[slot])

func _piece_set() -> Dictionary:
	match district:
		"com":
			return {"plain": "Trim_Plain_3", "win": "Metal_Window", "base": "Metal_FirstFloor_Wall", "top": "Metal_Plain_3"}
		"down":
			return {"plain": "Metal_Plain_3", "win": "Metal_FullWindow", "base": "Metal_FirstFloor_Wall", "top": "Metal_Plain_3"}
		_:
			return {"plain": "Brick_Plain_3", "win": "Brick_Window_Trim_Single", "base": "Brick_BottomTrim", "top": "Brick_TopTrim"}

## One wall side: modules of one bay, window or plain, stretched to fit exactly.
func _wall(st: Array, centre: Vector3, along: Vector3, length: float, floors: int, rng: RandomNumberGenerator, front: bool, mod_w: float, shop: bool) -> void:
	var n: int = maxi(1, int(round(length / mod_w)))
	var mw: = length / float(n)
	var outward: = Vector3(-along.z, 0.0, along.x)   # up x along: the side the wall faces
	var yaw: = atan2(outward.x, outward.z)
	for f in range(floors):
		var y: = centre.y + float(f) * STOREY
		for i in range(n):
			var t: = (float(i) + 0.5) * mw - length * 0.5
			var p: = centre + along * t
			p.y = y
			var ps: Dictionary = _piece_set()
			var piece: String = ps["plain"]
			var roll: = rng.randf()
			if f == 0 and front and shop:
				# the bay still needs its wall behind the shopfront. Skipping it left
				# the ground floor open: at eye level you could see the next street
				# straight through the building.
				_emit(st, piece, p, mw, STOREY, yaw)
				_shopfront(st, p, mw, n >= 3 and i == int(n / 2))
				continue
			# a door on every wall, not only the +z front: the sides are what you walk
			# past, and they had no way in at all
			if f == 0 and n >= 3 and i == int(n / 2) and district != "com" and district != "down":
				piece = "DoorFrame_Wooden"
			elif roll < (0.80 if front else 0.55):
				piece = ps["win"]
			if f == 0 and roll < 0.5 and piece == ps["plain"]:
				piece = ps["base"]
			elif f == floors - 1 and roll > 0.6 and piece == ps["plain"]:
				piece = ps["top"]
			_emit(st, piece, p, mw, STOREY, yaw)
			# a sill under every window: without one the windows sit flat in the
			# wall and read as paint at walking distance
			if piece == ps["win"]:
				var sx2: float = mw * 0.74 if absf(along.x) > 0.5 else 0.26
				var sz2: float = 0.26 if absf(along.x) > 0.5 else mw * 0.74
				# The roof slot does not stay dark here: its tint is the district's
				# roof colour and the roof texture is pale, so the two bands came out
				# as white trim. The colour is set explicitly for these two faces, so
				# they are the shadow they were meant to be whatever the slot carries.
				var keep_roof: Color = tint[SLOT_ROOF]
				tint[SLOT_ROOF] = Color(0.15, 0.14, 0.13)
				# the sill: further out than the wall, and dark, so the shadow falls
				# under the opening rather than a band sitting on the wall
				_slab(st, p + outward * 0.15 + Vector3(0.0, 0.70, 0.0), sx2, sz2, 0.14, 1.0, SLOT_ROOF)
				# a narrow soffit line at the top of the opening, tucked back
				_slab(st, p + outward * 0.04 + Vector3(0.0, 2.46, 0.0), sx2, sz2, 0.06, 1.0, SLOT_ROOF)
				tint[SLOT_ROOF] = keep_roof
			# residential: a balcony on the street face of every upper floor
			if district == "res" and front and f > 0 and mw >= 2.0:
				_slab(st, Vector3(p.x, p.y + 0.10, p.z + 0.55), mw - 0.20, 1.05, 0.16, 1.0, SLOT_TRIM)
				_slab(st, Vector3(p.x, p.y + 0.58, p.z + 1.02), mw - 0.20, 0.07, 0.85, 1.0, SLOT_TRIM)
	# a cornice along the roofline: a bare cut top reads as an unfinished box from
	# the street, and every building here ended flat
	var cc: Vector3 = centre + outward * 0.11
	cc.y = centre.y + float(floors) * STOREY - 0.16
	_slab(st, cc, length if absf(along.x) > 0.5 else 0.34, 0.34 if absf(along.x) > 0.5 else length, 0.36, 1.0, SLOT_TRIM)

## Build one building. Returns an Array of 4 MeshInstance3D (one per material).
## Geometry only, no Node and no material creation: this is the part that is
## safe to run on a worker thread. Call _make_mats() on the main thread first,
## then turn the result into nodes with nodes_from().
## The coarse pass is the same building with its detail dropped: one solid mass
## of the same footprint and height, and the same flat roof. It exists so the far
## version of a block and the near version are the same shape, and the handover
## changes detail instead of shape.
func build_meshes(w: float, d: float, floors: int, seed_v: int, shop: bool = true, dist: String = "old", coarse: bool = false) -> Array:
	if coarse:
		return _build_coarse(w, d, floors, seed_v, dist)
	district = dist
	var t0: = Time.get_ticks_msec()
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_v
	var st: Array = []
	for s in range(5):
		st.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()})
	var bt: Array = []
	var tt: Array = []
	var mod_w: = 2.2
	match district:
		"com":
			bt = [Color(0.94, 0.90, 0.84), Color(0.84, 0.86, 0.88), Color(0.90, 0.84, 0.72), Color(0.80, 0.82, 0.84)]
			tt = [Color(0.92, 0.90, 0.86), Color(0.70, 0.72, 0.75), Color(0.86, 0.78, 0.66)]
			tint[SLOT_ROOF] = Color(0.26, 0.27, 0.30) * rng.randf_range(0.9, 1.1)
			mod_w = rng.randf_range(3.4, 4.4)
		"down":
			bt = [Color(0.72, 0.78, 0.86), Color(0.62, 0.68, 0.76), Color(0.80, 0.84, 0.88)]
			tt = [Color(0.44, 0.48, 0.54), Color(0.32, 0.35, 0.40)]
			tint[SLOT_ROOF] = Color(0.20, 0.22, 0.26) * rng.randf_range(0.9, 1.1)
			mod_w = rng.randf_range(2.4, 3.2)
		"res":
			bt = [Color(0.96, 0.82, 0.72), Color(0.86, 0.70, 0.62), Color(0.74, 0.60, 0.54), Color(0.90, 0.78, 0.66)]
			tt = [Color(0.74, 0.68, 0.60), Color(0.60, 0.55, 0.48)]
			tint[SLOT_ROOF] = Color(0.66, 0.32, 0.22) * rng.randf_range(0.85, 1.1)
			mod_w = rng.randf_range(2.2, 3.0)
		_:
			bt = [Color(1.02, 0.97, 0.92), Color(0.88, 0.82, 0.76), Color(1.08, 1.0, 0.92), Color(0.76, 0.73, 0.71), Color(0.94, 0.86, 0.80)]
			tt = [Color(0.60, 0.58, 0.54), Color(0.44, 0.44, 0.45), Color(0.70, 0.66, 0.60), Color(0.52, 0.50, 0.47)]
			tint[SLOT_ROOF] = Color(0.30, 0.32, 0.36) * rng.randf_range(0.85, 1.12)
			mod_w = rng.randf_range(1.9, 2.6)
	tint[SLOT_BRICK] = bt[rng.randi_range(0, bt.size() - 1)] * rng.randf_range(0.94, 1.04)
	tint[SLOT_TRIM] = tt[rng.randi_range(0, tt.size() - 1)]
	var has_cornice: = rng.randf() < 0.7
	var has_parapet: = rng.randf() < 0.45
	var h: = float(floors) * STOREY
	var base: = Vector3(0, 0, 0)
	# four walls: front (+z), back (-z), right (+x), left (-x)
	_wall(st, base + Vector3(0, 0, d * 0.5), Vector3(1, 0, 0), w, floors, rng, true, mod_w, shop)
	_wall(st, base + Vector3(0, 0, -d * 0.5), Vector3(-1, 0, 0), w, floors, rng, false, mod_w, false)
	_wall(st, base + Vector3(w * 0.5, 0, 0), Vector3(0, 0, -1), d, floors, rng, false, mod_w, false)
	_wall(st, base + Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), d, floors, rng, false, mod_w, false)
	# cornice band along the top of all four sides
	var cy: = h
	var cw: = w + 0.6
	var cd: = d + 0.6
	if has_cornice:
		var cn: int = maxi(1, int(round(cw / mod_w)))
		var cmw: = cw / float(cn)
		for i in range(cn):
			var t: = (float(i) + 0.5) * cmw - cw * 0.5
			_emit(st, "Cornice_Brick_Center", Vector3(t, cy, cd * 0.5), cmw, 0.6, 0.0)
			_emit(st, "Cornice_Brick_Center", Vector3(t, cy, -cd * 0.5), cmw, 0.6, PI)
		var cn2: int = maxi(1, int(round(cd / mod_w)))
		var cmw2: = cd / float(cn2)
		for i in range(cn2):
			var t: = (float(i) + 0.5) * cmw2 - cd * 0.5
			_emit(st, "Cornice_Brick_Center", Vector3(cw * 0.5, cy, t), cmw2, 0.6, PI * 0.5)
			_emit(st, "Cornice_Brick_Center", Vector3(-cw * 0.5, cy, t), cmw2, 0.6, -PI * 0.5)
	if has_parapet:
		var pt: = 0.34
		var ph: = 0.75
		_slab(st, Vector3(0, cy + ph * 0.5, cd * 0.5), cw + pt, pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(0, cy + ph * 0.5, -cd * 0.5), cw + pt, pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(cw * 0.5, cy + ph * 0.5, 0), pt, cd + pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(-cw * 0.5, cy + ph * 0.5, 0), pt, cd + pt, ph, 2.0, SLOT_BRICK)
	# flat roof slab, one quad over the footprint, plus a low parapet
	_slab(st, Vector3(0, cy + 0.16, 0), w + 0.5, d + 0.5, 0.32, 4.0)
	var t1: = Time.get_ticks_msec()
	var out: Array = []
	for slot in range(4):
		var src: Dictionary = st[slot]
		var vv: PackedVector3Array = src["v"]
		if vv.is_empty():
			out.append(null)
			continue
		var tool: = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cc: PackedColorArray = src["c"]
		for i in range(vv.size()):
			tool.set_normal(src["n"][i])
			tool.set_uv(src["uv"][i])
			tool.set_color(cc[i])
			tool.add_vertex(vv[i])
		tool.index()
		out.append(tool.commit())
	if OS.has_environment("KIT_TIME"):
		print("KITTIME emit=%d merge=%d" % [t1 - t0, Time.get_ticks_msec() - t1])
	return out

func _build_coarse(w: float, d: float, floors: int, seed_v: int, dist: String) -> Array:
	district = dist
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_v
	# same palette draws, in the same order, as the near version: the far building
	# has to hand over to the near one without changing colour.
	var bt: Array = []
	var tt: Array = []
	var mod_w: = 2.2
	match dist:
		"com":
			bt = [Color(0.94, 0.90, 0.84), Color(0.84, 0.86, 0.88), Color(0.90, 0.84, 0.72), Color(0.80, 0.82, 0.84)]
			tt = [Color(0.92, 0.90, 0.86), Color(0.70, 0.72, 0.75), Color(0.86, 0.78, 0.66)]
			tint[SLOT_ROOF] = Color(0.26, 0.27, 0.30) * rng.randf_range(0.9, 1.1)
			mod_w = rng.randf_range(3.4, 4.4)
		"down":
			bt = [Color(0.72, 0.78, 0.86), Color(0.62, 0.68, 0.76), Color(0.80, 0.84, 0.88)]
			tt = [Color(0.44, 0.48, 0.54), Color(0.32, 0.35, 0.40)]
			tint[SLOT_ROOF] = Color(0.20, 0.22, 0.26) * rng.randf_range(0.9, 1.1)
			mod_w = rng.randf_range(2.4, 3.2)
		"res":
			bt = [Color(0.96, 0.82, 0.72), Color(0.86, 0.70, 0.62), Color(0.74, 0.60, 0.54), Color(0.90, 0.78, 0.66)]
			tt = [Color(0.74, 0.68, 0.60), Color(0.60, 0.55, 0.48)]
			tint[SLOT_ROOF] = Color(0.66, 0.32, 0.22) * rng.randf_range(0.85, 1.1)
			mod_w = rng.randf_range(2.2, 3.0)
		_:
			bt = [Color(1.02, 0.97, 0.92), Color(0.88, 0.82, 0.76), Color(1.08, 1.0, 0.92), Color(0.76, 0.73, 0.71), Color(0.94, 0.86, 0.80)]
			tt = [Color(0.60, 0.58, 0.54), Color(0.44, 0.44, 0.45), Color(0.70, 0.66, 0.60), Color(0.52, 0.50, 0.47)]
			tint[SLOT_ROOF] = Color(0.30, 0.32, 0.36) * rng.randf_range(0.85, 1.12)
			mod_w = rng.randf_range(1.9, 2.6)
	tint[SLOT_BRICK] = bt[rng.randi_range(0, bt.size() - 1)] * rng.randf_range(0.94, 1.04)
	tint[SLOT_TRIM] = tt[rng.randi_range(0, tt.size() - 1)]
	var has_cornice: = rng.randf() < 0.7
	var has_parapet: = rng.randf() < 0.45
	var st: Array = []
	for s in range(4):
		st.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()})
	var h: = float(floors) * STOREY
	# One surface for the whole far building: walls, roof cap and window rows all
	# go into slot 0 and carry their colour in the vertex colour, so a group of
	# buildings is one draw call instead of one per material.
	var wall_col: Color = tint[SLOT_BRICK]
	# the far surface carries the brick material for every face, and that texture is
	# brighter than the roof one, so the roof tint is scaled by the ratio measured
	# between the two on screen (169.7 -> 126.5 at the handover) to keep the roof
	# line the same brightness as the near building
	var roof_col: Color = tint[SLOT_ROOF] * 0.78
	var trim_col: Color = tint[SLOT_TRIM]
	tint[SLOT_BRICK] = wall_col
	_slab(st, Vector3(0, h * 0.5, 0), w, d, h, 4.0, SLOT_BRICK)
	# the near building carries a brick cornice band at the roof line; the far one
	# keeps the same band so the top edge does not change at the handover.
	if has_cornice:
		_slab(st, Vector3(0, h, 0), w + 0.6, d + 0.6, 0.6, 4.0, SLOT_BRICK)
	# parapet ring, same four slabs the near version puts round the roof
	if has_parapet:
		var cw: = w + 0.6
		var cd: = d + 0.6
		var pt: = 0.34
		var ph: = 0.75
		_slab(st, Vector3(0, h + ph * 0.5, cd * 0.5), cw + pt, pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(0, h + ph * 0.5, -cd * 0.5), cw + pt, pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(cw * 0.5, h + ph * 0.5, 0), pt, cd + pt, ph, 2.0, SLOT_BRICK)
		_slab(st, Vector3(-cw * 0.5, h + ph * 0.5, 0), pt, cd + pt, ph, 2.0, SLOT_BRICK)
	tint[SLOT_BRICK] = roof_col
	_slab(st, Vector3(0, h + 0.16, 0), w + 0.5, d + 0.5, 0.32, 4.0, SLOT_BRICK)
	# window rows: punched openings at the same heights as the near version, so the
	# handover changes the shape of the openings instead of adding windows to a
	# blank wall. Kept narrow with brick between them so they do not read as a band.
	# window rows on the same module grid the near version uses, so the openings
	# land where the near ones will be: n modules of mw across each facade.
	var win_col: = Color(0.20, 0.23, 0.28)
	var shop_col: = Color(0.15, 0.17, 0.21)
	var off: = 0.03
	var rows: Array = [[d * 0.5 + off, Vector3(0, 0, 1), w, true], [-d * 0.5 - off, Vector3(0, 0, -1), w, false]]
	for f in range(floors):
		var y0: = float(f) * STOREY + 0.95
		var y1: = y0 + 1.5
		for row in rows:
			var zf: float = row[0]
			var nrm: Vector3 = row[1]
			var length: float = row[2]
			var is_front: bool = row[3]
			var n: int = maxi(1, int(round(length / mod_w)))
			var mw: = length / float(n)
			for i in range(n):
				var t: = (float(i) + 0.5) * mw - length * 0.5
				if f == 0 and is_front:
					var sx0: float = t - mw * 0.5 + 0.10
					var sx1: float = t + mw * 0.5 - 0.10
					if nrm.z > 0.0:
						_q(st[SLOT_BRICK], Vector3(sx1, 0.35, zf), Vector3(sx1, 2.80, zf), Vector3(sx0, 2.80, zf), Vector3(sx0, 0.35, zf), nrm, 2.0, true, shop_col)
					else:
						_q(st[SLOT_BRICK], Vector3(sx0, 0.35, zf), Vector3(sx0, 2.80, zf), Vector3(sx1, 2.80, zf), Vector3(sx1, 0.35, zf), nrm, 2.0, true, shop_col)
					continue
				var ww: float = mw * 0.60
				var xa: float = t - ww * 0.5
				var xb: float = t + ww * 0.5
				if nrm.z > 0.0:
					_q(st[SLOT_BRICK], Vector3(xb, y0, zf), Vector3(xb, y1, zf), Vector3(xa, y1, zf), Vector3(xa, y0, zf), nrm, 2.0, true, win_col)
				else:
					_q(st[SLOT_BRICK], Vector3(xa, y0, zf), Vector3(xa, y1, zf), Vector3(xb, y1, zf), Vector3(xb, y0, zf), nrm, 2.0, true, win_col)
		var ns: int = maxi(1, int(round(d / mod_w)))
		var ms: = d / float(ns)
		for i in range(ns):
			var t2: = (float(i) + 0.5) * ms - d * 0.5
			var ww2: float = ms * 0.60
			var za: float = t2 - ww2 * 0.5
			var zb: float = t2 + ww2 * 0.5
			_q(st[SLOT_BRICK], Vector3(w * 0.5 + off, y0, zb), Vector3(w * 0.5 + off, y1, zb), Vector3(w * 0.5 + off, y1, za), Vector3(w * 0.5 + off, y0, za), Vector3(1, 0, 0), 2.0, true, win_col)
			_q(st[SLOT_BRICK], Vector3(-w * 0.5 - off, y0, za), Vector3(-w * 0.5 - off, y1, za), Vector3(-w * 0.5 - off, y1, zb), Vector3(-w * 0.5 - off, y0, zb), Vector3(-1, 0, 0), 2.0, true, win_col)
	# shopfront awning along the front, the one thing on the near building that
	# sticks out past the walls: 1.45 m deep for commercial blocks
	tint[SLOT_BRICK] = trim_col
	_slab(st, Vector3(0, 3.20, d * 0.5 + 0.725), w, 1.45, 0.12, 2.0, SLOT_BRICK)
	tint[SLOT_BRICK] = wall_col
	var out: Array = []
	for slot in range(4):
		var src: Dictionary = st[slot]
		var vv: PackedVector3Array = src["v"]
		if vv.is_empty():
			out.append(null)
			continue
		var tool: = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cc: PackedColorArray = src["c"]
		for i in range(vv.size()):
			tool.set_normal(src["n"][i])
			tool.set_uv(src["uv"][i])
			tool.set_color(cc[i])
			tool.add_vertex(vv[i])
		tool.index()
		out.append(tool.commit())
	return out

## Main thread only: wrap finished meshes in nodes that carry the shared materials.
func nodes_from(meshes: Array) -> Array:
	var out: Array = []
	for slot in range(meshes.size()):
		var mesh: = meshes[slot] as Mesh
		if mesh == null:
			out.append(null)
			continue
		var mi: = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats[slot]
		out.append(mi)
	return out

func build(w: float, d: float, floors: int, seed_v: int, shop: bool = true, dist: String = "old") -> Array:
	_make_mats()
	return nodes_from(build_meshes(w, d, floors, seed_v, shop, dist))

## Load every piece once on the main thread, so nothing loads a resource from a
## worker thread later.
func prewarm_pieces() -> void:
	var names: Array = []
	for f in DirAccess.get_files_at(PIECE_DIR):
		if String(f).ends_with(".gltf"):
			names.append(String(f).trim_suffix(".gltf"))
	names.sort()
	for nm in names:
		_load_piece(String(nm))
	print("KITPIECES prewarmed=", names.size(), " cached=", _pieces.size())

func tri_count(nodes: Array) -> int:
	var t: = 0
	for n in nodes:
		if n == null:
			continue
		var mi: = n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(si)
			var idx = arr[Mesh.ARRAY_INDEX]
			var v = arr[Mesh.ARRAY_VERTEX]
			if idx != null:
				t += int(idx.size() / 3)
			elif v != null:
				t += int(v.size() / 3)
	return t
