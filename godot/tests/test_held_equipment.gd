extends SceneTree
## Minimal real skeleton, bank and water surface. Run with --fixed-fps 60.
var failures := 0
var hand_positions := {}
var rig: Skeleton3D
const Pose = preload("res://scripts/nael_tool_pose.gd")

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func sample_pose() -> void:
	for hand in ["LeftHand", "RightHand"]:
		var bone := rig.global_transform * rig.get_bone_global_pose(rig.find_bone(hand))
		var side := 1.0 if hand == "RightHand" else -1.0
		var palm := bone.basis.orthonormalized() * Basis(Vector3.UP, side * Pose.PALM_TWIST)
		var radius := Pose.REED_OFFSET if root.get_node("Inventory").equipped == "sleep_dart" else Pose.GRIP_OFFSET
		hand_positions[hand] = bone.origin + palm * Vector3(side * radius, Pose.KNUCKLES, 0)

func check_grip(tool: Node3D, right: float, left: float, label: String) -> void:
	var axis := tool.global_basis.y.normalized()
	check(hand_positions.RightHand.distance_to(tool.global_position + axis * right) < 0.025, label + " right grip")
	check(hand_positions.LeftHand.distance_to(tool.global_position + axis * left) < 0.025, label + " left grip")

func run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	current_scene = level
	var original := Node3D.new()
	original.name = "Original"
	level.add_child(original)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4, 0.2, 4)
	floor_body.position.y = -0.1
	floor_body.add_child(shape)
	level.add_child(floor_body)
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = PlaneMesh.new()
	water.position = Vector3(0, 0, -3)
	original.add_child(water)
	var fishing = load("res://scripts/stream_fishing.gd").new()
	level.add_child(fishing)
	var player = load("res://scenes/player.tscn").instantiate()
	player.position.y = 0.43
	level.add_child(player)
	rig = player.get_node("Nael/Armature/Skeleton3D")
	rig.skeleton_updated.connect(sample_pose)
	var held = player.get_node("HeldEquipment")
	var bag := root.get_node("Inventory")
	await frames(6)
	var relaxed: Mesh = rig.get_node("char1").mesh
	bag.add_item("sleep_dart", 3)
	bag.toggle_equipment("sleep_dart")
	await frames(4)
	check_grip(held.reed, 0.117, 0.293, "Carried reed")
	var low: Vector3 = held.reed.global_position
	player.ranged_item = "sleep_dart"
	player.fireball_target = Vector3(0, 1.6, -6)
	player.fireball_target_locked = true
	check(player.start_fireball(), "Quick release starts the lift")
	await frames(7)
	check(held.lift > 0 and held.lift < 1 and bag.get_item_count("sleep_dart") == 3, "No dart released mid-lift")
	await frames(10)
	check(held.reed.global_position.y > low.y + 0.35, "Reed reaches the face")
	check_grip(held.reed, 0.117, 0.293, "Raised reed")
	check(held.reed.global_basis.y.dot(held.reed.global_position.direction_to(player.fireball_target)) > 0.999, "Reed follows the locked cursor")
	check(player.get_node("Nael").animator.current_animation != "Nael_Claw", "No claw swing")
	await frames(21)
	check(bag.get_item_count("sleep_dart") == 2 and held.lift < 1, "One shot and a return to carry")
	bag.add_item("fishing_rod")
	bag.toggle_equipment("fishing_rod")
	await frames(5)
	check_grip(held.rod, 0, 0.163, "Carried rod")
	var upright: float = held.rod.global_basis.y.y
	fishing.interact()
	await frames(24)
	check(fishing.state == "waiting" and held.rod.global_basis.y.y < upright - 0.2, "Casting lowers rod toward water")
	check_grip(held.rod, 0, 0.163, "Casting rod")
	check(fishing.line.mesh.get_surface_count() == 1, "Line reaches bobber")
	fishing.remaining = 0.01
	await frames(13)
	check(fishing.state == "bite" and held.tug > 0.95, "A bite lifts the rod")
	check_grip(held.rod, 0, 0.163, "Bite")
	fishing.interact()
	check(bag.get_item_count("trout") == 1 and fishing.state == "idle", "Catch returns to idle")
	bag.toggle_equipment("fishing_rod")
	await frames(2)
	check(not held.rod.visible and rig.get_node("char1").mesh == relaxed, "Stowing restores the original hands")
	bag.add_item("sleep_dart", 100)
	bag.toggle_equipment("sleep_dart")
	bag.clear_guardian_tool()
	check(bag.get_item_count("sleep_dart") == 0 and bag.equipped == "" and not held.reed.visible, "Retiring the tool clears every stack")
	bag.add_item("axe")
	bag.toggle_equipment("axe")
	await frames(3)
	check(held.axe.visible and held.axe.global_position.distance_to(hand_positions.RightHand) < 0.01, "Axe handle seated in the right palm")
	level.queue_free()
	await frames(2)
	print("HELD EQUIPMENT FAILURES ", failures)
	quit(1 if failures else 0)
