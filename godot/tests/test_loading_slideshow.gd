extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var screen = root.get_node("LoadingScreen")
	paused = true
	assert(screen.begin())
	screen.set_progress(42)
	var first: String = screen.painting.texture.resource_path
	var seen := [first]
	assert(not screen.begin())
	for i in screen.PAINTINGS.size():
		var started: int = screen.slide_started
		var outgoing: Texture2D = screen.painting.texture
		while screen.painting.texture == outgoing:
			assert(Time.get_ticks_msec() - started < 3000, "Slideshow stalled")
			await process_frame
		assert(Time.get_ticks_msec() - started >= 2000)
		assert(screen.previous.texture == outgoing)
		assert(screen.caption.text.ends_with("42%"))
		var path: String = screen.painting.texture.resource_path
		print("SLIDE ", Time.get_ticks_msec() - started, " ms ", path)
		if i == screen.PAINTINGS.size() - 1:
			assert(path == first)
		else:
			assert(not seen.has(path))
			seen.append(path)
		await create_timer(0.5).timeout
		assert(screen.previous.texture == null)
	assert(seen.size() == 6)
	await screen.finish()
	await create_timer(0.5).timeout
	assert(not screen.visible and not screen.is_processing())
	assert(screen.painting.texture == null and screen.previous.texture == null)
	print("LOADING_SLIDESHOW_OK")
	quit()
