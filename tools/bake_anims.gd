extends SceneTree
const KEEP: = ["Idle", "Walk", "Jog_Fwd", "Sprint", "Driving", "Jump_Start", "Jump", "Jump_Land", "Sitting_Idle", "Idle_Talking", "Death01", "Interact"]
const LOOP: = ["Idle", "Walk", "Jog_Fwd", "Sprint", "Driving", "Jump", "Sitting_Idle", "Idle_Talking"]
func _find(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r: = _find(c)
		if r != null: return r
	return null
func _init() -> void :
	var s: Node = (load("res://assets/models/quaternius/UAL1_Standard.glb") as PackedScene).instantiate()
	var ap: = _find(s)
	var lib: = AnimationLibrary.new()
	for n in KEEP:
		var a: Animation = ap.get_animation(n).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if n in LOOP else Animation.LOOP_NONE
		lib.add_animation(n, a)
	print("ANIMBAKE ", ResourceSaver.save(lib, "res://assets/models/people/anims.res"), " n=", lib.get_animation_list().size())
	quit()
