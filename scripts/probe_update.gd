extends SceneTree
## Headless proof for scripts/update_client.gd: point it at a local server that
## drops the first response after 1 MB, and watch it resume and verify.

var client: Node
var t0: int = 0

func _initialize() -> void:
	t0 = Time.get_ticks_msec()
	client = load("res://scripts/update_client.gd").new()
	root.add_child(client)
	client.progress.connect(func(d, t): print("PROGRESS %d / %d  (%.0f%%)" % [d, t, 100.0 * float(d) / maxf(1.0, float(t))]))
	client.update_available.connect(func(info): print("UPDATE_AVAILABLE code=%d size=%d" % [info.version_code, info.size]); client.start_download())
	client.failed.connect(func(r): print("FAILED %s" % r); print("RESULT failed"); quit(1))
	client.ready_to_install.connect(func(p): print("READY %s" % p); print("RESULT ok in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0)); quit(0))
	client.check.call_deferred()
	# if the manifest is not there, do not hang the probe
	get_root().create_timer(90.0).timeout.connect(func(): print("RESULT timeout"); quit(2))
