extends Node


const Data = preload("res://scripts/story_data.gd")
const SAVE_PATH: = "user://story.json"
const BAK_PATH: = "user://story.json.bak"
const TMP_PATH: = "user://story.json.tmp"

signal stage_changed
signal money_changed

var stage: = 0
var money: = Data.START_MONEY
var unlocked: = {}
var saved: = {}
var visited: = {}
var _heal: = false

func _ready() -> void :
	load_state()
	_apply_unlocks()

func current() -> Dictionary:
	return Data.STAGES[clampi(stage, 0, Data.STAGES.size() - 1)]

func finished() -> bool:
	return stage >= Data.STAGES.size() - 1

func _tr(d: Dictionary) -> String:
	return String(d.get(Locale.lang, d.get("en", "")))

func mission_title() -> String:
	return _tr(current().get("title", {}))

func desc_text() -> String:
	return _tr(current().get("desc", {}))

func objective_text() -> String:
	return _tr(current().get("objective", {}))

func target_id() -> String:
	return String(current().get("target", ""))

func target_pos():
	var p = current().get("target_pos", null)
	if p == null or not (p is Array) or (p as Array).size() < 3:
		return null
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func need_car() -> bool:
	return bool(current().get("need_car", false))

func is_unlocked(place_id: String) -> bool:
	return unlocked.has(place_id)

func _apply_unlocks() -> void :
	unlocked.clear()
	for i in range(0, stage + 1):
		if i < Data.STAGES.size():
			for p in Data.STAGES[i].get("unlock", []):
				unlocked[String(p)] = true

func speaker(prop_id: String) -> String:
	var t: Dictionary = Data.TALK.get(prop_id, {})
	return _tr(t.get("speaker", {}))

func lines_for(prop_id: String) -> Array:
	var t: Dictionary = Data.TALK.get(prop_id, {})
	var s: = current()
	var cost: = int(s.get("cost", 0))
	var raw: Array
	if String(s.get("talk", "")) == prop_id and cost > 0 and money < cost and t.has("cant_afford"):
		raw = t.get("cant_afford", [])
	else:
		var by: Dictionary = t.get("by_stage", {})
		var sid: String = String(s.get("id", ""))
		raw = by.get(sid, t.get("default", []))
	var out: Array = []
	for l in raw:
		out.append(_tr(l))
	return out



func advance() -> bool:
	if finished():
		return false
	var s: = current()
	var cost: = int(s.get("cost", 0))
	if cost > 0 and money < cost:
		return false
	var changed_money: = false
	if cost > 0:
		money -= cost
		changed_money = true
	var reward: = int(s.get("reward", 0))
	if reward != 0:
		money += reward
		changed_money = true
	stage += 1
	_apply_unlocks()
	save_state()
	stage_changed.emit()
	if changed_money:
		money_changed.emit()
	return true

func talk_done(prop_id: String) -> bool:
	if String(current().get("talk", "")) == prop_id:
		return advance()
	return false

func reset() -> void :
	stage = 0
	money = Data.START_MONEY
	saved = {}
	visited = {}
	_apply_unlocks()
	save_state()
	stage_changed.emit()
	money_changed.emit()

func mark_visited(place_id: String) -> void :
	if place_id == "" or visited.has(place_id):
		return
	visited[place_id] = true
	save_state()

func is_visited(place_id: String) -> bool:
	return visited.has(place_id)

func save_state(extra: = {}) -> void :
	var d: = saved.duplicate()
	d["stage"] = stage
	d["money"] = money
	d["v"] = 2
	var vv: Array = []
	for k in visited.keys():
		vv.append(String(k))
	d["visited"] = vv
	for k in extra:
		d[k] = extra[k]
	var f: = FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.flush()
	f.close()
	var dir: = DirAccess.open("user://")
	if dir != null:
		if FileAccess.file_exists(SAVE_PATH):
			var old: = FileAccess.get_file_as_string(SAVE_PATH)
			var b: = FileAccess.open(BAK_PATH, FileAccess.WRITE)
			if b != null:
				b.store_string(old)
				b.flush()
				b.close()
			dir.remove("story.json")
		dir.rename("story.json.tmp", "story.json")
	saved = d

func _read_save(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt: = f.get_as_text()
	f.close()
	if txt.strip_edges() == "":
		return null
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return null
	return d

func load_state() -> void :
	var d = _read_save(SAVE_PATH)
	if d == null:
		d = _read_save(BAK_PATH)
		if d != null:
			print("SAVE recovered from backup")
			_heal = true
	if d == null:
		print("SAVE none (fresh)")
		return
	saved = d
	stage = clampi(int(d.get("stage", 0)), 0, Data.STAGES.size() - 1)
	money = int(d.get("money", Data.START_MONEY))
	visited.clear()
	for k in d.get("visited", []):
		visited[String(k)] = true
	print("SAVE loaded stage=", stage, " money=", money, " visited=", visited.size(), " keys=", saved.size())
	if _heal:
		_heal = false
		save_state()

func saved_player_pos():
	return _saved_vec("player_pos")

func saved_car_pos():
	return _saved_vec("car_pos")

func _saved_vec(key: String):
	var p = saved.get(key, null)
	if p is Array and (p as Array).size() >= 3:
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return null
