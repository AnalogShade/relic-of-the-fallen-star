extends Node3D
## Interactive stone millstation under the farmhouse awning.
## Grinds 2 Golden Wheat into 1 Wheat Flour with animated rotating millstone, flour dust, and SFX.

const WHEAT_COST := 2
const FLOUR_YIELD := 1
const GRIND_DURATION := 2.1
const SFX_PATHS := [
	"res://assets/audio/sfx/farm/millstone_grind_01.wav",
	"res://assets/audio/sfx/farm/millstone_grind_02.wav"
]

@export var reach := 3.2

var wheel: Node3D
var flour_particles: CPUParticles3D
var audio_player: AudioStreamPlayer3D
var grinding := false
var grind_time := 0.0

func _ready() -> void:
	add_to_group("interactable")
	wheel = find_child("MillstoneWheel", true, false) as Node3D
	_setup_flour_particles()
	audio_player = AudioStreamPlayer3D.new()
	audio_player.bus = "SFX"
	audio_player.volume_db = -3.0
	audio_player.max_distance = 22.0
	add_child(audio_player)

func _setup_flour_particles() -> void:
	flour_particles = CPUParticles3D.new()
	flour_particles.name = "FlourDust"
	flour_particles.position = Vector3(0.0, 0.96, 0.55)
	flour_particles.emitting = false
	flour_particles.amount = 24
	flour_particles.lifetime = 0.95
	flour_particles.explosiveness = 0.15
	flour_particles.direction = Vector3(0.0, 0.45, 0.65)
	flour_particles.spread = 38.0
	flour_particles.initial_velocity_min = 0.25
	flour_particles.initial_velocity_max = 0.65
	flour_particles.gravity = Vector3(0.0, -0.55, 0.0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 6
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.97, 0.95, 0.88, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mesh.material = mat
	flour_particles.mesh = mesh
	add_child(flour_particles)

func _process(delta: float) -> void:
	if not grinding:
		return
	grind_time += delta
	if wheel:
		# Smooth spin-up and slow-down rotation of the upper granite runner stone
		var t := clampf(grind_time / GRIND_DURATION, 0.0, 1.0)
		var speed := sin(t * PI) * 4.4 + 0.5
		wheel.rotation.y -= speed * delta
	if grind_time >= GRIND_DURATION:
		_finish_grinding()

func _finish_grinding() -> void:
	grinding = false
	grind_time = 0.0
	if flour_particles:
		flour_particles.emitting = false
	var inv := get_node_or_null("/root/Inventory")
	if inv:
		if inv.add_item("flour", FLOUR_YIELD):
			if inv.ui:
				inv.ui.notify(Localization.t("world.mill_done"))
		else:
			# Refund wheat if inventory suddenly filled up
			inv.add_item("wheat", WHEAT_COST)
			if inv.ui:
				inv.ui.notify(Localization.t("inv.full"))

func _has_enough_wheat() -> bool:
	var inv := get_node_or_null("/root/Inventory")
	return inv != null and inv.get_item_count("wheat") >= WHEAT_COST

func can_interact() -> bool:
	if grinding:
		return false
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if not player:
		return false
	return player.global_position.distance_to(global_position) <= reach

func interaction_text() -> String:
	if _has_enough_wheat():
		return Localization.t("world.mill_wheat")
	return Localization.t("world.mill_need_wheat")

func _play_grind_sfx() -> void:
	if not audio_player:
		return
	var chosen: String = SFX_PATHS[randi() % SFX_PATHS.size()]
	if ResourceLoader.exists(chosen):
		audio_player.stream = load(chosen)
		audio_player.pitch_scale = randf_range(0.95, 1.05)
		audio_player.play()

func interact() -> void:
	if not can_interact():
		return
	var inv := get_node_or_null("/root/Inventory")
	if not inv:
		return
	if not _has_enough_wheat():
		if inv.ui:
			inv.ui.notify(Localization.t("world.mill_need_wheat"))
		return
	if not inv.remove_item("wheat", WHEAT_COST):
		return

	grinding = true
	grind_time = 0.0
	if flour_particles:
		flour_particles.emitting = true
	_play_grind_sfx()
	if inv.ui:
		inv.ui.notify(Localization.t("world.mill_grinding"))
