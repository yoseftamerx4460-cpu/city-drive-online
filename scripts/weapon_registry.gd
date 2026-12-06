class_name WeaponReg
extends RefCounted

# 40 guns from the Quaternius Ultimate Gun Pack (CC0, public domain).
# Sizes measured from the OBJ files; scale makes each gun a believable length
# in metres. Prices keep the pistols within reach of a starter wallet and put
# the rifles and snipers out of reach until he has earned them.
const GUNS: Array = [
	{"id": "assaultrifle2_1", "name": "Modern AR", "name_ar": "بندقية حديثة", "kind": "rifle", "price": 21000, "dmg": 26, "model": "res://assets/weapons/AssaultRifle2_1.obj", "scale": 0.1838},
	{"id": "assaultrifle2_2", "name": "Heavy AR", "name_ar": "بندقية ثقيلة", "kind": "rifle", "price": 24000, "dmg": 28, "model": "res://assets/weapons/AssaultRifle2_2.obj", "scale": 0.1968},
	{"id": "assaultrifle2_3", "name": "Compact AR", "name_ar": "بندقية مدمجة", "kind": "rifle", "price": 27000, "dmg": 30, "model": "res://assets/weapons/AssaultRifle2_3.obj", "scale": 0.2532},
	{"id": "assaultrifle2_4", "name": "Tactical AR", "name_ar": "بندقية تكتيكية", "kind": "rifle", "price": 30000, "dmg": 32, "model": "res://assets/weapons/AssaultRifle2_4.obj", "scale": 0.3212},
	{"id": "assaultrifle_1", "name": "AK Rifle", "name_ar": "بندقية AK", "kind": "rifle", "price": 16000, "dmg": 22, "model": "res://assets/weapons/AssaultRifle_1.obj", "scale": 0.306},
	{"id": "assaultrifle_2", "name": "Battle Rifle", "name_ar": "بندقية قتالية", "kind": "rifle", "price": 18000, "dmg": 24, "model": "res://assets/weapons/AssaultRifle_2.obj", "scale": 0.1752},
	{"id": "assaultrifle_3", "name": "Carbine", "name_ar": "كاربين", "kind": "rifle", "price": 20000, "dmg": 26, "model": "res://assets/weapons/AssaultRifle_3.obj", "scale": 0.2769},
	{"id": "assaultrifle_4", "name": "Marksman Rifle", "name_ar": "بندقية دقيقة", "kind": "rifle", "price": 23000, "dmg": 28, "model": "res://assets/weapons/AssaultRifle_4.obj", "scale": 0.1729},
	{"id": "assaultrifle_5", "name": "Assault Rifle", "name_ar": "بندقية هجومية", "kind": "rifle", "price": 26000, "dmg": 30, "model": "res://assets/weapons/AssaultRifle_5.obj", "scale": 0.1752},
	{"id": "bullpup_1", "name": "Bullpup", "name_ar": "بولباب", "kind": "rifle", "price": 22000, "dmg": 26, "model": "res://assets/weapons/Bullpup_1.obj", "scale": 0.1429},
	{"id": "bullpup_2", "name": "Compact Bullpup", "name_ar": "بولباب مدمج", "kind": "rifle", "price": 25000, "dmg": 28, "model": "res://assets/weapons/Bullpup_2.obj", "scale": 0.1996},
	{"id": "bullpup_3", "name": "Heavy Bullpup", "name_ar": "بولباب ثقيل", "kind": "rifle", "price": 29000, "dmg": 30, "model": "res://assets/weapons/Bullpup_3.obj", "scale": 0.1742},
	{"id": "pistol_1", "name": "9mm Pistol", "name_ar": "مسدس ٩ مم", "kind": "pistol", "price": 1800, "dmg": 6, "model": "res://assets/weapons/Pistol_1.obj", "scale": 0.1319},
	{"id": "pistol_2", "name": "Compact Pistol", "name_ar": "مسدس صغير", "kind": "pistol", "price": 2200, "dmg": 7, "model": "res://assets/weapons/Pistol_2.obj", "scale": 0.1319},
	{"id": "pistol_3", "name": "Heavy Pistol", "name_ar": "مسدس ثقيل", "kind": "pistol", "price": 2600, "dmg": 9, "model": "res://assets/weapons/Pistol_3.obj", "scale": 0.1301},
	{"id": "pistol_4", "name": "Tactical Pistol", "name_ar": "مسدس تكتيكي", "kind": "pistol", "price": 3000, "dmg": 11, "model": "res://assets/weapons/Pistol_4.obj", "scale": 0.1215},
	{"id": "pistol_5", "name": "Pocket Pistol", "name_ar": "مسدس جيب", "kind": "pistol", "price": 3400, "dmg": 12, "model": "res://assets/weapons/Pistol_5.obj", "scale": 0.1319},
	{"id": "pistol_6", "name": "Long Slide", "name_ar": "مسدس طويل", "kind": "pistol", "price": 4200, "dmg": 14, "model": "res://assets/weapons/Pistol_6.obj", "scale": 0.0981},
	{"id": "revolver_1", "name": ".38 Revolver", "name_ar": "حلزوني ٣٨", "kind": "revolver", "price": 2600, "dmg": 12, "model": "res://assets/weapons/Revolver_1.obj", "scale": 0.1514},
	{"id": "revolver_2", "name": ".357 Magnum", "name_ar": "حلزوني ماغنوم", "kind": "revolver", "price": 3200, "dmg": 14, "model": "res://assets/weapons/Revolver_2.obj", "scale": 0.1514},
	{"id": "revolver_3", "name": "Heavy Magnum", "name_ar": "حلزوني ثقيل", "kind": "revolver", "price": 3800, "dmg": 16, "model": "res://assets/weapons/Revolver_3.obj", "scale": 0.1511},
	{"id": "revolver_4", "name": "Snub Revolver", "name_ar": "حلزوني قصير", "kind": "revolver", "price": 4400, "dmg": 18, "model": "res://assets/weapons/Revolver_4.obj", "scale": 0.2037},
	{"id": "revolver_5", "name": "Ranger Revolver", "name_ar": "حلزوني رينجر", "kind": "revolver", "price": 5200, "dmg": 20, "model": "res://assets/weapons/Revolver_5.obj", "scale": 0.1578},
	{"id": "shotgun_1", "name": "Pump Shotgun", "name_ar": "شوزن", "kind": "shotgun", "price": 9000, "dmg": 26, "model": "res://assets/weapons/Shotgun_1.obj", "scale": 0.2013},
	{"id": "shotgun_2", "name": "Field Shotgun", "name_ar": "شوزن ميداني", "kind": "shotgun", "price": 10500, "dmg": 28, "model": "res://assets/weapons/Shotgun_2.obj", "scale": 0.1815},
	{"id": "shotgun_3", "name": "Combat Shotgun", "name_ar": "شوزن قتالي", "kind": "shotgun", "price": 12000, "dmg": 30, "model": "res://assets/weapons/Shotgun_3.obj", "scale": 0.1815},
	{"id": "shotgun_4", "name": "Auto Shotgun", "name_ar": "شوزن أوتوماتيك", "kind": "shotgun", "price": 14000, "dmg": 32, "model": "res://assets/weapons/Shotgun_4.obj", "scale": 0.1927},
	{"id": "shotgun_sawedoff", "name": "Sawed-Off", "name_ar": "شوزن مقطوع", "kind": "shotgun", "price": 7500, "dmg": 24, "model": "res://assets/weapons/Shotgun_SawedOff.obj", "scale": 0.1681},
	{"id": "shotgun_shortstock", "name": "Short Stock", "name_ar": "شوزن قصير", "kind": "shotgun", "price": 11000, "dmg": 28, "model": "res://assets/weapons/Shotgun_ShortStock.obj", "scale": 0.1901},
	{"id": "sniperrifle_1", "name": "Bolt Sniper", "name_ar": "قناصة بولت", "kind": "sniper", "price": 26000, "dmg": 55, "model": "res://assets/weapons/SniperRifle_1.obj", "scale": 0.1714},
	{"id": "sniperrifle_2", "name": "Marksman Sniper", "name_ar": "قناصة دقيقة", "kind": "sniper", "price": 30000, "dmg": 58, "model": "res://assets/weapons/SniperRifle_2.obj", "scale": 0.1686},
	{"id": "sniperrifle_3", "name": "Heavy Sniper", "name_ar": "قناصة ثقيلة", "kind": "sniper", "price": 34000, "dmg": 62, "model": "res://assets/weapons/SniperRifle_3.obj", "scale": 0.1725},
	{"id": "sniperrifle_4", "name": "Scout Sniper", "name_ar": "قناصة استطلاع", "kind": "sniper", "price": 38000, "dmg": 66, "model": "res://assets/weapons/SniperRifle_4.obj", "scale": 0.1973},
	{"id": "sniperrifle_5", "name": "Anti-Materiel", "name_ar": "قناصة مضادة", "kind": "sniper", "price": 42000, "dmg": 70, "model": "res://assets/weapons/SniperRifle_5.obj", "scale": 0.1973},
	{"id": "sniperrifle_6", "name": "Long Sniper", "name_ar": "قناصة طويلة", "kind": "sniper", "price": 48000, "dmg": 75, "model": "res://assets/weapons/SniperRifle_6.obj", "scale": 0.1735},
	{"id": "submachinegun_1", "name": "SMG", "name_ar": "رشاش آلي", "kind": "smg", "price": 7000, "dmg": 14, "model": "res://assets/weapons/SubmachineGun_1.obj", "scale": 0.2093},
	{"id": "submachinegun_2", "name": "Compact SMG", "name_ar": "رشاش صغير", "kind": "smg", "price": 8200, "dmg": 16, "model": "res://assets/weapons/SubmachineGun_2.obj", "scale": 0.1434},
	{"id": "submachinegun_3", "name": "Tactical SMG", "name_ar": "رشاش تكتيكي", "kind": "smg", "price": 9500, "dmg": 18, "model": "res://assets/weapons/SubmachineGun_3.obj", "scale": 0.1451},
	{"id": "submachinegun_4", "name": "Micro SMG", "name_ar": "رشاش مايكرو", "kind": "smg", "price": 11000, "dmg": 20, "model": "res://assets/weapons/SubmachineGun_4.obj", "scale": 0.2275},
	{"id": "submachinegun_5", "name": "Drum SMG", "name_ar": "رشاش مخزن", "kind": "smg", "price": 13000, "dmg": 22, "model": "res://assets/weapons/SubmachineGun_5.obj", "scale": 0.1153},
]

static func get_gun(id: String) -> Dictionary:
	for g in GUNS:
		if String(g["id"]) == id:
			return g
	return {}

static func by_kind(kind: String) -> Array:
	var out: Array = []
	for g in GUNS:
		if String(g["kind"]) == kind:
			out.append(g)
	return out

