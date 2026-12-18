extends Node3D
## Assembly for the guardian and harvest anchors on the existing stream ferns.
const Access = preload("res://scripts/cave_access.gd")

func _place_guardian() -> void:
	var cave := get_parent().get_node("GrotteEntree")
	if Access.guardian_home(self):
		if has_node("Refuge/Gromm"): return
		# CabinTravel reattaches the parked forest, including the sleeping guardian.
		if cave.has_node("OgreGuardian"):
			cave.get_node("OgreGuardian").queue_free()
			cave.get_node("GuardianPassage").queue_free()
			get_node("/root/Inventory").ui.notify(Localization.t("cave_access.tracks"))
		$Refuge.welcome_guardian()
		return
	if cave.has_node("OgreGuardian"): return
	var guardian := preload("res://scripts/ogre_guardian.gd").new()
	guardian.name = "OgreGuardian"
	cave.add_child(guardian)
	guardian.position = Vector3(0, 0, 1.25)
	guardian.configure(cave)

func _ready() -> void:
	var world := get_parent()
	add_child(preload("res://scenes/world/ogre_refuge.tscn").instantiate())
	_place_guardian()
	world.tree_entered.connect(_place_guardian, CONNECT_DEFERRED)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/dream_fern_patches.json"))
	var source := world.get_node_or_null(NodePath(str(data.source))) as MeshInstance3D
	if not source or not source.is_visible_in_tree(): return
	for patch in data.patches:
		var p: Array = patch.position
		var anchor := source.to_global(Vector3(float(p[0]), float(p[1]), float(p[2])))
		if preload("res://scripts/pont_ruisseau.gd").covers_plant(anchor.x, anchor.z): continue
		var harvest := preload("res://scripts/dream_fern_harvest.gd").new()
		harvest.name = str(patch.id)
		harvest.pickup_id = "forest/dream_fern/" + str(patch.id)
		add_child(harvest)
		harvest.global_position = anchor
