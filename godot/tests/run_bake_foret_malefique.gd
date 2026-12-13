extends SceneTree
func _initialize() -> void:
	var baker: Node3D = preload("res://scripts/bake_foret_malefique.gd").new()
	root.add_child(baker)
