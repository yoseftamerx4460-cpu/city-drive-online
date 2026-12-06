extends SceneTree
func _initialize() -> void:
	var kit = load("res://scripts/kit.gd").new()
	get_root().add_child(kit)
	var nodes: Array = kit.build(60.0, 48.0, 3, 5)
	print("P5 tris=", kit.tri_count(nodes), " slots=", nodes.size())
	print("P5 pieces=", kit.piece_counts)
	var n2: Array = kit.build(60.0, 48.0, 3, 9)
	print("P5 second build pieces=", kit.piece_counts)
	quit()
