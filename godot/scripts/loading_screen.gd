extends CanvasLayer
## Survives the gap between the title leaving the tree and the world's first draw.
const Art = preload("res://scripts/astral_ui.gd")
const PAINTINGS := [
	"res://assets/ui/astral/maelor_meteor.png",
	"res://assets/ui/astral/nael_scorpion.png",
	"res://assets/ui/astral/caravane.png",
	"res://assets/ui/astral/nael_lac.png",
	"res://assets/ui/astral/nael_peche.png",
	"res://assets/ui/astral/nael_golems.png",
]
const SLIDE_MS := 2000
const BLEND_MS := 350

var painting: TextureRect
var previous: TextureRect
var slide_started: int
var caption: Label
var next_index := 0
var slides: Array[Texture2D] = []
var reveal: Tween
var builder := Thread.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	hide()
	set_process(false)
	next_index = randi() % PAINTINGS.size()
	painting = Art.picture(null)
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(painting)
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Fade only the outgoing art. The caption and its gradient stay opaque.
	previous = Art.picture(null)
	previous.stretch_mode = painting.stretch_mode
	painting.add_child(previous)
	previous.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := GradientTexture2D.new()
	shade.fill_to = Vector2.DOWN
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.73, 1.0])
	shade.gradient.colors = PackedColorArray([Color("070b1900"), Color("070b19ed")])
	var veil := Art.picture(shade)
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	painting.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", Art.FONT)
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color("ffdfa3"))
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	painting.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.anchor_top = 0.85

## Returns false when the title already presented this load.
func begin() -> bool:
	if visible and not reveal:
		return false
	if reveal:
		reveal.kill()
		reveal = null
	painting.modulate.a = 1.0
	previous.texture = null
	painting.texture = null
	# Avoid a synchronous disk read competing with the world loader at each fade.
	slides.clear()
	for path in PAINTINGS:
		slides.append(load(path))
	_advance()
	set_process(true)
	set_progress()
	show()
	return true

func _advance() -> void:
	previous.texture = painting.texture
	previous.modulate.a = 1.0
	painting.texture = slides[next_index]
	next_index = (next_index + 1) % PAINTINGS.size()
	slide_started = Time.get_ticks_msec()

func _process(_delta: float) -> void:
	var elapsed := Time.get_ticks_msec() - slide_started
	if elapsed >= SLIDE_MS:
		_advance()
		# Don't keep showing the old frame if a heavy batch overran the fade.
		if elapsed >= SLIDE_MS + BLEND_MS:
			previous.texture = null
	elif previous.texture:
		previous.modulate.a = 1.0 - smoothstep(0.0, BLEND_MS, elapsed)
		if elapsed >= BLEND_MS:
			previous.texture = null

# Both entry points must yield to the slideshow while Godot reads the world.
func load_scene(path: String) -> Node:
	var just_started := begin()
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		clear()
		return null
	# Even a cached scene can take time to instantiate when reloading from pause.
	if just_started and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var progress := []
	var percent := -1
	while ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if progress and int(progress[0] * 100) != percent:
			percent = int(progress[0] * 100)
			set_progress(percent)
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if not scene:
		clear()
		return null
	set_progress()
	# Construct only the detached hierarchy here. Tree changes and _ready run
	# on the main thread, after joining the worker.
	if builder.start(scene.instantiate) != OK:
		return scene.instantiate()
	while builder.is_alive():
		await get_tree().process_frame
	return builder.wait_to_finish() as Node

func _exit_tree() -> void:
	if builder.is_started():
		var unused := builder.wait_to_finish() as Node
		if unused:
			unused.free()

func set_progress(percent := -1) -> void:
	caption.text = Localization.t("menu.loading")
	if percent >= 0:
		caption.text += "  %d%%" % percent

func wait_for_world() -> void:
	await get_tree().scene_changed
	var world := get_tree().current_scene
	if world.has_signal("configuration_finished") and world.configuring:
		await world.configuration_finished

func finish_new_game() -> void:
	await wait_for_world()
	await get_tree().physics_frame
	await finish()

func finish() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		clear()
		return
	await RenderingServer.frame_post_draw
	reveal = create_tween()
	reveal.tween_property(painting, "modulate:a", 0.0, 0.12)
	reveal.tween_callback(clear)

func clear() -> void:
	set_process(false)
	hide()
	previous.texture = null
	painting.texture = null
	slides.clear()
