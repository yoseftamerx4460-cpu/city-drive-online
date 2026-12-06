extends Node


const Data = preload("res://scripts/story_data.gd")
const SAVE_PATH: = "user://story.json"

signal stage_changed
signal money_changed

var stage: = 0
var money: = Data.START_MONEY
var unlocked: = {}
var saved: = {}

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
	_apply_unlocks()
	save_state()
	stage_changed.emit()
	money_changed.emit()

func save_state(extra: = {}) -> void :

	var d: = saved.duplicate()
	d["stage"] = stage
	d["money"] = money
	for k in extra:
		d[k] = extra[k]
	var f: = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
	saved = d

func load_state() -> void :
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		saved = d
		stage = clampi(int(d.get("stage", 0)), 0, Data.STAGES.size() - 1)
		money = int(d.get("money", Data.START_MONEY))

func saved_player_pos():
	return _saved_vec("player_pos")

func saved_car_pos():
	return _saved_vec("car_pos")

func _saved_vec(key: String):
	var p = saved.get(key, null)
	if p is Array and (p as Array).size() >= 3:
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return null
