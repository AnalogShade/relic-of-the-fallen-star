extends StaticBody3D
## Gromm at home has no enemy group, combat AI or passage collision.
const QUEST := "lost_turtle"
const REWARD_XP := 60
const PAGE_COUNTS := {"intro": 5, "hint": 1, "return": 3, "after": 1}
var reach := 3.8
var elapsed := 0.0
@onready var marker := $QuestMarker as Label3D
@onready var journal := get_node("/root/QuestManager")
@onready var bag := get_node("/root/Inventory")
@onready var dialogue := get_node("/root/DialogueManager")

func _ready() -> void:
	add_to_group("interactable")
	_seated_idle($Visual.find_child("AnimationPlayer", true, false))

func _seated_idle(animator: AnimationPlayer) -> void:
	# Keep the seated hips, legs and arms. Borrow the awake posture and
	# breathing from the standing idle without editing either shared clip.
	var pose := animator.get_animation("Guardian_Sleep").duplicate() as Animation
	var idle := animator.get_animation("Idle_Respiration")
	for i in pose.get_track_count():
		var path := pose.track_get_path(i)
		if pose.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var bone := str(path.get_concatenated_subnames())
		if not ("Spine" in bone or "Head" in bone or "Neck" in bone): continue
		var source := idle.find_track(path, Animation.TYPE_ROTATION_3D)
		if source < 0: continue
		for key in pose.track_get_key_count(i):
			var time := pose.track_get_key_time(i, key) * idle.length / pose.length
			pose.track_set_key_value(i, key, idle.rotation_track_interpolate(source, time))
	pose.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation("Seated", pose)
	animator.add_animation_library("Refuge", library)
	animator.play("Refuge/Seated")
	animator.advance(0)

func _process(delta: float) -> void:
	elapsed += delta
	marker.position.y = 2.96 + 0.1 * sin(elapsed * 2.5)
	marker.visible = not dialogue.is_open and not journal.is_quest_completed(QUEST) \
		and (not journal.is_quest_active(QUEST) or bag.get_item_count("galet") > 0)

func can_interact() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return player != null and not dialogue.is_open and not get_node("/root/CabinTravel").busy \
		and player.global_position.distance_to(global_position) <= reach

func interaction_text() -> String:
	return Localization.t("npc.gromm.give" if bag.get_item_count("galet") > 0 else "npc.ogre.prompt_talk")

func interact() -> void:
	if not can_interact(): return
	var kind := "intro"
	if journal.is_quest_completed(QUEST):
		kind = "after"
	elif journal.is_quest_active(QUEST):
		kind = "return" if bag.get_item_count("galet") > 0 else "hint"
	var provider := _lines.bind(kind)
	var lines: Dictionary = provider.call()
	dialogue.show_dialogue(lines.speaker, lines.title, lines.pages, _finish.bind(kind), provider)

func _lines(kind: String) -> Dictionary:
	var pages: Array[String] = []
	for i in PAGE_COUNTS[kind]:
		pages.append(Localization.t("npc.gromm.%s.%d" % [kind, i + 1]))
	return {"speaker": Localization.t("quest.lost_turtle.giver"),
		"title": Localization.t("quest.lost_turtle.title"), "pages": pages}

func _finish(kind: String) -> void:
	if journal.is_quest_completed(QUEST): return
	if kind == "intro" and not journal.is_quest_active(QUEST):
		journal.start_quest(QUEST)
	elif kind == "return" and journal.is_quest_active(QUEST) and bag.remove_item("galet"):
		journal.complete_quest(QUEST)
		get_node("/root/Progression").add_experience(REWARD_XP)
