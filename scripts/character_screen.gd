extends CanvasLayer

## Pick a face. Runs the way the account screen does: show_now(), then a signal.
##
## The figures are the rig the game already walks around with, dressed from
## character_presets.gd. They live in their own SubViewport so the city behind the
## menu cannot bleed into the shot and the camera here is the only camera that
## draws them. Everything the player touches is 2D on the fixed 1280x720 canvas,
## lined up with the columns the 3D camera produces.

signal closed(ok: bool)

const Presets = preload("res://scripts/character_presets.gd")
const HumanRig = preload("res://scripts/human.gd")

const BG: Color = Color(0.07, 0.07, 0.09, 1.0)
const PANEL: Color = Color(0.13, 0.13, 0.16, 1.0)
const EDGE: Color = Color(0.30, 0.30, 0.36, 1.0)
const INK: Color = Color(0.94, 0.94, 0.96, 1.0)
const DIM: Color = Color(0.62, 0.63, 0.70, 1.0)
const ACCENT: Color = Color(0.98, 0.72, 0.20, 1.0)

## the 3D strip, in canvas pixels
const DESIGN_W: float = 1280.0
const DESIGN_H: float = 720.0
const VP_Y: int = 96
const VP_H: int = 430
const CAM_Z: float = 4.25
const CAM_Y: float = 1.02
const FOV: float = 40.0
const SPACING: float = 1.05
const HEAD_TOP: float = 1.99

var net: Node
var _font: Font
var _vp: SubViewport
var _figs: Array = []
var _cards: Array = []
var _names: Array = []
var _ticks: Array = []
var _pick: int = 0
var _busy: bool = false
var _msg: Label
var _ok_btn: Button
## the 1280x720 design, centred in whatever viewport the phone gives us
var _stage: Control

func _ready() -> void :
	# above the HUD (6) and the account screen (20): nothing of the game shows through
	layer = 21
	visible = false
	_font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var root: = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg: = ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# everything below is laid out on a fixed 1280x720 canvas, the size the cards
	# and the 3D strip were measured at; the canvas is then centred in the real
	# viewport and shrunk to fit if the viewport is narrower than 1280, so no
	# part of it is ever pushed off the edge
	_stage = Control.new()
	_stage.size = Vector2(DESIGN_W, DESIGN_H)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stage)

	var title: = Label.new()
	title.text = "اختار شخصيتك"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 30)
	title.size = Vector2(1280, 44)
	_stage.add_child(title)

	_build_stage()
	var strip: = TextureRect.new()
	strip.texture = _vp.get_texture()
	strip.position = Vector2(0, float(VP_Y))
	strip.size = Vector2(1280, float(VP_H))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(strip)

	var half_h: float = tan(deg_to_rad(FOV * 0.5)) * CAM_Z
	var px_m: float = float(VP_H) * 0.5 / half_h
	var top: float = float(VP_Y) + float(VP_H) * 0.5 + (CAM_Y - HEAD_TOP) * px_m - 20.0
	var bottom: float = float(VP_Y) + float(VP_H) * 0.5 + CAM_Y * px_m + 18.0
	for i in range(Presets.count()):
		_card(_stage, i, top, bottom)

	_msg = Label.new()
	_msg.add_theme_font_override("font", _font)
	_msg.add_theme_font_size_override("font_size", 18)
	_msg.add_theme_color_override("font_color", DIM)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.position = Vector2(0, 596)
	_msg.size = Vector2(1280, 30)
	_stage.add_child(_msg)

	_ok_btn = _big_button(_stage, "تمام", ACCENT, Vector2(462, 632), func() -> void : _confirm())
	var back: = _big_button(_stage, "رجوع", PANEL, Vector2(662, 632), func() -> void : _back())
	back.name = "back"
	_layout()
	get_viewport().size_changed.connect(_layout)

## Centre the design canvas in the viewport, shrinking it only if the viewport is
## narrower than the canvas. Called once at build and again on every resize.
func _layout() -> void :
	if _stage == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var k: float = minf(1.0, minf(vp.x / DESIGN_W, vp.y / DESIGN_H))
	_stage.scale = Vector2(k, k)
	_stage.position = Vector2((vp.x - DESIGN_W * k) * 0.5, (vp.y - DESIGN_H * k) * 0.5)

func _build_stage() -> void :
	_vp = SubViewport.new()
	_vp.size = Vector2i(1280, VP_H)
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	# only while the screen is up: on UPDATE_ALWAYS the five figures are drawn
	# every frame of the game as well, which is 113 draw calls at the apartment
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	visibility_changed.connect(_sync_vp)

	var we: = WorldEnvironment.new()
	var env: = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.64, 0.76)
	env.ambient_light_energy = 1.35
	we.environment = env
	_vp.add_child(we)

	var key: = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34, 34, 0)
	key.light_energy = 1.35
	_vp.add_child(key)
	var fill: = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-14, -128, 0)
	fill.light_energy = 0.45
	fill.light_color = Color(0.72, 0.78, 1.0)
	_vp.add_child(fill)

	var cam: = Camera3D.new()
	cam.fov = FOV
	_vp.add_child(cam)
	cam.position = Vector3(0.0, CAM_Y, CAM_Z)
	cam.look_at(Vector3(0.0, CAM_Y, 0.0))

	for i in range(Presets.count()):
		var p: Dictionary = Presets.at(i)
		var h: = HumanRig.new()
		h.set_look(p["look"])
		h.position = Vector3((float(i) - 2.0) * SPACING, 0.0, 0.0)
		# the rig faces -z; turn it to the camera
		h.rotation.y = PI
		h.pose_stand()
		_vp.add_child(h)
		for c in h.pelvis.get_children():
			if c is MeshInstance3D and c.mesh is BoxMesh:
				var bm2: BoxMesh = c.mesh
				if bm2.size.y > 0.15 and bm2.size.y < 0.21 and bm2.size.x < 0.15:
					# a seam, not a sticker: a third of the width and one shade off
					# the jacket it sits on
					bm2.size = Vector3(0.022, 0.19, 0.02)
					c.position = Vector3(0.0, 0.40, -0.206)
					var sm2: = StandardMaterial3D.new()
					sm2.albedo_color = Color.html(str(p["look"]["jacket"])).lightened(0.13)
					sm2.roughness = 0.8
					c.material_override = sm2
		_piece(h, str(p["piece"]))
		# a shadow pool under each one: without it they hang in the card instead of
		# standing on anything
		for sh in [[0.39, 0.052], [0.26, 0.026]]:
			var disc: = CylinderMesh.new()
			disc.top_radius = float(sh[0])
			disc.bottom_radius = float(sh[0])
			disc.height = 0.004
			disc.radial_segments = 24
			var dm3: = MeshInstance3D.new()
			dm3.mesh = disc
			var mm3: = StandardMaterial3D.new()
			mm3.albedo_color = Color(float(sh[1]), float(sh[1]), float(sh[1]) * 1.15)
			mm3.roughness = 1.0
			dm3.material_override = mm3
			dm3.position = h.position + Vector3(0.0, 0.004 if float(sh[0]) > 0.35 else 0.008, 0.0)
			_vp.add_child(dm3)
		_figs.append(h)

## The one piece that tells these five apart from across a street.
func _piece(h: Node3D, kind: String) -> void :
	var look: Dictionary = h.current_look()
	var jacket: Color = Color.html(str(look["jacket"]))
	var skin: Color = Color.html(str(look["skin"]))
	var dark: = Color(0.10, 0.10, 0.12)
	match kind:
		"cap":
			_mesh(h.head, "box", Vector3(0.255, 0.045, 0.255), Vector3(0.0, 0.205, 0.0), jacket.darkened(0.24))
			_mesh(h.head, "box", Vector3(0.245, 0.06, 0.245), Vector3(0.0, 0.245, 0.0), jacket.darkened(0.16))
			_mesh(h.head, "box", Vector3(0.20, 0.022, 0.105), Vector3(0.0, 0.188, -0.145), jacket.darkened(0.30))
		"bag":
			# the strap goes over the shoulder: up the chest, over the top, down the
			# back. Three segments, each on the body it crosses.
			var leather: = Color(0.20, 0.15, 0.10)
			var up_chest: = _mesh(h.pelvis, "box", Vector3(0.045, 0.44, 0.022), Vector3(0.085, 0.40, -0.196), leather)
			up_chest.rotation.z = 0.30
			var over: = _mesh(h.pelvis, "box", Vector3(0.045, 0.15, 0.022), Vector3(0.145, 0.615, -0.10), leather)
			over.rotation.z = 1.25
			var down_back: = _mesh(h.pelvis, "box", Vector3(0.045, 0.34, 0.022), Vector3(0.155, 0.46, 0.175), leather)
			down_back.rotation.z = - 0.18
			# the bag rides at the hip in front, where his hand would hold it
			_mesh(h.pelvis, "box", Vector3(0.22, 0.25, 0.11), Vector3(-0.175, 0.03, -0.105), Color(0.34, 0.24, 0.15))
			_mesh(h.pelvis, "box", Vector3(0.23, 0.05, 0.12), Vector3(-0.175, 0.155, -0.105), Color(0.28, 0.19, 0.12))
		"glasses":
			# two lenses and a bridge, so the eyes are still there between them
			_mesh(h.head, "box", Vector3(0.075, 0.042, 0.025), Vector3(0.055, 0.13, -0.126), dark)
			_mesh(h.head, "box", Vector3(0.075, 0.042, 0.025), Vector3(-0.055, 0.13, -0.126), dark)
			_mesh(h.head, "box", Vector3(0.045, 0.012, 0.02), Vector3(0.0, 0.133, -0.122), dark)
			_mesh(h.head, "box", Vector3(0.02, 0.012, 0.09), Vector3(0.108, 0.133, -0.07), dark)
			_mesh(h.head, "box", Vector3(0.02, 0.012, 0.09), Vector3(-0.108, 0.133, -0.07), dark)
		"hood":
			# a hood pushed back off the face, with the collar bunched at the neck
			_mesh(h.head, "sphere", Vector3(0.30, 0.30, 0.30), Vector3(0.0, 0.13, 0.09), jacket.darkened(0.12))
			_mesh(h.pelvis, "box", Vector3(0.33, 0.10, 0.29), Vector3(0.0, 0.58, 0.02), jacket.darkened(0.06))
		"headband":
			_mesh(h.head, "box", Vector3(0.206, 0.030, 0.196), Vector3(0.0, 0.188, 0.006), Color(0.85, 0.20, 0.18))
		_:
			_mesh(h.head, "box", Vector3(0.10, 0.02, 0.10), Vector3(0.0, 0.30, -0.06), skin)

## Pieces are put on the head node, so they follow the head wherever the pose takes it.
func _mesh(parent: Node3D, shape: String, size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var m: = MeshInstance3D.new()
	if shape == "sphere":
		var sm: = SphereMesh.new()
		sm.radius = size.x * 0.5
		sm.height = size.y
		m.mesh = sm
	else:
		var bm: = BoxMesh.new()
		bm.size = size
		m.mesh = bm
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.8
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

func _col_x(i: int) -> float:
	var half_w: float = tan(deg_to_rad(FOV * 0.5)) * CAM_Z * (1280.0 / float(VP_H))
	return 640.0 + (float(i) - 2.0) * SPACING / half_w * 640.0

func _card(root: Control, i: int, top: float, bottom: float) -> void :
	var w: float = 138.0
	var x: float = _col_x(i) - w * 0.5
	var frame: = Panel.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = Vector2(x, top)
	frame.size = Vector2(w, bottom - top)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)

	var name_l: = Label.new()
	name_l.text = str(Presets.at(i)["name"])
	name_l.add_theme_font_override("font", _font)
	name_l.add_theme_font_size_override("font_size", 21)
	name_l.add_theme_color_override("font_color", DIM)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.position = Vector2(x - 8.0, bottom + 8.0)
	name_l.size = Vector2(w + 16.0, 30)
	root.add_child(name_l)

	var tick: = Label.new()
	tick.text = "✓"
	tick.add_theme_font_override("font", _font)
	tick.add_theme_font_size_override("font_size", 22)
	tick.add_theme_color_override("font_color", ACCENT)
	tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tick.position = Vector2(x, top - 30.0)
	tick.size = Vector2(w, 26)
	tick.visible = false
	root.add_child(tick)

	var hit: = Button.new()
	var empty: = StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty)
	hit.add_theme_stylebox_override("hover", empty)
	hit.add_theme_stylebox_override("pressed", empty)
	hit.add_theme_stylebox_override("focus", empty)
	hit.position = Vector2(x, top)
	hit.size = Vector2(w, bottom - top + 44.0)
	hit.pressed.connect(func() -> void : _select(i))
	root.add_child(hit)

	_cards.append(frame)
	_names.append(name_l)
	_ticks.append(tick)

func _select(i: int) -> void :
	_pick = i
	_refresh()

func _refresh() -> void :
	for i in range(_cards.size()):
		var on: bool = i == _pick
		var frame: Panel = _cards[i]
		var sb: StyleBoxFlat = frame.get_theme_stylebox("panel")
		sb.border_color = ACCENT if on else EDGE
		sb.set_border_width_all(3 if on else 1)
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		var nm: Label = _names[i]
		nm.add_theme_color_override("font_color", ACCENT if on else DIM)
		var tk: Label = _ticks[i]
		tk.visible = on
		var fig: Node3D = _figs[i]
		fig.scale = Vector3.ONE

func _sync_vp() -> void :
	if _vp == null:
		return
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED

func show_now() -> void :
	visible = true
	_busy = false
	_msg.text = ""
	_ok_btn.disabled = false
	var start: int = 0
	if net != null and String(net.character) != "":
		start = Presets.index_of(String(net.character))
	_pick = start
	_refresh()

func _confirm() -> void :
	if _busy:
		return
	var slug: String = Presets.slug_for(_pick)
	if net == null:
		closed.emit(true)
		return
	_busy = true
	_ok_btn.disabled = true
	_msg.text = "بيتحفظ..."
	net.set_character(slug, func(reply: Dictionary) -> void :
		_busy = false
		_ok_btn.disabled = false
		if bool(reply.get("ok", false)):
			# the picker leaves the screen instead of sitting over the city it just
			# opened: the same defect he saw with the account form underneath
			visible = false
			closed.emit(true)
		else:
			# the server's own Arabic sentence, shown as it comes
			_msg.text = String(reply.get("error", "")))

func _back() -> void :
	visible = false
	closed.emit(false)

func _big_button(root: Control, text: String, col: Color, pos: Vector2, cb: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.add_theme_font_override("font", _font)
	b.custom_minimum_size = Vector2(156, 54)
	b.size = Vector2(156, 54)
	b.position = pos
	b.add_theme_font_size_override("font_size", 22)
	var sb: = StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", Color(0.10, 0.09, 0.07) if col == ACCENT else INK)
	b.pressed.connect(cb)
	root.add_child(b)
	return b
