extends SceneTree
## Godot --fixed-fps 30 --write-movie preview.avi -s res://tests/preview_ember_colossus.gd
## In-engine trailer. Scripted inputs and boosted claws for a short duel.
var hero
var sanctuary
var camera: Camera3D
var frame := 0
var folder := ProjectSettings.globalize_path("res://../diagnostics/colosse/")

func _initialize():
	run.call_deferred()

func look(eye: Vector3, focus: Vector3, fov: float):
	camera.global_position = eye
	camera.look_at(focus)
	camera.fov = fov

func tick(photo := ""):
	await process_frame
	hero.combat_ui.hide()
	if photo:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+photo+".png")
	frame += 1

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	seed(416)
	set_meta("encounter_seed",147)
	var cave = load("res://scenes/interiors/cave_depths.tscn").instantiate()
	root.add_child(cave)
	current_scene = cave
	hero = cave.get_node("Player")
	sanctuary = cave.get_node("Sanctuary")
	camera = Camera3D.new()
	cave.add_child(camera)
	camera.make_current()
	look(Vector3(6,-3,27),Vector3(12.8,-6.2,33),39)
	root.get_node("MusicManager").set_volume_db(-5)
	await tick()
	# Skip the approach through the galleries.
	for guard in sanctuary.remaining.values():
		guard.take_damage(9999,hero.global_position)
	for i in 72: await tick()
	for ui in root.find_children("*","CanvasLayer",true,false):
		if ui != sanctuary.hud:
			ui.hide()
			ui.set_process(false)
	print("START ",frame)
	sanctuary.hud.set_process_mode(Node.PROCESS_MODE_DISABLED)
	sanctuary.hud.get_child(0).hide()
	for i in 48:
		look(Vector3(6,-3.3,27.5).lerp(Vector3(7.3,-3.55,28),i/48.0),Vector3(12.7,-6.1,33.2),39)
		await tick("amas" if i==21 else "")
	sanctuary.hud.get_child(0).show()
	sanctuary.hud.set_process_mode(Node.PROCESS_MODE_INHERIT)
	hero.global_position = Vector3(7.2,-6.575,30.5)
	hero.pivot.rotation.y = 1.345-PI
	hero.get_node("Nael").rotation.y = 1.345
	hero.claw_damage = 73.0
	hero.left_claw_damage_multiplier = 1.0
	var previous := ""
	var jumps := 0
	var approach := false
	for i in 610:
		var boss = sanctuary.boss
		if i<40:
			look(Vector3(7.4,-4.55,25.4),Vector3(13.6,-5.6,32),40)
		elif i<94:
			look(Vector3(4.85,-4.86,28.34).lerp(Vector3(4.7,-4.5,27.8),(i-40)/54.0),Vector3(12.35,-5.2,31.72),41)
		elif i<202:
			look(Vector3(6.3,-1.5,24.3).lerp(Vector3(7.4,-2.4,24.1),(i-94)/108.0),Vector3(10,-5.5,31.55),48)
		elif i<285:
			look(Vector3(4.45,0.7,27),Vector3(9.8,-5.93,31.1),55)
		else:
			look(Vector3(4.7,-3.9,24.1),Vector3(9.8,-5.17,31.6),46)
		if boss:
			if boss.state!=previous:
				print("FRAME ",frame," ",boss.state," ",boss.attack," ",boss.health," ",hero.health," ",hero.position," ",boss.position)
				previous = boss.state
			if boss.state=="dead":
				if approach: Input.action_release("move_forward")
				var origin: Vector3 = camera.global_position
				for j in 86:
					look(origin+Vector3.UP*j*0.025,Vector3(9.8,-5.35-j*0.015,31.6),46)
					await tick("chute" if j==31 else "")
				break
			var diff: Vector3 = boss.position-hero.position
			var facing := atan2(diff.x,diff.z)
			hero.pivot.rotation.y = facing-PI
			hero.get_node("Nael").rotation.y = facing
			if boss.state=="windup" and boss.attack=="quake" and boss.timer < 0.32 and jumps==0:
				hero.jump_buffer = 0.12
				jumps += 1
			if boss.state=="recover" and boss.timer < boss.duration-0.22 and diff.length() > 2.72:
				Input.action_press("move_forward")
				approach = true
			elif approach:
				Input.action_release("move_forward")
				approach = false
			if boss.state=="recover" and not approach and diff.length()<3.0 and boss.timer>0.17:
				hero.start_claw()
		await tick({75:"face",117:"duel",235:"onde",312:"braise"}.get(i,""))
	if not sanctuary.chest.sealed:
		hero.global_position = Vector3(11,-6.575,33.85)
		hero.velocity = Vector3.ZERO
		hero.get_node("Nael").rotation.y = 0
		sanctuary.chest.interact()
		for i in 91:
			look(Vector3(8.1,-4.6,30.5).lerp(Vector3(9.1,-4.9,31.9),i/91.0),Vector3(11,-5.9,35.4),38)
			await tick("victoire" if i==68 else "")
	print("END ",frame)
	quit()
