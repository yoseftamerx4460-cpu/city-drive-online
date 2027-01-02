extends Node
## Content packs: the parts of the game that can change without a new APK.
##
## The baseline stays inside the APK, so a phone that never downloads anything
## still plays. A pack downloaded here overrides the same res:// paths, which is
## the one mechanism Godot gives us for this: ProjectSettings.load_resource_pack
## with replace_files = true. Packs live in user://, so they survive an app update
## and are only lost if the player clears the app's data.
##
## Order matters: boot() mounts whatever is already on disk and must run before
## the first scene loads, so this node belongs at the top of the autoload list.
##
## What a pack cannot do: replace an autoload script. Autoloads are loaded before
## any of our code runs, so a change to one of those still needs the APK.

signal progress(pack_name: String, done: int, total: int)
signal finished(ok: bool, reason: String, changed: bool)

const BuildInfo = preload("res://scripts/build_info.gd")

## Set when the release host is decided. It must serve a JSON manifest:
##   {"build": 53, "needs_new_apk": false,
##    "patch": {"name": "p53", "version": 53, "url": "https://...", "size": 5760,
##              "sha256": "hex", "base": "p52"}}
## A patch is built with Godot's own --export-patch against the base pack of the
## build the phone already has, so it carries only the files that changed.
var manifest_url: String = ""

const DIR: String = "user://packs"
const STATE: String = "user://packs/state.json"
const CHECK_TIMEOUT_MS: int = 15000
const STALL_MS: int = 10000

var build: int = 0
var _state: Dictionary = {}
var _http: HTTPRequest
var _file: FileAccess
var _hash: HashingContext
var _target: Dictionary = {}
var _queue: Array = []
var _done_bytes: int = 0
var _total_bytes: int = 0
var _last_byte_ms: int = 0
var _changed: bool = false
var _part_path: String = ""

## Called by the game once it is running on the mounted packs. Until this has run
## for a pack, that pack is "pending": if the next launch finds it still pending,
## the game did not survive it and the pack is thrown away.
func confirm_boot() -> void:
	var dirty: bool = false
	for n in _state.keys():
		var e: Dictionary = _state[n]
		if not bool(e.get("ok", false)):
			e["ok"] = true
			dirty = true
	if dirty:
		_save_state()

func _ready() -> void:
	# first autoload in the project: whatever is already downloaded mounts here,
	# before any scene or any other autoload reads a texture or a script
	var n: int = boot()
	if n > 0:
		print("packs: mounted ", n, " on boot")

func boot() -> int:
	DirAccess.make_dir_recursive_absolute(DIR)
	_state = _load_state()
	var mounted: int = 0
	# a pack that was never confirmed means the last launch died on it: drop it
	for n in _state.keys().duplicate():
		var e: Dictionary = _state[n]
		if not bool(e.get("ok", false)):
			var p2: String = DIR.path_join(String(n) + ".pck")
			if FileAccess.file_exists(p2):
				DirAccess.remove_absolute(p2)
			_state.erase(n)
			push_warning("packs: dropped unconfirmed pack %s" % n)
	_save_state()
	# every pack already on disk goes in now, before anything reads a texture
	var names: Array = _state.keys()
	names.sort()
	for n in names:
		var path: String = DIR.path_join(String(n) + ".pck")
		if FileAccess.file_exists(path):
			if ProjectSettings.load_resource_pack(path, true):
				mounted += 1
			else:
				push_warning("packs: %s is on disk but will not mount" % path)
	return mounted

func check_and_apply() -> void:
	if manifest_url == "":
		finished.emit(false, "no_host", false)
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	req.request_completed.connect(_on_manifest, CONNECT_ONE_SHOT)
	if req.request(manifest_url) != OK:
		finished.emit(false, "manifest_offline", false)

func _on_manifest(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		finished.emit(false, "manifest_offline", false)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		finished.emit(false, "manifest_bad", false)
		return
	var man: Dictionary = parsed
	build = int(man.get("build", 0))
	# the engine, a native plugin or the manifest itself changed: no patch can fix
	# that, so say so instead of downloading something that will not apply
	if bool(man.get("needs_new_apk", false)):
		finished.emit(false, "needs_new_apk", false)
		return
	if build != 0 and build > BuildInfo.CODE:
		finished.emit(false, "manifest_newer", false)
		return
	_queue.clear()
	var patch = man.get("patch", null)
	if typeof(patch) == TYPE_DICTIONARY:
		var pk: Dictionary = patch
		var name: String = String(pk.get("name", ""))
		var have: Dictionary = _state.get(name, {})
		if name != "" and int(have.get("version", -1)) != int(pk.get("version", -2)):
			_queue.append(pk)
	if _queue.is_empty():
		finished.emit(true, "up_to_date", false)
		return
	_next()

func _next() -> void:
	if _queue.is_empty():
		_save_state()
		finished.emit(true, "ready", _changed)
		return
	var pk: Dictionary = _queue.pop_front()
	var name: String = String(pk.get("name", ""))
	_target = pk
	_done_bytes = 0
	_total_bytes = int(pk.get("size", 0))
	_last_byte_ms = Time.get_ticks_msec()
	var part: String = DIR.path_join(name + ".part")
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	_part_path = part
	_file = null
	if _http != null:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = 0.0
	add_child(_http)
	_http.download_file = part
	_http.request_completed.connect(_on_pack_done, CONNECT_ONE_SHOT)
	if _http.request(String(pk.get("url", ""))) != OK:
		_fail("download_start")

func _process(_dt: float) -> void:
	if _http == null or _target.is_empty():
		return
	var got: int = int(_http.get_downloaded_bytes())
	if got != _done_bytes:
		_done_bytes = got
		_last_byte_ms = Time.get_ticks_msec()
		progress.emit(String(_target.get("name", "")), _done_bytes, _total_bytes)
	if Time.get_ticks_msec() - _last_byte_ms > STALL_MS and _done_bytes < _total_bytes:
		_fail("stalled")

func _on_pack_done(_result: int, response: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var name: String = String(_target.get("name", ""))
	if response != 200:
		_fail("http_%d" % response)
		return
	var f: FileAccess = FileAccess.open(_part_path, FileAccess.READ)
	if f == null:
		_fail("storage")
		return
	var data: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var digest: String = _sha256(data)
	var want_hash: String = String(_target.get("sha256", "")).to_lower()
	if want_hash != "" and digest != want_hash:
		DirAccess.remove_absolute(_part_path)
		_fail("hash")
		return
	var full: String = DIR.path_join(name + ".pck")
	if FileAccess.file_exists(full):
		DirAccess.remove_absolute(full)
	if DirAccess.rename_absolute(_part_path, full) != OK:
		_fail("rename")
		return
	_state[name] = {"version": int(_target.get("version", 0)), "sha256": digest, "ok": false}
	_changed = true
	_next()

func _sha256(data: PackedByteArray) -> String:
	var h: = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()

func _fail(reason: String) -> void:
	if _file != null:
		_file.close()
		_file = null
	var name: String = String(_target.get("name", ""))
	if name != "":
		var part: String = DIR.path_join(name + ".part")
		if FileAccess.file_exists(part):
			DirAccess.remove_absolute(part)
	finished.emit(false, reason, _changed)

func _load_state() -> Dictionary:
	if not FileAccess.file_exists(STATE):
		return {}
	var f: FileAccess = FileAccess.open(STATE, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func _save_state() -> void:
	var f: FileAccess = FileAccess.open(STATE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_state))
	f.close()
