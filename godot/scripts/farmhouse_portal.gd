extends Node3D
## Portal on Éline's farmhouse door (locked until the wheat harvest quest is completed).

const FARMER = preload("res://scripts/farmer.gd")
const INTERIOR_SCENE := "res://scenes/interiors/farmhouse_room.tscn"

@export var exit_to_plains := false
@export var reach := 2.8

func _ready() -> void:
	add_to_group("interactable")

func can_interact() -> bool:
	var cabin := get_node_or_null("/root/CabinTravel")
	if cabin and cabin.busy:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		return false
	return (player.global_position + Vector3.UP * 0.6).distance_to(global_position) <= reach

func interaction_text() -> String:
	if exit_to_plains:
		return Localization.t("world.exit_farmhouse")
	if FARMER.is_farmhouse_unlocked():
		return Localization.t("world.enter_farmhouse")
	return Localization.t("world.farmhouse_locked")

func interact() -> void:
	if not can_interact():
		return
	if exit_to_plains:
		get_node("/root/CabinTravel").leave_cabin()
		return
	if not FARMER.is_farmhouse_unlocked():
		var inv := get_node_or_null("/root/Inventory")
		if inv and inv.ui:
			inv.ui.notify(Localization.t("world.farmhouse_locked"))
		return
	var door := get_parent().find_child("FarmDoorArt", true, false) as Node3D
	if door:
		var tw := create_tween()
		tw.tween_property(door, "rotation:y", -0.55, 0.22)
		tw.tween_interval(0.55)
		tw.tween_property(door, "rotation:y", 0.0, 0.01)
	get_node("/root/CabinTravel").enter_cabin(self, INTERIOR_SCENE)
