extends RefCounted
## Accumulates how much of the frame our own scripts spend, measured directly with
## the monotonic clock. The engine's TIME_PROCESS monitor reported 400 ms against a
## 133 ms frame on the desktop harness, so it is not trusted here; this counts only
## the time inside the _process calls that opt in.

static var script_us: int = 0

static func begin() -> int:
	return Time.get_ticks_usec()

static func end(t0: int) -> void:
	script_us += Time.get_ticks_usec() - t0
