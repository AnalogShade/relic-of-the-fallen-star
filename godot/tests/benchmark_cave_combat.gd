extends SceneTree
## Isolate APPDATA. Use --fixed-fps 60 --disable-vsync --audio-driver Dummy
## with a real window. Elapsed times are measured on the wall clock.
const CAVE := "res://scenes/interiors/cave_depths.tscn"
const HERO := Vector3(7.2, -6.575, 30.5)
var cave
var hero
var sanctuary
var failures := 0
var tries := 0
var all_fights: Array[float] = []

func _initialize():
	run.call_deferred()

func frames(count: int):
	for i in count:
		await process_frame

func check(value: bool, label: String):
	if not value:
		failures += 1
		push_error(label)

func snapshot(label: String):
	print("MEM ", label, " nodes=", get_node_count(), " orphans=", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		" objects=", Performance.get_monitor(Performance.OBJECT_COUNT), " resources=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		" RAM=%.2f VRAM=%.2f TEX=%.2f" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])

func report(label: String, samples: Array[float]):
	var total := 0.0
	var slow := 0
	var severe := 0
	var worst := samples.find(samples.max())
	samples.sort()
	for t in samples:
		total += t
		if t > 1000.0 / 60: slow += 1
		if t > 1000.0 / 30: severe += 1
	var n := samples.size()
	print("FRAME %s n=%d avg=%.2f p50=%.2f p95=%.2f p99=%.2f max=%.2f at=%d over16=%d over33=%d draws=%d tri=%d" % [
		label, n, total/n, samples[n/2], samples[ceili(n*.95)-1], samples[ceili(n*.99)-1], samples[-1], worst, slow, severe,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func measure(label: String, count: int, combat := false):
	var samples: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in count:
		if combat:
			var boss = sanctuary.boss
			if boss and i > 129 and i % 22 == 0:
				boss.take_damage(32.0, hero.position)
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now-last)/1000.0)
		last = now
	if combat:
		all_fights.append_array(samples)
		tries += 1
		check(is_instance_valid(sanctuary.boss) and sanctuary.boss.enraged, "Fight did not reach phase two")
	report(label, samples)

func run():
	seed(417)
	set_meta("encounter_seed",147)
	Engine.max_fps = 0
	await frames(10)
	print("VIEW ", root.size, " ", RenderingServer.get_video_adapter_name())
	snapshot("initial")
	var bag = root.get_node("Inventory")
	for visit in 3:
		var start := Time.get_ticks_usec()
		cave = load(CAVE).instantiate()
		root.add_child(cave)
		current_scene = cave
		hero = cave.get_node("Player")
		sanctuary = cave.get_node("Sanctuary")
		hero.damage_invulnerability = 999
		hero.pivot.rotation.y = 1.345-PI
		hero.get_node("Nael").rotation.y = 1.345
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await frames(2)
		print("LOAD ",visit," ms=",(Time.get_ticks_usec()-start)/1000.0)
		if visit == 0:
			await frames(60)
			await measure("galleries",180)
			hero.global_position = HERO
			await frames(30)
			await measure("sentinels",180)
			hero.global_position = hero.spawn_position
			for guard in sanctuary.remaining.values():
				guard.take_damage(9999,hero.global_position)
			await frames(350)
		else:
			await frames(110)
		check(sanctuary.remaining.is_empty(), "Sentinels did not stay dead")
		snapshot("entry%d" % visit)
		for attempt in (3 if visit==0 else 1):
			hero.global_position = HERO
			await measure("duel%d" % tries, 450, true)
			if visit==2:
				sanctuary.boss.take_damage(9999,hero.position)
				await measure("collapse",180)
				check(bag.collected.has("cave/ember_colossus"),"Victory missing")
			else:
				hero.global_position = hero.spawn_position
				await frames(138)
				check(not is_instance_valid(sanctuary.boss) and sanctuary.chest.sealed, "Retreat failed")
				snapshot("reset%d" % tries)
		var old: WeakRef = weakref(cave)
		cave.queue_free()
		cave = null
		sanctuary = null
		hero = null
		await frames(125)
		check(old.get_ref()==null,"Cave still alive")
		snapshot("exit%d" % visit)
	report("all_duels",all_fights)
	await preload("res://tests/finish_audio.gd").drain(self)
	print("CAVE_BENCH failures=",failures)
	quit(1 if failures else 0)
