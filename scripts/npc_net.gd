extends Node

## One call for a spoken line, whether it comes from the Roto endpoint or from
## the game's own script.
##
## Everything that talks to an NPC goes through ask(). The endpoint is one
## implementation behind it and the scripted lines are the other, and both hand
## back the same dictionary, so a caller never has to know which one answered.
## Offline play stays whole: no network, a slow model, or a junk reply all land on
## the scripted line with source "script".

const ENDPOINT: String = "https://roto-eg.pages.dev/api/game/npc"
# a client token, not a secret key: the server only holds its SHA-256, so a
# leaked token can be revoked server-side without shipping a new build
const TOKEN: String = "ab5bbacd3d6b9d546412fd293a59a64654e1329510d396eb"
## The server answers inside its own budget and falls back to a scripted line, so
## this client timeout sits just above it: if the server misses its budget the
## answer still arrives, and only a dead connection reaches the local line.
const SERVER_BUDGET_MS: int = 1500
const TIMEOUT: float = 2.5

var _http: HTTPRequest
var _pending: Callable = Callable()
var _ctx: Dictionary = {}

func _ready() -> void :
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_done)

## Ask an NPC for a line. `on_done` is called exactly once, with
## {ok, line, choices, pay, npc, source, limited}.
func ask(player_id: String, npc_id: String, message: String, history: Array, 
		pay: int, pay_min: int, pay_max: int, persona: Dictionary, on_done: Callable) -> void :
	if _pending.is_valid():
		# one call at a time: the second one takes the scripted line rather than
		# queueing behind a slow server
		on_done.call(_scripted(npc_id, pay))
		return
	_ctx = {"npc": npc_id, "pay": pay}
	_pending = on_done
	var body: Dictionary = {
		"token": TOKEN, 
		"player": player_id, 
		"npc": npc_id, 
		"message": message, 
		"history": history, 
		"needChoices": true, 
		"lang": "ar", 
		"pay": pay, 
		"payMin": pay_min, 
		"payMax": pay_max, 
		"timeoutMs": SERVER_BUDGET_MS, 
	}
	if not persona.is_empty():
		body["persona"] = persona
	var err: int = _http.request(ENDPOINT, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_finish(_scripted(npc_id, pay))

func _on_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void :
	var npc: String = String(_ctx.get("npc", ""))
	var pay: int = int(_ctx.get("pay", 0))
	if code != 200:
		_finish(_scripted(npc, pay))
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		_finish(_scripted(npc, pay))
		return
	var d: Dictionary = data
	var line: String = String(d.get("line", "")).strip_edges()
	if line.is_empty():
		_finish(_scripted(npc, pay))
		return
	var choices: Array = []
	for c in d.get("choices", []):
		choices.append(String(c))
	if choices.size() < 2:
		choices = _default_choices(npc)
	_finish({"ok": true, "line": line, "choices": choices, "pay": int(d.get("pay", pay)), 
		"npc": String(d.get("npc", npc)), "source": String(d.get("source", "model")), 
		"limited": bool(d.get("limited", false))})

func _finish(reply: Dictionary) -> void :
	var done: Callable = _pending
	_pending = Callable()
	if done.is_valid():
		done.call(reply)

## The same call, answered by the game. This is what plays with no network.
func _scripted(npc_id: String, pay: int) -> Dictionary :
	var line: String = SCRIPT_LINES.get(npc_id, SCRIPT_LINES["default"]) as String
	return {"ok": true, "line": line, "choices": _default_choices(npc_id), "pay": pay, 
		"npc": npc_id, "source": "script", "limited": false}

func _default_choices(npc_id: String) -> Array :
	var pair: Array = SCRIPT_CHOICES.get(npc_id, SCRIPT_CHOICES["default"])
	return [String(pair[0]), String(pair[1])]

## Kept short on purpose: a bot says one thing and offers two ways to answer.
const SCRIPT_LINES: Dictionary = {
	"default": "إيه اللي جابك هنا؟ عندي شغل ومش فاضي.", 
	"garage": "الورشة شغالة، بس مش كل يوم فيه شغل. عايز تشتغل؟", 
	"restaurant": "المطعم بيفتح بالليل. لو عايز شغل، الكلام هنا.", 
	"shop": "عندي اللي محتاجه، بس الكلام بفلوس.", 
	"boss": "أنا باديك فرصة، متضيعش.", 
}
const SCRIPT_CHOICES: Dictionary = {
	"default": ["عايز أشتغل", "مش دلوقتي"], 
	"garage": ["وريني الشغل", "أنا ماشي"], 
	"restaurant": ["محتاج شغل", "أشوف بعدين"], 
	"shop": ["عايز أشتري", "بس بشوف"], 
	"boss": ["أنا جاهز", "مش جاهز"], 
}
