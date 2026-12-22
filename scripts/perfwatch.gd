extends Node
## Frame-time recorder. Off unless --perfwatch is passed or PERFWATCH is set, so a
## normal build pays nothing. Every frame longer than 50 ms prints one line with
## the numbers needed to tell a chunk load from a shader compile from a LOD switch
## from a multimesh refill, plus whatever the code marked during that frame.

## Set true for the instrument build only: on a phone there is no command line to
## pass --perfwatch, and this build exists to be driven and recorded.
const FORCE_ON: = false
var enabled: = false
var limit_us: int = 50000
var _frame: = 0
var _last_us: = 0
var _prev_phys: = 0
var _prev_pipe: = 0
var _prev_tex: = 0
var _marks: Array = []
var _printed: int = 0
var _lines: Array = []
var _panel: Label = null
var _log: FileAccess = null
var _hitches: int = 0
var _worst: int = 0
var _total: int = 0
var _sum: int = 0

func _ready() -> void :
	enabled = FORCE_ON or ("--perfwatch" in OS.get_cmdline_args()) or OS.has_environment("PERFWATCH")
	if not enabled:
		set_process(false)
		return
	process_priority = 10000
	var vp: = get_viewport()
	if vp != null:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	_prev_phys = Engine.get_physics_frames()
	_prev_pipe = _pipeline_count()
	_prev_tex = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	_last_us = Time.get_ticks_usec()
	print("PERFWATCH on limit_us=", limit_us)
	# on screen as well as in the log: on a phone the readable output is a video,
	# so the last few hitches stay on the screen where a recording can catch them
	var layer: = CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_panel = Label.new()
	_panel.position = Vector2(16, 120)
	_panel.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	_panel.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_panel.add_theme_constant_override("outline_size", 6)
	_panel.add_theme_font_size_override("font_size", 22)
	layer.add_child(_panel)
	_log = FileAccess.open("user://perfwatch.log", FileAccess.WRITE)
	if _log != null:
		_log.store_line("PERFWATCH limit_us=%d" % limit_us)

## Shader and material compilation is not exposed as a monitor in 4.7, so the
## closest proxies are the resource count and the video memory: a first-use
## compile shows up as a resource jump, a texture upload as a VRAM jump.
func _pipeline_count() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))

## Call from anywhere that might cost a frame: chunk load or free, LOD switch,
## multimesh instance count change. Cheap when the recorder is off.
func mark(tag: String) -> void:
	if enabled and _marks.size() < 24:
		_marks.append(tag)

func _process(_dt: float) -> void :
	if not enabled:
		return
	_frame += 1
	var now: = Time.get_ticks_usec()
	var dur: = now - _last_us
	_last_us = now
	_total += 1
	_sum += dur
	if _panel != null and _total % 30 == 0:
		_panel.text = "avg %dms  hitches>50ms: %d  worst %dms\n" % [int((_sum / float(_total)) / 1000.0), _hitches, int(_worst / 1000.0)] + "\n".join(_lines)
	if dur < limit_us:
		_marks.clear()
		return
	var vp: = get_viewport()
	var gpu: = 0.0
	var rcpu: = 0.0
	if vp != null:
		var rid: = vp.get_viewport_rid()
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		rcpu = RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var pipe: = _pipeline_count()
	var phys: = Engine.get_physics_frames()
	var tex: = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	print("HITCH frame=", _frame, " us=", dur, " cpu_render_ms=", snappedf(rcpu, 0.01), " gpu_ms=", snappedf(gpu, 0.01), " setup_ms=", snappedf(RenderingServer.get_frame_setup_time_cpu(), 0.01), " phys_delta=", phys - _prev_phys, " res_delta=", pipe - _prev_pipe, " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " tex_delta=", tex - _prev_tex, " marks=", _marks)
	_prev_phys = phys
	_prev_pipe = pipe
	_prev_tex = tex
	_hitches += 1
	if dur > _worst:
		_worst = dur
	_lines.append("f%d %dms %s" % [_frame, int(dur / 1000.0), str(_marks.slice(0, 2))])
	while _lines.size() > 4:
		_lines.pop_front()
	if _panel != null:
		_panel.text = "hitches>50ms: %d  worst %dms\n" % [_hitches, int(_worst / 1000.0)] + "\n".join(_lines)
	if _log != null:
		_log.store_line("HITCH frame=%d us=%d gpu=%.2f cpu=%.2f marks=%s" % [_frame, dur, gpu, rcpu, str(_marks)])
		_log.flush()
	_marks.clear()
	_printed += 1
	if _printed == 400:
		print("PERFWATCH stopping after 400 hitches")
		set_process(false)
