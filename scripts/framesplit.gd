extends Node
# Four stamps, four gaps, and by construction they are the whole frame:
#   physics step -> process -> pre-draw -> post-draw.
# delta is clamped by the physics step cap, so it cannot be used to measure a slow
# frame; every number here comes from Time.get_ticks_usec().
#   phys  = time since the previous frame finished, up to this frame's last physics step
#   proc  = the process segment
#   pre   = the segment between process and the first draw command
#   draw  = submission plus GPU wait, up to post-draw
static var phys_ms: float = 0.0
static var proc_ms: float = 0.0
static var pre_ms: float = 0.0
static var draw_ms: float = 0.0
static var steps: int = 0

var _last_post: int = 0
var _phys_at: int = 0
var _proc_at: int = 0
var _pre_at: int = 0
var _steps_seen: int = 0
var _phys_frames_seen: int = 0

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().physics_frame.connect(_on_physics)
	get_tree().process_frame.connect(_on_process)
	RenderingServer.frame_pre_draw.connect(_on_pre)
	RenderingServer.frame_post_draw.connect(_on_post)
	_last_post = Time.get_ticks_usec()

func _on_physics() -> void :
	_phys_at = Time.get_ticks_usec()
	_steps_seen += 1

func _on_process() -> void :
	_proc_at = Time.get_ticks_usec()

func _on_pre() -> void :
	_pre_at = Time.get_ticks_usec()
	if _phys_at > 0:
		phys_ms = float(_phys_at - _last_post) / 1000.0
	if _proc_at > 0:
		proc_ms = float(_proc_at - _phys_at) / 1000.0
	pre_ms = float(_pre_at - _proc_at) / 1000.0
	steps = _steps_seen
	_steps_seen = 0

func _on_post() -> void :
	var now: int = Time.get_ticks_usec()
	draw_ms = float(now - _pre_at) / 1000.0
	_last_post = now
