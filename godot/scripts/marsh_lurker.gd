extends Node3D
## Only one warning and one possible bite at a time, even at territory boundaries.
var home: Vector2
var health := 25.0
var enemy_name: String:
	get:
		return Localization.t("marsh.lurker")
var elapsed := 0.0
var model: Node3D
var bitten := false


func ambush(point):
	global_position = point
	elapsed = 0.0
	bitten = false
	if not model:
		_prototype()
	var dir = get_parent().player.global_position - point
	model.rotation.y = atan2(dir.x, dir.z)
	model.hide()
	add_to_group("enemies")


func tick(delta, actor, water):
	var before = elapsed
	elapsed += delta
	if health <= 0 or actor.global_position.distance_to(global_position) > 12:
		_finish(water)
		return true
	if elapsed < 1.15:
		water.set_shader_parameter(
			"warning", Vector4(global_position.x, global_position.z, 1.28 - 0.89 * elapsed, 0.76)
		)
		if int(elapsed * 6) != int(before * 6):
			actor.water_ripple_sim.add_impulse(global_position, 0.64, -0.45)
	else:
		water.set_shader_parameter("warning", Vector4.ZERO)
	if elapsed >= 0.84 and not model.visible:
		model.show()
		actor.water_footsteps.emit_at(global_position, 1.85)
	if model.visible:
		model.position.y = -0.95 + smoothstep(0.84, 1.16, elapsed) * 1.15 - smoothstep(1.65, 2.16, elapsed) * 1.2
		model.rotation.x = 0.23 * sin(elapsed * 9.0)
	if elapsed >= 1.18 and not bitten:
		bitten = true
		var d = actor.global_position - global_position
		if actor.wading_marsh and Vector2(d.x, d.z).length() < 1.18:
			actor.take_damage(12.0, global_position)
	if elapsed > 2.2:
		_finish(water)
		return true
	return false


func _finish(water):
	model.hide()
	water.set_shader_parameter("warning", Vector4.ZERO)
	if is_in_group("enemies"):
		remove_from_group("enemies")


func take_damage(amount, _source, _kind = "claw"):
	if health <= 0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0:
		remove_from_group("enemies")
		get_parent().player.water_footsteps.emit_at(global_position, 1.4)


func _part(mesh, mat, p, scale3):
	var m = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = p
	m.scale = scale3
	model.add_child(m)
	return m


func _prototype():
	model = Node3D.new()
	add_child(model)
	var shell = StandardMaterial3D.new()
	shell.albedo_color = Color("37232b")
	shell.roughness = 0.23
	var eye = StandardMaterial3D.new()
	eye.emission_enabled = true
	eye.emission = Color("ff651a")
	var bone = StandardMaterial3D.new()
	bone.albedo_color = Color("cdb898")
	var ball = SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	var tooth = CylinderMesh.new()
	tooth.top_radius = 0
	tooth.radial_segments = 6
	_part(ball, shell, Vector3(0, -0.18, 0), Vector3(0.74, 0.64, 0.69))
	for side in [-1, 1]:
		_part(ball, shell, Vector3(0.24 * side, 0.2, 0), Vector3(0.35, 0.43, 0.59)).rotation.z = -side * 0.44
		_part(ball, eye, Vector3(side * 0.31, 0.29, 0.21), Vector3(0.15, 0.055, 0.15))
		for j in 4:
			_part(tooth, bone, Vector3(side * 0.19, 0.34, j * 0.11 - 0.15), Vector3(0.078, 0.18, 0.078)).rotation.z = (
				side * 0.31
			)
