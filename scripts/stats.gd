extends Node





signal changed

const SAVE_PATH: = "user://stats.json"

var values: = {
	"stamina": 40.0, 
	"strength": 35.0, 
	"driving": 30.0, 
	"stealth": 25.0, 
}
var xp: = {
	"stamina": 0.0, 
	"strength": 0.0, 
	"driving": 0.0, 
	"stealth": 0.0, 
}

func _ready() -> void :
	load_state()

func stat(name: String) -> float:
	return float(values.get(name, 0.0))



func sprint_capacity() -> float:
	return 3.0 + 0.09 * stat("stamina")

func stamina_regen() -> float:
	return 5.0 + 0.07 * stat("stamina")


func fall_damage_multiplier() -> float:
	return clamp(1.0 - 0.005 * stat("strength"), 0.5, 1.0)

func stumble_recovery_multiplier() -> float:
	return clamp(1.0 - 0.004 * stat("strength"), 0.5, 1.0)


func grip_multiplier() -> float:
	return 1.0 + 0.0012 * stat("driving")

func steer_response_multiplier() -> float:
	return 1.0 + 0.004 * stat("driving")



func noise_multiplier() -> float:
	return clamp(1.0 - 0.006 * stat("stealth"), 0.35, 1.0)


func add_xp(name: String, amount: float) -> void :
	if not values.has(name):
		return
	xp[name] = float(xp.get(name, 0.0)) + amount
	var need: = 100.0
	while xp[name] >= need and values[name] < 100.0:
		xp[name] -= need
		values[name] = min(100.0, float(values[name]) + 1.0)
		need = 100.0
		changed.emit()
		save_state()

func percent(name: String) -> float:
	return clamp(float(values.get(name, 0.0)), 0.0, 100.0)

func save_state() -> void :
	var f: = FileAccess.open("user://stats.json.tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"values": values, "xp": xp}))
	f.flush()
	f.close()
	var dir: = DirAccess.open("user://")
	if dir != null:
		if dir.file_exists("stats.json"):
			dir.remove("stats.json")
		dir.rename("stats.json.tmp", "stats.json")

func load_state() -> void :
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var v = data.get("values", {})
	var x = data.get("xp", {})
	for k in values.keys():
		if v.has(k):
			values[k] = clamp(float(v[k]), 0.0, 100.0)
		if x.has(k):
			xp[k] = max(0.0, float(x[k]))
	changed.emit()
