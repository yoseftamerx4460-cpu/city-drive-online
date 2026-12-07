extends Node3D




signal changed

var font: Font
var hud: CanvasLayer
var defs: = [
	{"id": "kiosk", "name": {"ar": "الكشك", "en": "the kiosk"}, "price": 300, "rate": 5.0, "pos": Vector3(74, 0, -310)}, 
	{"id": "parking", "name": {"ar": "الموقف", "en": "the parking lot"}, "price": 800, "rate": 12.0, "pos": Vector3(152, 0, -352)}, 
	{"id": "warehouse", "name": {"ar": "المخزن", "en": "the warehouse"}, "price": 1500, "rate": 25.0, "pos": Vector3(152, 0, -404)}, 
]
var owned: = {}
var player: Node3D = null
var equipped: String = ""
var places_ref: Node3D = null
var pending: = {}
var last_ts: = 0
var _boards: = {}
const CAP_HOURS: = 8.0

func _tr(d: Dictionary) -> String:
	return String(d.get(Locale.lang, d.get("en", "")))

func build(font_in: Font, places: Node3D) -> void :
	font = font_in
	places_ref = places
	for d in defs:
		var pos: Vector3 = d["pos"]
		var post: = MeshInstance3D.new()
		var pm: = BoxMesh.new()
		pm.size = Vector3(0.16, 2.2, 0.16)
		post.mesh = pm
		post.position = pos + Vector3(0, 1.1, 0)
		post.material_override = _mat(Color(0.3, 0.3, 0.32))
		add_child(post)
		var board: = MeshInstance3D.new()
		var bm: = BoxMesh.new()
		bm.size = Vector3(1.5, 1.0, 0.1)
		board.mesh = bm
		board.position = pos + Vector3(0, 2.1, 0)
		add_child(board)
		_boards[String(d["id"])] = board
		var l: = Label3D.new()
		l.font = font
		l.font_size = 48
		l.pixel_size = 0.007
		l.outline_size = 8
		l.modulate = Color(1, 1, 1)
		l.position = pos + Vector3(0, 3.0, 0)
		l.text = _tr(d["name"])
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(l)
		places.outdoor.append({"kind": "property", "id": String(d["id"]), "pos": pos})
	_recolor()

func _mat(c: Color) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.6
	return m

func _recolor() -> void :
	for d in defs:
		var id: = String(d["id"])
		var for_sale: bool = not owned.get(id, false)
		(_boards[id] as MeshInstance3D).material_override = _mat(Color(0.95, 0.75, 0.2) if for_sale else Color(0.3, 0.85, 0.4))

func _process(delta: float) -> void :
	for d in defs:
		var id: = String(d["id"])
		if owned.get(id, false):
			var cap: float = float(d["rate"]) * 60.0 * CAP_HOURS
			pending[id] = minf(float(pending.get(id, 0.0)) + float(d["rate"]) * delta / 60.0, cap)

func gun_of(id: String) -> Dictionary:
	if not id.begins_with("gun:"):
		return {}
	return WeaponReg.get_gun(id.substr(4))

func gun_name(g: Dictionary) -> String:
	return String(g["name_ar"]) if Locale.lang == "ar" else String(g["name"])

func prompt_for(id: String) -> String:
	var g: Dictionary = gun_of(id)
	if not g.is_empty():
		var gn: = gun_name(g)
		if owned.get(id, false):
			return Locale.t("gun_owned") % gn
		if Story.money >= int(g["price"]):
			return Locale.t("prop_buy") % [gn, int(g["price"])]
		return Locale.t("prop_broke") % [gn, int(g["price"])]
	for d in defs:
		if String(d["id"]) == id:
			var nm: = _tr(d["name"])
			if owned.get(id, false):
				var amount: = int(floor(float(pending.get(id, 0.0))))
				if amount < 1:
					return Locale.t("prop_empty") % nm
				return Locale.t("prop_collect") % [amount, nm]
			if Story.money >= int(d["price"]):
				return Locale.t("prop_buy") % [nm, int(d["price"])]
			return Locale.t("prop_broke") % [nm, int(d["price"])]
	return ""

func use(id: String) -> void :
	var g0: Dictionary = gun_of(id)
	if not g0.is_empty():
		buy_gun(id, g0)
		return
	for d in defs:
		if String(d["id"]) != id:
			continue
		var nm: = _tr(d["name"])
		if owned.get(id, false):
			var amount: = int(floor(float(pending.get(id, 0.0))))
			if amount > 0:
				pending[id] = 0.0
				Story.money += amount
				Story.money_changed.emit()
				if hud != null:
					hud.show_text_toast(Locale.t("prop_collected") % [amount, nm])
				changed.emit()
			return
		if Story.money >= int(d["price"]):
			Story.money -= int(d["price"])
			Story.money_changed.emit()
			owned[id] = true
			pending[id] = 0.0
			last_ts = int(Time.get_unix_time_from_system())
			_recolor()
			if hud != null:
				hud.show_text_toast(Locale.t("prop_bought") % nm)
			changed.emit()
		elif hud != null:
			hud.show_text_toast(Locale.t("prop_not_enough") % nm)

func serialize() -> Dictionary:
	return {"owned": owned.keys(), "pending": pending.duplicate(), "equipped": equipped, "ts": int(Time.get_unix_time_from_system())}

func restore(d: Dictionary) -> void :
	if d.is_empty():
		return
	owned.clear()
	equipped = String(d.get("equipped", ""))
	for id in d.get("owned", []):
		owned[String(id)] = true
	pending.clear()
	var pd: Dictionary = d.get("pending", {})
	for k in pd:
		pending[String(k)] = float(pd[k])

	var ts: = int(d.get("ts", 0))
	var now: = int(Time.get_unix_time_from_system())
	if ts > 0 and now > ts:
		var mins: = float(now - ts) / 60.0
		for dp in defs:
			var id: = String(dp["id"])
			if owned.get(id, false):
				var cap: float = float(dp["rate"]) * 60.0 * CAP_HOURS
				pending[id] = minf(float(pending.get(id, 0.0)) + float(dp["rate"]) * mins, cap)
	if not _boards.is_empty():
		_recolor()


func buy_gun(id: String, g: Dictionary) -> void :
	var gn: = gun_name(g)
	var gid: = String(g["id"])
	if owned.get(id, false):
		# already paid for: taking it off the wall again just puts it back in his hand
		if player != null and WeaponHand.held_id(player) != gid:
			if WeaponHand.hold(player, gid):
				equipped = gid
				if hud != null:
					hud.show_text_toast(Locale.t("gun_take") % gn)
				changed.emit()
		return
	var price: int = int(g["price"])
	if Story.money < price:
		if hud != null:
			hud.show_text_toast(Locale.t("prop_not_enough") % gn)
		return
	Story.money -= price
	Story.money_changed.emit()
	owned[id] = true
	equipped = gid
	var in_hand: bool = false
	if player != null:
		in_hand = WeaponHand.hold(player, gid)
	if places_ref != null and places_ref.has_method("gun_label_for"):
		var l: Label3D = places_ref.gun_label_for(gid)
		if l != null:
			l.modulate = Color(0.45, 1.0, 0.5)
	if hud != null:
		hud.show_text_toast(Locale.t("prop_bought") % gn)
	print("GUNSHOP bought=", gid, " price=", price, " money_left=", Story.money, " in_hand=", in_hand)
	changed.emit()

func equip_saved() -> void :
	if equipped != "" and player != null:
		WeaponHand.hold(player, equipped)
