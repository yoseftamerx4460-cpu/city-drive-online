extends Node

## The game's account calls. One username and password for the game and Roto.
##
## The app keeps only the token, in its own private storage; the password is sent
## once and never stored. Every call hands back the same shape:
## {ok, error, code, token, username, character, badge}, with `error` the server's
## own Arabic sentence, shown as it comes.

const DEFAULT_BASE: String = "https://roto-eg.pages.dev"
const FILE: String = "user://account.cfg"

## --api=URL points the client somewhere else, for checking against a mock.
var base: String = DEFAULT_BASE
var token: String = ""
var username: String = ""
var character: String = ""

var _http: HTTPRequest
var _pending: Callable = Callable()

func _ready() -> void :
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_on_done)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--api="):
			base = a.substr(6)
	_load()

func signed_in() -> bool:
	return token != ""

func signup(u: String, p: String, cb: Callable) -> void :
	_post("/api/game/auth/signup", {"username": u, "password": p}, false, cb)

func login(u: String, p: String, cb: Callable) -> void :
	_post("/api/game/auth/login", {"username": u, "password": p}, false, cb)

func me(cb: Callable) -> void :
	_post("/api/game/auth/me", {}, true, cb)

func logout(cb: Callable) -> void :
	_post("/api/game/auth/logout", {}, true, cb)

func set_character(c: String, cb: Callable) -> void :
	_post("/api/game/profile", {"character": c}, true, cb)

func forget() -> void :
	token = ""
	username = ""
	character = ""
	_save()

func _post(path: String, body: Dictionary, auth: bool, cb: Callable) -> void :
	if _pending.is_valid():
		cb.call(_fail("استنى شوية وحاول تاني."))
		return
	_pending = cb
	var headers: PackedStringArray = ["Content-Type: application/json"]
	if auth and token != "":
		headers.append("Authorization: Bearer " + token)
	var err: int = _http.request(base + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_finish(_fail("مفيش نت. جرّب تاني."))

func _on_done(_r: int, code: int, _h: PackedStringArray, raw: PackedByteArray) -> void :
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		_finish(_fail("رد غير مفهوم من السيرفر."))
		return
	var d: Dictionary = data
	if code != 200 or not bool(d.get("ok", false)):
		# a 429 is a normal state, not a crash: its own sentence goes on screen
		_finish({"ok": false, "error": String(d.get("error", "حصلت مشكلة. جرّب تاني.")), "code": code})
		return
	if d.has("token"):
		token = String(d["token"])
	if d.has("username"):
		# the server stores names lowercase and decides the spelling
		username = String(d["username"])
	if d.has("character"):
		var c: Variant = d["character"]
		character = "" if c == null else String(c)
	_save()
	_finish({"ok": true, "error": "", "code": code, "token": token, "username": username, 
		"character": character, "badge": String(d.get("badge", ""))})

func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "code": 0}

func _finish(reply: Dictionary) -> void :
	var cb: Callable = _pending
	_pending = Callable()
	if cb.is_valid():
		cb.call(reply)

func _save() -> void :
	var f: = FileAccess.open(FILE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"token": token, "username": username, "character": character}))
	f.close()

func _load() -> void :
	if not FileAccess.file_exists(FILE):
		return
	var f: = FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	token = String(d.get("token", ""))
	username = String(d.get("username", ""))
	character = String(d.get("character", ""))
