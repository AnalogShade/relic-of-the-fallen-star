extends SceneTree
## Run with --headless --script res://tests/test_earthbeats.gd.
const ID := "earthbeats"
const OLD := {"quests":{"forest_guardian":{"state":2},"echo_depths":{"state":2}}}
var errors := 0
var actor
var e
var qm
var dm
var bag
var saves
var lang
var progress

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: errors += 1

func settle() -> void:
	for i in 12: await process_frame
	await physics_frame
	e = current_scene.get_node("Earthbeats")
	actor = current_scene.get_node("Original/Player")
	actor.set_physics_process(false)

func last() -> void:
	while dm.is_open and dm.current_page_idx+1 < dm.current_pages.size():
		dm._on_next_pressed()

func visit(id: String) -> void:
	var site = e.sites[id]
	actor.global_position = site.global_position + Vector3(0,0.27,0.75)
	bag._physics_process(0.0)
	check(bag.target == site, "Inventory prompt " + id)
	site.interact()
	check(dm.is_open and not site.can_interact(), "Exclusive interaction " + id)

func reload_game() -> void:
	var path: String = saves.save_game("Earth test", "user://earth_test_%s.json" % Time.get_ticks_usec())
	check(not path.is_empty() and await saves.load_game_from_file(path), "Real save and load")
	saves.delete_save(path)
	await settle()

func run() -> void:
	qm = root.get_node("QuestManager")
	dm = root.get_node("DialogueManager")
	progress = root.get_node("Progression")
	saves = root.get_node("SaveManager")
	bag = root.get_node("Inventory")
	lang = root.get_node("Localization")
	var original: String = lang.current_language
	lang.set_language("fr")
	qm.load_from_dict(OLD)
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await settle()
	check(e.sites.guardian.marker.visible and is_instance_valid(e.guardian) and not e.guardian.fighting(), "Old completed quests restore the peaceful Guardian")
	check(not world.find_child("CraterTree",true,false), "No premature reveal")
	for id in ["split","answer"]:
		var shapes = e.sites[id].find_children("*","CollisionShape3D",true,false)
		check(shapes.size()>0 and not shapes[0].disabled and shapes[0].shape is ConcavePolygonShape3D, "Collision " + id)
	for id in ["split","shoot","bank","answer"]:
		var p: Vector3 = e.sites[id].global_position
		var hit = root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.65,p-Vector3.UP,1))
		check(not hit.is_empty() and absf(hit.position.y-p.y) < 0.065, "Ground at "+id+" "+str(hit.get("position")))
	qm.load_from_dict({})
	e._sync()
	check(not e.sites.guardian.marker.visible and e.sites.split.action.is_empty(), "No prerequisites")
	visit("answer")
	dm.hide_dialogue()
	check(bag.collected.get(e.FOUND,false) and not e.sites.answer.can_interact(), "Early discovery once")
	for first in ["echo_depths","forest_guardian"]:
		qm.load_from_dict({})
		qm.complete_quest(first)
		check(e.sites.guardian.action.is_empty(),"Locked with only " + first)
		qm.complete_quest("forest_guardian" if first == "echo_depths" else "echo_depths")
		check(e.sites.guardian.marker.visible,"Unlocked after both")
	visit("guardian")
	last()
	lang.set_language("en")
	check(dm.current_choices[0] == lang.t("earth.accept") and dm.current_pages[-1] == lang.t("earth.offer.5"), "Live translation on choice")
	dm.choose(1)
	lang.set_language("fr")
	check(not qm.is_quest_active(ID) and e.portrait == null and e.sites.guardian.marker.visible,"Decline and return")
	visit("guardian")
	last()
	dm.choose(0)
	check(qm.is_quest_active(ID) and qm.journal_title_lbl.text == lang.t("quest.earthbeats.title").to_upper(),"Accept into journal")
	visit("shoot")
	dm.hide_dialogue()
	check(not qm.is_objective_completed(ID,"shoot") and e.grove.leaves.shoot.scale.z < 0.5,"Abandoned bud closes")
	visit("bank")
	dm.hide_dialogue()
	check(not qm.is_objective_completed(ID,"bank"),"Unfinished observation can be resumed")
	var initial = qm.save_to_dict()
	for order in [["split","shoot","bank"],["split","bank","shoot"],["bank","split","shoot"],["bank","shoot","split"],["shoot","bank","split"],["shoot","split","bank"]]:
		qm.load_from_dict(initial)
		e._sync()
		for key in order:
			check(e.sites.answer.action.is_empty(), "Cannot finish yet")
			visit(key)
			if key == "bank": check(dm.current_pages[0] == lang.t("earth.bank"),"No mention of unknown bloom")
			last()
			if key == order[2]: check(dm.current_pages[-1] == lang.t("earth.three.known"), "Remembers windfall")
			dm.hide_dialogue()
			check(qm.is_objective_completed(ID,key) and not e.sites[key].can_interact(), "Observe once " + key)
		check(e.sites.answer.action == "answer", "All three " + str(order))
	qm.load_from_dict(initial)
	e._sync()
	qm.complete_quest("stream_bloom")
	visit("shoot")
	last()
	dm.hide_dialogue()
	await reload_game()
	check(e.missing().size()==2 and e.grove.leaves.shoot.scale.z > 0.99 and bag.collected.get(e.FOUND,false),"Restored open leaf and early discovery")
	visit("bank")
	check(dm.current_pages[0] == lang.t("earth.bank.bloom"),"Recognizes blue bloom")
	last()
	dm.hide_dialogue()
	visit("split")
	last()
	dm.hide_dialogue()
	visit("answer")
	last()
	dm.hide_dialogue()
	check(not qm.is_quest_completed(ID) and progress.experience==0,"Must confirm ending")
	visit("answer")
	last()
	dm.choose(0)
	e._choose(0,"answer")
	check(qm.is_quest_completed(ID) and progress.experience==100 and not e.sites.answer.can_interact(),"Ending and 100 XP only once")
	var npc = current_scene.get_node("MaelorHerboriste")
	actor.global_position = npc.global_position+Vector3.RIGHT
	npc.interact()
	check(dm.current_pages.size()==3 and dm.current_pages[0]==lang.t("earth.father.1"),"No mention of unknown register")
	dm.hide_dialogue()
	check(not bag.collected.get(e.TOLD,false) and not npc.is_talking,"Interrupted confidence")
	qm.complete_quest("watch_signal")
	npc.interact()
	check(dm.current_pages.size()==4 and dm.current_pages[2]==lang.t("earth.father.watch"),"Recognizes watchtower")
	last()
	dm.hide_dialogue()
	check(bag.collected.get(e.TOLD,false),"Optional conversation recorded")
	await reload_game()
	check(qm.is_quest_completed(ID) and progress.experience==100 and not e.has_confidence(qm),"Restored conclusion, father and XP")
	visit("guardian")
	check(dm.current_pages[0]==lang.t("earth.rest"),"Post-quest Guardian")
	dm.hide_dialogue()
	bag.collected.erase(e.FOUND)
	qm.load_from_dict(initial)
	e._sync()
	check(e.sites.answer.action == "early","No prior windfall on fresh path")
	for key in ["bank","shoot","split"]:
		visit(key)
		last()
		if key == "split": check(dm.current_pages[-1] == lang.t("earth.three"),"Discover the bend from the clues alone")
		dm.hide_dialogue()
	check(e.sites.answer.action == "answer" and e.sites.answer.marker.visible,"Final marker without early discovery")
	lang.set_language(original)
	current_scene.queue_free()
	for i in 5: await process_frame
	print("Earthbeats failures: ",errors)
	quit(1 if errors else 0)
