extends Node
## Shared damage feedback. Recoil uses the body's collision-aware movement.
const FLASH := preload("res://shaders/hit_flash.gdshader")
const SPARK := preload("res://shaders/hit_impact.gdshader")

## Draw both transparent passes once with the first scene frame. GLES3
## otherwise compiles the programs on the first visible melee hit.
static func prepare(camera: Camera3D) -> void:
	if DisplayServer.get_name() == "headless": return
	var sample := MeshInstance3D.new()
	var patch := QuadMesh.new()
	patch.size = Vector2(0.01, 0.01)
	sample.mesh = patch
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader = FLASH
	glow.set_shader_parameter("strength", 0.0)
	sample.material_overlay = glow
	var spark := ShaderMaterial.new()
	spark.shader = SPARK
	spark.set_shader_parameter("fade", 0.0)
	sample.material_override = spark
	sample.position.z = -0.4
	camera.add_child(sample)
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)

static func clear_recoil(actor: CharacterBody3D) -> void:
	actor.remove_meta("hit_recoil")
	actor.remove_meta("hit_recoil_time")
	actor.remove_meta("hit_recoil_duration")

static func apply_recoil(actor: CharacterBody3D, delta: float) -> void:
	var remaining: float = actor.get_meta("hit_recoil_time", 0.0)
	if remaining <= 0.0: return
	var duration: float = maxf(0.01, float(actor.get_meta("hit_recoil_duration", 0.22)))
	var impulse: Vector3 = actor.get_meta("hit_recoil", Vector3.ZERO)
	actor.velocity.x = impulse.x * remaining / duration
	actor.velocity.z = impulse.z * remaining / duration
	actor.set_meta("hit_recoil_time", maxf(0.0, remaining - delta))

static func launch(actor: CharacterBody3D, source: Vector3, horizontal_strength: float, vertical_strength: float, duration: float = 0.44) -> void:
	var direction := actor.global_position - source
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = actor.global_basis.z
	direction = direction.normalized()
	actor.set_meta("hit_recoil", direction * horizontal_strength)
	actor.set_meta("hit_recoil_time", duration)
	actor.set_meta("hit_recoil_duration", duration)
	actor.velocity.y = maxf(actor.velocity.y, vertical_strength)

static func hit(actor: CharacterBody3D, source: Vector3, strength: float) -> void:
	var direction := actor.global_position - source
	direction.y = 0.0
	if direction.length_squared() < 0.001: direction = actor.global_basis.z
	direction = direction.normalized()
	actor.set_meta("hit_recoil", direction * strength)
	actor.set_meta("hit_recoil_time", 0.22)
	actor.set_meta("hit_recoil_duration", 0.22)
	var feedback := actor.get_node_or_null("HitFeedback")
	if feedback == null:
		feedback = load("res://scripts/hit_feedback.gd").new()
		feedback.name = "HitFeedback"
		actor.add_child(feedback)
	feedback.flash()
	impact(actor, direction)

var overlays: Dictionary = {}
var flash_material: ShaderMaterial
var elapsed := 1.0

func flash() -> void:
	if flash_material == null:
		flash_material = ShaderMaterial.new()
		flash_material.shader = FLASH
	if overlays.is_empty():
		for mesh in get_parent().find_children("*", "MeshInstance3D", true, false):
			if mesh.get_meta("ignore_hit_flash", false): continue
			overlays[mesh] = mesh.material_overlay
			mesh.material_overlay = flash_material
	elapsed = 0.0
	set_process(true)
	flash_material.set_shader_parameter("strength", 0.8)

func _process(delta: float) -> void:
	if overlays.is_empty(): return
	elapsed += delta
	flash_material.set_shader_parameter("strength", (0.8 if elapsed < 0.09 or elapsed > 0.17 else 0.25) * maxf(0.0, 1.0 - elapsed / 0.36))
	if elapsed >= 0.36:
		for mesh in overlays:
			if is_instance_valid(mesh): mesh.material_overlay = overlays[mesh]
		overlays.clear()
		set_process(false)

static func impact(actor: Node3D, direction: Vector3) -> void:
	var spark := MeshInstance3D.new()
	spark.name = "HitImpact"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)
	spark.mesh = quad
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SPARK
	spark.material_override = material
	actor.get_tree().current_scene.add_child(spark)
	spark.global_position = actor.global_position + Vector3.UP * 0.9 - direction * 0.35
	var tween := spark.create_tween().set_parallel(true)
	spark.scale = Vector3.ONE * 0.45
	tween.tween_property(spark, "scale", Vector3.ONE * 1.3, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_fade_impact.bind(material), 1.0, 0.0, 0.22)
	tween.chain().tween_callback(spark.queue_free)

static func _fade_impact(value: float, material: ShaderMaterial) -> void:
	material.set_shader_parameter("fade", value)
