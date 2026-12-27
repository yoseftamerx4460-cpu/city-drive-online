extends Node

## The game's account calls. One username and password for the game and Roto.
##
## The app keeps only the token, in its own private storage; the password is sent
## once and never stored. Every call hands back the same shape:
## {ok, error, code, token, username, character, badge}, with `error` the server's
## own Arabic sentence, shown as it comes.

const DEFAULT_BASE: String = "https://roto-eg.pages.dev"
## A first request from a phone on a mobile network can take many seconds. The
## old 12 s gave up on a reply that was still coming and called it a bad answer.
const TIMEOUT_S: float = 30.0
## How many times the same request is sent again before he is told anything.
const RETRIES: int = 2
const NO_REPLY: String = "مفيش رد من السيرفر. اتأكد من النت وجرّب تاني."
const FILE: String = "user://account.cfg"

## --api=URL points the client somewhere else, for checking against a mock.
var base: String = DEFAULT_BASE
var token: String = ""
var username: String = ""
var character: String = ""

var _http: HTTPRequest
var _pending: Callable = Callable()
var _last_path: String = ""
var _last_body: Dictionary = {}
var _last_auth: bool = false
var _tries: int = 0
## timing of the request that is out, so a slow reply can be told from a dead one
var _t0: int = 0
## set when the caller gave up on this request, so a late reply cannot start a new
## try or answer a screen that has already moved on
var _cancelled: bool = false

func _ready() -> void :
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_S
	add_child(_http)
	_http.request_completed.connect(_on_done)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--api="):
			base = a.substr(6)
	_load()

## Give up on the request that is out. The screen calls this when its own deadline
## passes, because HTTPRequest's timeout does not cover a stalled DNS lookup and
## nothing else would ever clear the pending call.
func cancel() -> void:
	_cancelled = true
	_pending = Callable()
	_tries = 0
	if _http != null:
		_http.cancel_request()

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
	_cancelled = false
	_last_path = path
	_last_body = body
	_last_auth = auth
	_tries = 0
	_t0 = Time.get_ticks_msec()
	print("ACCT send ", path, " try=0 fps=", Engine.get_frames_per_second())
	_send()

func _send() -> void :
	var headers: PackedStringArray = ["Content-Type: application/json"]
	if _last_auth and token != "":
		headers.append("Authorization: Bearer " + token)
	var err: int = _http.request(base + _last_path, headers, HTTPClient.METHOD_POST, JSON.stringify(_last_body))
	if err != OK:
		_again()

## Nothing usable came back. That is not a refusal, so the same request goes out
## again with a short wait between tries before he is told anything at all.
func _again() -> void :
	print("ACCT no-reply after ms=", Time.get_ticks_msec() - _t0, " fps=", Engine.get_frames_per_second())
	if _cancelled:
		return
	if _tries < RETRIES:
		_tries += 1
		await get_tree().create_timer(1.2 * float(_tries)).timeout
		if _pending.is_valid():
			_send()
		return
	_finish(_fail(NO_REPLY))

func _on_done(_r: int, code: int, _h: PackedStringArray, raw: PackedByteArray) -> void :
	if _cancelled:
		return
	print("ACCT done code=", code, " len=", raw.size(), " ms=", Time.get_ticks_msec() - _t0, " fps=", Engine.get_frames_per_second())
	var text: String = raw.get_string_from_utf8()
	var data: Variant = JSON.parse_string(text) if not text.strip_edges().is_empty() else null
	if typeof(data) != TYPE_DICTIONARY:
		_again()
		return
	var d: Dictionary = data
	if code != 200 or not bool(d.get("ok", false)):
		# a 429 is a normal state, not a crash: its own sentence goes on screen
		_finish({"ok": false, "error": str(d.get("error", "حصلت مشكلة. جرّب تاني.")), "code": code})
		return
	# every one of these arrives as a loose Variant; str() takes it as it comes,
	# while String(x) throws on a value it cannot construct and left the save
	# stuck on its own "saving" line with no reply ever reaching the player
	if d.has("token") and d["token"] != null:
		token = str(d["token"])
	if d.has("username") and d["username"] != null:
		# the server stores names lowercase and decides the spelling
		username = str(d["username"])
	if d.has("character"):
		var c: Variant = d["character"]
		character = "" if c == null else str(c)
	_save()
	var badge: String = ""
	if d.get("badge") != null:
		badge = str(d["badge"])
	_finish({"ok": true, "error": "", "code": code, "token": token, "username": username, 
		"character": character, "badge": badge})

func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "code": 0}

func _finish(reply: Dictionary) -> void :
	if _t0 > 0:
		print("ACCT finish ok=", reply.get("ok", false), " total_ms=", Time.get_ticks_msec() - _t0, " tries=", _tries)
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
	token = "" if d.get("token") == null else str(d.get("token"))
	username = "" if d.get("username") == null else str(d.get("username"))
	character = "" if d.get("character") == null else str(d.get("character"))
