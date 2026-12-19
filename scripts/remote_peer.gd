extends Node3D
## The stand-in for another player: the same procedural human rig the game uses
## for pedestrians, plus a box car while that player is driving.

const HumanRig = preload("res://scripts/human.gd")

var rig: Node3D
var car_node: Node3D
var car_pos: Vector3 = Vector3.ZERO
var car_yaw: float = 0.0
var _in_car: bool = false

func _ready() -> void :
	rig = HumanRig.new()
	add_child(rig)
	rig.build()
	car_node = Node3D.new()
	car_node.name = "CarProxy"
	add_child(car_node)
	_build_car()
	car_node.visible = false

func _build_car() -> void :
	var paint: = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.06, 0.07)
	paint.roughness = 0.32
	paint.metallic = 0.2
	var dark: = StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	dark.roughness = 0.7
	_box(car_node, Vector3(1.82, 0.52, 4.3), Vector3(0, -0.02, 0), paint)
	_box(car_node, Vector3(1.56, 0.5, 1.98), Vector3(0, 0.45, 0.2), paint)
	_box(car_node, Vector3(1.86, 0.16, 0.3), Vector3(0, -0.2, -2.15), dark)
	_box(car_node, Vector3(1.86, 0.16, 0.3), Vector3(0, -0.2, 2.15), dark)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func set_in_car(on: bool) -> void :
	if on == _in_car:
		return
	_in_car = on
	rig.visible = not on
	car_node.visible = on

func apply_car() -> void :
	car_node.global_position = car_pos
	car_node.rotation.y = car_yaw
