extends Node3D
## Le journal garde la progression. Les rencontres facultatives suivent les indicateurs du monde.
const ID := "earthbeats"
const FOUND := "story/earthbeats/windfall"
const TOLD := "story/earthbeats/maelor"
const CALLED := "story/earthbeats/call"
const MARKER := preload("res://scenes/quest_marker.tscn")
const Grove := preload("res://scripts/earthbeat_grove.gd")
const CLUES := ["split", "shoot", "bank"]
const SITES := {
	"split": Vector3(-215.0, 10.16, -155.0),
	"shoot": Vector3(-187.0, 10.06, -99.0),
	"bank": Vector3(0, 1.36, -46),
	"answer": Vector3(1, 2.65, -64),
}
var sites := {}
var grove: Grove
var guardian: Node3D
var portrait: Camera3D
var previous: Camera3D
var last_page := -1
var last_action := ""
var call_pending := false

class Site extends Node3D:
	var action := ""
	var reach := 2.55
	var marker: Label3D

	func _ready() -> void:
		marker = MARKER.instantiate()
		marker.position.y = 1.48
		marker.font_size = 52
		marker.text = "✦"
		add_child(marker)
		add_to_group("interactable")

	func can_interact() -> bool:
		if action.is_empty() or DialogueManager.is_open or QuestManager.is_journal_open or Inventory.is_open or CabinTravel.busy:
			return false
		var actor := get_tree().get_first_node_in_group("player") as Node3D
		return actor != null and global_position.distance_squared_to(actor.global_position) <= reach * reach

	func interaction_text() -> String:
		return Localization.t("earth.prompt." + action)

	func interact() -> void:
		if can_interact(): get_parent().visit(self)

static func eligible(qm: Node) -> bool:
	return qm.is_quest_completed("forest_guardian") and qm.is_quest_completed("echo_depths")

static func has_confidence(qm: Node) -> bool:
	return qm.is_quest_completed(ID) and not Inventory.collected.get(TOLD, false)

static func _text(who: String, keys: Array, choices: Array) -> Dictionary:
	var pages: Array[String] = []
	var options: Array[String] = []
	for key in keys: pages.append(Localization.t("earth." + key))
	for key in choices: options.append(Localization.t("earth." + key))
	return {"speaker": "Naël" if who == "nael" else Localization.t(who),
		"title": Localization.t("quest.earthbeats.title"), "pages": pages, "options": options}

static func confidence(npc: Node) -> void:
	var lines := ["father.1", "father.2"]
	if QuestManager.is_quest_completed("watch_signal"): lines.append("father.watch")
	lines.append("father.3")
	var provider := _text.bind("npc.maelor.name", lines, [])
	var speech: Dictionary = provider.call()
	DialogueManager.show_dialogue(speech.speaker, speech.title, speech.pages, func():
		if is_instance_valid(npc): npc.is_talking = false
		if DialogueManager.current_page_idx == lines.size() - 1 and has_confidence(QuestManager):
			Inventory.collected[TOLD] = true
			QuestManager.refresh_journal_ui()
	, provider)

func _ready() -> void:
	grove = Grove.new()
	grove.name = "Grove"
	add_child(grove)
	for id in SITES:
		_site(id, SITES[id])
	_site("guardian", Vector3.ZERO)
	var offer: Site = sites.guardian
	offer.marker.text = "!"
	offer.marker.font_size = 110
	offer.marker.position.y = 3.1
	offer.reach = 9.0
	QuestManager.quest_started.connect(_sync)
	QuestManager.objective_updated.connect(_sync)
	QuestManager.quest_completed.connect(_sync)
	grove.build(sites)
	_sync()

func _site(id: String, point: Vector3) -> void:
	var site := Site.new()
	site.name = id
	site.position = point
	add_child(site)
	sites[id] = site

func missing() -> Array:
	var result := []
	for key in CLUES:
		if not QuestManager.is_objective_completed(ID, key): result.append(key)
	return result

func _sync(_id := "", _index := 0, _completed := false) -> void:
	if _id not in ["", ID, "forest_guardian", "echo_depths"]: return
	var active := QuestManager.is_quest_active(ID)
	var done := QuestManager.is_quest_completed(ID)
	var free := QuestManager.is_quest_completed("forest_guardian")
	if free:
		guardian = get_parent().get_node("ForetMalefique").guardian
		if is_instance_valid(guardian):
			var pos := guardian.to_global(Vector3(2.2, 0, -3.9))
			var query := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.4,pos-Vector3.UP*2.0,1)
			var ground := get_world_3d().direct_space_state.intersect_ray(query)
			if ground and ground.normal.y > 0.85: pos = ground.position
			sites.guardian.global_position = pos
	var available := eligible(QuestManager) and is_instance_valid(guardian)
	for id in sites:
		var site: Site = sites[id]
		site.action = ""
		if id == "guardian":
			if available: site.action = id
			site.marker.visible = available and not active and not done
		elif id == "answer":
			if active and missing().is_empty():
				site.action = id
			elif not done and not Inventory.collected.get(FOUND, false):
				site.action = "early"
			site.marker.visible = site.action == id
		else:
			if active and not QuestManager.is_objective_completed(ID, id): site.action = id
			site.marker.visible = not site.action.is_empty()
	grove.sync(free, active, done)
	if available and not active and not done and not call_pending and not Inventory.collected.get(CALLED, false):
		_call_after_quiet()

func _call_after_quiet() -> void:
	call_pending = true
	await get_tree().create_timer(3.0).timeout
	while DialogueManager.is_open or Inventory.is_open or QuestManager.is_journal_open:
		await get_tree().create_timer(0.6).timeout
	call_pending = false
	if is_inside_tree() and sites.guardian.marker.visible and not Inventory.collected.get(CALLED, false):
		Inventory.collected[CALLED] = true
		Inventory.ui.notify(Localization.t("earth.call"))

func _observation(id: String) -> Array:
	var left := missing()
	left.erase(id)
	var lines := [id]
	match id:
		"split":
			if QuestManager.is_objective_completed(ID, "bank"): lines = ["split.after_bank"]
		"shoot":
			if QuestManager.is_objective_completed(ID, "split"): lines = ["shoot.after_split"]
			lines.append("shoot.breath")
		"bank":
			if QuestManager.is_objective_completed("stream_bloom", "upper"): lines = ["bank.bloom"]
			lines.append("bank.after_shoot" if QuestManager.is_objective_completed(ID, "shoot") else "bank.hand")
	if left.is_empty():
		lines.append("three.known" if Inventory.collected.get(FOUND, false) else "three")
	elif left.size() == 1:
		lines.append("next." + left[0])
	else:
		lines.append("one")
	return lines

func visit(site: Site) -> void:
	if not site.can_interact(): return
	last_action = site.action
	last_page = -1
	site.marker.hide()
	var lines := []
	var choices := []
	var speaker := "nael"
	match last_action:
		"guardian":
			Inventory.collected[CALLED] = true
			speaker = "guardian.speaker"
			if QuestManager.is_quest_completed(ID):
				lines = ["rest"]
			elif QuestManager.is_quest_active(ID):
				lines = ["hint.end" if missing().is_empty() else "hint"]
			else:
				lines = ["offer.1", "offer.2", "offer.3", "offer.4", "offer.5"]
				choices = ["accept", "later"]
			_look_at_guardian()
		"early":
			lines = ["early"]
		"answer":
			lines = ["end.1", "end.2", "end.3"]
			choices = ["finish"]
		_:
			lines = _observation(last_action)
	if last_action in CLUES or last_action == "answer":
		_look_at_clue(site)
	var provider := _text.bind(speaker, lines, choices)
	var speech: Dictionary = provider.call()
	DialogueManager.dialogue_finished.connect(_closed, CONNECT_ONE_SHOT)
	DialogueManager.dialogue_page_changed.connect(_page)
	if choices.is_empty():
		DialogueManager.show_dialogue(speech.speaker, speech.title, speech.pages, Callable(), provider)
	else:
		DialogueManager.show_choices(speech.speaker, speech.title, speech.pages, speech.options, _choose.bind(last_action), provider)

func _look_at_guardian() -> void:
	var actor := get_tree().get_first_node_in_group("player") as Node3D
	var side: float = guardian.face_listener(actor)
	var toward := guardian.global_position-actor.global_position
	actor.get_node("Nael").rotation.y = atan2(toward.x,toward.z)
	previous = get_viewport().get_camera_3d()
	portrait = Camera3D.new()
	guardian.add_child(portrait)
	portrait.position = Vector3(5.4 * side, 3.9, -8.8)
	portrait.fov = 50.0
	portrait.look_at(guardian.to_global(Vector3(0.55 * side, -1.23, -2.0)), guardian.global_basis.y)
	portrait.make_current()

# Keep the moving part of each clue above the dialogue panel.
func _look_at_clue(site: Site) -> void:
	grove.reach(site)
	previous = get_viewport().get_camera_3d()
	portrait = Camera3D.new()
	site.add_child(portrait)
	var focus := Vector3.UP * 0.23
	match last_action:
		"split":
			portrait.position = Vector3(-2.8,2.2,2.5)
			focus.y = 0.51
		"shoot":
			portrait.position = Vector3(-2.35,1.4,1.88)
			focus.y = 0.73
		"bank":
			portrait.position = Vector3(-0.75,2.65,3.36)
			focus = Vector3(1.3,-0.42,0)
		"answer":
			portrait.position = Vector3(0.54,2.88,3.76)
			focus = Vector3(-1.1,0.3,-0.97)
	var offset := site.to_local(grove.actor.global_position)
	var approach := Vector3(offset.x,0,offset.z)
	var eye := Vector3(portrait.position.x,0,portrait.position.z)
	if approach.length_squared() > 0.01 and approach.normalized().dot(eye.normalized()) > 0.35:
		var side := approach.normalized().cross(Vector3.UP)
		if side.dot(eye) < 0: side = -side
		if last_action == "split" and side.x > 0: side = -side
		portrait.position = side*eye.length() + Vector3.UP*portrait.position.y
	portrait.fov = 49.0
	portrait.look_at(site.to_global(focus))
	portrait.rotate_object_local(Vector3.RIGHT,-0.185)
	portrait.make_current()
	portrait.create_tween().tween_property(portrait,"fov",46.8,1.45).set_trans(Tween.TRANS_SINE)

func _page(index: int, _total: int) -> void:
	if index <= last_page: return
	last_page = index
	if last_action == "answer" and index == 1:
		grove.reply()
	elif last_action in CLUES and index == 0:
		grove.touch(last_action)
	elif last_action == "guardian" and index == 1:
		grove.unfold("guardian")

func _closed(_speaker: String) -> void:
	DialogueManager.dialogue_page_changed.disconnect(_page)
	if is_instance_valid(portrait):
		if is_instance_valid(previous): previous.make_current()
		portrait.queue_free()
		portrait = null
		if last_action == "guardian" and is_instance_valid(guardian): guardian.finish_speaking()
		else: grove.relax()
		sites[last_action].marker.visible = sites[last_action].action == last_action
		if last_action == "guardian":
			sites.guardian.marker.visible = not QuestManager.is_quest_active(ID) and not QuestManager.is_quest_completed(ID)
	if last_action == "early":
		Inventory.collected[FOUND] = true
		_sync()
	elif last_action in CLUES and QuestManager.is_quest_active(ID):
		if last_page == DialogueManager.current_pages.size() - 1:
			QuestManager.complete_objective(ID, last_action)
		else:
			_sync()
	last_action = ""

func _choose(index: int, action: String) -> void:
	if index != 0: return
	if action == "guardian" and eligible(QuestManager) and not QuestManager.is_quest_active(ID) and not QuestManager.is_quest_completed(ID):
		QuestManager.start_quest(ID)
	elif action == "answer" and QuestManager.is_quest_active(ID) and missing().is_empty():
		QuestManager.complete_objective(ID, "answer")
		QuestManager.complete_quest(ID)
		Progression.add_experience(100)
