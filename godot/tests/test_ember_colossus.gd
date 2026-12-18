extends SceneTree
## Run with an isolated APPDATA. --fixed-fps 60 -- capture also takes stills.
const CHEST := Vector3(11,-6.575,33.85)
const NEAR := Vector3(7.2,-6.575,30.5)
var failures := 0
var hero
var room
var chest
var manager
var music
var photos := "capture" in OS.get_cmdline_user_args()
var folder := ProjectSettings.globalize_path("res://../diagnostics/colosse/")

func _initialize(): run.call_deferred()

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1

func frames(n: int):
	for i in n: await physics_frame

func bind_room():
	room = current_scene
	hero = room.get_node("Player")
	hero.set_physics_process(false)
	chest = room.get_node("EchoChest")
	manager = room.get_node("Sanctuary")

func still(label: String, eye: Vector3, target: Vector3, fov := 43.0):
	if not photos: return
	var cam := Camera3D.new()
	room.add_child(cam)
	cam.global_position = eye
	cam.look_at(target)
	cam.fov = fov
	cam.make_current()
	for ui in root.find_children("*","CanvasLayer",true,false):
		if ui != manager.hud:
			ui.hide()
			ui.set_process(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+label+".png")
	print("PHOTO ",label)
	cam.queue_free()

func run():
	# In an accelerated headless run, give the scene loader time to finish
	# between polls. Rendered play and the combat simulation stay untouched.
	if DisplayServer.get_name() == "headless":
		process_frame.connect(func():
			if root.get_node("LoadingScreen").visible: OS.delay_msec(2))
	if photos: DirAccess.make_dir_recursive_absolute(folder)
	var bag = root.get_node("Inventory")
	var saves = root.get_node("SaveManager")
	var quests = root.get_node("QuestManager")
	music = root.get_node("MusicManager")
	var cave = load("res://scenes/interiors/cave_depths.tscn").instantiate()
	root.add_child(cave)
	current_scene = cave
	bind_room()
	await frames(9)
	check(manager.remaining.size()==12 and chest.sealed,"All 12 sentinels guard a sealed chest")
	check(manager.hud.visible and not manager.hud.arrow.visible,"Undiscovered ambushes are not marked")
	hero.global_position = CHEST
	chest.interact()
	check(not chest.opened and not chest.can_interact(),"No direct interaction bypass")
	for g in manager.remaining.values().slice(0,6):
		g.take_damage(9999,hero.position)
		g.take_damage(9999,hero.position)
	check(manager.remaining.size()==6,"Only deaths count, once")
	hero.global_position = hero.spawn_position
	var file = saves.save_game("Colossus","user://test_colossus.json")
	check(await saves.load_game(file),"Partial save reloads")
	bind_room()
	check(manager.remaining.size()==6 and room.get_node("Golems").get_child_count()==6,"Six kills survive a full reload")
	var last = manager.remaining.values()[0]
	for g in manager.remaining.values():
		if g!=last: g.take_damage(9999,hero.position)
	await frames(110)
	check(manager.remaining.size()==1 and not is_instance_valid(manager.boss) and chest.sealed,"One survivor keeps the seal")
	check(manager.hud.arrow.visible,"Waypoint helps locate the last survivor")
	await still("sceau",Vector3(8.6,-4.55,29.1),Vector3(12.3,-5.93,34.25),40)
	last.take_damage(9999,hero.position)
	await frames(65)
	check(manager.remaining.is_empty() and chest.sealed and not music._battle,"Last kill elsewhere arms the mound without remote attacks")
	hero.global_position = NEAR
	hero.get_node("Nael").rotation.y = 1.28
	await frames(5)
	var boss = manager.boss
	check(is_instance_valid(boss) and boss.state=="rise","Boss emerges once in the sanctuary")
	if not boss: quit(1); return
	check(music._battle and music.colossus_player.playing and music.colossus_player.stream.loop,"Combat music loops")
	boss.take_damage(9999,hero.position)
	check(boss.health==boss.max_health and chest.sealed,"No sniping during emergence")
	await frames(48)
	await still("eruption",Vector3(7.4,-4.95,25.4),Vector3(14,-5.45,32),38)
	await frames(72)
	await still("colosse",Vector3(4.85,-4.86,28.34),Vector3(12.35,-5.25,31.72),40)
	check(music.cave_player.volume_db < -70 and music.colossus_player.volume_db > -25,"Only battle theme audible")
	await frames(12)
	check(boss.custom_scale>4 and boss.collision_shape.shape.radius>1.4,"Giant mesh and collider")
	hero.global_position = boss.global_position + Vector3(-3,0.425,0)
	hero.damage_invulnerability = 0
	hero.health = hero.max_health
	for i in 100:
		await physics_frame
		if boss.state=="windup": break
	check(boss.state=="windup" and boss.warning.visible and hero.health==hero.max_health,"Visible windup before hit")
	var locked_origin = boss.global_position
	boss.set_meta("hit_recoil_time",0.22)
	boss.set_meta("hit_recoil",Vector3.RIGHT*9.0)
	await frames(25)
	check(boss.global_position.distance_to(locked_origin)<0.1,"Charge cannot displace the attack")
	await still("poing",boss.global_position+Vector3(-6,5.9,-6),boss.global_position+Vector3(-1.7,0.92,0),45)
	await frames(44)
	check(hero.health < hero.max_health and boss.state=="recover","Standing in arc takes damage")
	hero.get_node("Nael").rotation.y = PI/2
	hero.apply_claw_hit()
	check(is_equal_approx(boss.health,boss.max_health-hero.claw_damage*1.35),"Claw reaches the giant and recovery rewards counterattack")
	boss.take_damage(250,hero.position)
	check(boss.enraged and chest.sealed,"Second phase at half health")
	var hp = hero.health
	hero.damage_invulnerability = 0
	boss._begin("quake")
	hero.position.y += 1.6
	await frames(76)
	check(hero.health==hp,"Jump clears the ground shockwave")
	hero.global_position = NEAR
	boss._begin("fall")
	var lock = boss.strike_center
	hero.global_position = CHEST
	await frames(67)
	check(boss.strike_center==lock and hero.health==hp,"Rockfall locks position, can be dodged")
	chest.interact()
	check(not chest.opened and chest.sealed,"Boss keeps chest sealed at low health")
	file=saves.save_game("Duel","user://test_colossus.json")
	check(await saves.load_game(file),"Mid-battle save reloads")
	bind_room()
	await frames(140)
	boss=manager.boss
	check(is_instance_valid(boss) and boss.health==boss.max_health and chest.sealed and music._battle,"Reload restarts only the duel, with the seal intact")
	hero.health = 1.0
	hero.damage_invulnerability = 0
	boss._begin("fall")
	await frames(90)
	check(hero.global_position==hero.spawn_position and not is_instance_valid(manager.boss) and chest.sealed,"Death resets the fight and leaves the seal intact")
	hero.global_position = NEAR
	await frames(105)
	check(is_instance_valid(manager.boss) and music._battle,"Re-entry starts a fresh battle")
	hero.global_position = hero.spawn_position
	await frames(130)
	check(not is_instance_valid(manager.boss) and chest.sealed and not music._battle and music.cave_player.playing,"Retreat reforms mound and restores cave theme")
	hero.global_position = NEAR
	await frames(146)
	boss = manager.boss
	check(boss.health==boss.max_health and room.get_node("Golems").get_child_count()==0,"Retry without respawning the sentinels")
	boss.take_damage(9999,hero.position)
	boss.take_damage(9999,hero.position)
	check(bag.collected.has(manager.VICTORY) and not chest.sealed and not chest.opened,"Boss death releases the latch, no free loot")
	check(quests.is_objective_completed("echo_depths","defeat_sentinels") and not quests.is_objective_completed("echo_depths","retrieve_echo"),"Journal separates victory and retrieval")
	await frames(120)
	check(not music._battle and music.cave_player.volume_db>-25,"Cave music returns after victory")
	check(is_zero_approx(boss.skin.get_shader_parameter("heat")),"Embers cool after collapse")
	hero.global_position=CHEST
	check(chest.can_interact(),"Reachable chest")
	file=saves.save_game("Victory","user://test_colossus.json")
	check(await saves.load_game(file),"Victory reloads before opening")
	bind_room()
	check(not chest.sealed and not is_instance_valid(manager.boss) and not room.has_node("Golems"),"No respawn after victory")
	hero.global_position=CHEST
	chest.interact()
	await frames(58)
	check(chest.opened and chest.relic.visible and not bag.has_fireball_relic(),"First interaction opens chest")
	await still("coffre",Vector3(8.6,-4.7,31.3),Vector3(11,-5.9,35.45),38)
	bag.collected.erase(manager.VICTORY)
	file=saves.save_game("Legacy","user://test_colossus.json")
	check(await saves.load_game(file),"Old open chest reloads")
	saves.delete_save(file)
	bind_room()
	hero.global_position = CHEST
	check(chest.opened and chest.relic.visible and not chest.sealed,"Legacy treasure still available")
	chest.interact()
	chest.interact()
	check(bag.equipment.count("first_echo")==1 and quests.is_objective_completed("echo_depths","retrieve_echo"),"One relic, one completed retrieval")
	print("COLOSSUS FAILURES ",failures)
	paused = false
	for node in root.find_children("*","AudioStreamPlayer",true,false):
		node.stop()
	current_scene.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit(1 if failures else 0)
