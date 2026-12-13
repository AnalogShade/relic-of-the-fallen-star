extends CanvasLayer
## The portrait has its own world so the cave walls, camera and held tools
## never obstruct the lift. Only this layer animates while gameplay is paused.
const Art = preload("res://scripts/astral_ui.gd")
const LIFT_TIME := 0.95
const VIEW_HEIGHT := 2.25
const VIEW_TOP := 2.375
var elapsed := 0.0
var closing := false
var previous_pause := false
var screen := Control.new()
var sky := ShaderMaterial.new()
var sound := AudioStreamPlayer.new()
var shard: Node3D
var pose := LiftPose.new()
var caption := VBoxContainer.new()
var hint := Label.new()
var stars := Control.new()

class LiftPose extends SkeletonModifier3D:
	var lift := 0.0
	var wrists := Vector3.ZERO

	func _process_modification() -> void:
		var rig := get_skeleton()
		var head := rig.find_bone("Head")
		rig.set_bone_pose_rotation(head, Quaternion(Vector3.RIGHT, -0.54 * lift) * rig.get_bone_pose_rotation(head))
		# Naël's arm bones run along local +Y. Sweep the hands forward
		# together, keeping the elbows wider than the wrists.
		wrists = Vector3.ZERO
		for side in [-1.0, 1.0]:
			var arm := "Left" if side > 0 else "Right"
			var pitch := lerpf(2.0, 0.22, lift)
			var frame := Basis(Vector3.RIGHT, pitch)
			_orient(rig, arm + "Arm", frame * Basis(Vector3.BACK, -side * 0.48))
			_orient(rig, arm + "ForeArm", Basis(Vector3.RIGHT, pitch * 0.53) * Basis(Vector3.BACK, side * 0.47))
			_orient(rig, arm + "Hand", Basis(Vector3.RIGHT, pitch * 0.4) * Basis(Vector3.BACK, side * 0.48))
			wrists += 0.5 * rig.to_global(rig.get_bone_global_pose(rig.find_bone(arm + "Hand")).origin)

	func _orient(rig: Skeleton3D, bone: String, basis: Basis) -> void:
		var index := rig.find_bone(bone)
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(index))
		rig.set_bone_pose_rotation(index, (parent.basis.inverse() * basis).orthonormalized().get_rotation_quaternion())

func _ready() -> void:
	name = "EchoDiscovery"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	previous_pause = get_tree().paused
	get_tree().paused = true
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.modulate.a = 0.0
	var backdrop := ColorRect.new()
	sky.shader = preload("res://shaders/echo_discovery.gdshader")
	backdrop.material = sky
	screen.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(stars)
	stars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stars.draw.connect(_draw_stars)
	_build_portrait()
	_build_caption()
	sound.stream = preload("res://assets/audio/sfx/interactions/first_echo.wav")
	sound.bus = "SFX"
	sound.volume_db = -5.0
	add_child(sound)
	sound.play()

func _build_portrait() -> void:
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.size = Vector2i(768, 1152)
	stage.msaa_3d = Viewport.MSAA_2X
	add_child(stage)
	var portrait := Art.picture(stage.get_texture())
	screen.add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_HEIGHT
	camera.position = Vector3(0, VIEW_TOP - VIEW_HEIGHT * 0.5, 4)
	stage.add_child(camera)
	var model := preload("res://assets/characters/nael.glb").instantiate()
	stage.add_child(model)
	preload("res://scripts/nael_materials.gd").apply(model)
	model.get_node("Armature/Skeleton3D").add_child(pose)
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	animator.play("Nael_Idle_Breathe")
	shard = preload("res://assets/environment/world/first_echo.glb").instantiate()
	stage.add_child(shard)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, -35, 0)
	key.light_color = Color("ffe5c2")
	key.light_energy = 1.6
	stage.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 130, 0)
	rim.light_color = Color("76ebff")
	rim.light_energy = 2.6
	stage.add_child(rim)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffb759")
	glow.omni_range = 1.2
	glow.light_energy = 0.65
	shard.add_child(glow)
	glow.position.z = 0.7

func _build_caption() -> void:
	var gradient := GradientTexture2D.new()
	gradient.fill_to = Vector2.DOWN
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	gradient.gradient.colors = PackedColorArray([Color("04081800"), Color("040818ef"), Color("040818ff")])
	var shade := Art.picture(gradient)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	screen.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.51
	screen.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_bottom = -36
	caption.add_theme_constant_override("separation", 9)
	var crest := Art.picture(Art.sprite(Art.CREST))
	crest.custom_minimum_size = Vector2(160, 46)
	caption.add_child(crest)
	var title := Label.new()
	_line(title, Localization.t("item.first_echo.name"), 38, Color("ffe5ac"))
	title.add_theme_font_override("font", Art.DISPLAY)
	_line(Label.new(), Localization.tf("prog.banner_detail", [Progression.level, Progression.POINTS_PER_LEVEL]), 22, Art.MINT)
	_line(hint, Localization.t("world.echo_continue"), 16, Color("fff4da"))

func _line(label: Label, value: String, font_size: int, color: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = value
	Art.hud_text(label, font_size, color)
	caption.add_child(label)

func _process(delta: float) -> void:
	elapsed += delta
	if not closing: screen.modulate.a = smoothstep(0.0, 0.26, elapsed)
	pose.lift = smoothstep(0.08, LIFT_TIME, elapsed)
	var reveal := smoothstep(0.45, LIFT_TIME, elapsed)
	shard.position = pose.wrists + Vector3(0, 0.22 + 0.066 * pose.lift + 0.01 * sin(elapsed * 2.8), 0.065)
	shard.rotation.y = elapsed * 0.8
	shard.scale = Vector3.ONE * (0.34 + 0.14 * pose.lift)
	sky.set_shader_parameter("height", (VIEW_TOP - shard.position.y) / VIEW_HEIGHT)
	sky.set_shader_parameter("elapsed", elapsed)
	sky.set_shader_parameter("reveal", reveal)
	stars.modulate.a = reveal
	stars.queue_redraw()
	caption.modulate.a = smoothstep(0.62, 1.1, elapsed)
	hint.modulate.a = smoothstep(1.05, 1.3, elapsed) * (0.86 + 0.14 * sin(elapsed * 3.0))

func _draw_stars() -> void:
	var h := stars.size.y
	var center := Vector2(stars.size.x * 0.5, h * (VIEW_TOP - shard.position.y) / VIEW_HEIGHT)
	for i in 64:
		var phase := i * 2.4 + elapsed * 0.12
		var distance := 0.105 + fmod(i * 0.037, 0.32)
		var point := center + Vector2.from_angle(phase) * h * distance
		var radius := h * (0.004 + 0.0035 * sin(elapsed * 2.0 + i))
		var tint := Art.MINT if i % 3 == 0 else Art.GOLD
		stars.draw_set_transform(point, 0, Vector2(radius * 0.67, radius))
		stars.draw_colored_polygon(PackedVector2Array([
			Vector2.UP, Vector2(0.2, -0.2), Vector2.RIGHT, Vector2(0.2, 0.2),
			Vector2.DOWN, Vector2(-0.2, 0.2), Vector2.LEFT, Vector2(-0.2, -0.2)
		]), tint)

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if closing or elapsed < LIFT_TIME or event.is_echo(): return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if click or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		closing = true
		var fade := create_tween()
		fade.tween_property(screen, "modulate:a", 0.0, 0.22)
		fade.parallel().tween_property(sound, "volume_db", -50.0, 0.22)
		fade.tween_callback(queue_free)

func _exit_tree() -> void:
	get_tree().paused = previous_pause
