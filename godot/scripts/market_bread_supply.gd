extends Node3D
## Synchronizes the castle lower-town bakery display with Éline's harvest quest.
## Before `wheat_harvest` is completed, the bread loaves on the market stall are
## hidden so the display looks empty, and inspecting it prompts Merrick's clue.
## Completing Éline's quest automatically restores the golden loaves on the stall.

const FARMER_SCRIPT := preload("res://scripts/farmer.gd")
const BREAD_MATERIAL_NAME := "Marché • Croûte dorée"
const SHORTAGE_HEARD_FLAG := "story/market/bread_shortage_heard"

@export var reach := 2.15

var bread_mesh: MeshInstance3D
var _bound_mesh: Mesh
var bread_surface_idx := -1
var _display_supplied := -1
var _hidden_material: ShaderMaterial

static func is_bread_supplied() -> bool:
	return FARMER_SCRIPT.is_farmhouse_unlocked()

static func mark_shortage_heard() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var inv := tree.root.get_node_or_null("/root/Inventory")
	if inv:
		inv.collected[SHORTAGE_HEARD_FLAG] = true

static func has_heard_shortage() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var inv := tree.root.get_node_or_null("/root/Inventory")
	return inv != null and bool(inv.collected.get(SHORTAGE_HEARD_FLAG, false))

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("market_bread_supply")
	_build_hidden_material()
	_bind_bread_surface()
	_connect_signals()
	sync_display()
	# Re-sync after world assembly (open_world._configure_world may replace CastleArchitecture.mesh).
	call_deferred("_sync_after_world_ready")

func _sync_after_world_ready() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if is_inside_tree():
		sync_display()

func _exit_tree() -> void:
	var qm := get_node_or_null("/root/QuestManager")
	if qm and qm.quest_completed.is_connected(_on_quest_completed):
		qm.quest_completed.disconnect(_on_quest_completed)
	var inv := get_node_or_null("/root/Inventory")
	if inv and inv.changed.is_connected(_on_inventory_changed):
		inv.changed.disconnect(_on_inventory_changed)
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.game_loaded.is_connected(_on_game_loaded):
		sm.game_loaded.disconnect(_on_game_loaded)

func _build_hidden_material() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode shadows_disabled, cull_disabled;

void vertex() {
	VERTEX = vec3(0.0);
}

void fragment() {
	discard;
}
"""
	_hidden_material = ShaderMaterial.new()
	_hidden_material.shader = shader

func _bind_bread_surface() -> void:
	# Godot retains per-instance overrides by index when the castle mesh changes.
	# The old bread slot can now be a tower roof. Only release our own mask.
	if is_instance_valid(bread_mesh) and bread_surface_idx >= 0 and bread_surface_idx < bread_mesh.get_surface_override_material_count():
		if bread_mesh.get_surface_override_material(bread_surface_idx) == _hidden_material:
			bread_mesh.set_surface_override_material(bread_surface_idx, null)
	bread_mesh = null
	_bound_mesh = null
	bread_surface_idx = -1
	var parent_node := get_parent()
	if parent_node == null:
		return
	var castle := parent_node.get_node_or_null("ChateauDesPlaines")
	if castle == null:
		return
	var candidates: Array = []
	var direct := castle.get_node_or_null("CastleArchitecture") as MeshInstance3D
	if direct != null:
		candidates.append(direct)
	for child in castle.get_children():
		if child is MeshInstance3D and child != direct:
			candidates.append(child)
	for candidate in candidates:
		var mi := candidate as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == BREAD_MATERIAL_NAME:
				bread_mesh = mi
				_bound_mesh = mi.mesh
				bread_surface_idx = i
				return

func _connect_signals() -> void:
	var qm := get_node_or_null("/root/QuestManager")
	if qm and not qm.quest_completed.is_connected(_on_quest_completed):
		qm.quest_completed.connect(_on_quest_completed)
	var inv := get_node_or_null("/root/Inventory")
	if inv and not inv.changed.is_connected(_on_inventory_changed):
		inv.changed.connect(_on_inventory_changed)
	var sm := get_node_or_null("/root/SaveManager")
	if sm and not sm.game_loaded.is_connected(_on_game_loaded):
		sm.game_loaded.connect(_on_game_loaded)

func _on_quest_completed(quest_id: String) -> void:
	if quest_id == FARMER_SCRIPT.QUEST_ID:
		sync_display()

func _on_inventory_changed() -> void:
	sync_display()

func _on_game_loaded(_file_path: String, _save_name: String) -> void:
	sync_display()

func sync_display() -> void:
	var mesh_changed := not is_instance_valid(bread_mesh) or bread_mesh.mesh == null or bread_mesh.mesh != _bound_mesh or bread_surface_idx < 0 or bread_surface_idx >= bread_mesh.mesh.get_surface_count()
	if mesh_changed:
		_bind_bread_surface()
		_display_supplied = -1
	if not is_instance_valid(bread_mesh) or bread_surface_idx < 0:
		return
	var supplied := is_bread_supplied()
	var target_state := 1 if supplied else 0
	var current_override := bread_mesh.get_surface_override_material(bread_surface_idx)
	var override_matches := (current_override == null) if supplied else (current_override == _hidden_material)
	if _display_supplied == target_state and override_matches:
		return
	_display_supplied = target_state
	if supplied:
		bread_mesh.set_surface_override_material(bread_surface_idx, null)
	else:
		bread_mesh.set_surface_override_material(bread_surface_idx, _hidden_material)

func is_display_stocked() -> bool:
	return _display_supplied == 1

func get_bread_surface_index() -> int:
	return bread_surface_idx

func can_interact() -> bool:
	if is_bread_supplied():
		return false
	var inv := get_node_or_null("/root/Inventory")
	var dlg := get_node_or_null("/root/DialogueManager")
	var cabin := get_node_or_null("/root/CabinTravel")
	if (inv and inv.is_open) or (dlg and dlg.is_open) or (cabin and cabin.busy):
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(player):
		return false
	return player.global_position.distance_to(global_position) <= reach

func interaction_text() -> String:
	return Localization.t("shop.empty_display_prompt")

func interact() -> void:
	if not can_interact():
		return
	var merchant := get_tree().get_first_node_in_group("merchant")
	if merchant and merchant.has_method("explain_bread_shortage"):
		merchant.explain_bread_shortage()
