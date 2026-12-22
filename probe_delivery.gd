extends SceneTree
## Headless delivery probe: one process is one real client on the relay.
## Counts what the game code actually sends and receives over a fixed window.

func _init() -> void :
	call_deferred("_run")

func _run() -> void :
	var fps: int = int(OS.get_environment("PROBE_FPS"))
	var secs: float = float(OS.get_environment("PROBE_SECS"))
	var tag: String = OS.get_environment("PROBE_TAG")
	var start_ms: int = int(OS.get_environment("PROBE_START_MS"))
	Engine.max_fps = fps
	Engine.max_physics_steps_per_frame = int(OS.get_environment("PROBE_PHYS")) if OS.get_environment("PROBE_PHYS") != "" else 8
	var main: = Node3D.new()
	main.name = "Main"
	root.add_child(main)
	var player: = Node3D.new()
	player.name = "Player"
	player.set_script(load("res://probe_player.gd"))
	main.add_child(player)
	var car: = Node3D.new()
	car.name = "Car"
	main.add_child(car)
	# net.gd is an autoload at /root/Net in the real game, and RPCs resolve by
	# node path, so the probe has to sit at the same path or the relay never
	# answers the hello
	var net: Node = root.get_node_or_null("Net")
	if net == null:
		net = load("res://scripts/net.gd").new()
		net.name = "Net"
		root.add_child(net)
	net.attach(main, player, car, Vector3.ZERO)
	var waited: float = 0.0
	while not bool(net.get("welcomed")) and waited < 90.0:
		await process_frame
		waited += 0.05
	if not bool(net.get("welcomed")):
		print("PROBE tag=", tag, " FAILED no welcome")
		quit(1)
		return
	print("PROBE tag=", tag, " welcomed after ", waited, " fps=", fps)
	# both processes count the same wall-clock window
	while Time.get_unix_time_from_system() * 1000.0 < float(start_ms):
		await process_frame
	var s0: int = int(net.get("sent_msgs"))
	var a0: int = int(net.get("c_applied"))
	var r0: int = int(net.get("recv_msgs"))
	var b0: int = int(net.get("sent_bytes"))
	var rb0: int = int(net.get("recv_bytes"))
	var t0: int = Time.get_ticks_msec()
	var moved: float = 0.0
	var steps: Array = []
	var last_p: Variant = null
	var last_frame: int = Engine.get_process_frames()
	while (Time.get_ticks_msec() - t0) < int(secs * 1000.0):
		await physics_frame
		var acts: Dictionary = net.get("actors")
		var drew: bool = Engine.get_process_frames() != last_frame
		last_frame = Engine.get_process_frames()
		if drew and acts.size() > 0:
			var act = acts.values()[0]
			if act != null:
				var pv: Vector3 = act.global_position
				if last_p != null:
					steps.append((pv - (last_p as Vector3)).length())
				last_p = pv
		moved += 1.0
		var tt: float = float(Time.get_ticks_msec() - t0) / 1000.0
		if OS.get_environment("PROBE_IDLE") != "1":
			# a walking player: always moving, like a phone in someone's hand
			# a walking player, about 4 m/s round a 14 m circle
			player.global_position = Vector3(sin(tt * 0.29) * 14.0, 0.0, cos(tt * 0.29) * 14.0)
			player.rotation.y = fmod(tt * 0.29, TAU)
			car.global_position = player.global_position + Vector3(1.5, 0.0, 0.0)
			car.rotation.y = player.rotation.y
	var dt: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("PROBE tag=", tag, " fps_cap=", fps, " secs=%.2f" % dt,
		" sent=", int(net.get("sent_msgs")) - s0,
		" recv=", int(net.get("recv_msgs")) - r0,
		" sent_bytes=", int(net.get("sent_bytes")) - b0,
		" recv_bytes=", int(net.get("recv_bytes")) - rb0,
		" applied=", int(net.get("c_applied")) - a0,
		" ticks=", int(moved), " end_fps=", Engine.get_frames_per_second())
	if steps.size() > 1:
		var sum: float = 0.0
		for v in steps:
			sum += float(v)
		var mean: float = sum / float(steps.size())
		var var_s: float = 0.0
		for v in steps:
			var_s += (float(v) - mean) * (float(v) - mean)
		print("STEPS n=", steps.size(), " mean_m=%.4f" % mean, " sd_m=%.4f" % sqrt(var_s / float(steps.size())),
			" max_m=%.4f" % float(steps.max()))
	quit(0)
