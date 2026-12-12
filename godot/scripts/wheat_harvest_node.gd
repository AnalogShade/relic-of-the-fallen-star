extends Node3D
## Interactive golden wheat sheaf inside Éline's field.
## Harvested with [F] to collect "wheat", advance the farmhouse quest, and regrow after a cooldown.

const QUEST_ID := "wheat_harvest"
const REQUIRED_SHEAVES := 6
const SFX_PATHS := [
	"res://assets/audio/sfx/farm/wheat_harvest_01.wav",
	"res://assets/audio/sfx/farm/wheat_harvest_02.wav"
]

@export var pickup_id := ""
@export var quantity := 1
@export var reach := 2.9
@export var respawn_time := 120.0

var ripe_visual: Node3D
var stubble_visual: Node3D
var audio_player: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("interactable")
	ripe_visual = get_node_or_null("RipeVisual") as Node3D
	stubble_visual = get_node_or_null("StubbleVisual") as Node3D
	audio_player = AudioStreamPlayer3D.new()
	audio_player.bus = "SFX"
	audio_player.volume_db = -4.0
	audio_player.max_distance = 18.0
	add_child(audio_player)
	_sync_state()

func is_harvested() -> bool:
	var inv := get_node_or_null("/root/Inventory")
	if not inv or pickup_id.is_empty() or not inv.collected.has(pickup_id):
		return false
	var val = inv.collected[pickup_id]
	if typeof(val) in [TYPE_FLOAT, TYPE_INT]:
		if Time.get_unix_time_from_system() >= float(val):
			inv.collected.erase(pickup_id)
			return false
		return true
	return bool(val)

func _set_visual_harvested(harvested: bool) -> void:
	if ripe_visual:
		ripe_visual.visible = not harvested
	if stubble_visual:
		stubble_visual.visible = harvested

func _sync_state() -> void:
	var inv := get_node_or_null("/root/Inventory")
	if not inv or pickup_id.is_empty() or not inv.collected.has(pickup_id):
		_set_visual_harvested(false)
		return
	var val = inv.collected[pickup_id]
	if typeof(val) in [TYPE_FLOAT, TYPE_INT]:
		var remaining := float(val) - Time.get_unix_time_from_system()
		if remaining <= 0.0:
			inv.collected.erase(pickup_id)
			_set_visual_harvested(false)
		else:
			_set_visual_harvested(true)
			_start_respawn_timer(remaining)
	else:
		_set_visual_harvested(bool(val))

func _start_respawn_timer(duration: float) -> void:
	var timer := get_tree().create_timer(duration)
	timer.timeout.connect(func():
		var inv := get_node_or_null("/root/Inventory")
		if inv and not pickup_id.is_empty():
			inv.collected.erase(pickup_id)
		_set_visual_harvested(false)
	)

func can_interact() -> bool:
	if not is_visible_in_tree() or is_harvested():
		return false
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if not player:
		return false
	return player.global_position.distance_to(global_position) <= reach

func interaction_text() -> String:
	return Localization.t("world.harvest_wheat")

func _play_harvest_sfx() -> void:
	if not audio_player:
		return
	var chosen: String = SFX_PATHS[randi() % SFX_PATHS.size()]
	if ResourceLoader.exists(chosen):
		audio_player.stream = load(chosen)
		audio_player.pitch_scale = randf_range(0.94, 1.08)
		audio_player.play()

func interact() -> void:
	if not can_interact():
		return
	var inv := get_node_or_null("/root/Inventory")
	if not inv:
		return
	if not inv.add_item("wheat", quantity):
		if inv.ui:
			inv.ui.notify(Localization.t("inv.full"))
		return

	_play_harvest_sfx()
	if not pickup_id.is_empty():
		inv.collected[pickup_id] = Time.get_unix_time_from_system() + respawn_time
	_set_visual_harvested(true)
	_start_respawn_timer(respawn_time)

	# Advance Éline's harvest quest counter cleanly
	var qm := get_node_or_null("/root/QuestManager")
	var prev_picked := int(inv.collected.get("quest/wheat_harvest/picked", 0))
	if qm == null or not qm.is_quest_completed(QUEST_ID):
		var new_picked := prev_picked + 1
		inv.collected["quest/wheat_harvest/picked"] = new_picked
		if qm and qm.is_quest_active(QUEST_ID):
			if new_picked >= REQUIRED_SHEAVES:
				qm.complete_objective(QUEST_ID, 1)
				if inv.ui:
					inv.ui.notify(Localization.t("world.wheat_quest_ready"))
				return
			elif inv.ui:
				inv.ui.notify(Localization.tf("world.wheat_quest_progress", [new_picked, REQUIRED_SHEAVES]))
				return

	if inv.ui:
		inv.ui.notify("+ %d  %s" % [quantity, inv.get_item_name("wheat")])
