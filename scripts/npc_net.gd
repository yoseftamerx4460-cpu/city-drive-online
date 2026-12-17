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

## Offline is the whole game on its own: scripted lines, two buttons, no network
## call at all. Online asks the endpoint for the line and the two buttons. The
## caller does not branch on this; it calls ask() either way.
var online: bool = false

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
## `want_choices` is per turn, not per bot: true only where the branch is genuinely
## binary (take the job or not, yes or no), false wherever the player could say
## something of his own. Offline always offers the pair, because a scripted line
## cannot answer free typing.
func ask(player_id: String, npc_id: String, message: String, history: Array, 
		pay: int, pay_min: int, pay_max: int, want_choices: bool, 
		persona: Dictionary, on_done: Callable) -> void :
	if not online:
		# deferred so the caller sees the same shape as an online answer: the
		# reply never arrives inside the call itself
		var local: Dictionary = _scripted(npc_id, pay, message)
		on_done.call_deferred(local)
		return
	if _pending.is_valid():
		# one call at a time: the second one takes the scripted line rather than
		# queueing behind a slow server
		on_done.call(_scripted(npc_id, pay, message))
		return
	_ctx = {"npc": npc_id, "pay": pay, "choices": want_choices}
	_pending = on_done
	var body: Dictionary = {
		"token": TOKEN, 
		"player": player_id, 
		"npc": npc_id, 
		"message": message, 
		"history": history, 
		"needChoices": want_choices, 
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
		_finish(_scripted(npc_id, pay, message))

func _on_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void :
	var npc: String = String(_ctx.get("npc", ""))
	var pay: int = int(_ctx.get("pay", 0))
	if code != 200:
		_finish(_scripted(npc, pay, ""))
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		_finish(_scripted(npc, pay, ""))
		return
	var want_choices: bool = bool(_ctx.get("choices", true))
	var d: Dictionary = data
	var line: String = String(d.get("line", "")).strip_edges()
	if line.is_empty():
		_finish(_scripted(npc, pay, ""))
		return
	var choices: Array = []
	for c in d.get("choices", []):
		choices.append(String(c))
	if want_choices and choices.size() < 2:
		# the endpoint sent a line but not the pair we asked for: the scripted pair
		# is the same pair the offline path offers
		choices = _scripted(npc, pay, "")["choices"]
	_finish({"ok": true, "line": line, "choices": choices, "pay": int(d.get("pay", pay)), 
		"npc": String(d.get("npc", npc)), "source": String(d.get("source", "model")), 
		"limited": bool(d.get("limited", false))})

func _finish(reply: Dictionary) -> void :
	var done: Callable = _pending
	_pending = Callable()
	if done.is_valid():
		done.call(reply)

## The same call, answered by the game. No network, no waiting.
##
## The tree is keyed by the label the player pressed: his own words come back as
## the message, so the next line is the node with that label. A message that
## matches nothing starts at the root, which is also what the first call gets.
func _scripted(npc_id: String, pay: int, message: String) -> Dictionary :
	var tree: Dictionary = SCRIPT_TREES.get(npc_id, SCRIPT_TREES["default"]) as Dictionary
	var node: Dictionary = tree.get(message, tree["root"]) as Dictionary
	return {"ok": true, "line": String(node["line"]), "choices": node["choices"].duplicate(), 
		"pay": pay, "npc": npc_id, "source": "script", "limited": false}

## One node per turn: a line and the two ways to answer it.
const SCRIPT_TREES: Dictionary = {
	"default": {
		"root": {"line": "إيه اللي جابك هنا؟ عندي شغل ومش فاضي.", 
			"choices": ["عايز أشتغل", "مش دلوقتي"]}, 
		"عايز أشتغل": {"line": "الشغل مش ببلاش، وريني انت بتعرف تعمل إيه.", 
			"choices": ["أنا سايق شاطر", "أسأل غيرك"]}, 
		"مش دلوقتي": {"line": "خلاص، الباب مفتوح لما تحب.", 
			"choices": ["هعدي تاني", "سلام"]}, 
	}, 
	"garage": {
		"root": {"line": "الورشة شغالة، بس مش كل يوم فيه شغل. عايز تشتغل؟", 
			"choices": ["عايز أشتغل", "بس بسأل"]}, 
		"عايز أشتغل": {"line": "الشغل عندي عربيات وقطع. تجيبها ولا تصلحها؟", 
			"choices": ["أنا بجيب", "أنا بصلح"]}, 
		"بس بسأل": {"line": "اسأل براحتك، بس متعطلش العمال.", 
			"choices": ["تمام", "ماشي"]}, 
	}, 
	"restaurant": {
		"root": {"line": "المطعم بيفتح بالليل. لو عايز شغل، الكلام هنا.", 
			"choices": ["محتاج شغل", "جاي أكل بس"]}, 
		"محتاج شغل": {"line": "الشغل في المطبخ ولا في التوصيل؟", 
			"choices": ["المطبخ", "التوصيل"]}, 
		"جاي أكل بس": {"line": "اتفضل، اقعد وأنا أجيلك.", 
			"choices": ["شكراً", "استنى"]}, 
	}, 
	"shop": {
		"root": {"line": "عندي اللي محتاجه، بس الكلام بفلوس.", 
			"choices": ["عايز أشتري", "بس بشوف"]}, 
		"عايز أشتري": {"line": "قول عايز إيه بالظبط وأنا أقولك السعر.", 
			"choices": ["حاجة رخيصة", "حاجة نضيفة"]}, 
		"بس بشوف": {"line": "شوف براحتك، بس متلمسش.", 
			"choices": ["تمام", "ماشي"]}, 
	}, 
	"boss": {
		"root": {"line": "أنا باديك فرصة، متضيعش.", 
			"choices": ["أنا جاهز", "مش جاهز"]}, 
		"أنا جاهز": {"line": "كويس. هتشتغل مع الناس اللي تحت، وكل واحد له مكانه.", 
			"choices": ["فهمت", "ومين معايا؟"]}, 
		"مش جاهز": {"line": "متجيش تاني غير لما تكون جاهز.", 
			"choices": ["هفكر", "سلام"]}, 
	}, 
}
