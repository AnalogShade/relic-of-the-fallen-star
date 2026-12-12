extends Node3D

@export var item_id := "tomato"
@export var quantity := 2
@export var pickup_id := ""
@export var reach := 2.6
@export var respawn_time := 180.0

var harvest_visual: Node3D = null
var _respawn_timer: SceneTreeTimer = null

func _ready() -> void:
	add_to_group("interactable")
	var parent_plant := get_parent()
	if parent_plant:
		harvest_visual = parent_plant.find_child("HarvestVisual", true, false) as Node3D
	_check_harvest_state()

func is_harvested() -> bool:
	var inventory := get_node_or_null("/root/Inventory")
	if not inventory or pickup_id.is_empty() or not inventory.collected.has(pickup_id):
		return false
	var val = inventory.collected[pickup_id]
	if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
		var now := Time.get_unix_time_from_system()
		if now >= float(val):
			inventory.collected.erase(pickup_id)
			return false
		return true
	return bool(val)

func _set_harvest_visible(shown: bool) -> void:
	if harvest_visual and is_instance_valid(harvest_visual):
		harvest_visual.visible = shown

func _check_harvest_state() -> void:
	var inventory := get_node_or_null("/root/Inventory")
	if not inventory or pickup_id.is_empty() or not inventory.collected.has(pickup_id):
		_set_harvest_visible(true)
		return
	var val = inventory.collected[pickup_id]
	if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
		var now := Time.get_unix_time_from_system()
		var remaining := float(val) - now
		if remaining <= 0.0:
			inventory.collected.erase(pickup_id)
			_set_harvest_visible(true)
		else:
			_set_harvest_visible(false)
			_start_respawn_timer(remaining)
	else:
		_set_harvest_visible(not bool(val))

func _start_respawn_timer(duration: float) -> void:
	if not is_inside_tree():
		return
	_respawn_timer = get_tree().create_timer(duration)
	_respawn_timer.timeout.connect(func():
		var inventory := get_node_or_null("/root/Inventory")
		if inventory and not pickup_id.is_empty():
			inventory.collected.erase(pickup_id)
		_set_harvest_visible(true)
	)

func can_interact() -> bool:
	if not is_visible_in_tree():
		return false
	if is_harvested():
		return false
	if harvest_visual and not harvest_visual.visible:
		return false

	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if not player:
		return false
	if player.get("rest_state") != null and str(player.get("rest_state")) != "":
		return false

	var target_pos := global_position + Vector3.UP * 0.65
	if player.global_position.distance_to(target_pos) > reach:
		return false

	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.85, target_pos, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func interaction_text() -> String:
	if item_id == "potato":
		return Localization.t("world.pick_potatoes")
	if item_id == "tomato":
		return Localization.t("world.pick_tomatoes")
	return Localization.t("world.pick_tomatoes")

func interact() -> void:
	if not can_interact():
		return
	var inventory := get_node_or_null("/root/Inventory")
	if not inventory or is_harvested():
		return
	if not inventory.add_item(item_id, quantity):
		inventory.ui.notify(Localization.t("inv.full"))
		return

	if not pickup_id.is_empty():
		var respawn_at := Time.get_unix_time_from_system() + respawn_time
		inventory.collected[pickup_id] = respawn_at
	_set_harvest_visible(false)
	inventory.ui.notify("+ %d  %s" % [quantity, inventory.get_item_name(item_id)])
	_start_respawn_timer(respawn_time)
