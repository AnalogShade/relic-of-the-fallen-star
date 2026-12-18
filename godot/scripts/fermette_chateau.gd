extends Node3D
## Assembles Éline's farmhouse, covered grain millstone, golden swaying wheat field,
## harvestable sheaves, rustic fences/props, chimney smoke, and Éline herself
## seamlessly grounded onto the castle plains terrain.

const FARMHOUSE_SCENE := preload("res://assets/environment/fermette/farmhouse_exterior.glb")
const MILL_SCENE := preload("res://assets/environment/fermette/mill_station.glb")
const WHEAT_TUFT_SCENE := preload("res://assets/environment/fermette/wheat_tuft.glb")
const WHEAT_HARVEST_SCENE := preload("res://assets/environment/fermette/wheat_sheaf_harvest.glb")
const WHEAT_STUBBLE_SCENE := preload("res://assets/environment/fermette/wheat_stubble.glb")
const FENCE_SCENE := preload("res://assets/environment/fermette/fence_section.glb")
const HAY_SCENE := preload("res://assets/environment/fermette/hay_bale.glb")
const CART_SCENE := preload("res://assets/environment/fermette/farm_cart.glb")
const SCARECROW_SCENE := preload("res://assets/environment/fermette/scarecrow.glb")
const FARMER_SCENE := preload("res://scenes/farmer.tscn")

const WHEAT_SHADER := preload("res://shaders/wheat_wind.gdshader")
const WHEAT_TEX := preload("res://assets/environment/fermette/textures/wheat_albedo.png")
const HARVEST_SCRIPT := preload("res://scripts/wheat_harvest_node.gd")
const MILL_SCRIPT := preload("res://scripts/mill_station.gd")
const PORTAL_SCRIPT := preload("res://scripts/farmhouse_portal.gd")

# Field bounds in Godot world XZ (matching world_ground.gdshader plowed soil)
const FIELD_MIN_X := -155.4
const FIELD_MAX_X := -139.0
const FIELD_MIN_Z := 9.2
const FIELD_MAX_Z := 22.8

var _built := false

func _ready() -> void:
	# Wait one physics frame so tile terrain colliders are registered for exact raycast grounding
	call_deferred("_build_when_ready")

func _build_when_ready() -> void:
	if _built:
		return
	if get_tree() == null:
		return
	await get_tree().physics_frame
	if _built or not is_inside_tree():
		return
	_built = true
	_assemble_farm()

func _ground_height(x: float, z: float, fallback := 11.2, terrain_only := false) -> Vector4:
	var space := get_world_3d().direct_space_state
	if space == null:
		return Vector4(fallback, 0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(x, 45.0, z),
		Vector3(x, -10.0, z),
		1
	)
	var excluded: Array[RID] = []
	var hit := space.intersect_ray(query)
	while not hit.is_empty():
		# Tree and rock colliders can still be registered while the plot is cleared.
		if terrain_only and not str(hit.collider.get_parent().name).begins_with("Terrain"):
			excluded.append(hit.rid)
			query.exclude = excluded
			hit = space.intersect_ray(query)
			continue
		var p: Vector3 = hit.position
		var n: Vector3 = hit.normal
		return Vector4(p.y, n.x, n.y, n.z)
	return Vector4(fallback, 0.0, 1.0, 0.0)

func _make_wheat_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WHEAT_SHADER
	mat.set_shader_parameter("albedo_tex", WHEAT_TEX)
	mat.set_shader_parameter("wind_speed", 1.45)
	mat.set_shader_parameter("wind_strength", 0.14)
	mat.set_shader_parameter("gust_scale", 0.22)
	return mat

func _apply_wheat_material(root_node: Node, mat: ShaderMaterial) -> void:
	for mi in root_node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat

func _extract_first_mesh(packed: PackedScene) -> Mesh:
	var inst := packed.instantiate()
	var found: Mesh = null
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		found = (mi as MeshInstance3D).mesh
		break
	inst.free()
	return found

func _assemble_farm() -> void:
	var wheat_mat := _make_wheat_material()

	# 1. Farmhouse exterior (facing North-East toward the castle approach road & yard)
	# In Blender front faces -Y -> +Z in Godot; rotating by 2.42 rad faces +X / -Z (toward road & courtyard)
	var house_x := -165.4
	var house_z := 5.6
	var house_g := _ground_height(house_x, house_z, 11.35)
	var house_rot_y := 2.42
	var house := FARMHOUSE_SCENE.instantiate() as Node3D
	house.name = "FarmhouseExterior"
	house.position = Vector3(house_x, house_g.x - 0.04, house_z)
	house.rotation.y = house_rot_y
	add_child(house)

	# Door portal anchored cleanly on front porch (local +Z = 3.05 in Godot)
	var portal := Node3D.new()
	portal.name = "FarmhousePortal"
	portal.set_script(PORTAL_SCRIPT)
	portal.position = Vector3(0.0, 1.05, 3.15)
	house.add_child(portal)

	# Soft chimney smoke above the farmhouse stone chimney
	_add_chimney_smoke(house, Vector3(3.25, 5.75, -0.55))

	# 2. Covered grain millstone station (right side of yard, easy to see from the road)
	var mill_x := -158.0
	var mill_z := 6.8
	var mill_g := _ground_height(mill_x, mill_z, 11.28)
	var mill_root := Node3D.new()
	mill_root.name = "MillStation"
	mill_root.set_script(MILL_SCRIPT)
	mill_root.position = Vector3(mill_x, mill_g.x - 0.03, mill_z)
	mill_root.rotation.y = -2.75
	add_child(mill_root)
	var mill_art := MILL_SCENE.instantiate() as Node3D
	mill_art.name = "MillArt"
	mill_root.add_child(mill_art)
	# Rebind wheel reference now that MillArt is attached
	mill_root.wheel = mill_art.find_child("MillstoneWheel", true, false) as Node3D

	# 3. Rustic farm cart, hay bales, and scarecrow
	var cart_x := -165.2
	var cart_z := 12.2
	var cart_g := _ground_height(cart_x, cart_z, 11.34)
	var cart := CART_SCENE.instantiate() as Node3D
	cart.name = "FarmCart"
	cart.position = Vector3(cart_x, cart_g.x - 0.02, cart_z)
	cart.rotation.y = 0.82
	add_child(cart)

	var hay_coords: Array[Vector3] = [
		Vector3(-161.4, 0.0, 11.8),
		Vector3(-160.3, 0.0, 12.4),
		Vector3(-168.4, 0.0, 2.2),
	]
	var hay_rots: Array[float] = [0.35, 1.45, -0.65]
	for idx in range(hay_coords.size()):
		var hp: Vector3 = hay_coords[idx]
		var hg := _ground_height(hp.x, hp.z, 11.25)
		var hay := HAY_SCENE.instantiate() as Node3D
		hay.name = "HayBale_%02d" % (idx + 1)
		hay.position = Vector3(hp.x, hg.x - 0.02, hp.z)
		hay.rotation.y = hay_rots[idx]
		add_child(hay)

	var sc_x := -147.2
	var sc_z := 16.0
	var sc_g := _ground_height(sc_x, sc_z, 11.05)
	var scarecrow := SCARECROW_SCENE.instantiate() as Node3D
	scarecrow.name = "Scarecrow"
	scarecrow.position = Vector3(sc_x, sc_g.x - 0.04, sc_z)
	scarecrow.rotation.y = -2.4
	add_child(scarecrow)

	# 4. Rustic split-rail fence enclosing the wheat field with a wide welcoming opening on the west (courtyard) side
	_build_fences()

	# 5. Dense swaying golden wheat field (MultiMeshInstance3D grounded to exact terrain height)
	_build_wheat_multimesh(wheat_mat)

	# 6. 12 interactive harvestable ripe wheat sheaves scattered across the field
	_build_harvestable_sheaves(wheat_mat)

	# 7. Spawn Éline the Farmer along an open, obstacle-free yard path (ping-pong patrol)
	var wp_xz: Array[Vector2] = [
		Vector2(-162.0, 1.8),  # Front of farmhouse porch (open north-east courtyard)
		Vector2(-159.0, 1.6),  # Courtyard path welcoming visitors from the road
		Vector2(-156.8, 3.6),  # In front of the stone mill awning (clear of posts)
		Vector2(-154.6, 5.8),  # Wide clearance around east side of mill
		Vector2(-151.6, 6.5),  # Along the open north edge of the golden wheat field (clear of Fence_01 at Z=8.3)
	]
	var patrol_pts: Array[Vector3] = []
	for wp in wp_xz:
		var wg := _ground_height(wp.x, wp.y, 11.30)
		patrol_pts.append(Vector3(wp.x, wg.x + 0.04, wp.y))

	var farmer := FARMER_SCENE.instantiate()
	farmer.name = "ElineFermiere"
	add_child(farmer)
	farmer.set_patrol_points(patrol_pts)

func _build_fences() -> void:
	var fences := Node3D.new()
	fences.name = "Fences"
	add_child(fences)
	# Perimeter segments: (center_x, center_z, rot_y) — each fence_section is 3.0 m wide along local X
	var segments: Array = []
	# North edge (Z = 8.4): X from -154.5 to -139.5 (5 sections)
	for i in range(5):
		segments.append([Vector2(-153.5 + i * 3.05, 8.3), 0.0])
	# South edge (Z = 23.6): X from -154.5 to -139.5 (5 sections)
	for i in range(5):
		segments.append([Vector2(-153.5 + i * 3.05, 23.7), 0.0])
	# East edge (X = -138.0): Z from 9.8 to 22.0 (5 sections)
	for i in range(5):
		segments.append([Vector2(-138.0, 9.8 + i * 3.05), PI * 0.5])
	# West edge (X = -156.4): leave a generous 5.2 m gateway open at Z = 9.5..14.8 toward courtyard & mill!
	for z_pos in [16.5, 19.55, 22.3]:
		segments.append([Vector2(-156.4, z_pos), PI * 0.5])

	for idx in range(segments.size()):
		var pt: Vector2 = segments[idx][0]
		var rot_y: float = segments[idx][1]
		var g := _ground_height(pt.x, pt.y, 11.1)
		var f := FENCE_SCENE.instantiate() as Node3D
		f.name = "Fence_%02d" % (idx + 1)
		f.position = Vector3(pt.x, g.x - 0.03, pt.y)
		f.rotation.y = rot_y
		fences.add_child(f)

func _build_wheat_multimesh(wheat_mat: ShaderMaterial) -> void:
	var mesh := _extract_first_mesh(WHEAT_TUFT_SCENE)
	if mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	var transforms: Array[Transform3D] = []

	var step_x := 0.78
	var step_z := 0.72
	var x := FIELD_MIN_X
	while x <= FIELD_MAX_X:
		var z := FIELD_MIN_Z
		while z <= FIELD_MAX_Z:
			var px := x + rng.randf_range(-0.26, 0.26)
			var pz := z + rng.randf_range(-0.22, 0.22)
			# Keep small clearing right around scarecrow pole
			if Vector2(px - (-147.2), pz - 16.0).length() < 0.85:
				z += step_z
				continue
			var g := _ground_height(px, pz, 11.05, true)
			var up := Vector3(g.y, g.z, g.w).normalized()
			var rot_y := rng.randf_range(0.0, TAU)
			var s_xz := rng.randf_range(0.88, 1.18)
			var s_y := rng.randf_range(0.86, 1.16)
			var basis := Basis.from_euler(Vector3(0.0, rot_y, 0.0))
			# Gently tilt with terrain slope
			if up.y > 0.75:
				var tilt := Quaternion(Vector3.UP, up.slerp(Vector3.UP, 0.55))
				basis = Basis(tilt) * basis
			basis = basis.scaled(Vector3(s_xz, s_y, s_xz))
			transforms.append(Transform3D(basis, Vector3(px, g.x - 0.04, pz)))
			z += step_z
		x += step_x

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "WheatFieldMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = wheat_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 135.0
	mmi.visibility_range_end_margin = 18.0
	add_child(mmi)

func _build_harvestable_sheaves(wheat_mat: ShaderMaterial) -> void:
	var harvest_group := Node3D.new()
	harvest_group.name = "HarvestableWheat"
	add_child(harvest_group)

	# 12 generous ripe sheaves spaced evenly across the field (only 6 needed for Éline's quest)
	var sheaf_positions: Array[Vector2] = [
		Vector2(-153.6, 11.4), Vector2(-150.2, 11.0), Vector2(-146.4, 11.4), Vector2(-142.2, 11.6),
		Vector2(-153.2, 15.6), Vector2(-149.8, 15.2), Vector2(-144.4, 15.8), Vector2(-141.0, 15.4),
		Vector2(-152.8, 20.0), Vector2(-148.8, 20.4), Vector2(-144.8, 20.2), Vector2(-141.2, 19.8),
	]
	for idx in range(sheaf_positions.size()):
		var pt: Vector2 = sheaf_positions[idx]
		var g := _ground_height(pt.x, pt.y, 11.05, true)
		var node := Node3D.new()
		node.name = "WheatSheaf_%02d" % (idx + 1)
		node.set_script(HARVEST_SCRIPT)
		node.pickup_id = "farm/wheat_sheaf_%02d" % (idx + 1)
		node.position = Vector3(pt.x, g.x - 0.02, pt.y)
		node.rotation.y = float(idx) * 0.95

		var ripe := WHEAT_HARVEST_SCENE.instantiate() as Node3D
		ripe.name = "RipeVisual"
		_apply_wheat_material(ripe, wheat_mat)
		node.add_child(ripe)

		var stubble := WHEAT_STUBBLE_SCENE.instantiate() as Node3D
		stubble.name = "StubbleVisual"
		stubble.visible = false
		_apply_wheat_material(stubble, wheat_mat)
		node.add_child(stubble)

		harvest_group.add_child(node)

func _add_chimney_smoke(house: Node3D, local_pos: Vector3) -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "ChimneySmoke"
	smoke.position = local_pos
	smoke.amount = 14
	smoke.lifetime = 3.8
	smoke.direction = Vector3(0.25, 1.0, 0.15)
	smoke.spread = 16.0
	smoke.initial_velocity_min = 0.55
	smoke.initial_velocity_max = 0.95
	smoke.gravity = Vector3(0.08, 0.12, 0.04)
	smoke.scale_amount_min = 0.28
	smoke.scale_amount_max = 0.95
	var puff := SphereMesh.new()
	puff.radius = 0.32
	puff.height = 0.64
	puff.radial_segments = 8
	puff.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.83, 0.80, 0.24)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = mat
	smoke.mesh = puff
	smoke.visibility_range_end = 140.0
	house.add_child(smoke)
