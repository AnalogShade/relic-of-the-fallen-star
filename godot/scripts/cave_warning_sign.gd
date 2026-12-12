extends Node3D
## Interactable warning signpost placed inside the cave antechamber before the depths entrance.

@export var reach := 2.7

func _ready() -> void:
	add_to_group("interactable")

func can_interact() -> bool:
	if not is_visible_in_tree():
		return false
	var travel := get_node_or_null("/root/CabinTravel")
	if travel and (travel.busy or travel.confirmation_open):
		return false
	var dlg := get_node_or_null("/root/DialogueManager")
	if dlg and dlg.is_open:
		return false
	var inv := get_node_or_null("/root/Inventory")
	if inv and inv.is_open:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		return false
	return player.global_position.distance_to(global_position) <= reach

func interaction_text() -> String:
	return Localization.t("world.cave_sign_prompt")

func interact() -> void:
	if not can_interact():
		return
	var dlg := get_node_or_null("/root/DialogueManager")
	if not dlg:
		return
	dlg.show_notice("world.cave_sign")
