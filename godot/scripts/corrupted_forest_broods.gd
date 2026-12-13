extends Node3D
## Three dense broods make the lake fragment essential against their shielded leaders.
const SPIDER := preload("res://scenes/araignee.tscn")
const GUARDIAN := preload("res://scenes/forest_guardian.tscn")
const ZONE := preload("res://scripts/corrupted_forest_zone.gd")
const QUEST := "forest_guardian"
const CLEARING := Vector3(-260, 12.02, -260)
const LEADERS := {
	"matriarch": "Araignee_Matriarche",
	"north": "Araignee_Gardienne_Nord",
	"east": "Araignee_Gardienne_Est"
}
var brood_count := 0
var remaining := {}
var guardian
var player: CharacterBody3D
@onready var hud := preload("res://scripts/forest_guardian_hud.gd").new()
var portrait: Camera3D

func _ready() -> void:
	add_child(hud)
	for id in LEADERS:
		var spider := get_node("Araignees/" + LEADERS[id])
		if QuestManager.is_objective_completed(QUEST, id):
			spider.queue_free()
			continue
		remaining[id] = spider
		spider.defeated.connect(_leader_defeated.bind(id), CONNECT_ONE_SHOT)
	if remaining.is_empty():
		_spawn_guardian()
	call_deferred("populate")

func _begin_quest() -> void:
	if not QuestManager.is_quest_active(QUEST) and not QuestManager.is_quest_completed(QUEST):
		QuestManager.start_quest(QUEST)

func _leader_defeated(id: String) -> void:
	_begin_quest()
	QuestManager.complete_objective(QUEST, id)
	remaining.erase(id)
	if remaining.is_empty():
		_spawn_guardian.call_deferred()

func _spawn_guardian() -> void:
	guardian = GUARDIAN.instantiate()
	guardian.position = to_local(CLEARING)
	guardian.rotation.y = PI / 4.0
	guardian.yielded.connect(_on_yielded, CONNECT_ONE_SHOT)
	add_child(guardian)

func _on_yielded() -> void:
	QuestManager.complete_objective(QUEST, "weaken")
	hud.hide()

func _process(_delta: float) -> void:
	if QuestManager.is_quest_completed(QUEST):
		hud.hide()
		set_process(false)
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if not player: return
	var pos := player.global_position
	if not ZONE.is_in_forest(Vector2(pos.x, pos.z)) or Inventory.is_open or DialogueManager.is_open or QuestManager.is_journal_open:
		hud.hide()
		return
	_begin_quest()
	if not remaining.is_empty():
		var closest: Node3D = null
		for spider in remaining.values():
			if closest == null or pos.distance_squared_to(spider.global_position) < pos.distance_squared_to(closest.global_position):
				closest = spider
		hud.point_to(closest.global_position, pos, LEADERS.size() - remaining.size())
	elif is_instance_valid(guardian):
		if guardian.fighting():
			hud.show_grip((guardian.health - guardian.YIELD_HEALTH) / (guardian.max_health - guardian.YIELD_HEALTH))
		elif guardian.state == guardian.State.FALL:
			hud.hide()
		elif guardian.state == guardian.State.REST and pos.distance_to(guardian.global_position) < 16.0:
			_listen()
		else:
			hud.point_to(guardian.global_position, pos, LEADERS.size())

func _speech() -> Dictionary:
	var lines: Array[String] = []
	for i in range(1, 6):
		lines.append(Localization.t("guardian.line%d" % i))
	return {"speaker": Localization.t("guardian.speaker"), "title": Localization.t("guardian.title"), "pages": lines}

func _listen() -> void:
	hud.hide()
	var side: float = guardian.face_listener(player)
	var nael := player.get_node_or_null("Nael") as Node3D
	if nael:
		var facing: Vector3 = guardian.to_global(Vector3(0, 1.1, -3.4)) - player.global_position
		nael.rotation.y = atan2(facing.x, facing.z)
	portrait = Camera3D.new()
	guardian.add_child(portrait)
	portrait.position = Vector3(7.2 * side, 7.4, 1.2)
	portrait.fov = 50.0
	# Keep both faces and the near hand above the dialogue panel.
	portrait.look_at(guardian.to_global(Vector3(0.55 * side, -2.4, -0.75)), guardian.global_basis.y)
	portrait.make_current()
	var speech := _speech()
	DialogueManager.dialogue_page_changed.connect(_page_changed)
	DialogueManager.show_dialogue(speech.speaker, speech.title, speech.pages, _finish, _speech)

func _page_changed(page: int, total: int) -> void:
	if page != total - 1 or guardian.has_node("Birdsong"): return
	guardian.soothe()
	var birds := AudioStreamPlayer.new()
	birds.name = "Birdsong"
	birds.bus = &"SFX"
	birds.stream = preload("res://assets/audio/sfx/environment/birds/oiseaux_03_gazouillis_clairiere.wav")
	birds.volume_db = -12.0
	guardian.add_child(birds)
	birds.play()
	var fade := birds.create_tween()
	fade.tween_interval(6.0)
	fade.tween_property(birds, "volume_db", -45.0, 3.0)
	fade.tween_callback(birds.queue_free)

func _finish() -> void:
	DialogueManager.dialogue_page_changed.disconnect(_page_changed)
	portrait.clear_current()
	portrait.queue_free()
	guardian.finish_speaking()
	QuestManager.complete_objective(QUEST, "listen")
	QuestManager.complete_quest(QUEST)
	Progression.add_experience(180)

func populate() -> void:
	if has_node("Broods"): return
	var broods := Node3D.new()
	broods.name = "Broods"
	add_child(broods)
	for id in remaining:
		_spawn_pack(broods, remaining[id].home_position, LEADERS.keys().find(id), 8)
	# Hunters patrol both bends of the road. The same pack attacks every level.
	if remaining.has("east"):
		_spawn_pack(broods, Vector3(-201, 11, -118), 3, 6)
	if remaining.has("north"):
		_spawn_pack(broods, Vector3(-211, 11, -213), 4, 5)

func _spawn_pack(broods: Node3D, center: Vector3, group_index: int, count: int) -> void:
	for i in range(count):
		var angle := TAU * i / count + group_index * 0.5
		var point := center + Vector3(cos(angle), 0, sin(angle)) * (4.5 if i % 2 == 0 else 7.0)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 10, point - Vector3.UP * 12, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y < 0.75: continue
		if not ("Terrain" in str(hit.collider.get_path())): continue
		var spider := SPIDER.instantiate()
		spider.name = "Couvee_%d_%02d" % [group_index + 1, i + 1]
		spider.enemy_name = "Araignée de la couvée"
		spider.max_health = 85.0
		spider.damage = 26.0
		spider.spider_scale = 1.05
		spider.detection_radius = 14.0
		spider.leash_radius = 22.0
		spider.patrol_radius = 3.0
		spider.chase_speed = 6.4
		spider.temperament = "agressif"
		spider.behavior_seed = 2800 + group_index * 10 + i
		spider.position = to_local(hit.position + Vector3.UP * 0.05)
		broods.add_child(spider)
		brood_count += 1
