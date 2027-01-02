extends Node3D
const PerfClock = preload("res://scripts/perf_clock.gd")
const FS = preload("res://scripts/framesplit.gd")

const CarReg = preload("res://scripts/car_registry.gd")

const CityScript = preload("res://scripts/city.gd")
const LookScript = preload("res://scripts/look.gd")
const CarScript = preload("res://scripts/car.gd")
const PlayerScript = preload("res://scripts/player.gd")
const WeaponRegScript = preload("res://scripts/weapon_registry.gd")
const CamScript = preload("res://scripts/chase_cam.gd")
const HudScript = preload("res://scripts/hud.gd")
const Spec = preload("res://scripts/spec.gd")
const PlacesScript = preload("res://scripts/places.gd")
const DialogScript = preload("res://scripts/dialog.gd")
const NpcSpeech = preload("res://scripts/npc_speech.gd")
const Signals = preload("res://scripts/signals.gd")
const IntroScript = preload("res://scripts/intro.gd")
const MapScript = preload("res://scripts/map.gd")
const JobsData = preload("res://scripts/jobs_data.gd")
const Showroom = preload("res://scripts/showroom.gd")
const PropsScript = preload("res://scripts/properties.gd")
const LifeScript = preload("res://scripts/life.gd")
const KitScript = preload("res://scripts/kit.gd")
const BootScript = preload("res://scripts/boot_screen.gd")
const ModeScript = preload("res://scripts/mode_screen.gd")
const AccountNetScript = preload("res://scripts/account_net.gd")
const AccountScreenScript = preload("res://scripts/account_screen.gd")
const CharacterScreenScript = preload("res://scripts/character_screen.gd")
const DiagScript = preload("res://scripts/diag.gd")
const Blob = preload("res://scripts/blob.gd")

var city: Node3D
var car: Node3D
var player: Node3D
var cam: Camera3D
var player_model: Node3D = null
var player_anim: AnimationPlayer = null
var hud: CanvasLayer
var places: Node3D
var props: Node3D
var dialog: CanvasLayer
var intro: CanvasLayer
var mode_screen: CanvasLayer
var account_net: Node
var account_screen: CanvasLayer
var character_screen: CanvasLayer
var map: CanvasLayer
var capturing: = false
var measuring: = false
var game_active: = false
var _boot_t0: int = 0
var _boot_last: int = 0
var _save_t: = 0.0
var boot: CanvasLayer = null
var _perf_t: = 0.0
var _perf_worst: = 0.0
var _perf_slow: = 0
var _perf_done: = false
var _control_frame: = -1
var _boot_closed: = false
var t_boot0: = 0

func _ready() -> void :
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var t_start: = Time.get_ticks_msec()
	t_boot0 = t_start
	print("PHASE engine_init_ms=", t_start)
	var args: = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--phone" in args:
		get_window().size = Vector2i(1600, 720)
	# screen=WxH lays the HUD out on a different phone shape, so a clipping bug
	# that only shows on a tall or a short screen can be seen on a frame
	for a0 in args:
		# the switch arrives with its dashes on, so strip them before matching:
		# "screen=1080x1920" never matched "--screen=1080x1920"
		var a0s: String = a0.trim_prefix("--")
		if a0s.begins_with("screen="):
			var wh: PackedStringArray = a0s.substr(7).split("x")
			if wh.size() == 2:
				var wv: = int(wh[0])
				var hv: = int(wh[1])
				get_window().size = Vector2i(wv, hv)
				get_window().content_scale_size = Vector2i(wv, hv)
	capturing = "--capture" in args
	measuring = "--measure" in args
	if capturing or measuring or "--fresh" in args:
		Story.reset()
	boot = BootScript.new()
	add_child(boot)
	boot.phase("init", t_start)
	_boot_shots = "--bootshots" in args
	_camwatch_on = "--camwatch" in args
	# frame 1 is the boot screen and nothing else: this is what ends the Android
	# splash, so it must not wait for any world building
	await get_tree().process_frame
	print("PHASE first_frame_ms=", Time.get_ticks_msec())
	boot.phase("first frame", Time.get_ticks_msec())
	_boot_t0 = Time.get_ticks_msec()
	boot.step("world")
	_bt("world")
	await _boot_shot("1-bootscreen")
	_setup_environment()
	await get_tree().process_frame
	var t_env: = Time.get_ticks_msec()
	city = CityScript.new()
	add_child(city)
	city.serial_kit = "--serkit" in OS.get_cmdline_user_args()
	city.build(Spec.WORLD_SEED)
	print("LOAD city ms=", Time.get_ticks_msec() - t_env)
	boot.phase("city", Time.get_ticks_msec() - t_env)
	boot.step("city")
	_bt("city")
	await _boot_shot("2-city")
	await get_tree().process_frame
	var t_sr: = Time.get_ticks_msec()
	_place_showroom()
	print("PHASE showroom ms=", Time.get_ticks_msec() - t_sr)
	var font: Font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	places = PlacesScript.new()
	places.city = city
	add_child(places)
	places.build(font)
	var t_placebuild: = Time.get_ticks_msec()
	if not ("--nomerge" in OS.get_cmdline_user_args()):
		if not ("nomerge" in OS.get_cmdline_user_args()):
			var t_mb: = Time.get_ticks_msec()
			places.merge_static_boxes()
			print("LOAD merge_boxes ms=", Time.get_ticks_msec() - t_mb)
			var t_ms: = Time.get_ticks_msec()
			places.merge_static_surfaces()
			places.merge_surfaces_per_surface()
			print("LOAD merge_surfaces ms=", Time.get_ticks_msec() - t_ms)
	print("LOAD places_build ms=", t_placebuild - t_env, " places_total ms=", Time.get_ticks_msec() - t_env)
	boot.phase("places", Time.get_ticks_msec() - t_placebuild)
	boot.step("places")
	_bt("places")
	await _boot_shot("3-places")
	await get_tree().process_frame
	if "--loadshot" in args:
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/loadscreen.png")
		print("LOADSHOT saved")
	props = PropsScript.new()
	add_child(props)
	props.build(font, places)
	print("LOAD props ms=", Time.get_ticks_msec() - t_env)
	places.props_owner = props
	props.restore(Story.saved.get("properties", {}))
	Jobs.places_ref = places
	Jobs.city_ref = city
	Jobs.font = font
	Jobs.restore(Story.saved.get("jobs", {}))
	print("boot: environment %d ms, city+places %d ms" % [t_env - t_start, Time.get_ticks_msec() - t_env])
	boot.step("properties")
	_bt("properties")
	await _boot_shot("4-properties")
	await get_tree().process_frame

	car = CarScript.new()
	add_child(car)
	var spawn: Vector3 = city.spawn_point()
	car.global_position = spawn
	car.rotation_degrees = Vector3(0, 0, 0)

	player = PlayerScript.new()
	add_child(player)
	player.global_position = spawn + Vector3(-2.6, -0.9, 1.2)
	_wire_player_model()

	player.set_car(car)
	player.city = city
	car.player = player
	player.properties = props
	props.player = player
	if props.equipped != "":
		props.call_deferred("equip_saved")
	city.setup_life(player, car)
	Net.attach(self, player, car, spawn)

	cam = CamScript.new()
	add_child(cam)
	cam.set_target(player)
	cam.current = true
	player.cam = cam

	dialog = DialogScript.new()
	add_child(dialog)
	player.dialog = dialog
	player.places = places
	places.player = player
	places.cam = cam
	var fl: = CanvasLayer.new()
	fl.layer = 11
	add_child(fl)
	var fr: = ColorRect.new()
	fr.color = Color(0, 0, 0, 0)
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fr)
	places.fade = fr

	boot.step("cars and people")
	_bt("cars and people")
	hud = HudScript.new()
	hud.add_to_group("game_hud")
	add_child(hud)
	if not ("--nodiag" in OS.get_cmdline_user_args()):
		diag = DiagScript.new()
		add_child(diag)
		diag.main = self
	# nothing of the game HUD shows until the loading layer is gone
	hud.visible = false
	hud.car = car
	hud.player = player
	props.hud = hud
	Jobs.hud = hud
	map = MapScript.new()
	add_child(map)
	map.city = city
	var t_map0: = Time.get_ticks_msec()
	map._ensure_texture()
	print("PHASE map_texture ms=", Time.get_ticks_msec() - t_map0)
	boot.step("map")
	_bt("map")
	map.player = player
	map.places = places
	map.hud = hud
	intro = IntroScript.new()
	add_child(intro)
	mode_screen = ModeScript.new()
	add_child(mode_screen)
	account_net = AccountNetScript.new()
	add_child(account_net)
	account_screen = AccountScreenScript.new()
	account_screen.net = account_net
	add_child(account_screen)
	_bt("account screen")
	character_screen = CharacterScreenScript.new()
	character_screen.net = account_net
	add_child(character_screen)

	# the account and character screens are built here, five rigs and their
	# materials, so they get their own line instead of hiding inside the rooms step
	_bt("screens")
	_warm_begin()
	_warm_step()
	boot.step("rooms")
	_bt("rooms")
	await _boot_shot("5-rooms")
	if "--hudinfo" in args:
		var w: = get_window()
		print("HUDINFO window=", w.size, " visible_rect=", get_viewport().get_visible_rect().size,
			" content_scale_size=", w.content_scale_size, " mode=", w.content_scale_mode,
			" aspect=", w.content_scale_aspect, " factor=", w.content_scale_factor,
			" safe=", DisplayServer.get_display_safe_area())
		for nm in ["_speed", "_unit", "_mode", "_stage", "_hint", "_obj", "_money", "_fps_lbl"]:
			var n = hud.get(nm)
			if n != null:
				print("HUDINFO ", nm, " rect=", (n as Control).get_global_rect(), " min=", (n as Control).get_minimum_size(), " txt=", String(n.text).substr(0, 26))
		var padn: = get_node_or_null("/root/Pad")
		if padn != null and padn.has_method("_layout"):
			print("HUDINFO pad ok")
		if map != null:
			print("HUDINFO map children=", map.get_child_count())
		get_tree().quit()
		return
	if "--lots" in args:
		var olds: Array = []
		for i in range(0, 10):
			for j in range(0, 10):
				var d: = String(city.district_of(i, j))
				if d == "old":
					olds.append("%d,%d reserved=%s center=%s" % [i, j, str(city.is_reserved_lot(i, j)), str(city.lot_center(i, j))])
		print("LOTS old_count=", olds.size())
		for s in olds:
			print("LOT ", s)
		get_tree().quit()
		return
	if "--matinfo" in args:
		_mat_info()
		get_tree().quit()
		return
	if "--texshot" in args:
		get_window().size = Vector2i(1600, 720)
		get_window().content_scale_size = Vector2i(1600, 720)
		_quality = "low"
		_apply_quality()
		game_active = true
		player.global_position = Vector3(75.5, 0.25, -310.0)
		player.rotation.y = - PI * 0.5
		cam.set_target(player)
		cam.snap_now()
		_control_frame = Engine.get_process_frames()
		var guard: = 0
		while not _boot_closed and guard < 900:
			await _frames(1)
			guard += 1
		for _l in find_children("*", "DirectionalLight3D", true, false):
			print("SHOTSTATE light shadow=", (_l as DirectionalLight3D).shadow_enabled, " msaa=", get_viewport().msaa_3d, " scale=", get_viewport().scaling_3d_scale)
		get_viewport().get_texture().get_image().save_png("/tmp/first_frame.png")
		await _frames(1)
		get_viewport().get_texture().get_image().save_png("/tmp/after1.png")
		await _frames(12)
		get_viewport().get_texture().get_image().save_png("/tmp/texshot.png")
		player.global_position = Vector3(60.0, 0.25, -348.0)
		await _frames(12)
		get_viewport().get_texture().get_image().save_png("/tmp/texshot2.png")
		print("TEXSHOT saved")
		get_tree().quit()
		return
	if "--houseshot" in args:
		get_window().size = Vector2i(1600, 720)
		get_window().content_scale_size = Vector2i(1600, 720)
		_quality = "low"
		_apply_quality()
		game_active = true
		player.frozen = true
		var hspot: = Vector3.ZERO
		var hi: = -1
		var hj: = -1
		for i in range(0, 9):
			for j in range(0, 9):
				if city.district_of(i, j) == "res" and not city.is_reserved_lot(i, j):
					hspot = city.lot_center(i, j)
					hi = i
					hj = j
					break
			if hspot != Vector3.ZERO:
				break
		print("HOUSESHOT lot=", hi, ",", hj, " centre=", hspot)
		var c3: = Camera3D.new()
		c3.fov = 70.0
		c3.far = 600.0
		add_child(c3)
		c3.current = true
		var g3: = 0
		while not _boot_closed and g3 < 900:
			await _frames(1)
			g3 += 1
		if boot != null:
			boot.queue_free()
			boot = null
		await _frames(3)
		var views: = [[Vector3(0.0, 1.7, -46.0), Vector3(0.0, 4.0, 0.0)], [Vector3( - 40.0, 1.7, -14.0), Vector3(0.0, 4.0, 0.0)], [Vector3(28.0, 1.7, 34.0), Vector3(0.0, 4.0, 0.0)]]
		for k in range(views.size()):
			var vv2: Array = views[k]
			c3.global_position = hspot + (vv2[0] as Vector3)
			c3.look_at(hspot + (vv2[1] as Vector3), Vector3.UP)
			await _frames(12)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png("/tmp/house%d.png" % k)
		print("HOUSESHOT saved")
		get_tree().quit()
		return
	if "--bootshot" in args:
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/bootshot.png")
		print("BOOTSHOT saved")
		get_tree().quit()
	player.entered_car.connect(_on_entered)
	player.died.connect(_on_player_died)
	player.exited_car.connect(_on_exited)
	player.wants_street.connect(_on_street_car)
	hud.save_requested.connect( func() -> void : save_game(true))
	hud.quality_requested.connect(_toggle_quality)
	hud.perf_requested.connect(_open_perfpanel)
	_open_perfpanel()
	if perfpanel != null:
		perfpanel.visible = false
	_install_framesplit()
	# A stale saved "high" from an earlier session was invisible in the menu (the row
	# showed no state) and could be the whole reason the phone sat at 8 fps. Reset it
	# once, to the platform default, and let his later choice stick from then on.
	if OS.get_name() == "Android" and str(Story.saved.get("quality", "low")) == "high" and not bool(Story.saved.get("quality_reset_039", false)):
		Story.saved["quality"] = "low"
		Story.saved["quality_reset_039"] = true
	_quality = str(Story.saved.get("quality", "low" if OS.get_name() == "Android" else "high"))
	_apply_quality()
	if "--lowq" in args:
		_quality = "low"
		_apply_quality()
	_look_ui = LookScript.new()
	add_child(_look_ui)
	_look_ui.player = player
	hud.look_requested.connect( func() -> void : _look_ui.open())
	_look_ui.changed.connect( func() -> void : save_game(false))
	var saved_look: Dictionary = Story.saved.get("look", {})
	if not saved_look.is_empty():
		player.rig.set_look(saved_look)
	Story.stage_changed.connect( func() -> void : save_game(false))
	props.changed.connect( func() -> void : save_game(false))
	print("boot: total %d ms, nodes %d" % [Time.get_ticks_msec() - t_start, get_tree().get_node_count()])
	if "--triinfo" in args:
		_run_triinfo()
	elif "--selfcheck" in args:
		var sc: Node = load("res://scripts/selfcheck.gd").new()
		add_child(sc)
		sc.run(self)
	elif "--modeshot" in args:
		await _run_modeshot()
		return
	elif "--accountshot" in args:
		await _run_accountshot()
	elif "--charshot" in args:
		await _run_charshot()
	elif "--accountmock" in args:
		await _run_accountmock()
	elif "--baycost" in args:
		await _run_baycost()
	elif "--baytour" in args:
		await _run_baytour()
	elif "--gangtour" in args:
		await _run_gangtour()
	elif "--roomregress" in args:
		await _run_roomregress()
	elif "--bayshot" in args:
		await _run_bayshot()
	elif "--driveshot" in args:
		await _run_driveshot()
	elif "--storytest" in args:
		_run_storytest()
	elif capturing:
		_run_capture()
	elif measuring:
		_run_measure()
	elif "--savetest" in args:
		_run_savetest()
	elif "--proptest" in args:
		_run_proptest()
	elif "--steertest" in args:
		await _run_steertest()
	elif "--crashtest" in args:
		await _run_crashtest()
	elif "--crashtest2" in args:
		await _run_crashtest2()
	elif "--npctest" in args:
		await _run_npctest()
	elif "--lighttest" in args:
		await _run_lighttest()
	elif "--steershot" in args:
		await _run_steershot()
	elif "--feeltest" in args:
		await _run_feeltest()
	elif "--savetest" in args:
		await _run_savetest()
	elif "--mapcost" in args:
		await _run_mapcost()
		return
	elif "--layersplit" in args:
		await _run_layersplit(args)
		return
	elif "--hudtree" in args:
		await _run_hudtree()
		return
	elif "--playerview" in args:
		await _run_playerview()
		return
	elif "--lifeparts" in args:
		await _run_lifeparts()
		return
	elif "--acctrace" in args:
		await _run_acctrace()
		return
	elif "--accttimeout" in args:
		await _run_accttimeout()
		return
	elif "--physcount" in args:
		await _run_physcount()
		return
	elif "--burst" in args:
		await _run_burst()
		return
	elif "--physsplit" in args:
		await _run_physsplit()
		return
	elif "--presys" in args:
		await _run_presys()
		return
	elif "--prezero" in args:
		await _run_prezero()
		return
	elif "--preparts" in args:
		await _run_preparts()
		return
	elif "--healthshots" in args:
		await _run_healthshots()
		return
	elif "--healthtest" in args:
		await _run_healthtest()
		return
	elif "--drawcount" in args:
		await _run_drawcount()
		return
	elif "--framecap" in args:
		await _run_framecap()
		return
	elif "--synctest" in args:
		await _run_synctest()
		return
	elif "--physbreak" in args:
		await _run_physbreak()
		return
	elif "--prebreak" in args:
		await _run_prebreak()
		return
	elif "--carseq" in args:
		await _run_carseq()
		return
	elif "--carsweep" in args:
		await _run_carsweep()
		return
	elif "--carcol" in args:
		await _run_carcol()
		return
	elif "--carab" in args:
		await _run_carab()
		return
	elif "--carpop" in args:
		await _run_carpop()
		return
	elif "--physcheck" in args:
		await _run_physcheck()
		return
	elif "--perfsanity" in args:
		await _run_perfsanity()
		return
	elif "--updatepanel" in args:
		await _run_updatepanel()
		return
	elif "--perfpanel" in args:
		game_active = true
		await _run_perfpanel()
		return
	elif "--perfcheck" in args:
		await _run_perfcheck()
	elif "--stallprobe" in args:
		await _run_stallprobe()
	elif "--driveprobe" in args:
		await _run_driveprobe()
	elif "--drawattrib" in args:
		await _run_drawattrib()
		return
	elif "--hitchprobe" in args:
		await _run_hitchprobe()
		return
	elif "--loddist" in args:
		await _run_loddist()
		return
	elif "--facadeshot" in args:
		await _run_facadeshot()
		return
	elif "--lodroundtrip" in args:
		await _run_lodroundtrip()
	elif "--attrib" in args:
		await _run_attrib()
	elif "--packprobe" in args:
		await _run_packprobe()
		return
	elif "--curtaintest" in args:
		await _run_curtaintest()
		return
	elif "--joinprobe" in args:
		await _run_joinprobe()
		return
	elif "--primowner" in args:
		await _run_primowner()
		return
	elif "--primrank" in args:
		await _run_primrank()
	elif "--whatdraws" in args:
		await _run_whatdraws()
		return
	elif "--streetshot" in args:
		await _run_streetshot()
		return
	elif "--mapsave" in args:
		await _run_mapsave()
		return
	elif "--footcam" in args:
		await _run_footcam()
	elif "--budgetprobe" in args:
		await _run_budgetprobe()
	elif "--cpuprobe" in args:
		await _run_cpuprobe()
	elif "--kitshot" in args:
		await _run_kitshot()
	elif "--dissolve" in args:
		await _run_dissolve()
	elif "--teaser" in args:
		await _run_teaser()
		return
	elif "--clip" in args:
		await _run_clip()
		return
	elif "--uishots" in args:
		await _run_uishots()
		return
	elif "--loddiff" in args:
		await _run_loddiff()
	elif "--popin" in args:
		await _run_popin()
	elif "--streetminaret" in args:
		await _run_streetminaret()
	elif "--mosqueonly" in args:
		await _run_mosqueonly()
	elif "--findmosque" in args:
		await _run_findmosque()
	elif "--minaret" in args:
		await _run_minaret()
	elif "--wallshot" in args:
		await _run_wallshot()
	elif "--normcheck" in args:
		await _run_normcheck()
	elif "--glassdump" in args:
		await _run_glassdump()
	elif "--uvdump" in args:
		await _run_uvdump()
	elif "--busoff" in args:
		await _run_busoff()
	elif "--busview" in args:
		await _run_busview()
	elif "--seatshot" in args:
		await _run_seatshot()
	elif "--speckle" in args:
		await _run_speckle()
	elif "--wheelshot" in args:
		await _run_wheelshot()
	elif "--lodcheck" in args:
		await _run_lodcheck()
	elif "--streetbuy" in args:
		await _run_streetbuy()
	elif "--streetbig" in args:
		await _run_streetbig()
	elif "--streetcar" in args:
		await _run_streetcar()
	elif "--meshcheck" in args:
		await _run_meshcheck()
	elif "--camreturn" in args:
		await _run_camreturn()
	elif "--camdrive90" in args:
		await _run_camdrive90()
	elif "--camshots" in args:
		await _run_camshots()
	elif "--camlogic" in args:
		await _run_camlogic()
	elif "--vidframes" in args:
		await _run_vidframes()
	elif "--camdrag" in args:
		await _run_camdrag()
	elif "--exitdim" in args:
		await _run_exitdim()
	elif "--looktest" in args:
		await _run_looktest()
	elif "--walkshot" in args:
		await _run_walkshot()
	elif "--vipersshot" in args:
		await _run_vipersshot()
	elif "--viperdev" in args:
		await _run_viperdev()
	elif "--jobtest" in args:
		await _run_jobtest()
	elif "--jobload" in args:
		await _run_jobload()
	elif "--jobrec" in args:
		await _run_jobrec()
	elif "--jobprobe" in args:
		await _run_jobprobe()
	elif "--cartest" in args:
		await _run_cartest()
	elif "--baycull" in args:
		await _run_baycull()
	elif "--drawsplit" in args:
		await _run_drawsplit()
	elif "--jobshots" in args:
		await _run_jobshots()
	elif "--heroshots" in args:
		await _run_heroshots()
	elif "--incarshot" in args:
		await _run_incarshot()

	elif "--startprobe" in args:
		await _run_startprobe()
	elif "--redprobe" in args:
		await _run_redprobe()
	elif "--drawaudit" in args:
		await _run_drawaudit()
	elif "--marchettishot" in args:
		await _run_marchettishot()
		return
	elif "--carshore" in args:
		await _run_carshore()
		return
	elif "--shoretest" in args:
		await _run_shoretest()
		return
	elif "--edgeshot" in args:
		await _run_edgeshot()
		return
	elif "--houndsshot" in args:
		await _run_houndsshot()
		return
	elif "--marpos" in args:
		await _run_marpos()
		return
	elif "--scrapshot" in args:
		await _run_scrapshot()
	elif "--shopshot" in args:
		await _run_shopshot()
	elif "--movetest" in args:
		await _run_movetest()
	elif "--showroomdrift" in args:
		await _run_showroomdrift()
		return
	elif "--baysweep" in args:
		await _run_baysweep()
		return
	elif "--padshot" in args:
		await _run_padshot()
	elif "--kitpreview" in args:
		await _run_kitpreview()
	elif "--showroomshot" in args:
		await _run_showroomshot()
	elif "--doortest" in args:
		await _run_doortest()
	elif "--lodshot" in args:
		await _run_lodshot()
	elif "--nearring" in args:
		_run_nearring()
	elif "--srdebug" in args:
		_run_srdebug()
	elif "--driveframes" in args:
		await _run_driveframes()
	elif "--citytest" in args:
		_run_citytest()
	elif "--carshow" in args:
		await _run_carshow()
	elif "--playershot" in args:
		await _run_playershot()
	elif "--gunwall" in args:
		await _run_gunwall()
	elif "--doorshot" in args:
		await _run_doorshot()
	elif "--gunshop" in args:
		await _run_gunshop()
	elif "--gunhand" in args:
		await _run_gunhand()
	elif "--heroshot" in args:
		await _run_heroshot()
	elif "--camtest" in args:
		await _run_camtest()
	elif "--walkin" in args:
		await _run_walkin()
	elif "--interiors" in args:
		await _run_interiors()
	elif "--probe" in args:
		await _run_probe()
	elif "--roomcheck" in args:
		_run_roomcheck()
	elif "--findred" in args:
		_run_findred()
	elif "--facecheck" in args:
		_run_facecheck()
	elif "--movecheck" in args:
		_run_movecheck()
	elif "--crowdstreet" in args:
		await _run_crowdstreet()
	elif "--playerwalk" in args:
		await _run_playerwalk()
	elif "--crowdhand" in args:
		await _run_crowdhand()
	elif "--dressshot" in args:
		await _run_dressshot()
	elif "--chardbg" in args:
		await _run_chardbg()
	elif "--cardbg" in args:
		await _run_cardbg()
	elif "--carswapall" in args:
		await _run_carswapall()
	elif "--carall" in args:
		await _run_carall()
	elif "--signtest" in args:
		_run_signtest()
	elif "--srquick" in args:
		await _run_srquick()
	elif "--carone" in args:
		await _run_carone()
	elif "--carsheet" in args:
		await _run_carsheet()
	elif "--placeshot" in args:
		await _run_placeshot()
	elif "--mapshot" in args:
		await _run_mapshot()
	elif "--mapproof" in args:
		await _run_mapproof()
	elif "--cityshot" in args:
		await _run_cityshot()
	elif "--carstats" in args:
		await _run_carstats()
		return
	elif "--shoptest" in args:
		await _run_shoptest()
		return
	elif "--riverview" in args:
		await _run_riverview()
		return
	elif "--drawsweep" in args:
		await _run_drawsweep()
		return
	elif "--sweep" in args:
		await _run_sweep()
	elif "--pedshot" in args:
		await _run_pedshot()
	elif "--trafftest" in args:
		await _run_trafftest()
	elif "--carshot" in args:
		await _run_carshot()
		await _run_playershot()
	elif "--inputtest" in args:
		await _run_inputtest()
	elif "--proberoads" in args:
		await _run_proberoads()
	elif "--avshot" in args:
		await _run_avshot()
	elif "--restorecheck" in args:
		_restore()
		await _frames(10)
		print("RESTORECHECK held=", WeaponHand.held_id(player), " pos=", player.global_position, " yaw=", player.rotation.y, " in_car=", player.in_car, " place=", places.current, " stage=", Story.stage, " money=", Story.money)
		get_tree().quit()
	elif Story.stage == 0 and Story.saved_player_pos() == null:
		# the loading bar has finished: he picks how he is playing before anything
		# else happens, and offline is the game exactly as it is today
		boot.visible = false
		var mode: String = ""
		while mode == "":
			mode_screen.show_now()
			# --offline presses the button for a headless check of the branch
			if "--offline" in args:
				await _frames(20)
				mode_screen._on_pressed("offline")
			# dev: presses the online button so a headless client can join a room
			if "--online" in args:
				await _frames(20)
				mode_screen._on_pressed("online")
			mode = await mode_screen.pick()
			if mode == "online":
				# the account step: sign in or create, then the character. Back out of
				# it and he is at the mode screen again, not in the city
				account_screen.show_now()
				var acct_ok: bool = await account_screen.closed
				if acct_ok:
					# then the face he plays as; the slug is what the server keeps
					# dev: the account already has a character, skip the picker
					if "--autochar" in args:
						pass
					else:
						character_screen.show_now()
						var face_ok: bool = await character_screen.closed
						if not face_ok:
							mode = ""
				else:
					mode = ""
		print("MODE picked=", mode)
		game_active = true
		# dev: joins the relay the moment the city is up, the way the HUD button
		# does, so a headless session can be one of the two clients in the room
		if "--joinnet" in args:
			await _frames(20)
			# --join= already dialed at startup: joining again would leave the room
			var jr: String = "already in" if String(Net.role) != "off" else String(Net.join_default())
			print("NETAUTO join -> ", jr)
		places.enter_instant("apartment")
		player.frozen = true
		# The black intro is off for now: he asked to go straight from the loading
		# screen into gameplay. The code and the IntroScript node stay in the tree,
		# and --intro brings it back.
		if "--intro" in args:
			boot.hide()
			var t_intro: = Time.get_ticks_msec()
			await intro.play()
			print("PHASE intro ms=", Time.get_ticks_msec() - t_intro)
		if hud != null:
			hud.visible = true
		player.frozen = false
		# the first frame of a new game: the indoor follow point sits close and low
		# enough that it cuts his feet at the bottom edge. A little height and
		# distance on this one shot only, so the player is whole in the frame.
		cam.follow_dist = 3.1
		cam.follow_height = 2.0
		cam.pitch_deg = 12.0
		cam.snap_now()
		_control_frame = Engine.get_process_frames()
		# the overlay goes the moment control is granted, not a frame count later:
		# on his device the frame-count close never fired and the loading layer
		# stayed on top of the running game
		if boot != null:
			boot.visible = false
		print("BOOT t=%d control granted (after intro)" % [Time.get_ticks_msec() - t_start])
	else:
		game_active = true
		var t_rest: = Time.get_ticks_msec()
		_restore()
		print("PHASE restore ms=", Time.get_ticks_msec() - t_rest)
		cam.snap_now()
		_control_frame = Engine.get_process_frames()
		if boot != null:
			boot.visible = false
		print("BOOT t=%d control granted (restored save)" % [Time.get_ticks_msec() - t_start])
	await get_tree().process_frame
	await get_tree().process_frame
	print("BOOT t=%d first 2 frames after control" % [Time.get_ticks_msec() - t_start])
	# Only now, with the player already able to move. A dead host must not be able
	# to cost a single frame of launch time, so this never runs in the loading path.
	_start_update_check()
	if "--boottime" in args:
		var bt_guard: = 0
		while not _boot_closed and bt_guard < 4000:
			await _frames(1)
			bt_guard += 1
		print("BOOTTIME total_ms=", Time.get_ticks_msec() - t_start, " after_control_frames=", bt_guard, " nodes=", get_tree().get_node_count())
		get_tree().quit()
		return

func _mat_info() -> void :
	var sigs: = {}
	var total: = 0
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var m: Material = mi.material_override
			if m == null:
				m = mi.get_active_material(0)
			total += 1
			var sig: = "null"
			if m is StandardMaterial3D:
				var sm: StandardMaterial3D = m
				sig = "STD a%d n%d o%d e%d v%d t%d s%d" % [
					int(sm.albedo_texture != null), int(sm.normal_enabled),
					int(sm.orm_texture != null), int(sm.emission_enabled),
					int(sm.vertex_color_use_as_albedo), int(sm.transparency != 0), int(sm.shading_mode)]
			elif m is ShaderMaterial:
				var sh: Shader = (m as ShaderMaterial).shader
				sig = "SH " + (sh.resource_path if sh != null else "?")
			elif m != null:
				sig = "OTHER " + m.get_class()
			sigs[sig] = int(sigs.get(sig, 0)) + 1
	print("MATINFO meshes=", total, " unique=", sigs.size())
	for k in sigs:
		print("MATINFO ", sigs[k], "  ", k)

## Walks the three gang places: a frame of the frontage from the street, then a
## frame of the room behind its door, so "real frontage and real interior" can be
## checked on pixels instead of on the code that builds them.
## The screen between the loading bar and the city, and what it says when Online
## is pressed before the account step exists.
func _run_modeshot() -> void:
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(10)
	boot.visible = false
	mode_screen.show_now()
	await _frames(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("/tmp/mode")
	get_viewport().get_texture().get_image().save_png("/tmp/mode/mode.png")
	mode_screen._on_pressed("online")
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/mode/mode_online.png")
	print("MODESHOT saved")
	get_tree().quit()

func _run_accountshot() -> void:
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(10)
	boot.visible = false
	DirAccess.make_dir_recursive_absolute("/tmp/acct")
	account_screen.show_now()
	await _frames(14)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/acct/login.png")
	print("ACCTSHOT saved")
	get_tree().quit()

## Proves the account and character calls against a local mock server, both the
## accepted path and a refusal, so the screen is not shipped on a code reading.
## What the workshop bay costs the frame, and what leaving the car out of it would
## save: the same camera twice, with the car and its loose parts hidden the second time.
## The garage built one piece at a time: the same two cameras after each piece, with
## the draw calls of the street frame, so the cost of every piece is on the record.
func _run_baytour() -> void:
	game_active = true
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(20)
	# the loading overlay has to be off the screen, or every frame is the same frame
	boot.visible = false
	for cl in find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	await _frames(10)
	var door: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	for d in places.doors:
		if String(d["place"]) == "vipers" and not bool(d["inside"]):
			door = d["pos"]
			yaw = float(d["yaw"])
	var outward: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var c: Vector3 = door
	var pad_nodes: Array = find_children("baypad*", "Node3D", true, false)
	if pad_nodes.size() > 0:
		c = (pad_nodes[0] as Node3D).global_position
	if "--baydump" in OS.get_cmdline_user_args():
		_dump_bay(c)
	var sets: Dictionary = places.bay_parts
	for nm in sets.keys():
		for n in sets[nm]:
			(n as Node3D).visible = false
		print("BAYTOUR group=", nm, " pieces=", (sets[nm] as Array).size())
	# a close look at the lift on its own, for judging the thing itself rather
	# than guessing at it through the street frame
	if "--liftzoom" in OS.get_cmdline_user_args():
		for nm in sets.keys():
			for n in sets[nm]:
				(n as Node3D).visible = (nm in ["lift", "pad", "glow"])
		var ln: Array = find_children("baylift*", "Node3D", true, false)
		var lo: Vector3 = Vector3(999.0, 999.0, 999.0)
		var hi: Vector3 = Vector3( - 999.0, - 999.0, - 999.0)
		for n in ln:
			var gp: Vector3 = (n as Node3D).global_position
			lo = Vector3(minf(lo.x, gp.x), minf(lo.y, gp.y), minf(lo.z, gp.z))
			hi = Vector3(maxf(hi.x, gp.x), maxf(hi.y, gp.y), maxf(hi.z, gp.z))
		print("LIFTZOOM pieces=", ln.size(), " lo=", lo, " hi=", hi)
		for n in ln:
			print("LIFTZOOM piece ", (n as Node3D).global_position)
		var lc: Vector3 = (lo + hi) * 0.5
		var zcam: = Camera3D.new()
		zcam.far = 400.0
		zcam.fov = 48.0
		add_child(zcam)
		zcam.current = true
		DirAccess.make_dir_recursive_absolute("/tmp/baytour")
		var shots: Array = [["front", Vector3(lo.x - 1.45, 0.86, lc.z), Vector3(lc.x, 0.38, lc.z)], 
				["quarter", Vector3(lo.x - 1.05, 1.32, lc.z + 1.55), Vector3(lc.x - 0.1, 0.34, lc.z + 0.35)]]
		for s in shots:
			zcam.global_position = s[1]
			zcam.look_at(s[2], Vector3.UP)
			await _frames(10)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/baytour/liftzoom_%s.png" % String(s[0]))
			print("LIFTZOOM shot=", s[0], " from=", s[1])
		get_tree().quit()
		return
	var scam: = Camera3D.new()
	scam.far = 400.0
	scam.fov = 62.0
	add_child(scam)
	var icam: = Camera3D.new()
	icam.far = 400.0
	icam.fov = 68.0
	add_child(icam)
	DirAccess.make_dir_recursive_absolute("/tmp/baytour")
	for st in ["base", "pad", "ramp", "shutter", "glow", "lift"]:
		if st != "base":
			for n in sets[st]:
				(n as Node3D).visible = true
		# the HUD puts itself back on every frame, so it is stopped, not just hidden
		if hud != null:
			hud.process_mode = Node.PROCESS_MODE_DISABLED
			hud.visible = false
		scam.global_position = c + outward * 7.2 + Vector3(0.0, 1.68, 0.0)
		scam.look_at(Vector3(c.x, 1.45, c.z), Vector3.UP)
		scam.current = true
		await _frames(8)
		await RenderingServer.frame_post_draw
		if st == "lift":
			for n in find_children("baylift*", "Node3D", true, false):
				var p: Vector2 = scam.unproject_position((n as Node3D).global_position)
				print("BAYPROJ street ", (n as Node3D).global_position, " -> ", p)
		var calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("/tmp/baytour/street_%s.png" % st)
		icam.global_position = c + outward * 2.95 + Vector3(0.0, 1.50, 0.0)
		icam.look_at(Vector3(c.x - outward.x * 0.7, 1.12, c.z - outward.z * 0.7), Vector3.UP)
		icam.current = true
		await _frames(8)
		await RenderingServer.frame_post_draw
		if st == "lift":
			for n in find_children("baylift*", "Node3D", true, false):
				print("BAYPROJ inside ", (n as Node3D).global_position, " -> ", icam.unproject_position((n as Node3D).global_position))
		get_viewport().get_texture().get_image().save_png("/tmp/baytour/inside_%s.png" % st)
		print("BAYTOUR ", st, " street_calls=", calls, " street_prims=", prims)
	# a clean A/B on the same camera: every piece off, then every piece on, with a
	# long settle either side, because the per stage reads above came back identical
	scam.current = true
	scam.global_position = c + outward * 7.2 + Vector3(0.0, 1.68, 0.0)
	scam.look_at(Vector3(c.x, 1.45, c.z), Vector3.UP)
	for nm in sets.keys():
		for n in sets[nm]:
			(n as Node3D).visible = false
	await _frames(40)
	await RenderingServer.frame_post_draw
	var off_calls: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var off_prims: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print("BAYTOUR perf_off calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	for nm in sets.keys():
		for n in sets[nm]:
			(n as Node3D).visible = true
	await _frames(40)
	await RenderingServer.frame_post_draw
	var on_calls: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var on_prims: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print("BAYTOUR perf_on calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("BAYTOUR AB pieces_off calls=", off_calls, " prims=", off_prims, " pieces_on calls=", on_calls, " prims=", on_prims)
	# does the counter move at all? hide the whole place and read it
	places.visible = false
	await _frames(20)
	await RenderingServer.frame_post_draw
	print("BAYTOUR counter_check places_hidden calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	places.visible = true
	print("BAYTOUR bay_centre=", c, " door=", door)
	get_tree().quit()

func _run_baycost() -> void:
	game_active = true
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(20)
	var door: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	for d in places.doors:
		if String(d["place"]) == "vipers" and not bool(d["inside"]):
			door = d["pos"]
			yaw = float(d["yaw"])
	var outward: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var bcam: = Camera3D.new()
	bcam.far = 400.0
	bcam.fov = 65.0
	add_child(bcam)
	bcam.global_position = door + outward * 8.0 + Vector3(0.0, 1.70, 0.0)
	bcam.look_at(Vector3(door.x - outward.x * 1.0, 1.30, door.z - outward.z * 1.0), Vector3.UP)
	bcam.current = true
	await _frames(14)
	await RenderingServer.frame_post_draw
	print("BAYCOST door=", door, " with_car calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	DirAccess.make_dir_recursive_absolute("/tmp/bay")
	get_viewport().get_texture().get_image().save_png("/tmp/bay/bay_with_car.png")
	var hid: = 0
	for n in find_children("bay_*", "Node3D", true, false):
		(n as Node3D).visible = false
		hid += 1
	await _frames(8)
	await RenderingServer.frame_post_draw
	print("BAYCOST hidden=", hid, " empty_bay calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_viewport().get_texture().get_image().save_png("/tmp/bay/bay_empty.png")
	get_tree().quit()

func _run_accountmock() -> void:
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	boot.visible = false
	print("MOCK base=", account_net.base)
	account_net.signup("mocksignup", "secret123", func(r: Dictionary) -> void :
		print("MOCK signup ok=", r.get("ok"), " got_token=", String(r.get("token", "")) != "", " code=", r.get("code"), " error=", r.get("error")))
	await _frames(45)
	character_screen.show_now()
	character_screen._select(1)
	await _frames(4)
	character_screen.closed.connect(func(ok: bool) -> void :
		print("MOCK confirm closed ok=", ok, " stored_character=", account_net.character))
	character_screen._confirm()
	await _frames(45)
	account_net.set_character("bad slug!", func(r: Dictionary) -> void :
		print("MOCK refusal ok=", r.get("ok"), " code=", r.get("code"), " error=", r.get("error")))
	await _frames(45)
	print("MOCK end")
	get_tree().quit()

func _run_charshot() -> void:
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(10)
	boot.visible = false
	DirAccess.make_dir_recursive_absolute("/tmp/chars")
	character_screen.show_now()
	await _frames(16)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/chars/char.png")
	# a second frame with another card chosen, so the selected state can be judged
	character_screen._select(2)
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/chars/char2.png")
	print("CHARSHOT saved")
	get_tree().quit()

func _run_gangtour() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(20)
	DirAccess.make_dir_recursive_absolute("/tmp/gang")
	var fcam: = Camera3D.new()
	fcam.far = 400.0
	fcam.fov = 60.0
	add_child(fcam)
	for id in ["vipers", "marchetti", "scrap"]:
		var enter: Dictionary = {}
		for d in places.doors:
			if String(d["place"]) == id and not bool(d["inside"]):
				enter = d
		if enter.is_empty():
			print("GANGTOUR ", id, " NO DOOR")
			continue
		var door: Vector3 = enter["pos"]
		var yaw: float = float(enter["yaw"])
		var outward: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
		player.global_position = door + outward * 6.0
		player.rotation.y = yaw
		player.velocity = Vector3.ZERO
		# a free camera square on the frontage: the chase cam reads the player, not
		# the building, and the building is what this probe is about
		fcam.global_position = door + outward * 17.0 + Vector3(0.0, 4.2, 0.0)
		fcam.look_at(Vector3(door.x, 3.2, door.z), Vector3.UP)
		fcam.current = true
		await _frames(10)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/gang/%s_out.png" % id)
		print("GANGTOUR ", id, " out door=", door, " player=", player.global_position)
		places.enter_instant(id)
		await _frames(12)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/gang/%s_in.png" % id)
		print("GANGTOUR ", id, " in current=", places.current, " indoor=", cam.interior, " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		places.current = ""
		city.visible = true
		cam.interior = false
		await _frames(6)
	get_tree().quit()

func _run_roomregress() -> void:
	game_active = true
	Story.stage = 5
	Story._apply_unlocks()
	_control_frame = Engine.get_process_frames()
	while not _boot_closed:
		await get_tree().process_frame
	while _warm_cam != null:
		await get_tree().process_frame
	var failures: int = 0
	var pad: Node = get_node("/root/Pad")
	for id in ["apartment", "scrap"]:
		var enter: Dictionary = {}
		var leave: Dictionary = {}
		for d in places.doors:
			if d["place"] != id:
				continue
			if d["inside"]:
				leave = d
			else:
				enter = d
		player.global_position = leave["dest"]
		player.velocity = Vector3.ZERO
		cam.snap_now()
		await _frames(4)
		var has_entry: bool = places.target_near(player.global_position).get("label_key") == "prompt_door"
		var touch_entry: bool = pad.get("_interact_available") and pad.call("_zone_at", pad.get("_hand")) == "hand"
		_touch(pad.get("_hand"), 0, true)
		await _frames(2)
		_touch(pad.get("_hand"), 0, false)
		var entry_guard: int = 0
		while (places.busy or places.current != id) and entry_guard < 100:
			await get_tree().process_frame
			entry_guard += 1
		await _frames(8)
		await RenderingServer.frame_post_draw
		var ap: bool = places.current == id and not city.visible and cam.interior and not player.frozen
		var has_exit: bool = places.target_near(player.global_position).get("label_key") == "prompt_leave"
		print("ROOMREG ", id, " entry=", has_entry, " indoor=", ap, " exit_prompt=", has_exit, " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("/tmp/roomreg-%s.png" % id)
		var touch_exit: bool = pad.get("_interact_available") and pad.call("_zone_at", pad.get("_hand")) == "hand"
		_touch(pad.get("_hand"), 0, true)
		await _frames(2)
		_touch(pad.get("_hand"), 0, false)
		var exit_guard: int = 0
		while (places.busy or places.current != "") and exit_guard < 100:
			await get_tree().process_frame
			exit_guard += 1
		await _frames(8)
		var left: bool = places.current == "" and city.visible and not cam.interior and not player.frozen
		print("ROOMREG ", id, " back_outside=", left, " input_near_entry=", touch_entry, " input_near_exit=", touch_exit)
		if not (has_entry and ap and has_exit and left and touch_entry and touch_exit):
			failures += 1
	places.enter_instant("apartment")
	await _frames(8)
	await RenderingServer.frame_post_draw
	var instant: bool = cam.interior and places.current == "apartment"
	print("ROOMREG instant_interior_cam=", instant, " camera_pos=", cam.global_position, " failures=", failures + int(not instant))
	get_viewport().get_texture().get_image().save_png("/tmp/roomreg-instant.png")
	var no_target: bool = not pad.get("_interact_available") and pad.call("_zone_at", pad.get("_hand")) != "hand"
	print("ROOMREG hidden_when_far=", no_target)
	if not no_target:
		failures += 1
	Story.saved["player_pos"] = [82.55, 0.55, -393.5]
	Story.saved["player_yaw"] = PI
	Story.saved["place"] = "apartment"
	Story.saved["in_car"] = false
	_restore()
	var restored: bool = cam.interior and places.current == "apartment" and player.global_position.distance_to(Vector3(82.55, 0.55, -393.5)) < 0.01
	print("ROOMREG restore_preserves_pos_and_camera=", restored)
	car.freeze = true
	car.global_position = Vector3(60.0, 0.4, -302.0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	player.global_position = car.global_position + Vector3(1.8, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	await _frames(6)
	var car_button: bool = player._near_car and pad.get("_interact_available")
	_touch(pad.get("_hand"), 0, true)
	await _frames(2)
	_touch(pad.get("_hand"), 0, false)
	await _frames(4)
	var car_enter: bool = player.in_car and pad.mode == "drive"
	var exit_zone: bool = pad.call("_zone_at", pad.get("_exit")) == "exit"
	_touch(pad.get("_exit"), 0, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_touch(pad.get("_exit"), 0, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var car_exit: bool = not player.in_car and pad.mode == "foot"
	print("ROOMREG car_button=", car_button, " car_enter=", car_enter, " car_exit_zone=", exit_zone, " car_exit=", car_exit, " speed=", car.speed_kmh)
	get_tree().quit(1 if failures or not instant or not restored or not (car_button and car_enter and exit_zone and car_exit) else 0)

func save_game(manual: = false) -> void :
	if player == null or car == null:
		return
	Story.save_state({
		"player_pos": [player.global_position.x, player.global_position.y, player.global_position.z], 
		"player_yaw": player.rotation.y, 
		"car_pos": [car.global_position.x, car.global_position.y, car.global_position.z], 
		"car_yaw": car.rotation.y, 
		"in_car": player.in_car, 
		"place": places.current, 
		"properties": props.serialize() if props != null else {}, 
		"jobs": Jobs.serialize(), 
		"health": player.health, 
	})
	if manual and hud != null:
		hud.show_toast()

func _restore() -> void :
	var pp = Story.saved_player_pos()
	if pp == null:
		return
	var cp = Story.saved_car_pos()
	if cp != null:
		car.global_position = cp
		car.rotation.y = float(Story.saved.get("car_yaw", 0.0))
		car.reset_physics_interpolation()
	player.global_position = pp
	player.rotation.y = float(Story.saved.get("player_yaw", 0.0))
	places.sync_camera_at_position()
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	if bool(Story.saved.get("in_car", false)):
		player.enter_car()
	# a save written before the health system has no health key: full health is
	# the right reading of that, and the old save still loads
	player.health = clampf(float(Story.saved.get("health", 100.0)), 1.0, 100.0)
	if Story.saved.has("car_id"):
		car.use_registry_car(String(Story.saved["car_id"]))
	print("RESTORE pos=", pp, " place=", places.current, " in_car=", player.in_car, " car=", Story.saved.get("car_id", "stock"))

func _run_savetest() -> void :
	# A build must load a save written by the build before it. This is a hard
	# requirement, so the test runs four cases and prints every result:
	#   legacy  - a save in the shape the shipped build (versionCode 4) writes
	#   round   - write, re-save, reload, values survive
	#   corrupt - main file damaged, backup must take over
	#   stats   - the stats file loads and clamps
	var dir: = DirAccess.open("user://")
	var keep: = ["story.json", "story.json.bak", "stats.json"]
	if dir != null:
		for k in keep:
			if dir.file_exists(k):
				dir.copy("user://" + k, "user://" + k + ".keep")
	var legacy: = {
		"v": 2,
		"stage": 2,
		"money": 1250,
		"visited": ["shop", "cafe"],
		"player_pos": [10.5, 0.2, -20.25],
		"player_yaw": 1.25,
		"car_pos": [11.0, 0.0, -21.5],
		"car_yaw": 0.5,
		"in_car": false,
		"place": "shop",
		"properties": {},
	}
	var f: = FileAccess.open(Story.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	Story.load_state()
	print("SAVETEST legacy stage=", Story.stage, " money=", Story.money, " visited_shop=", Story.is_visited("shop"), " pos=", Story.saved_player_pos())
	Story.money = 999
	Story.save_state({"player_pos": [1.0, 0.2, 2.0], "place": "marchetti"})
	Story.load_state()
	print("SAVETEST round money=", Story.money, " pos=", Story.saved_player_pos(), " place=", Story.saved.get("place", "?"))
	var g: = FileAccess.open(Story.SAVE_PATH, FileAccess.WRITE)
	g.store_string("{ this is not json")
	g.close()
	Story.load_state()
	print("SAVETEST corrupt_main loaded_backup money=", Story.money, " stage=", Story.stage, " place=", Story.saved.get("place", "?"))
	var st: = FileAccess.open("user://stats.json", FileAccess.WRITE)
	st.store_string(JSON.stringify({"values": {"driving": 12.0}, "xp": {"driving": 40.0}}))
	st.close()
	Stats.load_state()
	print("SAVETEST stats driving=", Stats.percent("driving"))
	if dir != null:
		for k2 in keep:
			if dir.file_exists(k2 + ".keep"):
				if dir.file_exists(k2):
					dir.remove(k2)
				dir.copy("user://" + k2 + ".keep", "user://" + k2)
				dir.remove(k2 + ".keep")
	print("SAVETEST done")
	get_tree().quit()

func _notification(what: int) -> void :
	if not game_active:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
	or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_game(false)

func _process(_d: float) -> void :
	var _pcX: int = PerfClock.begin()
	if Engine.get_process_frames() % 30 == 0 and places != null and places.has_method("cull_lights"):
		var _cc: Camera3D = get_viewport().get_camera_3d()
		places.cull_lights(_cc.global_position if _cc != null else player.global_position)
	if player_anim != null and player != null:
		var sp: float = player.speed_now
		var want: String = "Run" if sp > 4.2 else ("Walk" if sp > 0.25 else "Walk")
		if player_anim.has_animation(want) and player_anim.current_animation != want:
			player_anim.play(want)
		player_anim.speed_scale = clampf(sp / 3.0, 0.35, 1.8)
	if not Story.finished() and places != null and not places.inside():
		var tp = Story.target_pos()
		if tp != null:
			var flat: = Vector2(player.global_position.x - (tp as Vector3).x, player.global_position.z - (tp as Vector3).z).length()
			var need_car: = Story.need_car()
			if flat < (10.0 if need_car else 6.0) and ( not need_car or player.in_car):
				Story.advance()
	# a live run is paid the moment he stops at the drop, in the car or on foot
	if Jobs.active and player != null and game_active:
		# in the car the car is what has to arrive, not the man: enter_car hides
		# the player and stops his physics, so his position stops following
		var in_c: bool = player.in_car and car != null
		var jpos: Vector3 = car.global_position if in_c else player.global_position
		var jkmh: float = car.speed_kmh if in_c else 0.0
		Jobs.set_taken(in_c)
		if Jobs.try_complete(jpos, in_c, jkmh):
			if hud != null:
				hud.show_text_toast(Locale.t("job_paid") % Jobs.pay())
			save_game()
	if _warm_cam != null and game_active:
		_warm_step()
	# Pre-warm the street behind the loading screen: one camera that sees the whole
	# city draws every material and uploads every texture once, before the player
	# is looking. The recorder showed single boot frames pulling 15 to 43 MB of
	# texture and one frame where the whole city is drawn for the first time; that
	# cost belongs here, not on the first drive.
	if not _city_warmed and _control_frame >= 0:
		_city_warmed = true
		_prewarm_city()
	if not _boot_closed and _control_frame >= 0 \
	and Engine.get_process_frames() - _control_frame >= 3:
		_boot_closed = true
		if _boot_shots:
			await _boot_shot("6-handoff-before")
		boot.phase("first frame", Time.get_ticks_msec() - t_boot0)
		# hide the loading layer first, then reveal the HUD, so no frame ever shows
		# the two composited together
		boot.visible = false
		if _boot_shots:
			await _boot_shot("7a-boot-hidden")
		boot.done()
		if hud != null:
			hud.visible = true
		if _boot_shots:
			await _boot_shot("7-handoff-after")
			for _pf in range(60):
				await get_tree().process_frame
			await _boot_shot("8-playing")
		print("BOOT t=%d loading screen down (scene complete)" % Time.get_ticks_msec())
	if _camwatch_on and _boot_closed and _camwatch_i < 120:
		_camwatch_i += 1
		var vc: Camera3D = get_viewport().get_camera_3d()
		var cn: String = "null"
		if vc != null:
			if vc == cam:
				cn = "chase"
			elif _warm_cam != null and vc == _warm_cam:
				cn = "WARM"
			else:
				cn = String(vc.name)
		print("CAMW f=", _camwatch_i, " current=", cn, " dist=", snappedf(cam.global_position.distance_to(player.global_position), 0.01),
			" cam=", cam.global_position, " pl=", player.global_position, " interior=", cam.interior, " place=", places.current, " warm=", _warm_cam != null)
		if _camwatch_i == 2 or _camwatch_i == 10 or _camwatch_i == 40 or _camwatch_i == 90:
			DirAccess.make_dir_recursive_absolute("/tmp/camwatch")
			get_viewport().get_texture().get_image().save_png("/tmp/camwatch/f%03d.png" % _camwatch_i)
	if game_active and _perf_t < 1.2:
		print("FRAME ms=", int(_d * 1000.0))
	if game_active and not _perf_done:
		_perf_t += _d
		if _d > 0.1:
			_perf_slow += 1
			_perf_worst = maxf(_perf_worst, _d)
		if _perf_t >= 15.0:
			_perf_done = true
			var f: = FileAccess.open("user://perf.log", FileAccess.WRITE)
			if f != null:
				f.store_line("first15s worst_frame_ms=%d frames_over_100ms=%d" % [int(_perf_worst * 1000.0), _perf_slow])
				f.close()
			print("PERF first15s worst_frame_ms=", int(_perf_worst * 1000.0), " frames_over_100ms=", _perf_slow)
	if game_active:
		_save_t += _d
		if _save_t >= 60.0:
			_save_t = 0.0
			save_game(false)
	if game_active:
		var pad5: = get_node_or_null("/root/Pad")
		if pad5 != null and car != null:
			pad5.car_speed = car.speed_kmh
	if game_active and player != null and not player.in_car:
		_shop_tick()
		_npc_tick()
	if game_active and player != null and player.in_car:
		_npc_drive_tick()
	if player != null and player.in_car and car.speed_kmh < 8.0 and Engine.get_process_frames() > player.enter_frame:
		var pad: = get_node_or_null("/root/Pad")
		if Input.is_action_just_pressed("interact") or (pad != null and pad.consume_interact()):
			player.exit_car()
	PerfClock.add("main", _pcX)


var _life: Node3D = null
var _npc_near: int = - 1
var _npc_met: Dictionary = {}
var _npc_cool: Dictionary = {}


func _life_node() -> Node3D:
	if _life != null and is_instance_valid(_life):
		return _life
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			_life = ch
			break
	return _life

## The street pedestrians are MultiMesh instances with no node to stand next to;
## the full-body avatars are the ones drawn around the player, so those are the
## people he can talk to.
func _nearest_npc(limit: float) -> int:
	var ln: Node3D = _life_node()
	if ln == null or player == null:
		return - 1
	var best: = - 1
	var bd: float = limit
	for i in range(ln.av_nodes.size()):
		var nd: Node3D = ln.av_nodes[i]
		if nd == null or not is_instance_valid(nd) or not nd.visible:
			continue
		var d: float = player.global_position.distance_to(nd.global_position)
		if d < bd:
			bd = d
			best = i
	return best

## Street NPCs talk out of the bank written ahead of time: the line is already in
## the APK, so this is a dictionary lookup on the frame the button lands.
func _npc_tick() -> void :
	if dialog != null and dialog.active:
		return
	var idx: int = _nearest_npc(2.8)
	if idx != _npc_near:
		_npc_near = idx
		if idx >= 0 and hud != null:
			hud.show_text_toast(Locale.t("prompt_talk"))
	if idx < 0:
		return
	_npc_bump_check()
	var pad3: = get_node_or_null("/root/Pad")
	var tapped: bool = Input.is_action_just_pressed("interact") or (pad3 != null and pad3.consume_interact())
	if not tapped:
		return
	var met: = int(_npc_met.get(idx, 0))
	_npc_met[idx] = met + 1
	_npc_say(idx, "greeting" if met == 0 else "directions", true)

## While he is driving: a pedestrian he drives too close to, at speed, is a
## threat situation rather than a conversation, so it is a line on screen and not
## a panel that stops the car.
func _npc_drive_tick() -> void :
	if car == null or car.speed_kmh < 10.0:
		return
	var idx: int = _nearest_npc(3.6)
	if idx >= 0:
		_npc_say(idx, "threatened", false)

## Walking into someone is the bumped situation; the cooldown is per person and
## per situation so one pedestrian cannot fill the screen.
func _npc_bump_check() -> void :
	if dialog != null and dialog.active:
		return
	var idx: int = _nearest_npc(0.9)
	if idx >= 0:
		_npc_say(idx, "bumped", false)

func _npc_say(idx: int, situation: String, panel: bool) -> void :
	var key: String = "%d|%s" % [idx, situation]
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if not panel and now - float(_npc_cool.get(key, - 999.0)) < 8.0:
		return
	_npc_cool[key] = now
	var line: String = NpcSpeech.pick(situation, idx, Locale.lang)
	if line == "":
		return
	if panel and dialog != null:
		dialog.show_lines(NpcSpeech.name_of(idx, Locale.lang), [line])
	elif hud != null:
		hud.show_text_toast("%s: %s" % [NpcSpeech.name_of(idx, Locale.lang), line])

## The showroom is a shop: walk up to a car on the floor, it shows its price, and
## the interact button buys it. Buying swaps the player's car body for that
## vendor car and keeps the physics, which is what use_registry_car already does.
func _shop_tick() -> void :
	if shop_cars.is_empty():
		return
	var best: = -1
	var bd: = 4.5
	for i in range(shop_cars.size()):
		var nd: Node3D = shop_cars[i]["node"]
		if not is_instance_valid(nd):
			continue
		var d: float = player.global_position.distance_to(shop_cars[i]["pos"] as Vector3)
		if d < bd:
			bd = d
			best = i
	if best != _shop_near:
		_shop_near = best
		if best >= 0 and hud != null:
			var c: Dictionary = shop_cars[best]
			var price: = int(c["price"])
			if Story.money >= price:
				hud.show_text_toast("%s - %d" % [String(c["name"]), price])
			else:
				hud.show_text_toast("%s - %d - مش معاك" % [String(c["name"]), price])
	if best < 0:
		return
	var pad2: = get_node_or_null("/root/Pad")
	var tapped: bool = Input.is_action_just_pressed("interact") or (pad2 != null and pad2.consume_interact())
	if tapped:
		_buy_car(best)

func _buy_car(i: int) -> void :
	if i < 0 or i >= shop_cars.size():
		return
	var c: Dictionary = shop_cars[i]
	var price: = int(c["price"])
	if Story.money < price:
		if hud != null:
			hud.show_text_toast("مش معاك %d" % price)
		return
	Story.money -= price
	Story.money_changed.emit()
	car.use_registry_car(String(c["id"]))
	Story.saved["car_id"] = String(c["id"])
	save_game(false)
	if hud != null:
		hud.show_text_toast("اشتريت %s" % String(c["name"]))
	print("SHOP bought=", c["id"], " price=", price, " money=", Story.money)

## He walked up to a car parked on the street and pressed enter: the car leaves
## the street - its instance stops being drawn and its bay stops blocking - and
## becomes the car he drives, wearing the model he actually walked up to.
func _on_street_car(idx: int) -> void :
	var got: Dictionary = city.take_street_car(idx)
	if got.is_empty():
		return
	var p: Vector3 = got["pos"]
	car.freeze = false
	car.global_position = Vector3(p.x, p.y + 0.45, p.z)
	# the parked instance is drawn at its bay yaw, the driving body at that yaw
	# plus the 180 the player sedan already carries
	car.rotation.y = float(got["yaw"]) + PI
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.use_tevy_body(String(got["model"]))
	car.reset_physics_interpolation()
	player.enter_car()
	# the camera pulls back for a long body: the sedan's 7.6 m follow distance
	# sat inside a 12.4 m bus, so the screen filled with its own roof
	var blen: float = float(car.get("body_len"))
	cam.follow_dist = clampf(7.6 + (blen - 4.85) * 0.85, 7.6, 15.0)
	cam.follow_height = clampf(3.3 + (blen - 4.85) * 0.40, 3.3, 6.5)
	cam.snap_now()

func _on_entered() -> void :
	cam.set_target(car)
	var pad: = get_node_or_null("/root/Pad")
	if pad != null:
		pad.in_car = true
		pad.set_mode("drive")
		pad.move_vec = Vector2.ZERO

func _on_exited() -> void :
	cam.set_target(player)
	var pad: = get_node_or_null("/root/Pad")
	if pad != null:
		pad.in_car = false
		pad.set_mode("foot")

func _setup_environment() -> void :
	var sky_mat: = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.3, 0.58)
	sky_mat.sky_horizon_color = Color(0.58, 0.65, 0.75)
	sky_mat.ground_horizon_color = Color(0.66, 0.68, 0.7)
	sky_mat.ground_bottom_color = Color(0.22, 0.22, 0.24)
	sky_mat.sun_angle_max = 12.0
	var sky: = Sky.new()
	sky.sky_material = sky_mat
	var env: = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.56, 0.66)
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.68, 0.76)
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.35
	var we: = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -52, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	add_child(sun)


var diag: CanvasLayer = null
var _boot_shots: = false
var _camwatch_on: = false
var _camwatch_i: = 0
var _boot_shot_n: = 0

## One frame of what he actually sees, saved only when --bootshots is passed.
## One line per boot step, and the same line on the loading panel: the panel only
## showed four of the steps, so a third of the boot was invisible on his phone.
func _bt(tag: String) -> void:
	var now: = Time.get_ticks_msec() - _boot_t0
	print("BOOTT ", tag, " at_ms=", now)
	if boot != null:
		boot.phase(tag, now - _boot_last)
	_boot_last = now

func _boot_shot(tag: String) -> void :
	if not _boot_shots:
		return
	DirAccess.make_dir_recursive_absolute("/tmp/bootshots")
	await RenderingServer.frame_post_draw
	var img: = get_viewport().get_texture().get_image()
	img.save_png("/tmp/bootshots/%s.png" % tag)
	_boot_shot_n += 1
	print("BOOTSHOT ", tag, " at_ms=", Time.get_ticks_msec())

func _frames(n: int) -> void :
	for i in range(n):
		await get_tree().physics_frame

func _run_capture() -> void :
	var out_dir: = "/tmp/shots3"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var fcam: = Camera3D.new()
	fcam.far = 2400.0
	fcam.fov = 60.0
	add_child(fcam)
	hud.visible = true
	await _frames(30)


	player.frozen = true
	places.enter_instant("apartment")
	intro.play()
	await get_tree().create_timer(3.6).timeout
	await _shot(out_dir, "00_intro")
	intro._skipped = true
	await get_tree().create_timer(2.5).timeout
	player.frozen = false


	await _frames(30)
	await _shot(out_dir, "01_apartment")

	dialog.show_lines(Story.speaker("note"), Story.lines_for("note"))
	await get_tree().create_timer(0.4).timeout
	await _shot(out_dir, "02_dialog")
	dialog._advance()
	dialog._guard = 0.0
	dialog._advance()
	await _frames(10)
	Story.talk_done("note")
	await _frames(5)
	print("STORY after note: stage=", Story.stage, " obj=", Story.objective_text(), " money=", Story.money)

	var inside_door: Dictionary = {}
	for d in places.doors:
		if String(d["place"]) == "apartment" and bool(d["inside"]):
			inside_door = d
	player.global_position = inside_door["pos"] + Vector3(0, 0.2, -0.6)
	await _frames(5)
	var tgt: Dictionary = places.target_near(player.global_position)
	print("STORY door target near exit: ", tgt.get("label_key", "none"))
	await places.use_door(inside_door)
	await _frames(20)
	print("STORY outside after exit: pos=", player.global_position, " inside=", places.inside())
	await _shot(out_dir, "03_outside_prompt")

	cam.current = false
	fcam.current = true
	fcam.global_position = Vector3(52, 9, -392)
	fcam.look_at(Vector3(90, 3, -360), Vector3.UP)
	await _shot(out_dir, "04_plaza")

	player.global_position = Vector3(77.0, 0.25, -372.0)
	cam.current = true
	await _frames(10)
	var lt: Dictionary = places.target_near(player.global_position)
	print("STORY garage target (stage1 before unlock)=", lt.get("label_key", "none"), " locked=", lt.get("locked", false))

	Story.stage = 4
	Story._apply_unlocks()
	places.enter_instant("shop")
	player.global_position += Vector3(0, 0.1, -3.2)
	player.rotation.y = 0.0
	await _frames(30)
	var ht: Dictionary = places.target_near(player.global_position)
	print("STORY shop near Hassan: ", ht.get("label_key", "none"))
	await _shot(out_dir, "05_shop")
	dialog.show_lines(Story.speaker("hassan"), Story.lines_for("hassan"))
	await get_tree().create_timer(0.4).timeout
	await _shot(out_dir, "06_shop_dialog")
	dialog.active = false
	dialog._panel.visible = false
	for d in places.doors:
		if String(d["place"]) == "shop" and bool(d["inside"]):
			player.global_position = d["pos"] + Vector3(0, 0.2, -0.6)
			await places.use_door(d)
	await _frames(20)

	places.enter_instant("cafe")
	await _frames(30)
	await _shot(out_dir, "07_cafe")
	for d in places.doors:
		if String(d["place"]) == "cafe" and bool(d["inside"]):
			player.global_position = d["pos"] + Vector3(0, 0.2, -0.6)
			await places.use_door(d)
	await _frames(20)

	places.enter_instant("garage")
	await _frames(30)
	await _shot(out_dir, "08_garage")

	for d in places.doors:
		if String(d["place"]) == "garage" and bool(d["inside"]):
			player.global_position = d["pos"] + Vector3(0, 0.2, -0.6)
			await places.use_door(d)
	await _frames(20)
	map.full = true
	map._apply_pause()
	print("MAPSHOT paused_check=", get_tree().paused)
	map.full = false
	map._apply_pause()
	map.full = true
	map._place()
	await _frames(5)
	await _shot(out_dir, "09_fullmap")
	map.full = false
	map._place()

	Locale.toggle()
	await _frames(5)
	await _shot(out_dir, "10_english")
	Locale.toggle()
	await _frames(3)

	save_game(true)
	await _frames(5)
	await _shot(out_dir, "11_saved")

	player.global_position = Vector3(75.5, 0.25, -310.0)
	player.rotation.y = - PI * 0.5
	await _frames(30)
	await _shot(out_dir, "12_property")
	props.use("kiosk")
	await _frames(5)
	await _shot(out_dir, "13_property_broke")
	Story.money = 500
	props.use("kiosk")
	await _frames(10)
	await _shot(out_dir, "14_property_bought")
	print("PROPS after buy: money=", Story.money, " owned=", props.owned.keys())
	print("STORY capture end: stage=", Story.stage, " money=", Story.money, " savefile=", FileAccess.get_file_as_string(Story.SAVE_PATH))
	get_tree().quit()

func _run_proptest() -> void :
	Story.reset()
	await get_tree().process_frame
	print("PROPTEST start money=", Story.money, " prompt(kiosk)=", props.prompt_for("kiosk"))
	props.use("kiosk")
	print("PROPTEST broke buy: money=", Story.money, " owned=", props.owned.keys())
	Story.money = 1000
	print("PROPTEST prompt(kiosk) rich=", props.prompt_for("kiosk"))
	props.use("kiosk")
	print("PROPTEST bought: money=", Story.money, " owned=", props.owned.keys())
	await _frames(180)
	print("PROPTEST pending after 3s=", props.pending.get("kiosk", 0.0))
	props.use("kiosk")
	print("PROPTEST collected: money=", Story.money, " pending=", props.pending.get("kiosk", 0.0))

	props.restore({"owned": ["parking"], "pending": {"parking": 0.0}, "ts": int(Time.get_unix_time_from_system()) - 3600})
	print("PROPTEST offline 1h parking pending=", props.pending.get("parking", 0.0))
	props.use("parking")
	print("PROPTEST collected parking: money=", Story.money, " pending=", props.pending.get("parking", 0.0))
	save_game(false)
	print("PROPTEST savefile=", FileAccess.get_file_as_string(Story.SAVE_PATH))
	get_tree().quit()

func _shot(out_dir: String, name: String) -> void :
	for i in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("shot ", name, " player=", player.global_position, " car=", car.global_position)
	var img: = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])

func _run_steertest() -> void :


	print("== steertest ==")
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(30)
	for dir in [1.0, -1.0]:
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_transform = Transform3D(Basis(), Vector3(60, 1.0, 60))
		car.steering = 0.0
		pad.steer = 0.0
		pad.throttle = 1.0
		await _frames(60)
		var v0: Vector3 = car.linear_velocity.normalized()
		pad.steer = dir
		await _frames(80)
		var v1: Vector3 = car.linear_velocity.normalized()
		var cross_y: = v0.cross(v1).y
		var turn: = "RIGHT" if cross_y < 0.0 else "LEFT"
		print("STEERTEST input=", dir, " v0=", v0, " v1=", v1, " cross_y=", snappedf(cross_y, 0.001), " turn=", turn, " speed=", snappedf(car.linear_velocity.length(), 0.1))
	pad.throttle = 0.0
	pad.steer = 0.0
	get_tree().quit()

## Does a car stop at another car, or drive through it? One traffic car is held
## still in its own lane, the car he drives is put 22 m behind it in the same
## lane and driven at it at full throttle. The gap is bumper to bumper, measured
## in metres, and every frame the two bodies overlap is counted.
func _run_crashtest() -> void :
	print("== crashtest ==")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var boot_tries: = 0
	while not _boot_closed and boot_tries < 1200:
		await _frames(1)
		boot_tries += 1
	await _frames(10)
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(20)
	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	if life == null:
		print("CRASHTEST no life node")
		get_tree().quit()
		return
	var idx: = - 1
	for i in range(life.cars.size()):
		var c: Dictionary = life.cars[i]
		if int(c["axis"]) == 0 and float(c["dir"]) > 0.0 and not bool(c["far"]):
			idx = i
			break
	if idx < 0:
		print("CRASHTEST no traffic car")
		get_tree().quit()
		return
	var c0: Dictionary = life.cars[idx]
	c0["speed"] = 0.0
	c0["last_turn"] = float(c0["pos"])
	var tz: float = float(c0["line"]) + float(c0["lane"])
	var tx: float = float(c0["pos"])
	var tab: AABB = (c0["mm"] as MultiMesh).mesh.get_aabb()
	var half_len: float = tab.size.z * 0.5
	var start_x: float = tx - 22.0
	car.global_transform = Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(start_x, 1.0, tz))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.steering = 0.0
	await _frames(20)
	print("CRASHTEST target model_z=", snappedf(tab.size.z, 0.01), " at x=", snappedf(tx, 0.01), " z=", snappedf(tz, 0.01), " player_start_x=", snappedf(car.global_position.x, 0.01))
	var min_gap: float = 999.0
	var worst_pen: float = 0.0
	var overlap_frames: int = 0
	var contact_frame: int = - 1
	var phys_ms: float = 0.0
	var phys_max: float = 0.0
	var phys_n: int = 0
	# frames of the same drive, from the same camera, for the before/after pair
	var shot: bool = "--crashshot" in OS.get_cmdline_user_args()
	var tag: String = "with" if not ("--nocarcollide" in OS.get_cmdline_user_args()) else "without"
	var ccam: Camera3D = null
	if shot:
		DirAccess.make_dir_recursive_absolute("/tmp/crash")
		ccam = Camera3D.new()
		ccam.far = 400.0
		ccam.fov = 55.0
		add_child(ccam)
		ccam.current = true
	pad.throttle = 1.0
	pad.steer = 0.0
	for i in range(240):
		await get_tree().physics_frame
		if shot and i % 10 == 0:
			var mid: Vector3 = Vector3((car.global_position.x + tx) * 0.5, car.global_position.y, (car.global_position.z + tz) * 0.5)
			ccam.global_position = mid + Vector3(-5.0, 3.4, 8.5)
			ccam.look_at(mid + Vector3(0.0, 0.5, 0.0), Vector3.UP)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/crash/%s_%03d.png" % [tag, i])
		var pms: float = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		phys_ms += pms
		phys_max = maxf(phys_max, pms)
		phys_n += 1
		var cp: Vector3 = car.global_position
		var gap: float = (tx - half_len) - (cp.x + 2.15)
		var side: float = absf(cp.z - tz)
		min_gap = minf(min_gap, gap)
		# a car resting against another car sits at zero; only real penetration
		# (more than half a metre of it) counts as going through
		if side < 1.7:
			worst_pen = maxf(worst_pen, - gap)
			if - gap > 0.5:
				overlap_frames += 1
				if contact_frame < 0:
					contact_frame = i
		if i == 10:
			print("CRASHFRAME calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		if i % 20 == 0 or i == 239:
			print("CRASH f=", i, " car_x=", snappedf(cp.x, 0.01), " gap=", snappedf(gap, 0.01), " side=", snappedf(side, 0.01), " kmh=", int(car.linear_velocity.length() * 3.6))
	pad.throttle = 0.0
	pad.steer = 0.0
	var bodies: int = - 1
	if life.has_method("collider_count"):
		bodies = int(life.collider_count())
	if ccam != null:
		ccam.current = false
		ccam.queue_free()
		cam.make_current()
		print("CRASHSTATS calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	print("CRASHTEST min_gap=", snappedf(min_gap, 0.01), " worst_penetration=", snappedf(worst_pen, 0.01), " through_frames=", overlap_frames, " first_through_frame=", contact_frame, " bodies=", bodies, " physics_ms_avg=", snappedf(phys_ms / float(maxi(phys_n, 1)), 0.2), " physics_ms_max=", snappedf(phys_max, 0.2), " => ", ("FAIL the car drives through it" if overlap_frames > 0 else "PASS the car stops at it"))
	get_tree().quit()

## The other direction: he is stopped in a lane and the traffic comes at him.
## The traffic already brakes for a car ahead of it; this is the frame-by-frame
## gap to the bumper, and whether the car ever ends up inside his.
func _run_crashtest2() -> void :
	print("== crashtest2 ==")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var boot_tries: = 0
	while not _boot_closed and boot_tries < 1200:
		await _frames(1)
		boot_tries += 1
	await _frames(10)
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(20)
	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	if life == null:
		print("CRASHTEST2 no life node")
		get_tree().quit()
		return
	var idx: = - 1
	for i in range(life.cars.size()):
		var c: Dictionary = life.cars[i]
		if int(c["axis"]) == 0 and float(c["dir"]) > 0.0 and not bool(c["far"]):
			idx = i
			break
	if idx < 0:
		print("CRASHTEST2 no traffic car")
		get_tree().quit()
		return
	var c0: Dictionary = life.cars[idx]
	var tz: float = float(c0["line"]) + float(c0["lane"])
	var tab: AABB = (c0["mm"] as MultiMesh).mesh.get_aabb()
	var half_len: float = tab.size.z * 0.5
	car.global_transform = Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(float(c0["pos"]) + 16.0, 1.0, tz))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.steering = 0.0
	pad.throttle = 0.0
	pad.steer = 0.0
	await _frames(20)
	var worst: float = 999.0
	for i in range(420):
		await get_tree().physics_frame
		pad.throttle = 0.0
		var front: float = float(c0["pos"]) + half_len
		var rear: float = car.global_position.x - 2.15
		var gap: float = rear - front
		worst = minf(worst, gap)
		if i % 40 == 0 or i == 419:
			print("CRASH2 f=", i, " traffic_x=", snappedf(float(c0["pos"]), 0.01), " gap=", snappedf(gap, 0.01), " traffic_kmh=", int(float(c0["speed"]) * 3.6), " player_kmh=", int(car.linear_velocity.length() * 3.6))
	print("CRASHTEST2 worst_gap=", snappedf(worst, 0.01), " => ", ("FAIL the traffic car drives into him" if worst < - 0.5 else "PASS the traffic car stops behind him"))
	get_tree().quit()

## Is the street dialogue bank complete, does it repeat, and how long does one
## pick take? Also stands him next to a pedestrian and has that person speak, so
## there is a frame of it on screen.
func _run_npctest() -> void :
	print("== npctest ==")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(10)
	NpcSpeech.bank()
	print("NPCTEST load_ms=", snappedf(NpcSpeech.load_ms(), 0.01), " situations=", NpcSpeech.situations())
	for sit in NpcSpeech.situations():
		var n_ar: int = NpcSpeech.variants(String(sit), "ar")
		var n_en: int = NpcSpeech.variants(String(sit), "en")
		var seen: Array = []
		for k in range(n_ar):
			seen.append(NpcSpeech.pick(String(sit), 3, "ar"))
		var uniq: Dictionary = {}
		for l in seen:
			uniq[l] = true
		print("NPCTEST situation=", sit, " ar=", n_ar, " en=", n_en, " cycle_unique=", uniq.size(), " first=", seen[0])
	print("NPCTEST ", NpcSpeech.name_of(0, "ar"), " says ", NpcSpeech.pick("greeting", 0, "ar"))
	print("NPCTEST ", NpcSpeech.name_of(1, "ar"), " says ", NpcSpeech.pick("greeting", 1, "ar"))
	print("NPCTEST ", NpcSpeech.name_of(0, "en"), " says ", NpcSpeech.pick("greeting", 0, "en"))
	var t0: int = Time.get_ticks_usec()
	for k in range(10000):
		NpcSpeech.pick("greeting", k % 12, "ar")
	print("NPCTEST pick_us=", snappedf(float(Time.get_ticks_usec() - t0) / 10000.0, 0.05))
	var ln: Node3D = _life_node()
	if ln == null:
		print("NPCTEST no life node")
		get_tree().quit()
		return
	# he starts indoors where no pedestrian is drawn: put him on the pavement next
	# to a real pedestrian and let the avatar assignment pick that one up
	print("NPCTEST life_processing=", ln.is_processing(), " peds=", ln.peds.size(), " inside=", (places.inside() if places != null else false))
	if not ln.peds.is_empty():
		var pd: Dictionary = ln.peds[0]
		var px: float
		var pz: float
		if int(pd["axis"]) == 0:
			px = float(pd["pos"])
			pz = float(pd["line"])
		else:
			px = float(pd["line"])
			pz = float(pd["pos"])
		player.global_position = Vector3(px + 1.8, 0.5, pz + 1.8)
		player.frozen = false
		print("NPCTEST placed_at=", player.global_position, " ped_at=", px, ",", pz)
		await _frames(80)
	var best: = - 1
	var bd: float = 1.0e9
	for i in range(ln.av_nodes.size()):
		var nd: Node3D = ln.av_nodes[i]
		if nd == null or not is_instance_valid(nd) or not nd.visible:
			continue
		var d: float = player.global_position.distance_to(nd.global_position)
		if d < bd:
			bd = d
			best = i
	print("NPCTEST avatars=", ln.av_nodes.size(), " nearest=", best, " dist=", snappedf(bd, 0.1))
	if best >= 0:
		var nd2: Node3D = ln.av_nodes[best]
		var target: Vector3 = nd2.global_position
		var dir: Vector3 = player.global_position - target
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3(0.0, 0.0, 1.0)
		player.global_position = Vector3(target.x + dir.x * 1.7, target.y + 0.2, target.z + dir.z * 1.7)
		player.rotation.y = atan2(dir.x, dir.z)
		await _frames(8)
		print("NPCTEST talk_near=", _nearest_npc(2.8), " dialog_active=", dialog.active)
		_npc_say(best, "greeting", true)
		await _frames(4)
		print("NPCTEST dialog_active_after=", dialog.active, " who=", dialog._who.text, " text=", dialog._text.text)
		print("NPCTEST hud pad_left=", hud._pad_left, " left_col=", (hud._left_col.size if hud._left_col != null else Vector2.ZERO), " row=", (hud._row.size if hud._row != null else Vector2.ZERO), " canvas=", get_viewport().get_visible_rect().size, " screen=", DisplayServer.screen_get_size(), " safe=", DisplayServer.get_display_safe_area())
		var pad4: = get_node_or_null("/root/Pad")
		var vr: Vector2 = get_viewport().get_visible_rect().size
		print("NPCTEST viewport=", vr, " panel=", dialog._panel.position, " ", dialog._panel.size)
		if pad4 != null:
			print("NPCTEST pad_rect=", pad4.subtitle_rect(), " fgas=", pad4._fgas, " fbrake=", pad4._fbrake, " fhand=", pad4._fhand, " stick=", pad4._steer_rect)
		if "--npcshot" in OS.get_cmdline_user_args():
			DirAccess.make_dir_recursive_absolute("/tmp/npc")
			await RenderingServer.frame_post_draw
			var vs: Vector2 = get_viewport().get_visible_rect().size
			var path: String = "/tmp/npc/greeting_%dx%d.png" % [int(vs.x), int(vs.y)]
			get_viewport().get_texture().get_image().save_png(path)
			print("NPCTEST shot=", path, " canvas=", vs)
	get_tree().quit()

## Do the signals actually hold the traffic? Parks the camera on one junction,
## then watches every traffic car near it for 400 physics frames: a car inside
## the junction box on a red or amber is a violation, and cars queued at the
## line while it is red are the proof it works. Also grabs a red frame and a
## green frame from the same camera.
func _run_lighttest() -> void :
	print("== lighttest ==")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	await _frames(10)
	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	# stand the player in the middle of the city: the traffic mesh is only drawn
	# and only turns within CAR_FAR of the player, and this has to measure the
	# traffic the player can actually see
	player.global_position = Vector3(city.road_x(4) + 13.0, 0.0, city.road_x(4) + 13.0)
	print("LIGHTTEST hero_car=", ("null" if car == null else str(car.global_position)))
	if car != null:
		# parked on the pavement: on the road it stops the traffic it stands next
		# to, and the probe would be measuring its own car
		car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 13.0, 0.0, city.road_x(4) + 13.0))
	await _frames(40)
	var fcam: = Camera3D.new()
	fcam.far = 500.0
	fcam.fov = 50.0
	add_child(fcam)
	var cx: float = city.road_x(4)
	var cz: float = city.road_x(4)
	fcam.global_position = Vector3(cx, 60.0, cz)
	fcam.look_at(Vector3(cx, 0.0, cz), Vector3.UP)
	fcam.current = true
	await _frames(6)
	DirAccess.make_dir_recursive_absolute("/tmp/lights")
	var entered_on_red: int = 0
	var queued_on_red: int = 0
	var crossings_on_green: int = 0
	var stuck_inside: int = 0
	var inside: Dictionary = {}
	var last_pos: Dictionary = {}
	var last_axis: Dictionary = {}
	var turned_cars: int = 0
	var turned_on_red: int = 0
	var saw_red: bool = false
	var saw_green: bool = false
	var shot_red: bool = false
	var shot_green: bool = false
	var last_pf: int = -1
	var stuck_now: int = 0
	var moved_cars: int = 0
	var e0: int = 0
	var s0: int = 0
	var q0: int = 0
	var g0: int = 0
	var t0: int = 0
	var r0: int = 0
	for f in range(500):
		await get_tree().physics_frame
		var pf: int = Engine.get_physics_frames()
		if pf == last_pf:
			continue
		last_pf = pf
		var t: float = Signals.now()
		# the sim runs at the render rate, so a read can land between two sim
		# steps: nothing moved, and that frame would read as a whole traffic jam
		if moved_cars == 0:
			entered_on_red = e0
			stuck_inside = s0
			queued_on_red = q0
			crossings_on_green = g0
			turned_cars = t0
			turned_on_red = r0
		stuck_now = 0
		moved_cars = 0
		e0 = entered_on_red
		s0 = stuck_inside
		q0 = queued_on_red
		g0 = crossings_on_green
		t0 = turned_cars
		r0 = turned_on_red
		for i in range(life.cars.size()):
			var c: Dictionary = life.cars[i]
			var axis: int = int(c["axis"])
			var px: float = float(c["pos"]) if axis == 0 else float(c["line"]) + float(c["lane"])
			var pz: float = float(c["line"]) + float(c["lane"]) if axis == 0 else float(c["pos"])
			var ni: int = roundi((px + city.half - 8.0) / 120.0)
			var nj: int = roundi((pz + city.half - 8.0) / 120.0)
			if ni < 0 or ni > 8 or nj < 0 or nj > 8:
				continue
			var gx: float = city.road_x(ni)
			var gz: float = city.road_x(nj)
			var lit: int = Signals.state(ni, nj, axis, t)
			if lit == Signals.RED:
				saw_red = true
			elif lit == Signals.GREEN:
				saw_green = true
			var dx: float = absf(px - gx)
			var dz: float = absf(pz - gz)
			var boxed: bool = dx < 4.0 and dz < 4.0
			# a turn puts the car on the cross road inside the junction, so the
			# frame of the turn says nothing about entering or standing still.
			# What the turn does have to pass is its own light: a car may only
			# turn off a green, never off a red.
			var turned: bool = false
			if last_axis.has(i) and int(last_axis[i]) != axis:
				turned = true
				turned_cars += 1
				var was: int = Signals.state(ni, nj, int(last_axis[i]), t)
				if was != Signals.GREEN:
					turned_on_red += 1
				# the car is in the junction by definition; the teleport is not an entry
				inside[i] = true
				last_pos[i] = float(c["pos"])
			last_axis[i] = axis
			if not turned:
				# what matters is entering the crossing on red. A car already inside
				# when the light changes is clearing the junction, which is what the
				# all-red second is for.
				# the light at the start of the step is the one the car acted on: a
				# car that crossed while it was still amber has committed, and the
				# probe's step is coarse enough to land on the flip
				if boxed and not bool(inside.get(i, false)) and lit == Signals.RED and Signals.state(ni, nj, axis, t - 0.2) == Signals.RED:
					entered_on_red += 1
					print("  REDENTRY car ", i, " axis=", axis, " dir=", c["dir"], " pos=", c["pos"], " line=", c["line"], " lane=", c["lane"], " along=", snappedf((px - gx) if axis == 0 else (pz - gz), 0.01), " across=", snappedf(dz if axis == 0 else dx, 0.01), " speed=", c["speed"], " at junction ", ni, ",", nj, " t=", snappedf(fmod(t, 18.0), 0.01))
				inside[i] = boxed
				var moved: float = 0.0
				if last_pos.has(i):
					moved = absf(float(c["pos"]) - float(last_pos[i]))
				last_pos[i] = float(c["pos"])
				# a car that came to a stop inside the box is a jam, and a jam is the
				# other way a signal looks broken
				if moved > 0.02:
					moved_cars += 1
				if boxed and lit == Signals.RED and Signals.state(ni, nj, axis, t - 0.2) == Signals.RED and moved < 0.02:
					stuck_inside += 1
					stuck_now += 1

			if lit != Signals.GREEN:
				var along: float = (px - gx) if axis == 0 else (pz - gz)
				var across: float = dz if axis == 0 else dx
				var behind: float = - along * float(c["dir"])
				if behind > 0.0 and behind < 20.0 and across < 4.0:
					queued_on_red += 1
			elif boxed:
				crossings_on_green += 1
			# The shot: the camera goes behind the car that is reading the light, so
			# the frame holds the car, the queue and the head it is obeying.
			if not shot_red or not shot_green:
				var along2: float = (px - gx) if axis == 0 else (pz - gz)
				var across2: float = dz if axis == 0 else dx
				if across2 > 4.0:
					continue
				var behind2: float = - along2 * float(c["dir"])
				var want: bool = false
				if not shot_red and lit != Signals.GREEN and behind2 > 5.0 and behind2 < 19.0:
					want = true
				if not want and shot_red and not shot_green and lit == Signals.GREEN and absf(along2) < 7.0:
					want = true
				if not want:
					continue
				var back: Vector3 = Vector3(float(c["dir"]), 0.0, 0.0) if axis == 0 else Vector3(0.0, 0.0, float(c["dir"]))
				var side: Vector3 = Vector3(0.0, 0.0, 1.0) if axis == 0 else Vector3(1.0, 0.0, 0.0)
				# the player has to be standing near the shot or the traffic mesh
				# culls it, but far enough back not to block the crossing
				player.global_position = Vector3(px, 0.0, pz) - back * 45.0 + side * 22.0
				await _frames(8)
				fcam.global_position = Vector3(px, 0.0, pz) - back * 13.5 + side * 3.0 + Vector3(0.0, 2.6, 0.0)
				fcam.look_at(Vector3(gx, 3.6, gz), Vector3.UP)
				await _frames(3)
				await RenderingServer.frame_post_draw
				if not shot_red:
					shot_red = true
					get_viewport().get_texture().get_image().save_png("/tmp/lights/red.png")
					print("LIGHTTEST red shot: car axis=", axis, " lit=", lit, " behind=", snappedf(behind2, 0.1), " at junction ", ni, ",", nj)
				elif not shot_green:
					shot_green = true
					get_viewport().get_texture().get_image().save_png("/tmp/lights/green.png")
					print("LIGHTTEST green shot: car axis=", axis, " lit=", lit, " at junction ", ni, ",", nj)
				break
	print("LIGHTTEST saw_red=", saw_red, " saw_green=", saw_green, " entered_on_red=", entered_on_red, " stopped_inside_on_red=", stuck_inside, " turned=", turned_cars, " turned_on_red=", turned_on_red, " car_frames_queued_on_red=", queued_on_red, " car_frames_inside_on_green=", crossings_on_green)
	var ok: bool = entered_on_red == 0 and stuck_inside == 0 and turned_on_red == 0 and queued_on_red > 0 and crossings_on_green > 0 and saw_red and saw_green
	print("LIGHTTEST => ", ("PASS the traffic obeys the signals" if ok else "FAIL"))
	get_tree().quit()

func _run_steershot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var boot_tries: = 0
	while not _boot_closed and boot_tries < 1200:
		await _frames(1)
		boot_tries += 1
	print("STEER boot_closed=", _boot_closed, " frames=", boot_tries)
	await _frames(10)
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(30)
	car.global_transform = Transform3D(Basis(), Vector3(60, 1.0, 60))
	pad.throttle = 1.0
	await _frames(70)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/steer_a_straight.png")
	pad.steer = 1.0
	await _frames(55)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/steer_b_right.png")
	await _frames(50)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/steer_c_right.png")
	pad.throttle = 0.0
	pad.steer = 0.0
	get_tree().quit()

func _run_feeltest() -> void :


	print("== feeltest ==")
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(30)
	car.global_transform = Transform3D(Basis(), Vector3(60, 1.0, 60))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	pad.throttle = 1.0
	var ticks: = 0
	var t100: = -1
	while ticks < 60 * 20:
		await get_tree().physics_frame
		ticks += 1
		var kmh: float = car.linear_velocity.length() * 3.6
		if kmh >= 100.0 and t100 < 0:
			t100 = int(float(ticks) / 60.0 * 1000.0)
			break
	print("FEEL ticks=", ticks, " kmh_now=", int(car.linear_velocity.length() * 3.6))
	print("FEEL 0-100kmh_ms=", t100)

	car.global_transform = Transform3D(Basis(), Vector3(60, 1.0, 60))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.steering = 0.0
	await _frames(50)
	pad.throttle = 0.35
	await _frames(150)
	pad.steer = 1.0
	var yaw0: = car.rotation.y
	var frames: = 0
	var t_lock: = -1
	while frames < 180:
		await _frames(6)
		frames += 6
		if t_lock < 0 and absf(car.steering) > 0.9 * deg_to_rad(Spec.CAR_STEER_LOCK_DEG) * (1.0 - clamp(car.linear_velocity.length() / Spec.CAR_TOP_SPEED, 0.0, 1.0)):
			t_lock = frames
	var w: float = absf(car.rotation.y - yaw0) / (float(frames) / 60.0)
	var v: float = car.linear_velocity.length()
	var radius: float = v / maxf(w, 0.001)
	print("FEEL steer_lock_deg=", snappedf(rad_to_deg(absf(car.steering)), 0.1), " at_speed_ms=", snappedf(v, 0.1), " yaw_rate_rads=", snappedf(w, 0.01), " turn_radius_m=", snappedf(radius, 0.1), " frames_to_90pct_lock~=", t_lock)

	pad.steer = 0.0
	pad.throttle = 0.0
	var s0: float = absf(car.steering)
	await _frames(30)
	print("FEEL self_center: steer ", snappedf(rad_to_deg(s0), 0.1), "deg -> ", snappedf(rad_to_deg(absf(car.steering)), 0.1), "deg in 0.5s (wheel returns at CAR_STEER_RATE, no input spring)")
	get_tree().quit()

func _dump_left_edge(n: Node, depth: int) -> void :
	if depth > 9:
		return
	if n is Control:
		var c: = n as Control
		var r: = c.get_global_rect()
		if c.is_visible_in_tree() and r.position.x < 70.0 and r.size.x > 80.0:
			var tx: = ""
			if n is Label:
				tx = String((n as Label).text).substr(0, 24)
			print("LEFTEDGE ", c.get_path(), " rect=", r, " txt=", tx)
	for ch in n.get_children():
		_dump_left_edge(ch, depth + 1)

func _run_walkshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots4")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var wt: = 0
	while not _boot_closed and wt < 1200:
		await _frames(1)
		wt += 1
	await _frames(10)
	player.global_position = Vector3(60.0, 0.25, -300.0)
	player.rotation.y = 0.0
	await _frames(6)
	var pad_w: = get_node_or_null("/root/Pad")
	print("WALKSHOT start pos=", player.global_position, " yaw=", player.rotation.y)
	for k in range(3):
		if pad_w != null:
			pad_w.move_vec = Vector2(0.0, 1.0)
		await _frames(30)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots4/walk_%d.png" % k)
		print("WALKSHOT k=", k, " pos=", player.global_position)
	if pad_w != null:
		pad_w.move_vec = Vector2.ZERO
	get_tree().quit()

func _run_vipersshot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	_dump_left_edge(get_tree().root, 0)
	player.global_position = Vector3(62, 0.2, -303)
	player.rotation.y = - PI * 0.5 - 0.28
	await _frames(24)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/vipers_wide.png")
	player.global_position = Vector3(71, 0.2, -297)
	player.rotation.y = - PI * 0.5 - 0.10
	await _frames(14)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/vipers_close.png")
	player.global_position = Vector3(66, 0.2, -283)
	player.rotation.y = - PI * 0.5 + 0.55
	await _frames(14)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/vipers_angle.png")
	for shot in [[Vector3(82.5, 0.2, -296.4), - 1.571, "vipers_in.png"],
			[Vector3(85.0, 0.2, -297.0), - 1.07, "vipers_in2.png"],
			[Vector3(82.9, 0.2, -292.1), - 1.571, "vipers_in3.png"],
			[Vector3(86.6, 0.2, -292.4), - 1.81, "vipers_in4.png"],
			[Vector3(83.5, 0.2, -291.5), 1.40, "vipers_in5.png"]]:
		var _wp: Vector3 = Vector3.ZERO
		var _wy: float = 0.0
		var _fn: String = ""
		if shot[0] is String and places.rooms.has("marchetti"):
			var rn: Node3D = places.rooms["marchetti"]
			print("ROOMT ", rn.global_transform)
			_wp = rn.to_global(shot[1] as Vector3)
			_wy = rn.rotation.y + float(shot[2])
			_fn = str(shot[3])
		else:
			_wp = shot[0] as Vector3
			_wy = float(shot[1])
			_fn = str(shot[2])
		player.global_position = _wp
		player.rotation.y = _wy
		print("SHOT ", _fn, " want=", _wp, " got=", player.global_position, " cam=", get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO)
		await _frames(14)
		player.global_position = _wp
		player.rotation.y = _wy
		await _frames(3)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots4/" + String(shot[2]))
	get_tree().quit()

## One full run, start to pay, for the screen recording: the offer at the bar,
## the strip, the marker on the map, the drive, the pay. Frames are counted, not
## seconds, so the same run can be captured by Movie Maker at a fixed rate.
## Why the workshop frontage still costs draws from the apartment street: what
## is drawn there, whether it was merged, and what its parent chain is called.
func _dc() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

## Where the draw calls are: hide the world in distance rings from the camera and
## print what each ring costs.
func _run_drawsplit() -> void :
	await _job_enter_game()
	player.frozen = true
	await _frames(6)
	var c: Camera3D = get_viewport().get_camera_3d()
	var cp: Vector3 = c.global_position if c != null else Vector3.ZERO
	var base: int = _dc()
	print("DRAWSPLIT base=", base, " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " cam=", cp)
	var meshes: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		meshes.append([mi, (mi.global_transform * mi.get_aabb()).get_center()])
	print("DRAWSPLIT meshes=", meshes.size())
	var rings: = [20.0, 40.0, 80.0, 160.0, 400.0]
	for i in range(rings.size()):
		var lo: float = 0.0 if i == 0 else float(rings[i - 1])
		var hi: float = float(rings[i])
		var hid: = 0
		for m in meshes:
			var d: float = (m[1] as Vector3).distance_to(cp)
			if d >= lo and d < hi and (m[0] as MeshInstance3D).visible:
				(m[0] as MeshInstance3D).visible = false
				hid += 1
		await _frames(5)
		var now: = _dc()
		var nowp: = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		print("DRAWSPLIT ring ", lo, "..", hi, " hid=", hid, " draws=", now, " cost=", base - now, " prims=", nowp)
	get_tree().quit()

## Two frames of the car job that a person can read: third person, standing back,
## the bay and the man and the job line in frame, then the street with the pad
## marker and its distance.
func _clear_foreground_people() -> void :
	# a frame for a person to read: no pedestrian standing in the lens
	if _life == null:
		return
	var hid: = 0
	for a in _life.av_nodes:
		var n3: = a as Node3D
		if n3 != null:
			var d: float = n3.global_position.distance_to(cam.global_position)
			if d < 15.0:
				print("JOBSHOTS person ", n3.name, " d=", snappedf(d, 0.1))
			if d < 15.0:
				n3.visible = false
				hid += 1
	print("JOBSHOTS hid=", hid, " av=", _life.av_nodes.size())
	# shop interiors keep dressed people props, and one of them ends up half out
	# of the left edge of the frame. Hide person-shaped nodes close to the lens
	# (never the job man, who is further in than this radius).
	var near: Array = []
	for nd in find_children("*", "Node3D", true, false):
		var n4: = nd as Node3D
		if n4 == null or n4 == player or n4 == cam:
			continue
		if n4.global_position.distance_to(cam.global_position) < 9.0:
			near.append(n4)
	for pr in places.props:
		var pp: Vector3 = pr["pos"]
		if pp.distance_to(cam.global_position) >= 9.0:
			continue
		for n4 in near:
			if (n4 as Node3D).global_position.distance_to(pp) < 0.9:
				print("JOBSHOTS hidprop ", pr["id"], " at ", pp)
				(n4 as Node3D).visible = false
				break

## Three frames for the money loop: the showroom price he has to reach, the
## drive itself, and a wide of the city so he can see how much of it is built.
func _run_heroshots() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots4")
	await _job_enter_game()
	player.frozen = true
	Story.money = 2000
	Story.money_changed.emit()
	await _frames(4)
	for c in shop_cars:
		print("HERO shop ", c["id"], " ", c["name"], " price=", c["price"], " at=", c["pos"])
	# 1) the showroom, the cheapest car, its name and its price on screen
	var sp: Vector3 = shop_cars[0]["pos"]
	var sc: Camera3D = Camera3D.new()
	sc.far = 400.0
	sc.fov = 62.0
	add_child(sc)
	sc.global_position = sp + Vector3(3.0, 1.85, 3.6)
	sc.look_at(sp + Vector3(0.0, 1.72, 0.0), Vector3.UP)
	sc.current = true
	await _frames(40)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/hero_shop.png")
	print("HERO shop shot at=", sc.global_position, " car=", sp, " money=", Story.money)
	sc.current = false
	sc.queue_free()
	cam.make_current()
	# 2) in the car and moving, on a lane that already carries traffic
	player.enter_car()
	var pad: = get_node("/root/Pad")
	await _frames(20)
	var life: Node3D = _life
	if life == null:
		for ch in city.get_children():
			if ch.get_script() == LifeScript:
				life = ch
				break
	var lane_z: = 0.0
	var lane_x: = 0.0
	var found: = false
	if life != null:
		for c in life.cars:
			if int(c["axis"]) == 0 and float(c["dir"]) > 0.0 and not bool(c["far"]):
				lane_z = float(c["line"]) + float(c["lane"])
				lane_x = float(c["pos"])
				found = true
				break
	print("HERO lane found=", found, " x=", snappedf(lane_x, 0.1), " z=", snappedf(lane_z, 0.1))
	car.global_transform = Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(lane_x - 60.0, 1.0, lane_z))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.steering = 0.0
	await _frames(10)
	pad.throttle = 1.0
	pad.steer = 0.0
	var best_kmh: = 0.0
	for i in range(150):
		await get_tree().physics_frame
		if i == 70 or i == 110:
			best_kmh = maxf(best_kmh, car.speed_kmh)
			print("HERO drive f=", i, " kmh=", snappedf(car.speed_kmh, 0.1), " x=", snappedf(car.global_position.x, 0.1), " z=", snappedf(car.global_position.z, 0.1))
			get_viewport().get_texture().get_image().save_png("/tmp/shots4/hero_drive_%d.png" % i)
	pad.throttle = 0.0
	pad.steer = 0.0
	# 3) a wide of the city from the same street: traffic and the skyline
	var wc: Camera3D = Camera3D.new()
	wc.far = 2000.0
	wc.fov = 58.0
	add_child(wc)
	wc.global_position = Vector3(car.global_position.x - 30.0, 22.0, lane_z - 14.0)
	wc.look_at(Vector3(car.global_position.x + 120.0, 6.0, lane_z + 2.0), Vector3.UP)
	wc.current = true
	await _frames(30)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/hero_city.png")
	print("HERO city shot at=", wc.global_position, " calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	get_tree().quit()

func _run_jobshots() -> void :
	await _job_enter_game()
	player.frozen = false
	Story.money = 500
	Story.money_changed.emit()
	Jobs.active = false
	Jobs.next_ready_at = 0.0
	Jobs.offer("liftman")
	await _frames(2)
	Jobs.accept()
	await _frames(2)
	var man: Vector3 = Vector3.ZERO
	for pr in places.props:
		if String(pr["id"]) == "liftman":
			man = pr["pos"]
	var pad: Vector3 = places.pad_center()
	var door: Vector3 = places.drop_point("vipers")
	var mouth: = Vector3(door.x - pad.x, 0.0, door.z - pad.z).normalized()
	# 1) standing back from the man, facing him, the bay behind him
	# a step to the side as well as back, so the man is not hidden behind his own
	# shoulder in the frame
	var side: = Vector3( - mouth.z, 0.0, mouth.x)
	var stand: Vector3 = man + mouth * 9.0
	player.global_position = stand
	player.rotation.y = atan2(man.x - stand.x, man.z - stand.z)
	player.reset_physics_interpolation()
	# put the chase camera behind him for the shot, or it keeps its old yaw and
	# the frame is of the wrong street
	cam._yaw = player.rotation.y + PI
	# then step him sideways without turning, so the man is not hidden directly
	# behind his own silhouette in the frame
	stand += side * 2.8
	player.global_position = stand
	player.reset_physics_interpolation()
	cam.snap_now()
	await _frames(110)
	_clear_foreground_people()
	await _frames(2)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/job_shot_bay.png")
	print("JOBSHOTS bay at=", stand, " facing=", man, " obj=", Jobs.objective_text(player.global_position), 
		" active=", Jobs.active, " hint_a=", hud._hint.modulate.a, " hint_txt=", hud._hint.text.substr(0, 12), 
		" pl_yaw=", snappedf(player.rotation.y, 0.01), " cam_yaw=", snappedf(cam.global_rotation.y, 0.01), " cam_pos=", cam.global_position)
	# 2) on the street, the car taken, the pad marker with its distance
	Jobs.set_taken(true)
	# at the bay mouth rather than out on the road: the pad marker is a disc on the
	# floor with a thin shaft, and from the street the bay wall hides both
	var stand2: Vector3 = door + mouth * 3.2
	player.global_position = stand2
	player.rotation.y = atan2(pad.x - stand2.x, pad.z - stand2.z)
	player.reset_physics_interpolation()
	cam._yaw = player.rotation.y + PI
	cam.snap_now()
	await _frames(110)
	_clear_foreground_people()
	await _frames(2)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/job_shot_pad.png")
	print("JOBSHOTS pad at=", stand2, " facing=", pad, " obj=", Jobs.objective_text(player.global_position))
	# 3) the same line with nothing behind it but bright sky, which is the case the
	# scrim exists for: no shop lettering to hide behind
	city.visible = false
	places.visible = false
	await _frames(20)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/job_shot_sky.png")
	print("JOBSHOTS sky obj=", Jobs.objective_text(player.global_position))
	get_tree().quit()

func _run_baycull() -> void :
	await _job_enter_game()
	player.frozen = true
	await _frames(40)
	var dc0: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var org: Vector3 = (places.places["vipers"] as Dictionary)["origin"]
	var hits: Array = []
	var merged: = 0
	var prim: = 0
	var other: = 0
	var chains: = {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var ctr: Vector3 = (mi.global_transform * mi.get_aabb()).get_center()
		if ctr.distance_to(org) > 75.0:
			continue
		hits.append(mi)
		if String(mi.name).begins_with("Merged"):
			merged += 1
		elif mi.mesh is PrimitiveMesh:
			prim += 1
		else:
			other += 1
		var ch: = String(mi.name)
		var pp: = mi.get_parent()
		var depth: = 0
		while pp != null and pp != self and depth < 4:
			ch = String(pp.name) + "/" + ch
			pp = pp.get_parent()
			depth += 1
		chains[ch] = int(chains.get(ch, 0)) + 1
	print("BAYCULL draws=", dc0, " near=", hits.size(), " merged=", merged, " primitive=", prim, " other=", other)
	var lst: Array = []
	for k in chains.keys():
		lst.append([int(chains[k]), String(k)])
	lst.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for i in range(min(14, lst.size())):
		print("BAYCULL node ", lst[i][1], " n=", lst[i][0])
	for mi in hits:
		mi.visible = false
	await _frames(20)
	var dc1: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("BAYCULL hidden draws=", dc1, " delta=", dc0 - dc1)
	# the kept bay groups, whatever their position says
	var hid: = 0
	for g in places.bay_parts.keys():
		for n2 in places.bay_parts[g]:
			if n2 is MeshInstance3D and (n2 as MeshInstance3D).is_visible_in_tree():
				(n2 as MeshInstance3D).visible = false
				hid += 1
	await _frames(20)
	var dc2: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("BAYCULL bay_parts hid=", hid, " draws=", dc2, " delta_from_start=", dc0 - dc2)
	get_tree().quit()
	get_tree().quit()

func _run_cartest() -> void :
	await _job_enter_game()
	player.frozen = true
	var pad: Vector3 = places.pad_center()
	print("CARTEST pad_center=", pad, " on_pad=", places.on_pad(pad), " off_pad=", places.on_pad(pad + Vector3(0, 0, 20)))
	# the prompt in the bay, from the street side
	var lp: Vector3 = Vector3.ZERO
	for pr in places.props:
		if String(pr["id"]) == "liftman":
			lp = pr["pos"]
	print("CARTEST liftman=", lp, " outdoor=", lp != Vector3.ZERO)
	player.global_position = lp + Vector3(0.0, 0.2, 1.9)
	player.rotation.y = atan2( - (lp.x - player.global_position.x), - (lp.z - player.global_position.z))
	player.reset_physics_interpolation()
	cam.snap_now()
	await _frames(40)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/car_bay.png")
	var near: Dictionary = places.target_near(player.global_position)
	print("CARTEST prompt=", near.get("kind", "none"), " id=", String(near.get("prop", {}).get("id", "")))
	Story.money = 500
	Story.money_changed.emit()
	Jobs.active = false
	Jobs.next_ready_at = 0.0
	Jobs.offer("liftman")
	await _frames(4)
	print("CARTEST offer kind=", Jobs.kind, " head=", Jobs._head.text, " body=", Jobs._body.text, " visible=", Jobs._layer.visible)
	Jobs.accept()
	await _frames(4)
	print("CARTEST accepted ", Jobs.status(), " target=", Jobs.target_pos())
	Jobs.set_taken(true)
	print("CARTEST taken, marker now=", Jobs.target_pos(), " places.marker=", places.marker_world())
	player.global_position = places.drop_point("vipers") + Vector3(0.0, 0.2, 0.0)
	player.rotation.y = atan2( - (places.pad_center().x - player.global_position.x), - (places.pad_center().z - player.global_position.z))
	player.reset_physics_interpolation()
	cam.snap_now()
	await _frames(40)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/car_pad.png")
	# three attempts: off the pad, on the pad but moving, on the pad stopped
	print("CARTEST off_pad_pay=", Jobs.try_complete(pad + Vector3(0, 0, 20), true, 0.0), " money=", Story.money)
	print("CARTEST moving_pay=", Jobs.try_complete(pad, true, 20.0), " money=", Story.money)
	print("CARTEST parked_pay=", Jobs.try_complete(pad, true, 0.5), " money=", Story.money, " ", Jobs.status())
	save_game()
	await _frames(4)
	print("CARTEST saved jobs=", Story.saved.get("jobs", {}))
	get_tree().quit()

func _run_jobprobe() -> void :
	await _job_enter_game()
	var door: Vector3 = places.drop_point("vipers")
	for pid in places.places.keys():
		var dp: Vector3 = places.drop_point(String(pid))
		print("JOBPROBE ", pid, " ", dp, " d=", snappedf(dp.distance_to(door), 0.1))
	print("JOBPROBE vipers_door=", door, " car=", car.global_position, " player=", player.global_position)
	for k in range(4):
		print("JOBPROBE road_x ", k, " = ", snappedf(city.road_x(k), 0.1))
	get_tree().quit()

## A demo driver: straight legs between waypoints, braking into the turns, with
## a recovery snap if the car gets hung on a kerb, so the recording keeps moving.
func _jobrec_drive(targets: Array) -> int :
	var f: = 0
	var leg: = 0
	var stall: = 0
	var last: = Vector3.ZERO
	while f < 240 and leg < targets.size():
		f += 1
		var goal: Vector3 = targets[leg]
		var to: = Vector3(goal.x - car.global_position.x, 0.0, goal.z - car.global_position.z)
		var d: = to.length()
		if d < 12.0:
			leg += 1
			continue
		var want: = atan2( - to.x, - to.z)
		var err: = wrapf(want - car.rotation.y, - PI, PI)
		Input.action_release("steer_left")
		Input.action_release("steer_right")
		Input.action_release("accelerate")
		Input.action_release("brake")
		if err > 0.05:
			Input.action_press("steer_left")
		elif err < - 0.05:
			Input.action_press("steer_right")
		if absf(err) > 0.55 or d < 24.0:
			Input.action_press("brake")
		elif car.speed_kmh < 44.0:
			Input.action_press("accelerate")
		if f % 30 == 0:
			print("JOBREC drive f=", f, " leg=", leg, " d=", snappedf(d, 0.1), " kmh=", snappedf(car.speed_kmh, 0.1), " err=", snappedf(err, 0.01))
		if f > 30 and car.global_position.distance_to(last) < 0.05:
			stall += 1
		else:
			stall = 0
		last = car.global_position
		if stall > 45:
			# hung on something: put it back on the leg and carry on
			var back: = to.normalized() * - 8.0
			car.global_position = Vector3(goal.x + back.x, car.global_position.y + 0.2, goal.z + back.z)
			car.rotation.y = want
			car.reset_physics_interpolation()
			stall = 0
			print("JOBREC recovery at leg ", leg, " to ", car.global_position)
		await _frames(1)
	for a in ["steer_left", "steer_right", "accelerate", "brake"]:
		Input.action_release(a)
	return f

func _run_jobrec() -> void :
	await _job_enter_game()
	# a clean loop every time the demo runs
	Story.money = 400
	Story.money_changed.emit()
	Jobs.active = false
	Jobs.spot = ""
	Jobs.next_ready_at = 0.0
	player.frozen = false
	var room: Node3D = places.rooms["vipers"]
	player.global_position = room.to_global(Vector3(-3.45, 0.0, -2.60))
	player.rotation.y = deg_to_rad(90.0)
	player.reset_physics_interpolation()
	await _frames(25)
	var near: Dictionary = places.target_near(player.global_position)
	print("JOBREC at the bar, prompt=", near.get("label_key", "none"), " label=", Locale.t(String(near.get("label_key", ""))))
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("interact")
	await _frames(35)
	print("JOBREC offer_visible=", Jobs._layer.visible)
	Jobs._take.emit_signal("pressed")
	await _frames(25)
	# a short run for the recording: the nearest drop of the table, so the drive
	# is one street and not the whole city
	var door0: Vector3 = places.drop_point("vipers")
	for pid in JobsData.SPOTS:
		var dp: Vector3 = places.drop_point(String(pid))
		print("JOBREC spot ", pid, " at ", dp, " d=", snappedf(dp.distance_to(door0), 0.1))
	# the restaurant is 120 m down the same street, so the recording is one clean
	# straight run and not a drive across the city
	Jobs.spot = "marchetti"
	print("JOBREC accepted ", Jobs.status(), " drop=", Jobs.target_pos())
	# out on the street by the workshop door, with the drop on the map
	var door: Vector3 = places.drop_point("vipers")
	var org: Vector3 = (places.places["vipers"] as Dictionary)["origin"]
	var out: = Vector3(door.x - org.x, 0.0, door.z - org.z).normalized()
	var drop: Vector3 = Jobs.target_pos()
	player.global_position = door + out * 1.2 + Vector3(0.0, 0.2, 0.0)
	player.rotation.y = atan2( - (drop.x - door.x), - (drop.z - door.z))
	player.reset_physics_interpolation()
	cam.snap_now()
	await _frames(25)
	map.full = true
	await _frames(45)
	map.full = false
	await _frames(15)
	# the last leg on the road, not on the pavement: the drop is 2.9 m in front of
	# the door and the finish radius is 10 m, so the car never has to mount a kerb
	var pl: Dictionary = places.places[Jobs.spot]
	var org2: Vector3 = pl["origin"]
	var out2: = Vector3(drop.x - org2.x, 0.0, drop.z - org2.z).normalized()
	var roaddir: = Vector3( - out2.z, 0.0, out2.x)
	var lane: Vector3 = drop + out2 * 4.0
	var start: Vector3 = lane + roaddir * 24.0
	car.global_position = start
	car.rotation.y = atan2(roaddir.x, roaddir.z)
	car.reset_physics_interpolation()
	await _frames(10)
	player.enter_car()
	await _frames(10)
	print("JOBREC in_car=", player.in_car, " car=", car.global_position, " drop=", drop)
	var f: = await _jobrec_drive([lane, drop])
	print("JOBREC arrived d=", snappedf(Vector2(car.global_position.x - drop.x, car.global_position.z - drop.z).length(), 0.1), " frames=", f)
	await _frames(60)
	print("JOBREC after pay ", Jobs.status())
	save_game()
	await _frames(90)
	print("JOBREC saved money=", Story.money, " jobs=", Story.saved.get("jobs", {}))
	print("JOBREC done")
	await _frames(5)
	get_tree().quit()

## The job modes need the real game loop running: game_active, the HUD up, the
## loading layer gone and the camera on the player.
func _job_enter_game() -> void :
	game_active = true
	var tries: = 0
	while not _boot_closed and tries < 200:
		await _frames(1)
		tries += 1
	if boot != null:
		boot.visible = false
	if hud != null:
		hud.visible = true
	player.frozen = false
	cam.snap_now()
	_control_frame = Engine.get_process_frames()
	await _frames(25)

func _run_jobtest() -> void :
	await _job_enter_game()
	player.frozen = true
	await _frames(20)
	print("JOBTEST start ", Jobs.status(), " money=", Story.money)
	# a fresh save has to be able to take a run: no story gate
	Jobs.next_ready_at = 0.0
	Jobs.active = false
	Jobs.offer()
	await _frames(5)
	print("JOBTEST offer_visible=", Jobs._layer.visible, " head=", Jobs._head.text, " body=", Jobs._body.text)
	Jobs.accept()
	await _frames(5)
	print("JOBTEST accepted ", Jobs.status(), " target=", Jobs.target_pos())
	var t: = Jobs.target_pos()
	player.global_position = t + Vector3(0.0, 0.2, 0.0)
	await _frames(10)
	print("JOBTEST after drop ", Jobs.status(), " money=", Story.money)
	save_game()
	await _frames(5)
	print("JOBTEST saved money=", Story.money, " jobs=", Story.saved.get("jobs", {}))
	Jobs.offer()
	print("JOBTEST cooldown offer_visible=", Jobs._layer.visible)
	print("JOBTEST marker_while_idle=", places.marker_world())
	print("JOBTEST done")

func _run_jobload() -> void :
	await _job_enter_game()
	print("JOBLOAD money=", Story.money, " ", Jobs.status(), " saved_keys=", Story.saved.keys())
	print("JOBLOAD done")

func _run_viperdev() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	await _frames(30)
	print("VDEV vipers=", places.places["vipers"])
	if places.rooms.has("vipers"):
		print("VDEV room=", (places.rooms["vipers"] as Node3D).global_transform)
	for dd in places.doors:
		if String(dd["place"]) == "vipers":
			print("VDEV door=", dd["inside"], " ", dd["pos"], " dest=", dd["dest"])
	var cam: = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	var shots: = [[Vector3(166.0, 3.20, 352.0), Vector3(191.0, 3.60, 364.0), "vz_wide.png"], 
		[Vector3(181.0, 2.30, 358.5), Vector3(191.5, 2.60, 365.0), "vz_street.png"], 
		[Vector3(188.68, 1.62, 364.05), Vector3(190.98, 2.22, 364.05), "vz_fA.png"], 
		[Vector3(191.10, 3.50, 361.60), Vector3(189.30, 2.30, 365.20), "vz_dA.png"], 
		[Vector3(189.40, 1.50, 356.88), Vector3(191.60, 1.40, 356.88), "vz_peg.png"], 
		[Vector3(197.20, 2.35, 360.90), Vector3(200.45, 1.15, 355.10), "vz_bar1.png"], 
		[Vector3(201.50, 1.50, 356.40), Vector3(198.60, 1.10, 355.10), "vz_bar2.png"], 
		[Vector3(200.20, 1.45, 356.60), Vector3(200.20, 1.50, 354.40), "vz_bar3.png"], 
		[Vector3(193.20, 2.95, 364.80), Vector3(200.20, 0.60, 356.20), "vz_room.png"], 
		[Vector3(179.00, 2.30, 368.50), Vector3(191.50, 2.60, 357.50), "vz_bays_row.png"], 
		[Vector3(176.50, 2.20, 350.50), Vector3(191.50, 2.40, 356.50), "vz_bays.png"], 
		[Vector3(188.90, 1.65, 357.40), Vector3(191.60, 1.30, 357.90), "vz_bay_in.png"], 
		[Vector3(182.50, 1.85, 351.00), Vector3(190.20, 1.70, 356.20), "vz_bay_close.png"], 
		[Vector3(181.60, 1.70, 354.40), Vector3(191.00, 1.65, 354.40), "vz_bayA.png"], 
		[Vector3(189.60, 3.05, 362.30), Vector3(191.20, 2.45, 364.20), "vz_mez_wide.png", 66.0]]
	for sh in shots:
		cam.global_position = sh[0]
		cam.fov = float(sh[3]) if sh.size() > 3 else 70.0
		cam.look_at(sh[1], Vector3.UP)
		await _frames(150)
		RenderingServer.force_draw(false)
		await _frames(2)
		# every UI layer off on the frame that gets saved
		if is_instance_valid(boot):
			boot.visible = false
		for ch in get_children():
			if ch is CanvasLayer:
				ch.visible = false
		var padn: = get_node_or_null("/root/Pad")
		if padn is CanvasLayer:
			(padn as CanvasLayer).visible = false
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots4/" + String(sh[2]))
	print("VIPERDEV done")
	get_tree().quit()

func _ray_aabb(o: Vector3, d: Vector3, ab: AABB) -> Variant :
	var tmin: = -1e9
	var tmax: = 1e9
	for i in 3:
		var dd: float = d[i]
		var oo: float = o[i]
		if absf(dd) < 1e-6:
			if oo < ab.position[i] or oo > ab.position[i] + ab.size[i]:
				return null
		else:
			var t1: float = (ab.position[i] - oo) / dd
			var t2: float = (ab.position[i] + ab.size[i] - oo) / dd
			if t1 > t2:
				var tt: = t1
				t1 = t2
				t2 = tt
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
	if tmax < maxf(tmin, 0.0):
		return null
	return maxf(tmin, 0.0)

func _run_startprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 3000:
		await _frames(1)
		tries += 1
	await _frames(10)
	var p: Vector3 = player.global_position
	print("START pos=", p, " yaw=", player.rotation.y, " in_car=", player.in_car, " place=", places.current)
	var eye: Vector3 = p + Vector3(0, 1.6, 0)
	var cont: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.has_point(eye):
			cont.append([ab.size.x * ab.size.y * ab.size.z, mi.name, str(mi.get_path()), ab.size])
	cont.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	print("START contains n=", cont.size())
	for i2 in range(min(8, cont.size())):
		print("START cont", i2, " vol=", snappedf(float(cont[i2][0]), 0.0), " name=", cont[i2][1], " path=", cont[i2][2], " size=", cont[i2][3])
	await _frames(8)
	if "nocity" in OS.get_cmdline_user_args():
		city.visible = false
		print("NOCITY city hidden, children=", city.get_child_count())
	if "nosh" in OS.get_cmdline_user_args() and showroom != null:
		showroom.visible = false
		print("NOSH hid showroom")
	for a8 in OS.get_cmdline_user_args():
		if a8.begins_with("hide="):
			var want8: String = a8.substr(5)
			var hid8: int = 0
			for hn8 in find_children("*", "MeshInstance3D", true, false):
				if String((hn8 as MeshInstance3D).name) == want8:
					(hn8 as MeshInstance3D).visible = false
					hid8 += 1
			print("HIDE ", want8, " hid=", hid8)
	for a7 in OS.get_cmdline_user_args():
		if a7.begins_with("pick="):
			var pp: = a7.substr(5).split(",")
			var cam7: = get_viewport().get_camera_3d()
			var o7: = cam7.project_ray_origin(Vector2(float(pp[0]), float(pp[1])))
			var d7: = cam7.project_ray_normal(Vector2(float(pp[0]), float(pp[1])))
			var found: Array = []
			for mn7 in find_children("*", "MeshInstance3D", true, false):
				var mi7: = mn7 as MeshInstance3D
				if mi7.mesh == null or not mi7.is_visible_in_tree():
					continue
				var ab7: AABB = mi7.global_transform * mi7.get_aabb()
				var hp: Variant = ab7.intersects_ray(o7, d7)
				if hp == null:
					continue
				var texp: = ""
				if mi7.mesh.get_surface_count() > 0:
					var mp: = mi7.mesh.surface_get_material(0)
					if mp is StandardMaterial3D and (mp as StandardMaterial3D).albedo_texture != null:
						texp = (mp as StandardMaterial3D).albedo_texture.resource_path
				found.append([o7.distance_to(hp as Vector3), String(mi7.name), ab7.size, ab7.position, texp])
			found.sort_custom(func(a, b): return a[0] < b[0])
			print("PICK hits=", found.size(), " at=", pp)
			var bfound: Array = []
			if city != null and "building_bounds" in city:
				for bi7 in range((city.building_bounds as Array).size()):
					var bb: Dictionary = (city.building_bounds as Array)[bi7]
					var hb: Variant = (bb["box"] as AABB).intersects_ray(o7, d7)
					if hb != null:
						bfound.append([o7.distance_to(hb as Vector3), bi7, bb["d"], bb["f"], bb["tex"], (bb["box"] as AABB).size])
			bfound.sort_custom(func(a, b): return a[0] < b[0])
			for k8 in range(mini(4, bfound.size())):
				print("BUILD ", k8, " ", bfound[k8])
			for k7 in range(mini(8, found.size())):
				print("PICK ", k7, " ", found[k7])
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/start_view.png")
	print("START done")
	get_tree().quit()

func _run_redprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 3000:
		await _frames(1)
		tries += 1
	await _frames(10)
	var eye: = Vector3(307.0, 1.7, 345.0)
	var dir: = Vector3(0.0, 0.0, 1.0)
	print("PROBE boot_frames=", tries, " boot_closed=", _boot_closed, " eye=", eye)
	var space: = get_world_3d().direct_space_state
	var q: = PhysicsRayQueryParameters3D.create(eye, eye + dir * 200.0)
	var ph: Dictionary = space.intersect_ray(q)
	if ph.is_empty():
		print("PROBE physics no_hit")
	else:
		var c: Variant = ph.get("collider")
		var pth: String = str((c as Node).get_path()) if c is Node else str(c)
		print("PROBE physics at=", ph.get("position"), " path=", pth)
	var hits: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var t: Variant = _ray_aabb(inv * eye, inv.basis * dir, mi.get_aabb())
		if t != null:
			hits.append([float(t), mi])
	hits.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	print("PROBE meshes_hit=", hits.size())
	for i2 in range(min(8, hits.size())):
		var mi2: = hits[i2][1] as MeshInstance3D
		var matn: = "-"
		if mi2.material_override != null:
			matn = mi2.material_override.get_class() + ":" + mi2.material_override.resource_path
		elif mi2.mesh.get_surface_count() > 0 and mi2.mesh.surface_get_material(0) != null:
			matn = mi2.mesh.surface_get_material(0).resource_path
		print("PROBE hit", i2, " t=", snappedf(float(hits[i2][0]), 0.1), " name=", mi2.name, " path=", str(mi2.get_path()), " mat=", matn, " scale=", mi2.global_transform.basis.get_scale(), " size=", mi2.get_aabb().size)
		var d2: Dictionary = {"surfaces": mi2.mesh.get_surface_count(), "aabb": mi2.get_aabb()}
		if mi2.material_override is StandardMaterial3D:
			var sm3: = mi2.material_override as StandardMaterial3D
			d2["albedo"] = sm3.albedo_color
			d2["tex"] = sm3.albedo_texture.resource_path if sm3.albedo_texture != null else "-"
			d2["cull"] = sm3.cull_mode
		if mi2.mesh.get_surface_count() > 0 and mi2.mesh.surface_get_material(0) is StandardMaterial3D:
			var sm4: = mi2.mesh.surface_get_material(0) as StandardMaterial3D
			d2["surf_albedo"] = sm4.albedo_color
			d2["surf_tex"] = sm4.albedo_texture.resource_path if sm4.albedo_texture != null else "-"
			d2["surf_cull"] = sm4.cull_mode
			d2["surf_vcol"] = sm4.vertex_color_use_as_albedo
			d2["surf_shade"] = sm4.shading_mode
			d2["surf_emit"] = sm4.emission_enabled
		var ch: = []
		var pp: = mi2.get_parent()
		while pp != null and ch.size() < 5:
			ch.append(String(pp.name) + ("[" + str(pp.get_script().resource_path) + "]" if pp.get_script() != null else ""))
			pp = pp.get_parent()
		d2["parents"] = ch
		var tris: = 0
		for si2 in mi2.mesh.get_surface_count():
			tris += int(mi2.mesh.surface_get_array_len(si2) / 3)
		d2["tris"] = tris
		print("PROBE detail", i2, " ", d2)
	var big: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi3: = n as MeshInstance3D
		if mi3.mesh == null or not mi3.is_visible_in_tree():
			continue
		var ab3: AABB = mi3.global_transform * mi3.get_aabb()
		var v: float = ab3.size.x * ab3.size.y * ab3.size.z
		big.append([v, mi3.name, str(mi3.get_path()), ab3.size, ab3.get_center()])
	big.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var eye2: = Vector3(307.0, 1.7, 345.0)
	var cont: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mc: = n as MeshInstance3D
		if mc.mesh == null or not mc.is_visible_in_tree():
			continue
		var abc: AABB = mc.global_transform * mc.get_aabb()
		if abc.has_point(eye2):
			cont.append([abc.size.x * abc.size.y * abc.size.z, mc.name, str(mc.get_path()), abc.size])
	cont.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	print("PROBE contains_eye n=", cont.size())
	for i4 in range(min(10, cont.size())):
		print("PROBE cont", i4, " vol=", snappedf(float(cont[i4][0]), 0.0), " name=", cont[i4][1], " path=", cont[i4][2], " size=", cont[i4][3])
	print("PROBE biggest:")
	for i3 in range(min(10, big.size())):
		print("PROBE big", i3, " vol=", snappedf(float(big[i3][0]), 0.0), " name=", big[i3][1], " path=", big[i3][2], " size=", big[i3][3], " ctr=", big[i3][4])
	var idx6: = 0
	print("PROBE tail names:")
	for n in find_children("*", "MeshInstance3D", true, false):
		if idx6 >= 1950 and idx6 < 2010:
			var mt: = n as MeshInstance3D
			var mtn: = "-"
			if mt.material_override is StandardMaterial3D:
				var smt: = mt.material_override as StandardMaterial3D
				mtn = str(smt.albedo_color) + " tex=" + (smt.albedo_texture.resource_path if smt.albedo_texture != null else "-")
			print("PROBE tail", idx6, " name=", mt.name, " path=", str(mt.get_path()), " mat=", mtn, " size=", (mt.global_transform * mt.get_aabb()).size)
		idx6 += 1
	print("PROBE done")
	get_tree().quit()

func _run_drawaudit() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	var cam: = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	add_child(cam)
	cam.global_position = Vector3(0.0, 1.7, 0.0)
	cam.rotation = Vector3.ZERO
	cam.current = true
	await _frames(6)
	var by_mat: = {}
	var by_vis: = {}
	var total: = 0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null:
			continue
		total += 1
		var mname: String = "none"
		var mo: = mi.material_override
		if mo != null:
			mname = "ovr#" + str(mo.get_instance_id()) + ":" + mo.get_class()
			if mo is StandardMaterial3D:
				var sm: = mo as StandardMaterial3D
				mname = "ovr#" + str(sm.albedo_color.to_html(false)) + (":E" if sm.emission_enabled else ":")
		elif mi.mesh.get_surface_count() > 0:
			var m: = mi.mesh.surface_get_material(0)
			if m != null:
				mname = m.resource_path if m.resource_path != "" else m.get_class()
		by_mat[mname] = int(by_mat.get(mname, 0)) + 1
		if cam.is_position_in_frustum(mi.global_position):
			by_vis[mname] = int(by_vis.get(mname, 0)) + 1
	var alb: = {}
	for k in by_vis.keys():
		var kk: String = str(k).split(":")[0]
		alb[kk] = int(alb.get(kk, 0)) + int(by_vis[k])
	var cat: = {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi2: = n as MeshInstance3D
		if mi2.mesh == null:
			continue
		if not cam.is_position_in_frustum(mi2.global_position):
			continue
		var c: String = "other"
		if String(mi2.name).begins_with("MergedCell"):
			c = "merged_cell"
		elif mi2 == places.marker:
			c = "marker"
		else:
			var mo2: = mi2.material_override
			var mat2: Material = mo2 if mo2 != null else (mi2.mesh.surface_get_material(0) if mi2.mesh.get_surface_count() > 0 else null)
			var textured: = false
			if mat2 is StandardMaterial3D:
				textured = (mat2 as StandardMaterial3D).albedo_texture != null
			var dyn: = false
			var q: = mi2.get_parent()
			while q != null and q != self:
				if q is CharacterBody3D or q is VehicleBody3D or q is RigidBody3D or String(q.name).to_lower().contains("rig"):
					dyn = true
					break
				q = q.get_parent()
			if not (mi2.mesh is BoxMesh):
				c = "nonbox_mesh"
			elif textured:
				c = "textured"
			elif dyn:
				c = "dynamic"
			elif mat2 is StandardMaterial3D and (mat2 as StandardMaterial3D).emission_enabled:
				c = "emissive_unmerged"
			else:
				c = "box_unmerged"
		cat[c] = int(cat.get(c, 0)) + 1
	print("AUDIT CATEGORIES ", cat)
	var models: = {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi3: = n as MeshInstance3D
		if mi3.mesh == null:
			continue
		var rp: String = mi3.mesh.resource_path
		if rp == "":
			continue
		var fname: String = rp.get_file().split(".")[0].left(28)
		var d: Dictionary = models.get(fname, {"n": 0, "s": 0})
		d["n"] = int(d["n"]) + 1
		d["s"] = int(d["s"]) + mi3.mesh.get_surface_count()
		models[fname] = d
	var ml: = []
	for k in models.keys():
		ml.append([models[k]["n"], models[k]["s"], k])
	ml.sort_custom(func(a, b): return int(a[0]) * int(a[1]) > int(b[0]) * int(b[1]))
	var vmod: = {}
	var vsurf: = 0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi4: = n as MeshInstance3D
		if mi4.mesh == null or not cam.is_position_in_frustum(mi4.global_position):
			continue
		vsurf += mi4.mesh.get_surface_count()
		var rp4: String = mi4.mesh.resource_path
		if rp4 == "":
			continue
		var f4: String = rp4.get_file().split(".")[0].left(26)
		var d4: Dictionary = vmod.get(f4, {"n": 0, "s": 0})
		d4["n"] = int(d4["n"]) + 1
		d4["s"] = int(d4["s"]) + mi4.mesh.get_surface_count()
		vmod[f4] = d4
	var vl: = []
	for k in vmod.keys():
		vl.append([vmod[k]["s"], vmod[k]["n"], k])
	vl.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	var cls: = {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi5: = n as MeshInstance3D
		if mi5.mesh == null or not cam.is_position_in_frustum(mi5.global_position):
			continue
		if mi5.mesh.resource_path != "":
			continue
		var k5: String = mi5.mesh.get_class()
		var d5: Dictionary = cls.get(k5, {"n": 0, "s": 0})
		d5["n"] = int(d5["n"]) + 1
		d5["s"] = int(d5["s"]) + mi5.mesh.get_surface_count()
		cls[k5] = d5
	var l3: = 0
	var l3v: = 0
	var sp3: = 0
	for n in find_children("*", "Label3D", true, false):
		l3 += 1
		if cam.is_position_in_frustum((n as Label3D).global_position):
			l3v += 1
	for n in find_children("*", "Sprite3D", true, false):
		sp3 += 1
	var mm3: = 0
	for n in find_children("*", "MultiMeshInstance3D", true, false):
		mm3 += 1
	for n in find_children("*", "MeshInstance3D", true, false):
		var am2: = n as MeshInstance3D
		if am2.mesh == null or not (am2.mesh is ArrayMesh):
			continue
		var tri: = 0
		for si in am2.mesh.get_surface_count():
			tri += int(am2.mesh.surface_get_array_len(si) / 3)
		print("AUDIT ARRAYMESH ", am2.name, " surf=", am2.mesh.get_surface_count(), " tris=", tri, " in_frustum=", cam.is_position_in_frustum(am2.global_position), " pos=", am2.global_position)
	print("AUDIT labels total=", l3, " visible=", l3v, " sprites3d=", sp3, " multimesh=", mm3)
	print("AUDIT CLASSES (built-in meshes, no file path):")
	for k in cls.keys():
		print("AUDIT class ", k, " inst=", cls[k]["n"], " surfaces=", cls[k]["s"])
	print("AUDIT VISIBLE surfaces_total=", vsurf)
	for i in range(min(8, vl.size())):
		print("AUDIT vmodel surfaces=", vl[i][0], " inst=", vl[i][1], " ", vl[i][2])
	print("AUDIT MODELS count=", ml.size())
	for i in range(min(12, ml.size())):
		print("AUDIT model inst=", ml[i][0], " surfaces=", ml[i][1], " calls~", int(ml[i][0]) * int(ml[i][1]), " ", ml[i][2])
	print("AUDIT meshes_total=", total, " vis=", _sum_dict(by_vis), " mats=", by_mat.size(), " unique_colour_buckets_visible=", alb.size())
	var arr: = []
	for k in by_vis.keys():
		arr.append([by_vis[k], k])
	arr.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for i in range(min(16, arr.size())):
		print("AUDIT vis n=", arr[i][0], " ", arr[i][1])
	var arr2: = []
	for k in by_mat.keys():
		arr2.append([by_mat[k], k])
	arr2.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for i in range(min(8, arr2.size())):
		print("AUDIT all n=", arr2[i][0], " ", arr2[i][1])
	print("AUDIT done")
	get_tree().quit()

func _sum_dict(d: Dictionary) -> int:
	var t: = 0
	for v in d.values():
		t += int(v)
	return t

func _run_scrapshot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	await _frames(30)
	var cam: = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	var o: Vector3 = (places.places["scrap"] as Dictionary)["origin"]
	# the HUD puts itself back on every frame, so it is stopped, not just hidden
	if is_instance_valid(boot):
		boot.visible = false
	if hud != null and is_instance_valid(hud):
		hud.process_mode = Node.PROCESS_MODE_DISABLED
		hud.visible = false
	print("SCRAPORIGIN o=", o)
	var shots: = [[o + Vector3( - 64.0, 5.5, 2.0), o + Vector3(0.0, 2.0, 0.0), "scrap_street.png"], 
		[o + Vector3( - 26.0, 9.0, 26.0), o + Vector3(6.0, 2.0, 0.0), "scrap_yard.png"], 
		[o + Vector3(3.0, 5.0, -34.0), o + Vector3(19.0, 2.4, -24.0), "scrap_office.png"], 
		[Vector3(4.6, 1.25, -370.0), Vector3(10.0, 1.15, -376.0), "scrap_work.png"], 
		[Vector3( - 26.6, 1.7, -377.6), Vector3( - 32.2, 1.4, -381.0), "scrap_quads.png"], 
		[Vector3(12.0, 2.2, -340.0), Vector3(12.0, 1.4, -348.0), "scrap_pile.png"]]
	for sh in shots:
		cam.global_position = sh[0]
		cam.look_at(sh[1], Vector3.UP)
		await _frames(24)
		RenderingServer.force_draw(false)
		await _frames(2)
		# main re-shows the HUD every frame and the map / touch pads sit on their own layers,
		# so every UI layer is hidden on the very frame that gets saved
		if is_instance_valid(boot):
			boot.visible = false
		for ch in get_children():
			if ch is CanvasLayer:
				ch.visible = false
		var padn: = get_node_or_null("/root/Pad")
		if padn is CanvasLayer:
			(padn as CanvasLayer).visible = false
		RenderingServer.force_draw(false)
		for pr in [["doors", Vector3(24.2, 1.2, -393.2)], ["liftcar", Vector3(32.5, 3.4, -388.5)], ["pile", Vector3(12.0, 2.4, -348.5)], ["office", Vector3(19.0, 1.95, -384.0)], ["steel", Vector3(-32.4, 1.6, -381.2)]]:
			print("PROJ ", String(sh[2]), " ", pr[0], " ", cam.unproject_position(pr[1]))
		get_viewport().get_texture().get_image().save_png("/tmp/shots4/" + String(sh[2]))
	print("SCRAPSHOT done")
	get_tree().quit()

func _run_carshore() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	var ex: Vector4 = city.edge_extents()
	var rail_z: float = ex.w + 10.0
	var cb: VehicleBody3D = car
	cb.global_position = Vector3(0.0, 0.8, rail_z - 14.0)
	cb.rotation.y = PI
	cb.sleeping = false
	await _frames(10)
	cb.linear_velocity = Vector3(0.0, 0.0, 20.0)
	var peak: float = cb.global_position.z
	var frames: = 0
	for i in range(240):
		await get_tree().physics_frame
		frames += 1
		peak = maxf(peak, cb.global_position.z)
		if i % 40 == 0:
			print("CARSHORE t=", i, " z=", snappedf(cb.global_position.z, 0.01), " vz=", snappedf(cb.linear_velocity.z, 0.01))
	print("CARSHORE rail_z=", rail_z, " start=", rail_z - 14.0, " peak_z=", snappedf(peak, 0.01), " end_z=", snappedf(cb.global_position.z, 0.01), " passed=", peak > rail_z + 0.6)
	get_tree().quit()

func _layersplit_measure(tag: String) -> void :
	for i in range(3):
		await _frames(1)
	var dc: = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var pr: = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var ob: = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("DRAWSPLIT ", tag, " draws=", dc, " prims=", pr, " objs=", ob)

func _mapcost_m(tag: String, n: int) -> void :
	var dsum: = 0
	var psum: = 0
	for i in range(n):
		await _frames(1)
		dsum += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		psum += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("MAPCOST ", tag, " draws_avg=", float(dsum) / float(n), " prims_avg=", float(psum) / float(n))

func _run_mapcost() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	await _frames(10)
	await _mapcost_m("all_on", 8)
	if map != null:
		map.visible = false
	await _mapcost_m("map_off", 8)
	if map != null:
		map.visible = true
	if hud != null:
		hud.visible = false
	await _mapcost_m("hud_off", 8)
	if hud != null:
		hud.visible = true
	var sun: DirectionalLight3D = null
	for dl in find_children("*", "DirectionalLight3D", true, false):
		sun = dl as DirectionalLight3D
		break
	if sun != null:
		print("MAPCOST sun_shadow_was=", sun.shadow_enabled)
		sun.shadow_enabled = false
	await _mapcost_m("shadow_off", 8)
	get_tree().quit()

func _run_facadeshot() -> void :
	get_window().size = Vector2i(1280, 720)
	_quality = "low"
	_apply_quality()
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	DirAccess.make_dir_recursive_absolute("/tmp/facade")
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	var anchor: = Vector3( - 480.0, 0.0, - 360.0)
	for a0 in OS.get_cmdline_args():
		if a0.begins_with("--px="):
			anchor.x = float(a0.substr(5))
		elif a0.begins_with("--pz="):
			anchor.z = float(a0.substr(5))
	# the kit for a block only exists once the player is near it
	player.global_position = Vector3(anchor.x, 0.3, anchor.z)
	await _frames(40)
	var best: Node3D = null
	var bd: = 1.0e9
	for n in find_children("*", "Node3D", true, false):
		var n3: = n as Node3D
		if not String(n3.name).begins_with("Kit_"):
			continue
		var d: float = n3.global_position.distance_to(anchor)
		if d < bd:
			bd = d
			best = n3
	if best == null:
		print("FACADE no kit node")
		get_tree().quit()
		return
	for g in city.lod_specs.keys():
		for sp in city.lod_specs[g]:
			var c3: Vector3 = sp["c"]
			if c3.distance_to(anchor) < 70.0:
				print("FACADE spec grp=", g, " dist=", sp["dist"], " w=", snappedf(sp["w"], 0.1), " d=", snappedf(sp["d"], 0.1), " f=", sp["f"], " c=", c3)
	var ab: AABB = AABB()
	var first: = true
	for c in best.get_children():
		var mi: = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b2: AABB = mi.global_transform * mi.get_aabb()
		ab = b2 if first else ab.merge(b2)
		first = false
	var ctr: Vector3 = ab.get_center()
	print("FACADE kit=", best.name, " ab=", ab, " ctr=", ctr)
	print("KITPUMPMAX us=", city.kit_pump_us_max, " budget=", city.add_budget_us)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 62.0
	mc.far = 400.0
	add_child(mc)
	# a fixed camera, so two builds are compared on the same view no matter what
	# the geometry does to the building's bounds
	var cy: float = 1.65
	var ty: float = 1.6
	var cx: float = - 455.0
	var cz: float = - 300.0
	var tx: float = - 483.0
	var tz: float = - 338.0
	for a in OS.get_cmdline_args():
		if a.begins_with("--camy="):
			cy = float(a.substr(7))
		elif a.begins_with("--tgty="):
			ty = float(a.substr(7))
		elif a.begins_with("--camx="):
			cx = float(a.substr(7))
		elif a.begins_with("--camz="):
			cz = float(a.substr(7))
		elif a.begins_with("--tgx="):
			tx = float(a.substr(6))
		elif a.begins_with("--tgz="):
			tz = float(a.substr(6))
	# look_at on a node that was just added reads the transform from before the
	# move, so every shot was framed from the world origin instead of the camera
	# position. look_at_from_position does both in one call.
	mc.look_at_from_position(Vector3(cx, cy, cz), Vector3(tx, ty, tz), Vector3.UP)
	mc.current = true
	print("FACADECAM at=", mc.global_position, " tgt=", Vector3(tx, ty, tz), " fwd=", - mc.global_transform.basis.z)

	# paint every kit slot a flat loud colour: which colour the wall comes back as
	# names the slot that actually draws it, and a slot that shows nowhere is a
	# slot that is not in the frame at all
	if "--slotpaint" in OS.get_cmdline_args() and city != null and city.kit_src != null:
		var loud: Array = [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0)]
		for i in range(4):
			var m5: StandardMaterial3D = city.kit_src.mats[i]
			m5.albedo_texture = null
			m5.vertex_color_use_as_albedo = false
			m5.albedo_color = loud[i]
			m5.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m5.emission_enabled = false
		for we in find_children("*", "WorldEnvironment", true, false):
			var w5: = we as WorldEnvironment
			if w5.environment != null:
				w5.environment.fog_enabled = false
				w5.environment.glow_enabled = false
		print("SLOTPAINT brick=red trim=green glass=blue roof=yellow (the coarse stand-in shares the brick material, so it is red too: read the kit's own visibility below, not the colour alone)")
		for k8 in city.lod_kit.keys():
			var kn8: Node3D = city.lod_kit[k8]
			print("SLOTPAINT kit ", k8, " visible=", kn8.visible, " shown=", city.lod_shown.get(k8, false), " children=", kn8.get_child_count())
	await _frames(6)
	# clear the pavement: a bus parked in front of the bay hides the very detail
	# the frame is meant to show
	# the cars and people are multimeshes whose node sits at the origin, so a
	# distance test against the camera never matched them: hide them all
	for mm in find_children("*", "MultiMeshInstance3D", true, false):
		(mm as MultiMeshInstance3D).visible = false
	for mn in find_children("*", "MeshInstance3D", true, false):
		var m2: = mn as MeshInstance3D
		if m2.mesh == null or m2.mesh.resource_path == "":
			continue
		if m2.global_position.distance_to(mc.global_position) < 45.0:
			m2.visible = false
	await _frames(3)
	# clear the pavement: a bus parked in front of the bay hides the very detail
	# the frame is meant to show
	for mm in find_children("*", "MultiMeshInstance3D", true, false):
		var mi: = mm as MultiMeshInstance3D
		if mi.global_position.distance_to(mc.global_position) < 90.0:
			mi.visible = false
	# the parked bus that blocks the bay is a model node, not a multimesh
	for mn in find_children("*", "MeshInstance3D", true, false):
		var m2: = mn as MeshInstance3D
		if m2.mesh == null or m2.mesh.resource_path == "":
			continue
		if m2.global_position.distance_to(mc.global_position) < 45.0:
			m2.visible = false
	await _frames(3)
	mc.current = true
	await _frames(2)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/facade/shot.png")
	var hid: = 0
	for mn in find_children("*", "MeshInstance3D", true, false):
		var mi: = mn as MeshInstance3D
		if String(mi.name).begins_with("M_facade") or String(mi.name).begins_with("M_detail") or String(mi.name).begins_with("M_paint"):
			mi.visible = false
			hid += 1
	await _frames(4)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/facade/noband.png")
	print("FACADE saved hid=", hid,)
	# the numbers that go with the frame: same camera, same run, so a before and
	# an after can be compared without trusting the eye
	for _i in range(5):
		await get_tree().process_frame
	var _dr: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var _pr: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var _t0: int = Time.get_ticks_usec()
	for _i in range(5):
		await get_tree().process_frame
	var _ms: float = float(Time.get_ticks_usec() - _t0) / 5000.0
	print("FACADEFRAME draws=", _dr, " prims=", _pr, " frame_ms=", snappedf(_ms, 0.1))
	get_tree().quit()

func _attrib_measure() -> Array :
	await _frames(8)
	var d: = 0.0
	var p: = 0.0
	var o: = 0.0
	for i in range(8):
		await _frames(1)
		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		p += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		o += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	return [int(d / 8.0), int(p / 8.0), int(o / 8.0)]

func _run_lodroundtrip() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	var a: = Vector3( - 480, 0.3, - 310)
	var far: = Vector3( - 480, 0.3, - 140)
	player.global_position = a
	await _frames(45)
	var id_near: int = (city.lod_kit.values()[0] as Node3D).get_instance_id() if city.lod_kit.size() > 0 else 0
	print("LODRT near kits=", city.lod_kit.size(), " cache=", city._kit_cache.size(), " shown=", city.lod_shown.values().count(true), " id=", id_near)
	var t0: = Time.get_ticks_usec()
	player.global_position = far
	await _frames(45)
	print("LODRT away kits=", city.lod_kit.size(), " cache=", city._kit_cache.size(), " shown=", city.lod_shown.values().count(true), " move_us=", Time.get_ticks_usec() - t0)
	t0 = Time.get_ticks_usec()
	player.global_position = a
	await _frames(45)
	var id_back: int = (city.lod_kit.values()[0] as Node3D).get_instance_id() if city.lod_kit.size() > 0 else 0
	print("LODRT back kits=", city.lod_kit.size(), " cache=", city._kit_cache.size(), " shown=", city.lod_shown.values().count(true), " back_us=", Time.get_ticks_usec() - t0, " id=", id_back, " reused=", id_back == id_near and id_near != 0)
	get_tree().quit()

func _run_attrib() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455, 0.3, - 300)
	await _frames(60)
	var mc: = Camera3D.new()
	mc.fov = 70.0
	mc.far = 700.0
	add_child(mc)
	mc.global_position = player.global_position + Vector3(0, 1.6, 0)
	mc.rotation.y = 0.635
	mc.current = true
	await _frames(10)
	var cats: = {"farcoarse": [], "kit": [], "farmerge": [], "places": [], "multimesh": []}
	for n in find_children("*", "Node3D", true, false):
		var nm: = String(n.name)
		if nm.begins_with("FarCoarse_"):
			cats["farcoarse"].append(n)
		elif nm.begins_with("Kit_"):
			cats["kit"].append(n)
		elif nm.begins_with("Far_"):
			cats["farmerge"].append(n)
	for n2 in find_children("*", "MultiMeshInstance3D", true, false):
		cats["multimesh"].append(n2)
	if places != null:
		cats["places"].append(places)
	var _m: Array = await _attrib_measure()
	print("ATTRIB base draws=", _m[0], " prims=", _m[1], " objs=", _m[2])
	for k in cats.keys():
		var arr: Array = cats[k]
		for nn in arr:
			(nn as Node3D).visible = false
		var m2: Array = await _attrib_measure()
		print("ATTRIB hide_", k, " n=", arr.size(), " draws=", m2[0], " prims=", m2[1], " objs=", m2[2])
		for nn in arr:
			(nn as Node3D).visible = true
		await _frames(4)
	get_tree().quit()

func _owner_name(n: Node) -> String:
	var sc: Script = n.get_script() as Script
	if sc != null and sc.resource_path != "":
		return sc.resource_path.get_file().trim_suffix(".gd")
	var nm: String = String(n.name)
	if nm != "" and not nm.begins_with("@"):
		return nm
	return n.get_class()

## Triangles in one surface. ArrayMesh answers from its lengths, which is cheap;
## a primitive mesh has no such call and falls back to reading its arrays.
func _tris_of(m: Mesh, si: int) -> int:
	if m is ArrayMesh:
		var il: int = m.surface_get_array_index_len(si)
		return int((il if il > 0 else m.surface_get_array_len(si)) / 3)
	var ar: Array = m.surface_get_arrays(si)
	var ix = ar[Mesh.ARRAY_INDEX]
	return int((ix.size() if ix != null else ar[Mesh.ARRAY_VERTEX].size()) / 3)

## Who owns the triangles in the frame, by system. MultiMesh is the trap: one
## mesh with one city-wide bounding box, so its triangles must be multiplied by
## its instance count and never attributed to a distance band.
## End-to-end test of the content pack system against a local HTTP server:
## fetch the manifest, download a pack, verify its sha256, then mount it and read
## a file the pack overrides.
func _run_packprobe() -> void :
	var url: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--packurl="):
			url = a.substr(10)
	print("PACKPROBE before=", FileAccess.get_file_as_string("res://probe_override.txt"))
	var packs: Node = load("res://scripts/packs.gd").new()
	packs.set("manifest_url", url)
	add_child(packs)
	var mounted: int = packs.boot()
	print("PACKPROBE boot mounted=", mounted)
	packs.finished.connect(func(ok: bool, reason: String, changed: bool) -> void :
		print("PACKPROBE finished ok=", ok, " reason=", reason, " changed=", changed)
		var again: int = packs.boot()
		print("PACKPROBE remount=", again, " after=", FileAccess.get_file_as_string("res://probe_override.txt"))
		get_tree().quit())
	packs.check_and_apply()
	await get_tree().create_timer(30.0).timeout
	print("PACKPROBE timeout")
	get_tree().quit()

## Isolates the connect curtain on its own: create it, take it to ready, let it
## free itself, and see whether the HUD and the pad come back.
func _run_curtaintest() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	await _frames(6)
	var pad: Node = get_node_or_null("/root/Pad")
	print("CURTAIN before hud=", hud.visible, " pad=", (pad.visible if pad != null else null))
	var ui: CanvasLayer = load("res://scripts/net_connect_ui.gd").new()
	get_tree().root.add_child(ui)
	await _frames(4)
	print("CURTAIN up hud=", hud.visible, " pad=", (pad.visible if pad != null else null), " in_tree=", ui.is_inside_tree())
	ui.set_stage("ready", 1.0)
	for i in range(8):
		await _frames(4)
		print("CURTAIN t=%d alive=%s hud=%s pad=%s" % [i, str(is_instance_valid(ui) and ui.is_inside_tree()), str(hud.visible), str(pad.visible if pad != null else null)])
	get_viewport().get_texture().get_image().save_png("/tmp/curtain_after.png")
	for n in get_tree().get_root().get_children():
		var cl: = n as CanvasLayer
		if cl != null and cl.visible:
			print("CURTAIN layer=%d name=%s children=%d" % [cl.layer, String(cl.name), cl.get_child_count()])
	get_tree().quit()

## Reproduces exactly what he did: the game is up, then the online button is
## pressed, and we watch what the tree looks like while the curtain is up and
## after it goes. Prints every visible CanvasLayer and saves frames.
func _run_joinprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	await _frames(6)
	var net: Node = get_node_or_null("/root/Net")
	print("JOINPROBE before role=", net.role, " online=", net.online, " hud=", hud.visible if hud != null else null)
	print("JOINPROBE join -> ", net.join_default())
	for i in range(40):
		await _frames(4)
		var ui: Node = net.get("ui")
		print("JOINPROBE t=%d online=%s welcomed=%s ready_sent=%s ui=%s hud=%s pad=%s" % [i, str(net.online), str(net.welcomed), str(net.get("_ready_sent")), ("yes" if ui != null else "no"), str(hud.visible if hud != null else null), str(get_node_or_null("/root/Pad").visible if get_node_or_null("/root/Pad") != null else null)])
		if i == 6 or i == 12 or i == 30:
			get_viewport().get_texture().get_image().save_png("/tmp/join_%02d.png" % i)
	print("JOINPROBE layers:")
	for n in get_tree().get_root().get_children():
		var cl: = n as CanvasLayer
		if cl != null and cl.visible:
			var rects: int = 0
			for c in cl.get_children():
				var cr: = c as ColorRect
				if cr != null and cr.color.a > 0.5:
					rects += 1
			print("JOINPROBE layer=%d name=%s children=%d opaque_rects=%d" % [cl.layer, String(cl.name), cl.get_child_count(), rects])
	get_viewport().get_texture().get_image().save_png("/tmp/join_final.png")
	get_tree().quit()

func _run_primowner() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	print("PRIMOWNER start")
	var guard: int = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	print("PRIMOWNER booted at ", Time.get_ticks_msec())
	await _frames(4)
	var owners: = {}
	var counts: = {}
	var props: Array = []
	var seen: = {}
	var root3: Node = get_tree().get_root()
	var stack: Array = []
	# owner = the script that owns the subtree, then the node's own name when it has
	# one. Most of these nodes are auto-named (@Node3D@18), so the script is the only
	# thing that identifies the system.
	for c in root3.get_children():
		for c2 in c.get_children():
			var own2: String = _owner_name(c2)
			for c3 in c2.get_children():
				stack.append([c3, own2 + "/" + _owner_name(c3)])
			stack.append([c2, own2])
		stack.append([c, _owner_name(c)])
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var own: String = String(item[1])
		# the stack seeds each node from up to three ancestors, so without this a
		# subtree is counted two or three times and every total is inflated
		if seen.has(n.get_instance_id()):
			continue
		seen[n.get_instance_id()] = true
		if own == "main" or own.begins_with("main/"):
			# what is parented straight to the scene root has no useful name, so it
			# is grouped by the mesh it draws: that names the content, not the node
			var mp: String = ""
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				mp = (n as MeshInstance3D).mesh.resource_path
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
				mp = (n as MultiMeshInstance3D).multimesh.mesh.resource_path
			if mp == "":
				own = "main/" + n.get_class()
			else:
				var cut: int = mp.find("assets/")
				own = "main/" + (mp.substr(cut) if cut >= 0 else mp.get_file())
		if n is MeshInstance3D:
			var mi: = n as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh != null:
				var t: int = 0
				for si in range(mi.mesh.get_surface_count()):
					t += _tris_of(mi.mesh, si)
				owners[own] = int(owners.get(own, 0)) + t
				counts[own] = int(counts.get(own, 0)) + 1
		elif n is MultiMeshInstance3D:
			var mm: = n as MultiMeshInstance3D
			if mm.is_visible_in_tree() and mm.multimesh != null and mm.multimesh.mesh != null:
				var t2: int = 0
				var msh: Mesh = mm.multimesh.mesh
				for si in range(msh.get_surface_count()):
					t2 += _tris_of(msh, si)
				var inst: int = mm.multimesh.instance_count
				var vis: int = mm.multimesh.visible_instance_count
				if vis > 0 and vis < inst:
					inst = vis
				owners[own] = int(owners.get(own, 0)) + t2 * inst
				counts[own] = int(counts.get(own, 0)) + inst
				var mpath: String = msh.resource_path
				if mpath == "":
					mpath = String(mm.name)
				# name it by what it draws: the first surface's albedo texture
				if msh.get_surface_count() > 0:
					var mat: Material = msh.surface_get_material(0)
					var sm: StandardMaterial3D = mat as StandardMaterial3D
					if sm != null and sm.albedo_texture != null and sm.albedo_texture.resource_path != "":
						mpath = sm.albedo_texture.resource_path.get_file()
				var cutp: int = mpath.find("assets/")
				props.append([(mpath.substr(cutp) if cutp >= 0 else mpath.get_file()), t2, inst, own])
		for ch in n.get_children():
			stack.append([ch, own])
	print("PRIMOWNER walked at ", Time.get_ticks_msec())
	# what the multimeshes are made of: triangles per instance and how many there are
	props.sort_custom(func(a, b): return int(a[1]) * int(a[2]) > int(b[1]) * int(b[2]))
	# every multimesh node, biggest first, with its instance count: this is the list
	# that says what the 3,978 instances actually are
	var pmax: int = mini(props.size(), 40)
	for pi in range(pmax):
		var pr: Array = props[pi]
		print("PRIMPROP %s tris_each=%d instances=%d total=%d owner=%s" % [String(pr[0]).right(46), int(pr[1]), int(pr[2]), int(pr[1]) * int(pr[2]), String(pr[3])])
	print("PRIMPROP nodes=", props.size())
	var keys: Array = owners.keys()
	keys.sort_custom(func(a, b): return int(owners[a]) > int(owners[b]))
	var total: int = 0
	for k in keys:
		total += int(owners[k])
	print("PRIMOWNER total_tris=", total, " draw_monitor_prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for k in keys:
		print("PRIMOWNER %s tris=%d instances_or_meshes=%d" % [String(k), int(owners[k]), int(counts[k])])
	get_tree().quit()

func _run_primrank() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455, 0.3, - 300)
	await _frames(60)
	var rows: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var tris: = 0
		for si in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(si)
			var ix = arr[Mesh.ARRAY_INDEX]
			if ix != null:
				tris += int(ix.size() / 3)
		var inst: = 1
		var mmi2: = n as MultiMeshInstance3D
		if mmi2 != null and mmi2.multimesh != null:
			inst = mmi2.multimesh.instance_count
		var pp2: = mi.get_parent()
		var path2: = String(pp2.get_path()) if pp2 != null else ""
		var d2: float = (mi.global_transform * mi.get_aabb()).get_center().distance_to(player.global_position)
		rows.append([tris * inst, String(mi.name), tris, inst, path2.right(-1) if path2.length() < 60 else path2.right(45), snappedf(d2, 1.0)])
	var mrows: Array = []
	for n3 in find_children("*", "MultiMeshInstance3D", true, false):
		var mm3: = n3 as MultiMeshInstance3D
		if mm3.multimesh == null or mm3.multimesh.mesh == null or not mm3.is_visible_in_tree():
			continue
		var per3: = 0
		for si3 in range(mm3.multimesh.mesh.get_surface_count()):
			var arr3: = mm3.multimesh.mesh.surface_get_arrays(si3)
			var ix3 = arr3[Mesh.ARRAY_INDEX]
			if ix3 != null:
				per3 += int(ix3.size() / 3)
		mrows.append([per3 * mm3.multimesh.instance_count, String(n3.name), per3, mm3.multimesh.instance_count, String(mm3.get_parent().name)])
	mrows.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for r3 in mrows.slice(0, 10):
		print("MMRANK tris=", r3[0], " name=", r3[1], " per=", r3[2], " inst=", r3[3], " path=", r3[4])
	rows.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	print("PRIMRANK meshes=", rows.size(), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var tot: = 0
	for r in rows:
		tot += int(r[0])
	print("PRIMRANK total_tris=", tot)
	for r in rows.slice(0, 20):
		print("PRIMRANK tris=", r[0], " name=", r[1], " per=", r[2], " inst=", r[3], " d=", r[5], " path=", r[4])
	get_tree().quit()

func _run_whatdraws() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	player.global_position = Vector3(-480, 0.3, -360)
	await _frames(30)
	var cp: Vector3 = player.global_position
	var rows: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var dist: float = ab.get_center().distance_to(cp)
		if dist > 120.0:
			continue
		var tris: = 0
		for si in range(mi.mesh.get_surface_count()):
			var arr: = mi.mesh.surface_get_arrays(si)
			var ix = arr[Mesh.ARRAY_INDEX]
			if ix != null:
				tris += int(ix.size() / 3)
		rows.append([dist, String(mi.name), tris, ab.size, String(mi.get_parent().name)])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	print("WHATDRAWS near=", rows.size())
	for r in rows.slice(0, 18):
		print("WHATDRAWS d=", snappedf(r[0], 0.1), " name=", r[1], " tris=", r[2], " size=", r[3], " parent=", r[4])
	get_tree().quit()

func _run_layersplit(args: Array) -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	var posv: = Vector3(0.0, 1.8, 0.0)
	var yawv: = 0.0
	for a in args:
		var a2: = String(a)
		if a2.begins_with("pos="):
			var p: = a2.substr(4).split(",")
			if p.size() >= 3:
				posv = Vector3(float(p[0]), float(p[1]) + 1.8, float(p[2]))
		elif a2.begins_with("yaw="):
			yawv = float(a2.substr(4))
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 68.0
	mc.far = 900.0
	add_child(mc)
	mc.global_position = posv
	mc.rotation.y = yawv
	mc.current = true
	await _frames(6)
	mc.current = true
	await _layersplit_measure("all_on")
	var layers: Array = []
	for cn in find_children("*", "CanvasLayer", true, false):
		layers.append(cn)
	for cn in layers:
		var cl: = cn as CanvasLayer
		var desc: = "L" + str(cl.layer)
		for ch in cl.get_children():
			desc += "|" + String(ch.get_class()) + ":" + String(ch.get_script().resource_path.get_file() if ch.get_script() != null else "-")
		var keep: bool = cl.visible
		cl.visible = false
		await _layersplit_measure("hide_" + desc)
		cl.visible = keep
	for cn in layers:
		(cn as CanvasLayer).visible = false
	await _layersplit_measure("all_off")
	for cn in layers:
		(cn as CanvasLayer).visible = true
	get_tree().quit()

func _run_hudtree() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	if hud != null:
		hud.visible = true
	await _frames(6)
	var by_class: Dictionary = {}
	var vis_n: = 0
	var stack: Array = []
	if hud != null:
		for c in hud.get_children():
			stack.append([c, 0])
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var depth: int = item[1]
		if n is CanvasItem:
			var ci: = n as CanvasItem
			var cls: = n.get_class()
			if ci.visible:
				vis_n += 1
				by_class[cls] = int(by_class.get(cls, 0)) + 1
			print("HUDTREE ", "  ".repeat(depth), cls, " ", n.name, " vis=", ci.visible, " rect=", (ci as Control).size if n is Control else "")
		for c in n.get_children():
			stack.append([c, depth + 1])
	print("HUDTREE visible_canvas_items=", vis_n)
	var keys: = by_class.keys()
	keys.sort()
	for k in keys:
		print("HUDTREE class ", k, " visible=", by_class[k])
	get_tree().quit()

func _run_shoretest() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	var ex: Vector4 = city.edge_extents()
	var rail_z: float = ex.w + 10.0
	var pad: = get_node("/root/Pad")
	player.global_position = Vector3(0.0, 0.5, rail_z - 9.0)
	player.rotation.y = PI
	cam.snap = true
	await _frames(30)
	pad.move_vec = Vector2(0, 1)
	var peak: float = player.global_position.z
	for i in range(360):
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.z)
	pad.move_vec = Vector2.ZERO
	await _frames(20)
	print("SHORE rail_z=", rail_z, " start=", rail_z - 9.0, " peak_z=", snappedf(peak, 0.01), " end_z=", snappedf(player.global_position.z, 0.01), " passed=", peak > rail_z + 0.4)
	get_tree().quit()

func _run_edgeshot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	player.frozen = true
	player.visible = false
	_hide_ui_for_shot()
	var ex: Vector4 = city.edge_extents()
	var e: float = ex.y + 10.0
	var sc: Camera3D = Camera3D.new()
	sc.fov = 70.0
	sc.far = 2000.0
	add_child(sc)
	if cam != null:
		cam.current = false
	var shots: = [[Vector3(0.0, 1.7, e - 14.0), Vector3(0.0, 1.7, e + 60.0), "warm.png"],
			[Vector3(0.0, 1.7, e - 14.0), Vector3(0.0, 1.9, e + 60.0), "edge_road.png"],
			[Vector3(e - 60.0, 1.7, e - 60.0), Vector3(e + 40.0, 1.9, e + 40.0), "edge_corner.png"],
			[Vector3(0.0, 90.0, e - 220.0), Vector3(0.0, 0.0, e + 260.0), "edge_high.png"],
			[Vector3(- (e - 14.0), 1.7, 0.0), Vector3(- (e + 60.0), 1.9, 0.0), "edge_west.png"]]
	for shot in shots:
		var p2: Vector3 = shot[0] as Vector3
		var t2: Vector3 = shot[1] as Vector3
		var dir2: Vector3 = t2 - p2
		sc.global_position = p2
		sc.rotation = Vector3(atan2(dir2.y, Vector2(dir2.x, dir2.z).length()), atan2( - dir2.x, - dir2.z), 0.0)
		sc.current = true
		await _frames(6)
		sc.current = true
		await _frames(2)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots8/" + str(shot[2]))
	get_tree().quit()

func _run_houndsshot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	player.frozen = true
	player.visible = false
	var pl: Dictionary = places.places.get("hounds", {})
	print("HOUNDS place=", pl)
	var d: Vector3 = pl.get("ext_door", Vector3.ZERO)
	var sc: Camera3D = Camera3D.new()
	sc.fov = 70.0
	sc.far = 900.0
	add_child(sc)
	if cam != null:
		cam.current = false
	var shots: = [[d + Vector3(-12.0, 1.4, 0.0), d + Vector3(0.0, 2.6, 0.0), "warm.png"],
			[d + Vector3(-12.0, 1.4, 0.0), d + Vector3(0.0, 2.6, 0.0), "hd_mouth.png"],
			[d + Vector3(-19.0, 1.5, 6.0), d + Vector3(1.0, 2.4, -2.0), "hd_wide.png"],
			[d + Vector3(-11.0, 1.5, -6.0), d + Vector3(1.5, 2.2, -5.6), "hd_lift.png"],
			[d + Vector3(-8.0, 1.5, 3.0), d + Vector3(1.0, 2.2, 4.5), "hd_names.png"]]
	var rm: Node3D = null
	if places.rooms.has("hounds"):
		rm = places.rooms["hounds"] as Node3D
	if rm != null:
		var gt: Transform3D = rm.global_transform
		shots.append([gt * Vector3(-1.0, 1.65, 4.3), gt * Vector3(3.6, 1.20, 2.0), "hd_in_counter.png"])
		shots.append([gt * Vector3(1.2, 1.65, 4.2), gt * Vector3(4.9, 1.30, -1.4), "hd_in_jukebox.png"])
		shots.append([gt * Vector3(-4.6, 1.70, 3.6), gt * Vector3(2.0, 1.20, 1.0), "hd_in_wide.png"])
	for shot in shots:
		var p2: Vector3 = shot[0] as Vector3
		var t2: Vector3 = shot[1] as Vector3
		var dir2: Vector3 = t2 - p2
		sc.global_position = p2
		sc.rotation = Vector3(atan2(dir2.y, Vector2(dir2.x, dir2.z).length()), atan2( - dir2.x, - dir2.z), 0.0)
		sc.current = true
		await _frames(6)
		sc.current = true
		await _frames(2)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots7/" + str(shot[2]))
	get_tree().quit()

func _run_marpos() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 900:
		t += 1
		await get_tree().process_frame
	var ex2: Vector4 = city.edge_extents()
	for mm in city.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mm as MeshInstance3D
		var ab: AABB = m3.global_transform * m3.get_aabb()
		var zend: float = ab.position.z + ab.size.z
		var x0: float = ab.position.x
		var x1: float = ab.position.x + ab.size.x
		if zend > ex2.w + 12.0 and x1 > - 40.0 and x0 < 40.0:
			print("EDGEDBG hit name=", m3.name, " pos=", ab.position, " size=", ab.size, " vis=", m3.is_visible_in_tree())
	var pl: Dictionary = places.places["marchetti"]
	var d: Vector3 = pl.get("ext_door", Vector3(310.0, 0.2, 360.0))
	print("MARPOS door=", d)
	for dd in places.doors:
		if String(dd.get("place", "")) == "hounds":
			print("HCHECK door=", dd.get("inside"), " pos=", dd.get("pos"), " dest=", dd.get("dest"), " leaf=", dd.get("leaf") != null)
	if places.rooms.has("hounds"):
		var rm: Node3D = places.rooms["hounds"] as Node3D
		print("HCHECK room=", rm.global_position, " children=", rm.get_child_count(), " visible=", rm.is_visible_in_tree())
	else:
		print("HCHECK room MISSING")
	var vis: int = 0
	var hid: int = 0
	var roots: = {}
	var sizes: = {}
	for m in places.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = m as MeshInstance3D
		if m3.global_position.distance_to(d) > 16.0:
			continue
		if m3.is_visible_in_tree():
			vis += 1
			var top: Node = m3
			while top.get_parent() != null and top.get_parent() != places:
				top = top.get_parent()
			var k: String = String(top.name)
			roots[k] = int(roots.get(k, 0)) + 1
			var ab: AABB = m3.get_aabb()
			var sz: Vector3 = ab.size
			var key: String = k
			sizes[key] = max(float(sizes.get(key, 0.0)), sz.x * sz.y * sz.z)
		else:
			hid += 1
	print("MARPOS visible=", vis, " hidden=", hid)
	for k2 in roots:
		print("MARPOS vis_root=", k2, " n=", roots[k2], " maxvol=", sizes[k2])
	get_tree().quit()


func _run_marchettishot() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	player.visible = false
	var pl: Dictionary = places.places["marchetti"]
	var d: Vector3 = pl.get("ext_door", Vector3(310.0, 0.2, 360.0))
	var sc: Camera3D = Camera3D.new()
	sc.fov = 70.0
	sc.far = 900.0
	add_child(sc)
	if cam != null:
		cam.current = false
	# shot list: [camera position, point to look at, file]
	var shots: = [[d + Vector3(-14.0, 1.4, 0.0), d + Vector3(0.0, 3.0, 0.0), "warm.png"],
			[d + Vector3(-14.0, 1.4, 0.0), d + Vector3(0.0, 3.0, 0.0), "mar_b_front.png"],
			[d + Vector3(-10.0, 1.4, -14.0), d + Vector3(3.0, 3.0, -3.0), "mar_c_corner.png"],
			[d + Vector3(5.0, 1.4, -19.0), d + Vector3(5.0, 2.0, -8.5), "mar_d_south.png"],
			[d + Vector3(5.0, 1.4, 19.0), d + Vector3(5.0, 2.0, 8.5), "mar_e_north.png"],
			[d + Vector3(-5.0, 1.5, 0.0), d + Vector3(1.0, 1.4, 0.0), "mar_f_door.png"]]
	for shot in shots:
		var p2: Vector3 = shot[0] as Vector3
		var t2: Vector3 = shot[1] as Vector3
		var dir2: Vector3 = (t2 - p2)
		var yaw: float = atan2(-dir2.x, -dir2.z)
		var pit: float = atan2(dir2.y, Vector2(dir2.x, dir2.z).length())
		sc.global_position = p2
		sc.rotation = Vector3(pit, yaw, 0.0)
		sc.current = true
		await _frames(6)
		sc.current = true
		await _frames(2)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots6/" + str(shot[2]))
	get_tree().quit()

func _run_shopshot() -> void :

	game_active = true
	player.frozen = true
	player.global_position = Vector3(64, 0.2, -336)
	player.rotation.y = - PI * 0.5 - 0.3
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/shops.png")
	player.global_position = Vector3(66, 0.2, -348)
	player.rotation.y = - PI * 0.5
	await _frames(12)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/shops_close.png")
	get_tree().quit()

var shop_cars: Array = []          # display cars in the showroom: id, name, price, node
var _shop_near: int = -1

var _quality: = "high"
var perfpanel: Node = null
var _look_ui: CanvasLayer

func _apply_quality() -> void :
	if hud != null:
		hud.quality_high = (_quality == "high")
	var high: = _quality == "high"
	get_viewport().msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if high else 0.8
	for n in find_children("*", "DirectionalLight3D", true, false):
		var dl: = n as DirectionalLight3D
		dl.shadow_enabled = high
		dl.directional_shadow_max_distance = 120.0 if high else 60.0
	for w in find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (w as WorldEnvironment).environment
		if e != null:
			e.fog_density = 0.0009 if high else 0.0024
			e.fog_sky_affect = 0.35 if high else 0.55
	if cam != null:
		cam.far = 1600.0 if high else 700.0
	var _lights: = find_children("*", "DirectionalLight3D", true, false)
	print("QUALITY ", _quality, " lights=", _lights.size(), " msaa=", get_viewport().msaa_3d, " scale=", get_viewport().scaling_3d_scale, " camfar=", cam.far if cam != null else -1)
	for _l in _lights:
		print("  light ", _l.name, " shadow=", (_l as DirectionalLight3D).shadow_enabled)

func _toggle_quality() -> void :
	_quality = "low" if _quality == "high" else "high"
	Story.saved["quality"] = _quality
	_apply_quality()
	save_game(false)
	hud.show_text_toast(Locale.t("quality_high" if _quality == "high" else "quality_low"))

func _run_citytest() -> void :

	var counts: Dictionary = city.district_counts
	print("CITYTEST district_counts=", counts)
	var total_blocks: = 0
	for k in counts.keys():
		total_blocks += int(counts[k])
	print("CITYTEST blocks=", total_blocks, " (expect 81)")
	print("CITYTEST plaza_reserved=", city.district_of(5, 1) == "plaza", " park_blocks=", int(counts.get("park", 0)))
	var sigs: Array = city.building_sigs
	var uniq: = {}
	var dups: = []
	for s in sigs:
		var key: = String(s)
		if uniq.has(key):
			dups.append(key)
		uniq[key] = true
	var per_dist: = {}
	for s in sigs:
		var dn: = String(s).split("|")[0]
		per_dist[dn] = int(per_dist.get(dn, 0)) + 1
	print("CITYTEST buildings=", sigs.size(), " unique=", uniq.size(), " dups=", dups)
	print("CITYTEST per_district=", per_dist)
	print("CITYTEST ok=", total_blocks == 81 and dups.is_empty() and int(counts.get("park", 0)) == 4 and city.district_of(5, 1) == "plaza")
	for ch in city.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
			var mi: = ch as MeshInstance3D
			print("MESH ", mi.name, " tris=", mi.mesh.get_faces().size() / 3)
		elif ch is MultiMeshInstance3D:
			var mmi: = ch as MultiMeshInstance3D
			print("MMESH ", mmi.name, " instances=", mmi.multimesh.instance_count, " tris_each=", mmi.multimesh.mesh.get_faces().size() / 3)
	get_tree().quit()

func _cityshot_cam(pos: Vector3, target: Vector3, name: String) -> void :
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 62.0
	add_child(fcam)
	fcam.global_position = pos
	fcam.look_at(target)
	fcam.current = true
	await _frames(24)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/%s.png" % name)
	fcam.queue_free()
	await _frames(2)

func _run_cityshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui: = get_node_or_null("/root/Pad")
	if pad_ui != null:
		pad_ui.visible = false
	await _frames(20)

	await _cityshot_cam(Vector3(600, 780, 950), Vector3(-120, 0, -60), "aerial")

	await _cityshot_cam(Vector3(68, 6, 220), Vector3(128, 45, 128), "downtown")

	await _cityshot_cam(Vector3(300, 4, 250), Vector3(360, 12, 346), "oldtown")

	await _cityshot_cam(Vector3(-60, 5, -195), Vector3(-60, 2, -40), "park")

	await _cityshot_cam(Vector3(-420, 5, -420), Vector3(-240, 7, -360), "commercial")

	await _cityshot_cam(Vector3(-540, 4, 40), Vector3(-680, 2, -60), "river")

	await _cityshot_cam(Vector3(-420, 3, 60), Vector3(-460, 10, 160), "residential")

	hud.visible = true
	map.set_process(true)
	map.visible = true
	player.global_position = Vector3(60, 0.2, -348)
	map.full = true
	map._place()
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/fullmap.png")
	print("CITYSHOT done")
	get_tree().quit()


func _run_sweep() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/sweep")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui: = get_node_or_null("/root/Pad")
	if pad_ui != null:
		pad_ui.visible = false
	await _frames(20)

	var views: = [
		["down_close", Vector3(68, 4, 170), Vector3(128, 30, 128)], 
		["down_mid", Vector3(188, 12, 260), Vector3(128, 50, 128)], 
		["down_far", Vector3(-30, 25, 330), Vector3(120, 55, 100)], 
		["old_close", Vector3(330, 3, 320), Vector3(370, 8, 360)], 
		["old_mid", Vector3(290, 6, 270), Vector3(360, 12, 350)], 
		["old_far", Vector3(230, 18, 200), Vector3(370, 14, 360)], 
		["res_close", Vector3(-440, 3, 120), Vector3(-470, 9, 180)], 
		["res_mid", Vector3(-400, 6, 60), Vector3(-470, 12, 180)], 
		["com_close", Vector3(-330, 3, -390), Vector3(-280, 8, -360)], 
		["com_mid", Vector3(-420, 6, -420), Vector3(-240, 9, -360)], 
		["park_close", Vector3(-60, 3, -120), Vector3(-40, 3, -60)], 
		["river_mid", Vector3(-540, 5, 0), Vector3(-650, 3, -80)], 
		["park_close", Vector3(-364, 1.8, 60), Vector3(-364, 1.0, 160)], 
		["park_close2", Vector3(196, 1.8, -180), Vector3(196, 1.0, -80)], 
	]
	for v in views:
		await _cityshot_cam(v[1], v[2], "../sweep/%s" % v[0])
	print("SWEEP done")
	get_tree().quit()


func _run_pedshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui2: = get_node_or_null("/root/Pad")
	if pad_ui2 != null:
		pad_ui2.visible = false
	await _frames(30)

	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	if life == null:
		print("PEDSHOT no life node")
		get_tree().quit()
		return
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 55.0
	add_child(fcam)

	for shot in ["ped1", "ped2"]:
		var idx: = 0 if shot == "ped1" else 1
		var p: Dictionary = life.peds[idx]
		var px: float
		var pz: float
		if p["axis"] == 0:
			px = p["pos"]
			pz = p["line"]
		else:
			px = p["line"]
			pz = p["pos"]
		fcam.global_position = Vector3(px + 3.0, 1.6, pz + 3.0)
		fcam.look_at(Vector3(px, 1.0, pz))
		fcam.current = true
		await _frames(20)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots5/%s.png" % shot)
	print("PEDSHOT done")
	get_tree().quit()


func _run_trafftest() -> void :
	game_active = true
	Engine.time_scale = 6.0
	player.frozen = true
	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	if life == null:
		print("TRAFFTEST no life node")
		get_tree().quit()
		return
	var start_axes: = []
	for c in life.cars:
		start_axes.append(int(c["axis"]))
	await _frames(60 * 10)
	var turned: = 0
	var min_gap: = 9999.0
	for i in range(life.cars.size()):
		if int(life.cars[i]["axis"]) != start_axes[i]:
			turned += 1

	for i in range(life.cars.size()):
		var a: Dictionary = life.cars[i]
		for j in range(i + 1, life.cars.size()):
			var b: Dictionary = life.cars[j]
			if a["axis"] == b["axis"] and is_equal_approx(float(a["line"]), float(b["line"])) and sign(float(a["lane"])) == sign(float(b["lane"])):
				var gap: float = absf(float(a["pos"]) - float(b["pos"]))
				if gap < min_gap:
					min_gap = gap
	print("TRAFFTEST turned=%d/%d min_same_lane_gap=%.1f" % [turned, life.cars.size(), min_gap])
	get_tree().quit()


func _run_carshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui3: = get_node_or_null("/root/Pad")
	if pad_ui3 != null:
		pad_ui3.visible = false
	await _frames(30)
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 55.0
	add_child(fcam)
	var shot: = 0
	for ch in city.get_children():
		if shot >= 2:
			break
		if ch is MultiMeshInstance3D:
			var mmi: = ch as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			if not String(mmi.multimesh.mesh.resource_path).contains("tevy"):
				continue
			for inst_i in [0, 1]:
				if shot >= 2 or inst_i >= mmi.multimesh.instance_count:
					continue
				var tr: = mmi.multimesh.get_instance_transform(inst_i)
				var cp: = tr.origin
				fcam.global_position = cp + Vector3(4.5, 1.6, 4.5)
				fcam.look_at(cp + Vector3(0, 0.7, 0))
				fcam.current = true
				await _frames(20)
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_png("/tmp/shots5/car%d.png" % shot)
				shot += 1
	print("CARSHOT done shots=", shot)
	get_tree().quit()


func _run_playershot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui4: = get_node_or_null("/root/Pad")
	if pad_ui4 != null:
		pad_ui4.visible = false
	await _frames(30)
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 50.0
	add_child(fcam)
	var pp: = car.global_position
	print("CARDBG pos=", pp, " children=", car.get_child_count())
	for ch in car.get_children():
		var extra: = ""
		if ch is MeshInstance3D:
			extra = " mesh=" + str((ch as MeshInstance3D).mesh != null) + " vis=" + str((ch as MeshInstance3D).visible) + " pos=" + str((ch as MeshInstance3D).position) + " aabb=" + str((ch as MeshInstance3D).get_aabb())
		print("CARDBG ch ", ch.name, " (", ch.get_class(), ")", extra)
	var offs: = [Vector3(3.6, 1.7, -3.8), Vector3(-4.2, 1.3, 0.4)]
	for i in range(offs.size()):
		fcam.global_position = pp + offs[i]
		fcam.look_at(pp + Vector3(0, 0.4, 0))
		fcam.current = true
		await _frames(20)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots5/player%d.png" % i)
	var ap: = player.global_position
	fcam.global_position = ap + Vector3(2.6, 1.6, 2.6)
	fcam.look_at(ap + Vector3(0, 0.95, 0))
	fcam.current = true
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/avatar.png")
	player.set_physics_process(false)
	player.set_process(false)
	for clip in ["Walk", "Jog_Fwd"]:
		if player.ual_ap != null:
			player.ual_ap.play(clip)
			player.ual_ap.speed_scale = 1.0
		await _frames(25)
		fcam.global_position = player.global_position + Vector3(2.4, 1.3, 2.4)
		fcam.look_at(player.global_position + Vector3(0, 0.9, 0))
		fcam.current = true
		await _frames(3)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots5/anim_%s.png" % clip)
	fcam.global_position = pp + Vector3(0.1, 40.0, 0.1)
	fcam.look_at(pp)
	fcam.current = true
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/spawn_top.png")
	print("PLAYERSHOT done")
	get_tree().quit()

func _run_avshot() -> void :


	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	player.frozen = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui3: = get_node_or_null("/root/Pad")
	if pad_ui3 != null:
		pad_ui3.visible = false
	await _frames(30)
	var life: Node3D = null
	for ch in city.get_children():
		if ch.get_script() == LifeScript:
			life = ch
			break
	if life != null and not (life.peds as Array).is_empty():

		var p0: Dictionary = life.peds[0]
		var px0: float = float(p0["pos"]) if int(p0["axis"]) == 0 else float(p0["line"])
		var pz0: float = float(p0["line"]) if int(p0["axis"]) == 0 else float(p0["pos"])
		player.global_position = Vector3(px0 + 3.0, 0.3, pz0 + 3.0)
		print("AVSHOT player moved near ped0 at ", Vector2(px0, pz0), " av_nodes=", life.av_nodes.size())
	await _frames(120)
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 55.0
	add_child(fcam)
	fcam.current = true
	if life == null:
		print("AVSHOT no life node")
	else:
		var shot_n: = 0
		for k in range(life.av_nodes.size()):
			if shot_n >= 4:
				break
			var av: Node3D = life.av_nodes[k]
			var pi: int = int(life.av_assign[k])
			if pi < 0 or not av.visible:
				continue
			var p: Dictionary = life.peds[pi]
			var mdir: = Vector3(float(p["dir"]), 0, 0) if int(p["axis"]) == 0 else Vector3(0, 0, float(p["dir"]))
			var apos: = av.global_position
			print("AVSHOT k=", k, " ped=", pi, " axis=", p["axis"], " dir=", p["dir"], " yaw=", snappedf(av.rotation.y, 0.01), " pos=", apos)


			fcam.global_position = apos + mdir * 3.2 + Vector3(0.7, 1.5, 0.7)
			fcam.look_at(apos + Vector3(0, 1.0, 0))
			await _frames(12)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png("/tmp/shots5/av_front%d.png" % shot_n)
			shot_n += 1
		print("AVSHOT npc shots=", shot_n, " assigns=", life.av_assign)

	car.set_driver(true)
	await _frames(10)
	var cb: = car.global_transform
	fcam.global_position = (cb * Vector3(-2.4, 0.7, 0.5))
	fcam.look_at((cb * Vector3(-0.36, -0.35, 0.12)))
	await _frames(12)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/driver.png")
	fcam.global_position = (cb * Vector3(-0.9, 0.9, -3.4))
	fcam.look_at((cb * Vector3(-0.36, -0.3, 0.3)))
	await _frames(12)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots5/driver_front.png")
	car.set_driver(false)
	print("AVSHOT done")
	get_tree().quit()

func _run_bayshot() -> void:
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var point: = Vector3.ZERO
	var best: float = INF
	for i in range(city.GRID):
		for j in range(city.GRID):
			var center: Vector3 = city.lot_center(i, j)
			# Use actual bay centers where available; use the same shot in the baseline.
			if city.get("parking_bays") == null:
				continue
			var rows: Dictionary = city.parking_bays.get(Vector2i(i,j), {})
			for row in rows.get(2, []):
				var pick: Vector3 = center + Vector3(city.PARK_BAY_X, 0.0, (row.x + row.y) * 0.5)
				var dst: float = pick.distance_squared_to(Vector3(55, 0, -350))
				if dst < best:
					point = pick
					best = dst
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("baypos="):
			var parts = arg.substr(7).split(",")
			point = Vector3(float(parts[0]), 0.0, float(parts[1]))
	print("BAYSHOT point=", point)
	player.global_position = point + Vector3(0, 0.4, -10)
	player.reset_physics_interpolation()
	while not _boot_closed or _warm_cam != null:
		await get_tree().process_frame
	var c: = Camera3D.new()
	add_child(c)
	c.current = true
	c.position = point + Vector3(7.5, 3.4, -11.0)
	c.look_at(point + Vector3(-1.3, 0.8, 1.5))
	for f in range(5):
		await RenderingServer.frame_post_draw
	print("BAYSHOT calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_viewport().get_texture().get_image().save_png("/tmp/city-bays.png")
	get_tree().quit()

func _run_proberoads() -> void :


	await _frames(10)
	var space: = get_world_3d().direct_space_state
	var bad: = 0
	var total_p: = 0
	var showroom_hits: int = 0
	for k in range(10):
		var rx: float = city.road_x(k)
		var t: = -540.0
		while t <= 540.0:
			for p in [Vector3(rx - 4.0, 60.0, t), Vector3(rx + 4.0, 60.0, t), Vector3(t, 60.0, rx - 4.0), Vector3(t, 60.0, rx + 4.0)]:
				total_p += 1
				var q: = PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -120, 0))
				var h: = space.intersect_ray(q)
				if not h.is_empty() and (h["position"] as Vector3).y > 0.4:
					bad += 1
					if showroom.is_ancestor_of(h["collider"]):
						showroom_hits += 1
					if bad <= 40:
						print("PROBEROADS hit at ", p, " y=", snappedf((h["position"] as Vector3).y, 0.01))
			t += 4.0
	print("PROBEROADS done bad=", bad, " of ", total_p, " showroom=", showroom_hits)
	get_tree().quit()

func _run_inputtest() -> void :



	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui: = get_node_or_null("/root/Pad")
	if pad_ui != null:
		pad_ui.visible = false
	await _frames(10)
	var space: = get_world_3d().direct_space_state
	var args3: = OS.get_cmdline_user_args()
	if "probeonly" in args3:
		for dz in range(-10, 11, 2):
			var row: = "z=%d: " % (-60 + dz)
			for dx in range(-14, 15, 2):
				var p: = Vector3(-180 + dx, 60, -60 + dz)
				var qq: = PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -120, 0))
				var hh: = space.intersect_ray(qq)
				row += "%.0f " % ((hh["position"] as Vector3).y if not hh.is_empty() else -99.0)
			print("PROBE ", row)
		var p2: = Vector3(-185, 50, -58)
		var q2: = PhysicsRayQueryParameters3D.create(p2, p2 + Vector3(0, -120, 0))
		var h2: = space.intersect_ray(q2)
		if not h2.is_empty():
			var body: Object = h2["collider"]
			var oid: int = body.shape_find_owner(h2["shape"])
			var cs3: Object = body.shape_owner_get_owner(oid)
			print("PROBE shape pos=", (cs3 as Node3D).global_position, " size=", ((cs3 as CollisionShape3D).shape as BoxShape3D).size)
		get_tree().quit()
		return
	for probe in [Vector3(-180, 50, -60), Vector3(60, 50, -60), Vector3(-300, 50, -250)]:
		var q: = PhysicsRayQueryParameters3D.create(probe, probe + Vector3(0, -100, 0))
		var hit: = space.intersect_ray(q)
		if hit.is_empty():
			print("INPUTTEST probe ", probe, " -> NO GROUND")
		else:
			print("INPUTTEST probe ", probe, " -> y=", snappedf((hit["position"] as Vector3).y, 0.001), " collider=", (hit["collider"] as Object).get_class())
	player.global_position = Vector3(-300.0, 0.3, -250.0)
	player.rotation.y = 0.0
	await _frames(40)
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 50.0
	add_child(fcam)
	fcam.current = true
	var phases: Array = [
		{"name": "idle", "vec": Vector2.ZERO, "frames": 60}, 
		{"name": "walk", "vec": Vector2(0.0, 0.35), "frames": 150}, 
		{"name": "jog", "vec": Vector2(0.0, 1.0), "frames": 150}, 
	]
	for ph in phases:
		if pad_ui != null:
			pad_ui.move_vec = ph["vec"]
		await _frames(int(ph["frames"]))
		var anim: = ""
		var rate: = -1.0
		if player.ual_ap != null:
			anim = player.ual_ap.current_animation
			rate = player.ual_ap.speed_scale
		print("INPUTTEST phase=", ph["name"], " speed=", snappedf(player.speed_now, 0.01), " anim=", anim, " rate=", snappedf(rate, 0.01), " pos=", player.global_position, " frozen=", player.frozen, " dlg=", player.dialog != null and player.dialog.active, " dbg=", player.dbg)
		var basis_y: = player.global_transform.basis
		fcam.global_position = player.global_position + basis_y * Vector3(2.4, 1.5, 2.8)
		fcam.look_at(player.global_position + Vector3(0, 1.0, 0))
		await _frames(3)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots5/input_%s.png" % ph["name"])
	if pad_ui != null:
		pad_ui.move_vec = Vector2.ZERO
	print("INPUTTEST done")
	get_tree().quit()

func _run_looktest() -> void :
	game_active = true
	player.frozen = true
	await _frames(30)
	_look_ui.open()
	_look_ui._cycle("jacket", 1)
	_look_ui._cycle("jacket", 1)
	_look_ui._cycle("hair", 1)
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/look.png")
	print("LOOKTEST saved=", Story.saved.get("look", {}))
	get_tree().quit()

## Fixed scripted drive: same start, same heading, same speed, same duration,
## so a before/after comparison is of the code and not of the route.
## On foot in the street and inside a room, same camera code, so the two framings
## can be compared on frames and on numbers.


func _sweep_targets() -> Array:
	var out: Array = []
	var kit_node: Node = null
	for c in city.get_children():
		if c is Node3D and String(c.name).begins_with("@Node3D") and c.get_child_count() > 0:
			kit_node = c
	if kit_node != null:
		out.append(["kit", [kit_node]])
	var yards: Array = []
	for yid in places.yard_roots.keys():
		yards.append(places.yard_roots[yid])
	if not yards.is_empty():
		out.append(["yards", yards])
	for c2 in city.get_children():
		if String(c2.name) == "Shadows":
			out.append(["shadows", [c2]])
	out.append(["places", [places]])
	return out

func _sweep_probe(shot: String) -> void :
	var targets: Array = _sweep_targets()
	var base: Vector2i = await _draw_pair()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/sweep2/%s_base.png" % shot)
	var line: String = "SWEEP %s draws=%d prims=%d" % [shot, base.x, base.y]
	for t in targets:
		var was: Array = []
		for nd in (t[1] as Array):
			if is_instance_valid(nd):
				was.append([nd, (nd as Node3D).visible])
				(nd as Node3D).visible = false
		var p2: Vector2i = await _draw_pair()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/sweep2/%s_%s.png" % [shot, String(t[0])])
		for pr in was:
			(pr[0] as Node3D).visible = bool(pr[1])
		line += "  %s=%d/%d" % [String(t[0]), base.x - p2.x, base.y - p2.y]
	print(line)

## Multi-camera sweep: the same attribution from six street-level views and two
## from the car, so a node that looks dead from one camera cannot be cut if it
## holds a distant building up from another.

## Look at the water: is there a river, and can a car sit on it?

## How many cars exist, how many can be entered, and how they are spread.

## Walk into the showroom, show the prices, buy the entry car, show the result.
func _run_shoptest() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/shop")
	print("SHOPTEST money=", Story.money, " cars=", shop_cars.size())
	for c in shop_cars:
		print("SHOPTEST  ", c["id"], " ", c["name"], " price=", c["price"], " at=", c["pos"])
	if shop_cars.is_empty():
		print("SHOPTEST no cars")
		get_tree().quit()
		return
	var target: Vector3 = shop_cars[0]["pos"]
	player.in_car = false
	player.global_position = target + Vector3(2.6, 0.6, 2.6)
	player.rotation.y = atan2(-2.6, -2.6)
	cam.set_target(player)
	cam.snap_now()
	for _i in range(30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shop/before_buy.png")
	_shop_tick()
	print("SHOPTEST near=", _shop_near, " money=", Story.money)
	var before: = int(Story.money)
	_buy_car(0)
	await _frames(6)
	print("SHOPTEST after buy money=", Story.money, " spent=", before - int(Story.money), " car_id=", Story.saved.get("car_id", "-"))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shop/after_buy.png")
	car.global_position = Vector3(shop_cars[0]["pos"].x + 14.0, 0.6, shop_cars[0]["pos"].z + 6.0)
	car.rotation.y = PI
	car.linear_velocity = Vector3.ZERO
	player.global_position = car.global_position + Vector3(3.0, 0.0, 3.0)
	cam.set_target(car)
	cam.snap_now()
	for _i2 in range(30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shop/new_car.png")
	print("SHOPTEST done")
	get_tree().quit()

func _run_carstats() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var body: = 0
	for n in find_children("*", "VehicleBody3D", true, false):
		body += 1
	var parked: = 0
	var parked_nodes: = 0
	var traffic: = 0
	var traffic_nodes: = 0
	for n2 in find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n2 as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		if n2.get_parent() != null and String(n2.get_parent().name).begins_with("ParkedColliders"):
			parked += mm.visible_instance_count
			parked_nodes += 1
		else:
			traffic += mm.visible_instance_count
			traffic_nodes += 1
	print("CARSTATS enterable_vehicle_bodies=", body, " parked_instances=", parked, " parked_nodes=", parked_nodes, " multimesh_instances=", traffic, " multimesh_nodes=", traffic_nodes)
	var life_n: Node = null
	for cc in city.get_children():
		if cc is Node3D and cc.get_script() != null and String(cc.get_script().resource_path).ends_with("life.gd"):
			life_n = cc
	if life_n != null:
		print("CARSTATS traffic_cars=", life_n.cars.size(), " peds=", life_n.peds.size())
		var by_line: = {}
		for c in life_n.cars:
			var k: String = ("x" if int(c["axis"]) == 0 else "z") + str(snappedf(float(c["line"]), 1.0))
			by_line[k] = int(by_line.get(k, 0)) + 1
		var keys: Array = by_line.keys()
		keys.sort()
		print("CARSTATS lines_used=", keys.size(), " -> ", str(keys))
	for n3 in find_children("*", "VehicleBody3D", true, false):
		print("CARSTATS body name=", n3.name, " parent=", n3.get_parent().name if n3.get_parent() != null else "-", " pos=", (n3 as Node3D).global_position)
	var mm_list: Array = []
	for n4 in find_children("*", "MultiMeshInstance3D", true, false):
		var mm4: MultiMesh = (n4 as MultiMeshInstance3D).multimesh
		if mm4 == null:
			continue
		mm_list.append([mm4.visible_instance_count, String(n4.name), String(n4.get_parent().name) if n4.get_parent() != null else "-"])
	mm_list.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	for i in range(mini(8, mm_list.size())):
		print("CARSTATS mm ", mm_list[i][0], " name=", mm_list[i][1], " parent=", mm_list[i][2])
	print("CARSTATS done")
	get_tree().quit()

func _run_riverview() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/river")
	var top: = Camera3D.new()
	top.fov = 70.0
	top.far = 4000.0
	add_child(top)
	top.global_position = Vector3(-120.0, 900.0, 0.0)
	top.look_at(Vector3(-120.0, 0.0, 0.0), Vector3.UP)
	top.current = true
	for _i in range(8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/river/top.png")
	print("RIVER top saved, half=", city.half, " river_w=", city.RIVER_W)
	top.queue_free()
	# stand on the west street and look at where the water used to be
	var w: = Camera3D.new()
	w.fov = 70.0
	w.far = 2000.0
	add_child(w)
	w.global_position = Vector3(city.road_x(0) + 40.0, 3.2, -70.0)
	w.look_at(Vector3(city.road_x(0) - 30.0, 10.0, 10.0), Vector3.UP)
	w.current = true
	for _iw in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/river/west_edge.png")
	w.queue_free()
	var w2: = Camera3D.new()
	w2.fov = 70.0
	w2.far = 2000.0
	add_child(w2)
	w2.global_position = Vector3(city.road_x(4), 6.0, -120.0)
	w2.look_at(Vector3(city.road_x(0) - 60.0, 12.0, 40.0), Vector3.UP)
	w2.current = true
	for _iw2 in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/river/west_skyline.png")
	w2.queue_free()
	# drive the car to the middle of the river and look at it
	player.in_car = true
	car.global_position = Vector3(-625.0, 1.0, 0.0)
	car.rotation.y = PI * 0.5
	car.linear_velocity = Vector3.ZERO
	cam.set_target(car)
	cam.snap_now()
	for _i2 in range(40):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/river/car_on_water.png")
	print("RIVER car y=", snappedf(car.global_position.y, 0.01), " at=", car.global_position, " speed=", snappedf(car.speed_kmh, 0.1))
	print("RIVERV done")
	get_tree().quit()

func _run_drawsweep() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/sweep2")
	var free_cam: = Camera3D.new()
	free_cam.fov = 70.0
	free_cam.far = 900.0
	add_child(free_cam)
	free_cam.current = true
	var views: = [
		["a_down_close", Vector3(68, 3.0, 170), Vector3(128, 12, 128)],
		["b_old_close", Vector3(330, 2.6, 320), Vector3(370, 8, 360)],
		["c_res_close", Vector3(-440, 2.6, 120), Vector3(-470, 9, 180)],
		["d_com_close", Vector3(-330, 2.6, -390), Vector3(-280, 8, -360)],
		["e_park", Vector3(-364, 1.9, 60), Vector3(-364, 1.0, 160)],
		["f_avenue", Vector3(196, 1.9, -180), Vector3(196, 1.0, -80)],
	]
	for v in views:
		free_cam.global_position = v[1]
		free_cam.look_at(v[2], Vector3.UP)
		for _i in range(20):
			await get_tree().process_frame
		await _sweep_probe(String(v[0]))
	# close up on a car so the blob shadow under it is large on screen: this is
	# where a 12-segment rim would show if it is going to show anywhere
	player.in_car = false
	player.global_position = city.spawn_point() + Vector3(2.0, 0.2, 6.0)
	var feet: Vector3 = player.global_position
	free_cam.global_position = feet + Vector3(2.6, 2.0, 2.6)
	free_cam.look_at(feet, Vector3.UP)
	for _i4 in range(25):
		await get_tree().process_frame
	await _sweep_probe("i_car_closeup")
	free_cam.queue_free()
	# two frames from the car, because pop-in while driving is what costs us a build
	var sp: Vector3 = city.spawn_point()
	player.in_car = true
	car.global_position = Vector3(city.road_x(5), 1.2, sp.z + 200.0)
	car.rotation.y = 0.0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	cam.set_target(car)
	cam.snap_now()
	for _i2 in range(25):
		await get_tree().process_frame
	await _sweep_probe("g_drive_far")
	car.global_position = Vector3(city.road_x(5), 1.2, sp.z - 40.0)
	car.rotation.y = PI
	cam.snap_now()
	for _i3 in range(25):
		await get_tree().process_frame
	await _sweep_probe("h_drive_back")
	print("DRAWSWEEP done")
	get_tree().quit()

func _draw_pair() -> Vector2i:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return Vector2i(
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))

## Which system owns the street's draw calls and primitives: park the camera
## where the on-foot street frame is taken, then hide one system at a time and
## read what the renderer stops submitting.
func _run_mapsave() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var mt: = 0
	while not _boot_closed and mt < 900:
		mt += 1
		await get_tree().process_frame
	var img: = Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	city.paint_map(img, 1024)
	img.save_png("/tmp/mapbake.png")
	print("MAPSAVE saved")
	get_tree().quit()

## Eye-level street frames in a commercial block: one looking along the pavement,
## one facing the wall from six metres. This is the frame shopfront work is judged
## on; nothing about street level should be changed without it.
func _run_streetshot() -> void :
	get_window().size = Vector2i(1600, 720)
	get_window().content_scale_size = Vector2i(1600, 720)
	_quality = "low"
	_apply_quality()
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var st: = 0
	while not _boot_closed and st < 900:
		st += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/street")
	var cen: = Vector3.ZERO
	var found: = false
	# pick the block by district from the lot grid, not by LOD group name: the
	# group names do not tell you what the buildings on that block look like
	for i in range(0, 9):
		for j in range(0, 9):
			if city.district_of(i, j) == "com" and not city.is_reserved_lot(i, j):
				cen = city.lot_center(i, j)
				if cen.length() > 60.0:
					found = true
					break
		if found:
			break
	if not found:
		print("STREET no commercial block found")
		get_tree().quit()
		return
	print("STREET block=", cen)
	var cam3: = Camera3D.new()
	cam3.fov = 64.0
	cam3.far = 700.0
	add_child(cam3)
	cam3.current = true
	# stand in the road outside the block, not inside it: BLOCK is 104 m and the
	# road is 16 m, so the pavement edge is 52 + 8 = 60 m out from the centre
	var kerb: = cen + Vector3(0.0, 1.6, 60.0)
	# the traffic and the pedestrians live around the player, not around the
	# camera, so put the player on the kerb too or the street reads empty
	player.global_position = Vector3(kerb.x, 0.25, kerb.z)
	cam.set_target(player)
	cam.snap_now()
	# the detailed version of each block is built on a worker thread after the
	# player gets near; a frame taken before that shows the coarse stand-in and
	# not the shopfront at all. Wait until several blocks are actually on.
	var kit_wait: = 0
	while kit_wait < 70:
		kit_wait += 1
		await get_tree().process_frame
		if city.lod_shown.values().count(true) >= 5:
			break
	print("STREET kit_groups_on=", city.lod_shown.values().count(true), " waited=", kit_wait)
	await _frames(20)
	var views: = [
		["along", kerb + Vector3( - 24.0, 0.0, 0.0), kerb + Vector3(30.0, 0.0, 0.0)],
		["facing", kerb + Vector3(0.0, 0.0, 6.0), cen + Vector3(0.0, 3.5, 0.0)],
	]
	for v in views:
		cam3.global_position = v[1]
		cam3.look_at(v[2], Vector3.UP)
		await _frames(10)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/street/%s.png" % String(v[0]))
		print("STREET ", v[0], " calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	get_tree().quit()

func _run_loddist() -> void :
	get_window().size = Vector2i(1280, 720)
	get_window().content_scale_size = Vector2i(1280, 720)
	_quality = "low"
	_apply_quality()
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var lt: = 0
	while not _boot_closed and lt < 900:
		lt += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/loddist")
	var grp: = ""
	var cen: = Vector3.ZERO
	for g in city.lod_centres.keys():
		cen = city.lod_centres[g]
		if cen.length() > 60.0:
			grp = String(g)
			break
	print("LODDIST grp=", grp, " centre=", cen)
	var cam2: = Camera3D.new()
	cam2.fov = 62.0
	cam2.far = 800.0
	add_child(cam2)
	cam2.current = true
	for step in [["near", 74.0], ["mass", 84.0]]:
		var d: = float(step[1])
		player.global_position = cen + Vector3(0.0, 0.25, d)
		cam2.global_position = cen + Vector3(0.0, 1.75, d)
		cam2.look_at(Vector3(cen.x, cen.y + 9.0, cen.z), Vector3.UP)
		var guard: = 0
		var want: bool = d < 80.0
		while guard < 600:
			guard += 1
			await get_tree().process_frame
			if bool(city.lod_shown.get(grp, false)) == want and guard > 8:
				break
		await _frames(6)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/loddist/%s.png" % String(step[0]))
		print("LODDIST ", step[0], " d=", d, " kit_shown=", city.lod_shown.get(grp, false), " calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	# which version is actually on screen: hide each candidate in turn
	var kn: Node3D = city.lod_kit.get(grp, null)
	if kn != null:
		kn.visible = false
		await _frames(8)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/loddist/nokit.png")
		print("LODDIST nokit prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		kn.visible = true
	var cn2: Node3D = city.lod_coarse.get(grp, null)
	var gn2: Node3D = city.lod_groups.get(grp, null)
	if cn2 != null:
		cn2.visible = false
	if gn2 != null:
		gn2.visible = false
	await _frames(8)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/loddist/nocoarse.png")
	print("LODDIST nocoarse prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	get_tree().quit()

func _run_hitchprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var hp_t: = 0
	while not _boot_closed and hp_t < 900:
		hp_t += 1
		await get_tree().process_frame
	for _hp_i in range(30):
		await get_tree().process_frame
	print("HITCH nodes=", get_tree().get_node_count(), " city_children=", city.get_child_count())
	for i in range(5):
		var t0: = Time.get_ticks_usec()
		city.visible = false
		var t1: = Time.get_ticks_usec()
		await _frames(2)
		var t2: = Time.get_ticks_usec()
		city.visible = true
		var t3: = Time.get_ticks_usec()
		await _frames(2)
		print("HITCH off_us=", t1 - t0, " settle_us=", t2 - t1, " on_us=", t3 - t2)
	get_tree().quit()

func _run_drawattrib() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var spawn: Vector3 = city.spawn_point()
	player.in_car = false
	player.global_position = spawn + Vector3(2.0, 0.2, 6.0)
	player.rotation.y = 0.0
	cam.set_target(player)
	cam.snap_now()
	for _i in range(30):
		await get_tree().process_frame
	var base: Vector2i = await _draw_pair()
	print("DRAWATTRIB base draws=", base.x, " prims=", base.y)
	var targets: Array = []
	for c in get_children():
		if c is Node3D and c != cam and c != player:
			var sp: String = ""
			if c.get_script() != null:
				sp = String((c.get_script() as Script).resource_path).get_file()
			targets.append(["main/" + String(c.name) + "[" + sp + "] kids=" + str(c.get_child_count()), c])
	if city != null:
		var groups: Dictionary = {}
		for c3 in city.get_children():
			if not (c3 is Node3D):
				continue
			var nm: String = String(c3.name)
			var pre: String = nm
			while pre.length() > 0 and pre[pre.length() - 1].is_valid_int():
				pre = pre.substr(0, pre.length() - 1)
			if not groups.has(pre):
				groups[pre] = []
			(groups[pre] as Array).append(c3)
		for k in groups.keys():
			targets.append(["city:" + String(k) + " n=" + str((groups[k] as Array).size()), groups[k]])
	for t in targets:
		var was_list: Array = []
		var ok: = true
		if t[1] is Array:
			for nd0 in (t[1] as Array):
				if is_instance_valid(nd0):
					was_list.append([nd0, (nd0 as Node3D).visible])
					(nd0 as Node3D).visible = false
		else:
			var nd: Node3D = t[1]
			if not is_instance_valid(nd):
				ok = false
			else:
				was_list.append([nd, nd.visible])
				nd.visible = false
		if not ok:
			continue
		var p2: Vector2i = await _draw_pair()
		for pair in was_list:
			(pair[0] as Node3D).visible = bool(pair[1])
		print("DRAWATTRIB ", t[0], " draws=", base.x - p2.x, " prims=", base.y - p2.y)
	DirAccess.make_dir_recursive_absolute("/tmp/drawattrib")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/drawattrib/base.png")
	if places != null:
		places.visible = false
		var p3: Vector2i = await _draw_pair()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/drawattrib/noplaces.png")
		places.visible = true
		print("DRAWATTRIB places_hidden draws=", base.x - p3.x, " prims=", base.y - p3.y)
	# same test for the other big systems: hide, sample, save a frame, restore
	var tests: Array = []
	var kit_node: Node = null
	var det: Array = []
	var mm: Array = []
	var paint: Array = []
	for c4 in city.get_children():
		if not (c4 is Node3D):
			continue
		var nm4: String = String(c4.name)
		if nm4 == "Shadows":
			tests.append(["shadows", [c4]])
		elif c4 is MultiMeshInstance3D:
			mm.append(c4)
		elif nm4.begins_with("M_detail_"):
			det.append(c4)
		elif nm4.begins_with("M_paint_"):
			paint.append(c4)
		elif nm4.begins_with("@Node3D") and c4.get_child_count() > 0:
			kit_node = c4
	if kit_node != null:
		tests.append(["kit", [kit_node]])
	tests.append(["detail", det])
	tests.append(["multimesh", mm])
	tests.append(["paint", paint])
	var idx: = 0
	for t2 in tests:
		var was2: Array = []
		for nd2 in (t2[1] as Array):
			if is_instance_valid(nd2):
				was2.append([nd2, (nd2 as Node3D).visible])
				(nd2 as Node3D).visible = false
		var p4: Vector2i = await _draw_pair()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/drawattrib/hide_%d_%s.png" % [idx, String(t2[0])])
		for pr in was2:
			(pr[0] as Node3D).visible = bool(pr[1])
		print("DRAWATTRIB HIDE ", t2[0], " nodes=", was2.size(), " draws=", base.x - p4.x, " prims=", base.y - p4.y)
		idx += 1
	var back: Vector2i = await _draw_pair()
	print("DRAWATTRIB restored draws=", back.x, " prims=", back.y)
	get_tree().quit()

func _run_footcam() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/footcam")
	var spawn: Vector3 = city.spawn_point()
	player.in_car = false
	player.global_position = spawn + Vector3(2.0, 0.2, 6.0)
	player.rotation.y = 0.0
	cam.set_target(player)
	cam.snap_now()
	for _i in range(20):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/footcam/street.png")
	var d: float = cam.global_position.distance_to(player.global_position + Vector3.UP * 1.3)
	print("FOOTCAM street dist=", snappedf(d, 0.01), " follow=", cam.follow_dist, " height=", cam.follow_height, " fov=", snappedf(cam.fov, 0.1), " interior=", cam.interior, " is_foot=", cam.is_foot)
	places.enter_instant("apartment")
	for _i2 in range(20):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/footcam/room.png")
	var d2: float = cam.global_position.distance_to(player.global_position + Vector3.UP * 1.3)
	print("FOOTCAM room dist=", snappedf(d2, 0.01), " follow=", cam.follow_dist, " height=", cam.follow_height, " fov=", snappedf(cam.fov, 0.1), " interior=", cam.interior, " is_foot=", cam.is_foot)
	# now walk back out of the room and look at the framing again: if the interior
	# clamp survives the exit, the camera stays behind and he becomes a speck
	var leave: Dictionary = {}
	for dd in places.doors:
		if String(dd["place"]) == "apartment" and bool(dd["inside"]):
			leave = dd
	if not leave.is_empty():
		places.use_door(leave)
		for _i3 in range(40):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/footcam/street_after_exit.png")
		var d3: float = cam.global_position.distance_to(player.global_position + Vector3.UP * 1.3)
		print("FOOTCAM after_exit dist=", snappedf(d3, 0.01), " follow=", cam.follow_dist, " height=", cam.follow_height, " fov=", snappedf(cam.fov, 0.1), " interior=", cam.interior, " place=", places.current)
	print("FOOTCAM done")
	get_tree().quit()

func _run_driveprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 600:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/drivesh")
	player.in_car = true
	car.player = player
	var start: Vector3 = city.spawn_point()
	car.global_position = start
	car.rotation_degrees = Vector3(0, 0, 0)
	car.speed_kmh = 0.0
	player.global_position = start
	cam.snap_now()
	await _frames(10)
	var frames: Array = []
	var shots: Array = [20, 60, 100]
	var t0: = Time.get_ticks_msec()
	var next_shot: = 0
	var max_frames: = 120
	var travelled: = 0.0
	while true:
		car.speed_kmh = 40.0
		await get_tree().process_frame
		travelled += 5.0
		var np: Vector3 = start + Vector3(0, 0, travelled)
		car.global_position = np
		player.global_position = np
		cam.snap_now()
		var el: = float(Time.get_ticks_msec() - t0) / 1000.0
		frames.append(get_process_delta_time() * 1000.0)
		if next_shot < shots.size() and frames.size() >= int(shots[next_shot]):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/drivesh/t%d.png" % next_shot)
			next_shot += 1
		if frames.size() >= max_frames:
			break
	var worst: = 0.0
	var over: = 0
	for f in frames:
		worst = maxf(worst, float(f))
		if float(f) > 100.0:
			over += 1
	print("DRIVE frames=", frames.size(), " dur_ms=", Time.get_ticks_msec() - t0, " worst_frame_ms=", snappedf(worst, 0.01), " over_100ms=", over, " avg_frame_ms=", snappedf(float(frames.reduce(func(a, b): return float(a) + float(b), 0.0)) / float(frames.size()), 0.01), " end_pos=", car.global_position, " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("DRIVE done")
	var grps: Array = city.lod_specs.keys()
	grps.sort()
	var take: Array = grps.slice(0, mini(6, grps.size()))
	var specs_total: = 0
	for g in take:
		specs_total += (city.lod_specs[g] as Array).size()
		city._kit_request(g)
	var kframes: Array = []
	var kguard: = 0
	while (not city.lod_queue.is_empty() or not city._kit_tasks.is_empty()) and kguard < 4000:
		await get_tree().process_frame
		kframes.append(get_process_delta_time() * 1000.0)
		kguard += 1
	var kworst: = 0.0
	var kover: = 0
	for f in kframes:
		kworst = maxf(kworst, float(f))
		if float(f) > 100.0:
			kover += 1
	print("KITPUMPMAINMAX us=", city.kit_pump_us_max)
	print("KITPUMP groups=", take.size(), " specs=", specs_total, " frames=", kframes.size(), " worst_frame_ms=", snappedf(kworst, 0.01), " over_100ms=", kover, " avg_frame_ms=", snappedf(float(kframes.reduce(func(a, b): return float(a) + float(b), 0.0)) / maxf(1.0, float(kframes.size())), 0.01))
	get_tree().quit()

func _run_stallprobe() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard0: = 0
	while not _boot_closed and guard0 < 600:
		guard0 += 1
		await get_tree().process_frame
	await _frames(20)
	var lf: Node = null
	for cc in city.get_children():
		if cc is Node3D and cc.get_script() == preload("res://scripts/life.gd"):
			lf = cc
	print("STALL boot_ms=", Time.get_ticks_msec() - t_boot0, " counts peds=", lf.peds.size() if lf != null else -1, " cars=", lf.cars.size() if lf != null else -1, " blob_dyn=", Blob.dyn.size(), " blob_static=", Blob.statics.size(), " places=", places.places.size(), " nodes=", get_tree().get_node_count())
	# 120 frames of steady play: script cost and frame pacing
	var tp_sum: = 0.0
	var tp_max: = 0.0
	var dt_max: = 0.0
	for _i in range(30):
		await get_tree().process_frame
		var tp: float = Performance.get_monitor(Performance.TIME_PROCESS)
		tp_sum += tp
		tp_max = maxf(tp_max, tp)
		dt_max = maxf(dt_max, get_process_delta_time())
	print("STALL idle avg_process_ms=", snappedf(tp_sum / 30.0 * 1000.0, 0.01), " max_process_ms=", snappedf(tp_max * 1000.0, 0.01), " worst_frame_ms=", snappedf(dt_max * 1000.0, 0.01), " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " vram_mb=", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1), " tex_mb=", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1))
	var cam0: = get_viewport().get_camera_3d()
	var cp: Vector3 = cam0.global_position if cam0 != null else Vector3.ZERO
	var thr: Array = [200.0, 300.0, 400.0, 600.0]
	var sums: Array = [0, 0, 0, 0]
	var total_tris: = 0
	for mn in find_children("*", "MeshInstance3D", true, false):
		var mi: = mn as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var faces: = mi.mesh.get_faces()
		var tri: = int(faces.size() / 3)
		total_tris += tri
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var near: float = ab.position.distance_to(cp)
		for k in range(thr.size()):
			if near > float(thr[k]):
				sums[k] += tri
	get_viewport().get_texture().get_image().save_png("/tmp/stall_view.png")
	print("STALL dist visible_tris=", total_tris, " beyond200=", sums[0], " beyond300=", sums[1], " beyond400=", sums[2], " beyond600=", sums[3], " cam=", cp)
	for fv in [700.0, 400.0, 300.0, 200.0, 120.0]:
		if cam0 != null:
			cam0.far = fv
		for _ff in range(8):
			await get_tree().process_frame
		var ft: = 0.0
		for _ff2 in range(10):
			await get_tree().process_frame
			ft = maxf(ft, get_process_delta_time())
		print("STALL far=", int(fv), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " worst_frame_ms=", snappedf(ft * 1000.0, 0.01))
		if cam0 != null:
			cam0.far = 700.0
	var tv0: = Time.get_ticks_usec()
	city.visible = false
	var tv1: = Time.get_ticks_usec()
	await get_tree().process_frame
	var tv2: = Time.get_ticks_usec()
	city.visible = true
	var tv3: = Time.get_ticks_usec()
	print("STALL toggle city_hide_us=", tv1 - tv0, " next_frame_us=", tv2 - tv1, " show_us=", tv3 - tv2, " city_children=", city.get_child_count())
	DirAccess.make_dir_recursive_absolute("/tmp/stallsh")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/stallsh/spawn.png")
	# same measurement while the car drives: this is the state he plays in
	player.in_car = true
	car.player = player
	car.speed_kmh = 0.0
	for _i2 in range(30):
		car.speed_kmh = 30.0
		await get_tree().process_frame
	var tp2: = 0.0
	var tp2m: = 0.0
	var dt2m: = 0.0
	for _i3 in range(60):
		car.speed_kmh = 30.0
		await get_tree().process_frame
		var tp3: float = Performance.get_monitor(Performance.TIME_PROCESS)
		tp2 += tp3
		tp2m = maxf(tp2m, tp3)
		dt2m = maxf(dt2m, get_process_delta_time())
	print("STALL drive avg_process_ms=", snappedf(tp2 / 60.0 * 1000.0, 0.01), " max_process_ms=", snappedf(tp2m * 1000.0, 0.01), " worst_frame_ms=", snappedf(dt2m * 1000.0, 0.01), " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " pos=", player.global_position)
	# every room: entry cost and the worst frame while the room comes on screen
	player.in_car = false
	car.player = null
	for id in places.places.keys():
		var enter: Dictionary = {}
		var leave: Dictionary = {}
		for d in places.doors:
			if d["place"] != id:
				continue
			if d["inside"]:
				leave = d
			else:
				enter = d
		if enter.is_empty() or leave.is_empty():
			continue
		player.global_position = leave["dest"]
		player.velocity = Vector3.ZERO
		cam.snap_now()
		await _frames(6)
		var t_enter: = Time.get_ticks_usec()
		var worst: = 0.0
		places.use_door(enter)
		for _f in range(10):
			await get_tree().process_frame
			worst = maxf(worst, get_process_delta_time())
		var entry_ms: = (Time.get_ticks_usec() - t_enter) / 1000.0
		print("STALL room ", id, " entry_ms=", snappedf(entry_ms, 0.1), " worst_frame_ms=", snappedf(worst * 1000.0, 0.01), " inside=", places.current == id, " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " nodes=", get_tree().get_node_count())
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/stallsh/room-%s.png" % id)
		var leave_door: Dictionary = leave
		places.use_door(leave_door)
		await _frames(10)
	print("STALL done")
	get_tree().quit()

func _hide_ui_for_shot() -> void :
	for cn in find_children("*", "CanvasLayer", true, false):
		var cl: = cn as CanvasLayer
		cl.set_process(false)
		cl.visible = false
	var pad: Node = get_node_or_null("/root/Pad")
	if pad != null:
		(pad as CanvasLayer).set_process(false)
		(pad as CanvasLayer).visible = false


func _install_framesplit() -> void :
	if get_node_or_null("/root/FrameSplit") != null:
		return
	var fs: Node = preload("res://scripts/framesplit.gd").new()
	fs.name = "FrameSplit"
	add_child(fs)

func _open_perfpanel() -> void :
	if perfpanel == null:
		perfpanel = preload("res://scripts/perfpanel.gd").new()
		perfpanel.main = self
		add_child(perfpanel)
	perfpanel.open()

func _run_carpop() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	var t: = 0
	while _life_node() == null and t < 120:
		t += 1
		await _frames(1)
	print("CARTEST boot_frames=", t, " life=", _life_node() != null)
	if hud != null:
		hud.visible = false
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	await _frames(4)
	var life: Node = _life_node()
	if life == null:
		print("CARTEST no life node")
		get_tree().quit()
		return
	var cars: Array = life.cars
	if cars.is_empty():
		print("CARTEST no cars")
		get_tree().quit()
		return
	var ci: int = 0
	var c: Dictionary = cars[ci]
	c["speed"] = 0.0
	c["axis"] = 0
	c["line"] = - 300.0
	c["lane"] = 0.0
	c["dir"] = 1.0
	var mc: Camera3D = Camera3D.new()
	mc.fov = 45.0
	mc.far = 500.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 455.0 + 40.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	print("CARTEST model=", String(c["model"]), " hyst=", float(life.get("_car_hyst")))
	for d in [39.9, 40.1]:
		c["vis"] = false
		c["pos"] = - 455.0 + float(d)
		await _frames(3)
		print("CARTEST d=", d, " near=", bool(c.get("vis", false)), " far_flag=", bool(c.get("far", false)))
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots6/car_%s.png" % String(str(d)).replace(".", "_"))
	print("CARTEST done")
	get_tree().quit()

func _run_carab() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		if t % 200 == 0:
			print("CARAB boot_wait=", t)
		await _frames(1)
	print("CARAB boot_frames=", t, " closed=", _boot_closed)
	await _frames(3)
	var life: Node = _life_node()
	if life == null:
		print("CARAB no life")
		get_tree().quit()
		return
	if hud != null:
		hud.visible = false
	player.frozen = true
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	life.set_process(false)
	var near_mesh: Mesh = ((life.get("_car_mm") as Dictionary)["family-sedan"] as MultiMesh).mesh
	var far_mm: MultiMesh = life.get("far_mm") as MultiMesh
	var far_mesh: Mesh = far_mm.mesh
	var gy: float = float(((life.get("_car_mm") as Dictionary)["family-sedan"] as MultiMesh).get_meta("ground_y"))
	var col: Color = life.call("_far_colour", "family-sedan")
	life.visible = false
	var nm: = MultiMesh.new()
	nm.transform_format = MultiMesh.TRANSFORM_3D
	nm.mesh = near_mesh
	nm.instance_count = 1
	var nmi: = MultiMeshInstance3D.new()
	nmi.multimesh = nm
	nmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nmi)
	var fm: = MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.mesh = far_mesh
	fm.instance_count = 1
	fm.set_instance_color(0, col)
	var fmat: = StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.85
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fmi: = MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.material_override = fmat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fmi)
	var mc: = Camera3D.new()
	mc.fov = 45.0
	mc.far = 500.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 455.0 + 40.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var b: = Basis(Vector3.UP, PI * 0.5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	await _shot("/tmp/shots6", "ab_bg")
	nm.set_instance_transform(0, Transform3D(b, Vector3( - 455.0 + 39.9, gy, - 300.0)))
	fm.set_instance_transform(0, Transform3D(Basis(), Vector3.ZERO))
	await _shot("/tmp/shots6", "ab_near399")
	print("CARAB near399 tris=", near_mesh.get_faces().size() / 3, " aabb=", near_mesh.get_aabb())
	fm.set_instance_transform(0, Transform3D(b, Vector3( - 455.0 + 40.1, 0.02, - 300.0)))
	nm.set_instance_transform(0, Transform3D(Basis(), Vector3.ZERO))
	await _shot("/tmp/shots6", "ab_far401")
	print("CARAB far401 tris=", far_mesh.get_faces().size() / 3, " aabb=", far_mesh.get_aabb(), " colour=", col)
	print("CARAB done")
	get_tree().quit()

func _run_carcol() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	var life: Node = _life_node()
	if life == null:
		print("CARCOL no life")
		get_tree().quit()
		return
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	life.set_process(false)
	life.visible = false
	var cms: Dictionary = life.get("_car_mm")
	var far_mm: MultiMesh = life.get("far_mm") as MultiMesh
	var nm: = MultiMesh.new()
	nm.transform_format = MultiMesh.TRANSFORM_3D
	nm.instance_count = 1
	var nmi: = MultiMeshInstance3D.new()
	nmi.multimesh = nm
	nmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nmi)
	var fm: = MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.mesh = far_mm.mesh
	fm.instance_count = 1
	fm.set_instance_color(0, Color(1, 1, 1))
	var fmat: = StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.85
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fmi: = MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.material_override = fmat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fmi)
	var mc: = Camera3D.new()
	mc.fov = 45.0
	mc.far = 500.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 455.0 + 40.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var b: = Basis(Vector3.UP, PI * 0.5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	nm.set_instance_transform(0, Transform3D(Basis(), Vector3.ZERO))
	fm.set_instance_transform(0, Transform3D(Basis(), Vector3.ZERO))
	await _shot("/tmp/shots6", "col_bg")
	for m in cms.keys():
		var mm: MultiMesh = cms[m]
		var gy: float = float(mm.get_meta("ground_y"))
		nm.mesh = mm.mesh
		nm.set_instance_transform(0, Transform3D(b, Vector3( - 455.0 + 30.0, gy, - 300.0)))
		await _shot("/tmp/shots6", "col_near_" + String(m))
		nm.set_instance_transform(0, Transform3D(Basis(), Vector3.ZERO))
	fm.set_instance_transform(0, Transform3D(b, Vector3( - 455.0 + 30.0, 0.02, - 300.0)))
	await _shot("/tmp/shots6", "col_far_white")
	print("CARCOL done models=", cms.keys())
	get_tree().quit()

func _run_carsweep() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	var life: Node = _life_node()
	if life == null:
		print("CARSWEEP no life")
		get_tree().quit()
		return
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	life.set_process(false)
	life.visible = false
	var far_mm: MultiMesh = life.get("far_mm") as MultiMesh
	var fm: = MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.mesh = far_mm.mesh
	fm.instance_count = 1
	var fmat: = StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.85
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fmi: = MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.material_override = fmat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fmi)
	var mc: = Camera3D.new()
	mc.fov = 45.0
	mc.far = 500.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 455.0 + 40.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var b: = Basis(Vector3.UP, PI * 0.5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	fm.set_instance_transform(0, Transform3D(b, Vector3( - 455.0 + 40.1, 0.02, - 300.0)))
	for v in [0.04, 0.08, 0.12, 0.16, 0.20, 0.25, 0.32, 0.45, 0.65, 0.90]:
		fm.set_instance_color(0, Color(v, v, v))
		await _shot("/tmp/shots6", "col_s_" + String(str(v)).replace(".", "_"))
	print("CARSWEEP done")
	get_tree().quit()

func _run_carseq() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	var life: Node = _life_node()
	if life == null:
		print("CARSEQ no life")
		get_tree().quit()
		return
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var cars: Array = life.cars
	if cars.is_empty():
		print("CARSEQ no cars")
		get_tree().quit()
		return
	# pick a car with room to drive, then stand the camera 40 m behind it on its own
	# lane, so the handover happens in the running game and not in a posed frame
	var pick: int = 0
	var c0: Dictionary = cars[0]
	var axis: int = int(c0["axis"])
	var dirn: float = float(c0["dir"])
	var lane: float = float(c0["line"]) + float(c0["lane"])
	var start: float = float(c0["pos"])
	c0["speed"] = 8.0
	var cp: Vector3
	var tg: Vector3
	if axis == 0:
		cp = Vector3(start - 34.0 * dirn, 2.2, lane)
		tg = Vector3(start, 1.0, lane)
	else:
		cp = Vector3(lane, 2.2, start - 34.0 * dirn)
		tg = Vector3(lane, 1.0, start)
	# the LOD test is measured from the player, not from the camera, so the player
	# has to stand where the camera does or every car reads as far
	player.global_position = Vector3(cp.x, 0.3, cp.z)
	var mc: = Camera3D.new()
	mc.fov = 45.0
	mc.far = 500.0
	add_child(mc)
	mc.look_at_from_position(cp, tg, Vector3.UP)
	mc.current = true
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	print("CARSEQ car model=", String(c0["model"]), " axis=", axis, " dir=", dirn, " cam=", cp)
	var marks: = [38.5, 40.1, 42.5]
	var mi: = 0
	var f: = 0
	while f < 200 and mi < marks.size():
		f += 1
		await _frames(1)
		var c: Dictionary = cars[pick]
		var d: float
		if axis == 0:
			d = absf(float(c["pos"]) - cp.x)
		else:
			d = absf(float(c["pos"]) - cp.z)
		if d >= float(marks[mi]):
			print("CARSEQ mark=", marks[mi], " d=", snappedf(d, 0.01), " near=", bool(c.get("vis", false)), " frame=", f)
			await _shot("/tmp/shots6", "seq_" + str(mi))
			mi += 1
	print("CARSEQ done frames=", f)
	get_tree().quit()

func _run_prebreak() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 62.0
	mc.far = 900.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 415.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var life: Node = _life_node()
	var sh: Node = null
	for n in find_children("*", "Node", true, false):
		if String(n.name) == "Shadows":
			sh = n
	var fs: Node = get_node_or_null("FrameSplit")
	if fs == null:
		fs = get_node_or_null("/root/FrameSplit")
	if fs == null or life == null:
		print("PREBREAK missing fs=", fs == null, " life=", life == null)
		get_tree().quit()
		return
	print("PREBREAK setup has_shadows=", sh != null, " setup_api=", ClassDB.class_has_method("RenderingServer", "get_frame_setup_time_cpu"))
	await _frames(40)
	var names: = ["base", "traffic_frozen", "base2", "shadows_frozen", "shadows_hidden", "traffic_hidden", "all_off"]
	for k in range(names.size()):
		life.visible = true
		life.set_process(true)
		if sh != null:
			sh.visible = true
		city.visible = true
		if sh != null:
			sh.set_process(true)
		match k:
			1:
				life.set_process(false)
			3:
				if sh != null:
					sh.set_process(false)
			4:
				if sh != null:
					sh.visible = false
			5:
				life.visible = false
				life.set_process(false)
			6:
				life.visible = false
				life.set_process(false)
				city.visible = false
				if sh != null:
					sh.visible = false
		await _frames(3)
		var ps: = []
		var ds: = []
		var prs: = []
		for i in range(25):
			await _frames(1)
			ps.append(float(fs.pre_ms))
			ds.append(float(fs.draw_ms))
			prs.append(float(fs.proc_ms))
		ps.sort()
		ds.sort()
		prs.sort()
		print("PREBREAK ", names[k], " pre_med=", snappedf(ps[12], 0.01), " pre_p90=", snappedf(ps[22], 0.01), " draw_med=", snappedf(ds[12], 0.01), " proc_med=", snappedf(prs[12], 0.01), " objs=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	print("PREBREAK done")
	get_tree().quit()

func _run_physbreak() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var life: Node = _life_node()
	var fs: Node = get_node_or_null("FrameSplit")
	if fs == null or life == null:
		print("PHYSBREAK missing")
		get_tree().quit()
		return
	await _frames(30)
	var names: = ["base", "life_phys_off", "base2", "no_traffic_bodies"]
	for k in range(names.size()):
		life.set_physics_process(true)
		life.set("car", null)
		match k:
			1:
				life.set_physics_process(false)
			3:
				life.set_physics_process(false)
		await _frames(4)
		var ps: = []
		var ss: = []
		for i in range(25):
			await _frames(1)
			ps.append(float(fs.phys_ms))
			ss.append(float(fs.steps))
		ps.sort()
		ss.sort()
		var per_step: float = ps[12] / maxf(1.0, ss[12])
		print("PHYSBREAK ", names[k], " phys_med=", snappedf(ps[12], 0.01), " steps=", int(ss[12]), " per_step=", snappedf(per_step, 0.01), " monitor_phys=", snappedf(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0, 0.01))
	print("PHYSBREAK done")
	get_tree().quit()

func _run_preparts() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = true
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 62.0
	mc.far = 900.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 415.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var fs: Node = get_node_or_null("FrameSplit")
	if fs == null:
		print("PREPARTS no fs")
		get_tree().quit()
		return
	await _frames(40)
	PerfClock.take_parts()
	for i in range(15):
		await _frames(1)
		var parts: Dictionary = PerfClock.take_parts()
		var tot: int = 0
		var keys: = parts.keys()
		keys.sort()
		var line: = ""
		for k in keys:
			tot += int(parts[k])
			if int(parts[k]) >= 150:
				line += " %s=%.2f" % [k, float(parts[k]) / 1000.0]
		print("PREPARTS pre=%.2f script_sum=%.2f steps=%d%s" % [float(fs.pre_ms), float(tot) / 1000.0, int(fs.steps), line])
	print("PREPARTS done")
	get_tree().quit()

func _run_prezero() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 62.0
	mc.far = 900.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 415.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var fs: Node = get_node_or_null("FrameSplit")
	if fs == null:
		print("PREZERO no fs")
		get_tree().quit()
		return
	await _frames(40)
	var ps: = []
	for i in range(12):
		await _frames(1)
		ps.append(float(fs.pre_ms))
	ps.sort()
	print("PREZERO base pre_med=", snappedf(ps[6], 0.01), " frames=", Engine.get_process_frames())
	var n_off: = 0
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n == fs:
			continue
		if n.is_processing():
			n.set_process(false)
			n_off += 1
	var ps2: = []
	for i in range(12):
		await _frames(1)
		ps2.append(float(fs.pre_ms))
	ps2.sort()
	print("PREZERO all_process_off pre_med=", snappedf(ps2[6], 0.01), " nodes_off=", n_off, " frames=", Engine.get_process_frames())
	print("PREZERO done")
	get_tree().quit()

func _run_presys() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	var mc: = Camera3D.new()
	mc.fov = 62.0
	mc.far = 900.0
	add_child(mc)
	mc.look_at_from_position(Vector3( - 455.0, 2.2, - 300.0), Vector3( - 415.0, 1.0, - 300.0), Vector3.UP)
	mc.current = true
	var fs: Node = get_node_or_null("FrameSplit")
	var life: Node = _life_node()
	var sh: Node = null
	for n in find_children("*", "Node", true, false):
		if String(n.name) == "Shadows":
			sh = n
	if fs == null or life == null:
		print("PRESYS missing")
		get_tree().quit()
		return
	await _frames(30)
	var nodes: = {"city": city, "life": life, "hud": hud, "shadows": sh, "places": get_node_or_null("Places"), "map": get_node_or_null("Map")}
	var names: = ["base", "city", "life", "hud", "shadows", "places", "map", "all"]
	for k in range(names.size()):
		for key in nodes.keys():
			var nd: Node = nodes[key]
			if nd != null:
				nd.set_process(true)
		match names[k]:
			"city":
				city.set_process(false)
			"life":
				life.set_process(false)
			"hud":
				if hud != null:
					hud.set_process(false)
			"shadows":
				if sh != null:
					sh.set_process(false)
			"places":
				var pl: Node = nodes["places"]
				if pl != null:
					pl.set_process(false)
			"map":
				var mp: Node = nodes["map"]
				if mp != null:
					mp.set_process(false)
			"all":
				for key2 in nodes.keys():
					var nd2: Node = nodes[key2]
					if nd2 != null:
						nd2.set_process(false)
		for w in range(3):
			await RenderingServer.frame_post_draw
		var ps: = []
		for i in range(10):
			await RenderingServer.frame_post_draw
			ps.append(float(fs.pre_ms))
		ps.sort()
		print("PRESYS ", names[k], " pre_med=", snappedf(ps[5], 0.01), " pre_min=", snappedf(ps[0], 0.01), " proc_med=", snappedf(float(fs.proc_ms), 0.01))
	print("PRESYS done")
	get_tree().quit()

var _pb_ticks: Array = []
var _pb_last: int = 0

func _pb_tick() -> void :
	var now: int = Time.get_ticks_usec()
	if _pb_last > 0:
		_pb_ticks.append(now - _pb_last)
	_pb_last = now

func _run_physsplit() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
		diag.set_process(false)
	var life: Node = _life_node()
	if life == null:
		print("PHYSSPLIT no life")
		get_tree().quit()
		return
	await _frames(20)
	if car != null:
		car.global_position = Vector3( - 455.0, 0.3, - 300.0)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	player.enter_car()
	await _frames(20)
	print("PHYSSPLIT driving bodies=", life.collider_count(), " collide_r=", float(life.get("COLLIDE_R")) if life.get("COLLIDE_R") != null else -1.0)
	get_tree().physics_frame.connect(_pb_tick)
	var names: = ["base", "life_phys_off", "car_phys_off", "city_phys_off", "all_phys_off"]
	for k in range(names.size()):
		life.set_physics_process(true)
		if car != null:
			car.set_physics_process(true)
		if city != null:
			city.set_physics_process(true)
		set_physics_process(true)
		match names[k]:
			"life_phys_off":
				life.set_physics_process(false)
			"car_phys_off":
				if car != null:
					car.set_physics_process(false)
			"city_phys_off":
				if city != null:
					city.set_physics_process(false)
			"all_phys_off":
				life.set_physics_process(false)
				if car != null:
					car.set_physics_process(false)
				if city != null:
					city.set_physics_process(false)
				set_physics_process(false)
		_pb_ticks = []
		_pb_last = 0
		for i in range(30):
			await RenderingServer.frame_post_draw
		var a: = []
		for v in _pb_ticks:
			if int(v) < 3000:
				a.append(int(v))
		a.sort()
		if a.size() > 8:
			var sum: int = 0
			for v in a:
				sum += v
			print("PHYSSPLIT ", names[k], " steps=", a.size(), " med_us=", a[a.size() / 2], " mean_us=", sum / a.size(), " p90_us=", a[int(a.size() * 0.9)], " active_objs=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), " pairs=", int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)), " islands=", int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)), " bodies=", life.collider_count())
		else:
			print("PHYSSPLIT ", names[k], " too few ", a.size())
	print("PHYSSPLIT done")
	get_tree().quit()

func _run_lifeparts() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
		diag.set_process(false)
	var life: Node = _life_node()
	if life == null:
		print("LIFEPARTS no life")
		get_tree().quit()
		return
	await _frames(30)
	for i in range(8):
		PerfClock.take_parts()
		await RenderingServer.frame_post_draw
		var parts: Dictionary = PerfClock.take_parts()
		print("LIFEPARTS life=%.2f sig=%.2f pack=%.2f phys=%.2f cars=%d" % [float(parts.get("life", 0)) / 1000.0, float(parts.get("life_sig", 0)) / 1000.0, float(parts.get("life_pack", 0)) / 1000.0, float(parts.get("life_phys", 0)) / 1000.0, life.cars.size()])
	print("LIFEPARTS done")
	get_tree().quit()

func _run_playerview() -> void :
	get_window().size = Vector2i(1280, 720)
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
		diag.set_process(false)
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.current = false
	await _frames(10)
	var pv: Node3D = null
	for n in find_children("*", "Node3D", true, false):
		if String(n.name).to_lower().begins_with("camper") or String(n.name).to_lower().begins_with("player"):
			pv = n
			break
	if pv == null:
		print("PLAYERVIEW no player node")
		get_tree().quit()
		return
	var head: Vector3 = pv.global_position + Vector3(0, 1.62, 0)
	var back: Vector3 = pv.global_transform.basis.z.normalized()
	print("PLAYERVIEW node=", pv.name, " pos=", pv.global_position, " back=", back)
	var rg: Node = player.get("rig")
	var ua: Node = player.get("ual")
	print("PLAYERVIEW rig=", rg != null, " rig_visible=", (rg as Node3D).visible if rg != null else false, " rig_in_tree=", (rg as Node3D).is_visible_in_tree() if rg != null else false, " ual=", ua != null)
	print("PLAYERVIEW player_children:")
	for n in player.find_children("*", "", true, false):
		var mi3: = n as MeshInstance3D
		if mi3 != null:
			print("PVNODE ", String(n.name), " mesh=", mi3.mesh.resource_path if mi3.mesh != null else "-", " vis=", mi3.is_visible_in_tree(), " override=", mi3.material_override != null)
		elif n is Node3D:
			print("PVNODE ", String(n.name), " (", n.get_class(), ") vis=", (n as Node3D).is_visible_in_tree())
	for n in pv.find_children("*", "", true, false):
		var mi2: = n as MeshInstance3D
		var nm2: String = String(n.name)
		var vis: bool = (n as Node3D).is_visible_in_tree() if n is Node3D else false
		if mi2 != null:
			var sz: Vector3 = mi2.mesh.get_aabb().size if mi2.mesh != null else Vector3.ZERO
			print("PVNODE ", nm2, " mesh=", mi2.mesh.resource_path if mi2.mesh != null else "-", " size=", sz, " vis=", vis, " mat=", mi2.material_override != null)
		elif n is Node3D:
			print("PVNODE ", nm2, " (", n.get_class(), ") vis=", vis)
	var mc: = Camera3D.new()
	mc.fov = 45.0
	mc.far = 200.0
	add_child(mc)
	mc.look_at_from_position(head + back * 4.0, head, Vector3.UP)
	mc.current = true
	await _shot("/tmp/shots6", "player_back4")
	mc.look_at_from_position(head + back * 1.6, head, Vector3.UP)
	await _shot("/tmp/shots6", "player_back16")
	mc.look_at_from_position(head - back * 4.0, head, Vector3.UP)
	await _shot("/tmp/shots6", "player_rear4")
	mc.look_at_from_position(head - back * 1.6, head, Vector3.UP)
	await _shot("/tmp/shots6", "player_rear16")
	mc.look_at_from_position(head + back * 4.0 + Vector3(0, 0, 0), head + Vector3(0, 0.15, 0), Vector3.UP)
	print("PLAYERVIEW done")
	get_tree().quit()

func _run_burst() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	if hud != null:
		hud.visible = false
	if diag != null:
		diag.visible = false
		diag.set_process(false)
	var life: Node = _life_node()
	var fs: Node = get_node_or_null("FrameSplit")
	if life == null or fs == null or car == null:
		print("BURST missing")
		get_tree().quit()
		return
	var sp: Vector3 = city.spawn_point()
	car.global_position = Vector3( - 455.0, 0.5, - 340.0)
	player.global_position = car.global_position
	player.enter_car()
	await _frames(10)
	var prev_prims: int = 0
	var med_phys: float = 0.0
	var rows: = []
	var f: = 0
	while f < 220:
		f += 1
		await RenderingServer.frame_post_draw
		var z: float = car.global_position.z + 6.0
		if z > 400.0:
			z = - 400.0
		car.global_position = Vector3(car.global_position.x, car.global_position.y, z)
		var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var phys: float = float(fs.phys_ms)
		var pre: float = float(fs.pre_ms)
		var dr: float = float(fs.draw_ms)
		var jump: int = prims - prev_prims
		if prev_prims > 0 and (jump > 40000 or jump < - 40000 or phys > 40.0):
			print("BURST f=", f, " z=", snappedf(z, 0.1), " prims=", prims, " jump=", jump, " draws=", draws, " phys=", snappedf(phys, 0.1), " pre=", snappedf(pre, 0.1), " draw=", snappedf(dr, 0.1), " bodies=", life.collider_count())
		elif f % 20 == 0:
			print("BURSTROW f=", f, " z=", snappedf(z, 0.1), " prims=", prims, " draws=", draws, " phys=", snappedf(phys, 0.1), " pre=", snappedf(pre, 0.1))
		prev_prims = prims
	print("BURST done frames=", f)
	get_tree().quit()

func _run_physcount() -> void :
	get_window().size = Vector2i(1600, 720)
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	if car == null:
		print("PHYSCOUNT no car")
		get_tree().quit()
		return
	car.global_position = Vector3( - 455.0, 0.5, - 340.0)
	player.global_position = car.global_position
	player.enter_car()
	await _frames(10)
	var counts: = {}
	for n in get_tree().root.find_children("*", "", true, false):
		var cls: String = n.get_class()
		if cls == "StaticBody3D" or cls == "CharacterBody3D" or cls == "RigidBody3D" or cls == "AnimatableBody3D" or cls == "Area3D" or cls == "VehicleBody3D":
			counts[cls] = int(counts.get(cls, 0)) + 1
	print("PHYSCOUNT types=", counts)
	print("PHYSCOUNT active=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), " pairs=", int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)), " islands=", int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)), " bodies_pool=", int(preload("res://scripts/life.gd").bodies_now))
	print("PHYSCOUNT done")
	get_tree().quit()

func _run_accttimeout() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	if account_screen == null or account_net == null:
		print("ACCTT no screen or net")
		get_tree().quit()
		return
	# an address that cannot answer: the point is a request that never completes,
	# which is the state his phone got stuck in
	account_net.base = "http://10.255.255.1"
	account_net.forget()
	account_screen.show_now()
	await _frames(3)
	account_screen._user.text = "yosef"
	account_screen._pass.text = "secret123"
	account_screen._go("login")
	var waited: float = 0.0
	var step: float = 0.0
	var t0: int = Time.get_ticks_msec()
	while waited < 34.0:
		await get_tree().process_frame
		step = float(Time.get_ticks_msec() - t0) / 1000.0
		if int(waited) % 5 == 0:
			print("ACCTT t=", snappedf(step, 0.1), " busy=", account_screen._busy, " proc=", account_screen.is_processing(), " dl=", account_screen._deadline_ms, " now=", Time.get_ticks_msec(), " msg=", account_screen._msg.text)
		waited = step
	await _frames(6)
	print("ACCTT final busy=", account_screen._busy, " msg=", account_screen._msg.text, " retry_visible=", account_screen._retry.visible, " secs=", snappedf(step, 0.1))
	account_net.base = account_net.DEFAULT_BASE
	print("ACCTT done")
	get_tree().quit()

func _run_acctrace() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1500:
		t += 1
		await _frames(1)
	if account_screen == null or account_net == null:
		print("ACCTR missing")
		get_tree().quit()
		return
	# a token that will be refused, so the screen opens with a token check in flight
	account_net.token = "bogus-token"
	account_screen.show_now()
	await _frames(1)
	print("ACCTR after_open busy=", account_screen._busy, " msg=", account_screen._msg.text, " req=", account_screen._req_id)
	account_screen._user.text = "yosef"
	account_screen._pass.text = "wrongpass"
	account_screen._go("login")
	print("ACCTR after_submit busy=", account_screen._busy, " req=", account_screen._req_id)
	for i in range(30):
		await get_tree().process_frame
		if not account_screen._busy:
			break
	print("ACCTR final busy=", account_screen._busy, " msg=", account_screen._msg.text, " req=", account_screen._req_id)
	account_net.forget()
	print("ACCTR done")
	get_tree().quit()

func _run_physcheck() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	print("PHYS settings physics_hz=", Engine.physics_ticks_per_second, " max_steps=", Engine.max_physics_steps_per_frame, " max_fps=", Engine.max_fps, " time_scale=", Engine.time_scale, " interp=", ProjectSettings.get_setting("physics/common/physics_interpolation", false))
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	await _frames(10)
	var p0: int = Engine.get_physics_frames()
	var f0: int = Engine.get_frames_drawn()
	var t0: int = Time.get_ticks_usec()
	var proc: float = 0.0
	var phys: float = 0.0
	var n: int = 0
	for i in range(30):
		await _frames(1)
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		n += 1
	var dt: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	var pf: int = Engine.get_physics_frames() - p0
	var ff: int = Engine.get_frames_drawn() - f0
	print("PHYS wall_s=", snappedf(dt, 0.01), " process_frames=", n, " drawn=", ff, " physics_steps=", pf, " steps_per_process_frame=", snappedf(float(pf) / float(maxi(n, 1)), 0.01), " world_seconds_advanced=", snappedf(float(pf) / float(maxi(Engine.physics_ticks_per_second, 1)), 0.01), " realtime_ratio=", snappedf((float(pf) / float(maxi(Engine.physics_ticks_per_second, 1))) / maxf(dt, 0.001), 0.02))
	print("PHYS time_process_ms_avg=", snappedf(proc / float(maxi(n, 1)) * 1000.0, 0.01), " time_physics_ms_avg=", snappedf(phys / float(maxi(n, 1)) * 1000.0, 0.01), " active_objects=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " collision_pairs=", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	get_tree().quit()

func _run_perfsanity() -> void :
	get_window().size = Vector2i(640, 360)
	game_active = true
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	if hud != null:
		hud.visible = false
	player.global_position = Vector3( - 455.0, 0.3, - 300.0)
	if perfpanel == null:
		perfpanel = preload("res://scripts/perfpanel.gd").new()
		perfpanel.main = self
		add_child(perfpanel)
	await _frames(20)
	var keys: Array = []
	for r in perfpanel.rows:
		keys.append(String(r[0]))
	perfpanel.on.clear()
	perfpanel.apply()
	await _frames(4)
	print("SANITY base prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	for k in keys:
		perfpanel.on.clear()
		perfpanel.on[String(k)] = true
		perfpanel.apply()
		await _frames(4)
		print("SANITY ", String(k), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " scale=", snappedf(get_viewport().scaling_3d_scale, 0.01))
	perfpanel.on.clear()
	perfpanel.apply()
	print("SANITY done")
	get_tree().quit()

func _run_perfpanel() -> void :
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	perfpanel = preload("res://scripts/perfpanel.gd").new()
	perfpanel.main = self
	add_child(perfpanel)
	perfpanel.open()
	var want: String = ""
	for a in OS.get_cmdline_args():
		if a.begins_with("--perfrows="):
			want = a.substr(11)
	if want != "":
		get_window().size = Vector2i(640, 360)
		if hud != null:
			hud.visible = false
		player.global_position = Vector3( - 455.0, 0.3, - 300.0)
		await _frames(30)
		await perfpanel.measure(want.split(","), 12)
		print("MATRIX done")
		get_tree().quit()

func _run_perfcheck() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	# without a `--` separator every flag lands in get_cmdline_args, not the user
	# args: read both or pos=/yaw= silently do nothing and every measurement is
	# of the spawn view
	var args2: = OS.get_cmdline_user_args()
	for a0 in OS.get_cmdline_args():
		if not (a0.begins_with("--") or a0.begins_with("-")):
			args2.append(a0)
	for a1 in args2:
		if a1.begins_with("phys="):
			Engine.physics_ticks_per_second = int(a1.substr(5))
			Engine.max_physics_steps_per_frame = 4
		if a1.begins_with("scale="):
			get_viewport().scaling_3d_scale = float(a1.substr(6))
	if "fpshot" in args2:
		get_window().size = Vector2i(1600, 720)
		if hud != null:
			hud.visible = true
			hud.show_fps = true
			hud._fps_lbl.visible = true
			hud._frame_lbl.visible = true
			if hud._frame_lbl2 != null:
				hud._frame_lbl2.visible = true
	if "noaa" in args2:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if "noshadow" in args2:
		for n in find_children("*", "DirectionalLight3D", true, false):
			(n as DirectionalLight3D).shadow_enabled = false
	if "softshadow" in args2:
		for n in find_children("*", "DirectionalLight3D", true, false):
			var l: = n as DirectionalLight3D
			l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			l.directional_shadow_max_distance = 100.0
	if "nolights" in args2:
		for ln in find_children("*", "OmniLight3D", true, false):
			(ln as OmniLight3D).visible = false
		for ln2 in find_children("*", "SpotLight3D", true, false):
			(ln2 as SpotLight3D).visible = false
	if "nomodels" in args2:
		for mn in find_children("*", "MeshInstance3D", true, false):
			var mm: = mn as MeshInstance3D
			if mm.mesh != null and (mm.mesh.resource_path.ends_with(".glb") or mm.mesh.resource_path.contains(".glb::")):
				mm.visible = false
	if "noboxes" in args2:
		for bn in find_children("*", "MeshInstance3D", true, false):
			var bb: = bn as MeshInstance3D
			if bb.mesh != null and (bb.mesh is BoxMesh or String(bb.name).begins_with("MergedCell")):
				bb.visible = false
	for a5 in args2:
		if a5.begins_with("hidefrom="):
			var lo5: int = int(a5.substr(9))
			var hi5: int = 100000
			for a6 in args2:
				if a6.begins_with("hideto="):
					hi5 = int(a6.substr(7))
			var idx5: = 0
			var h5: = 0
			for nn5 in find_children("*", "MeshInstance3D", true, false):
				if idx5 >= lo5 and idx5 < hi5:
					(nn5 as MeshInstance3D).visible = false
					h5 += 1
				idx5 += 1
			print("HIDEMESH range ", lo5, "-", hi5, " hid=", h5, " of=", idx5)
	for a7 in args2:
		if a7.begins_with("pick="):
			var parts: = a7.substr(5).split(",")
			var px: = float(parts[0])
			var py: = float(parts[1])
			var cam7: = get_viewport().get_camera_3d()
			var vsz: = get_viewport().get_visible_rect().size
			var o7: = cam7.project_ray_origin(Vector2(px, py))
			var d7: = cam7.project_ray_normal(Vector2(px, py))
			var found: Array = []
			for mn7 in find_children("*", "MeshInstance3D", true, false):
				var mi7: = mn7 as MeshInstance3D
				if mi7.mesh == null or not mi7.is_visible_in_tree():
					continue
				var ab7: AABB = mi7.global_transform * mi7.get_aabb()
				var hp: Variant = ab7.intersects_ray(o7, d7)
				if hp == null:
					continue
				var texp: = ""
				var mp: = mi7.mesh.surface_get_material(0) if mi7.mesh.get_surface_count() > 0 else null
				if mp is StandardMaterial3D and (mp as StandardMaterial3D).albedo_texture != null:
					texp = (mp as StandardMaterial3D).albedo_texture.resource_path
				found.append([o7.distance_to(hp as Vector3), String(mi7.name), ab7.size, ab7.position, texp])
			found.sort_custom(func(a, b): return a[0] < b[0])
			print("PICK viewport=", vsz, " hits=", found.size())
			for k7 in range(mini(8, found.size())):
				print("PICK ", k7, " ", found[k7])
	if "hidebig" in args2:
		var hb: = 0
		for nn2 in find_children("*", "MeshInstance3D", true, false):
			var mi9: = nn2 as MeshInstance3D
			if mi9.mesh == null:
				continue
			var ab9: AABB = mi9.global_transform * mi9.get_aabb()
			if maxf(ab9.size.x, maxf(ab9.size.y, ab9.size.z)) > 100.0:
				mi9.visible = false
				hb += 1
		print("HIDEMESH big hid=", hb)
	if "yardinfo" in args2:
		var yc: = Vector2(0.0, -360.0)
		var hist: = {}
		var near: = 0
		for n in find_children("*", "GeometryInstance3D", true, false):
			var gi: = n as GeometryInstance3D
			if not gi.is_visible_in_tree():
				continue
			var gp2: Vector3 = gi.global_position
			if Vector2(gp2.x, gp2.z).distance_to(yc) > 52.0:
				continue
			near += 1
			var k: String = String(gi.get_class())
			if gi is Label3D:
				k = "label"
			elif gi is MeshInstance3D:
				var mm: Mesh = (gi as MeshInstance3D).mesh
				if mm == null:
					k = "mesh:null"
				elif String(gi.name).begins_with("Merged"):
					k = "merged"
				elif mm is PrimitiveMesh:
					k = "prim:" + String(mm.get_class())
				else:
					k = "other:" + String(mm.get_class())
			hist[k] = int(hist.get(k, 0)) + 1
		print("YARDINFO near=", near, " hist=", hist)
		var mg: = []
		var mgvis: = 0
		var allmesh: = 0
		for n3 in find_children("*", "MeshInstance3D", true, false):
			var m3: = n3 as MeshInstance3D
			allmesh += 1
			if String(m3.name).begins_with("Merged"):
				mg.append(String(m3.name) + ":" + ("null" if m3.mesh == null else str(m3.mesh.get_surface_count())) + ":" + str(m3.is_visible_in_tree()))
				if m3.is_visible_in_tree():
					mgvis += 1
		print("YARDINFO merged_nodes=", mg.size(), " visible=", mgvis, " all_meshinst=", allmesh)
		print("YARDINFO merged_list=", mg.slice(0, 12))
	if "hideall" in args2:
		var hn2: = 0
		for nn in find_children("*", "MeshInstance3D", true, false):
			(nn as MeshInstance3D).visible = false
			hn2 += 1
		print("HIDEMESH all hid=", hn2)
	for a4 in args2:
		if a4.begins_with("hide="):
			var want: String = a4.substr(5)
			var prefix: = want.begins_with("prefix:")
			if prefix:
				want = want.substr(7)
			var hid: = 0
			for hn in find_children("*", "MeshInstance3D", true, false):
				var hname: String = String((hn as MeshInstance3D).name)
				if (prefix and hname.begins_with(want)) or (not prefix and hname == want):
					(hn as MeshInstance3D).visible = false
					hid += 1
			print("HIDEMESH ", want, " hid=", hid)
	if "nohud" in args2:
		for cn in find_children("*", "CanvasLayer", true, false):
			(cn as CanvasLayer).visible = false
	# an optional fixed camera, so two builds are measured on the same view: this
	# camera is the one that renders, not the chase camera
	var _mpos: = Vector3(99999, 0, 0)
	var _myaw: = 0.0
	for a2 in args2:
		if a2.begins_with("pos="):
			var pv: = a2.substr(4).split(",")
			if pv.size() == 3:
				_mpos = Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
				player.global_position = _mpos
		if a2.begins_with("yaw="):
			_myaw = float(a2.substr(4))
			player.rotation.y = _myaw
	var mcam: Camera3D = null
	if _mpos.x < 90000.0:
		mcam = Camera3D.new()
		mcam.fov = 70.0
		mcam.far = 700.0
		add_child(mcam)
		mcam.global_position = _mpos + Vector3(0, 1.6, 0)
		mcam.rotation.y = _myaw
		mcam.current = true
	await _frames(6)
	# the chase camera does not follow a teleport on its own: snap it, or every
	# measurement is of the same view
	if cam != null and cam.has_method("snap_now"):
		cam.snap_now()
	if _mpos.x < 90000.0:
		# the chase camera takes the view back on snap_now: the fixed camera has
		# to be made current again or every measurement is the spawn view
		if cam != null:
			# the chase camera re-asserts itself in _process every frame, so it has
			# to stop processing or the fixed camera never renders
			cam.set_process(false)
			cam.set_physics_process(false)
			cam.current = false
		if mcam != null:
			mcam.current = true
	await _frames(24)
	var ft_sum: = 0.0
	var dc_sum: = 0.0
	var phys0: int = Engine.get_physics_frames()
	var draw0: int = Engine.get_frames_drawn()
	for _i in range(40):
		await _frames(1)
		ft_sum += Performance.get_monitor(Performance.TIME_PROCESS)
		dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	# at 8 fps a 60 Hz physics clock can run 7-8 steps inside one rendered frame,
	# and every one of them walks the traffic and the crowd
	var phys_n: int = Engine.get_physics_frames() - phys0
	var draw_n: int = Engine.get_frames_drawn() - draw0
	print("FRAMESPLIT phys_ms=", snappedf(FS.phys_ms, 0.1), " proc_ms=", snappedf(FS.proc_ms, 0.1), " pre_ms=", snappedf(FS.pre_ms, 0.1), " draw_ms=", snappedf(FS.draw_ms, 0.1), " steps=", FS.steps, " total=", snappedf(FS.phys_ms + FS.proc_ms + FS.pre_ms + FS.draw_ms, 0.1))
	print("PERF physics_ticks=", phys_n, " rendered_frames=", draw_n, " ticks_per_frame=", snappedf(float(phys_n) / float(maxi(draw_n, 1)), 0.01), " physics_hz=", Engine.physics_ticks_per_second, " max_fps=", Engine.max_fps)
	var _c: Camera3D = get_viewport().get_camera_3d()
	print("PERF2 avg_frame_ms=", snappedf(ft_sum / 40.0 * 1000.0, 0.01), " avg_draw_calls=", snappedf(dc_sum / 40.0, 0.1), " at=", player.global_position, " cam=", _c.global_position if _c != null else Vector3.ZERO)
	print("PERF draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("PERF objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("PERF primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("PERF vram_used=", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	print("PERF texture_mem=", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	if "shot" in args2:
		if "nohud" in args2:
			_hide_ui_for_shot()
		await _frames(3)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots4/perf_spawn.png")
	var vp: = get_viewport()
	print("PERF msaa_3d=", vp.msaa_3d, " scaling_3d_scale=", vp.scaling_3d_scale, " screen=", vp.get_visible_rect().size)
	print("PERF nodes=", get_tree().get_node_count())
	if "fpshot" in args2:
		await _frames(30)
		RenderingServer.force_draw(false)
		DirAccess.make_dir_recursive_absolute("/tmp/shots6")
		get_viewport().get_texture().get_image().save_png("/tmp/shots6/fpshot.png")
		print("FPSHOT saved ", get_viewport().get_texture().get_image().get_size())
	if "treetest" in args2:
		var tb7 = city.tree_body
		if tb7 == null:
			print("TREETEST no_tree_body")
		else:
			var shs: Array = tb7.get_children()
			print("TREETEST collider_count=", shs.size())
			var ok_hit: int = 0
			var ok_miss: int = 0
			for i7 in range(mini(5, shs.size())):
				var cs7: = shs[i7] as CollisionShape3D
				var o7: Vector3 = cs7.global_position + Vector3(0, 6.0, 0)
				var q7: = PhysicsRayQueryParameters3D.create(o7, o7 + Vector3(0, -12.0, 0))
				var r7: Dictionary = get_world_3d().direct_space_state.intersect_ray(q7)
				var hit_y: float = float((r7["position"] as Vector3).y) if r7.has("position") else -999.0
				var d_top: float = (float((r7["position"] as Vector3).y) - cs7.global_position.y) if r7.has("position") else -999.0
				if r7.has("position") and d_top > 1.0:
					ok_hit += 1
				print("TREETEST trunk at=", cs7.global_position, " hit=", r7.has("position"), " hit_y=", snappedf(hit_y, 0.01), " above_base=", snappedf(d_top, 0.01))
				var o8: Vector3 = cs7.global_position + Vector3(3.0, 6.0, 0)
				var q8: = PhysicsRayQueryParameters3D.create(o8, o8 + Vector3(0, -12.0, 0))
				var r8: Dictionary = get_world_3d().direct_space_state.intersect_ray(q8)
				var d8: float = (float((r8["position"] as Vector3).y) - cs7.global_position.y) if r8.has("position") else -999.0
				if (not r8.has("position")) or d8 < 1.0:
					ok_miss += 1
				print("TREETEST beside at=", o8, " hit=", r8.has("position"), " above_base=", snappedf(d8, 0.01))
			print("TREETEST trunk_hits=", ok_hit, " beside_misses=", ok_miss)
	if "mergeaudit" in args2:
		var reasons: Dictionary = {}
		var anc: Dictionary = {}
		var badw: = ["door", "rig", "player", "car", "ped", "npc", "dyn", "wheel", "prop"]
		for mn7 in find_children("*", "MeshInstance3D", true, false):
			var mi7: = mn7 as MeshInstance3D
			if mi7.mesh == null:
				continue
			var mo7: Material = mi7.material_override
			if mo7 == null and mi7.mesh.get_surface_count() > 0:
				mo7 = mi7.mesh.surface_get_material(0)
			if mo7 == null or not (mo7 is StandardMaterial3D):
				continue
			var sm7: = mo7 as StandardMaterial3D
			if sm7.albedo_texture != null:
				continue
			var why: = "mergeable"
			if String(mi7.name).begins_with("Merged"):
				why = "already_merged"
			elif not (mi7.mesh is ArrayMesh):
				why = "not_arraymesh"
			elif mi7.mesh.get_surface_count() != 1:
				why = "multisurface"
			else:
				var p7: = mi7.get_parent()
				while p7 != null and p7 != self and p7 != places:
					var pn7: String = String(p7.name).to_lower()
					for b7 in badw:
						if pn7.contains(b7):
							why = "parent:" + b7
							break
					if why != "mergeable":
						break
					p7 = p7.get_parent()
			reasons[why] = int(reasons.get(why, 0)) + 1
			var owner8: String = "main"
			var pn9: Node = mi7.get_parent()
			while pn9 != null and pn9 != self:
				owner8 = String(pn9.name)
				pn9 = pn9.get_parent()
			var ok8: String = owner8 + "|" + why
			anc[ok8] = int(anc.get(ok8, 0)) + 1
			if why.begins_with("parent:"):
				var pn8: String = String((mi7.get_parent() as Node).name)
				var ch8: = String(mi7.get_parent().get_path()).split("/")
				var trail: String = "/".join(ch8.slice(maxi(0, ch8.size() - 4), ch8.size() - 1))
				var kk: String = why + " via " + trail
				anc[kk] = int(anc.get(kk, 0)) + 1
		print("MERGEAUDIT colour_only_total=", reasons.values().reduce(func(a, b): return int(a) + int(b), 0))
		for k7 in reasons.keys():
			print("MERGEAUDIT ", k7, " = ", reasons[k7])
		for k8 in anc.keys():
			print("MERGEAUDITANC ", k8, " = ", anc[k8])
	if "matdump" in args2:
		var seen: Dictionary = {}
		for mn6 in find_children("*", "MeshInstance3D", true, false):
			var mi6: = mn6 as MeshInstance3D
			if mi6.mesh == null:
				continue
			var cnt6: = mi6.mesh.get_surface_count()
			for si6 in range(cnt6):
				var m6: Material = mi6.material_override
				if m6 == null:
					m6 = mi6.mesh.surface_get_material(si6)
				if m6 == null:
					continue
				var tex6: = "-"
				var uv6: = 1.0
				var col6: = "-"
				if m6 is StandardMaterial3D:
					var sm6: = m6 as StandardMaterial3D
					tex6 = sm6.albedo_texture.resource_path.get_file() if sm6.albedo_texture != null else "-"
					uv6 = sm6.uv1_scale.x
					col6 = sm6.albedo_color.to_html(false)
				var key6: = "%s|%s|%s" % [tex6, uv6, col6]
				seen[key6] = int(seen.get(key6, 0)) + 1
		print("MATDUMP unique=", seen.size())
		for k6 in seen.keys():
			print("MAT ", k6, " surfaces=", seen[k6])
	if "calldump" in args2:
		var cam7: Camera3D = get_viewport().get_camera_3d()
		var buckets: Dictionary = {}
		var mats7: Dictionary = {}
		var tot7: int = 0
		var mm7: int = 0
		for mn8 in find_children("*", "MeshInstance3D", true, false):
			var mi8: = mn8 as MeshInstance3D
			if mi8.mesh == null or not mi8.is_visible_in_tree():
				continue
			var ab8: AABB = mi8.global_transform * mi8.get_aabb()
			if cam7 != null:
				var vis8: bool = cam7.is_position_in_frustum(ab8.get_center())
				if not vis8:
					for ci8 in range(8):
						if cam7.is_position_in_frustum(ab8.get_endpoint(ci8)):
							vis8 = true
							break
				if not vis8:
					continue
			var path8: String = String(mi8.get_path())
			var mr8: String = String(mi8.mesh.resource_path)
			var origin8: String = "places"
			if String(mi8.name).begins_with("Merged"):
				origin8 = "merged"
			elif mr8.to_lower().ends_with(".glb") or mr8.to_lower().contains(".glb::"):
				origin8 = "glb"
			if path8.contains("Showroom"):
				origin8 = "showroom"
			var sc8: int = mi8.mesh.get_surface_count()
			for si8 in range(sc8):
				var m8: Material = mi8.material_override
				if m8 == null:
					m8 = mi8.mesh.surface_get_material(si8)
				var tex8: bool = false
				var key8: String = "none"
				if m8 is StandardMaterial3D:
					var sm8: = m8 as StandardMaterial3D
					tex8 = sm8.albedo_texture != null
					key8 = "%s|%s" % [sm8.albedo_texture.resource_path.get_file() if tex8 else "-", sm8.albedo_color.to_html(false)]
				elif m8 != null:
					key8 = m8.resource_path.get_file()
				var bk: String = origin8 + (("|tex" if tex8 else "|col"))
				buckets[bk] = int(buckets.get(bk, 0)) + 1
				mats7[key8] = int(mats7.get(key8, 0)) + 1
				tot7 += 1
		var mmsurf7: int = 0
		for mn9 in find_children("*", "MultiMeshInstance3D", true, false):
			var mm9: = mn9 as MultiMeshInstance3D
			if mm9.multimesh != null and mm9.is_visible_in_tree():
				mm7 += 1
				mmsurf7 += mm9.multimesh.mesh.get_surface_count() if mm9.multimesh.mesh != null else 1
		var mmrows: Array = []
		for mnA in find_children("*", "MultiMeshInstance3D", true, false):
			var mmA: = mnA as MultiMeshInstance3D
			if mmA.multimesh == null or not mmA.is_visible_in_tree():
				continue
			mmrows.append({"n": String(mmA.name), "sc": mmA.multimesh.mesh.get_surface_count() if mmA.multimesh.mesh != null else 1, "ic": mmA.multimesh.instance_count, "mp": String(mmA.multimesh.mesh.resource_path.get_file()) if mmA.multimesh.mesh != null else "-"})
		var mmsc: int = 0
		for rA in mmrows:
			mmsc += int(rA["sc"])
		mmrows.sort_custom(func(a, b): return int(a["sc"]) * int(a["ic"]) > int(b["sc"]) * int(b["ic"]))
		for rB in mmrows.slice(0, 14):
			print("CALMM ", rB["n"], " mesh=", rB["mp"], " surfaces=", rB["sc"], " instances=", rB["ic"])
		print("CALMM total_visible=", mmrows.size(), " total_surfaces=", mmsc)
		var suminst: int = 0
		var sumnodes: int = 0
		var sumsurf: int = 0
		for mnC in find_children("*", "MultiMeshInstance3D", true, false):
			var mmC: = mnC as MultiMeshInstance3D
			if mmC.multimesh == null:
				continue
			sumnodes += 1
			suminst += mmC.multimesh.instance_count
			sumsurf += mmC.multimesh.mesh.get_surface_count() if mmC.multimesh.mesh != null else 1
		print("MMPROOF nodes=", sumnodes, " instances=", suminst, " surfaces=", sumsurf)
		var spots: int = 0
		for mnD in find_children("*", "MultiMeshInstance3D", true, false):
			var mmD: = mnD as MultiMeshInstance3D
			if mmD.multimesh == null or mmD.multimesh.instance_count < 2:
				continue
			var t0: Transform3D = mmD.multimesh.get_instance_transform(0)
			print("CARSPOT node=", mnD.name, " inst=", mmD.multimesh.instance_count, " surf=", (mmD.multimesh.mesh.get_surface_count() if mmD.multimesh.mesh != null else -1), " pos=", t0.origin)
			spots += 1
			if spots >= 8:
				break
		var texset: Dictionary = {}
		for mnB in find_children("*", "MultiMeshInstance3D", true, false):
			var mmB: = mnB as MultiMeshInstance3D
			if mmB.multimesh == null or mmB.multimesh.mesh == null or not mmB.is_visible_in_tree():
				continue
			var mshB: Mesh = mmB.multimesh.mesh
			var parts: Array = []
			for sB in range(mshB.get_surface_count()):
				var mB: Material = mshB.surface_get_material(sB)
				var tB: String = "-"
				if mB is StandardMaterial3D and (mB as StandardMaterial3D).albedo_texture != null:
					tB = (mB as StandardMaterial3D).albedo_texture.resource_path.get_file()
					texset[tB] = int(texset.get(tB, 0)) + 1
				parts.append(tB)
			if parts.size() > 1:
				print("CALMESH ", mshB.resource_path.get_file(), " surfaces=", parts.size(), " tex=", parts)
				if String(mshB.resource_path.get_file()).contains("minivan"):
					for sC in range(mshB.get_surface_count()):
						var mC: Material = mshB.surface_get_material(sC)
						if mC is StandardMaterial3D:
							var smC: = mC as StandardMaterial3D
							print("CALSURF ", sC, " col=", smC.albedo_color.to_html(false), " rough=", smC.roughness, " metal=", smC.metallic, " uvs=", smC.uv1_scale, " vcol=", smC.vertex_color_use_as_albedo, " matname=", mC.resource_name)
						else:
							print("CALSURF ", sC, " mat=", mC)
		var tk: Array = texset.keys()
		tk.sort_custom(func(a, b): return int(texset[a]) > int(texset[b]))
		print("CALMM distinct_textures_in_multimeshes=", tk.size(), " ", tk.slice(0, 20))
		print("CALLDUMP2 multimesh_nodes=", mm7, " multimesh_surfaces=", mmsurf7, " lowq_shadows=", ((find_children("*", "DirectionalLight3D", true, false)[0] as DirectionalLight3D).shadow_enabled if find_children("*", "DirectionalLight3D", true, false).size() > 0 else false))
		print("CALLDUMP surfaces_visible=", tot7, " multimesh_nodes=", mm7, " distinct_mats=", mats7.size())
		var keys7: Array = buckets.keys()
		keys7.sort()
		for k9 in keys7:
			print("CALL ", k9, " = ", buckets[k9])
		var mk7: Array = mats7.keys()
		mk7.sort_custom(func(a, b): return int(mats7[a]) > int(mats7[b]))
		for r9 in mk7.slice(0, 12):
			print("CALLMAT ", r9, " = ", mats7[r9])
	for a5 in args2:
		if a5.begins_with("near="):
			var pv5: = a5.substr(5).split(",")
			var q5: = Vector3(float(pv5[0]), float(pv5[1]), float(pv5[2]))
			var found5: Array = []
			for mn5 in find_children("*", "MeshInstance3D", true, false):
				var mi5: = mn5 as MeshInstance3D
				if mi5.mesh == null or not mi5.is_visible_in_tree():
					continue
				var aabb5: = mi5.global_transform * mi5.get_aabb()
				var d5: = q5.distance_to(aabb5.get_center())
				if d5 < 12.0:
					found5.append({"d": d5, "n": String(mi5.name), "sz": aabb5.size, "c": aabb5.get_center()})
			found5.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
			for r5 in found5.slice(0, 10):
				print("NEAR ", r5["n"], " dist=", snappedf(float(r5["d"]), 0.01), " size=", r5["sz"], " centre=", r5["c"])
	if "meshtop" in args2:
		var rows3: Array = []
		var mats3: Dictionary = {}
		var tot_mi: int = 0
		var tot_surf: int = 0
		var tot_tri: int = 0
		for mn3 in find_children("*", "MeshInstance3D", true, false):
			var mi3: = mn3 as MeshInstance3D
			if mi3.mesh == null or not mi3.is_visible_in_tree():
				continue
			tot_mi += 1
			var sc3: = mi3.mesh.get_surface_count()
			tot_surf += sc3
			var tri3: int = 0
			if mi3.mesh is ArrayMesh:
				for si3 in range(sc3):
					var ar3: = (mi3.mesh as ArrayMesh).surface_get_arrays(si3)
					if ar3.size() > Mesh.ARRAY_INDEX and ar3[Mesh.ARRAY_INDEX] != null:
						tri3 += int((ar3[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
					elif ar3.size() > Mesh.ARRAY_VERTEX and ar3[Mesh.ARRAY_VERTEX] != null:
						tri3 += int((ar3[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
					var m3: = (mi3.mesh as ArrayMesh).surface_get_material(si3)
					if m3 != null:
						mats3[m3.get_instance_id()] = true
			elif mi3.mesh is PrimitiveMesh:
				tri3 = int((mi3.mesh as PrimitiveMesh).get_faces().size() / 3)
			tot_tri += tri3
			rows3.append({"n": String(mi3.name), "t": tri3, "s": sc3, "p": mi3.global_position})
		rows3.sort_custom(func(a, b): return int(a["t"]) > int(b["t"]))
		print("MESHTOP meshes=", tot_mi, " surfaces=", tot_surf, " tris=", tot_tri, " materials=", mats3.size())
		var k3: int = 0
		for r3 in rows3:
			if k3 >= 18:
				break
			print("MESHTOP ", r3["n"], " tris=", r3["t"], " surfaces=", r3["s"], " at=", r3["p"])
			k3 += 1
		var lights3: int = 0
		for ln3 in find_children("*", "OmniLight3D", true, false):
			if (ln3 as OmniLight3D).is_visible_in_tree():
				lights3 += 1
		var spots3: int = 0
		for sn3 in find_children("*", "SpotLight3D", true, false):
			if (sn3 as SpotLight3D).is_visible_in_tree():
				spots3 += 1
		print("MESHTOP omni_visible=", lights3, " spot_visible=", spots3)
	if places != null and "marchetti" in places.places:
		print("PERF origin_marchetti=", places.places["marchetti"])
	if places != null and "vipers" in places.places:
		print("PERF origin_vipers=", places.places["vipers"])
	get_tree().quit()

func _run_triinfo() -> void :

	await _frames(5)
	var rows: Array = []
	var total: = 0
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi: = n as GeometryInstance3D
		var tris: = 0
		var inst: = 1
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			inst = mm.instance_count
			for s in range(mm.mesh.get_surface_count()):
				var sarr: Array = mm.mesh.surface_get_arrays(s)
				var sidx = sarr[Mesh.ARRAY_INDEX]
				if sidx != null:
					tris += (sidx as PackedInt32Array).size() / 3
				else:
					tris += (sarr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		elif gi is MeshInstance3D:
			var m: Mesh = (gi as MeshInstance3D).mesh
			if m == null:
				continue
			for s in range(m.get_surface_count()):
				var arr: Array = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() / 3) if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		else:
			continue
		var drawn: = tris * inst
		total += drawn
		rows.append([drawn, tris, inst, gi.name, gi.get_parent().name])
	rows.sort_custom( func(a, b): return a[0] > b[0])
	print("TRIINFO total_drawn_tris=", total)
	for r in rows.slice(0, 25):
		print("TRIINFO drawn=", r[0], " tris=", r[1], " inst=", r[2], " node=", r[3], " parent=", r[4])
	get_tree().quit()

func _run_storytest() -> void :

	Story.reset()
	await get_tree().process_frame
	while not Story.finished():
		var s: = Story.current()
		print("STORYTEST stage=", Story.stage, " id=", s.get("id"), " title=", Story.mission_title(), " money=", Story.money, " unlocked=", Story.unlocked.keys())
		var t: = String(s.get("talk", ""))
		if t != "":
			if String(s.get("id", "")) == "repair":
				Story.money = 50
				print("STORYTEST broke lines=", Story.lines_for(t)[0])
				print("STORYTEST cost gate denied=", not Story.talk_done(t), " money=", Story.money, " stage=", Story.stage)
				Story.money = 400
			var lines: = Story.lines_for(t)
			print("STORYTEST lines=", lines.size(), " first=", lines[0] if lines.size() > 0 else "")
			print("STORYTEST talk advanced=", Story.talk_done(t), " money=", Story.money)
		else:
			print("STORYTEST world pos=", Story.target_pos(), " need_car=", Story.need_car(), " advanced=", Story.advance())
	print("STORYTEST end stage=", Story.stage, " money=", Story.money, " finished=", Story.finished())
	save_game(false)
	print("STORYTEST savefile=", FileAccess.get_file_as_string(Story.SAVE_PATH))
	get_tree().quit()


func _run_measure() -> void :
	hud.visible = false
	var pad: = get_node_or_null("/root/Pad")
	if pad != null:
		pad.ui_enabled = false
	await _frames(60)
	print("MEASURE car_mass ", car.mass)
	print("MEASURE wheelbase ", absf(car.wheels[0].position.z - car.wheels[2].position.z), " track ", absf(car.wheels[0].position.x - car.wheels[1].position.x))


	car.set_driver(true)
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), city.spawn_point() + Vector3(0, 0, -150))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _frames(30)
	print("MEASURE car_forward ", - car.global_transform.basis.z)
	Input.action_press("accelerate")
	var t0: = 0.0
	var hit100: = -1.0
	var vmax: = 0.0
	for i in range(60 * 22):
		await get_tree().physics_frame
		t0 += 1.0 / 60.0
		vmax = max(vmax, car.speed_kmh)
		if hit100 < 0.0 and car.speed_kmh >= 100.0:
			hit100 = t0
		if i % 240 == 0:
			print("MEASURE trace t=%.1f kmh=%.1f z=%.0f fwdspeed=%.1f steer=%.2f" % [t0, car.speed_kmh, car.global_position.z, car.linear_velocity.dot( - car.global_transform.basis.z), car.steering])
	print("MEASURE accel_0_100_s ", hit100)
	print("MEASURE top_speed_kmh ", vmax)


	var dist: = 0.0
	var btime: = 0.0
	var v0: float = car.speed_kmh
	var decel_max: = 0.0
	Input.action_release("accelerate")
	Input.action_press("brake")
	var prev: float = car.speed_kmh
	for i in range(60 * 12):
		await get_tree().physics_frame
		var d: float = 1.0 / 60.0
		dist += car.linear_velocity.length() * d
		btime += d
		var dv: float = (prev - car.speed_kmh) / d
		decel_max = max(decel_max, dv)
		prev = car.speed_kmh
		if i % 30 == 0:
			print("MEASURE btrace v=%.1f brake=%.0f eng=%.0f axis=%.2f" % [car.speed_kmh, car.brake, car.engine_force, car._brake_axis])
		if car.linear_velocity.dot( - car.global_transform.basis.z) < 0.3:
			break
	Input.action_release("brake")
	print("MEASURE brake_from_kmh ", v0)
	print("MEASURE brake_distance_m ", dist)
	print("MEASURE brake_time_s ", btime)
	print("MEASURE brake_peak_decel_g ", decel_max / 9.81 / 3.6)


	car.global_transform = Transform3D(Basis(Vector3.UP, PI), city.spawn_point() + Vector3(0, 0, -150))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _frames(30)
	Input.action_press("accelerate")
	await _frames(120)
	Input.action_press("steer_right")
	await _frames(30)
	print("MEASURE steer_lock_deg_low_speed ", rad_to_deg(car.steering))
	Input.action_release("steer_right")
	await _frames(30)
	Input.action_press("accelerate")
	await _frames(60 * 6)
	Input.action_press("steer_right")
	await _frames(30)
	print("MEASURE yaw_rate_dps ", rad_to_deg(car.angular_velocity.y), " heading_fwd ", - car.global_transform.basis.z)
	print("MEASURE steer_lock_deg_at_speed ", rad_to_deg(car.steering), " speed_kmh ", car.speed_kmh)
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	car.engine_force = 0.0
	car.set_driver(false)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO


	player.cam = null
	player.global_position = city.spawn_point() + Vector3(3.0, 0.4, 150.0)
	player.rotation.y = 0.0
	await _frames(30)
	print("MEASURE ped_height ", Spec.PED_HEIGHT, " radius ", Spec.PED_RADIUS)

	Input.action_press("accelerate")
	await _frames(120)
	print("MEASURE jog_speed_ms ", player.speed_now)
	Input.action_release("accelerate")
	await _frames(30)

	if pad != null:
		pad.move_vec = Vector2(0, 0.4)
	await _frames(120)
	print("MEASURE walk_speed_ms ", player.speed_now)
	if pad != null:
		pad.move_vec = Vector2.ZERO
	await _frames(30)

	Input.action_press("accelerate")
	Input.action_press("sprint")
	for k in range(5):
		await _frames(30)
		print("MEASURE sprint_trace ", player.speed_now, " stam ", player.stamina, " sprinting ", player.sprinting, " pos ", player.global_position, " floor ", player.is_on_floor(), " ", player.dbg, " carbasisz ", car.global_transform.basis.z)
	print("MEASURE sprint_speed_ms ", player.speed_now)
	print("MEASURE sprint_distance_m ", player.distance_sprinted)
	var stamina_used: float = 100.0 - player.stamina
	Input.action_release("sprint")
	Input.action_release("accelerate")
	await _frames(20)


	player.stamina = 100.0
	player._exhausted = false
	await _frames(5)
	Input.action_press("accelerate")
	Input.action_press("sprint")
	var sprint_t: = 0.0
	for i in range(60 * 20):
		await get_tree().physics_frame
		sprint_t += 1.0 / 60.0
		if player.stamina <= 0.0:
			break
	Input.action_release("sprint")
	Input.action_release("accelerate")
	print("MEASURE sprint_capacity_s ", sprint_t)
	print("MEASURE stamina_at_measure ", stamina_used)


	await _frames(30)
	player.stamina = 100.0
	var y0: float = player.global_position.y
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var apex: = y0
	for i in range(90):
		await get_tree().physics_frame
		apex = max(apex, player.global_position.y)
	print("MEASURE jump_apex_m ", apex - y0)

	var stats: = get_node_or_null("/root/Stats")
	if stats != null:
		print("MEASURE stats ", stats.values)
		print("MEASURE sprint_capacity_from_stat ", stats.sprint_capacity())
		print("MEASURE grip_multiplier ", stats.grip_multiplier())
	get_tree().quit()

func _run_driveshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots5")
	game_active = true
	hud.visible = false
	map.set_process(false)
	map.visible = false
	var pad_ui5: = get_node_or_null("/root/Pad")
	if pad_ui5 != null:
		pad_ui5.visible = false
	await _frames(30)
	player.enter_car()
	await _frames(30)
	var fcam: = Camera3D.new()
	fcam.far = 3000.0
	fcam.fov = 50.0
	add_child(fcam)
	var b: = car.global_transform.basis
	var head: Vector3 = car.global_position + b * Vector3(-0.36, 0.45, 0.1)
	var offs: Array[Vector3] = [Vector3(-3.2, 0.9, 0.2), Vector3(-2.2, 1.9, 2.4), Vector3(0.0, 2.4, -3.0)]
	for i in range(offs.size()):
		fcam.global_position = car.global_position + b * offs[i]
		fcam.look_at(head)
		fcam.current = true
		await _frames(15)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots5/drive%d.png" % i)
	print("DRIVESHOT done driver_visible=", car.driver_rig.visible)
	get_tree().quit()


func _run_movetest() -> void :
	print("== movetest (ticks at 60 Hz) ==")
	var pad: = get_node("/root/Pad")
	game_active = true
	player.global_position = Vector3(60, 0.3, 60)
	player.rotation.y = 0.0
	cam.snap = true
	await _frames(60)
	var flo: = 0
	var ticks: = 0
	pad.move_vec = Vector2(0, 1)
	var t_walk: = -1
	var t_jog: = -1
	var p0: Vector3 = player.global_position
	for i in range(240):
		await get_tree().physics_frame
		ticks += 1
		if not player.is_on_floor():
			flo += 1
		var v: float = player.speed_now
		if t_walk < 0 and v >= 1.5:
			t_walk = ticks
		if t_jog < 0 and v >= 4.0:
			t_jog = ticks
	print("FOOT accel: ticks_to_1.5ms=", t_walk, " ticks_to_4.0ms=", t_jog, " speed_after_4s=", snappedf(player.speed_now, 0.01), " off_floor_ticks=", flo, " of 240 dist_m=", snappedf(player.global_position.distance_to(p0), 0.1))
	pad.move_vec = Vector2.ZERO
	var p1: Vector3 = player.global_position
	var t_stop: = -1
	for i in range(120):
		await get_tree().physics_frame
		if t_stop < 0 and player.speed_now < 0.05:
			t_stop = i + 1
	print("FOOT stop: ticks_to_stop=", t_stop, " slide_m=", snappedf(player.global_position.distance_to(p1), 0.01))
	# camera following: hold stick right for 3 s, compare heading, camera yaw
	for dirv in [Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		player.global_position = Vector3(60, 0.3, 60)
		player.rotation.y = 0.0
		cam.snap = true
		await _frames(30)
		pad.move_vec = dirv
		var p2: Vector3 = player.global_position
		await _frames(180)
		var cf: Vector3 = - cam.global_transform.basis.z
		var cam_yaw: float = atan2(-cf.x, -cf.z)
		var moved: Vector3 = player.global_position - p2
		var travel_yaw: float = atan2(-moved.x, -moved.z)
		var rel: float = rad_to_deg(wrapf(travel_yaw - cam_yaw, -PI, PI))
		print("CAM foot stick=", dirv, " travel_vs_camera_deg=", snappedf(rel, 0.1), " (0 = running away from camera view, 180 = toward camera) moved_m=", snappedf(moved.length(), 0.1), " cam_dist_m=", snappedf(cam.global_position.distance_to(player.global_position), 2))
		pad.move_vec = Vector2.ZERO
		await _frames(30)
	# pad layout at this viewport
	var sz: = get_viewport().get_visible_rect().size
	print("PAD viewport=", sz, " aspect=", snappedf(sz.x / sz.y, 0.001))
	print("PAD foot stick centre=", pad._stick_center, " radius=", pad._stick_radius, " run=", pad._gas, " jump=", pad._brake, " enter=", pad._hand)
	for off in [Vector2(2, 0), Vector2(6, 0), Vector2(12, 0), Vector2(30, 0)]:
		pad._touches = {0: {"zone": "steer", "pos": pad._stick_center + off, "start": pad._stick_center}}
		pad._update()
		print("PAD deadzone drag_px=", off.x, " move_vec=", pad.move_vec)
	pad._stick_origin = Vector2(300, 400)
	pad._touches = {0: {"zone": "steer", "pos": Vector2(300, 400) + Vector2(3, 0), "start": Vector2(300, 400)}}
	pad._update()
	print("PAD floating-start touch at (300,400) drag 3px -> move_vec=", pad.move_vec, " (drawn stick is fixed at ", pad._stick_center, ")")
	pad._touches = {}
	pad._update()
	# car: steer response on a clear road at two speeds, and camera lag
	player.enter_car()
	await _frames(30)
	# a clear lane: one road centre offset by 4 m (roads have a 2 m median on the centre line)
	var lane_x: float = city.road_x(4) + 4.0
	var lane_z: float = - city.half + 40.0
	for kmh in [20.0, 60.0, 95.0]:
		car.global_transform = Transform3D(Basis(), Vector3(lane_x, 1.0, lane_z))
		car.rotation.y = PI
		var fwd: Vector3 = - car.global_transform.basis.z
		car.linear_velocity = fwd * (kmh / 3.6)
		car.angular_velocity = Vector3.ZERO
		car.steering = 0.0
		pad.throttle = 0.45
		pad.steer = 0.0
		cam.snap = true
		await _frames(45)
		var cd0: float = cam.global_position.distance_to(car.global_position)
		pad.steer = 1.0
		# settle first, then measure the steady state so the steering ramp is not in the number
		for i in range(30):
			await get_tree().physics_frame
		var y0: float = car.rotation.y
		var s_max: = 0.0
		var v0: float = car.linear_velocity.length()
		for i in range(30):
			await get_tree().physics_frame
			s_max = maxf(s_max, absf(car.steering))
		var dy: float = rad_to_deg(wrapf(car.rotation.y - y0, -PI, PI))
		var v_now: float = car.linear_velocity.length() * 3.6
		var radius: float = (v0 + car.linear_velocity.length()) * 0.5 / maxf(absf(deg_to_rad(dy)) / 0.5, 0.001)
		print("CAR steer at ", int(kmh), " km/h: lock_deg=", snappedf(rad_to_deg(s_max), 1.0), " yaw_rate_deg_s=", snappedf(dy / 0.5, 1.0), " radius_m=", snappedf(radius, 0.1), " speed_end=", snappedf(v_now, 1.0), " km/h  cam_dist_m=", snappedf(cd0, 0.01))
		pad.steer = 0.0
		pad.throttle = 0.0
		await _frames(20)
	# camera lag in a straight line at speed
	car.global_transform = Transform3D(Basis(), Vector3(lane_x, 1.0, lane_z))
	car.rotation.y = PI
	car.linear_velocity = - car.global_transform.basis.z * 26.0
	pad.throttle = 0.45
	pad.steer = 0.0
	cam.snap = true
	await _frames(60)
	print("CAM straight 94 km/h: cam_dist_m=", snappedf(cam.global_position.distance_to(car.global_position), 0.01), " rest_m=", snappedf(Vector2(7.6, 3.3).length(), 0.01))
	pad.throttle = 0.0
	get_tree().quit()


func _run_padshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/pad")
	var pad: = get_node("/root/Pad")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.mode = "foot"
	pad.in_car = false
	pad._touches = {}
	pad._update()
	await _frames(30)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/pad/foot.png")
	# a real in-car frame: get in through the game's own path so the pad and the
	# camera switch the way they do for him, not by forcing the mode
	car.global_position = player.global_position + Vector3(2.0, 0.2, 0.0)
	car.linear_velocity = Vector3.ZERO
	player.enter_car()
	await _frames(30)
	pad.steer = 0.35
	pad.throttle = 1.0
	pad._update()
	await _frames(10)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/pad/drive.png")
	get_tree().quit()

func _grab(path: String) -> void :
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(path)

## Does a drag turn the camera in each mode, and does the camera stay where he
## left it? Numbers first, frames second: a drag is only "working" if the yaw
## the camera uses actually changed and is still changed a second later.
## the direction the picture points, in degrees, from the camera's own basis
func _view_yaw() -> float:
	var f: Vector3 = -cam.global_transform.basis.z
	return atan2(f.x, -f.z) * -1.0

func _run_camdrag() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/camdrag")
	var pad: = get_node("/root/Pad")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	var s: Vector2 = get_viewport().get_visible_rect().size

	if "--camcar" in OS.get_cmdline_user_args():
		await _camdrag_car(pad, s)
		print("CAMDRAG done")
		get_tree().quit()
		return
	# ---------------- on foot ----------------
	pad.mode = "foot"
	pad.in_car = false
	pad._touches = {}
	pad._update()
	player.global_position = Vector3(city.road_x(4) + 2.0, 0.4, - city.half + 80.0)
	player.rotation.y = 0.0
	cam.set_target(player)
	cam.snap_now()
	await _frames(18)
	# walk forward with the real stick: hold a touch in the left half and pull up
	var stick: Vector2 = pad._stick_center
	_touch(stick, 7, true)
	await _frames(4)
	_drag(stick + Vector2(0.0, -110.0), 7)
	await _frames(14)
	_grab("/tmp/camdrag/foot_0_before.png")
	var yaw_a: float = cam._yaw
	var view_0: float = rad_to_deg(_view_yaw())
	# now drag the look on the right half, the way a thumb would
	var lp: Vector2 = Vector2(s.x * 0.78, s.y * 0.42)
	_touch(lp, 8, true)
	await _frames(2)
	for k in range(8):
		lp += Vector2(14.0, 0.0)
		_drag(lp, 8)
		await _frames(2)
	_touch(lp, 8, false)
	await _frames(3)
	var yaw_b: float = cam._yaw
	var view_a: float = rad_to_deg(_view_yaw())
	var pitch_a: float = rad_to_deg(asin(clampf((- cam.global_transform.basis.z).y, -1.0, 1.0)))
	# the same drag downwards, on the same spot, so the vertical axis is measured
	# rather than assumed to be right because the horizontal was wrong
	var lp2: Vector2 = lp
	_touch(lp2, 9, true)
	await _frames(2)
	for k in range(8):
		lp2 += Vector2(0.0, 14.0)
		_drag(lp2, 9)
		await _frames(2)
	_touch(lp2, 9, false)
	await _frames(3)
	var pitch_b: float = rad_to_deg(asin(clampf((- cam.global_transform.basis.z).y, -1.0, 1.0)))
	_grab("/tmp/camdrag/foot_1_after_drag.png")
	await _frames(45)
	var yaw_c: float = cam._yaw
	_grab("/tmp/camdrag/foot_2_plus1s.png")
	_touch(stick + Vector2(0.0, -110.0), 7, false)
	await _frames(6)
	print("FOOTDRAG yaw_before_deg=", snappedf(rad_to_deg(yaw_a), 0.1),
		" yaw_after_drag_deg=", snappedf(rad_to_deg(yaw_b), 0.1),
		" yaw_plus1s_deg=", snappedf(rad_to_deg(yaw_c), 0.1),
		" player_yaw_deg=", snappedf(rad_to_deg(player.rotation.y), 0.1),
		" speed=", snappedf(float(player.speed_now), 0.1),
		" view_yaw_before_deg=", snappedf(view_0, 0.1),
		" view_yaw_after_deg=", snappedf(view_a, 0.1),
		" view_turned_deg=", snappedf(wrapf(view_a - view_0, -180.0, 180.0), 0.1),
		" view_pitch_before_deg=", snappedf(pitch_a, 0.1),
		" view_pitch_after_deg=", snappedf(pitch_b, 0.1),
		" view_pitched_deg=", snappedf(pitch_b - pitch_a, 0.1))

	if "--camfoot" in OS.get_cmdline_user_args():
		print("CAMDRAG done")
		get_tree().quit()
		return
	await _camdrag_car(pad, s)
	print("CAMDRAG done")
	get_tree().quit()

func _camdrag_car(pad: Node, s: Vector2) -> void :
	# ---------------- in the car ----------------
	pad._touches = {}
	pad._update()
	var lane_x: float = city.road_x(4) + 4.0
	car.global_transform = Transform3D(Basis(), Vector3(lane_x, 1.0, - city.half + 120.0))
	car.rotation.y = PI
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_position = player.global_position + Vector3(2.0, 0.2, 0.0)
	player.enter_car()
	await _frames(16)
	# hold the gas pedal with a real touch
	var gp: Vector2 = pad._gas
	_touch(gp, 9, true)
	await _frames(40)
	_grab("/tmp/camdrag/car_0_before.png")
	var off_a: float = cam._car_yaw_off
	var car_view_a: float = rad_to_deg(_view_yaw())
	var steer_a: float = pad.steer
	# drag where his thumb actually is in the car: left of centre, above the bar
	var cp: Vector2 = Vector2(s.x * 0.19, s.y * 0.40)
	_touch(cp, 10, true)
	await _frames(2)
	for k in range(8):
		cp += Vector2(14.0, 0.0)
		_drag(cp, 10)
		await _frames(2)
	_touch(cp, 10, false)
	await _frames(3)
	var off_b: float = cam._car_yaw_off
	var car_view_b: float = rad_to_deg(_view_yaw())
	var steer_b: float = pad.steer
	_grab("/tmp/camdrag/car_1_after_drag.png")
	await _frames(45)
	var off_c: float = cam._car_yaw_off
	_grab("/tmp/camdrag/car_2_plus1s.png")
	_touch(gp, 9, false)
	await _frames(6)
	print("CARDRAG yaw_off_before_deg=", snappedf(rad_to_deg(off_a), 0.1),
		" yaw_off_after_drag_deg=", snappedf(rad_to_deg(off_b), 0.1),
		" yaw_off_plus1s_deg=", snappedf(rad_to_deg(off_c), 0.1),
		" steer_before=", snappedf(steer_a, 0.01), " steer_after=", snappedf(steer_b, 0.01),
		" speed_kmh=", snappedf(float(car.speed_kmh), 1.0),
		" car_view_turned_deg=", snappedf(wrapf(car_view_b - car_view_a, -180.0, 180.0), 0.1))

## خروج is refused above 8 km/h. Show the button in both states so the reason is
## visible instead of the press just doing nothing.
func _run_exitdim() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/exitdim")
	var pad: = get_node("/root/Pad")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	car.global_position = player.global_position + Vector3(2.0, 0.2, 0.0)
	car.linear_velocity = Vector3.ZERO
	player.enter_car()
	await _frames(14)
	pad.throttle = 0.0
	await _frames(10)
	print("EXITDIM stopped kmh=", snappedf(float(car.speed_kmh), 0.1))
	_grab("/tmp/exitdim/stopped.png")
	pad.throttle = 1.0
	await _frames(45)
	print("EXITDIM moving kmh=", snappedf(float(car.speed_kmh), 0.1))
	_grab("/tmp/exitdim/moving.png")
	pad.throttle = 0.0
	await _frames(10)
	print("EXITDIM done")
	get_tree().quit()

## Frames for the explainer video, captured as the build actually looks: no
## diagnostics panel, the real HUD, the real chase camera, the real pad.
func _run_vidframes() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/vid")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true

	# e + f: the mission card and the HUD, at the spawn point he actually starts at
	pad.in_car = false
	pad.set_mode("foot")
	car.global_position = city.spawn_point() + Vector3(9.0, 0.6, 14.0)
	car.linear_velocity = Vector3.ZERO
	player.global_position = city.spawn_point()
	player.rotation.y = PI
	cam.set_target(player)
	cam.snap_now()
	await _frames(14)
	_grab("/tmp/vid/hud_mission.png")
	print("VIDFRAMES stage=", Story.stage, " money=", Story.money,
		" objective=", Story.objective_text() if Story.has_method("objective_text") else "-")

	# b: walking on a pavement, third person, through the real chase camera
	player.global_position = Vector3(city.road_x(5) + 9.0, 0.4, - city.half + 300.0)
	player.rotation.y = PI
	cam.set_target(player)
	cam.snap_now()
	await _frames(10)
	var stick: Vector2 = pad._stick_center
	_touch(stick, 3, true)
	await _frames(3)
	_drag(stick + Vector2(0.0, -100.0), 3)
	await _frames(12)
	_grab("/tmp/vid/foot_pavement.png")
	_touch(stick + Vector2(0.0, -100.0), 3, false)
	await _frames(3)

	# c: in the car, driving, with the in-car controls on screen
	car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 4.0, 1.0, - city.half + 220.0))
	car.rotation.y = PI
	car.linear_velocity = Vector3(0.0, 0.0, - 9.0)
	car.angular_velocity = Vector3.ZERO
	car.global_position = player.global_position + Vector3(2.0, 0.2, 0.0)
	player.enter_car()
	await _frames(6)
	pad.throttle = 1.0
	await _frames(12)
	_grab("/tmp/vid/car_drive.png")
	print("VIDFRAMES car_kmh=", snappedf(float(car.speed_kmh), 1.0), " pad_mode=", pad.mode)
	pad.throttle = 0.0

	# a: the city from up high over a street with traffic in it
	var hi: = Camera3D.new()
	hi.fov = 62.0
	hi.far = 1600.0
	add_child(hi)
	hi.global_position = Vector3(city.road_x(4) - 26.0, 42.0, - city.half + 400.0)
	hi.look_at(Vector3(city.road_x(4) + 40.0, 2.0, - city.half + 150.0), Vector3.UP)
	hi.current = true
	await _frames(10)
	_grab("/tmp/vid/city_high.png")
	hi.global_position = Vector3(city.road_x(5) + 2.0, 15.0, - city.half + 330.0)
	hi.look_at(Vector3(city.road_x(5) + 2.0, 6.0, - city.half + 40.0), Vector3.UP)
	await _frames(8)
	_grab("/tmp/vid/city_avenue.png")
	hi.queue_free()

	# d: the showroom floor, names and prices over the cars
	if not shop_cars.is_empty():
		var target: Vector3 = shop_cars[0]["pos"]
		player.exit_car()
		await _frames(3)
		player.in_car = false
		player.global_position = target + Vector3(-1.6, 0.6, 2.4)
		player.rotation.y = atan2(1.6, -2.4)
		cam.set_target(player)
		cam.snap_now()
		await _frames(14)
		_grab("/tmp/vid/showroom.png")
		# a free camera inside the room: the floor, the cars and the boards, no
		# body in the way
		var sc: = Camera3D.new()
		sc.fov = 68.0
		sc.far = 300.0
		add_child(sc)
		sc.global_position = Vector3(target.x + 1.0, 2.0, target.z + 6.6)
		sc.look_at(Vector3(target.x + 1.0, 0.9, target.z - 1.0), Vector3.UP)
		sc.current = true
		await _frames(10)
		_grab("/tmp/vid/showroom_hero.png")
		sc.queue_free()
		# standing back on the floor so several boards read at once
		var mid: Vector3 = target
		if shop_cars.size() > 1:
			mid = (target + (shop_cars[1]["pos"] as Vector3)) * 0.5
		player.global_position = mid + Vector3(0.0, 0.6, 5.4)
		player.rotation.y = PI
		cam.set_target(player)
		cam.snap_now()
		await _frames(14)
		_grab("/tmp/vid/showroom_wide.png")
		print("VIDFRAMES shop_pos=", shop_cars.map(func(x): return x["pos"]), " player=", player.global_position)
		print("VIDFRAMES showroom_cars=", shop_cars.size())
	var lf: Node3D = null
	for ch in city.get_children():
		if ch.get("car_mms") != null:
			lf = ch
	if lf != null:
		print("VIDFACTS districts=", city.district_counts, " blocks=", city.GRID * city.GRID,
			" traffic_cars=", (lf.cars as Array).size(), " traffic_models=", (lf.car_mms as Dictionary).size(),
			" peds=", (lf.peds as Array).size())
	else:
		print("VIDFACTS districts=", city.district_counts, " life=null")
	print("VIDFRAMES done")
	get_tree().quit()

## The camera questions, answered with numbers instead of a slow film: does a
## drag reach the camera in the car, and does the camera stay where he left it?
func _run_camlogic() -> void :
	var pad: = get_node("/root/Pad")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	var s: Vector2 = get_viewport().get_visible_rect().size

	# 1. where does a thumb on the left of the screen land in each mode?
	for m in ["foot", "drive"]:
		pad.set_mode(String(m))
		var pts: = [Vector2(s.x * 0.19, s.y * 0.40), Vector2(s.x * 0.10, s.y * 0.55),
			Vector2(s.x * 0.25, s.y * 0.75), Vector2(s.x * 0.78, s.y * 0.40)]
		var out: = []
		for p in pts:
			out.append("%s=%s" % [str(p.round()), pad._zone_at(p)])
		print("ZONES mode=", m, " ", out)

	# 2. does the camera stay where he left it, on foot and in the car?
	pad.set_mode("foot")
	pad._touches = {}
	player.in_car = false
	player.global_position = Vector3(city.road_x(4) + 2.0, 0.4, - city.half + 80.0)
	player.rotation.y = 0.0
	player.set("speed_now", 1.6)
	cam.set_target(player)
	cam.snap_now()
	cam._yaw = deg_to_rad(60.0)
	cam._drag_age = 0.0
	for i in range(90):
		cam._physics_process(1.0 / 60.0)
	print("FOOTKEEP yaw_after_1p5s_deg=", snappedf(rad_to_deg(cam._yaw), 0.1),
		" wanted_deg=60.0 player_yaw_deg=", snappedf(rad_to_deg(player.rotation.y), 0.1))

	player.set("speed_now", 0.0)
	car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 4.0, 1.0, - city.half + 120.0))
	car.rotation.y = PI
	player.enter_car()
	car.linear_velocity = Vector3(0.0, 0.0, - 9.0)
	cam._car_yaw_off = deg_to_rad(60.0)
	cam._drag_age = 0.0
	for i in range(90):
		cam._physics_process(1.0 / 60.0)
	print("CARKEEP yaw_off_after_1p5s_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1),
		" wanted_deg=60.0 speed_ms=", snappedf(car.linear_velocity.length(), 0.1))
	print("CAMLOGIC done")
	get_tree().quit()

## The same two questions, as frames: a drag on foot and a drag in the car, and
## whether the camera is still where he left it a moment later.
func _run_camshots() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/camshot")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	var s: Vector2 = get_viewport().get_visible_rect().size

	# on foot: drag the camera off his shoulder, then walk
	pad.set_mode("foot")
	pad._touches = {}
	player.in_car = false
	player.global_position = Vector3(city.road_x(5) + 9.0, 0.4, - city.half + 300.0)
	player.rotation.y = PI
	cam.set_target(player)
	cam.snap_now()
	await _frames(10)
	var lp: Vector2 = Vector2(s.x * 0.78, s.y * 0.40)
	_touch(lp, 8, true)
	await _frames(2)
	for k in range(9):
		lp += Vector2(14.0, 0.0)
		_drag(lp, 8)
		await _frames(1)
	_touch(lp, 8, false)
	await _frames(3)
	var y0: float = cam._yaw
	var stick: Vector2 = pad._stick_center
	_touch(stick, 7, true)
	await _frames(2)
	_drag(stick + Vector2(0.0, -110.0), 7)
	await _frames(16)
	_grab("/tmp/camshot/foot_angle.png")
	await _frames(30)
	_grab("/tmp/camshot/foot_angle_later.png")
	_touch(stick + Vector2(0.0, -110.0), 7, false)
	print("CAMSHOT foot yaw_after_drag_deg=", snappedf(rad_to_deg(y0), 0.1),
		" yaw_now_deg=", snappedf(rad_to_deg(cam._yaw), 0.1),
		" player_yaw_deg=", snappedf(rad_to_deg(player.rotation.y), 0.1))
	await _frames(4)

	# in the car: drag on the left, where the camera had no zone at all before
	car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 4.0, 1.0, - city.half + 220.0))
	car.rotation.y = PI
	car.linear_velocity = Vector3(0.0, 0.0, - 9.0)
	car.angular_velocity = Vector3.ZERO
	car.global_position = player.global_position + Vector3(2.0, 0.2, 0.0)
	player.enter_car()
	await _frames(8)
	var gp: Vector2 = pad._gas
	_touch(gp, 9, true)
	await _frames(14)
	_grab("/tmp/camshot/car_straight.png")
	var off0: float = cam._car_yaw_off
	var cp: Vector2 = Vector2(s.x * 0.19, s.y * 0.40)
	_touch(cp, 10, true)
	await _frames(2)
	for k in range(9):
		cp += Vector2(14.0, 0.0)
		_drag(cp, 10)
		await _frames(1)
	_touch(cp, 10, false)
	await _frames(3)
	_grab("/tmp/camshot/car_orbit.png")
	var off1: float = cam._car_yaw_off
	await _frames(30)
	_grab("/tmp/camshot/car_orbit_later.png")
	_touch(gp, 9, false)
	print("CAMSHOT car yaw_off_before_deg=", snappedf(rad_to_deg(off0), 0.1),
		" after_drag_deg=", snappedf(rad_to_deg(off1), 0.1),
		" now_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1),
		" kmh=", snappedf(float(car.speed_kmh), 1.0),
		" steer=", snappedf(pad.steer, 0.01))
	print("CAMSHOT done")
	get_tree().quit()

## Can he still drive with the camera swung right round? Frames at 90 degrees
## off the car, moving, so the judgement is made on what he would see.
## Does the gentle return actually behave: does it wait for his hand to be off
## the screen, does a held drag still keep its angle, and does it come back.
## Does the surface merge actually keep the car intact? Compares every traffic
## and parked model before and after MeshFlat.flat(): surface count, vertex
## count, bounding box, and whether uv, normal and tangent survived. A changed
## box or a dropped uv array is the kind of thing that shows up as a bent car.
## Walk up to a car parked on a street, press the button he would press, and
## drive it. Prints what the city holds, what the prompt says, whether the car
## leaves the street, and how far it drives away from the bay.
## The big end of the street cars: a bus and a van, because the body is fitted
## from the model's own box and the driver still sits at the sedan's seat.
## One car at a time: a street car he stole, then a showroom car he bought, then
## another street car. Counts what the car is actually drawing each time, which
## is how a body left standing behind another body shows up.
func _body_visibles() -> int:
	var n: = 0
	for ch in car.get_children():
		if ch is Node3D and (ch as Node3D).visible and ch != car.driver_rig:
			var has_mesh: = false
			if ch is MeshInstance3D:
				has_mesh = true
			else:
				for g in ch.find_children("*", "MeshInstance3D", true, false):
					has_mesh = true
					break
			if has_mesh:
				n += 1
	return n

## Do the imported meshes carry generated LODs? A mesh that swaps to a
## simplified copy at distance is the shape of the "deformed, appears suddenly"
## report, and it would hit buildings and cars alike.
## Close on the wheels of a stolen street car, standing and rolling, so the
## question "do they turn" is answered from the frame and not from the code.
## One car body, one fixed camera, so the white speckle can be compared with the
## surface merge on and off. Writes a frame and counts near-white pixels over the
## body, which is the number the comparison turns on.
## What is white on these car meshes? Prints each surface's material and its uv
## range, because a surface that samples one texel of the palette comes out as
## one flat colour, and white is what a missing texture looks like.
## Which surface is the glass? Prints each surface's height range and palette
## colour for two models, so the rule that picks the windows can be checked
## against the shape instead of guessed from a material name.
## Are the merged building meshes sound? For every merged city mesh: how many
## vertices carry no normal, how many normals are not unit length, and how many
## triangles wind against their own normals - the three ways a merge can turn a
## wall into something that shades like a broken shape.
## One wall, up close, with its size and the texture repeats that size produces.
## The walls are quads from add_box with the tile count computed from the box, so
## an unusually big wall gets an unusual number of repeats and can read as a
## smeared or stretched face.
## The mosque minarets, close, from a fixed camera, so a before and an after are
## the same picture. Writes /tmp/minaret/<tag>.png.
## Where did the mosque actually end up? The dome cap is a sphere the city adds
## as a child of itself, so it is findable, and the minarets stand 24 m either
## side of it. Prints both that and where the mosque's own code says it is.
## One mesh on its own: everything hidden except the merged mesh that carries the
## mosque, so the tower either shows up or it does not.
## The minaret from the pavement, at the height and angle a person would see it,
## so a before and an after are the same picture and it is his view, not a
## diagnostic one.
## The sudden pop-in: walk the player round the near ring and count the frames
## where a block inside LOD_NEAR is drawing nothing at all - the far mesh hidden
## and the kit not there yet. That is the shape of "it appears suddenly": a block
## with a hole in it until its kit is finished.
## The switch itself: one block, one fixed camera, and the player standing just
## outside and just inside the near ring. The camera does not move, so anything
## that changes between the two frames is the block changing shape as the LOD
## hands over - which is what "it appears suddenly" looks like.
## Dissolve on and off, same run, same path: cross one block's near-ring boundary
## again and again with the camera fixed, and record frame times for both modes.
## Also writes a short sequence of frames through one handover.
func _run_dissolve() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/diss")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var grp: String = ""
	var cen: Vector3 = Vector3.ZERO
	for g in city.lod_groups.keys():
		grp = String(g)
		cen = city.lod_centres.get(g, Vector3.ZERO)
		break
	cam.make_current()
	cam.set_physics_process(false)
	cam.global_position = cen + Vector3(0.0, 30.0, 110.0)
	cam.look_at(cen + Vector3(0.0, 8.0, 0.0), Vector3.UP)
	var far_d: float = city.LOD_NEAR + 6.0
	var in_d: float = city.LOD_NEAR - 10.0
	for mode in [false, true]:
		city.lod_dissolve = mode
		var tag: String = "on" if mode else "off"
		var worst: float = 0.0
		var total: float = 0.0
		var n: int = 0
		for crossing in range(6):
			player.global_position = cen + Vector3(far_d, 1.2, 0.0)
			for k in range(4):
				var t0: int = Time.get_ticks_usec()
				await get_tree().process_frame
				var dt: float = float(Time.get_ticks_usec() - t0) / 1000.0
				if crossing > 0:
					worst = maxf(worst, dt)
					total += dt
					n += 1
			player.global_position = cen + Vector3(in_d, 1.2, 0.0)
			for k in range(6):
				var t1: int = Time.get_ticks_usec()
				await get_tree().process_frame
				var dt2: float = float(Time.get_ticks_usec() - t1) / 1000.0
				if crossing > 0:
					worst = maxf(worst, dt2)
					total += dt2
					n += 1
				if mode and crossing == 2 and k < 4:
					_grab("/tmp/diss/seq_%d.png" % k)
		print("DISSOLVE dissolve=", tag, " frames=", n, " mean_ms=", snappedf(total / maxf(1.0, float(n)), 0.1), " worst_ms=", snappedf(worst, 0.1))
	print("DISSOLVE done")
	get_tree().quit()

var _ts_dir: = ""

func _ts_grab(i: int) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [_ts_dir, i])

func _ts_rate() -> void:
	await _frames(4)
	var t0: = Time.get_ticks_usec()
	await _frames(4)
	var dt: = float(Time.get_ticks_usec() - t0) / 4.0 / 1000000.0
	Engine.time_scale = clampf((1.0 / 20.0) / maxf(dt, 0.0001), 0.004, 1.0)
	print("TEASER dt=%.3f time_scale=%.4f" % [dt, Engine.time_scale])

func _dump_ctl(n: Node, depth: int) -> void :
	# name every Control near the top of the frame, by name and rect, so a stray
	# widget can be identified instead of hunted through draw code
	for c in n.get_children():
		if c is Control:
			var ctl: Control = c
			var gp: Vector2 = ctl.global_position
			var sz: Vector2 = ctl.size
			if gp.y < 220.0:
				var t: String = ""
				if ctl is Label:
					t = (ctl as Label).text
				print("HUDNODE d=", depth, " ", ctl.name, " pos=(", snappedf(gp.x, 0.1), ",", snappedf(gp.y, 0.1), ") size=(", snappedf(sz.x, 0.1), ",", snappedf(sz.y, 0.1), ") vis=", ctl.visible, " txt=", t)
		_dump_ctl(c, depth + 1)

func _ts_rate30() -> void:
	await _frames(4)
	var t0: = Time.get_ticks_usec()
	await _frames(4)
	var dt: = float(Time.get_ticks_usec() - t0) / 4.0 / 1000000.0
	Engine.time_scale = clampf((1.0 / 30.0) / maxf(dt, 0.0001), 0.004, 1.0)
	print("TRAILER dt=%.3f time_scale=%.4f" % [dt, Engine.time_scale])

func _ts_clip(tag: String, n: int) -> void:
	_ts_dir = "/tmp/teaser/" + tag
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	var t0: = Time.get_ticks_msec()
	for i in range(n):
		await _ts_grab(i)
	print("TEASER clip=%s frames=%d ms=%d calls=%d prims=%d" % [tag, n, Time.get_ticks_msec() - t0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])

func _run_teaser() -> void :
	var stage: = "room"
	for a in OS.get_cmdline_user_args():
		var arg1: String = a.trim_prefix("--")
		if arg1.begins_with("stage="):
			stage = arg1.substr(6)
	DirAccess.make_dir_recursive_absolute("/tmp/teaser")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	hud._fps_lbl.visible = false
	hud._frame_lbl.visible = false
	# nothing in a clip carries a number he did not ask for: the speed readout and
	# the green "new mission" toast come off for the capture
	hud.clean_capture = true
	hud._banner.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 400:
		guard += 1
		await get_tree().process_frame
	await _frames(6)
	pad.ui_enabled = true
	# indoor cost, from the room the player starts in
	await RenderingServer.frame_post_draw
	print("TEASER indoor calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_ts_dir = "/tmp/teaser/room"
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	await _ts_grab(0)
	var c1: = Camera3D.new()
	c1.far = 60.0
	c1.fov = 70.0
	add_child(c1)
	var ro: Vector3 = Vector3.ZERO
	if places.rooms.has("apartment"):
		ro = (places.rooms["apartment"] as Node3D).global_position
	c1.global_position = ro + Vector3(-4.6, 2.0, -3.4)
	c1.look_at(ro + Vector3(2.6, 0.7, 2.6), Vector3.UP)
	c1.current = true
	await _ts_grab(1)
	c1.global_position = ro + Vector3(-4.9, 1.7, 3.6)
	c1.look_at(ro + Vector3(3.4, 0.9, -2.6), Vector3.UP)
	await _ts_grab(2)
	c1.global_position = ro + Vector3(4.4, 1.9, 4.2)
	c1.look_at(ro + Vector3(-3.0, 0.8, -3.4), Vector3.UP)
	await _ts_grab(3)
	c1.queue_free()
	await get_tree().process_frame
	cam.make_current()
	if stage == "room":
		print("TEASER room done")
		get_tree().quit()
		return
	# clip a: walk to a parked car, get in, pull away
	var idx: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "city-taxi":
			idx = i
			break
	if idx < 0:
		idx = 0
	var spot: Vector3 = city.parked_table[idx]["pos"]
	player.global_position = Vector3(spot.x, spot.y + 0.3, spot.z + 10.0)
	# yaw 0 walks toward -z, which is where the parked car is from here
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	await _frames(4)
	await _ts_rate()
	pad.move_vec = Vector2(0.0, -1.0)
	_ts_dir = "/tmp/teaser/a"
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	var fa: int = 0
	for i in range(34 if stage == "a" else 0):
		await _ts_grab(fa)
		fa += 1
	pad.move_vec = Vector2.ZERO
	await _frames(2)
	if stage == "a":
		Input.action_press("interact")
		await _frames(2)
		Input.action_release("interact")
	for i in range(10 if stage == "a" else 0):
		await _ts_grab(fa)
		fa += 1
	pad.throttle = 1.0
	for i in range(32 if stage == "a" else 0):
		await _ts_grab(fa)
		fa += 1
	pad.throttle = 0.0
	print("TEASER a frames=", fa, " in_car=", player.in_car, " pos=", player.global_position, " car_spot=", spot)
	if stage == "a":
		print("TEASER stage a done")
		get_tree().quit()
		return
	# clip c: a mission being played, the banner on screen
	Engine.time_scale = 1.0
	if player.in_car:
		Input.action_press("interact")
		await _frames(3)
		Input.action_release("interact")
		await _frames(10)
	Story.stage = 1
	Story._apply_unlocks()
	if player.in_car:
		player.exit_car()
		await _frames(6)
	player.global_position = Vector3(63.5, 0.25, -334.0)
	player.rotation.y = 0.0
	hud._banner.visible = false
	player.velocity = Vector3.ZERO
	cam.snap_now()
	await _frames(6)
	await _ts_rate()
	pad.move_vec = Vector2(0.0, 1.0)
	_ts_dir = "/tmp/teaser/c"
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	for i in range(90 if stage == "c" else 0):
		await _ts_grab(i)
	pad.move_vec = Vector2.ZERO
	print("TEASER c pos=", player.global_position, " stage=", Story.stage)
	if stage == "c":
		print("TEASER stage c done")
		get_tree().quit()
		return
	# clip b: into the showroom, the buy prompt on a car
	Engine.time_scale = 1.0
	if player.in_car:
		player.exit_car()
		await _frames(6)
	var cx: float = city.road_x(6) + 8.0 + 52.0
	player.global_position = Vector3(cx, 0.45, showroom_front_z + 9.0)
	player.rotation.y = PI
	player.velocity = Vector3.ZERO
	cam.snap_now()
	await _frames(6)
	await _ts_rate()
	# move_vec is world space: -z walks toward the showroom front
	pad.move_vec = Vector2(0.0, -1.0)
	_ts_dir = "/tmp/teaser/b"
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	for i in range(62 if stage == "b" else 0):
		await _ts_grab(i)
	pad.move_vec = Vector2.ZERO
	print("TEASER b pos=", player.global_position, " inside=", places.current)
	if stage == "b":
		print("TEASER stage b done")
		get_tree().quit()
		return
	if stage == "door":
		if player.in_car:
			player.exit_car()
			await _frames(6)
		var ro2: Vector3 = (places.rooms["apartment"] as Node3D).global_position
		player.global_position = ro2 + Vector3(0.0, 0.25, 2.2)
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		cam.snap_now()
		await _frames(8)
		await _ts_rate()
		pad.move_vec = Vector2(0.0, 1.0)
		_ts_dir = "/tmp/teaser/door"
		DirAccess.make_dir_recursive_absolute(_ts_dir)
		for i in range(90):
			await _ts_grab(i)
		pad.move_vec = Vector2.ZERO
		print("TEASER door pos=", player.global_position, " place=", places.current)
		get_tree().quit()
		return
	if stage == "res":
		# what the capture actually comes back at, whatever window size it was run in
		await _frames(6)
		print("RES window=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
		for i in range(3):
			var img: = get_viewport().get_texture().get_image()
			print("RES frame=", i, " captured=", img.get_size())
			img.save_png("/tmp/teaser/res_%d.png" % i)
			await _frames(1)
		get_tree().quit()
		return
	if stage == "trailer":
		# cinematic capture for the trailer: no HUD at all on these shots, the
		# camera driven by hand, real speed, one frame per 1/30 s of world time
		var shot: = "1"
		var want_frames: int = 0
		# --hud=on keeps the game's own HUD in frame for the driving shots; the
		# debug fps and frame counters stay off either way
		var show_hud: bool = false
		# --v0=N starts the shot at a cruise speed instead of pulling away from a
		# standstill, because 70 frames is 2.3 s of world time and a car leaving a
		# red light reads as parked in a trailer
		var v0: float = 0.0
		# --thr=N holds a light throttle for shots that must stay on one block
		var thr: float = 1.0
		for a in OS.get_cmdline_user_args():
			var s2: String = a.trim_prefix("--")
			if s2.begins_with("shot="):
				shot = s2.substr(5)
			elif s2.begins_with("frames="):
				want_frames = int(s2.substr(7))
			elif s2.begins_with("hud="):
				show_hud = s2.substr(4) == "on"
			elif s2.begins_with("v0="):
				v0 = float(s2.substr(3))
			elif s2.begins_with("thr="):
				thr = float(s2.substr(4))
		if hud != null:
			hud.visible = show_hud
			if show_hud:
				hud.show_fps = false
				if hud._fps_lbl != null:
					hud._fps_lbl.visible = false
				if hud._frame_lbl != null:
					hud._frame_lbl.visible = false
				if hud._banner != null:
					hud._banner.visible = false
				# an apartment objective over a downtown drive is wrong, and writing a
				# driving objective would be inventing a mission the game does not have
				hud.trailer_mode = true
				# the objective is drawn by the HUD's own canvas item, not by the label,
				# so clearing the text and forcing one redraw is what actually removes it
				if hud._obj != null:
					hud._obj.visible = false
					hud._obj.text = ""
				# this canvas item draws the objective, the hint and the speed block
				# directly with draw_string, so clearing the label text is not enough:
				# the item itself is switched off for these shots
				if hud._left_col != null:
					hud._left_col.visible = false
				if hud._prompt != null:
					hud._prompt.visible = false
				# the walking stamina bar sits above the stat panel with nothing in it
				# while he is driving: an empty trough with no label reads as broken
				if hud._stamina_bg != null:
					hud._stamina_bg.visible = false
				if hud._stamina_fill != null:
					hud._stamina_fill.visible = false
		var padn: Node = get_node_or_null("/root/Pad")
		if padn != null:
			padn.visible = false
		if map != null:
			map.visible = show_hud
			map.set_process(show_hud)
		# where the shot starts: --at=k,z puts him on the k-th street at depth z
		var atx: float = 60.0
		var atz: float = - 300.0
		var atk: int = 5
		for a in OS.get_cmdline_user_args():
			var s3: String = a.trim_prefix("--")
			if s3.begins_with("at="):
				var kv: PackedStringArray = s3.substr(3).split(",")
				if kv.size() == 2:
					atk = int(kv[0])
					atx = city.road_x(atk) + 4.0
					atz = float(kv[1])
		player.global_position = Vector3(atx, 0.25, atz)
		cam.snap_now()
		await _frames(6)
		player.enter_car()
		await _frames(10)
		var car2: Node3D = player.car
		if car2 == null:
			print("TRAILER NO_CAR")
			get_tree().quit()
			return
		# the car node is the game's own car, not a copy of where the player was
		# standing, so the shot's street is set on the car itself
		car2.global_position = Vector3(atx, 0.7, atz)
		# straight down the street: the car spawns a few degrees off the lane and
		# over a long shot that walks it across the centreline and into the kerb
		car2.rotation.y = 0.0
		if "angular_velocity" in car2:
			car2.angular_velocity = Vector3.ZERO
		if "velocity" in car2:
			car2.velocity = Vector3.ZERO
		car2.reset_physics_interpolation()
		await _frames(8)
		# a spawn that lands inside a parked car pushes the player's car through the
		# world and the whole shot renders as an empty grey void, so the spot is
		# checked and moved on until the car is standing on the road
		var spawn_guard: int = 0
		while car2.global_position.y < - 1.0 and spawn_guard < 5:
			spawn_guard += 1
			car2.global_position = Vector3(atx, 0.7, atz + 8.0 * float(spawn_guard))
			if "linear_velocity" in car2:
				car2.linear_velocity = Vector3.ZERO
			car2.reset_physics_interpolation()
			await _frames(8)
			print("TRAILER respawn ", spawn_guard, " car=", car2.global_position)
		print("TRAILER placed car=", car2.global_position, " player=", player.global_position)
		await _ts_rate30()
		# the low quality preset stops drawing shadows 60 m from the camera, which
		# puts a hard tonal band across the road in a long street shot. The trailer
		# uses the game's own high quality distance so the road reads as one surface.
		for l2 in find_children("*", "DirectionalLight3D", true, false):
			(l2 as DirectionalLight3D).directional_shadow_max_distance = 120.0
		cam.set_physics_process(false)
		if v0 > 0.0 and "linear_velocity" in car2:
			car2.linear_velocity = Vector3( - sin(car2.rotation.y), 0.0, - cos(car2.rotation.y)) * v0
		# a long shot at full throttle runs out of this block and into the open
		# junction district: this holds it on the canyon street instead
		pad.throttle = thr
		_ts_dir = "/tmp/trailer/shot" + shot
		DirAccess.make_dir_recursive_absolute(_ts_dir)
		var total: int = want_frames if want_frames > 0 else 150
		# the first captured frame otherwise shows the camera where the game's own
		# rig had it: put the hand camera in place and let a few frames pass before
		# the first grab, or frame 0 of every clip is a different shot
		cam.global_position = car2.global_position - Vector3(sin(car2.rotation.y), 0.0, cos(car2.rotation.y)) * 11.0 + Vector3.UP * 3.0
		cam.look_at(car2.global_position + Vector3.UP)
		await _frames(5)
		if "--trafficprobe" in OS.get_cmdline_user_args():
			var life2: Node3D = null
			for ch in city.get_children():
				if ch.get_script() == LifeScript:
					life2 = ch
					break
			if life2 != null:
				for k in range(0, 9):
					var rx: float = city.road_x(k)
					var zs: Array = []
					for c in life2.cars:
						var cxp: float = float(c["pos"]) if int(c["axis"]) == 0 else float(c["line"]) + float(c["lane"])
						var czp: float = float(c["line"]) + float(c["lane"]) if int(c["axis"]) == 0 else float(c["pos"])
						if absf(cxp - rx) < 6.0:
							zs.append(int(round(czp)))
					zs.sort()
					print("TRAFFIC k=", k, " n=", zs.size(), " z=", zs)
			get_tree().quit()
			return
		if "--hudump" in OS.get_cmdline_user_args():
			await _frames(3)
			print("HUDDUMP trailer_mode=", hud.trailer_mode, " obj_text_len=", hud._obj.text.length(), " hud_vis=", hud.visible, " processing=", hud.is_processing(), " proc_mode=", hud.process_mode)
			_dump_ctl(get_tree().root, 0)
			get_tree().quit()
			return
		for i in range(total):
			if i < 3:
				print("HUDFRAME i=", i, " obj_len=", hud._obj.text.length(), " trailer=", hud.trailer_mode)
			var cp: Vector3 = car2.global_position
			var fy: float = car2.rotation.y
			var fwd: Vector3 = Vector3( - sin(fy), 0.0, - cos(fy))
			var rgt: Vector3 = Vector3(fwd.z, 0.0, - fwd.x)
			var t: float = float(i) / float(maxi(total - 1, 1))
			var cpos: Vector3 = cp
			var look: Vector3 = cp + Vector3.UP
			if shot == "0":
				# opening aerial: high behind the car over the street line, drifting down
				# and in so the grid and the roofs carry the first frame and the car is
				# already moving when the shot opens
				var lat0: Vector3 = Vector3(city.road_x(atk) - cp.x, 0.0, 0.0)
				# the low chase framing he approved is the destination, not the start: the
				# shot opens only moderately high - 18 m back, 7.5 m up, so the car reads
				# as a car in the first frame - and settles into 9.5 m back, 3.3 m up over
				# the first two seconds, then holds that low look for the rest
				var e0: float = pow(t, 0.45)
				cpos = cp + lat0 - fwd * lerpf(18.0, 9.5, e0) + Vector3.UP * lerpf(7.5, 3.3, e0)
				look = cp + lat0 + fwd * lerpf(9.0, 12.0, e0) + Vector3.UP * lerpf(1.2, 1.6, e0)
			elif shot == "1":
				# behind and above, looking up the street past the car so the city is
				# in the frame, closing in and dropping as it goes
				# centred on the road, not on the car's lane: the road and the car carry
				# the frame and the sidewalks stay edges. The lateral shift also takes
				# the trees at the kerb out of the bottom corner of the opening frame
				# exactly over the centreline of this street, worked out from the city
				# rather than guessed: the road and the car carry the frame and the
				# sidewalks stay edges
				var lat: Vector3 = Vector3(city.road_x(atk) - cp.x, 0.0, 0.0)
				# low and close behind the car, between the tall blocks: the pavements
				# fall outside the frame and the buildings carry both edges
				cpos = cp + lat - fwd * lerpf(11.5, 9.5, t) + Vector3.UP * lerpf(3.2, 3.4, t)
				look = cp + lat + fwd * 12.0 + Vector3.UP * 1.6
			elif shot == "2":
				# in front of it on the car's own line so it stays centred as it comes
				# on, pulling back and rising
				# started high enough that the cars parked along the kerb pass under the
				# lens instead of slicing through the bottom corner of the frame
				cpos = cp + fwd * lerpf(9.0, 13.0, t) + Vector3.UP * lerpf(2.8, 4.2, t)
				cpos.x = cp.x
				look = cp + Vector3.UP * lerpf(1.2, 2.0, t)
				look.x = cp.x
			elif shot == "4":
				# the game's own view of the road, HUD live: close chase, closing in
				cpos = cp - fwd * lerpf(7.2, 8.2, t) + Vector3.UP * lerpf(2.7, 3.0, t)
				look = cp + fwd * lerpf(9.0, 10.0, t) + Vector3.UP * 1.0
			elif shot == "5":
				# lens down at kerb height ahead of the car, the road surface filling
				# the bottom of the frame and the car coming onto it
				cpos = cp + fwd * lerpf(9.0, 5.5, t) + rgt * 2.6 + Vector3.UP * 0.55
				look = cp + Vector3.UP * 0.90
			elif shot == "6":
				# alongside the flank at door height, riding with it
				# a profile shot shows the drawn wheels sitting off the body's own arches,
				# which is a real defect in the car and cannot go in an advert, so this
				# is a second chase from behind the right shoulder instead: rear views
				# never show the offset
				cpos = cp - fwd * lerpf(9.6, 8.6, t) + rgt * 2.5 + Vector3.UP * lerpf(3.4, 3.1, t)
				look = cp + fwd * lerpf(8.0, 10.0, t) + Vector3.UP * 1.1
			elif shot == "7":
				# wide on the junction: the lens stands off the corner and watches the
				# car come into the crossing
				# wide and high from behind the right shoulder, so the junction opens
				# ahead of the car as it crosses: a profile from the kerb would show the
				# drawn wheels off the arches again
				cpos = cp - fwd * lerpf(11.0, 9.5, t) + rgt * 2.6 + Vector3.UP * lerpf(5.5, 4.8, t)
				look = cp + fwd * lerpf(9.0, 12.0, t) + Vector3.UP * 0.9
			else:
				# three-quarter and close, static, for the title to sit over
				cpos = cp + rgt * 5.6 + fwd * 3.0 + Vector3.UP * 1.9
				look = cp + Vector3.UP * 0.9
				if i == int(total * 0.55):
					pad.throttle = 0.0
					pad.handbrake = true
			cam.global_position = cpos
			cam.look_at(look)
			await _ts_grab(i)
		pad.throttle = 0.0
		pad.handbrake = false
		print("TRAILER shot=", shot, " frames=", total, " car_end=", car2.global_position, " in_car=", player.in_car)
		get_tree().quit()
		return
	if stage == "orbit":
		# one arc round each car on the showroom floor: these are the game's own
		# display cars standing where the shop puts them, not copies dressed for
		# the trailer. No HUD, no pad, no player in the room.
		var car_i: int = 0
		var want2: int = 75
		var rad: float = 4.6
		var ofov: float = 42.0
		var ch: float = 0.70
		for a in OS.get_cmdline_user_args():
			var s5: String = a.trim_prefix("--")
			if s5.begins_with("car="):
				car_i = int(s5.substr(4))
			elif s5.begins_with("frames="):
				want2 = int(s5.substr(7))
			elif s5.begins_with("rad="):
				rad = float(s5.substr(4))
			elif s5.begins_with("fov="):
				ofov = float(s5.substr(4))
			elif s5.begins_with("ch="):
				ch = float(s5.substr(3))
		if hud != null:
			hud.visible = false
		var padn2: Node = get_node_or_null("/root/Pad")
		if padn2 != null:
			padn2.visible = false
		if map != null:
			map.visible = false
			map.set_process(false)
		if showroom != null:
			showroom.visible = true
		if shop_cars.is_empty():
			print("ORBIT NO_CARS")
			get_tree().quit()
			return
		for c2 in shop_cars:
			print("ORBIT spot id=", c2.get("id", ""), " pos=", c2["pos"])
		car_i = clampi(car_i, 0, shop_cars.size() - 1)
		var cd: Dictionary = shop_cars[car_i]
		var ctr: Vector3 = (cd["pos"] as Vector3) + Vector3.UP * ch
		var oc: = Camera3D.new()
		oc.fov = ofov
		oc.far = 300.0
		add_child(oc)
		oc.current = true
		_ts_dir = "/tmp/trailer/orbit" + str(car_i)
		DirAccess.make_dir_recursive_absolute(_ts_dir)
		# a little over a third of a turn: enough to read the car as a solid object
		# without turning into a spin, and it never crosses the front of the next car
		var a0: float = - PI * 0.62
		var a1: float = a0 + PI * 0.58
		for i in range(want2):
			var t3: float = float(i) / float(maxi(want2 - 1, 1))
			var ang: float = lerpf(a0, a1, t3)
			oc.global_position = ctr + Vector3(sin(ang) * rad, 1.45, cos(ang) * rad)
			oc.look_at(ctr, Vector3.UP)
			await _ts_grab(i)
		print("ORBIT car=", car_i, " frames=", want2, " id=", cd.get("id", ""), " ctr=", ctr)
		get_tree().quit()
		return
	if stage == "walktest":
		# which stick direction walks him which way, with the camera in the street
		# in front of him: four short walks, positions printed, nothing captured
		if player.in_car:
			player.exit_car()
			await _frames(6)
		var dp0: Vector3 = Vector3(85.3, 0.5, -395.0)
		var cands: = [Vector2(0.0, - 1.0), Vector2(0.0, 1.0), Vector2( - 1.0, 0.0), Vector2(1.0, 0.0)]
		for c in cands:
			player.global_position = dp0
			player.velocity = Vector3.ZERO
			cam.set_interior(true, (places.places["apartment"] as Dictionary)["origin"])
			cam.set("_yaw", - PI * 0.5)
			cam.follow_dist = 5.4
			cam.snap_now()
			await _frames(4)
			var a0: Vector3 = player.global_position
			pad.move_vec = c
			await _frames(8)
			pad.move_vec = Vector2.ZERO
			await _frames(2)
			var a1: Vector3 = player.global_position
			print("WALKTEST mv=", c, " delta=(", snappedf(a1.x - a0.x, 0.01), ", ", snappedf(a1.z - a0.z, 0.01), ") yaw=", snappedf(player.rotation.y, 0.01))
		get_tree().quit()
		return
	if stage == "exit":
		# out of the apartment door into the street: the game's own doorway, the
		# leaf that swings on its own when he comes within 2.8 m of it, and the
		# camera standing out in the street in front of him so the frame has him
		# coming out through the door toward the lens
		if player.in_car:
			player.exit_car()
			await _frames(6)
		var din: Dictionary = {}
		for d3 in places.doors:
			if String(d3["place"]) == "apartment" and bool(d3["inside"]):
				din = d3
				break
		if din.is_empty():
			print("TEASER exit NO_DOOR")
			get_tree().quit()
			return
		var dp: Vector3 = din["pos"]
		var ddest: Vector3 = din["dest"]
		var wd: Vector3 = Vector3(ddest.x - dp.x, 0.0, ddest.z - dp.z).normalized()
		var pstart: Vector3 = dp - wd * 1.3
		print("TEASER exit door=", dp, " dest=", ddest, " walkdir=", wd, " start=", pstart)
		player.global_position = Vector3(pstart.x, dp.y + 0.05, pstart.z)
		player.rotation.y = atan2(-wd.x, -wd.z)
		player.velocity = Vector3.ZERO
		cam.set_interior(true, (places.places["apartment"] as Dictionary)["origin"])
		cam.set("_yaw", - PI * 0.5)
		cam.snap_now()
		await _frames(10)
		await _ts_rate()
		# the camera is driven by hand for this shot: it starts inside the room
		# behind him, follows him through the doorway and out into the street. The
		# rig's own update swings back behind him when he leaves the room and ends
		# up pressed against his back inside the building, which is what broke the
		# first two takes.
		cam.set_physics_process(false)
		var camz: float = dp.z + 1.9
		# camera behind him now, so stick up walks him forward, through the door
		pad.move_vec = Vector2(0.0, 1.0)
		_ts_dir = "/tmp/teaser/exit"
		DirAccess.make_dir_recursive_absolute(_ts_dir)
		var stopped: bool = false
		for i in range(64):
			var tp: Vector3 = player.global_position
			if not stopped and tp.x < dp.x - 6.2:
				stopped = true
			if not stopped:
				# the stick is read against the camera, and this camera moves with
				# him, so the stick vector is worked out from the camera basis every
				# frame instead of being set once: set once, the walk turns as the
				# camera swings and he ends up going the wrong way
				var cf: Vector3 = tp - cam.global_position
				cf.y = 0.0
				cf = cf.normalized()
				var cr: Vector3 = Vector3( - cf.z, 0.0, cf.x)
				pad.move_vec = Vector2(wd.dot(cr), wd.dot(cf))
			else:
				pad.move_vec = Vector2.ZERO
			# hold the camera at the doorway while he is going through it, so the
			# frame keeps the room, the open door and him stepping out instead of
			# burying the lens in the door frame; once he is clear it follows again
			var camx: float = tp.x + 4.6
			if tp.x > 78.4:
				camx = clampf(camx, 80.0, 83.0)
			cam.global_position = Vector3(camx, 2.15, camz)
			# while he is in the doorway the frame is aimed at the doorway itself,
			# not at him: aimed at him the lens swings past the open leaf and he
			# drops out of the frame for a second as he steps through
			if tp.x > 78.6:
				cam.look_at(Vector3(dp.x - 0.4, dp.y + 0.9, dp.z))
			else:
				cam.look_at(Vector3(tp.x, tp.y + 1.1, tp.z))
			await _ts_grab(i)
		pad.move_vec = Vector2.ZERO
		cam.set_physics_process(true)
		print("TEASER exit end pos=", player.global_position, " place=", places.current)
		get_tree().quit()
		return
	if stage == "rich" or stage == "poor" or stage == "police":
		if player.in_car:
			player.exit_car()
			await _frames(8)
		var want: String = "supercar_v2" if stage == "rich" else ("estate-car" if stage == "poor" else "police-car_v1")
		var idx2: = - 1
		for i in range(city.parked_table.size()):
			if String(city.parked_table[i]["model"]) == want and bool(city.parked_table[i].get("enterable", true)):
				idx2 = i
				break
		if idx2 < 0:
			var tally: = {}
			for i in range(city.parked_table.size()):
				var mk: String = String(city.parked_table[i]["model"])
				tally[mk] = int(tally.get(mk, 0)) + 1
			print("TEASER ", stage, " MISSING ", want, " parked_tally=", tally)
			get_tree().quit()
			return
		var e2: Dictionary = city.parked_table[idx2]
		var spot2: Vector3 = e2["pos"]
		var yaw2: float = float(e2["yaw"])
		# the walk-up is seen from the side, not from behind him: he comes in at an
		# angle across the car's flank so the car is in frame and growing the whole
		# way, and he stops at the door instead of walking into it
		var side2: Vector3 = Basis(Vector3.UP, yaw2) * Vector3(1.0, 0.0, 0.0)
		var diag: Vector3 = side2.rotated(Vector3.UP, deg_to_rad(34.0)).normalized()
		var start2: Vector3 = spot2 + diag * 6.4
		var stop2: Vector3 = spot2 + diag * 2.35
		print("TEASER ", stage, " slot model=", String(e2["model"]), " at ", spot2, " yaw=", yaw2, " start=", start2)
		player.global_position = Vector3(start2.x, spot2.y + 0.25, start2.z)
		player.rotation.y = atan2(diag.x, diag.z)
		player.velocity = Vector3.ZERO
		cam.snap_now()
		await _frames(8)
		await _ts_rate()
		_ts_dir = "/tmp/teaser/" + stage
		DirAccess.make_dir_recursive_absolute(_ts_dir)
		var fb: int = 0
		# pad.move_vec is world space with x mirrored: (0,1) walks +z, (1,0) walks -x
		pad.move_vec = Vector2(diag.x, -diag.z)
		var walked: int = 0
		while walked < 60:
			await _ts_grab(fb)
			fb += 1
			walked += 1
			var gp: Vector3 = player.global_position
			if Vector2(gp.x - stop2.x, gp.z - stop2.z).length() < 0.55:
				break
		pad.move_vec = Vector2.ZERO
		print("TEASER ", stage, " walked=", walked, " pos=", player.global_position, " dist_to_car=", player.global_position.distance_to(spot2))
		for i in range(5):
			await _ts_grab(fb)
			fb += 1
		Input.action_press("interact")
		await _frames(3)
		Input.action_release("interact")
		print("TEASER ", stage, " after_interact in_car=", player.in_car, " at_frame=", fb)
		for i in range(9):
			await _ts_grab(fb)
			fb += 1
		pad.throttle = 1.0
		for i in range(18):
			await _ts_grab(fb)
			fb += 1
		pad.throttle = 0.0
		print("TEASER ", stage, " frames=", fb, " in_car=", player.in_car, " body=", want, " cam=", cam.global_position)
		get_tree().quit()
		return
	# clip d: driving with the minimap moving
	Engine.time_scale = 1.0
	player.global_position = Vector3(60.0, 0.25, -300.0)
	cam.snap_now()
	await _frames(6)
	player.enter_car()
	await _frames(10)
	await _ts_rate()
	pad.throttle = 1.0
	_ts_dir = "/tmp/teaser/d"
	DirAccess.make_dir_recursive_absolute(_ts_dir)
	for i in range(90 if stage == "d" else 0):
		await _ts_grab(i)
	pad.throttle = 0.0
	print("TEASER d in_car=", player.in_car, " pos=", player.global_position)
	Engine.time_scale = 1.0
	print("TEASER done")
	get_tree().quit()

func _run_clip() -> void :
	var which: = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("clip="):
			which = int(a.substr(5))
	var dirp: = "/tmp/clip%d" % which
	DirAccess.make_dir_recursive_absolute(dirp)
	game_active = true
	_control_frame = Engine.get_process_frames()
	var wt: = 0
	while not _boot_closed and wt < 400:
		await _frames(1)
		wt += 1
	var pad: = get_node_or_null("/root/Pad")
	if pad != null:
		pad.ui_enabled = false
		pad.move_vec = Vector2(0.0, 1.0)
	player.global_position = Vector3(60.0, 0.25, -300.0)
	player.rotation.y = 0.0
	cam.snap_now()
	await _frames(4)
	var frames: = 0
	var t0: = Time.get_ticks_msec()
	while frames < 165:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [dirp, frames])
		frames += 1
	var el: = Time.get_ticks_msec() - t0
	print("CLIP n=", frames, " ms=", el, " fps=", snappedf(float(frames) * 1000.0 / float(el), 0.1), " size=", get_viewport().get_visible_rect().size, " pos=", player.global_position)
	get_tree().quit()

func _run_uishots() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/ui")
	var pad: = get_node("/root/Pad")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 200:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	await _frames(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ui/01_playing.png")
	print("UISHOT playing fps_visible=", hud._fps_lbl.visible, " frame_visible=", hud._frame_lbl.visible, " row_children=", hud._row.get_child_count())
	hud._toggle_menu()
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ui/02_menu.png")
	print("UISHOT menu_open=", hud._menu_panel.visible, " size=", hud._menu_panel.size)
	hud.show_fps = true
	hud._fps_lbl.visible = true
	hud._frame_lbl.visible = true
	hud._refresh()
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ui/03_menu_fps.png")
	hud._close_menu()
	hud.show_fps = false
	hud._fps_lbl.visible = false
	hud._frame_lbl.visible = false
	hud._refresh()
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ui/04_closed.png")
	print("UISHOT done")
	get_tree().quit()

func _run_loddiff() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/lod")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var grp: String = ""
	var cen: Vector3 = Vector3.ZERO
	for g in city.lod_groups.keys():
		grp = String(g)
		cen = city.lod_centres.get(g, Vector3.ZERO)
		break
	print("LODDIFF grp=", grp, " centre=", cen, " near=", city.LOD_NEAR, " far=", city.LOD_FAR)
	cam.make_current()
	cam.set_physics_process(false)
	cam.global_position = cen + Vector3(0.0, 34.0, 120.0)
	cam.look_at(cen + Vector3(0.0, 8.0, 0.0), Vector3.UP)
	for g2 in city.lod_groups.keys():
		if String(g2) == grp:
			continue
		(city.lod_groups[g2] as Node3D).visible = false
		var kn2 = city.lod_kit.get(g2, null)
		if kn2 != null:
			(kn2 as Node3D).visible = false
	var d_out: float = city.LOD_NEAR + 4.0
	var d_in: float = city.LOD_NEAR - 6.0
	player.global_position = cen + Vector3(d_out, 1.2, 0.0)
	await _frames(12)
	var t0: int = Time.get_ticks_usec()
	await _frames(6)
	print("LODDIFF ms_per_frame=", snappedf(float(Time.get_ticks_usec() - t0) / 6000.0, 0.1))
	print("LODDIFF outside dist=", d_out, " kit_shown=", city.lod_shown.get(grp, false), " far_visible=", (city.lod_groups[grp] as Node3D).visible)
	_grab("/tmp/lod/01_outside.png")
	player.global_position = cen + Vector3(d_in, 1.2, 0.0)
	await _frames(20)
	var kn = city.lod_kit.get(grp, null)
	print("LODDIFF inside dist=", d_in, " kit_shown=", city.lod_shown.get(grp, false), " far_visible=", (city.lod_groups[grp] as Node3D).visible, " kit_children=", (kn as Node3D).get_child_count() if kn != null else -1)
	_grab("/tmp/lod/02_inside.png")
	var far_node: Node3D = city.lod_groups[grp]
	if city.lod_coarse.has(grp):
		far_node = city.lod_coarse[grp]
	var far_box: = AABB()
	var first: = true
	for ch in far_node.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
			var bb: AABB = (ch as Node3D).global_transform * (ch as MeshInstance3D).mesh.get_aabb()
			far_box = bb if first else far_box.merge(bb)
			first = false
	var kit_box: = AABB()
	var first2: = true
	if kn != null:
		for ch2 in (kn as Node3D).get_children():
			if ch2 is MeshInstance3D and (ch2 as MeshInstance3D).mesh != null:
				var bb2: AABB = (ch2 as Node3D).global_transform * (ch2 as MeshInstance3D).mesh.get_aabb()
				kit_box = bb2 if first2 else kit_box.merge(bb2)
				first2 = false
	print("LODDIFF far_box=", far_box, " kit_box=", kit_box)
	print("LODDIFF far_children=", (city.lod_groups[grp] as Node3D).get_child_count(), " kit_children=", (kn as Node3D).get_child_count() if kn != null else -1)
	# per building: the near box against the far box, so a size gap is attributed
	if city.kit_src != null:
		for sp2 in city.lod_specs.get(grp, []):
			var w2: float = float(sp2["w"])
			var d2: float = float(sp2["d"])
			var f2: int = int(sp2["f"])
			var s2: int = int(sp2["c"].x * 7.0 + sp2["c"].z * 13.0)
			var dname: String = String(sp2["dist"])
			var shop2: bool = dname != "res"
			var mn: Array = city.kit_src.build_meshes(w2, d2, f2, s2, shop2, dname, false)
			var mc: Array = city.kit_src.build_meshes(w2, d2, f2, s2, shop2, dname, true)
			var bn: = AABB()
			var f1: = true
			for mm in mn:
				if mm == null:
					continue
				var bb3: AABB = (mm as Mesh).get_aabb()
				bn = bb3 if f1 else bn.merge(bb3)
				f1 = false
			var bc: = AABB()
			if mc[0] != null:
				bc = (mc[0] as Mesh).get_aabb()
			var zmax: = -999.0
			var zmin: = 999.0
			var xmax: = -999.0
			for mm in mn:
				if mm == null:
					continue
				var arr2: = (mm as Mesh).surface_get_arrays(0)
				var vv2: PackedVector3Array = arr2[Mesh.ARRAY_VERTEX]
				for v2 in vv2:
					zmax = maxf(zmax, v2.z)
					zmin = minf(zmin, v2.z)
					xmax = maxf(xmax, v2.x)
			print("LODDIFF bld w=%.1f d=%.1f f=%d dist=%s near=%s far=%s zext=%.2f..%.2f xmax=%.2f" % [w2, d2, f2, dname, str(bn.size), str(bc.size), zmin, zmax, xmax])
	# same camera, both versions: this is the handover difference with no parallax
	if kn != null:
		(city.lod_groups[grp] as Node3D).visible = false
		if city.lod_coarse.has(grp):
			(city.lod_coarse[grp] as Node3D).visible = true
		(kn as Node3D).visible = false
		await _frames(8)
		print("LODDIFF AB far_boxnode=", (city.lod_groups[grp] as Node3D).visible, " coarse=", (city.lod_coarse[grp] as Node3D).visible if city.lod_coarse.has(grp) else "none", " kit=", (kn as Node3D).visible, " shown=", city.lod_shown.get(grp, false))
		_grab("/tmp/lod/03_far_at_in.png")
		(city.lod_groups[grp] as Node3D).visible = false
		if city.lod_coarse.has(grp):
			(city.lod_coarse[grp] as Node3D).visible = false
		(kn as Node3D).visible = true
		await _frames(8)
		print("LODDIFF AB2 far_boxnode=", (city.lod_groups[grp] as Node3D).visible, " coarse=", (city.lod_coarse[grp] as Node3D).visible if city.lod_coarse.has(grp) else "none", " kit=", (kn as Node3D).visible)
		_grab("/tmp/lod/04_kit_at_in.png")
	print("LODDIFF done")
	get_tree().quit()

func _run_popin() -> void :
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var frames: int = 0
	var empty_frames: int = 0
	var empty_by_grp: Dictionary = {}
	var flips: int = 0
	var prev_shown: Dictionary = {}
	var min_pending: int = 0
	var worst_grp: String = "-"
	var worst_n: int = 0
	var path: Array = []
	var keys: Array = city.lod_groups.keys()
	for grp in keys:
		var cen: Vector3 = city.lod_centres.get(grp, Vector3.ZERO)
		path.append(cen + Vector3(6.0, 0.0, 6.0))
		prev_shown[grp] = bool(city.lod_shown.get(grp, false))
	var leg: int = 0
	while frames < 120 and leg < path.size():
		player.global_position = path[leg] + Vector3(0.0, 1.2, 0.0)
		player.velocity = Vector3.ZERO
		for k in range(6):
			await get_tree().process_frame
			frames += 1
			if not city._kit_pending.is_empty():
				min_pending = mini(min_pending, int(city._kit_pending.values().min()))
			for grp2 in keys:
				var cen2: Vector3 = city.lod_centres.get(grp2, Vector3.ZERO)
				var d2: float = Vector2(cen2.x - player.global_position.x, cen2.z - player.global_position.z).length()
				var far_n: Node3D = city.lod_groups[grp2]
				var kit_n = city.lod_kit.get(grp2, null)
				var kit_ok: bool = kit_n != null and (kit_n as Node3D).visible and (kit_n as Node3D).get_child_count() > 0
				var far_ok: bool = far_n.visible and far_n.get_child_count() > 0
				var now_shown: bool = bool(city.lod_shown.get(grp2, false))
				if now_shown != bool(prev_shown.get(grp2, false)):
					flips += 1
					prev_shown[grp2] = now_shown
				if d2 < city.LOD_NEAR and not far_ok and not kit_ok:
					empty_frames += 1
					empty_by_grp[grp2] = int(empty_by_grp.get(grp2, 0)) + 1
					if int(empty_by_grp[grp2]) > worst_n:
						worst_n = int(empty_by_grp[grp2])
						worst_grp = String(grp2)
		print("POPIN leg=", leg, " frames=", frames, " empty=", empty_frames, " flips=", flips)
		leg += 1
	print("POPIN frames=", frames, " near_ring_empty_frames=", empty_frames, " groups_affected=", empty_by_grp.size(), " worst=", worst_grp, "x", worst_n, " state_flips=", flips, " min_pending=", min_pending)
	print("POPIN done")
	get_tree().quit()

func _run_streetminaret() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/streetmin")
	var ua: = OS.get_cmdline_user_args()
	var tag: = "before" if (ua.has("--before") or ua.has("before")) else "after"
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var cx: float = city.road_x(7) + city.ROAD_W * 0.5 + city.BLOCK * 0.5
	var mx: float = cx + 24.0
	var mz: float = cx - 14.0
	cam.make_current()
	cam.set_physics_process(false)
	# standing on the plaza, on the minaret's side, eye height, looking up at the
	# balconies: the tower runs to 26 m so the camera has to tilt up from the ground
	cam.global_position = Vector3(mx - 4.0, 1.7, mz - 22.0)
	cam.look_at(Vector3(mx, 15.0, mz), Vector3.UP)
	await _frames(10)
	_grab("/tmp/streetmin/" + tag + ".png")
	print("STREETMIN saved ", tag, " cam=", cam.global_position)
	print("STREETMIN done")
	get_tree().quit()

func _run_mosqueonly() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/minaret")
	var ua: = OS.get_cmdline_user_args()
	var tag: = "only_after" if (ua.has("--after") or ua.has("after")) else "only_before"
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var target: MeshInstance3D = null
	for n in city.get_children():
		if n is MeshInstance3D and String(n.name) == "M_detail_8":
			target = n
	for n2 in find_children("*", "MeshInstance3D", true, false):
		(n2 as MeshInstance3D).visible = (n2 == target)
	if target == null:
		print("ONLY no M_detail_8")
		get_tree().quit()
		return
	var box: AABB = target.global_transform * target.mesh.get_aabb()
	var c: Vector3 = box.get_center()
	print("ONLY mesh=", target.name, " box=", box, " visible=", target.is_visible_in_tree())
	cam.make_current()
	cam.set_physics_process(false)
	if ua.has("--front") or ua.has("front"):
		# straight on: anything sticking out of the tower shows on both sides at
		# once, which tells a protrusion apart from an edge seen in perspective
		cam.global_position = Vector3(384.0, 1.7, 324.0)
		cam.look_at(Vector3(384.0, 15.0, 346.0), Vector3.UP)
	elif ua.has("--street") or ua.has("street"):
		cam.global_position = Vector3(380.0, 1.7, 324.0)
		cam.look_at(Vector3(384.0, 15.0, 346.0), Vector3.UP)
	else:
		cam.global_position = Vector3(c.x + 62.0, 34.0, c.z + 62.0)
		cam.look_at(c, Vector3.UP)
	await _frames(10)
	_grab("/tmp/minaret/" + tag + ".png")
	print("ONLY saved ", tag)
	print("ONLY done")
	get_tree().quit()

func _run_findmosque() -> void :
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var cx: float = city.road_x(7) + city.ROAD_W * 0.5 + city.BLOCK * 0.5
	print("MOSQUE code_says cx=", cx, " cz=", cx, " minaret_a=", Vector3(cx - 24.0, 13.0, cx - 14.0), " minaret_b=", Vector3(cx + 24.0, 13.0, cx - 14.0))
	var found: = 0
	for n in city.get_children():
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			if mi.mesh is SphereMesh:
				var sp: SphereMesh = mi.mesh
				print("MOSQUE sphere at=", (mi as Node3D).global_position, " r=", sp.radius, " name=", mi.name)
				found += 1
	print("MOSQUE spheres_found=", found)
	var probe_pt: = Vector3(384.0, 13.0, 346.0)
	var hits: = 0
	for n3 in find_children("*", "MeshInstance3D", true, false):
		var mi3: MeshInstance3D = n3
		if mi3.mesh == null:
			continue
		var box3: AABB = mi3.global_transform * mi3.mesh.get_aabb()
		if box3.has_point(probe_pt):
			hits += 1
			if hits <= 6:
				print("MOSQUE hit node=", mi3.name, " parent=", mi3.get_parent().name if mi3.get_parent() != null else "-", " visible=", mi3.is_visible_in_tree(), " box=", box3, " surf=", mi3.mesh.get_surface_count())
	print("MOSQUE meshes_covering_minaret=", hits)
	print("MOSQUE lod_enabled=", city.lod_enabled, " near=", city.LOD_NEAR, " groups=", city.lod_groups.size(), " shown=", city.lod_shown.values().count(true))
	var player_at: Vector3 = player.global_position
	for grp in city.lod_groups.keys():
		var cen: Vector3 = city.lod_centres.get(grp, Vector3.ZERO)
		var d: float = Vector2(cen.x - player_at.x, cen.z - player_at.z).length()
		if d < 200.0:
			var gn: Node3D = city.lod_groups[grp]
			var kn = city.lod_kit.get(grp, null)
			print("MOSQUE grp=", grp, " centre=", cen, " dist=", snappedf(d, 0.1), " kit_shown=", city.lod_shown.get(grp, false), " far_visible=", gn.visible, " far_children=", gn.get_child_count(), " kit_node=", kn != null)
	print("MOSQUE done")
	get_tree().quit()

func _run_minaret() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/minaret")
	var ua: = OS.get_cmdline_user_args()
	var tag: = "after" if (ua.has("--after") or ua.has("after")) else "before"
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var cx: float = city.road_x(7) + city.ROAD_W * 0.5 + city.BLOCK * 0.5
	var cz: float = cx
	var mx: float = cx + 24.0
	var mz: float = cz - 14.0
	cam.set_physics_process(false)
	# close and outside the tower: the minaret is 2.8 m across, so seven metres
	# out at balcony height has the whole thing in frame
	# fourteen metres out at mid-tower height, looking level at the balconies: the
	# tower runs from the ground to 26 m, so a camera looking down at it puts the
	# top out of frame
	cam.global_position = Vector3(mx + 46.0, 26.0, mz + 46.0)
	cam.look_at(Vector3(mx - 6.0, 12.0, mz - 4.0), Vector3.UP)
	print("MINARET constants road_w=", city.ROAD_W, " block=", city.BLOCK, " cx=", cx, " cz=", cz, " mx=", mx, " mz=", mz)
	cam.make_current()
	await _frames(8)
	var active: Camera3D = get_viewport().get_camera_3d()
	print("MINARET active_cam=", active.name if active != null else "none", " same_as_cam=", active == cam, " active_at=", active.global_position if active != null else Vector3.ZERO, " cam_at=", cam.global_position)
	_grab("/tmp/minaret/" + tag + ".png")
	print("MINARET saved ", tag, " at ", cam.global_position)
	print("MINARET done")
	get_tree().quit()

func _run_wallshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/wall")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	# the biggest building boxes the city registered as colliders
	var boxes: Array = []
	for node in city.coll.get_children():
		var cs: CollisionShape3D = node
		var bx: BoxShape3D = cs.shape as BoxShape3D
		if bx != null and bx.size.y > 8.0:
			boxes.append([bx.size.x * bx.size.z, cs.global_position, bx.size])
	boxes.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	print("WALL boxes=", boxes.size())
	for i in range(mini(4, boxes.size())):
		var sz: Vector3 = boxes[i][2]
		print("WALL big ", i, " size=", snappedf(sz.x, 0.1), "x", snappedf(sz.y, 0.1), "x", snappedf(sz.z, 0.1), " at=", boxes[i][1])
	# photograph the biggest one from the street side
	var big: Vector3 = boxes[0][1]
	var bsz: Vector3 = boxes[0][2]
	cam.set_physics_process(false)
	cam.global_position = big + Vector3(0, 6.0, -(bsz.z * 0.5 + 14.0))
	cam.look_at(big + Vector3(0, 6.0, 0), Vector3.UP)
	await _frames(8)
	_grab("/tmp/wall/01_big.png")
	print("WALL done")
	get_tree().quit()

func _run_normcheck() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var total: = 0
	var bad_meshes: = 0
	var sum_zero: = 0
	var sum_short: = 0
	var sum_flip: = 0
	var sum_tris: = 0
	for n in city.get_children():
		if not (n is MeshInstance3D):
			continue
		var mi: MeshInstance3D = n
		if mi.mesh == null or not String(mi.name).begins_with("M_"):
			continue
		var zero: = 0
		var short: = 0
		var flip: = 0
		var tris: = 0
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			for k in range(nr.size()):
				var l: float = nr[k].length()
				if l < 0.001:
					zero += 1
				elif absf(l - 1.0) > 0.01:
					short += 1
			var count: int = ix.size() if ix.size() > 0 else v.size()
			var step: int = 3
			var limit: int = mini(count, 6000)
			var t: int = 0
			while t + 2 < limit:
				var a: int = ix[t] if ix.size() > 0 else t
				var b: int = ix[t + 1] if ix.size() > 0 else t + 1
				var c: int = ix[t + 2] if ix.size() > 0 else t + 2
				var fn: Vector3 = (v[b] - v[a]).cross(v[c] - v[a])
				if fn.length() > 1.0e-6 and nr.size() > c:
					if fn.normalized().dot((nr[a] + nr[b] + nr[c]).normalized()) < 0.0:
						flip += 1
				t += 3
				tris += 1
		total += 1
		sum_zero += zero
		sum_short += short
		sum_flip += flip
		sum_tris += tris
		if zero > 0 or short > 0 or flip > 0:
			bad_meshes += 1
			if bad_meshes <= 8:
				print("NORMCHK ", mi.name, " verts_zero=", zero, " not_unit=", short, " flipped_tris=", flip, " of ", tris)
	print("NORMCHK merged_meshes=", total, " meshes_with_faults=", bad_meshes, " zero_normals=", sum_zero, " not_unit=", sum_short, " flipped_tris=", sum_flip, " tris_checked=", sum_tris)
	var imported: = 0
	var runtime: = 0
	var imported_names: = {}
	for n2 in find_children("*", "MeshInstance3D", true, false):
		var mi2: MeshInstance3D = n2
		if mi2.mesh == null:
			continue
		if mi2.mesh.resource_path == "":
			runtime += 1
		else:
			imported += 1
			imported_names[mi2.mesh.resource_path.get_file()] = int(imported_names.get(mi2.mesh.resource_path.get_file(), 0)) + 1
	var keys: Array = imported_names.keys()
	keys.sort()
	var top: = ""
	for k in range(mini(6, keys.size())):
		top += str(keys[k]) + "x" + str(imported_names[keys[k]]) + " "
	print("LODSRC runtime_meshes=", runtime, " imported_meshes=", imported, " sample=", top)
	print("NORMCHK done")
	get_tree().quit()

func _run_glassdump() -> void :
	for nm in ["city-bus", "family-sedan", "delivery-van"]:
		var mesh: Mesh = load("res://assets/models/tevy/flat_%s_lod2.res" % nm)
		if mesh == null:
			continue
		var ab: AABB = mesh.get_aabb()
		print("GLASS ", nm, " box_y ", snappedf(ab.position.y, 0.01), "..", snappedf(ab.position.y + ab.size.y, 0.01), " len=", snappedf(ab.size.z, 0.01))
		for si in range(mesh.get_surface_count()):
			var arr: Array = mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var lo: = 1.0e9
			var hi: = - 1.0e9
			for k in range(v.size()):
				lo = minf(lo, v[k].y)
				hi = maxf(hi, v[k].y)
			var m: = mesh.surface_get_material(si)
			var nm2: = (m as StandardMaterial3D).resource_name if m is StandardMaterial3D else "?"
			print("GLASS   s", si, " verts=", v.size(), " y ", snappedf(lo, 0.01), "..", snappedf(hi, 0.01), " ", nm2)
	print("GLASS done")
	get_tree().quit()

func _run_uvdump() -> void :
	var mesh: Mesh = load("res://assets/models/tevy/flat_family-sedan_lod2.res")
	if mesh == null:
		print("UVD no mesh")
		get_tree().quit()
		return
	print("UVD surfaces=", mesh.get_surface_count())
	for si in range(mesh.get_surface_count()):
		var m: = mesh.surface_get_material(si)
		var nm: = "null"
		var ac: = "-"
		var at: = "-"
		var shade: = "-"
		var transp: = "-"
		var emis: = "-"
		if m is StandardMaterial3D:
			var sm: = m as StandardMaterial3D
			nm = sm.resource_name
			ac = sm.albedo_color.to_html(true)
			at = sm.albedo_texture.resource_path.get_file() if sm.albedo_texture != null else "no-tex"
			shade = str(sm.shading_mode)
			transp = str(sm.transparency)
			emis = "%s e=%.2f" % [sm.emission.to_html(true), sm.emission_energy_multiplier] if sm.emission_enabled else "off"
		var arr: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var umin: = "-"
		var umax: = "-"
		if u.size() > 0:
			var lo: = u[0]
			var hi: = u[0]
			for k in range(u.size()):
				lo = Vector2(minf(lo.x, u[k].x), minf(lo.y, u[k].y))
				hi = Vector2(maxf(hi.x, u[k].x), maxf(hi.y, u[k].y))
			umin = "%s" % snappedf(lo.x, 0.001) + "," + "%s" % snappedf(lo.y, 0.001)
			umax = "%s" % snappedf(hi.x, 0.001) + "," + "%s" % snappedf(hi.y, 0.001)
		var texel: = "-"
		if m is StandardMaterial3D:
			var sm2: = m as StandardMaterial3D
			if sm2.albedo_texture != null and u.size() > 0:
				var img: Image = sm2.albedo_texture.get_image()
				if img != null:
					var px: int = clampi(int(u[0].x * float(img.get_width())), 0, img.get_width() - 1)
					var py: int = clampi(int(u[0].y * float(img.get_height())), 0, img.get_height() - 1)
					texel = img.get_pixel(px, py).to_html(true)
		print("UVD s", si, " verts=", v.size(), " name=", nm, " texel=", texel, " tex=", at, " uv=", u.size(), " ux=", umin, "..", umax, " transp=", transp, " emis=", emis)
	print("UVD done")
	get_tree().quit()

## Where does he sit in a bus? The camera goes round to the driver's window and
## the frame is the answer, because the seat is fitted from the model's own box.
## Two questions in one run: can he see out of the bus from the driver's seat,
## and do the game's wheels sit in the bus's own arches.
## Buses are scenery now: standing next to one must offer nothing, and standing
## next to a car must still offer the car.
func _run_busoff() -> void :
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	print("BUSOFF parked=", city.parked_table.size(), " enterable=", city.street_cars_enterable())
	for want in ["city-bus", "family-sedan"]:
		var idx: = - 1
		for i in range(city.parked_table.size()):
			if String(city.parked_table[i]["model"]) == want:
				idx = i
				break
		var spot: Vector3 = city.parked_table[idx]["pos"]
		player.global_position = Vector3(spot.x + 2.4, spot.y + 0.6, spot.z)
		player.velocity = Vector3.ZERO
		await _frames(20)
		print("BUSOFF ", want, " enterable_flag=", city.parked_table[idx].get("enterable", true), " street_idx=", player.street_idx, " label=", player.near_label, " pad=", pad.get("_interact_available"))
		Input.action_press("interact")
		await _frames(3)
		Input.action_release("interact")
		await _frames(15)
		print("BUSOFF ", want, " after_press in_car=", player.in_car, " taken=", city.parked_table[idx]["taken"])
	print("BUSOFF done")
	get_tree().quit()

func _run_busview() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/busview")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	var idx: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "city-bus" and not bool(city.parked_table[i]["taken"]):
			idx = i
			break
	_on_street_car(idx)
	print("BUSVIEW f0 w0=", (car.wheels[0] as Node3D).position)
	await _frames(2)
	print("BUSVIEW f2 w0=", (car.wheels[0] as Node3D).position)
	await _frames(28)
	# 1. side on, wheels and arches
	var right: Vector3 = car.global_transform.basis.x
	cam.set_physics_process(false)
	cam.global_position = car.global_position + right * 9.5 + Vector3.UP * 2.2
	cam.look_at(car.global_position + Vector3.UP * 1.0, Vector3.UP)
	await _frames(6)
	_grab("/tmp/busview/01_side.png")
	for w in car.wheels:
		print("BUSVIEW wheel pos=", (w as Node3D).position, " r=", snappedf((w as VehicleWheel3D).wheel_radius, 0.01), " vis=", (w.get_child(0) as Node3D).visible if w.get_child_count() > 0 else "-")
	# 2. from the driver's seat, looking down the road
	var seat: Vector3 = car.driver_rig.position if car.driver_rig != null else Vector3.ZERO
	var eye: Vector3 = car.global_position + car.global_transform.basis * (seat + Vector3(0, 1.25, 0))
	cam.global_position = eye
	var fwd: Vector3 = - car.global_transform.basis.z
	cam.look_at(eye + fwd * 30.0 - Vector3.UP * 0.6, Vector3.UP)
	await _frames(6)
	_grab("/tmp/busview/02_driver_view.png")
	print("BUSVIEW eye=", eye, " seat=", seat)
	print("BUSVIEW done")
	get_tree().quit()

func _run_seatshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/seat")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	for want in ["city-bus", "family-sedan"]:
		var idx: = - 1
		for i in range(city.parked_table.size()):
			if String(city.parked_table[i]["model"]) == want and not bool(city.parked_table[i]["taken"]):
				idx = i
				break
		_on_street_car(idx)
		await _frames(30)
		print("SEAT ", want, " driver_at=", car.driver_rig.position if car.driver_rig != null else "none", " body_len=", snappedf(float(car.body_len), 0.01))
		var fwd: Vector3 = - car.global_transform.basis.z
		var right: Vector3 = car.global_transform.basis.x
		cam.set_physics_process(false)
		cam.global_position = car.global_position + fwd * (float(car.body_len) * 0.45) + right * 4.6 + Vector3.UP * 1.9
		cam.look_at(car.global_position + Vector3.UP * 1.2, Vector3.UP)
		await _frames(6)
		_grab("/tmp/seat/" + want + ".png")
	print("SEAT done")
	get_tree().quit()

func _run_speckle() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/speckle")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	hud.visible = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = false
	pad.visible = false
	# a street car, taken the way he takes one, so the body is the street mesh
	var idx: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "family-sedan":
			idx = i
			break
	_on_street_car(idx)
	await _frames(30)
	# fixed side-on camera at bonnet height, close enough to see the paint
	var side: Vector3 = car.global_transform.basis.x * 5.2
	cam.set_physics_process(false)
	cam.global_position = car.global_position + side + Vector3.UP * 1.5
	cam.look_at(car.global_position + Vector3.UP * 0.9, Vector3.UP)
	var ua: = OS.get_cmdline_user_args()
	# a diagnostic pass with the sun and the sky reflection taken out, which
	# separates "this paint catches the light" from "this surface is white"
	if ua.has("--nolight") or ua.has("nolight"):
		for nl in find_children("*", "DirectionalLight3D", true, false):
			(nl as DirectionalLight3D).light_energy = 0.0
		for nw in find_children("*", "WorldEnvironment", true, false):
			var e2: Environment = (nw as WorldEnvironment).environment
			if e2 != null:
				e2.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
				e2.ambient_light_energy = 0.0
		await _frames(6)
	var flat: bool = not (ua.has("noflat") or ua.has("--noflat"))
	var tag: = "flat" if flat else "noflat"
	if ua.has("--nolight") or ua.has("nolight"):
		tag = tag + "_nolight"
	await _frames(6)
	var img: = get_viewport().get_texture().get_image()
	img.save_png("/tmp/speckle/%s.png" % tag)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var white: = 0
	var body: = 0
	for yy in range(int(h * 0.35), int(h * 0.85)):
		for xx in range(int(w * 0.15), int(w * 0.85)):
			var c: = img.get_pixel(xx, yy)
			# the body is the blue paint; anything near white inside it is the defect
			if c.v > 0.92 and c.s < 0.25:
				white += 1
			elif c.b > c.r and c.v > 0.08:
				body += 1
	print("SPECKLE ", tag, " white_px=", white, " body_px=", body, " ratio=", snappedf(float(white) / maxf(1.0, float(body)), 0.0001))
	print("SPECKLE done")
	get_tree().quit()

func _run_wheelshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/wheel2")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	var idx: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "family-sedan":
			idx = i
			break
	var spot: Vector3 = city.parked_table[idx]["pos"]
	player.global_position = Vector3(spot.x + 2.6, spot.y + 0.6, spot.z)
	await _frames(18)
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(25)
	cam.set_target(car)
	await _frames(4)
	cam._car_yaw_off = deg_to_rad(78.0)
	cam.pitch_deg = 2.0
	cam.follow_dist = 5.4
	await _frames(20)
	_grab("/tmp/wheel2/01_still.png")
	var rot0: = (car.wheels[0] as Node3D).rotation.x
	pad.throttle = 1.0
	await _frames(40)
	pad.throttle = 0.0
	var rot1: = (car.wheels[0] as Node3D).rotation.x
	print("WHEEL2 in_car=", player.in_car, " kmh=", snappedf(float(car.speed_kmh), 1.0), " wheel_x ", snappedf(rot0, 0.01), " -> ", snappedf(rot1, 0.01), " visual_scale=", (car.wheels[0].get_child(0) as Node3D).scale, " visible=", (car.wheels[0].get_child(0) as Node3D).visible)
	_grab("/tmp/wheel2/02_rolling.png")
	print("WHEEL2 done")
	get_tree().quit()

func _run_lodcheck() -> void :
	var names: = ["Brick_90Angle_L", "Brick_Column_RedBricks", "Roof_Flat", "Window_Round"]
	for n in names:
		var path: = "res://assets/megakit/%s.gltf" % n
		if not ResourceLoader.exists(path):
			print("LODCHK ", n, " missing")
			continue
		var ps: PackedScene = load(path)
		if ps == null:
			print("LODCHK ", n, " load failed")
			continue
		var root: Node = ps.instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m3: MeshInstance3D = mi
			if m3.mesh == null:
				continue
			var lods: int = 0
			var tris: int = 0
			for s in range(m3.mesh.get_surface_count()):
				var ld: Array = m3.mesh.surface_get_lods(s)
				lods = maxi(lods, ld.size())
				var arr: Array = m3.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				tris += v.size() / 3
			print("LODCHK ", n, " surf=", m3.mesh.get_surface_count(), " lod_levels=", lods, " verts=", tris)
			break
		root.queue_free()
	# and the car meshes the city draws
	var carm: Mesh = load("res://assets/models/tevy/flat_family-sedan_lod2.res")
	if carm != null:
		var cl: int = 0
		for s in range(carm.get_surface_count()):
			cl = maxi(cl, carm.surface_get_lods(s).size())
		print("LODCHK flat_family-sedan_lod2 lod_levels=", cl, " surf=", carm.get_surface_count())
	print("LODCHK done")
	get_tree().quit()

func _run_streetbuy() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/swap")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	print("SWAP start bodies=", _body_visibles())
	var idx: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "city-taxi":
			idx = i
			break
	var spot: Vector3 = city.parked_table[idx]["pos"]
	player.global_position = Vector3(spot.x + 2.6, spot.y + 0.6, spot.z)
	await _frames(18)
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(25)
	print("SWAP after_street in_car=", player.in_car, " bodies=", _body_visibles(), " len=", snappedf(float(car.body_len), 0.01))
	_grab("/tmp/swap/01_street_taxi.png")
	car.use_registry_car("pueblo-74")
	await _frames(20)
	print("SWAP after_buy bodies=", _body_visibles(), " vendor=", car.vendor_node != null)
	_grab("/tmp/swap/02_bought.png")
	var idx2: = - 1
	for i in range(city.parked_table.size()):
		if String(city.parked_table[i]["model"]) == "delivery-van" and not bool(city.parked_table[i]["taken"]):
			idx2 = i
			break
	car.global_position = Vector3(city.parked_table[idx2]["pos"].x, city.parked_table[idx2]["pos"].y + 0.45, city.parked_table[idx2]["pos"].z)
	await _frames(10)
	_on_street_car(idx2)
	await _frames(25)
	print("SWAP after_second_street bodies=", _body_visibles(), " vendor=", car.vendor_node != null, " len=", snappedf(float(car.body_len), 0.01))
	_grab("/tmp/swap/03_van_after_buy.png")
	print("SWAP done")
	get_tree().quit()

func _run_streetbig() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/bigcar")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	for want in ["city-bus", "delivery-van"]:
		var idx: = - 1
		for i in range(city.parked_table.size()):
			if String(city.parked_table[i]["model"]) == want:
				idx = i
				break
		if idx < 0:
			print("BIGCAR ", want, " not found")
			continue
		var rec: Dictionary = city.parked_table[idx]
		var spot: Vector3 = rec["pos"]
		player.global_position = Vector3(spot.x + 3.0, spot.y + 0.6, spot.z)
		player.velocity = Vector3.ZERO
		await _frames(20)
		print("BIGCAR ", want, " idx=", idx, " street_idx=", player.street_idx, " label=", player.near_label)
		Input.action_press("interact")
		await _frames(3)
		Input.action_release("interact")
		await _frames(30)
		print("BIGCAR ", want, " in_car=", player.in_car, " taken=", rec["taken"], " left=", city.street_cars_left(), " mass=", snappedf(float(car.mass), 1.0))
		_grab("/tmp/bigcar/" + want + "_in.png")
		pad.throttle = 1.0
		await _frames(50)
		pad.throttle = 0.0
		await _frames(10)
		print("BIGCAR ", want, " kmh=", snappedf(float(car.speed_kmh), 1.0))
		_grab("/tmp/bigcar/" + want + "_drive.png")
		player.exit_car()
		await _frames(20)
		print("BIGCAR ", want, " exited in_car=", player.in_car, " player_at=", player.global_position)
		_grab("/tmp/bigcar/" + want + "_out.png")
	print("BIGCAR done")
	get_tree().quit()

func _run_streetcar() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/street")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	print("STREET parked=", city.parked_table.size(), " left=", city.street_cars_left())
	# the nearest parked car to where he starts, but far enough that the frame
	# shows him walking up to it rather than standing inside it
	var idx: int = - 1
	var best: float = 1.0e9
	var from: Vector3 = car.global_position
	for i in range(city.parked_table.size()):
		var e: Dictionary = city.parked_table[i]
		var d: float = Vector2(e["pos"].x - from.x, e["pos"].z - from.z).length()
		if d < best and d > 3.0:
			best = d
			idx = i
	if idx < 0:
		print("STREET no car found")
		get_tree().quit()
		return
	var rec: Dictionary = city.parked_table[idx]
	var spot: Vector3 = rec["pos"]
	print("STREET target idx=", idx, " model=", rec["model"], " dist_from_spawn=", snappedf(best, 0.01), " mm=", rec["mm"] != null, " inst=", rec["idx"])
	# stand him beside the car, on the road side, and let his own frame run
	player.global_position = Vector3(spot.x + 2.2, spot.y + 0.6, spot.z + 0.6)
	player.velocity = Vector3.ZERO
	await _frames(25)
	print("STREET prompt street_idx=", player.street_idx, " label=", player.near_label, " text=", Locale.t(player.near_label), " pad_avail=", pad.get("_interact_available"))
	_grab("/tmp/street/01_prompt.png")
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(25)
	print("STREET taken in_car=", player.in_car, " taken=", rec["taken"], " left=", city.street_cars_left(), " car_at=", car.global_position, " body=", rec["model"])
	_grab("/tmp/street/02_inside.png")
	pad.throttle = 1.0
	await _frames(70)
	pad.throttle = 0.0
	var moved: float = Vector2(car.global_position.x - spot.x, car.global_position.z - spot.z).length()
	print("STREET drive kmh=", snappedf(float(car.speed_kmh), 1.0), " moved_from_bay=", snappedf(moved, 0.01))
	_grab("/tmp/street/03_driving.png")
	print("STREET done")
	get_tree().quit()

func _run_meshcheck() -> void :
	var MF = preload("res://scripts/meshflat.gd")
	var models: = ["family-sedan", "city-taxi", "family-minivan", "estate-car", "delivery-van", "police-car_v1", "city-bus", "ambulance", "supercar_v2"]
	for m in models:
		var raw: Mesh = load("res://assets/models/tevy/flat_%s_lod2.res" % m)
		if raw == null:
			print("MESHCHK ", m, " LOAD FAILED")
			continue
		var flat: Mesh = MF.flat(raw)
		var a: AABB = raw.get_aabb()
		var b: AABB = flat.get_aabb()
		var va: int = 0
		var vb: int = 0
		var uva: int = 0
		var uvb: int = 0
		var na: int = 0
		var nb: int = 0
		var ta: int = 0
		var tb: int = 0
		for i in range(raw.get_surface_count()):
			var arr: Array = raw.surface_get_arrays(i)
			va += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if arr[Mesh.ARRAY_TEX_UV] != null and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0:
				uva += 1
			if arr[Mesh.ARRAY_NORMAL] != null and (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() > 0:
				na += 1
			if arr[Mesh.ARRAY_TANGENT] != null and (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() > 0:
				ta += 1
		for i in range(flat.get_surface_count()):
			var arr: Array = flat.surface_get_arrays(i)
			vb += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if arr[Mesh.ARRAY_TEX_UV] != null and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0:
				uvb += 1
			if arr[Mesh.ARRAY_NORMAL] != null and (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() > 0:
				nb += 1
			if arr[Mesh.ARRAY_TANGENT] != null and (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() > 0:
				tb += 1
		print("MESHCHK ", m, " surf ", raw.get_surface_count(), "->", flat.get_surface_count(), 
			" verts ", va, "->", vb, 
			" box ", snappedf(a.size.x, 0.01), "x", snappedf(a.size.y, 0.01), "x", snappedf(a.size.z, 0.01), 
			"->", snappedf(b.size.x, 0.01), "x", snappedf(b.size.y, 0.01), "x", snappedf(b.size.z, 0.01), 
			" uv_surfaces ", uva, "->", uvb, " nrm ", na, "->", nb, " tan ", ta, "->", tb)
	print("MESHCHK done")
	get_tree().quit()

func _run_camreturn() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/camret")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 4.0, 1.0, - city.half + 260.0))
	car.rotation.y = PI
	car.linear_velocity = Vector3(0.0, 0.0, - 12.0)
	car.angular_velocity = Vector3.ZERO
	player.enter_car()
	await _frames(8)
	pad.throttle = 1.0
	await _frames(14)
	# he has just dragged the camera round and let go
	cam._car_yaw_off = deg_to_rad(90.0)
	cam._drag_age = 0.0
	var f0: = Engine.get_physics_frames()
	await _frames(45)
	print("CAMRET t1.5 off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1), " kmh=", snappedf(float(car.speed_kmh), 1.0), " phys_frames=", Engine.get_physics_frames() - f0)
	_grab("/tmp/camret/return_mid.png")
	await _frames(45)
	print("CAMRET t3.0 off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1), " phys_frames=", Engine.get_physics_frames() - f0)
	await _frames(90)
	print("CAMRET t6.0 off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1), " phys_frames=", Engine.get_physics_frames() - f0)
	_grab("/tmp/camret/return_back.png")
	# a held drag must keep its angle: keep feeding look input
	cam._car_yaw_off = 0.0
	for i in 60:
		pad.look_delta = Vector2(0.35, 0.0)
		await get_tree().process_frame
	print("CAMRET delta=", snappedf(cam.get_physics_process_delta_time(), 0.0001))
	print("CAMRET held off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1), " kmh=", snappedf(float(car.speed_kmh), 1.0))
	# and standing still it does not pull the camera away at all
	pad.throttle = 0.0
	pad.handbrake = true
	await _frames(150)
	pad.handbrake = false
	cam._car_yaw_off = deg_to_rad(80.0)
	cam._drag_age = 0.0
	var f1: = Engine.get_physics_frames()
	await _frames(150)
	print("CAMRET stopped kmh=", snappedf(float(car.speed_kmh), 1.0), " off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1), " phys_frames=", Engine.get_physics_frames() - f1)
	print("CAMRET done")
	get_tree().quit()

func _run_camdrive90() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/cam90")
	var pad: = get_node("/root/Pad")
	game_active = true
	hud.show_fps = false
	if hud._fps_lbl != null:
		hud._fps_lbl.visible = false
	if hud._frame_lbl != null:
		hud._frame_lbl.visible = false
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	pad.ui_enabled = true
	car.global_transform = Transform3D(Basis(), Vector3(city.road_x(4) + 4.0, 1.0, - city.half + 260.0))
	car.rotation.y = PI
	car.linear_velocity = Vector3(0.0, 0.0, - 11.0)
	car.angular_velocity = Vector3.ZERO
	player.enter_car()
	await _frames(8)
	pad.throttle = 1.0
	await _frames(14)
	cam._car_yaw_off = deg_to_rad(90.0)
	await _frames(6)
	_grab("/tmp/cam90/drive_90.png")
	pad.steer = 0.4
	await _frames(12)
	_grab("/tmp/cam90/drive_90_steer.png")
	pad.steer = 0.0
	cam._car_yaw_off = deg_to_rad(135.0)
	await _frames(6)
	_grab("/tmp/cam90/drive_135.png")
	pad.throttle = 0.0
	print("CAM90 kmh=", snappedf(float(car.speed_kmh), 1.0), " off_deg=", snappedf(rad_to_deg(cam._car_yaw_off), 0.1))
	print("CAM90 done")
	get_tree().quit()

func _run_driveframes() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/drive")
	var pad: = get_node("/root/Pad")
	game_active = true
	pad.mode = "drive"
	pad.in_car = true
	player.enter_car()
	var lane_x: float = city.road_x(4) + 4.0
	var lane_z: float = - city.half + 40.0
	car.global_transform = Transform3D(Basis(), Vector3(lane_x, 1.0, lane_z))
	car.rotation.y = PI
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	cam.snap = true
	pad.throttle = 1.0
	pad.steer = 0.0
	var shots: = 0
	for step in range(6):
		for i in range(30 if step == 0 else 24):
			await get_tree().physics_frame
		if step == 3:
			pad.steer = 0.55
		if step == 5:
			pad.steer = -0.4
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/drive/f%d.png" % shots)
		shots += 1
	pad.throttle = 0.0
	pad.steer = 0.0
	print("DRIVEFRAMES saved=", shots, " speed_kmh=", int(car.speed_kmh))
	get_tree().quit()


func _run_kitpreview() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/kit")
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm: = StandardMaterial3D.new()
	gm.albedo_color = Color(0.34, 0.34, 0.36)
	ground.material_override = gm
	add_child(ground)
	var names: = ["Building_Small_1", "Building_Medium_2_001", "Building_Large_2"]
	var x: = -55.0
	var loaded: = 0
	for n in names:
		var path: = "res://assets/megakit/%s.gltf" % n
		var ps: PackedScene = load(path)
		if ps == null:
			print("KIT FAIL load ", path)
			continue
		var inst: = ps.instantiate()
		add_child(inst)
		inst.position = Vector3(x, 0.0, 0.0)
		loaded += 1
		print("KIT ok ", n, " children=", inst.get_child_count(), " aabb=", _kit_aabb(inst))
		x += 55.0
	print("KIT loaded=", loaded, " of ", names.size())
	var c: = Camera3D.new()
	c.far = 2000.0
	c.fov = 55.0
	add_child(c)
	c.global_position = Vector3(0.0, 26.0, 78.0)
	c.look_at(Vector3(0.0, 12.0, 0.0), Vector3.UP)
	c.current = true
	for i in range(20):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/kit/kit.png")
	get_tree().quit()

func _kit_aabb(n: Node) -> String:
	var mn: = Vector3(1e9, 1e9, 1e9)
	var mx: = Vector3(-1e9, -1e9, -1e9)
	var found: = false
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: = mi.mesh.get_aabb()
		for i in range(8):
			var p: = mi.global_transform * bb.get_endpoint(i)
			mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
			mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
			found = true
	if not found:
		return "empty"
	return "size %.1f x %.1f x %.1f" % [mx.x - mn.x, mx.y - mn.y, mx.z - mn.z]


var showroom: Node3D = null
var showroom_front_z: = 0.0

## The one showroom, on a commercial block, facing the street.
func _place_showroom() -> void :
	var i: = 6
	var j: = 1
	var cx: float = city.road_x(i) + 8.0 + 52.0
	var cz: float = city.road_x(j) + 8.0 + 52.0
	# The hall extends back 20 m. Its old 14 m setback put the rear wall
	# and roof through the travel lane. Leave the rear sidewalk clear.
	showroom_front_z = cz - 52.0 + 23.0
	# display row: the vendor cars for this district's tier, from the registry
	var tier: String = "cheap"
	var cars: Array = []
	shop_cars.clear()
	for c in CarReg.by_tier(tier):
		var ps: PackedScene = load(String(c["model"]))
		if ps == null:
			print("SHOWROOM missing car model ", c["id"])
			continue
		var node: Node3D = ps.instantiate()
		node.set_meta("vendor", true)
		node.set_meta("car_id", String(c["id"]))
		node.set_meta("car_scale", float(c["scale"]))
		node.set_meta("car_axis", String(c["axis"]))
		cars.append(node)
		if cars.size() >= 4:
			break
	print("SHOWROOM tier=", tier, " cars=", cars.size())
	showroom = Showroom.new()
	showroom.name = "Showroom"
	add_child(showroom)
	showroom.build(Vector3(cx, 0.0, 0.0), showroom_front_z, 43.0, cars)
	print("SHOWROOM built at x=", cx, " front_z=", showroom_front_z, " cars=", cars.size())
	showroom.merge_boxes()
	var idx: = 0
	for c2 in CarReg.by_tier(tier):
		if idx >= cars.size():
			break
		var node2: Node3D = cars[idx]
		var price: = int(round(float(c2["price"]) / 10.0))
		if idx == 0:
			price = 200
		var tag: = Label3D.new()
		tag.text = String(c2["name"])
		tag.font_size = 34
		tag.pixel_size = 0.006
		tag.modulate = Color(1.0, 0.92, 0.45)
		tag.outline_size = 10
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node2.add_child(tag)
		tag.global_position = node2.global_position + Vector3(0.0, 2.02, 0.0)
		var ptag: = Label3D.new()
		ptag.text = str(price)
		ptag.font_size = 30
		ptag.pixel_size = 0.006
		ptag.modulate = Color(1.0, 0.92, 0.45)
		ptag.outline_size = 10
		ptag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node2.add_child(ptag)
		ptag.global_position = node2.global_position + Vector3(0.0, 1.52, 0.0)
		shop_cars.append({"id": String(c2["id"]), "name": String(c2["name"]), "price": price, "node": node2, "pos": node2.global_position})
		idx += 1
	print("SHOP cars=", shop_cars.size(), " prices=", shop_cars.map(func(x): return x["price"]))

func _run_showroomshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/sr")
	game_active = true
	player.frozen = true
	var cx: float = city.road_x(6) + 8.0 + 52.0
	_control_frame = Engine.get_process_frames()
	while not _boot_closed or _warm_cam != null:
		await get_tree().process_frame
	var shots: = [
		["rear-road", Vector3(cx - 34.0, 2.5, -416.0), Vector3(cx, 2.2, -415.9)],
		["street", Vector3(cx + 4.5, 1.75, showroom_front_z + 13.2), Vector3(cx + 0.5, 5.2, showroom_front_z - 1.0)],
		["inside", Vector3(cx - 2.0, 1.7, showroom_front_z - 2.0), Vector3(cx + 5.0, 1.5, showroom_front_z - 16.0)],
		["door", Vector3(cx, 1.7, showroom_front_z + 9.0), Vector3(cx, 1.7, showroom_front_z - 8.0)],
		["hall", Vector3(cx + 10.0, 1.7, showroom_front_z - 8.0), Vector3(cx - 4.0, 1.4, showroom_front_z - 12.0)],
	]
	for sh in shots:
		var c: = Camera3D.new()
		c.far = 2000.0
		c.fov = 62.0
		add_child(c)
		c.global_position = sh[1]
		c.look_at(sh[2], Vector3.UP)
		c.current = true
		for k in range(16):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		print("SHOWROOMPROOF ", sh[0], " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("/tmp/sr/%s.png" % sh[0])
		c.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _run_doortest() -> void :
	print("== doortest ==")
	var pad: = get_node("/root/Pad")
	game_active = true
	player.frozen = false
	var cx: float = city.road_x(6) + 8.0 + 52.0
	# 1. straight at the doorway: must end up inside the hall
	player.global_position = Vector3(cx, 0.45, showroom_front_z + 7.0)
	player.rotation.y = PI
	player.velocity = Vector3.ZERO
	cam.set_target(player)
	cam.snap_now()
	await _frames(20)
	pad.move_vec = Vector2(0, 1)
	var entered: = false
	var ticks_used: = 240
	for i in range(240):
		await get_tree().physics_frame
		if player.global_position.z < showroom_front_z - 1.5:
			entered = true
			ticks_used = i
			break
	print("DOOR walk through: entered=", entered, " z_now=", snappedf(player.global_position.z, 0.01), " door_plane_z=", snappedf(showroom_front_z, 0.01), " ticks=", ticks_used)
	# keep walking to see if the hall is enterable space, not a 1 m pocket
	pad.move_vec = Vector2.ZERO
	await _frames(10)
	player.global_position = Vector3(cx, 0.45, showroom_front_z - 2.0)
	await _frames(5)
	pad.move_vec = Vector2(0, 1)
	for i in range(180):
		await get_tree().physics_frame
	print("DOOR inside depth reached: z=", snappedf(player.global_position.z, 0.01), " (back wall at ", snappedf(showroom_front_z - 20.0, 0.01), ")")
	pad.move_vec = Vector2.ZERO
	# 2. at the glass, off the door: must be stopped
	player.global_position = Vector3(cx + 8.0, 0.45, showroom_front_z + 6.0)
	player.rotation.y = PI
	player.velocity = Vector3.ZERO
	await _frames(10)
	pad.move_vec = Vector2(0, 1)
	for i in range(180):
		await get_tree().physics_frame
	var blocked: = player.global_position.z > showroom_front_z - 0.4
	print("GLASS walk at x+8: blocked=", blocked, " z=", snappedf(player.global_position.z, 0.01), " (glass at ", snappedf(showroom_front_z, 0.01), ")")
	pad.move_vec = Vector2.ZERO
	get_tree().quit()


func _run_srdebug() -> void :
	var cx: float = city.road_x(6) + 8.0 + 52.0
	var z0: float = showroom_front_z + 10.0
	var z1: float = showroom_front_z - 22.0
	print("SRDEBUG hall x ", cx - 24.0, " .. ", cx + 24.0, "  z ", z1, " .. ", z0)
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi: = n as MeshInstance3D
		var p: Vector3 = mi.global_position
		if p.x > cx - 24.0 and p.x < cx + 24.0 and p.z > z1 and p.z < z0:
			var col: = ""
			if mi.material_override is StandardMaterial3D:
				col = (mi.material_override as StandardMaterial3D).albedo_color.to_html(false)
			print("SRDEBUG node=", mi.name, " parent=", mi.get_parent().name, " pos=", p, " col=", col, " size=", (mi.mesh.get_aabb().size if mi.mesh != null else Vector3.ZERO))
	get_tree().quit()


func _run_nearring() -> void :
	print("== nearring ==")
	var boxes: Array = city.building_boxes
	print("buildings_total %d" % boxes.size())
	var pts: Array = [["spawn", city.spawn_point()]]
	for dn in ["old", "down", "com", "res"]:
		var sum: = Vector3.ZERO
		var n: = 0
		for b in boxes:
			if b["district"] == dn:
				sum += b["c"]
				n += 1
		if n > 0:
			pts.append([dn, sum / float(n)])
			print("district %s buildings %d centroid %s" % [dn, n, str(sum / float(n))])
	var rads: Array = [50.0, 60.0, 70.0, 80.0, 90.0, 220.0]
	for pr in pts:
		var p: Vector3 = pr[1]
		var parts: Array = []
		for rad in rads:
			var c: = 0
			for b in boxes:
				var cc: Vector3 = b["c"]
				if Vector2(cc.x - p.x, cc.z - p.z).length() <= rad:
					c += 1
			parts.append("r%d=%d" % [int(rad), c])
		print("%s  %s" % [pr[0], " ".join(parts)])
	# worst case anywhere: sweep the whole city on a 10 m grid
	var mn: = Vector2(1e9, 1e9)
	var mx: = Vector2(-1e9, -1e9)
	for b in boxes:
		var cc: Vector3 = b["c"]
		mn = Vector2(minf(mn.x, cc.x), minf(mn.y, cc.z))
		mx = Vector2(maxf(mx.x, cc.x), maxf(mx.y, cc.z))
	var best90: = 0
	var best90_at: = Vector2.ZERO
	var best220: = 0
	var best220_at: = Vector2.ZERO
	var sum90: = 0
	var samples: = 0
	var x: float = mn.x
	while x <= mx.x:
		var z: float = mn.y
		while z <= mx.y:
			var c90: = 0
			var c220: = 0
			for b in boxes:
				var cc: Vector3 = b["c"]
				var dd: = Vector2(cc.x - x, cc.z - z).length()
				if dd <= 90.0:
					c90 += 1
				if dd <= 220.0:
					c220 += 1
			if c90 > best90:
				best90 = c90
				best90_at = Vector2(x, z)
			if c220 > best220:
				best220 = c220
				best220_at = Vector2(x, z)
			sum90 += c90
			samples += 1
			z += 10.0
		x += 10.0
	var curve: Array = []
	for rad in [60.0, 65.0, 70.0, 75.0, 80.0, 85.0, 90.0]:
		var c: = 0
		for b in boxes:
			var cc: Vector3 = b["c"]
			if Vector2(cc.x - best90_at.x, cc.z - best90_at.y).length() <= rad:
				c += 1
		curve.append("r%d=%d" % [int(rad), c])
	print("worst_point_curve %s" % " ".join(curve))
	print("sweep samples %d worst_r90 %d at %s mean_r90 %.1f worst_r220 %d at %s" % [samples, best90, str(best90_at), float(sum90) / float(maxi(1, samples)), best220, str(best220_at)])
	var acc: Array = [0, 0]
	_count_tris(city, acc)
	print("city meshes %d tris %d" % [acc[1], acc[0]])
	print("== nearring end ==")
	get_tree().quit()

func _count_tris(n: Node, acc: Array) -> void :
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			acc[1] += 1
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null:
					acc[0] += int(idx.size() / 3)
				else:
					var v = arr[Mesh.ARRAY_VERTEX]
					if v != null:
						acc[0] += int(v.size() / 3)
	for c in n.get_children():
		_count_tris(c, acc)


## Where the frame goes: the same camera, measured with one class of work removed
## at a time. Software rendering here, so read the deltas, not the absolute.
func _measure_state(label: String, frames: int = 30) -> Array:
	for _w in range(4):
		await get_tree().process_frame
	var worst: = 0.0
	var sum: = 0.0
	var scr: = 0.0
	for _i in range(frames):
		await get_tree().process_frame
		var dt: = get_process_delta_time()
		sum += dt
		worst = maxf(worst, dt)
		scr += Performance.get_monitor(Performance.TIME_PROCESS)
	print("BUDGET ", label, " frame_ms=", snappedf(sum / float(frames) * 1000.0, 0.1), " worst_ms=", snappedf(worst * 1000.0, 0.1), " script_ms=", snappedf(scr / float(frames) * 1000.0, 0.2), " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	return [sum / float(frames), scr / float(frames)]

## CPU time per frame from the process's own counters, with one of our per-frame
## systems switched off at a time. The GPU here is software so its work also shows
## up as CPU; the deltas are what attribute our scripts.
func _proc_cpu_us() -> int:
	var f: = FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return 0
	var txt: = f.get_as_text()
	f.close()
	var close: = txt.rfind(")")
	var parts: = txt.substr(close + 2).split(" ", false)
	# after the command name: state(0) ... utime is field 14, stime 15 overall
	var utime: = int(parts[11])
	var stime: = int(parts[12])
	return (utime + stime) * 10000  # clock ticks are 10 ms here

func _cpu_state(label: String, frames: int = 25) -> void:
	for _w in range(5):
		await get_tree().process_frame
	var c0: = _proc_cpu_us()
	for _i in range(frames):
		await get_tree().process_frame
	var c1: = _proc_cpu_us()
	print("CPU ", label, " cpu_ms_per_frame=", snappedf(float(c1 - c0) / float(frames) / 1000.0, 0.2))

func _run_cpuprobe() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var spawn: Vector3 = city.spawn_point()
	car.global_position = spawn
	player.global_position = spawn + Vector3(0, 0, 4.0)
	cam.snap_now()
	await _frames(10)

	var life: Node = null
	for cc in city.get_children():
		if cc is Node3D and cc.get_script() == preload("res://scripts/life.gd"):
			life = cc
	var shadows: Node = null
	for cn in get_children():
		if String(cn.name).to_lower().contains("shadow"):
			shadows = cn

	await _cpu_state("base")
	if life != null:
		life.set_process(false)
		await _cpu_state("no_life_process")
		life.set_process(true)
	if shadows != null:
		shadows.set_process(false)
		await _cpu_state("no_shadow_process")
		shadows.set_process(true)
	places.set_process(false)
	await _cpu_state("no_places_process")
	places.set_process(true)
	if hud != null:
		hud.set_process(false)
		await _cpu_state("no_hud_process")
		hud.set_process(true)
	if map != null:
		map.set_process(false)
		await _cpu_state("no_map_process")
		map.set_process(true)
	await _cpu_state("base_again")
	print("CPU done")
	get_tree().quit()

func _run_budgetprobe() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var args0: = OS.get_cmdline_user_args()
	var spawn: Vector3 = city.spawn_point()
	car.global_position = spawn
	car.speed_kmh = 0.0
	player.global_position = spawn + Vector3(0, 0, 4.0)
	cam.snap_now()
	await _frames(10)
	await _measure_state("base")

	# HUD / 2D canvas
	if hud != null:
		hud.visible = false
	await _measure_state("no_hud")
	if hud != null:
		hud.visible = true

	# imported .glb models (cars, people, props)
	var hid_models: Array = []
	for mn in find_children("*", "MeshInstance3D", true, false):
		var mi: = mn as MeshInstance3D
		if mi.mesh != null and mi.mesh.resource_path.contains(".glb"):
			mi.visible = false
			hid_models.append(mi)
	await _measure_state("no_glb_models")
	for mi2 in hid_models:
		(mi2 as MeshInstance3D).visible = true

	# the merged static city boxes
	var hid_boxes: Array = []
	for bn in find_children("*", "MeshInstance3D", true, false):
		var bb: = bn as MeshInstance3D
		if bb.mesh is BoxMesh or String(bb.name).begins_with("MergedCell"):
			bb.visible = false
			hid_boxes.append(bb)
	await _measure_state("no_merged_boxes")
	for bb2 in hid_boxes:
		(bb2 as MeshInstance3D).visible = true

	# every mesh: the engine and script floor
	var hid_all: Array = []
	for an in find_children("*", "MeshInstance3D", true, false):
		var am: MeshInstance3D = an as MeshInstance3D
		if am.visible:
			am.visible = false
			hid_all.append(am)
	await _measure_state("no_meshes_at_all")
	for am2 in hid_all:
		(am2 as MeshInstance3D).visible = true

	# lights and shadows
	for ln in find_children("*", "OmniLight3D", true, false):
		(ln as OmniLight3D).visible = false
	for ln2 in find_children("*", "SpotLight3D", true, false):
		(ln2 as SpotLight3D).visible = false
	await _measure_state("no_lights")
	for ln3 in find_children("*", "OmniLight3D", true, false):
		(ln3 as OmniLight3D).visible = true
	for ln4 in find_children("*", "SpotLight3D", true, false):
		(ln4 as SpotLight3D).visible = true
	for dl in find_children("*", "DirectionalLight3D", true, false):
		(dl as DirectionalLight3D).shadow_enabled = false
	await _measure_state("no_sun_shadow")
	for dl2 in find_children("*", "DirectionalLight3D", true, false):
		(dl2 as DirectionalLight3D).shadow_enabled = true

	# 3D resolution scale, which is the fill-rate knob
	var vp: = get_viewport()
	var old_scale: = vp.scaling_3d_scale
	vp.scaling_3d_scale = 0.5
	await _measure_state("half_resolution")
	vp.scaling_3d_scale = old_scale

	await _measure_state("base_again")
	print("BUDGET done")
	get_tree().quit()

func _run_kitshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/kit2")
	game_active = false
	var kit: = KitScript.new()
	add_child(kit)
	var specs: = [[12.0, 12.0, 3], [16.0, 13.0, 4], [10.0, 16.0, 2]]
	var x: = 0.0
	var total: = 0
	var meshes: = 0
	for sp in specs:
		var nodes: Array = kit.build(sp[0], sp[1], sp[2], 11)
		var t: int = kit.tri_count(nodes)
		total += t
		for n in nodes:
			if n == null:
				continue
			meshes += 1
			n.position = Vector3(x, 200.0, 0)
			add_child(n)
		print("KIT %sx%s f%d tris=%d drawcalls=%d" % [str(sp[0]), str(sp[1]), sp[2], t, nodes.size()])
		x += sp[0] + 10.0
	print("KIT total tris=%d drawcalls=%d" % [total, meshes])
	var c: = Camera3D.new()
	c.far = 3000.0
	c.fov = 50.0
	add_child(c)
	c.global_position = Vector3(x * 0.5 - 5.0, 206.0, 34.0)
	c.look_at(Vector3(x * 0.5 - 5.0, 205.5, 0.0), Vector3.UP)
	c.current = true
	for k in range(20):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/kit2/row.png")
	# a second frame, close on one building from street level
	c.global_position = Vector3(6.0, 201.6, 16.0)
	c.look_at(Vector3(6.0, 205.0, 0.0), Vector3.UP)
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/kit2/close.png")
	get_tree().quit()


func _run_lodshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/lod")
	game_active = true
	var probe: = Node3D.new()
	add_child(probe)
	city.lod_player = probe
	var pts: = [["worst", Vector3(265.5, 1.2, 455.5)], ["com", Vector3(-51.4, 1.2, -339.8)], ["res", Vector3(-430.0, 1.2, 110.0)], ["down", Vector3(70.0, 1.2, 210.0)]]
	for pr in pts:
		var p: Vector3 = pr[1]
		probe.global_position = p
		var best: = Vector3.ZERO
		var bd: = 1e9
		for grp in city.lod_centres.keys():
			var cen: Vector3 = city.lod_centres[grp]
			var d: = Vector2(cen.x - p.x, cen.z - p.z).length()
			if d < bd:
				bd = d
				best = cen
		var c: = Camera3D.new()
		c.far = 2000.0
		c.fov = 62.0
		add_child(c)
		c.global_position = Vector3(best.x + 58.0, 1.7, best.z + 58.0)
		c.look_at(Vector3(best.x, 6.5, best.z + 6.0), Vector3.UP)
		c.current = true
		city.lod_enabled = false
		for k in range(8):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/lod/before_%s.png" % pr[0])
		city.lod_enabled = true
		city.lod_enabled = true
		# build the near kits synchronously: software GL runs at a few frames a second,
		# so waiting frame by frame would take a minute for what is one second of work
		for grp in city.lod_groups.keys():
			var cen: Vector3 = city.lod_centres.get(grp, Vector3.ZERO)
			if Vector2(cen.x - p.x, cen.z - p.z).length() < city.LOD_NEAR:
				city._kit_request(grp)
		var guard: = 0
		while not city.lod_queue.is_empty() and guard < 4000:
			city._pump_kit()
			guard += 1
		var st: Dictionary = city.lod_stats()
		print("LOD %s built groups=%d kit_nodes=%d kit_tris=%d shown=%d" % [pr[0], st["kit_groups"], st["kit_nodes"], st["kit_tris"], st["shown"]])
		for k in range(6):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/lod/after_%s.png" % pr[0])
		print("LOD %s dist_to_block=%.1f %s" % [pr[0], bd, str(city.lod_stats())])
		c.queue_free()
	get_tree().quit()


func _run_placeshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots8")
	game_active = true
	_control_frame = Engine.get_process_frames()
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	player.frozen = true
	var who: = "shop"
	var want_stage: = - 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("who="):
			who = a.substr(4)
		elif a.begins_with("stage="):
			want_stage = int(a.substr(6))
	# shops are story gated, so a door frame on a fresh save reads "locked"; this
	# lets the same shot be taken at the stage where the place is actually open
	if want_stage >= 0:
		Story.stage = want_stage
		Story._apply_unlocks()
		print("PLACE stage=", Story.stage, " unlocked=", Story.unlocked.keys())
	if not places.places.has(who):
		print("PLACE ", who, " missing")
		get_tree().quit()
		return
	var pl: Dictionary = places.places[who]
	var o: Vector3 = pl["origin"]
	var door: Vector3 = pl["ext_door"]
	var lot: Dictionary = city.lot_of(who)
	var dist: = "none"
	if not lot.is_empty():
		dist = city.district_of(int(lot["i"]), int(lot["j"]))
	var road_d: = 1.0e9
	for k in range(city.GRID + 1):
		road_d = minf(road_d, absf(door.x - city.road_x(k)))
		road_d = minf(road_d, absf(door.z - city.road_x(k)))
	print("PLACE ", who, " lot=", lot, " district=", dist, " origin=", o, " door=", door, " door_to_road=", snappedf(road_d, 0.01))
	# the prompt: sample the ring around the door and report where it fires
	var fire: = Vector3(1e9, 0, 0)
	for ang in range(0, 360, 15):
		var rad: = deg_to_rad(float(ang))
		var q: = door + Vector3(cos(rad) * 1.3, 0.0, sin(rad) * 1.3)
		var t: Dictionary = places.target_near(q)
		if not t.is_empty() and String(t.get("kind", "")) == "door":
			fire = q
			break
	print("PLACE prompt_point=", fire, " fires=", fire.x < 1.0e8)
	var mw: Vector3 = places.marker_world()
	print("PLACE marker=", mw, " marker_to_door=", snappedf(mw.distance_to(door), 0.01) if mw.y > - 900.0 else - 1.0)
	var hz: = {}
	for pr in places.props:
		if String(pr["id"]) == "hassan":
			hz = pr
	if hz.is_empty():
		print("PLACE hassan=missing")
	else:
		var hp: Vector3 = hz["pos"]
		print("PLACE hassan=", hp, " in_room_dist=", snappedf(hp.distance_to(o), 0.01), " prompt_here=", not places.target_near(hp).is_empty())
	var cam2: = Camera3D.new()
	cam2.fov = 70.0
	cam2.far = 900.0
	add_child(cam2)
	cam2.current = true
	# 1. the street, looking at the door
	cam2.global_position = door + Vector3( - 11.0, 2.4, 0.0)
	cam2.look_at(door + Vector3(0.0, 1.6, 0.0), Vector3.UP)
	await _frames(20)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_street.png" % who)
	# 2. standing at the door, so the prompt itself is on the frame: the prompt is
	# driven by where the player stands, so the player moves and the camera rides
	# at his head
	# the prompt is read in the player's own _process, which stands down while he
	# is frozen, so he has to be live for this frame to mean anything
	player.frozen = false
	player.global_position = fire if fire.x < 1.0e8 else door + Vector3( - 1.3, 0.2, 0.0)
	player.rotation.y = - PI * 0.5
	player.velocity = Vector3.ZERO
	await _frames(24)
	cam2.current = true
	# back off far enough that the sign band and the roof line are inside the
	# frame: the band is what is being judged, not the doorstep
	cam2.global_position = door + Vector3( - 9.5, 2.6, 3.2)
	cam2.look_at(door + Vector3(0.0, 3.85, 0.0), Vector3.UP)
	await _frames(8)
	# anything the city placed near the frontage, so a column in a frame can be
	# named instead of guessed at
	var near: Array = []
	for q in city.pole_spots:
		var dq: float = Vector2((q as Vector3).x - door.x, (q as Vector3).z - door.z).length()
		if dq < 24.0:
			near.append("pole@%.1fm" % dq)
	print("PLACE near_door=", near)
	print("PLACE door_prompt=", places.target_near(player.global_position).get("label_key", "none"), " near_label=", player.near_label, " text=", Locale.t(player.near_label))
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_door.png" % who)
	# 2b. the same front from player eye height on the pavement, which is how
	# stray geometry gets judged: a lamp or a cable reads differently from 1.7 m
	cam2.global_position = door + Vector3( - 6.0, 1.7, 0.6)
	cam2.look_at(door + Vector3(0.0, 1.9, 0.0), Vector3.UP)
	await _frames(6)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_eye.png" % who)
	# 3. inside, facing Hassan
	if not hz.is_empty():
		var hp2: Vector3 = hz["pos"]
		cam2.current = true
		cam2.global_position = hp2 + Vector3(0.6, 1.55, 2.4)
		cam2.look_at(hp2 + Vector3(0.0, 1.2, 0.0), Vector3.UP)
		await _frames(18)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_inside.png" % who)
	# 4. walk in from the street the way a player does, and see whether the room
	#    takes him and whether Hassan answers from inside
	player.frozen = false
	# enter the room the way the game does, then ask Hassan from inside
	places.enter_instant(who)
	await _frames(12)
	print("PLACE inside current=", places.current, " pos=", player.global_position)
	var t3: Dictionary = places.target_near(player.global_position)
	print("PLACE inside_prompt=", t3.get("label_key", "none"), " kind=", t3.get("kind", "none"))
	# the room itself, shot from inside the door. the hassan frame above only
	# exists where there is a Hassan, so without this the only interior anybody
	# ever sees is the shop's
	var rdir: Vector3 = o - door
	rdir.y = 0.0
	if rdir.length() < 0.1:
		rdir = Vector3(0.0, 0.0, - 1.0)
	rdir = rdir.normalized()
	var rside: = Vector3( - rdir.z, 0.0, rdir.x)
	# name every large flat surface inside this room, so a pale plane lying on the
	# floor is a measurement and not a guess
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m2: = mi as MeshInstance3D
		if m2.mesh == null:
			continue
		var ab: AABB = m2.mesh.get_aabb()
		var gs: Vector3 = m2.global_transform.basis.get_scale() * ab.size
		var gp2: Vector3 = m2.global_position
		var mo2: = m2.material_override
		if mo2 is StandardMaterial3D and absf(gp2.x - o.x) < 9.0 and absf(gp2.z - o.z) < 9.0:
			var ac: Color = (mo2 as StandardMaterial3D).albedo_color
			if ac.r > 0.45 and ac.g > 0.15 and ac.g < 0.62 and ac.b < 0.30 and gs.x < 1.2 and gs.y < 1.2:
				print("ORANGE ", m2.name, " size=", gs, " at=", gp2, " col=", ac, " parent=", m2.get_parent().name)
	cam2.current = true
	cam2.global_position = o - rdir * 4.5 + rside * 1.3 + Vector3(0.0, 1.75 + places.ROOM_LIFT, 0.0)
	cam2.look_at(o + rdir * 4.2 - rside * 0.6 + Vector3(0.0, 1.05 + places.ROOM_LIFT, 0.0), Vector3.UP)
	await _frames(16)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_room.png" % who)
	print("PLACE room_shot=", who, " cam=", cam2.global_position, " room_origin=", o)
	# does stepping through the opening put him in the room, the way walking in does?
	player.global_position = door + Vector3(2.2, 0.2, 0.0)
	await _frames(10)
	print("PLACE spatial_entry current=", places.current, " pos=", player.global_position)
	places.enter_instant(who)
	await _frames(10)
	if who == "shop":
		Story.stage = 4
		Story._apply_unlocks()
		await _frames(6)
		var mw2: Vector3 = places.marker_world()
		print("PLACE marker_stage4=", mw2, " to_door=", snappedf(mw2.distance_to(door), 0.01))
	if not hz.is_empty():
		var hp3: Vector3 = hz["pos"]
		player.global_position = Vector3(hp3.x, 0.25, hp3.z)
		player.rotation.y = PI
		player.velocity = Vector3.ZERO
		await _frames(14)
		var ht2: Dictionary = places.target_near(Vector3(hp3.x, 0.25, hp3.z))
		print("PLACE hassan_prompt=", ht2.get("label_key", "none"), " kind=", ht2.get("kind", "none"))
		cam2.current = true
		cam2.global_position = player.global_position + Vector3(0.0, 1.62, 0.0)
		cam2.rotation = Vector3(0.0, player.rotation.y, 0.0)
		await _frames(10)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_hassan.png" % who)
	# 5. the door itself: use it and look at what the player sees on the other side
	var _cand: Array = []
	for dd in places.doors:
		if String(dd["place"]) == who and not bool(dd["inside"]):
			_cand.append(dd)
	# the last outside door of a place is the inner one (yard gate comes first,
	# the room door after it); the landing frame should be the room
	if _cand.size() > 0:
		pass
	for dd in ([_cand[_cand.size() - 1]] if _cand.size() > 0 else []):
		if true:
			player.global_position = Vector3((dd["pos"] as Vector3).x + 0.6, 0.2, (dd["pos"] as Vector3).z)
			player.rotation.y = - PI * 0.5
			await _frames(6)
			await places.use_door(dd)
			await _frames(10)
			print("PLACE used_door pos=", player.global_position, " current=", places.current)
			cam2.current = true
			cam2.global_position = player.global_position + Vector3(0.0, 1.62, 0.0)
			cam2.rotation = Vector3(0.0, player.rotation.y, 0.0)
			await _frames(10)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_after_door.png" % who)
			# and back at the inside door, so the way out has a prompt of its own
			player.rotation.y = PI * 0.5
			await _frames(8)
			print("PLACE leave_prompt=", places.target_near(player.global_position).get("label_key", "none"), " near_label=", player.near_label, " text=", Locale.t(player.near_label))
			cam2.global_position = player.global_position + Vector3(3.2, 1.7, 0.9)
			cam2.look_at(Vector3(o.x - 4.3, 1.3, o.z), Vector3.UP)
			await _frames(8)
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png("/tmp/shots8/%s_leave.png" % who)
	print("PLACESHOT done ", who)
	get_tree().quit()

# --- map proof: the map against the world, same coordinates printed for both -----
# Renders one commercial block and one residential block from straight above at a
# fixed altitude, captures the minimap at the block centre, and prints the real
# building rectangles beside the mass runs the baked map texture actually paints
# along the block's centre lines. One building in the world has to read as one
# footprint on the map, or the map is still inventing geometry.
# one block: gather its real rectangles, then compare the map's mass runs on a line
# through the block's building centroid with the rectangles that line crosses.
# returns [buildings, lines_checked, lines_matched, worst_edge_error_m]
# sample a block on a 2 m grid and compare what the map paints with what the city
# built there. returns [buildings, samples, invented, missing]
func _proof_area(img: Image, org: Vector2, ppm: float, tex: int, bi: int, bj: int) -> Array :
	var x0: float = city.road_x(bi) + city.ROAD_W * 0.5
	var z0: float = city.road_x(bj) + city.ROAD_W * 0.5
	var rects: = []
	for f in city.map_footprints:
		var r: Rect2 = f["r"]
		var cen: = r.get_center()
		if cen.x >= x0 and cen.x <= x0 + city.BLOCK and cen.y >= z0 and cen.y <= z0 + city.BLOCK:
			rects.append(r)
	if rects.size() == 0:
		return [0, 0, 0, 0]
	var n: = 0
	var inv: = 0
	var mis: = 0
	var spots: = ""
	var step: = 2.0
	var zz: float = z0 + 1.0
	while zz <= z0 + city.BLOCK - 1.0:
		var xx: float = x0 + 1.0
		while xx <= x0 + city.BLOCK - 1.0:
			# a 2 m band around every edge is skipped: the bake quantises to 1.27 m
			# pixels and truncates both edges, so a point inside the band says nothing
			var deep_in: = false
			var deep_out: = true
			for r in rects:
				var rr: Rect2 = r
				if xx >= rr.position.x + 3.0 and xx <= rr.position.x + rr.size.x - 3.0 and zz >= rr.position.y + 3.0 and zz <= rr.position.y + rr.size.y - 3.0:
					deep_in = true
				if xx >= rr.position.x - 3.0 and xx <= rr.position.x + rr.size.x + 3.0 and zz >= rr.position.y - 3.0 and zz <= rr.position.y + rr.size.y + 3.0:
					deep_out = false
			if not deep_in and not deep_out:
				xx += step
				continue
			var px: int = int((xx + org.x) * ppm)
			var pz: int = int((zz + org.y) * ppm)
			if px >= 0 and px < tex and pz >= 0 and pz < tex:
				var dark: = img.get_pixel(px, pz).get_luminance() < 0.55
				n += 1
				if dark and deep_out:
					inv += 1
				elif deep_in and not dark:
					mis += 1
					if mis <= 6:
						spots += "(%.0f,%.0f) " % [xx - x0, zz - z0]
			xx += step
		zz += step
	return [rects.size(), n, inv, mis, spots]


func _proof_block(img: Image, org: Vector2, ppm: float, tex: int, bi: int, bj: int, key: String, shots: bool) -> Array :
	var x0: float = city.road_x(bi) + city.ROAD_W * 0.5
	var z0: float = city.road_x(bj) + city.ROAD_W * 0.5
	var cx: float = x0 + city.BLOCK * 0.5
	var cz: float = z0 + city.BLOCK * 0.5
	var rects: = []
	for f in city.map_footprints:
		var r: Rect2 = f["r"]
		var cen: = r.get_center()
		if cen.x >= x0 and cen.x <= x0 + city.BLOCK and cen.y >= z0 and cen.y <= z0 + city.BLOCK:
			rects.append(r)
	if rects.size() == 0:
		return [0, 0, 0, 0.0]
	if key != "":
		print("PROOF block=", key, " i=", bi, " j=", bj, " centre=(", snappedf(cx, 0.1), ",", snappedf(cz, 0.1), ") buildings=", rects.size())
		for r in rects:
			var rr2: Rect2 = r
			var pcx: int = int((rr2.get_center().x + org.x) * ppm)
			var pcz: int = int((rr2.get_center().y + org.y) * ppm)
			var lum: = img.get_pixel(clampi(pcx, 0, tex - 1), clampi(pcz, 0, tex - 1)).get_luminance()
			print("PROOF   rect x0=", snappedf(rr2.position.x, 0.1), " z0=", snappedf(rr2.position.y, 0.1), " w=", snappedf(rr2.size.x, 0.1), " d=", snappedf(rr2.size.y, 0.1), " centre_lum=", snappedf(lum, 0.01), " painted=", lum < 0.55)
	var mz: float = 0.0
	var mx: float = 0.0
	for r in rects:
		mz += (r as Rect2).get_center().y
		mx += (r as Rect2).get_center().x
	mz /= float(rects.size())
	mx /= float(rects.size())
	var lines: = 0
	var okc: = 0
	var worst: = 0.0
	for axis in ["x", "z"]:
		var a0: float = x0 if axis == "x" else z0
		var line_z: float = mz if axis == "x" else 0.0
		var line_x: float = mx if axis == "z" else 0.0
		var want: = []
		for r in rects:
			var rr: Rect2 = r
			if axis == "x":
				if line_z >= rr.position.y - 0.5 and line_z <= rr.position.y + rr.size.y + 0.5:
					want.append([rr.position.x - x0, rr.position.x + rr.size.x - x0])
			else:
				if line_x >= rr.position.x - 0.5 and line_x <= rr.position.x + rr.size.x + 0.5:
					want.append([rr.position.y - z0, rr.position.y + rr.size.y - z0])
		if want.size() == 0:
			continue
		lines += 1
		var runs: = []
		var on: = false
		var run0: = 0.0
		var v: float = a0
		while v <= a0 + city.BLOCK:
			var wx: float = v if axis == "x" else line_x
			var wz: float = line_z if axis == "x" else v
			var px: int = int((wx + org.x) * ppm)
			var pz: int = int((wz + org.y) * ppm)
			var dark: = false
			if px >= 0 and px < tex and pz >= 0 and pz < tex:
				dark = img.get_pixel(px, pz).get_luminance() < 0.55
			if dark and not on:
				on = true
				run0 = v
			elif not dark and on:
				on = false
				runs.append([run0 - a0, v - a0])
			v += 0.25
		if on:
			runs.append([run0 - a0, a0 + city.BLOCK - a0])
		var good: = runs.size() == want.size()
		if good:
			for k2 in range(runs.size()):
				var e0: = absf(float(runs[k2][0]) - float(want[k2][0]))
				var e1: = absf(float(runs[k2][1]) - float(want[k2][1]))
				worst = maxf(worst, maxf(e0, e1))
				if e0 > 2.0 or e1 > 2.0:
					good = false
		if good:
			okc += 1
		if key != "":
			var wt: = ""
			for w2 in want:
				wt += "[%.1f-%.1f] " % [w2[0], w2[1]]
			var mt: = ""
			for m2 in runs:
				mt += "[%.1f-%.1f] " % [m2[0], m2[1]]
			print("PROOF   line=", axis, " at ", snappedf(line_z if axis == "x" else line_x, 0.1), " world_rects(m)=", wt, " map_mass(m)=", mt, " -> ", "MATCH" if good else "MISMATCH")
	if shots:
		player.global_position = Vector3(cx, 0.3, cz)
		await _frames(45)
		hud.visible = true
		map.visible = true
		await _frames(12)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots6/proof_mini_%s.png" % key)
		hud.visible = false
		map.visible = false
		var alt: float = 132.0 if key == "com" else 118.0
		var mc: = Camera3D.new()
		mc.fov = 60.0
		mc.far = 900.0
		add_child(mc)
		mc.look_at_from_position(Vector3(cx, alt, cz), Vector3(cx, 0.0, cz - 0.01), Vector3(0, 0, -1))
		mc.current = true
		await _frames(14)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/shots6/proof_world_%s.png" % key)
		print("PROOF shot block=", key, " cam=(", snappedf(cx, 0.1), ",", alt, ",", snappedf(cz, 0.1), ") straight down, block x ", snappedf(x0, 0.1), "..", snappedf(x0 + city.BLOCK, 0.1), " z ", snappedf(z0, 0.1), "..", snappedf(z0 + city.BLOCK, 0.1))
		mc.current = false
		mc.queue_free()
		hud.visible = true
		map.visible = true
	return [rects.size(), lines, okc, worst]


func _run_mapproof() -> void :
	get_window().size = Vector2i(1280, 720)
	_quality = "low"
	_apply_quality()
	game_active = true
	player.frozen = true
	_control_frame = Engine.get_process_frames()
	var t: = 0
	while not _boot_closed and t < 1200:
		t += 1
		await _frames(1)
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	if diag != null:
		diag.visible = false
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
	var org: Vector2 = city.map_origin()
	var tex: = 1024
	var ppm: float = float(tex) / float(city.map_span())
	var img: = Image.create(tex, tex, false, Image.FORMAT_RGBA8)
	city.paint_map(img, tex)
	print("PROOF org=", org, " span=", city.map_span(), " ppm=", ppm, " tex=", tex)
	var picks: = {}
	for i in range(city.GRID):
		for j in range(city.GRID):
			var dn: String = city.district_of(i, j)
			if dn == city.D_COM and not picks.has("com"):
				picks["com"] = [i, j]
			elif dn == city.D_RES and not picks.has("res"):
				picks["res"] = [i, j]
	for key in ["com", "res"]:
		var ij: Array = picks[key]
		await _proof_block(img, org, ppm, tex, ij[0], ij[1], key, true)
	for a in OS.get_cmdline_args():
		if a.begins_with("--proofat="):
			var parts: PackedStringArray = a.substr(10).split(",")
			await _proof_block(img, org, ppm, tex, int(parts[0]), int(parts[1]), "at_%s_%s" % [parts[0], parts[1]], true)
	# every block: does the map paint exactly the ground the buildings cover?
	# a grid of points across the block is compared with the rectangles that
	# actually contain them, so both directions are caught - a painted point with
	# no building under it is invented geometry, a building whose ground is not
	# painted is a missing one.
	var blocks: = 0
	var built: = 0
	var samples: = 0
	var invented: = 0
	var missing: = 0
	var bad: = ""
	for i in range(city.GRID):
		for j in range(city.GRID):
			var dn2: String = city.district_of(i, j)
			if dn2 == city.D_PARK or dn2 == city.D_PLAZA or city.is_reserved_lot(i, j):
				continue
			blocks += 1
			var rr: = _proof_area(img, org, ppm, tex, i, j)
			var nb: int = rr[0]
			if nb == 0:
				continue
			built += 1
			samples += int(rr[1])
			invented += int(rr[2])
			missing += int(rr[3])
			var okb: bool = int(rr[2]) == 0 and int(rr[3]) == 0
			print("PROOFBLOCK i=", i, " j=", j, " buildings=", nb, " samples=", rr[1], " invented=", rr[2], " missing=", rr[3], " at ", rr[4], " -> ", "PASS" if okb else "FAIL")
			if not okb:
				bad += "(%d,%d) " % [i, j]
	print("PROOFSWEEP blocks=", blocks, " with_buildings=", built, " samples=", samples, " invented_px=", invented, " missing_px=", missing, " bad=", bad)
	print("PROOF done")
	get_tree().quit()


func _run_mapshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots6")
	game_active = true
	_control_frame = Engine.get_process_frames()
	# the boot splash owns the frame for the first seconds: a capture taken
	# before it closes is a picture of the splash, not of the map
	var tries: = 0
	while not _boot_closed and tries < 1200:
		await _frames(1)
		tries += 1
	hud.visible = true
	map.visible = true
	player.global_position = Vector3(60, 0.2, -348)
	await _frames(40)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots6/minimap.png")
	map.full = true
	map._apply_pause()
	print("MAPSHOT paused_open=", get_tree().paused)
	map.full = false
	map._apply_pause()
	print("MAPSHOT paused_closed=", get_tree().paused)
	map.full = true
	map._place()
	await _frames(6)

	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/shots6/fullmap.png")
	print("MAPSHOT done size=", get_viewport().get_texture().get_image().get_size())
	get_tree().quit()


func _cs_aabb(n: Node) -> AABB:
	var box: = AABB()
	var first: = true
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			if mi.mesh != null:
				var b: AABB = mi.global_transform * mi.mesh.get_aabb()
				if first:
					box = b
					first = false
				else:
					box = box.merge(b)
		for ch in c.get_children():
			stack.append(ch)
	return box

func _cs_tris(n: Node) -> int:
	var t: = 0
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D and c.mesh != null:
			for si in range(c.mesh.get_surface_count()):
				var arr: Array = c.mesh.surface_get_arrays(si)
				if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
					t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
					t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		for ch in c.get_children():
			stack.append(ch)
	return t

func _cs_mats(n: Node) -> Array:
	var out: Array = []
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D and c.mesh != null:
			for si in range(c.mesh.get_surface_count()):
				var m: Material = c.mesh.surface_get_material(si)
				var nm: String = "<null>"
				if m != null:
					nm = m.resource_name
					if m is StandardMaterial3D:
						var sm: StandardMaterial3D = m
						nm += " tex" if sm.albedo_texture != null else " NOTEX"
				if not out.has(nm):
					out.append(nm)
		for ch in c.get_children():
			stack.append(ch)
	return out

func _run_carsheet() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/carsheet")
	game_active = false
	var root: = Node3D.new()
	add_child(root)
	var files: Array = []
	var d: = DirAccess.open("res://assets/cars")
	if d != null:
		for f in d.get_files():
			if f.ends_with(".glb"):
				files.append(f)
	files.sort()
	var i: = 0
	for f in files:
		var packed: PackedScene = load("res://assets/cars/" + f)
		if packed == null:
			print("CARSHEET LOADFAIL ", f)
			continue
		var n: Node3D = packed.instantiate()
		root.add_child(n)
		var box: AABB = _cs_aabb(n)
		var size: Vector3 = box.size
		var longest: float = max(size.x, max(size.y, size.z))
		var s: float = 4.6 / max(longest, 0.001)
		n.scale = Vector3.ONE * s
		var col: int = i % 6
		var row: int = i / 6
		n.position = Vector3((col - 2.5) * 7.2, -box.position.y * s, (row - 1) * 8.5)
		print("CARSHEET %-50s tris=%5d scale=%.3f size=%.1fx%.1fx%.1f mats=%s" % [f, _cs_tris(n), s, size.x, size.y, size.z, str(_cs_mats(n))])
		i += 1
	print("CARSHEET count=", i)
	var c: = Camera3D.new()
	c.far = 500.0
	c.fov = 55.0
	add_child(c)
	c.global_position = Vector3(0.0, 24.0, 30.0)
	c.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)
	c.current = true
	for k in range(20):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/carsheet/sheet.png")
	print("CARSHEET done")
	get_tree().quit()


func _run_carone() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/carone")
	game_active = false
	hud.visible = false
	map.visible = false
	var uargs: = OS.get_cmdline_user_args()
	var id: String = "pueblo-74"
	for i in range(uargs.size()):
		if uargs[i] == "--carone" and i + 1 < uargs.size():
			id = uargs[i + 1]
	var c: Dictionary = CarReg.get_car(id)
	if c.is_empty():
		print("CARONE unknown id ", id)
		get_tree().quit()
		return
	var packed: PackedScene = load(String(c["model"]))
	if packed == null:
		print("CARONE loadfail ", id)
		get_tree().quit()
		return
	var root: = Node3D.new()
	add_child(root)
	var n: Node3D = packed.instantiate()
	n.scale = Vector3.ONE * float(c["scale"])
	if String(c["axis"]) == "x":
		n.rotation_degrees.y = 90.0
	root.add_child(n)
	var w: Array = []
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		var pre: String = String(c["wheel"])
		if pre != "" and String(x.name).begins_with(pre):
			w.append(String(x.name))
		for ch in x.get_children():
			stack.append(ch)
	print("CARONE ", id, " tris=", _cs_tris(n), " wheels=", w)
	# ground reference: a bright arrow on the floor pointing at world -Z, so every
	# car's nose is measured against a fixed direction instead of against my eye
	var ar: = Node3D.new()
	add_child(ar)
	var shaft: = MeshInstance3D.new()
	var sb: = BoxMesh.new()
	sb.size = Vector3(0.4, 6.0, 0.4)
	shaft.mesh = sb
	var am: = StandardMaterial3D.new()
	am.albedo_color = Color(1.0, 0.1, 0.8)
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft.material_override = am
	shaft.position = Vector3( - 4.6, 3.0, -1.6)
	ar.add_child(shaft)
	var head: = MeshInstance3D.new()
	var cb: = CylinderMesh.new()
	cb.top_radius = 0.0
	cb.bottom_radius = 0.5
	cb.height = 0.9
	head.mesh = cb
	head.material_override = am
	head.rotation_degrees = Vector3( - 90.0, 0.0, 0.0)
	head.position = Vector3( - 4.6, 0.03, -3.4)
	ar.add_child(head)
	var cam: = Camera3D.new()
	cam.far = 400.0
	cam.fov = 45.0
	add_child(cam)
	cam.global_position = Vector3(6.2, 2.4, 6.8)
	cam.look_at(Vector3(0.0, 0.9, 0.0), Vector3.UP)
	cam.current = true
	for k in range(18):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/carone/%s.png" % id)
	print("CARONE done ", id)
	get_tree().quit()


func _run_srquick() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/srq")
	game_active = false
	hud.visible = false
	map.visible = false
	var cars: Array = []
	for c in CarReg.by_tier("expensive"):
		var ps: PackedScene = load(String(c["model"]))
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		n.set_meta("vendor", true)
		n.set_meta("car_id", String(c["id"]))
		n.set_meta("car_scale", float(c["scale"]))
		n.set_meta("car_axis", String(c["axis"]))
		cars.append(n)
		if cars.size() >= 4:
			break
	# hide the city and every HUD canvas layer so the frame shows the hall and nothing else
	city.visible = false
	for n in get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	if hud != null:
		hud.set_process(false)
		hud.visible = false
	_hide_canvas(get_tree().root)
	for li in [Vector3(-9.0, 4.2, -5.0), Vector3(0.0, 4.2, -5.0), Vector3(9.0, 4.2, -5.0)]:
		var om: = OmniLight3D.new()
		om.position = li
		om.light_energy = 3.2
		om.omni_range = 14.0
		om.light_color = Color(1.0, 0.95, 0.85)
		add_child(om)
	# pavement under the hall, since there is no city in this mode
	var ground: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = Vector2(160.0, 160.0)
	ground.mesh = pm
	var gmat: = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.34, 0.33, 0.31)
	gmat.roughness = 0.95
	ground.material_override = gmat
	add_child(ground)
	var sr: Node3D = Showroom.new()
	add_child(sr)
	sr.build(Vector3(0.0, 0.0, 0.0), 0.0, 43.0, cars)
	print("SRQUICK cars=", cars.size())
	var cam: = Camera3D.new()
	cam.far = 400.0
	cam.fov = 55.0
	add_child(cam)
	cam.global_position = Vector3(0.0, 3.4, 30.0)
	cam.look_at(Vector3(0.0, 3.0, 0.0), Vector3.UP)
	cam.current = true
	for k in range(16):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/srq/outside.png")
	cam.global_position = Vector3(-7.0, 2.0, -4.0)
	cam.look_at(Vector3(4.0, 1.6, -9.0), Vector3.UP)
	for k in range(12):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/srq/inside.png")
	print("SRQUICK done")
	get_tree().quit()


func _hide_canvas(n: Node) -> void :
	if n is CanvasLayer:
		(n as CanvasLayer).visible = false
	for c in n.get_children():
		_hide_canvas(c)


func _run_signtest() -> void :
	for n in find_children("*", "Label3D", true, false):
		var l: Label3D = n
		print("SIGN text=", l.text, " pos=", l.global_position, " size=", l.font_size)
	get_tree().quit()


func _run_carall() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/carall")
	game_active = false
	hud.visible = false
	map.visible = false
	if map != null:
		map.set_process(false)
	if hud != null:
		hud.set_process(false)
	_hide_canvas(get_tree().root)
	var pil: = MeshInstance3D.new()
	var pb: = BoxMesh.new()
	pb.size = Vector3(0.4, 6.0, 0.4)
	pil.mesh = pb
	var pm2: = StandardMaterial3D.new()
	pm2.albedo_color = Color(1.0, 0.1, 0.8)
	pm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pil.material_override = pm2
	pil.position = Vector3( - 4.6, 3.0, -1.6)
	add_child(pil)
	var cam: = Camera3D.new()
	cam.far = 400.0
	cam.fov = 45.0
	add_child(cam)
	cam.global_position = Vector3(6.2, 2.4, 6.8)
	cam.look_at(Vector3(0.0, 0.9, 0.0), Vector3.UP)
	cam.current = true
	var holder: = Node3D.new()
	add_child(holder)
	for c in CarReg.CARS:
		for ch in holder.get_children():
			ch.queue_free()
		var ps: PackedScene = load(String(c["model"]))
		if ps == null:
			print("CARALL loadfail ", c["id"])
			continue
		var n: Node3D = ps.instantiate()
		n.scale = Vector3.ONE * float(c["scale"])
		if String(c["axis"]) == "x":
			n.rotation_degrees.y = 90.0
		holder.add_child(n)
		for k in range(6):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/carall/%s.png" % String(c["id"]))
		print("CARALL shot ", c["id"])
	print("CARALL done")
	get_tree().quit()


func _run_gunwall() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	_hide_canvas(get_tree().root)
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var i: int = 0
	var cols: int = 8
	var bad: Array = []
	for g in WeaponRegScript.GUNS:
		# an OBJ imports as a mesh, not as a scene
		var res: Resource = load(String(g["model"]))
		if res == null:
			bad.append(String(g["id"]))
			continue
		var n: Node3D = Node3D.new()
		var gm: MeshInstance3D = MeshInstance3D.new()
		gm.mesh = res as Mesh
		n.add_child(gm)
		n.scale = Vector3.ONE * float(g["scale"])
		var cx: float = float(i % cols) * 0.62
		var cz: float = float(i / cols) * 0.75
		holder.add_child(n)
		n.position = Vector3(cx, 1.2, cz)
		var ab: AABB = AABB()
		var first: bool = true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.mesh == null:
				continue
			var a: AABB = m.global_transform * m.mesh.get_aabb()
			ab = a if first else ab.merge(a)
			first = false
		if not first:
			n.position.y += 1.35 - ab.position.y
		i += 1
	print("GUNWALL placed=", i, " failed=", bad)
	var cam4: = Camera3D.new()
	cam4.far = 400.0
	cam4.fov = 40.0
	add_child(cam4)
	cam4.global_position = Vector3(2.2, 2.6, -3.4)
	cam4.look_at(Vector3(2.2, 1.3, 2.6), Vector3.UP)
	cam4.current = true
	for k in range(6):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/gunwall.png")
	print("GUNWALL saved")
	get_tree().quit()









func _run_doorshot() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	_hide_canvas(get_tree().root)
	for k in range(10):
		await get_tree().process_frame
	var leaf: Node3D = null
	var zc: float = -395.0
	for d in places.doors:
		if String(d["place"]) == "apartment" and not bool(d["inside"]):
			leaf = d.get("leaf", null)
			zc = (d["pos"] as Vector3).z
	print("DOORSHOT leaf=", leaf, " zc=", zc)
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 55.0
	add_child(cam3)
	cam3.global_position = Vector3(76.9, 1.65, zc + 2.6)
	cam3.look_at(Vector3(79.6, 1.15, zc), Vector3.UP)
	cam3.current = true
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/door_closed.png")
	if leaf != null:
		leaf.rotation.y = deg_to_rad(104.0)
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/door_open.png")
	print("DOORSHOT saved")
	get_tree().quit()

func _run_heroshot() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	Story.stage = 4
	Story._apply_unlocks()
	for k in range(20):
		await get_tree().process_frame
	# a rifle reads as the game more than a pistol does
	var pick: String = "pistol_1"
	for g in WeaponReg.GUNS:
		if String(g.get("kind", "")) == "rifle":
			pick = String(g["id"])
			break
	player.global_position = Vector3(74.0, 0.25, -330.0)
	player.rotation.y = 0.0
	for k in range(6):
		await get_tree().process_frame
	WeaponHand.hold(player, pick)
	for k in range(10):
		await get_tree().process_frame
	print("HERO gun=", pick, " held=", WeaponHand.held_id(player))
	var cam3: = Camera3D.new()
	cam3.far = 600.0
	cam3.fov = 58.0
	add_child(cam3)
	var pp: Vector3 = player.global_position
	cam3.global_position = pp + Vector3(1.15, 1.75, 3.6)
	cam3.look_at(pp + Vector3(0.0, 1.15, -6.0), Vector3.UP)
	cam3.current = true
	for k in range(10):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/hero_a.png")
	cam3.global_position = pp + Vector3(-2.3, 1.45, -2.4)
	cam3.look_at(pp + Vector3(0.0, 1.05, 0.6), Vector3.UP)
	for k in range(10):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/hero_b.png")
	print("HERO saved")
	get_tree().quit()

func _touch(pos: Vector2, idx: int, down: bool) -> void :
	var e: = InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)

func _drag(pos: Vector2, idx: int) -> void :
	var e: = InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	Input.parse_input_event(e)

func _run_camtest() -> void :
	game_active = true
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	var pad: Node = get_node_or_null("/root/Pad")
	pad.ui_enabled = true
	pad.mode = "foot"
	player.global_position = Vector3(-300.0, 0.4, -250.0)
	player.rotation.y = 0.0
	cam.snap = true
	await _frames(40)
	var w: Vector2 = get_viewport().get_visible_rect().size
	print("CAMTEST screen=", w, " stick=", pad.get("_stick_center"), " stick_r=", pad.get("_stick_radius"), " gas=", pad.get("_gas"), " brake=", pad.get("_brake"), " hand=", pad.get("_hand"))
	var yaw0: float = float(cam.get("_yaw"))
	print("CAMTEST start yaw_deg=", snappedf(rad_to_deg(yaw0), 0.01), " pitch_deg=", snappedf(float(cam.get("pitch_deg")), 0.01))
	var lp: = Vector2(w.x * 0.70, w.y * 0.42)
	pad.look_px = Vector2.ZERO
	cam.set("look_applied", Vector2.ZERO)
	_touch(lp, 0, true)
	await _frames(3)
	for i in range(10):
		_drag(lp + Vector2(20.0 * (i + 1), 0.0), 0)
		await _frames(3)
	await _frames(10)
	print("CAMTEST drag_right pad_px=", pad.look_px, " cam_px=", cam.get("look_applied"), " dyaw_deg=", snappedf(rad_to_deg(float(cam.get("_yaw")) - yaw0), 0.01))
	var yaw1: float = float(cam.get("_yaw"))
	pad.look_px = Vector2.ZERO
	cam.set("look_applied", Vector2.ZERO)
	for i in range(10):
		_drag(lp + Vector2(200.0 - 20.0 * (i + 1), 0.0), 0)
		await _frames(3)
	await _frames(10)
	print("CAMTEST drag_left pad_px=", pad.look_px, " cam_px=", cam.get("look_applied"), " dyaw_deg=", snappedf(rad_to_deg(float(cam.get("_yaw")) - yaw1), 0.01))
	_touch(lp, 0, false)
	await _frames(4)
	print("CAMTEST released look_idx=", pad.get("_look_idx"), " touches=", pad.get("_touches").size(), " down=", pad.get("dbg_down"), " up=", pad.get("dbg_up"))
	var pd: = Vector2(w.x * 0.70, w.y * 0.30)
	_touch(pd, 3, true)
	await _frames(3)
	for i in range(15):
		_drag(pd + Vector2(0.0, 30.0 * (i + 1)), 3)
		await _frames(2)
	print("CAMTEST drag_down_450px pitch_deg=", snappedf(float(cam.get("pitch_deg")), 0.01))
	for i in range(45):
		_drag(pd + Vector2(0.0, 450.0 - 30.0 * (i + 1)), 3)
		await _frames(2)
	print("CAMTEST drag_up_1350px pitch_deg=", snappedf(float(cam.get("pitch_deg")), 0.01))
	_touch(pd, 3, false)
	await _frames(4)
	var near_btn: = (pad.get("_gas") as Vector2) + Vector2(-40.0, -float(pad.get("_gas_r")) - 46.0)
	var yb0: float = float(cam.get("_yaw"))
	_touch(near_btn, 4, true)
	await _frames(3)
	for i in range(5):
		_drag(near_btn + Vector2(20.0 * (i + 1), 0.0), 4)
		await _frames(3)
	print("CAMTEST drag_near_button_100px dyaw_deg=", snappedf(rad_to_deg(float(cam.get("_yaw")) - yb0), 0.01), " zone=", pad.call("_zone_at", near_btn))
	_touch(near_btn + Vector2(100.0, 0.0), 4, false)
	await _frames(4)
	var foot: = (pad.get("_stick_center") as Vector2) + Vector2(120.0, 10.0)
	print("CAMTEST stick_touch_at=", foot, " dist_from_centre=", snappedf(foot.distance_to(pad.get("_stick_center")), 0.1), " zone=", pad.call("_zone_at", foot))
	_touch(foot, 1, true)
	await _frames(3)
	_drag(foot + Vector2(0.0, -20.0), 1)
	await _frames(1)
	print("CAMTEST first_drag_20px move_vec=", pad.move_vec, " mag=", snappedf(pad.move_vec.length(), 0.01), " speed=", snappedf(player.speed_now, 0.01))
	var t0: int = Time.get_ticks_msec()
	var onset: int = -1
	var i2: int = 0
	while i2 < 60:
		await _frames(1)
		i2 += 1
		if player.speed_now > 0.1:
			onset = i2
			break
	print("CAMTEST frames_to_move=", onset, " ms=", Time.get_ticks_msec() - t0, " speed=", snappedf(player.speed_now, 0.01))
	_drag(foot + Vector2(0.0, -60.0), 1)
	await _frames(6)
	print("CAMTEST push_60px move_vec=", pad.move_vec, " mag=", snappedf(pad.move_vec.length(), 0.01), " speed=", snappedf(player.speed_now, 0.01))
	var t1: int = Time.get_ticks_msec()
	var full: int = -1
	var i3: int = 0
	while i3 < 60:
		await _frames(1)
		i3 += 1
		if player.speed_now > 3.0:
			full = i3
			break
	print("CAMTEST frames_to_full_speed=", full, " ms=", Time.get_ticks_msec() - t1, " speed=", snappedf(player.speed_now, 0.01))
	get_viewport().get_texture().get_image().save_png("/tmp/cam_shot1.png")
	await _frames(60)
	print("CAMTEST held_1s speed=", snappedf(player.speed_now, 0.01), " pos=", player.global_position)
	await _frames(60)
	print("CAMTEST held_2s speed=", snappedf(player.speed_now, 0.01), " pos=", player.global_position)
	_drag(foot + Vector2(70.0, 0.0), 1)
	await _frames(30)
	print("CAMTEST push_right speed=", snappedf(player.speed_now, 0.01), " player_yaw_deg=", snappedf(rad_to_deg(player.rotation.y), 0.1))
	_touch(foot + Vector2(70.0, 0.0), 1, false)
	await _frames(6)
	print("CAMTEST released move_vec=", pad.move_vec, " speed=", snappedf(player.speed_now, 0.01), " steer_idx=", pad.get("_steer_idx"), " up=", pad.get("dbg_up"))
	await _frames(10)
	get_viewport().get_texture().get_image().save_png("/tmp/cam_shot2.png")
	print("CAMTEST done")
	get_tree().quit()

func _run_roomcheck() -> void :
	game_active = true
	print("ROOMCHECK gun_spots=", places.gun_spots.size())
	for pr in places.props:
		var pw: Vector3 = pr["pos"]
		var pid: String = String(pr["id"])
		var ppl: String = String(pr["place"])
		var po: Vector3 = (places.places[ppl] as Dictionary)["origin"]
		print("PROPW ", pid, " place=", ppl, " pos=", pw, " from_origin=", pw - po)
	for i in range(mini(4, places.gun_spots.size())):
		var gs: Dictionary = places.gun_spots[i]
		print("ROOMCHECK spot id=", gs["id"], " pos=", gs["pos"])
	for id in places.places.keys():
		var o: Vector3 = (places.places[id] as Dictionary)["origin"]
		var room: Node3D = null
		for c in places.get_children():
			if c is Node3D and (c as Node3D).position.distance_to(o) < 0.01:
				room = c
				break
		var kids: int = room.get_child_count() if room != null else -1
		print("ROOMCHECK id=", id, " origin=", o, " room=", room != null, " children=", kids)
	var lbl: Label3D = places.gun_label_for("pistol_1")
	var lp: Vector3 = Vector3.ZERO
	if lbl != null:
		lp = lbl.global_position
	print("ROOMCHECK pistol_1 label=", lbl != null, " global=", lp)
	for id in ["shop", "garage", "cafe"]:
		var oo: Vector3 = (places.places[id] as Dictionary)["origin"]
		for c in places.get_children():
			if c is Node3D and (c as Node3D).position.distance_to(oo) < 0.01:
				var nd: Node3D = c
				print("ROOMX ", id, " pos=", nd.global_position, " basis_x=", nd.global_transform.basis.x, " basis_z=", nd.global_transform.basis.z)
				break
	for id in places.places.keys():
		var oo: Vector3 = (places.places[id] as Dictionary)["origin"]
		for c in places.get_children():
			if c is Node3D and (c as Node3D).position.distance_to(oo) < 0.01:
				var lo: = Vector3(9999, 9999, 9999)
				var hi: = Vector3( - 9999, - 9999, - 9999)
				for ch in (c as Node3D).get_children():
					if ch is MeshInstance3D:
						var p: Vector3 = (ch as MeshInstance3D).global_position
						lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
						hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
				print("BOUNDS ", id, " origin=", oo, " min=", lo, " max=", hi)
				break
	var so: Vector3 = (places.places["shop"] as Dictionary)["origin"]
	for c in places.get_children():
		if c is Node3D and (c as Node3D).position.distance_to(so) < 0.01:
			var k: int = 0
			for ch in c.get_children():
				if ch is Node3D:
					var n3: Node3D = ch
					if k < 90:
						print("ROOMKID ", n3.name, " g=", n3.global_position, " vis=", n3.visible, " kids=", n3.get_child_count())
					k += 1
			print("ROOMKID total=", k)
			break
	for n in places.find_children("*", "Node3D", true, false):
		var nn: String = String((n as Node3D).name).to_lower()
		if nn.contains("hassan") or nn.contains("npc") or nn.contains("waiter"):
			print("NPCNODE ", (n as Node3D).name, " g=", (n as Node3D).global_position, " scale=", (n as Node3D).scale, " vis=", (n as Node3D).visible)
	print("ROOMCHECK done")
	get_tree().quit()

func _run_interiors() -> void :
	game_active = true
	hud.visible = false
	var pad: Node = get_node_or_null("/root/Pad")
	pad.ui_enabled = false
	await _frames(10)
	var fcam: = Camera3D.new()
	fcam.far = 600.0
	fcam.fov = 66.0
	add_child(fcam)
	fcam.current = true
	var cams: Dictionary = {
		"apartment": [Vector3(-4.1, 1.72, 4.2), Vector3(1.0, 1.05, -1.2)],
		"garage": [Vector3(-4.1, 1.72, -3.8), Vector3(4.0, 1.20, 1.0)],
		"shop": [Vector3(-4.1, 1.72, 3.8), Vector3(4.0, 1.40, -1.8)],
		"cafe": [Vector3(-4.1, 1.72, 3.8), Vector3(4.0, 1.30, 1.4)],
	}
	for id in cams.keys():
		var cp: Array = cams[id]
		var o: Vector3 = (places.places[id] as Dictionary)["origin"]
		fcam.global_position = o + (cp[0] as Vector3)
		fcam.look_at(o + (cp[1] as Vector3), Vector3.UP)
		await _frames(12)
		RenderingServer.force_draw(false)
		await _frames(2)
		RenderingServer.force_draw(false)
		print("SHOT id=", id, " at=", fcam.global_position, " cur=", fcam.current, " vp=", get_viewport().get_camera_3d().name if get_viewport().get_camera_3d() != null else "none")
		get_viewport().get_texture().get_image().save_png("/tmp/in_%s.png" % id)
		var pzc: float = float((places.places[id] as Dictionary)["origin"].z)
		var door: Vector3 = (places.places[id] as Dictionary)["ext_door"]
		player.global_position = Vector3(door.x + 1.1, 0.3, pzc + 1.15)
		player.velocity = Vector3.ZERO
		for dl in places.door_leaves:
			if absf(float((dl["pos"] as Vector3).z) - pzc) < 0.2:
				(dl["leaf"] as Node3D).rotation.y = deg_to_rad(104.0)
		await _frames(30)
		fcam.global_position = Vector3(door.x - 5.2, 1.75, pzc + 1.05)
		fcam.look_at(Vector3(door.x + 2.5, 1.15, pzc + 0.05), Vector3.UP)
		await _frames(12)
		RenderingServer.force_draw(false)
		await _frames(2)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/door_%s.png" % id)
	print("INTERIORS done")
	get_tree().quit()

func _run_probe() -> void :
	game_active = true
	hud.visible = false
	var pad: Node = get_node_or_null("/root/Pad")
	pad.ui_enabled = false
	await _frames(10)
	var fcam: = Camera3D.new()
	fcam.far = 600.0
	fcam.fov = 60.0
	add_child(fcam)
	fcam.current = true
	var shots: Array = [
		[Vector3(86.3, 1.6, -348.0), Vector3(89.5, 1.1, -348.0), "hassan"],
		[Vector3(81.2, 1.72, -343.6), Vector3(89.4, 1.15, -349.4), "shopwide"],
		[Vector3(81.2, 1.72, -352.4), Vector3(89.4, 1.15, -346.6), "shopwide2"],
	]
	for sh in shots:
		fcam.global_position = sh[0]
		fcam.look_at(sh[1], Vector3.UP)
		await _frames(4)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/probe_%s.png" % String(sh[2]))
	var so: Vector3 = (places.places["shop"] as Dictionary)["origin"]
	for c in places.get_children():
		if c is Node3D and (c as Node3D).position.distance_to(so) < 0.01:
			for ch in c.get_children():
				if ch is Node3D and (ch as Node3D).get_child_count() == 2 and String((ch as Node3D).name).begins_with("@"):
					var ab: AABB = (ch as Node3D).get_aabb()
					print("PROBE rig ", (ch as Node3D).name, " g=", (ch as Node3D).global_position, " aabb=", ab)
			break
	var big: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi3: = n as MeshInstance3D
		if mi3.mesh == null or not mi3.is_visible_in_tree():
			continue
		var ab3: AABB = mi3.global_transform * mi3.get_aabb()
		var v: float = ab3.size.x * ab3.size.y * ab3.size.z
		big.append([v, mi3.name, str(mi3.get_path()), ab3.size, ab3.get_center()])
	big.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var eye2: = Vector3(307.0, 1.7, 345.0)
	var cont: = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mc: = n as MeshInstance3D
		if mc.mesh == null or not mc.is_visible_in_tree():
			continue
		var abc: AABB = mc.global_transform * mc.get_aabb()
		if abc.has_point(eye2):
			cont.append([abc.size.x * abc.size.y * abc.size.z, mc.name, str(mc.get_path()), abc.size])
	cont.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	print("PROBE contains_eye n=", cont.size())
	for i4 in range(min(10, cont.size())):
		print("PROBE cont", i4, " vol=", snappedf(float(cont[i4][0]), 0.0), " name=", cont[i4][1], " path=", cont[i4][2], " size=", cont[i4][3])
	print("PROBE biggest:")
	for i3 in range(min(10, big.size())):
		print("PROBE big", i3, " vol=", snappedf(float(big[i3][0]), 0.0), " name=", big[i3][1], " path=", big[i3][2], " size=", big[i3][3], " ctr=", big[i3][4])
	var idx6: = 0
	print("PROBE tail names:")
	for n in find_children("*", "MeshInstance3D", true, false):
		if idx6 >= 1950 and idx6 < 2010:
			var mt: = n as MeshInstance3D
			var mtn: = "-"
			if mt.material_override is StandardMaterial3D:
				var smt: = mt.material_override as StandardMaterial3D
				mtn = str(smt.albedo_color) + " tex=" + (smt.albedo_texture.resource_path if smt.albedo_texture != null else "-")
			print("PROBE tail", idx6, " name=", mt.name, " path=", str(mt.get_path()), " mat=", mtn, " size=", (mt.global_transform * mt.get_aabb()).size)
		idx6 += 1
	print("PROBE done")
	get_tree().quit()

func _run_walkin() -> void :
	game_active = true
	hud.visible = false
	var pad: Node = get_node_or_null("/root/Pad")
	pad.ui_enabled = false
	await _frames(10)
	var fcam: = Camera3D.new()
	fcam.far = 600.0
	fcam.fov = 66.0
	add_child(fcam)
	fcam.current = true
	for id in ["apartment", "garage", "shop", "cafe"]:
		var o: Vector3 = (places.places[id] as Dictionary)["origin"]
		var zc: float = o.z
		player.global_position = Vector3(77.6, 0.3, zc)
		player.rotation.y = - PI * 0.5
		player.velocity = Vector3.ZERO
		cam.set("_yaw", - PI * 0.5)
		cam.snap = true
		pad.move_vec = Vector2(0.0, 1.0)
		await _frames(16)
		var p0: Vector3 = player.global_position
		fcam.global_position = Vector3(77.2, o.y + 1.61, zc + 1.5)
		fcam.look_at(Vector3(83.5, o.y + 1.1, zc - 0.2), Vector3.UP)
		await _frames(4)
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/walk_%s_threshold.png" % id)
		fcam.current = true
		var inside_at: int = -1
		var f: int = 0
		while f < 120:
			await _frames(1)
			f += 1
			if places.inside():
				inside_at = f
				break
		pad.move_vec = Vector2.ZERO
		await _frames(25)
		var p1: Vector3 = player.global_position
		print("WALKIN id=", id, " start=", p0, " inside_frame=", inside_at, " end=", p1, " inside=", places.inside(), " current=", places.current)
		# interior camera: just inside the doorway, in the far corner, looking
		# across the room so the room fills the frame instead of one blank wall
		var cams: Dictionary = {
			"apartment": [Vector3(81.5, 1.72, zc + 4.2), Vector3(86.6, 1.05, zc - 1.2)],
			"garage": [Vector3(81.5, 1.72, zc + 3.8), Vector3(89.6, 1.20, zc - 2.2)],
			"shop": [Vector3(81.5, 1.72, zc + 3.8), Vector3(89.6, 1.40, zc - 1.8)],
			"cafe": [Vector3(81.5, 1.72, zc + 3.8), Vector3(89.6, 1.30, zc + 1.4)],
		}
		var cp: Array = cams[id]
		var c0: Vector3 = cp[0]
		var c1: Vector3 = cp[1]
		fcam.global_position = c0
		fcam.look_at(c1, Vector3.UP)
		await _frames(12)
		RenderingServer.force_draw(false)
		await _frames(2)
		RenderingServer.force_draw(false)
		print("SHOT id=", id, " fcam=", fcam.global_position, " target=", c1, " cur=", fcam.current, " vp_cam=", get_viewport().get_camera_3d().name if get_viewport().get_camera_3d() != null else "none")
		get_viewport().get_texture().get_image().save_png("/tmp/walk_%s_inside.png" % id)
	print("WALKIN done")
	get_tree().quit()

func _run_gunshop() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	Story.stage = 4
	Story._apply_unlocks()
	Story.money = 60000
	places.enter_instant("shop")
	player.global_position += Vector3(0.0, 0.1, -2.6)
	player.rotation.y = 0.0
	for k in range(20):
		await get_tree().process_frame
	props.owned.erase("gun:pistol_1")
	WeaponHand.release(player)
	print("GUNSHOP spots=", places.gun_spots.size(), " money=", Story.money)
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 62.0
	add_child(cam3)
	var pp: Vector3 = player.global_position
	cam3.global_position = pp + Vector3(0.0, 1.65, 2.9)
	cam3.look_at(pp + Vector3(0.0, 1.3, -4.4), Vector3.UP)
	cam3.current = true
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/gunshop_racks.png")
	for probe in [Vector3(-1.47, 0.0, -2.3), Vector3(0.0, 0.0, -2.3), Vector3(1.47, 0.0, -2.3), Vector3(3.2, 0.0, -1.0)]:
		var tgt: Dictionary = places.target_near(pp + probe)
		print("GUNSHOP probe=", probe, " kind=", tgt.get("kind", "none"), " id=", tgt.get("id", ""), " key=", tgt.get("label_key", ""), " prompt=", tgt.get("label_dyn", ""))
	props.use("gun:pistol_1")
	for k in range(8):
		await get_tree().process_frame
	print("GUNSHOP after buy money=", Story.money, " owned=", props.owned.keys(), " held=", WeaponHand.held_id(player))
	cam3.global_position = pp + Vector3(1.3, 1.25, 1.5)
	cam3.look_at(pp + Vector3(0.0, 0.95, 0.0), Vector3.UP)
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/gunshop_hand.png")
	# a close up of the hand so the gun in the fist is unambiguous
	var sk2: Skeleton3D = WeaponHand.skeleton_of(player)
	if sk2 != null:
		var bi2: int = sk2.find_bone("RightHand")
		var hand: Vector3 = sk2.global_transform * sk2.get_bone_global_pose(bi2).origin
		var fb2: Basis = player.global_transform.basis
		cam3.global_position = hand + fb2 * Vector3(0.55, 0.30, 0.75)
		cam3.look_at(hand, Vector3.UP)
		for k in range(8):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/gunshop_fist.png")
		print("GUNSHOP fist saved at ", hand)
	print("GUNSHOP saved")
	get_tree().quit()

func _run_gunhand() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	_hide_canvas(get_tree().root)
	for k in range(8):
		await get_tree().process_frame
	var sk: Skeleton3D = null
	for s0 in player.find_children("*", "Skeleton3D", true, false):
		sk = s0
		break
	if sk == null:
		print("GUNHAND no skeleton")
		get_tree().quit()
		return
	var bi: int = sk.find_bone("RightHand")
	print("GUNHAND skeleton bones=", sk.get_bone_count(), " RightHand=", bi)
	var att: BoneAttachment3D = BoneAttachment3D.new()
	sk.add_child(att)
	att.bone_name = "RightHand"
	var res: Resource = load("res://assets/weapons/Pistol_1.obj")
	var gm: MeshInstance3D = MeshInstance3D.new()
	gm.mesh = res as Mesh
	var centre: Vector3 = (res as Mesh).get_aabb().get_center()
	gm.position = - centre
	var pivot: Node3D = Node3D.new()
	# a child of a bone inherits the armature's node scale (0.01 on this model),
	# so the gun scale is compensated by the skeleton's world scale or the gun
	# comes out a couple of millimetres long
	var comp: float = 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.000001)
	pivot.scale = Vector3.ONE * 0.1319 * comp
	print("GUNHAND comp=", comp, " final_scale=", pivot.scale.x)
	pivot.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	pivot.add_child(gm)
	att.add_child(pivot)
	for k in range(6):
		await get_tree().process_frame
	print("GUNHAND bone_global=", sk.global_transform * sk.get_bone_global_pose(bi).origin)
	print("GUNHAND att_global=", att.global_position, " pivot_global=", pivot.global_position, " mesh_global=", gm.global_position)
	print("GUNHAND mesh_aabb=", (res as Mesh).get_aabb(), " gun_scale=", pivot.scale.x)
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 40.0
	add_child(cam3)
	var pp: Vector3 = player.global_position
	var fb: Basis = player.global_transform.basis
	cam3.global_position = pp + fb * Vector3(1.1, 1.1, 1.9)
	cam3.look_at(pp + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	cam3.current = true
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/gunhand.png")
	print("GUNHAND saved")
	get_tree().quit()

func _run_crowdstreet() -> void :
	game_active = false
	hud.visible = false
	_hide_canvas(get_tree().root)
	for k in range(8):
		await get_tree().process_frame
	var base: Vector3 = player.global_position + Vector3(0.0, 0.0, 8.0)
	for i in range(4):
		var c: Node3D = Avatar.make_crowd(i)
		if c == null:
			print("CROWDSTREET null ", i)
			continue
		add_child(c)
		c.global_position = base + Vector3(-2.4 + 1.6 * float(i), 0.0, 0.0)
		c.rotation = Vector3(0.0, PI, 0.0)
		var ap: AnimationPlayer = Avatar.player_of(c)
		print("CROWDSTREET ", i, " h=", snappedf(c.scale.y, 0.001), " clips=", ap.get_animation_list() if ap != null else [], " shirt=", Avatar.CROWD_SHIRTS[i % Avatar.CROWD_SHIRTS.size()])
		if ap != null:
			ap.play("Walk")
			ap.seek(0.2 + 0.17 * float(i), true)
	for k in range(8):
		await get_tree().process_frame
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 45.0
	add_child(cam3)
	cam3.global_position = base + Vector3(0.0, 1.35, 3.4)
	cam3.look_at(base + Vector3(0.0, 0.95, 0.0), Vector3.UP)
	cam3.current = true
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/crowdstreet.png")
	print("CROWDSTREET saved")
	get_tree().quit()

func _run_playerwalk() -> void :
	game_active = false
	hud.visible = false
	_hide_canvas(get_tree().root)
	for k in range(8):
		await get_tree().process_frame
	player.global_position = player.global_position + Vector3(0.0, 0.0, 9.0)
	for k in range(4):
		await get_tree().process_frame
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 42.0
	add_child(cam3)
	var pp: Vector3 = player.global_position
	var fb: Basis = player.global_transform.basis
	cam3.global_position = pp + fb * Vector3(2.6, 1.2, 1.2)
	cam3.look_at(pp + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	cam3.current = true
	player.set_process(false)
	player.set_physics_process(false)
	var ap: AnimationPlayer = player.ual_ap
	if ap == null:
		for a0 in player.find_children("*", "AnimationPlayer", true, false):
			ap = a0
			break
	if ap == null:
		print("PLAYERWALK no animplayer")
		get_tree().quit()
		return
	for nm in ["Walk", "Jog_Fwd"]:
		ap.play(nm)
		ap.seek(0.30, true)
		ap.pause()
		for k in range(8):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/player_%s.png" % nm)
		print("PLAYERWALK saved ", nm, " len=", ap.get_animation(nm).length, " pos=", ap.current_animation_position)
	get_tree().quit()

func _run_crowdhand() -> void :
	game_active = false
	hud.visible = false
	_hide_canvas(get_tree().root)
	for k in range(6):
		await get_tree().process_frame
	var ps: PackedScene = load("res://assets/models/people/crowd_man.glb")
	var m: Node3D = ps.instantiate()
	add_child(m)
	m.global_position = player.global_position + Vector3(0.0, 0.0, 5.0)
	for ap in m.find_children("*", "AnimationPlayer", true, false):
		var apl: AnimationPlayer = ap
		print("CROWD anim clips=", apl.get_animation_list())
		if apl.has_animation("Man_Idle"):
			apl.play("Man_Idle")
		break
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mm: MeshInstance3D = mi
		if mm.mesh == null:
			continue
		print("CROWD mesh=", mm.name, " aabb=", mm.mesh.get_aabb())
		for si in range(mm.mesh.get_surface_count()):
			var mat: Material = mm.mesh.surface_get_material(si)
			print("CROWD   surf", si, " verts=", (mm.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " mat=", (mat.resource_path if mat != null else "<null>"))
	var sk: Skeleton3D = null
	for s0 in m.find_children("*", "Skeleton3D", true, false):
		sk = s0
		break
	var hand: Vector3 = m.global_position + Vector3(0.0, 1.0, 0.0)
	if sk != null:
		print("CROWD bones=", sk.get_bone_count())
		for i in sk.get_bone_count():
			var nm: String = sk.get_bone_name(i)
			if nm.find("Palm") >= 0 or nm.find("Finger") >= 0 or nm.find("Thumb") >= 0:
				print("CROWD bone ", nm, " local=", sk.get_bone_global_pose(i).origin)
		var bi: int = sk.find_bone("Palm.R")
		if bi >= 0:
			hand = sk.global_transform * sk.get_bone_global_pose(bi).origin
	print("CROWD hand_world=", hand)
	var mn: Vector3 = Vector3(INF, INF, INF)
	var mx: Vector3 = Vector3(-INF, -INF, -INF)
	if sk != null:
		for i in sk.get_bone_count():
			var wp: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
			mn = mn.min(wp)
			mx = mx.max(wp)
	print("CROWD bone_span=", mx - mn, " mn=", mn, " mx=", mx)
	var hgt: float = maxf(mx.y - mn.y, 0.001)
	var sc: float = 1.78 / (hgt * 1.06)
	m.scale = Vector3.ONE * sc
	for k in range(4):
		await get_tree().process_frame
	if sk != null:
		var bi2: int = sk.find_bone("Palm.R")
		if bi2 >= 0:
			hand = sk.global_transform * sk.get_bone_global_pose(bi2).origin
	print("CROWD scaled hand=", hand, " scale=", sc)
	var centre: Vector3 = m.global_position + Vector3(0.0, 0.9, 0.0)
	var away: Vector3 = (hand - centre).normalized()
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 40.0
	add_child(cam3)
	cam3.current = true
	for a in range(3):
		var ang: float = deg_to_rad(-40.0 + 55.0 * float(a))
		var dir: Vector3 = away.rotated(Vector3.UP, ang)
		cam3.global_position = hand + dir * 0.42 + Vector3(0.0, 0.02, 0.0)
		cam3.look_at(hand, Vector3.UP)
		for k in range(6):
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/crowdhand%d.png" % a)
		print("CROWDHAND saved ", a)
	var mid: Vector3 = away.rotated(Vector3.UP, deg_to_rad(35.0))
	cam3.global_position = hand + mid * 1.15 + Vector3(0.0, 0.10, 0.0)
	cam3.look_at(hand, Vector3.UP)
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/crowdmid.png")
	print("CROWDMID saved")
	cam3.global_position = m.global_position + Vector3(0.9, 1.15, 1.9)
	cam3.look_at(m.global_position + Vector3(0.0, 0.95, 0.0), Vector3.UP)
	for k in range(8):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/crowdbody.png")
	print("CROWDBODY saved")
	get_tree().quit()

func _run_dressshot() -> void :
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	_hide_canvas(get_tree().root)
	for k in range(8):
		await get_tree().process_frame
	# pedestrians are the same model; hide them so the frame shows the player
	# move the player to clear ground so no pedestrian stands in the frame
	player.global_position = player.global_position + Vector3(0.0, 0.0, 9.0)
	for k in range(4):
		await get_tree().process_frame
	var cam3: = Camera3D.new()
	cam3.far = 400.0
	cam3.fov = 42.0
	add_child(cam3)
	var pp: Vector3 = player.global_position
	var fb: Basis = player.global_transform.basis
	cam3.global_position = pp + fb * Vector3(0.9, 1.25, 3.0)
	cam3.look_at(pp + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	cam3.current = true
	for k in range(6):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/dressshot.png")
	print("DRESSSHOT saved")
	get_tree().quit()


func _run_chardbg() -> void :
	var pl: Node = player
	print("CHARDBG player=", pl, " children=", pl.get_child_count() if pl != null else -1)
	if pl == null:
		get_tree().quit()
		return
	for mi in pl.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		print("CHARDBG node=", String(m.get_path()).replace(String(pl.get_path()), ""), " visible=", m.visible, " mesh=", m.mesh)
		if m.mesh == null:
			continue
		for si in range(m.mesh.get_surface_count()):
			var mat: Material = m.mesh.surface_get_material(si)
			var line: String = "CHARDBG   surf" + str(si) + " mat=" + (mat.resource_path if mat != null else "<null>")
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat
				line += " albedo_tex=" + (sm.albedo_texture.resource_path if sm.albedo_texture != null else "<none>")
				line += " albedo=" + str(sm.albedo_color)
				line += " shading=" + str(sm.shading_mode)
			print(line)
		if m.material_override != null:
			print("CHARDBG   override=", m.material_override.resource_path)
	get_tree().quit()


func _run_cardbg() -> void :
	var uargs: = OS.get_cmdline_user_args()
	var id: String = "casini-75"
	for i in range(uargs.size()):
		if uargs[i] == "--cardbg" and i + 1 < uargs.size():
			id = uargs[i + 1]
	var c: Dictionary = CarReg.get_car(id)
	print("DBG car ", id, " model=", c.get("model", "?"), " scale=", c.get("scale", 0), " axis=", c.get("axis", "?"), " wheel=", c.get("wheel", "?"))
	var ps: PackedScene = load(String(c["model"]))
	if ps == null:
		print("DBG loadfail")
		get_tree().quit()
		return
	var n: Node3D = ps.instantiate()
	n.scale = Vector3.ONE * float(c["scale"])
	if String(c["axis"]) == "x":
		n.rotation_degrees.y = 90.0
	add_child(n)
	await get_tree().process_frame
	var stack: Array = [n]
	var count: int = 0
	while not stack.is_empty() and count < 80:
		var x: Node = stack.pop_back()
		count += 1
		var line: String = "DBG   " + String(x.get_path()).replace(String(n.get_path()), "")
		line += "  [" + x.get_class() + "]"
		if x is MeshInstance3D:
			var mi: MeshInstance3D = x
			if mi.mesh == null:
				line += " mesh=null"
			else:
				var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
				line += " aabb=" + str(ab.size.snapped(Vector3(0.01, 0.01, 0.01))) + " min_y=" + str(snappedf(ab.position.y, 0.001))
		if x is Node3D:
			var n3: Node3D = x
			line += " pos=" + str(n3.position.snapped(Vector3(0.01, 0.01, 0.01))) + " scl=" + str(n3.scale.snapped(Vector3(0.01, 0.01, 0.01)))
		print(line)
		for ch in x.get_children():
			stack.append(ch)
	print("DBG total_nodes=", count)
	get_tree().quit()


func _run_carswapall() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/carswap")
	game_active = false
	hud.visible = false
	if map != null:
		map.set_process(false)
		map.visible = false
	if hud != null:
		hud.set_process(false)
	_hide_canvas(get_tree().root)
	var cam: = Camera3D.new()
	cam.far = 800.0
	cam.fov = 50.0
	add_child(cam)
	var cp: Vector3 = car.global_position
	cam.global_position = cp + Vector3(5.4, 2.0, 6.0)
	cam.look_at(cp + Vector3(0.0, 0.55, 0.0), Vector3.UP)
	cam.current = true
	var only: String = "all"
	var uargs: = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--carswapall" and i + 1 < uargs.size():
			only = uargs[i + 1]
	for c in CarReg.CARS:
		var id: String = String(c["id"])
		if only != "all" and id != only:
			continue
		car.use_registry_car(id)
		for k in range(4):
			await get_tree().process_frame
		# measure: tyre bottoms and body bottom against the road under the car
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var from: Vector3 = car.global_position + Vector3(0.0, 12.0, 0.0)
		var q: = PhysicsRayQueryParameters3D.create(from, from - Vector3(0.0, 24.0, 0.0))
		var hit: Dictionary = space.intersect_ray(q)
		var gy: float = float(hit["position"].y) if not hit.is_empty() else 0.0
		var tyre_min: float = 99.0
		for w in car.vendor_wheels:
			var wn: Node3D = w["n"] as Node3D
			for mi in wn.find_children("*", "MeshInstance3D", true, false):
				var m3: MeshInstance3D = mi
				if m3.mesh == null:
					continue
				var ab: AABB = m3.global_transform * m3.mesh.get_aabb()
				tyre_min = minf(tyre_min, ab.position.y)
		var body_min: float = 99.0
		if car.vendor_node != null:
			for mi in car.vendor_node.find_children("*", "MeshInstance3D", true, false):
				var m4: MeshInstance3D = mi
				if m4.mesh == null:
					continue
				var ab2: AABB = m4.global_transform * m4.mesh.get_aabb()
				body_min = minf(body_min, ab2.position.y)
		print("SWAPSHOT ", id, " ground_y=", snappedf(gy, 0.001), " tyre_min=", snappedf(tyre_min, 0.001), " gap=", snappedf(tyre_min - gy, 0.001), " body_below_tyre=", snappedf(tyre_min - body_min, 0.001))
		RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png("/tmp/carswap/%s.png" % id)
	print("SWAPALL done")
	get_tree().quit()


const USE_PERSON_MODEL: bool = false

func _wire_player_model() -> void :
	# the stand-in is primitives with no materials, so the player renders as bare
	# skin-coloured geometry. Dress it: shirt, trousers, shoes, skin, hair.
	# The real person_Male.glb has 147-byte placeholder textures, so it stays off
	# until the original textures turn up.
	if player == null or player.rig == null:
		print("DRESS no rig")
		return
	var rig: Node3D = player.rig
	if USE_PERSON_MODEL:
		_wire_person_model(rig)
		return
	var shirt: StandardMaterial3D = _flat(Color(0.13, 0.26, 0.52))
	var trousers: StandardMaterial3D = _flat(Color(0.15, 0.16, 0.19))
	var skin: StandardMaterial3D = _flat(Color(0.72, 0.53, 0.40))
	var dark: StandardMaterial3D = _flat(Color(0.06, 0.06, 0.07))
	var hair: StandardMaterial3D = _flat(Color(0.10, 0.08, 0.07))
	for ch in rig.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = ch
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		var ymin: float = ab.position.y - player.global_position.y
		var ymax: float = ymin + ab.size.y
		var cx: float = ab.get_center().x - player.global_position.x
		var mat: StandardMaterial3D = shirt
		if ymax <= 0.14:
			mat = dark
		elif ymax <= 0.56:
			mat = trousers
		elif ymax <= 1.02 and ab.size.y > 0.25:
			mat = trousers
		elif ymax <= 1.12:
			mat = trousers
		elif ymax >= 1.77 and ab.size.x > 0.20:
			mat = hair
		elif ymax >= 1.60:
			mat = dark if ab.size.y < 0.08 else skin
		elif absf(cx) > 0.20:
			mat = skin if ymin < 1.15 else shirt
		mi.material_override = mat
	print("DRESS done")

func _flat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	return m

func _wire_person_model(rig: Node3D) -> void :
	var prim_min: float = 0.0
	var have_prim: bool = false
	for ch in rig.find_children("*", "MeshInstance3D", true, false):
		var pm: MeshInstance3D = ch
		if pm.mesh == null:
			continue
		var pa: AABB = pm.global_transform * pm.mesh.get_aabb()
		prim_min = pa.position.y if not have_prim else minf(prim_min, pa.position.y)
		have_prim = true
	for ch in rig.find_children("*", "MeshInstance3D", true, false):
		(ch as MeshInstance3D).visible = false
	var ps: PackedScene = load("res://assets/models/people/camper.glb")
	if ps == null:
		print("PLAYERMODEL loadfail")
		return
	var m: Node3D = ps.instantiate()
	rig.add_child(m)
	var ab: AABB = AABB()
	var first: bool = true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var x: MeshInstance3D = mi
		if x.mesh == null:
			continue
		var a2: AABB = x.global_transform * x.mesh.get_aabb()
		ab = a2 if first else ab.merge(a2)
		first = false
	if ab.size.y > 0.01:
		m.scale = Vector3.ONE * (1.8 / ab.size.y)
	var ab2: AABB = AABB()
	var first2: bool = true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var x2: MeshInstance3D = mi
		if x2.mesh == null:
			continue
		var a3: AABB = x2.global_transform * x2.mesh.get_aabb()
		ab2 = a3 if first2 else ab2.merge(a3)
		first2 = false
	if not first2 and have_prim:
		m.position.y += prim_min - ab2.position.y
	player_model = m
	for ap in m.find_children("*", "AnimationPlayer", true, false):
		player_anim = ap as AnimationPlayer
		break
	if player_anim != null:
		var names: Array = player_anim.get_animation_list()
		print("PLAYERMODEL clips=", names)
		if names.size() > 0:
			player_anim.play(String(names[0]))
	print("PLAYERMODEL src_h=", snappedf(ab.size.y, 0.01), " scale=", snappedf(m.scale.y, 0.001), " anim=", player_anim != null)

func _run_carshow() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/carshow")
	game_active = true
	if map != null:
		map.set_process(false)
		map.visible = false
	if hud != null:
		hud.set_process(false)
		hud.visible = false
	_hide_canvas(get_tree().root)
	var uargs: = OS.get_cmdline_user_args()
	var id: String = "casini-75"
	for i in range(uargs.size()):
		if uargs[i] == "--carshow" and i + 1 < uargs.size():
			id = uargs[i + 1]
	car.use_registry_car(id)
	var cam: = Camera3D.new()
	cam.far = 800.0
	cam.fov = 55.0
	add_child(cam)
	var cp: Vector3 = car.global_position
	cam.global_position = cp + Vector3(4.5, 2.2, 6.5)
	cam.look_at(cp + Vector3(0.0, 0.8, 0.0), Vector3.UP)
	cam.current = true
	for k in range(40):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/carshow/%s.png" % id)
	print("CARSHOW done ", id, " wheels=", car.vendor_wheels.size())
	var w0: Node3D = car.vendor_wheels[0]["n"] as Node3D
	var b0: Basis = w0.transform.basis
	car.linear_velocity = - car.global_transform.basis.z * 12.0
	for k in range(24):
		await get_tree().process_frame
	var ang: float = b0.get_rotation_quaternion().angle_to(w0.transform.basis.get_rotation_quaternion())
	print("CARSHOW spin=", car.vendor_spin, " wheel_delta_rad=", ang, " speed=", car.linear_velocity.length())
	# hold accelerate + steer right so the front wheels are visibly turned in the frame
	Input.action_press("accelerate")
	Input.action_press("steer_right")
	for k in range(30):
		await get_tree().process_frame
	print("CARSHOW steering=", car.steering, " speed2=", car.linear_velocity.length())
	# follow-cam: put the camera beside the moving car (the game camera owns the frame, so drive it)
	var cb: Basis = car.global_transform.basis
	cam.global_position = car.global_position + cb * Vector3(4.2, 1.9, 5.4)
	cam.look_at(car.global_position + Vector3(0, 0.7, 0), Vector3.UP)
	cam.current = true
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/carshow/%s_moving.png" % id)
	get_tree().quit()


func _run_findred() -> void :
	await get_tree().process_frame
	var pt: = Vector3(79.7, 3.2, -348.0)
	var stack: Array = [get_tree().root]
	var seen: = 0
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			seen += 1
			var mi: MeshInstance3D = n
			var g: AABB = mi.global_transform * mi.get_aabb()
			var alb: = Color(1, 1, 1)
			var texn: = ""
			var mat: = mi.material_override
			if mat is StandardMaterial3D:
				alb = (mat as StandardMaterial3D).albedo_color
				if (mat as StandardMaterial3D).albedo_texture != null:
					texn = (mat as StandardMaterial3D).albedo_texture.resource_path
			if g.has_point(pt) or (alb.r > 0.6 and alb.g < 0.5 and alb.b < 0.4 and maxf(g.size.x, maxf(g.size.y, g.size.z)) > 3.0):
				print("REDHIT name=", mi.name, " parent=", mi.get_parent().name, " pscript=", mi.get_parent().get_script().resource_path if mi.get_parent().get_script() != null else "-", " size=", g.size, " pos=", g.position, " alb=", alb, " tex=", texn)
	print("FINDRED done meshes=", seen)
	get_tree().quit()


func _run_facecheck() -> void :
	game_active = true
	hud.visible = false
	_hide_canvas(get_tree().root)
	for k in range(6):
		await get_tree().process_frame
	player.global_position = Vector3(60.0, 0.3, -348.0)
	player.rotation.y = 0.0
	for k in range(6):
		await get_tree().process_frame
	var c: = Camera3D.new()
	c.far = 200.0
	c.fov = 45.0
	add_child(c)
	c.global_position = player.global_position + Vector3(0.0, 1.1, 5.0)
	c.look_at(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	c.current = true
	for k in range(6):
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/face_zero.png")
	print("FACECHECK camera at +z looking -z, player yaw 0")
	get_tree().quit()


func _run_movecheck() -> void :
	game_active = true
	hud.visible = false
	for k in range(8):
		await get_tree().process_frame
	player.global_position = Vector3(60.0, 0.3, -348.0)
	player.rotation.y = 0.0
	await get_tree().process_frame
	var t0: = Time.get_ticks_msec()
	Input.action_press("accelerate")
	for k in range(40):
		await get_tree().physics_frame
	var p1: = player.global_position
	Input.action_release("accelerate")
	print("MOVECHECK forward 40 physics frames from (60,0.3,-348) to ", p1, " in ", Time.get_ticks_msec() - t0, " ms")
	print("MOVECHECK player yaw now ", rad_to_deg(player.rotation.y), " cam yaw ", rad_to_deg(cam._yaw), " cam pos ", cam.global_position)
	await _frames(4)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("/tmp/move_forward.png")
	get_tree().quit()


var _warm_cam: Camera3D = null
var _warm_queue: Array = []
var _warm_vp: SubViewport = null
var _warm_t: = 0
var _warm_done: = 0

func _warm_begin() -> void :
	if places == null or places.places.is_empty():
		return
	var anchor: Vector3 = player.global_position if player != null else Vector3.ZERO
	var keys: Array = places.places.keys()
	keys.sort_custom(func(x, y):
		var ox: Vector3 = (places.places[x] as Dictionary)["origin"]
		var oy: Vector3 = (places.places[y] as Dictionary)["origin"]
		return ox.distance_to(anchor) < oy.distance_to(anchor))
	_warm_queue = keys
	for a in OS.get_cmdline_user_args():
		if a.begins_with("warmmax="):
			var wm: = int(a.substr(8))
			if wm > 0 and _warm_queue.size() > wm:
				_warm_queue = _warm_queue.slice(0, wm)
	_warm_vp = SubViewport.new()
	_warm_vp.size = Vector2i(64, 64)
	_warm_vp.world_3d = get_viewport().world_3d
	_warm_vp.own_world_3d = false
	_warm_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_warm_vp)
	_warm_cam = Camera3D.new()
	_warm_cam.far = 80.0
	_warm_cam.fov = 70.0
	_warm_vp.add_child(_warm_cam)
	_warm_cam.current = true
	_warm_t = Time.get_ticks_msec()

var _city_warmed: = false

func _prewarm_city() -> void :
	var pc: = Camera3D.new()
	pc.fov = 90.0
	pc.far = 2200.0
	pc.near = 1.0
	add_child(pc)
	pc.look_at_from_position(Vector3(0, 900, 0), Vector3(0, 0, 0.01), Vector3.FORWARD)
	pc.current = true
	var t0: = Time.get_ticks_msec()
	await _frames(2)
	print("PREWARM city frames=2 ms=", Time.get_ticks_msec() - t0, " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	pc.queue_free()
	if cam != null:
		cam.current = true

func _warm_step() -> bool:
	if _warm_cam == null:
		return true
	if _warm_queue.is_empty():
		if _warm_vp != null:
			_warm_vp.queue_free()
			_warm_vp = null
		_warm_cam = null
		print("WARM done total_ms=", Time.get_ticks_msec() - _warm_t, " boot_closed=", _boot_closed)
		if boot != null:
			boot.phase("warm", Time.get_ticks_msec() - _warm_t)
		return true
	if not _boot_closed and _warm_done >= 3:
		return false
	_warm_done += 1
	var id: = String(_warm_queue.pop_front())
	var o: Vector3 = (places.places[id] as Dictionary)["origin"]
	_warm_cam.global_position = Vector3(o.x - 3.0, o.y + 1.7, o.z)
	_warm_cam.look_at(Vector3(o.x + 3.0, o.y + 1.2, o.z), Vector3.UP)
	if _warm_vp != null:
		_warm_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	print("WARM ", id, " at_ms=", Time.get_ticks_msec() - _warm_t)
	return false


## Every parked car against every building footprint and against every other
## parked car. This is the "always deformed" case: cars fused into walls or
## into each other.
func _run_baysweep() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	var walls: Array = []
	for node in city.coll.get_children():
		var cs: = node as CollisionShape3D
		if cs == null:
			continue
		var box: = cs.shape as BoxShape3D
		if box != null and box.size.y > 1.0:
			var w: = Vector2(box.size.x, box.size.z)
			walls.append(Rect2(Vector2(cs.position.x, cs.position.z) - w * 0.5, w))
	print("BAYSWEEP walls=", walls.size())
	var cars: Array = []
	var parked_meshes: = 0
	for n in city.get_children():
		var mmi: = n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		if absf(mmi.visibility_range_end - float(city.VIS_PARKED)) > 0.5:
			continue
		parked_meshes += 1
		var aabb: AABB = mmi.multimesh.mesh.get_aabb()
		var half_x: = maxf(aabb.size.x, aabb.size.z) * 0.5
		for k in range(mmi.multimesh.instance_count):
			var tr: Transform3D = mmi.multimesh.get_instance_transform(k)
			var p2: = Vector2(tr.origin.x, tr.origin.z)
			var b: = tr.basis
			var fwd: = Vector2(b.z.x, b.z.z)
			var side: = Vector2(b.x.x, b.x.z)
			var ext: = Vector2(absf(fwd.x) * aabb.size.z + absf(side.x) * aabb.size.x, absf(fwd.y) * aabb.size.z + absf(side.y) * aabb.size.x) * 0.5
			cars.append({"p": p2, "e": ext, "r": Rect2(p2 - ext, ext * 2.0), "i": k})
	print("BAYSWEEP parked_meshes=", parked_meshes, " cars=", cars.size())
	var in_wall: = 0
	var examples: Array = []
	for c in cars:
		for w2 in walls:
			if (c["r"] as Rect2).intersects(w2):
				in_wall += 1
				if examples.size() < 12:
					examples.append("car@%s in wall@%s" % [str(c["p"]), str(w2.position)])
				break
	var in_car: = 0
	var car_ex: Array = []
	for a in range(cars.size()):
		for bb in range(a + 1, cars.size()):
			if (cars[a]["r"] as Rect2).intersects(cars[bb]["r"]):
				in_car += 1
				if car_ex.size() < 12:
					car_ex.append("car@%s over car@%s" % [str(cars[a]["p"]), str(cars[bb]["p"])])
	print("BAYSWEEP cars_in_buildings=", in_wall, " car_pairs_overlapping=", in_car)
	for e in examples:
		print("BAYSWEEP  ", e)
	for e2 in car_ex:
		print("BAYSWEEP  ", e2)
	DirAccess.make_dir_recursive_absolute("/tmp/bay")
	var cam2: = Camera3D.new()
	cam2.fov = 70.0
	cam2.far = 600.0
	add_child(cam2)
	cam2.current = true
	var shots: = 0
	for c3 in cars:
		if shots >= 6:
			break
		var p3: Vector3 = Vector3((c3["p"] as Vector2).x, 0.0, (c3["p"] as Vector2).y)
		if p3.length() < 60.0:
			continue
		cam2.global_position = p3 + Vector3(4.5, 2.6, 4.5)
		cam2.look_at(p3 + Vector3(0.0, 0.6, 0.0), Vector3.UP)
		await _frames(8)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bay/car_%d.png" % shots)
		shots += 1
	print("BAYSWEEP shots=", shots)
	print("BAYSWEEP done")
	get_tree().quit()


## The showroom display cars are raw vendor models, and those models carry their
## own physics bodies. If those are being simulated, the cars will sink or split
## over time. Watch them for fifteen seconds.
func _run_showroomdrift() -> void :
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/drift")
	var cx: float = city.road_x(6) + 8.0 + 52.0
	var c: = Camera3D.new()
	c.fov = 70.0
	c.far = 400.0
	add_child(c)
	c.global_position = Vector3(cx - 2.0, 2.6, showroom_front_z - 6.0)
	c.look_at(Vector3(cx + 3.0, 0.6, showroom_front_z - 16.0), Vector3.UP)
	c.current = true
	await _frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/drift/t0.png")
	for b in find_children("*", "VehicleBody3D", true, false):
		print("DRIFT t0 body=", b.name, " y=", snappedf((b as Node3D).global_position.y, 0.01), " x=", snappedf((b as Node3D).global_position.x, 0.01))
	await _frames(140)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/drift/t1.png")
	for b2 in find_children("*", "VehicleBody3D", true, false):
		print("DRIFT t1 body=", b2.name, " y=", snappedf((b2 as Node3D).global_position.y, 0.01), " x=", snappedf((b2 as Node3D).global_position.x, 0.01))
	print("DRIFT done")
	get_tree().quit()

func _dump_bay(c: Vector3) -> void :
	var n: int = 0
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		var p: Vector3 = mi.global_position
		if abs(p.x - c.x) < 4.2 and abs(p.z - c.z) < 4.2 and p.y > 0.05 and p.y < 4.0:
			var col: = Color(9, 9, 9)
			if mi.material_override is StandardMaterial3D:
				col = (mi.material_override as StandardMaterial3D).albedo_color
			print("BAYDUMP ", mi.name, " pos=", p, " col=", col)
			n += 1
	print("BAYDUMP count=", n)


## Park the car at the kerb and look out of the side window at the building beside
## it: the view a player gets of a near kit facade from inside a car.
func _run_incarshot() -> void :
	DirAccess.make_dir_recursive_absolute("/tmp/shots4")
	await _job_enter_game()
	player.frozen = true
	await _frames(4)
	player.enter_car()
	await _frames(10)
	car.global_transform = Transform3D(Basis(Vector3.UP, - PI * 0.5), Vector3(245.0, 0.6, -292.0))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _frames(24)
	var sc: = Camera3D.new()
	sc.far = 400.0
	sc.fov = 68.0
	add_child(sc)
	sc.global_position = car.global_position + Vector3(0.0, 1.22, 0.0)
	sc.look_at(car.global_position + Vector3(0.0, 1.9, 7.0), Vector3.UP)
	sc.current = true
	await _frames(24)
	_hide_ui_for_shot()
	await _frames(3)
	get_viewport().get_texture().get_image().save_png("/tmp/shots4/incar.png")
	print("INCARSHOT at=", sc.global_position, " car=", car.global_position)
	sc.current = false
	sc.queue_free()


## Render the update panel in its three states at the phone's real size, so the
## layout can be looked at instead of assumed.
func _run_updatepanel() -> void:
	if boot != null and is_instance_valid(boot):
		boot.queue_free()          # the loading screen would cover the panel
	await get_tree().create_timer(0.6).timeout
	var client: Node = load("res://scripts/update_client.gd").new()
	add_child(client)
	var panel: CanvasLayer = load("res://scripts/update_panel.gd").new()
	add_child(panel)
	await get_tree().process_frame
	panel.attach(client)
	client.update_available.emit({"version_code": 45, "version_name": "0.50", "size": 103809024})
	client.progress.emit(47185920, 103809024)
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/update_panel.png")
	client.progress.emit(103809024, 103809024)
	await get_tree().create_timer(0.1).timeout
	client.ready_to_install.emit("/tmp/x.apk")
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/update_panel_ready.png")
	# a real failure never follows a finished download: rewind to a partial first
	client.update_available.emit({"version_code": 45, "version_name": "0.50", "size": 103809024})
	client.progress.emit(68157440, 103809024)
	await get_tree().create_timer(0.1).timeout
	client.failed.emit("the download stopped sending data after 5 attempts; the partial file is kept and will resume next time")
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/update_panel_failed.png")
	print("PANELSHOTS done")
	get_tree().quit()


var _update_check_started: bool = false
var _update_t0: int = 0

## Kick off the update check once, after control is granted. Everything inside is
## asynchronous: the manifest fetch is an HTTPRequest and the download is polled
## from _process, so nothing here can hold a frame.
func _start_update_check() -> void:
	if _update_check_started:
		return
	if "--noupdate" in OS.get_cmdline_user_args():
		return   # the probe that measures launch time with the check taken out entirely
	_update_check_started = true
	# a couple of seconds of play before anything is loaded for this: building the
	# nodes costs a script compile and a font load, and that hitch must not land on
	# his first frames
	await get_tree().create_timer(2.0).timeout
	_update_t0 = Time.get_ticks_msec()
	var c: Node = load("res://scripts/update_client.gd").new()
	add_child(c)
	var panel: CanvasLayer = load("res://scripts/update_panel.gd").new()
	add_child(panel)
	panel.attach(c)
	panel.install_pressed.connect(func() -> void: print("UPDATE install -> ", c.install()))
	c.check()
	print("UPDATE create_ms=%d" % [Time.get_ticks_msec() - _update_t0])
	await get_tree().process_frame
	await get_tree().process_frame
	print("BOOT updatecheck started_at_ms=%d two_frames_after_ms=%d" % [_update_t0, Time.get_ticks_msec()])


## Is the per-step engine cost the sync_to_physics cast of the traffic boxes?
## Same scene, same camera, three states: bodies being moved, bodies left where
## they are, bodies with their shapes disabled.
func _run_synctest() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 600:
		guard += 1
		await get_tree().process_frame
	if cam != null:
		cam.set_process(false)
		cam.set_physics_process(false)
	player.in_car = true
	car.player = player
	var start: Vector3 = city.spawn_point()
	car.global_position = start
	car.rotation_degrees = Vector3(0, 0, 0)
	player.global_position = start
	car.speed_kmh = 0.0
	await _frames(10)
	var life: Node = _life_node()
	var fs: Node = get_node_or_null("FrameSplit")
	if life == null or fs == null:
		print("SYNCTEST missing")
		get_tree().quit()
		return
	# let the traffic settle around the car so the pool is actually populated
	for i in range(120):
		await _frames(1)
	var names: = ["moving", "sync_off", "script_off", "car_frozen", "shapes_disabled"]
	for k in range(names.size()):
		if k == 1:
			for key in (life.get("_body_of") as Dictionary).keys():
				((life.get("_body_of") as Dictionary)[key] as AnimatableBody3D).sync_to_physics = false
		elif k == 2:
			life.set_physics_process(false)
		elif k == 3:
			car.freeze = true          # the VehicleBody leaves the solver
		elif k == 4:
			var bodies: Dictionary = life.get("_body_of")
			for key in bodies.keys():
				var b: Node = bodies[key]
				for c in b.get_children():
					if c is CollisionShape3D:
						(c as CollisionShape3D).set_deferred("disabled", true)
		await _frames(8)
		# the engine's own physics time, not the frame split: frame_pre_draw never
		# fires headless, and this monitor does
		var f0: int = Engine.get_physics_frames()
		var acc: float = 0.0
		var samples: int = 0
		var pr: Array = []
		for i in range(30):
			await _frames(1)
			acc += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			samples += 1
			pr.append(float(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
		var df: int = Engine.get_physics_frames() - f0
		pr.sort()
		print("SYNCTEST %s physics_ms_per_frame=%.2f steps=%d per_step_ms=%.3f pairs=%d bodies=%d" % [
			names[k], acc / maxf(1.0, float(samples)), df,
			acc / maxf(1.0, float(df)), int(pr[12]), int(life.bodies_now)])
	print("SYNCTEST done")
	get_tree().quit()


## Frame-level numbers for the physics cap: physics block, steps per frame, frame
## time and fps, sampled while driving. Same scene and same path both sides.
func _run_framecap() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 240:
		guard += 1
		await get_tree().process_frame
	print("FRAMECAP booted after %d frames" % guard)
	player.in_car = true
	car.player = player
	var start: Vector3 = city.spawn_point()
	car.global_position = start
	car.rotation_degrees = Vector3(0, 0, 0)
	player.global_position = start
	cam.snap_now()
	await _frames(8)
	var fs: Node = get_node_or_null("FrameSplit")
	var phys: Array = []
	var steps: Array = []
	var direct: Array = []
	var ptime: Array = []
	var pf_prev: int = Engine.get_physics_frames()
	var frames: Array = []
	var t_prev: int = Time.get_ticks_usec()
	var t0: int = Time.get_ticks_usec()
	var n: int = 0
	for i in range(12):
		car.speed_kmh = 40.0
		var np: Vector3 = start + Vector3(0.0, 0.0, float(i) * 0.7)
		car.global_position = np
		player.global_position = np
		cam.snap_now()
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		frames.append(float(now - t_prev) / 1000.0)
		t_prev = now
		phys.append(float(fs.phys_ms))
		steps.append(float(fs.steps))
		var pf: int = Engine.get_physics_frames()
		direct.append(float(pf - pf_prev))
		pf_prev = pf
		ptime.append(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
		n += 1
	var wall: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	phys.sort(); steps.sort(); frames.sort(); direct.sort(); ptime.sort()
	print("FRAMECAP ticks=%d maxsteps=%d frames=%d" % [
		int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")),
		int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame")), n])
	print("FRAMECAP phys_med=%.2f phys_p90=%.2f steps_med=%d steps_max=%d frame_med=%.1f frame_p90=%.1f fps=%.1f" % [
		phys[n / 2], phys[int(n * 0.9)], int(steps[n / 2]), int(steps[n - 1]),
		frames[n / 2], frames[int(n * 0.9)], float(n) / wall])
	get_viewport().get_texture().get_image().save_png("/tmp/framecap_%d_%d.png" % [
		int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")),
		int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame"))])
	print("FRAMECAP engine ticks=%d maxsteps=%d direct_steps_med=%d direct_steps_max=%d ptime_med=%.2f" % [
		Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame,
		int(direct[n / 2]), int(direct[n - 1]), ptime[n / 2]])
	print("FRAMECAP shot saved")
	get_tree().quit()


## What the draw calls are made of, counted from the tree instead of by
## re-rendering the scene once per node (which costs a minute per node here).
func _run_drawcount() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while guard < 240:
		guard += 1
		await get_tree().process_frame
	var counts: Dictionary = {}
	var mm_nodes: int = 0
	var mm_surfaces: int = 0
	var mm_visible: int = 0
	var mm_instances: int = 0
	var mi_nodes: int = 0
	var mi_surfaces: int = 0
	var mi_visible: int = 0
	var lights: int = 0
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var cls: String = n.get_class()
		counts[cls] = int(counts.get(cls, 0)) + 1
		if n is MultiMeshInstance3D:
			mm_nodes += 1
			var mmi: MultiMeshInstance3D = n
			var sc: int = 1 if mmi.mesh == null else mmi.mesh.get_surface_count()
			mm_surfaces += sc
			if mmi.is_visible_in_tree():
				mm_visible += 1
				if mmi.multimesh != null:
					mm_instances += mmi.multimesh.instance_count
		elif n is MeshInstance3D:
			mi_nodes += 1
			var mi: MeshInstance3D = n
			mi_surfaces += 1 if mi.mesh == null else mi.mesh.get_surface_count()
			if mi.is_visible_in_tree():
				mi_visible += 1
		elif n is Light3D:
			lights += 1
		for c in n.get_children():
			stack.append(c)
	print("DRAWCOUNT nodes=%d" % [int(counts.get("Node", 0))])
	print("DRAWCOUNT multimesh_nodes=%d surfaces_total=%d visible=%d instances=%d" % [mm_nodes, mm_surfaces, mm_visible, mm_instances])
	print("DRAWCOUNT mesh_nodes=%d surfaces_total=%d visible=%d" % [mi_nodes, mi_surfaces, mi_visible])
	print("DRAWCOUNT lights=%d" % lights)
	var keys: Array = counts.keys()
	keys.sort()
	for k in keys:
		if int(counts[k]) >= 20:
			print("DRAWCOUNT class %s = %d" % [k, int(counts[k])])
	get_tree().quit()


## Where a death puts him back. One constant so the target is a one line change.
const RESPAWN_PLACE: String = "hospital"

## Health reached zero: patched up at the hospital door, money untouched, and the
## save written straight away so a crash during the respawn cannot lose the state.
func _on_player_died() -> void:
	var dest: Vector3 = city.spawn_point()
	var pl: Dictionary = places.places.get(RESPAWN_PLACE, {})
	if not pl.is_empty():
		dest = pl.get("ext_door", dest)
	if player.in_car:
		player.exit_car()
	player.global_position = dest + Vector3(0.0, 0.3, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	player.reset_physics_interpolation()
	player.heal_full()
	if cam != null:
		cam.snap_now()
	places.sync_camera_at_position()
	save_game()
	print("RESPAWN place=%s pos=%s health=%.0f money=%d" % [RESPAWN_PLACE, str(dest), player.health, int(Story.money)])


## Health: fall damage at four heights, a car hit, and a death that has to put him
## back at the hospital with the same money. Numbers, not impressions.
func _run_healthtest() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 600:
		guard += 1
		await get_tree().process_frame
	player.in_car = false
	player.frozen = false
	var spot: Vector3 = city.spawn_point()
	for h in [2.0, 5.0, 10.0, 20.0]:
		player.heal_full()
		var before: float = player.health
		player.global_position = spot + Vector3(0.0, h, 0.0)
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		await _frames(2)
		var g2: int = 0
		while g2 < 400 and not player.is_on_floor():
			await _frames(1)
			g2 += 1
		await _frames(4)
		print("HEALTHTEST fall h=%.0f lost=%.1f health=%.1f frames=%d" % [h, before - player.health, player.health, g2])
	# a car hit: on foot, beside the car, with the car moving
	player.heal_full()
	player.global_position = car.global_position + car.global_transform.basis.z * -2.4 + Vector3(0.0, 0.3, 0.0)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(2)
	# speed_kmh is derived from the car's real velocity every physics frame, so the
	# test has to move the car rather than set the number
	for i in range(8):
		car.linear_velocity = car.global_transform.basis.z * -12.0
		player.global_position = car.global_position + car.global_transform.basis.z * -2.4 + Vector3(0.0, 0.3, 0.0)
		await _frames(1)
	print("HEALTHTEST car_speed_kmh=%.0f" % car.speed_kmh)
	print("HEALTHTEST carhit lost=%.1f health=%.1f" % [100.0 - player.health, player.health])
	# death: money must not move, and he must land at the hospital
	# park the car well clear first: it was beside him from the hit test and would
	# push him off the hospital door
	car.linear_velocity = Vector3.ZERO
	car.global_position = spot + Vector3(60.0, 0.0, 60.0)
	player.global_position = spot + Vector3(0.0, 0.4, 0.0)
	await _frames(4)
	var money_before: int = int(Story.money)
	player.damage(100.0, "test")
	await _frames(6)
	var hosp: Dictionary = places.places.get("hospital", {})
	var door: Vector3 = hosp.get("ext_door", Vector3.ZERO)
	print("HEALTHTEST respawn health=%.0f money_before=%d money_after=%d pos=%s hospital_door=%s dist=%.2f" % [
		player.health, money_before, int(Story.money), str(player.global_position), str(door),
		player.global_position.distance_to(door)])
	# and the save has to carry it
	save_game()
	print("HEALTHTEST saved_health=%.1f in_save=%s" % [player.health, str(Story.saved.has("health"))])
	get_tree().quit()


## Screenshots for the health work: the hospital outside and inside, and the bar
## at full, mid and under 25, then the respawn.
func _run_healthshots() -> void:
	game_active = true
	_control_frame = Engine.get_process_frames()
	var guard: int = 0
	while not _boot_closed and guard < 900:
		guard += 1
		await get_tree().process_frame
	if hud != null:
		hud.visible = true
	if diag != null:
		diag.visible = false
	var home: Vector3 = player.global_position
	var pl: Dictionary = places.places.get("hospital", {})
	var door: Vector3 = pl.get("ext_door", Vector3(70, 0.2, 120))
	# 1. the hospital from the street
	var c: Camera3D = Camera3D.new()
	c.fov = 62.0
	c.far = 900.0
	add_child(c)
	c.look_at_from_position(door + Vector3(-13.0, 5.2, 9.0), door + Vector3(6.0, 4.4, 0.0), Vector3.UP)
	c.current = true
	await _frames(4)
	get_viewport().get_texture().get_image().save_png("/tmp/health_hospital_out.png")
	# 2. the room inside: hand the camera back to the chase camera first, or it
	# keeps looking at the street from a fixed point outside
	c.current = false
	places.enter_instant("hospital")
	await _frames(10)
	get_viewport().get_texture().get_image().save_png("/tmp/health_hospital_in.png")
	# 3. the bar at full, mid and under 25, in the street with the HUD up
	places.current = ""
	player.global_position = door + Vector3(-2.0, 0.4, 6.0)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	cam.snap_now()
	c.queue_free()
	var hc: Camera3D = Camera3D.new()
	hc.fov = 62.0
	hc.far = 900.0
	add_child(hc)
	hc.look_at_from_position(door + Vector3(-13.0, 5.2, 9.0), door + Vector3(1.0, 3.2, 4.0), Vector3.UP)
	hc.current = true
	await _frames(8)
	for pair in [[100.0, "full"], [60.0, "mid"], [18.0, "low"]]:
		player.health = float(pair[0])
		player.health_changed.emit(player.health)
		await _frames(3)
		get_viewport().get_texture().get_image().save_png("/tmp/health_bar_%s.png" % String(pair[1]))
	# 4. the respawn
	player.damage(200.0, "shots")
	await _frames(6)
	get_viewport().get_texture().get_image().save_png("/tmp/health_respawn.png")
	print("HEALTHSHOTS done")
	get_tree().quit()
