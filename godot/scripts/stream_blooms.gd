extends Node3D
## Maëlor's optional epilogue. All progress lives in the journal, except the
## chosen flower bed, which is a permanent story flag.
const BLOOM := "stream_bloom"
const HOME := "home_seed"
const BED := "story/home_seed/bed"
const SITES := {
	"upper": Vector3(4.95, 1.173, -32.0),
	"lower": Vector3(-5.4, 0.982, 7.0),
	"window": Vector3(-57.75, 11.537, 2.5),
	"fence": Vector3(-52.65, 11.537, 3.0)
}
const Flower = preload("res://scripts/starflower_mesh.gd")

static func observed(qm: Node) -> bool:
	return qm.is_objective_completed(BLOOM, "upper") and qm.is_objective_completed(BLOOM, "lower")

static func has_offer(qm: Node) -> bool:
	if not qm.is_quest_completed(BLOOM):
		return not qm.is_quest_active(BLOOM) or observed(qm)
	return not qm.is_quest_active(HOME) and not qm.is_quest_completed(HOME)

static func talk(npc: Node, qm: Node) -> void:
	var dm := DialogueManager
	var id := HOME if qm.is_quest_completed(BLOOM) else BLOOM
	var title := Localization.t("quest." + id + ".title")
	var speaker := Localization.t("npc.maelor.name")
	var key := "bloom." + id
	# Also release Maëlor when the player dismisses a choice with Escape.
	dm.dialogue_finished.connect(func(_speaker):
		if is_instance_valid(npc): npc.is_talking = false
	, CONNECT_ONE_SHOT)
	if not qm.is_quest_active(id):
		dm.show_choices(speaker, title, [Localization.t(key + ".offer")],
			[Localization.t(key + ".accept"), Localization.t("bloom.later")],
			func(index: int):
				if index == 0 and not qm.is_quest_active(id) and not qm.is_quest_completed(id):
					qm.start_quest(id)
		)
	elif id == BLOOM and observed(qm):
		dm.show_dialogue(speaker, title, [Localization.t("bloom.report")], func():
			if qm.is_quest_active(BLOOM):
				qm.complete_objective(BLOOM, "report")
				qm.complete_quest(BLOOM)
				Progression.add_experience(45)
		)
	else:
		dm.show_dialogue(speaker, title, [Localization.t(key + ".hint")])

class Site extends Node3D:
	var reach := 2.15
	var action := ""
	var flowers: MeshInstance3D
	var marker: Label3D

	func _ready() -> void:
		flowers = MeshInstance3D.new()
		flowers.visibility_range_end = 55.0
		flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flowers)
		marker = Label3D.new()
		marker.text = "✦"
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.position.y = 1.1
		marker.font_size = 64
		marker.pixel_size = 0.0055
		marker.modulate = Color("ffe095")
		marker.outline_modulate = Color("4d351c")
		marker.visibility_range_end = 30.0
		add_child(marker)
		add_to_group("interactable")

	func can_interact() -> bool:
		if action.is_empty() or DialogueManager.is_open or CabinTravel.busy: return false
		var player := get_tree().get_first_node_in_group("player") as Node3D
		return player != null and player.global_position.distance_squared_to(global_position) <= reach * reach

	func interaction_text() -> String:
		return Localization.t("bloom.prompt." + action)

	func interact() -> void:
		if can_interact(): get_parent().visit(self)

func _ready() -> void:
	for id in SITES:
		var site := Site.new()
		site.name = id
		site.position = SITES[id]
		add_child(site)
	QuestManager.quest_started.connect(_sync)
	QuestManager.quest_completed.connect(_sync)
	QuestManager.objective_updated.connect(_sync)
	_sync()

func _sync(_id := "", _index := 0, _done := false) -> void:
	var studying := QuestManager.is_quest_active(BLOOM)
	var planting := QuestManager.is_quest_active(HOME)
	var has_seed := QuestManager.is_objective_completed(HOME, "seed")
	for site: Site in get_children():
		var id := str(site.name)
		var bank := id in ["upper", "lower"]
		site.action = ""
		if bank and studying and not QuestManager.is_objective_completed(BLOOM, id):
			site.action = id
		elif planting and not has_seed and id == "lower":
			site.action = "seed"
		elif planting and has_seed and not bank:
			site.action = id
		site.marker.visible = not site.action.is_empty()
		var grown: bool = (studying or QuestManager.is_quest_completed(BLOOM)) if bank else (
			QuestManager.is_quest_completed(HOME) and Inventory.collected.get(BED, "window") == id)
		if grown and not site.flowers.mesh:
			site.flowers.mesh = Flower.build(id == "upper")
		site.flowers.visible = grown

func visit(site: Site) -> void:
	var action := site.action
	if action in ["upper", "lower", "seed"]:
		var id := HOME if action == "seed" else BLOOM
		DialogueManager.show_dialogue("Naël", Localization.t("quest." + id + ".title"),
			[Localization.t("bloom.read." + action)], func():
				if QuestManager.is_quest_active(id): QuestManager.complete_objective(id, action)
		)
	elif action in ["window", "fence"]:
		DialogueManager.show_choices("Naël", Localization.t("quest.home_seed.title"),
			[Localization.t("bloom.read." + action)],
			[Localization.t("bloom.sow"), Localization.t("bloom.other")], func(index: int):
				if index != 0 or not QuestManager.is_quest_active(HOME): return
				Inventory.collected[BED] = action
				QuestManager.complete_objective(HOME, "plant")
				QuestManager.complete_quest(HOME)
				Progression.add_experience(35)
				var flowers := site.flowers
				flowers.scale = Vector3.ONE * 0.01
				flowers.create_tween().tween_property(flowers, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_SINE)
		)
