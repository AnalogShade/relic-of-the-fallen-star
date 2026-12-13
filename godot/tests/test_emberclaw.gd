extends Node3D

const SCORPION := preload("res://scenes/emberclaw.tscn")
const YOUNG := preload("res://scenes/emberclaw_young.tscn")
const MEDIUM := preload("res://scenes/emberclaw_medium.tscn")
const BOLT := preload("res://scenes/emberclaw_fire.tscn")
var errors := 0

class Dummy extends CharacterBody3D:
	var health := 100.0
	func take_damage(amount: float, _source: Vector3) -> void:
		health -= amount

func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		errors += 1

func box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = size
	body.position = center
	body.add_child(collision)
	add_child(body)
	return body

func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func check_variant(scene: PackedScene, target: Dummy, hp: float, damage: float, reward: int) -> void:
	var enemy = scene.instantiate()
	target.health = 100.0
	target.position.z = 6.0
	add_child(enemy)
	var collision := enemy.get_node("CollisionShape3D") as CollisionShape3D
	var body := collision.shape as CylinderShape3D
	var size: float = enemy.get_node("Visual/Scorpion").scale.x
	check(enemy.health == hp and enemy.max_health == hp, enemy.enemy_name + " — vie")
	check(is_equal_approx(collision.position.y, body.height / 2.0) and absf(body.radius - size * 0.85) < 0.02, enemy.enemy_name + " — collision")
	await wait_frames(85)
	check(target.health == 100.0 - damage, enemy.enemy_name + " — dégâts du projectile")
	var xp := Progression.experience
	enemy.take_damage(hp, target.position)
	check(enemy.state == "dead" and Progression.experience == xp + reward, enemy.enemy_name + " — défaite et expérience")
	enemy.queue_free()
	await wait_frames(2)

func check_melee(nael: CharacterBody3D, scene: PackedScene) -> void:
	var enemy = scene.instantiate()
	add_child(enemy)
	nael.respawn()
	nael.damage_invulnerability = 0.0
	nael.position.z = enemy._radius + 0.4
	var hp: float = nael.health
	var animator: AnimationPlayer = nael.get_node("Nael").animator
	await wait_frames(12)
	check(enemy.animator.current_animation == "Melee/PincerLeft" and nael.health == hp, enemy.enemy_name + " — préparation de la pince")
	await wait_frames(20)
	check(nael.health == hp - enemy.damage and animator.current_animation == "Reactions/Stagger", "Impact de la pince gauche sans chute")
	await wait_frames(85)
	check(enemy.animator.current_animation == "Melee/PincerRight" and nael.health == hp - 2 * enemy.damage, "Deuxième coup de l'autre pince")
	await wait_frames(96)
	check(enemy.state == "sweep" and nael.health == hp - 3 * enemy.damage, "Balayage après les deux pinces")
	var tail: int = enemy.skeleton.find_bone("Tail_03")
	check(enemy.skeleton.get_bone_global_pose(tail).origin.z > 1.0, "Queue devant le corps au demi-tour")
	await wait_frames(32)
	var rig: Skeleton3D = nael.get_node("Nael/Armature/Skeleton3D")
	var head := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Head")).origin
	check(animator.current_animation == "Reactions/TripAndRise" and head.y < 0.4, "Nael au sol")
	check(not nael.start_claw() and not nael.dodge.start("move_left"), "Actions bloquées au sol")
	nael.receive_scorpion_hit(8.0, enemy.position, true)
	check(nael.health == hp - 3 * enemy.damage, "Pas de seconde chute pendant le relevé")
	await wait_frames(71)
	check(nael.trip_remaining == 0 and animator.current_animation == "Nael_Idle_Breathe" and nael.start_claw(), "Nael se relève et peut attaquer")
	enemy.free()

func check_counters(nael: CharacterBody3D) -> void:
	nael.respawn()
	nael.damage_invulnerability = 0.0
	nael.position.z = 8.0
	var enemy = SCORPION.instantiate()
	add_child(enemy)
	await wait_frames(12)
	check(is_instance_valid(enemy._charge), "Tir en préparation au loin")
	nael.position.z = 2.5
	await wait_frames(10)
	check(enemy.state == "pincer" and enemy._charge == null, "Arrivée au contact avant le lâcher")
	nael.position.z = 8.0
	await wait_frames(28)
	check(nael.health == nael.max_health, "Sortir de portée évite la pince")
	await wait_frames(55)
	check(enemy.state == "fire", "Reprise du tir à distance")
	nael.position.z = 2.5
	await wait_frames(10)
	var wall := box(Vector3(0,1,1.85), Vector3(4,3,0.1))
	await wait_frames(26)
	check(nael.health == nael.max_health, "Un obstacle bloque la pince à l'impact")
	wall.free()
	await wait_frames(76)
	check(enemy.state == "sweep", "Préparation du balayage")
	nael.velocity.y = nael.jump_speed
	await wait_frames(32)
	check(not nael.is_on_floor() and nael.trip_remaining == 0 and nael.health == nael.max_health, "Saut au-dessus de la queue")
	await wait_frames(30)
	nael.dodge.start("move_backward")
	nael.receive_scorpion_hit(18.0, enemy.position, true)
	check(nael.dodge.active and nael.health == nael.max_health, "Esquive de la jambette")
	nael.dodge.cancel()
	nael.health = 1.0
	nael.receive_scorpion_hit(18.0, enemy.position, true)
	check(nael.health == nael.max_health and nael.trip_remaining == 0, "Coup fatal sans chute après réapparition")
	enemy.free()
	enemy = MEDIUM.instantiate()
	add_child(enemy)
	nael.position.z = 1.65
	nael.damage_invulnerability = 0.0
	await wait_frames(15)
	enemy.take_damage(5, nael.position)
	await wait_frames(20)
	check(nael.health == nael.max_health, "Une pince interrompue ne frappe pas")
	enemy.free()
	nael.receive_scorpion_hit(8.0, Vector3.ZERO, true)
	await wait_frames(28)
	nael.respawn()
	await wait_frames(3)
	check(nael.trip_remaining == 0 and nael.get_node("Nael").animator.current_animation == "Nael_Idle_Breathe", "Réapparition pendant la chute")

func _ready() -> void:
	MusicManager.stop_music()
	box(Vector3.DOWN * 0.5, Vector3(60,1,60))
	var nael = preload("res://scenes/player.tscn").instantiate()
	nael.position = Vector3(0, 0.425, 2.5)
	add_child(nael)
	await wait_frames(8)
	for scene in [SCORPION, MEDIUM, YOUNG]:
		await check_melee(nael, scene)
	await check_counters(nael)
	await wait_frames(30)
	nael.queue_free()
	await wait_frames(2)
	var target := Dummy.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.height = 1.65
	shape.shape.radius = 0.32
	shape.position.y = 0.4
	target.add_child(shape)
	target.collision_layer = 2
	target.add_to_group("player")
	target.position.z = 24.0
	add_child(target)
	var actor = SCORPION.instantiate()
	add_child(actor)
	await wait_frames(5)
	check(actor.is_on_floor() and actor.state == "idle", "Repos au sol")
	check(actor._tip >= 0 and actor.animator.get_animation_list().size() >= 5, "Dard et animations")
	var shell := actor.skeleton.find_child("model", true, false) as MeshInstance3D
	var bounds := shell.global_transform * shell.get_aabb()
	check(bounds.size.x > 6.0 and bounds.size.y > 4.5, "Scorpion géant à l'échelle du monde")
	check(actor.get_node("CollisionShape3D").shape.radius > 1.3, "Collision du corps agrandie")
	target.position.z = 15.0
	await wait_frames(30)
	check(actor.state == "walk" and actor.position.z > 0.6, "Poursuite")
	target.position.z = 9.0
	await wait_frames(18)
	check(actor.state == "fire" and is_instance_valid(actor._charge), "Préparation du tir")
	actor.take_damage(10.0, target.position)
	check(actor.state == "hit" and actor.health == 85.0, "Réaction au coup")
	await wait_frames(100)
	check(target.health == 100.0, "Tir interrompu")
	var bolt: Node3D
	for i in 180:
		await get_tree().physics_frame
		bolt = get_node_or_null("EmberclawFire")
		if bolt: break
	check(is_instance_valid(bolt), "Tir détaché")
	if bolt:
		var tip: Vector3 = actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(actor._tip).origin
		check(tip.distance_to(bolt.global_position) < 0.25 and tip.z > actor.global_position.z + 1.0, "Origine sur le dard")
	await wait_frames(70)
	check(target.health == 82.0, "Un impact, 18 dégâts")
	var xp := Progression.experience
	actor.take_damage(1000, target.position, "nova")
	actor.take_damage(1000, target.position)
	await wait_frames(88)
	check(actor.state == "dead" and actor.get_node("CollisionShape3D").disabled, "Mort sans collision")
	check(Progression.experience == xp + 35, "Récompense unique")
	check(actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone("Body")).origin.x > 0.6, "Chute latérale")
	await check_variant(YOUNG, target, 40.0, 8.0, 15)
	await check_variant(MEDIUM, target, 65.0, 12.0, 25)
	target.position.z = 9.0
	target.health = 100.0
	box(Vector3(0,1,5), Vector3(4,3,0.04))
	await wait_frames(3)
	var projectile = BOLT.instantiate()
	add_child(projectile)
	projectile.speed = 700.0
	projectile.launch(Vector3.UP, target.position + Vector3.UP, 18)
	await wait_frames(4)
	check(projectile.impacted and projectile.position.z < 5 and target.health == 100, "Un obstacle mince bloque le tir")
	await wait_frames(135)
	check(not is_instance_valid(actor) and not is_instance_valid(projectile), "Nettoyage")
	var tile = preload("res://scenes/world/tile_13_dunes_du_passage.tscn").instantiate()
	add_child(tile)
	await wait_frames(40)
	var dune = tile.get_node("Emberclaw")
	check(dune.is_on_floor() and absf(dune.global_position.y - 10.4) < 0.3, "Appui sur les dunes du passage")
	var oasis = preload("res://scenes/world/oasis_du_nord.tscn").instantiate()
	add_child(oasis)
	for sector in [preload("res://scenes/world/tile_12_mer_de_sable.tscn"), preload("res://scenes/world/tile_14_mesas_dorees.tscn"), preload("res://scenes/world/tile_19_horizon_ocre.tscn")]:
		add_child(sector.instantiate())
	await wait_frames(45)
	var counts := {SCORPION.resource_path: 0, MEDIUM.resource_path: 0, YOUNG.resource_path: 0}
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if counts.has(enemy.scene_file_path):
			counts[enemy.scene_file_path] += 1
			check(enemy.is_on_floor(), "Appui de " + str(enemy.name))
	check(counts[SCORPION.resource_path] == 7 and counts[MEDIUM.resource_path] == 5 and counts[YOUNG.resource_path] == 5, "Sept géants, cinq moyens et cinq jeunes")
	var group := oasis.get_node("Scorpions") as Node3D
	check(group.get_child_count() == 6, "Six géants autour de l'oasis")
	target.position = Vector3(-82, 14, -226)
	await wait_frames(4)
	var left := group.get_node("DescenteOuest") as Node3D
	var right := group.get_node("RefugeOuest") as Node3D
	for enemy in [left, right]:
		var sight := PhysicsRayQueryParameters3D.create(target.position + Vector3.UP, enemy.global_position + 2.0 * Vector3.UP, 1)
		check(enemy.is_visible_in_tree() and get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "Visible depuis la piste ouest : " + str(enemy.name))
	# Traverse the same rise both ways. Check the actual cylinder stays planted
	# and speed follows the animation even on the downhill approach.
	var walker := group.get_node("ColSud") as CharacterBody3D
	walker.set_physics_process(false)
	walker.state = "walk"
	var start := walker.global_position
	var grounded := true
	for direction in [-1.0, 1.0]:
		var origin := walker.global_position
		for i in 45:
			walker.velocity = Vector3(2.0, 0, -0.9).normalized() * direction * walker.chase_speed + Vector3.DOWN * 0.5
			walker._move_on_terrain()
			grounded = grounded and walker.is_on_floor()
		var expected: float = 45.0 * walker.chase_speed / Engine.physics_ticks_per_second
		check(absf(walker.global_position.distance_to(origin) - expected) < 0.06, "Allure sur la dune")
	check(grounded and start.distance_to(walker.global_position) < 0.08, "Aller-retour sur la dune sans perdre le sol")
	walker.state = "idle"
	walker.set_physics_process(true)
	var hp_before: float = left.health
	target.position = Vector3(0, 5, 100)
	await wait_frames(6)
	check(left.animator == null and left.skeleton == null and not left.visible, "Modèle libéré hors de la région")
	check(group.get_children().all(func(actor): return actor._model.model == null), "Tous les squelettes de l’oasis libérés")
	target.position = Vector3(-82, 14, -226)
	await wait_frames(3)
	check(left.animator != null and left.visible and left.health == hp_before and left._tail.size() == 9, "Retour à l'oasis avec la même vie et le squelette complet")
	get_tree().quit(errors)

