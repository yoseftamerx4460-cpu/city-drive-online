extends RefCounted

## Street NPC dialogue: every line was written ahead of time and lives in
## assets/data/npc_lines.json, baked into the game as data. At runtime the game
## only picks a string out of that file - no model call, no network, no API key
## in the APK, no thinking pause. Picking is a dictionary lookup and an index,
## which is why an NPC answers on the same frame the button lands.

const PATH: String = "res://assets/data/npc_lines.json"

static var _bank: Dictionary = {}
static var _walked: Dictionary = {}
static var _load_ms: float = - 1.0

static func bank() -> Dictionary:
	if not _bank.is_empty():
		return _bank
	var t0: int = Time.get_ticks_usec()
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_warning("npc_lines.json is missing, the NPCs have nothing to say")
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_bank = parsed as Dictionary
	_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return _bank

## Milliseconds the one load at boot took, or -1 before it has happened.
static func load_ms() -> float:
	return _load_ms

static func situations() -> Array:
	return (bank().get("situations", {}) as Dictionary).keys()

static func variants(situation: String, lang: String) -> int:
	var sit: Dictionary = (bank().get("situations", {}) as Dictionary).get(situation, {})
	return (sit.get(lang, sit.get("ar", [])) as Array).size()

## One line for this situation and this person. The list is walked in order from
## a start that depends on the person, so two NPCs do not open with the same
## line and one NPC does not repeat itself until it has used the whole list.
static func pick(situation: String, who: int, lang: String) -> String:
	var sit: Dictionary = (bank().get("situations", {}) as Dictionary).get(situation, {})
	var lines: Array = sit.get(lang, sit.get("ar", []))
	if lines.is_empty():
		return ""
	var n: int = lines.size()
	var key: String = "%s|%d" % [situation, who]
	var start: int = absi(hash(who * 977 + situation.hash())) % n
	var step: int = int(_walked.get(key, - 1)) + 1
	_walked[key] = step
	return String(lines[(start + step) % n])

static func name_of(who: int, lang: String) -> String:
	var names: Array = bank().get("names", [])
	if names.is_empty():
		return ""
	var e: Dictionary = names[absi(who) % names.size()]
	return String(e.get(lang, e.get("ar", "")))
