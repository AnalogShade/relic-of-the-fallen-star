extends SceneTree
## In-engine stills. Use --fixed-fps 30; optional -- cave runs only the depths.
var scene: Node3D
var camera: Camera3D
var player: CharacterBody3D
var output := ProjectSettings.globalize_path("res://../diagnostics/ambuscades/")
var movie := "movie" in OS.get_cmdline_user_args()
var recording := false
var frame := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await process_frame
		if movie and recording:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("user://take%04d.jpg" % frame,0.95)
			frame += 1

func look(eye: Vector3, target: Vector3, fov := 45.0) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.fov = fov
	camera.make_current()

func shot(label: String) -> void:
	for ui in root.find_children("*","CanvasLayer",true,false):
		ui.set_process(false)
		ui.hide()
	if not movie or not recording: await RenderingServer.frame_post_draw
	var photo := root.get_texture().get_image()
	photo.save_png(output + label + ".png")
	print("PHOTO ", label, " ", photo.get_size(), " frame ",frame)

func move_player(point: Vector3, target: Vector3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP*3,point - Vector3.UP*5,1)
	var ground := scene.get_world_3d().direct_space_state.intersect_ray(ray)
	player.global_position = ground.position + Vector3.UP * 0.425 if ground else point
	var dir := target - player.global_position
	player.get_node("Nael").rotation.y = atan2(dir.x,dir.z)
	player.damage_invulnerability = 100

func run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	set_meta("encounter_seed", 147)
	var cave := "cave" in OS.get_cmdline_user_args()
	scene = load("res://scenes/interiors/cave_depths.tscn" if cave else "res://scenes/world/open_world.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player" if cave else "Original/Player")
	player.set_physics_process(false)
	camera = Camera3D.new()
	scene.add_child(camera)
	await frames(5)
	for ui in root.find_children("*","CanvasLayer",true,false):
		ui.set_process(false)
		ui.hide()
	if cave: await depths()
	else: await forest()
	scene.queue_free()
	await frames(3)
	quit()

func depths() -> void:
	var stone
	for golem in scene.get_node("Golems").get_children():
		print(golem.name," ",golem.state," ",golem.global_position)
		if golem.state == "stone" and "Cathedrale" in golem.name: stone = golem
	var p: Vector3 = stone.global_position
	var scale: float = stone.custom_scale
	var dir: Vector3 = stone.visual.basis.z.normalized()
	look(p + (dir*2.5 + Vector3.UP*1.24 + dir.cross(Vector3.UP)*1.54)*scale, p + Vector3.UP*0.51*scale, 36)
	await frames(5)
	recording = true
	if movie: await frames(24)
	await shot("pierre")
	move_player(p+dir*3.0,p)
	for i in 65:
		await frames(1)
		if stone.combat.entrance.progress > 0.67: break
	await shot("reveil")
	await frames(9)
	stone.take_damage(25,player.global_position)
	await frames(4)
	await shot("choc")
	await frames(10)
	stone.take_damage(500,player.global_position)
	await frames(24)
	await shot("effondrement")
	if movie: await frames(32)
	recording = false

func forest() -> void:
	var cycle = scene.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 17.2
	var group := get_nodes_in_group("camp_lookouts")
	var fire := Vector3(22, 2.96, -58.76)
	move_player(Vector3(20,2,-38.3),fire)
	scene.get_node("EnemyActivity").update_activity()
	look(Vector3(22.75,4.9,-62.55),fire,60)
	await frames(11)
	recording = true
	if movie: await frames(36)
	await shot("camp")
	recording = false
	look(Vector3(23.8,4.1,-62.75),Vector3(20.85,2.93,-58.85),40)
	await frames(2)
	await shot("repos")
	look(Vector3(18.2,5.6,-53.5),fire,43)
	await frames(2)
	await shot("approche")
	look(Vector3(23.5,4.35,-52.2),fire,36)
	await frames(2)
	await shot("feu")
	recording = true
	if movie: await frames(30)
	move_player(Vector3(21.3,2,-44.4),fire)
	for i in 6:
		for j in 17:
			var t := float(i) + float(j+1)/17.0 - 1.0
			look(Vector3(22,4.2,-50.9+t*1.5),Vector3(22,3.16-t*0.12,-58.3+t*1.6),36)
			await frames(1)
		for guard in group:
			print("CAMP ", i, " ", guard.name," ",guard.state, " ", guard.global_position)
		look(Vector3(22,4.2,-50.9+i*1.5),Vector3(22,3.16-i*0.12,-58.3+i*1.6),36)
		await shot("alerte%d" % i)
	look(Vector3(23.3,3.4,-41.4),Vector3(21.1,2.1,-47.5),38)
	await frames(13)
	await shot("poursuite")
	await frames(14)
	await shot("charge")
	if movie: await frames(15)
	recording = false
	cycle.time_of_day = 13.5
	for role in ["cover","burrow"]:
		var actor
		for e in scene.get_node("EnemyActivity").entries:
			if e.actor.state == role and e.actor.global_position.x > -160:
				actor = e.actor
				break
		if not actor: continue
		var p: Vector3 = actor.global_position
		var dir: Vector3 = actor.visual.basis.z.normalized()
		var side := dir.cross(Vector3.UP)
		move_player(p + dir * 13,p)
		scene.get_node("EnemyActivity").update_activity()
		look(p + dir*4 + side*1.4 + Vector3.UP*1.6,p+Vector3.UP*0.62,36)
		await frames(14)
		recording = true
		if movie: await frames(25)
		print(role,actor.name,actor.global_position)
		await shot(role)
		move_player(p + dir * 4.6,p)
		for i in 40:
			await frames(1)
			if actor.combat.entrance.progress >= 0.68: break
		await shot(role+"2")
		await frames(9)
		await shot(role+"3")
		if movie:
			for i in 8:
				look(p+dir*(4+i*0.18)+side*(1.4+i*0.16)+Vector3.UP*1.6,p+dir*(i*0.23)+Vector3.UP*0.62,36)
				await frames(1)
		actor.take_damage(12,player.global_position)
		await frames(4)
		await shot(role+"4")
		await frames(8)
		print("DEATH ",actor.global_position," ",actor.visual.global_position, " on floor ", actor.is_on_floor())
		actor.take_damage(500,player.global_position)
		await frames(32)
		await shot(role+"5")
		print(actor.combat.pose.death, " ", actor.visual.global_position)
		if movie: await frames(19)
		recording = false
