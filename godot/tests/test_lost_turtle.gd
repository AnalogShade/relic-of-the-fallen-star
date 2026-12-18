extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/test_lost_turtle.gd
const Access := preload("res://scripts/cave_access.gd")
const QUEST := "lost_turtle"
const FRIEND := "CaveEncounter/Refuge/Gromm"
var failures := 0
var hero: CharacterBody3D
var friend: Node3D
var turtle: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", message)

func _actors() -> void:
	hero = current_scene.get_node("Original/Player")
	hero.set_physics_process(false)
	friend = current_scene.get_node(FRIEND)
	turtle = current_scene.get_node("Tortue")

func _approach(node: Node3D) -> void:
	hero.global_position = node.global_position + Vector3(1.42, .24, .75)
	hero.velocity = Vector3.ZERO
	for i in 3: await physics_frame

func _trail_clear() -> bool:
	var space := hero.get_world_3d().direct_space_state
	var points := [Vector2(96,-58), Vector2(97,-63), Vector2(100,-68), Vector2(99,-73), Vector2(100,-75)]
	for i in points.size()-1:
		for step in 12:
			var p: Vector2 = points[i].lerp(points[i+1], step / 12.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(p.x, 30, p.y), Vector3(p.x, 0, p.y), 1))
			if hit.is_empty() or hit.normal.y < cos(hero.floor_max_angle) or not "Terrain" in str(hit.collider.get_path()):
				print("Blocked trail at ", p, " ", hit)
				return false
	return true

func _reload() -> void:
	var saves := root.get_node("SaveManager")
	var path: String = saves.save_game("Galet", "user://galet_%s.json" % Time.get_ticks_usec())
	var loaded: bool = await saves.load_game(path)
	saves.delete_save(path)
	check(loaded, "Saved game loaded from disk")
	_actors()

func _run() -> void:
	var bag := root.get_node("Inventory")
	var journal := root.get_node("QuestManager")
	var dm := root.get_node("DialogueManager")
	var progress := root.get_node("Progression")
	bag.collected[Access.SEDATED] = true
	check(not Access.guardian_home(root), "Sleep alone does not move Gromm")
	bag.collected["cave/first_echo"] = true
	check(Access.guardian_home(root), "Pre-quest relic saves unlock the refuge")
	bag.collected.erase("cave/first_echo")
	bag.collected[Access.ENTERED] = true
	var world := load("res://scenes/world/open_world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for i in 8: await physics_frame
	_actors()
	check(not world.has_node("GrotteEntree/OgreGuardian") and not world.has_node("GrotteEntree/GuardianPassage"), "No guardian or obstacle after entry")
	check(not friend.is_in_group("enemies") and friend.marker.visible, "Friendly with a quest marker")
	check(friend.global_position.distance_to(turtle.global_position) > 120.0, "Home is far from the river")
	check(_trail_clear(), "The spur reaches the fire over walkable ground")
	await _approach(turtle)
	turtle.interact()
	check(not turtle.can_interact() and turtle.visible and bag.get_item_count("galet") == 0, "No early pickup")
	await _approach(friend)
	check(bag.target == friend, "Interaction prompt targets Gromm")
	friend.interact()
	check(dm.is_open and dm.current_pages.size() == 5, "Apology and request")
	while dm.is_open: dm._on_next_pressed()
	await _approach(turtle)
	check(journal.is_quest_active(QUEST) and not friend.marker.visible and turtle.marker.visible, "Marker moves to the turtle")
	check(bag.target == turtle, "Interaction prompt targets Galet")
	bag.add_item("bread", bag.CAPACITY * bag.STACK_LIMIT)
	turtle.interact()
	check(turtle.visible and not journal.is_objective_completed(QUEST, "find"), "A full bag leaves Galet available")
	bag.stacks.clear()
	turtle.interact()
	turtle.interact()
	check(not turtle.visible and turtle.collision_layer == 0 and bag.get_item_count("galet") == 1, "Exactly one turtle, inside the bag")
	check(preload("res://scripts/astral_ui.gd").item("galet") != null and not bag.consume_item("galet"), "Quest item has an icon and cannot be eaten")
	bag.set_open(true)
	bag.ui.resources.get_child(0).pressed.emit()
	check(bag.ui.action.disabled and bag.ui.action.text == root.get_node("Localization").t("inv.quest_item"), "The bag labels Galet as a quest item")
	bag.set_open(false)
	check(journal.is_objective_completed(QUEST, "find") and not journal.is_objective_completed(QUEST, "return"), "Return objective pending")
	await _reload()
	await _approach(friend)
	check(not turtle.visible and not turtle.is_physics_processing() and bag.get_item_count("galet") == 1, "Reload while carrying")
	check(friend.marker.visible and bag.target == friend, "Return marker and prompt")
	var initial_xp: int = progress.experience
	friend.interact()
	check(dm.is_open and dm.current_pages.size() == 3, "Reunion dialogue")
	dm.hide_dialogue()
	await process_frame
	await physics_frame
	check(journal.is_quest_completed(QUEST) and bag.get_item_count("galet") == 0, "Returned Galet")
	check(turtle.visible and turtle.global_position.distance_to(friend.global_position) < 4, "Galet walks near Gromm")
	friend.interact()
	dm.hide_dialogue()
	check(progress.experience == initial_xp + 60, "Reward granted once")
	await _reload()
	await _approach(turtle)
	check(not turtle.can_interact() and turtle.visible and not friend.marker.visible and turtle.global_position.distance_to(friend.global_position) < 4, "Reunion persists after reload")
	print("LOST TURTLE FAILURES ", failures)
	quit(1 if failures else 0)
