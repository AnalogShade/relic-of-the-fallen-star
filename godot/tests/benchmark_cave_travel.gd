extends SceneTree
## Use an isolated APPDATA, a real renderer, --disable-vsync --max-fps 120
## and real time so that threaded loading and the fade can overlap.
const DEPTHS := "res://scenes/interiors/cave_depths.tscn"
var travel
var last := 0
var total := 0.0
var visible_max := 0.0
var longest := 0.0

func _initialize():
	run.call_deferred()

func sample():
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	total += ms
	longest = maxf(longest, ms)
	if travel.overlay.color.a < 0.995:
		visible_max = maxf(visible_max, ms)
	last = now

func measure(enter: bool):
	total = 0.0
	visible_max = 0.0
	longest = 0.0
	last = Time.get_ticks_usec()
	process_frame.connect(sample)
	if enter:
		await travel.enter_subroom(DEPTHS)
	else:
		await travel.leave_subroom()
	sample()
	process_frame.disconnect(sample)
	print("TRAVEL %s total=%.2f max=%.2f visible_max=%.2f" % ["enter" if enter else "leave", total, longest, visible_max])

func run():
	travel = root.get_node("CabinTravel")
	var room := (load("res://scenes/interiors/cave_room.tscn") as PackedScene).instantiate()
	root.add_child(room)
	current_scene = room
	for i in 40: await process_frame
	for visit in 2:
		await measure(true)
		if current_scene.scene_file_path != DEPTHS or travel.busy:
			push_error("Failed to load depths")
			quit(1)
			return
		for i in 45: await process_frame
		await measure(false)
		if current_scene != room or travel.busy:
			push_error("Failed to restore entrance")
			quit(1)
			return
		for i in 45: await process_frame
	room.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()
