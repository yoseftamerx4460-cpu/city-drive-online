extends RefCounted
## Per-frame script cost, counted by the systems themselves with the monotonic
## clock. The engine's TIME_PROCESS monitor reported 400 ms against a 133 ms frame
## on the desktop harness, so nothing here uses it.

static var script_us: int = 0
static var parts: Dictionary = {}

static func begin() -> int:
	return Time.get_ticks_usec()

static func end(t0: int) -> void:
	script_us += Time.get_ticks_usec() - t0

## Attribute a measured slice, when the timing was taken by the caller.
static func add_us(name: String, us: int) -> void:
	script_us += us
	parts[name] = int(parts.get(name, 0)) + us

## Attribute this frame's slice to a named system as well as to the total.
static func add(name: String, t0: int) -> void:
	var used: = Time.get_ticks_usec() - t0
	script_us += used
	parts[name] = int(parts.get(name, 0)) + used

## The last completed frame's parts, kept so a reader that is not the one taking
## them can still see the split. take_parts clears the live counters, so whoever
## consumes them first would otherwise starve everyone else.
static var last: Dictionary = {}

static func take_parts() -> Dictionary:
	var out: = parts
	last = parts.duplicate()
	parts = {}
	return out
