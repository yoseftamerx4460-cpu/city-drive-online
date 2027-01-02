extends Node
## City Drive online, milestone 1.
## A server holds the players; every player's character and car transform is
## replicated to the other players in the same city. Nothing else is networked:
## no money, no jobs, no property. Offline is untouched when this is not started.

signal connected_ok
signal connect_failed(reason: String)
signal net_status(text: String)
signal peer_added(id: int)
signal peer_removed(id: int)

const PROTO: int = 1
const PORT: int = 27015
const MAX_CLIENTS: int = 12
## one room, six players: the cap lives on the server side of this same file, so
## the game build and the hosted relay cannot disagree about it
const MAX_PLAYERS: int = 6
var SEND_HZ: float = 20.0
const INTERP_DELAY: float = 0.10
const MAX_SAMPLES: int = 8

var role: String = "off"          # off | server | client
var my_id: int = 0
var online: bool = false
var main: Node3D = null
var player: Node3D = null
var car: Node3D = null
var spawn: Vector3 = Vector3.ZERO
var root: Node3D = null

var peers: Dictionary = {}        # id -> Array of samples {t, p, y, in_car, cp, cy}
var actors: Dictionary = {}       # id -> remote peer node

var sent_msgs: int = 0
var sent_bytes: int = 0
var recv_msgs: int = 0
var recv_bytes: int = 0
## Delivery counters, one per hop: what we sent, what the multiplayer layer
## handed us, what the game actually stored. A gap between two of them says
## which hop ate the frames instead of guessing.
var c_sent: int = 0
var c_in: int = 0
var c_applied: int = 0
var c_relay_in: int = 0
var c_fwd: int = 0
var _netc: bool = false
var _netc_t: float = 0.0
var _netpos: bool = false
var _netwalk: bool = false
var _netpos_t: float = 0.0
## Send on change, not on a blind clock: a still player costs a keep-alive twice
## a second instead of twenty full states, and a moving one still goes at the cap.
const CHANGE_POS: float = 0.02
const CHANGE_YAW: float = 0.0087
const KEEPALIVE_S: float = 0.5
var _autopoll: bool = false
var _always_send: bool = false
var _idle: bool = false
var _last_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_yaw: float = 0.0
var _last_in_car: bool = false
var _last_car_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_car_yaw: float = 0.0
var _last_send_ms: int = 0
var rtt_ms: float = 0.0

var _send_t: float = 0.0
var _ping_t: float = 0.0
var _join_host: String = ""
var _want_server: bool = false
var _demo: bool = false
var _ws: bool = false
var _relay: bool = false
var _port: int = PORT
var _tries: int = 0
var _dial_t: float = 0.0
var _boot_ms: int = 0

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The automatic poll runs once per render frame. On a phone drawing 13 frames
	# a second that is 13 chances a second to read the socket and run the RPCs,
	# no matter that the physics tick is still 60. The poll moves to the tick.
	if not _autopoll:
		get_tree().multiplayer_poll = false
	# connected once, here, not on every dial: a redial used to connect the same
	# signals again and the engine refused them, leaving the retry half wired
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	var args: Array = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in args:
		if a == "--server":
			_want_server = true
		elif a == "--relay":
			_relay = true
			_want_server = true
		elif a == "--ws":
			_ws = true
		elif a == "--netcount":
			_netc = true
		elif a == "--netpos":
			_netpos = true
		elif a == "--netwalk":
			_netwalk = true
		elif a == "--autopoll":
			_autopoll = true
		elif a == "--alwayssend":
			_always_send = true
		elif a == "--idle":
			_idle = true
		elif a.begins_with("--hz="):
			SEND_HZ = float(a.substr(5))
		elif a.begins_with("--port="):
			_port = int(a.substr(7))
		elif a.begins_with("--join="):
			_join_host = a.substr(7)
		elif a == "--demo":
			_demo = true
	if _relay:
		start_server(_port)

## Called by main once the city, the player and the car exist.
## Called from the menu button. Uses the URL in net_config.gd, or the one from
## the command line if a developer passed --join=.
func join_default() -> String :
	if role != "off":
		leave()
		return "left"
	var url: String = _join_host
	if url == "":
		url = String(load("res://scripts/net_config.gd").SERVER_URL)
	if url == "":
		return "no server set"
	_ws = url.begins_with("ws://") or url.begins_with("wss://") or _ws
	_join_host = url
	start_client(url, _port)
	return "joining"

## Drop whatever transport we have and try again from scratch. Used both when a
## dial fails outright and when a dial silently hangs - a cold server must look
## like a long wait, never like a dead button.
func _hard_close() -> void :
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	peers.clear()
	_clear_all()

func _hard_redial() -> void :
	_hard_close()
	print("NET redial after ", _tries, " attempt(s)")
	start_client(_join_host, _port)

func leave() -> void :
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_clear_all()
	online = false
	role = "off"
	_tries = 0
	print("NET left")

func attach(m: Node3D, p: Node3D, c: Node3D, sp: Vector3) -> void :
	if _relay:
		return
	main = m
	player = p
	car = c
	spawn = sp
	root = Node3D.new()
	root.name = "NetPeers"
	main.add_child(root)
	if _want_server:
		start_server(PORT)
	elif _join_host != "":
		start_client(_join_host, PORT)
	if _demo:
		var d: Node = load("res://scripts/net_demo.gd").new()
		d.name = "NetDemo"
		m.add_child(d)

func start_server(port: int) -> void :
	_boot_ms = Time.get_ticks_msec()
	var err: int = OK
	if _ws:
		var ws: = WebSocketMultiplayerPeer.new()
		err = ws.create_server(port, "*")
		if err == OK:
			multiplayer.multiplayer_peer = ws
	else:
		var en: = ENetMultiplayerPeer.new()
		err = en.create_server(port, MAX_CLIENTS)
		if err == OK:
			multiplayer.multiplayer_peer = en
	if err != OK:
		push_error("net: create_server failed (%d)" % err)
		return
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	role = "server"
	online = true
	my_id = 1
	print("NET server listening ", "ws" if _ws else "udp", " port ", port, " relay=", _relay,
		" ready_in_ms=", Time.get_ticks_msec() - _boot_ms, " t=", Time.get_ticks_msec())

## A freed node is not null in GDScript, so every use of the curtain has to ask
## whether it is still valid, not just whether a reference exists. A dangling one
## used to abort the connect half-way and leave the screen with no HUD and no
## curtain on it: that is the black screen he reported.
func _ui_ok() -> bool:
	return ui != null and is_instance_valid(ui)

func _ensure_ui() -> void :
	if _ui_ok():
		return
	ui = null
	if DisplayServer.get_name() == "headless":
		return
	ui = load("res://scripts/net_connect_ui.gd").new()
	get_tree().root.add_child(ui)
	ui.tree_exiting.connect(func() -> void : ui = null)

func start_client(host: String, port: int) -> void :
	_tries += 1
	_dial_t = 0.0
	_ensure_ui()
	if _ui_ok():
		ui.set_stage("dial", 0.08)
	print("NET dial t=", Time.get_ticks_msec(), " attempt ", _tries)
	var err: int = OK
	if host.contains("://"):
		var ws: = WebSocketMultiplayerPeer.new()
		err = ws.create_client(host)
		if err == OK:
			multiplayer.multiplayer_peer = ws
	elif _ws:
		var ws2: = WebSocketMultiplayerPeer.new()
		err = ws2.create_client("ws://%s:%d" % [host, port])
		if err == OK:
			multiplayer.multiplayer_peer = ws2
	else:
		var en: = ENetMultiplayerPeer.new()
		err = en.create_client(host, port)
		if err == OK:
			multiplayer.multiplayer_peer = en
	if err != OK:
		push_error("net: create_client failed (%d)" % err)
		connect_failed.emit("create_client %d" % err)
		return
	role = "client"
	online = true
	welcomed = false
	if _tries <= 1:
		_wait_t = 0.0
		_slow_told = false
	print("NET client dialing ", host if host.contains("://") else "%s:%d" % [host, port])

func _on_connected() -> void :
	my_id = multiplayer.get_unique_id()
	if _ui_ok():
		ui.set_stage("transport", 0.35)
	_hello.rpc_id(1, PROTO, "player%d" % my_id)
	print("NET transport up, my id ", my_id)

func _on_failed() -> void :
	print("NET connection failed t=", Time.get_ticks_msec(), " attempt ", _tries)
	_hard_close()
	if _tries < 30:
		await get_tree().create_timer(2.0).timeout
		print("NET retry ", _tries + 1)
		start_client(_join_host, _port)
		return
	if _ui_ok():
		ui.set_stage("failed", 0.0)
	connect_failed.emit("connection_failed")

func _on_server_lost() -> void :
	print("NET server closed the connection")
	_clear_all()
	online = false
	welcomed = false
	# a phone loses the network for a second and gets it back: three tries with a
	# growing wait before he is told the room is gone
	if _join_host != "" and _reconnect_tries < 3:
		_reconnect_tries += 1
		print("NET reconnect attempt ", _reconnect_tries)
		await get_tree().create_timer(2.0 * float(_reconnect_tries)).timeout
		if role != "server":
			start_client(_join_host, _port)
		return
	_reconnect_tries = 0
	connect_failed.emit("server_disconnected")

func _on_peer_connected(id: int) -> void :
	print("NET peer ", id, " transport connected")

func _on_peer_disconnected(id: int) -> void :
	print("NET peer ", id, " gone after rx=", _rx_by_peer.get(id, 0), " forwarded=", _fwd_by_peer.get(id, 0))
	if _slots.has(id):
		_slot_free.append(int(_slots[id]))
		_slots.erase(id)
	peers.erase(id)
	_drop_actor(id)
	peer_removed.emit(id)

@rpc("any_peer", "reliable", "call_remote")
func _hello(proto: int, pname: String) -> void :
	if role != "server":
		return
	var id: int = multiplayer.get_remote_sender_id()
	if proto != PROTO:
		print("NET reject ", id, ": protocol ", proto)
		return
	if peers.size() >= MAX_PLAYERS:
		print("NET refuse ", id, ": full (", peers.size(), "/", MAX_PLAYERS, ")")
		await get_tree().create_timer(1.0).timeout
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	# a free slot, never peers.size()+1: two players joining in the same instant
	# were both handed the same slot and spawned inside each other
	var slot: int = _take_slot()
	_slots[id] = slot
	_welcome.rpc_id(id, PROTO, id, slot)
	for pid in peers.keys():
		_joined.rpc_id(id, pid)
		_joined.rpc_id(pid, id)
	peers[id] = []
	print("NET peer ", id, " (", pname, ") joined in slot ", slot, " - now ", peers.size() + 1, " online")

@rpc("authority", "reliable", "call_remote")
func _welcome(proto: int, id: int, slot: int) -> void :
	if role != "client":
		return
	my_id = id
	if player != null:
		var base: Vector3 = spawn + Vector3(8.0 * float(slot - 1), 0.0, -8.0 * float(slot - 1))
		player.global_position = base + Vector3(-2.6, 0.2, 1.2)
		player.reset_physics_interpolation()
		if car != null:
			car.global_position = base
			car.rotation = Vector3.ZERO
	welcomed = true
	_reconnect_tries = 0
	_ready_sent = false
	# the teleport above moves him across the map; the chase camera was never told,
	# so it stayed where it was and looked at the inside of a wall. Snap it to him.
	if main != null and main.get("cam") != null:
		var cm: Node = main.get("cam")
		if cm != null and cm.has_method("snap_now"):
			cm.call("snap_now")
	if _ui_ok():
		ui.set_stage("welcome", 0.7)
	net_status.emit("connected")
	print("NET welcome: id ", id, " slot ", slot, " joined t=", Time.get_ticks_msec(), " after ", _tries, " attempt(s)")
	connected_ok.emit()

@rpc("authority", "reliable", "call_remote")
func _joined(id: int) -> void :
	peers[id] = []
	_spawn_actor(id)

@rpc("any_peer", "unreliable", "call_remote")
func _state(sid: int, buf: PackedFloat32Array) -> void :
	c_in += 1
	recv_msgs += 1
	recv_bytes += buf.size() * 4
	# a short packet used to read past the end of the buffer and take the server
	# down with it
	if buf.size() < 9:
		return
	if role == "server":
		# the id is the one the transport proves, never one the packet claims
		sid = multiplayer.get_remote_sender_id()
		c_relay_in += 1
		_store(sid, buf)
		for pid in peers.keys():
			if pid != sid:
				_state.rpc_id(pid, sid, buf)
				c_fwd += 1
				_fwd_by_peer[sid] = int(_fwd_by_peer.get(sid, 0)) + 1
	else:
		_store(sid, buf)

@rpc("any_peer", "unreliable", "call_remote")
func _ping(t: float) -> void :
	if role == "server":
		_pong.rpc_id(multiplayer.get_remote_sender_id(), t)

@rpc("authority", "unreliable", "call_remote")
func _pong(t: float) -> void :
	rtt_ms = (Time.get_ticks_msec() / 1000.0 - t) * 1000.0

var ui: CanvasLayer = null
var _ready_sent: bool = false
var welcomed: bool = false
var _wait_t: float = 0.0
var _slow_told: bool = false
var _srv_rx: int = 0
var _slots: Dictionary = {}
var _slot_free: Array = []
var _slot_seq: int = 0
var _reconnect_tries: int = 0
var _rx_by_peer: Dictionary = {}
var _fwd_by_peer: Dictionary = {}

func _take_slot() -> int:
	if not _slot_free.is_empty():
		_slot_free.sort()
		return int(_slot_free.pop_front())
	_slot_seq += 1
	return _slot_seq

func _store(id: int, buf: PackedFloat32Array) -> void :
	if role == "server":
		_srv_rx += 1
		_rx_by_peer[id] = int(_rx_by_peer.get(id, 0)) + 1
	if id == my_id:
		return
	c_applied += 1
	var s: = {
		"t": Time.get_ticks_msec() / 1000.0,
		"p": Vector3(buf[0], buf[1], buf[2]),
		"y": buf[3],
		"in_car": buf[4] > 0.5,
		"cp": Vector3(buf[5], buf[6], buf[7]),
		"cy": buf[8],
	}
	var arr: Array = peers.get(id, [])
	arr.append(s)
	while arr.size() > MAX_SAMPLES:
		arr.pop_front()
	peers[id] = arr

## true only when the peer is actually connected. A peer object can exist while
## it is still dialing, and calling an RPC on it is an error per call - at 20 Hz
## that is a wall of noise in the log on a phone.
func _link_up() -> bool :
	var mp: = multiplayer.multiplayer_peer
	return mp != null and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _physics_process(delta: float) -> void :
	if _netwalk and player != null:
		# dev: a player that actually moves, so a second session has something to see
		var wt: float = Time.get_ticks_msec() / 1000.0
		var off: float = float(my_id % 7)
		player.global_position = Vector3(82.9 + off + sin(wt * 0.6) * 9.0, player.global_position.y, -393.5 + cos(wt * 0.6) * 9.0)
	if _netpos:
		_netpos_t += delta
		if _netpos_t >= 2.0:
			_netpos_t = 0.0
			var mine: String = "none" if player == null else "%.2f,%.2f" % [player.global_position.x, player.global_position.z]
			var others: String = ""
			for id in actors.keys():
				var a = actors[id]
				if a != null:
					others += " [%d %.2f,%.2f]" % [int(id), a.global_position.x, a.global_position.z]
			print("NETPOS id=", my_id, " role=", role, " me=", mine, " peers=", actors.size(), others)
	# the one poll of the tick: reads every packet waiting and runs its RPCs here,
	# at 60 a second, whether the screen managed 13 frames or 60
	if not _autopoll and multiplayer.multiplayer_peer != null:
		multiplayer.poll()
	if _netc:
		_netc_t += delta
		if _netc_t >= 1.0:
			_netc_t = 0.0
			print("NETC t=", Time.get_ticks_msec(), " role=", role, " sent=", c_sent,
				" in=", c_in, " applied=", c_applied, " relay_in=", c_relay_in,
				" fwd=", c_fwd, " fps=", Engine.get_frames_per_second())
	if not online or player == null:
		return
	if role == "client" and not welcomed and _join_host != "":
		_dial_t += delta
		if _dial_t > 5.0 and _tries < 30:
			_hard_redial()
	if role == "client" and welcomed and not _ready_sent:
		_ready_sent = true
		if _ui_ok():
			ui.set_stage("ready", 1.0)
	if role == "client" and not welcomed:
		_wait_t += delta
		if _wait_t > 4.0 and not _slow_told:
			_slow_told = true
			net_status.emit("waking")
			print("NET still waiting after 4 s, telling the player the server is starting")
		elif _wait_t > 70.0:
			_wait_t = 0.0
	if role == "client" and _link_up():
		_send_t += delta
		if _send_t >= 1.0 / SEND_HZ:
			_send_t = 0.0
			var in_car: bool = bool(player.get("in_car"))
			var pos: Vector3 = player.global_position
			var yaw: float = player.rotation.y
			var cpos: Vector3 = car.global_position
			var cyaw: float = car.rotation.y
			var now_ms: int = Time.get_ticks_msec()
			var moved: bool = _always_send \
				or pos.distance_to(_last_pos) > CHANGE_POS \
				or absf(angle_difference(yaw, _last_yaw)) > CHANGE_YAW \
				or in_car != _last_in_car \
				or cpos.distance_to(_last_car_pos) > CHANGE_POS \
				or absf(angle_difference(cyaw, _last_car_yaw)) > CHANGE_YAW
			var keepalive: bool = (now_ms - _last_send_ms) >= int(KEEPALIVE_S * 1000.0)
			if moved or keepalive:
				_last_pos = pos
				_last_yaw = yaw
				_last_in_car = in_car
				_last_car_pos = cpos
				_last_car_yaw = cyaw
				_last_send_ms = now_ms
				var buf: = PackedFloat32Array([
					pos.x, pos.y, pos.z, yaw,
					1.0 if in_car else 0.0,
					cpos.x, cpos.y, cpos.z, cyaw,
				])
				_state.rpc_id(1, my_id, buf)
				c_sent += 1
				sent_msgs += 1
				sent_bytes += buf.size() * 4
		_ping_t += delta
		if _ping_t >= 1.0:
			_ping_t = 0.0
			_ping.rpc_id(1, Time.get_ticks_msec() / 1000.0)
	_update_actors()

func _update_actors() -> void :
	var rt: float = Time.get_ticks_msec() / 1000.0 - INTERP_DELAY
	for id in peers.keys():
		var act = actors.get(id, null)
		if act == null:
			continue
		var arr: Array = peers[id]
		if arr.size() < 2:
			continue
		var a: Dictionary = arr[arr.size() - 2]
		var b: Dictionary = arr[arr.size() - 1]
		var span: float = maxf(0.001, float(b["t"]) - float(a["t"]))
		var k: float = clampf((rt - float(a["t"])) / span, 0.0, 1.0)
		act.global_position = (a["p"] as Vector3).lerp(b["p"] as Vector3, k)
		act.rotation.y = lerp_angle(float(a["y"]), float(b["y"]), k)
		act.car_pos = (a["cp"] as Vector3).lerp(b["cp"] as Vector3, k)
		act.car_yaw = lerp_angle(float(a["cy"]), float(b["cy"]), k)
		act.set_in_car(bool(b["in_car"]))
		act.apply_car()

func _spawn_actor(id: int) -> void :
	if actors.has(id) or root == null:
		return
	var a: Node3D = load("res://scripts/remote_peer.gd").new()
	a.name = "Peer%d" % id
	root.add_child(a)
	actors[id] = a
	peer_added.emit(id)

func _drop_actor(id: int) -> void :
	var a = actors.get(id, null)
	if a != null:
		a.queue_free()
		actors.erase(id)

func _clear_all() -> void :
	for id in actors.keys():
		var a = actors[id]
		if a != null:
			a.queue_free()
	actors.clear()
	peers.clear()

func stats_line() -> String :
	return "NET stats role=%s peers=%d sent=%d msgs/%d B recv=%d msgs/%d B rtt=%.1f ms" % [
		role, peers.size(), sent_msgs, sent_bytes, recv_msgs, recv_bytes, rtt_ms]
