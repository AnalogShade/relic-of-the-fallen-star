@tool
extends RefCounted
## Builds a seamless, bank-sealed estuary & river-mouth water mesh (z = 88..~184)
## and trims only the old estuary strip from ocean.glb so the open ocean stays opaque.

const SHADER = preload("res://shaders/estuary_water.gdshader")
const WATER_Y := 0.045
const GRID_STEP := 0.5
const X_MIN := -34.0
const X_MAX := 36.0
const Z_MIN := 88.0
const Z_MAX := 184.0
const CELL := 2.0
const DILATE_STEPS := 5 # 2.5 m underground tuck into banks & mouth corners


static func apply(world: Node, ocean_mesh: MeshInstance3D, yield_frame := Callable()) -> MeshInstance3D:
	if world == null or ocean_mesh == null or ocean_mesh.mesh == null:
		return null
	var parent := ocean_mesh.get_parent()
	if parent == null:
		return null

	var existing := parent.get_node_or_null("Water_Estuary") as MeshInstance3D
	if existing != null:
		existing.queue_free()

	# 1. Trim only the old narrow estuary strip (z < shore(x) - 0.15) from Ocean mesh.
	_trim_ocean_estuary(ocean_mesh)

	# 2. Gather relevant terrain triangles around the estuary and bay.
	var terrain_grid := _build_terrain_grid(world)
	if yield_frame.is_valid(): await yield_frame.call()
	if terrain_grid.is_empty():
		return null

	# 3. Sample terrain heightfield over [X_MIN..X_MAX] x [Z_MIN..Z_MAX].
	var nx := int(round((X_MAX - X_MIN) / GRID_STEP)) + 1
	var nz := int(round((Z_MAX - Z_MIN) / GRID_STEP)) + 1
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	var submerged := PackedByteArray()
	submerged.resize(nx * nz)

	for iz in nz:
		if iz % 8 == 0 and yield_frame.is_valid(): await yield_frame.call()
		var z := Z_MIN + float(iz) * GRID_STEP
		for ix in nx:
			var x := X_MIN + float(ix) * GRID_STEP
			var idx := iz * nx + ix
			var h := _height_at(terrain_grid, x, z)
			if not is_finite(h):
				# Beyond sampled terrain tiles (open sea): deep seafloor.
				h = -4.0 if z > _shore(x) + 2.0 else 2.0
			heights[idx] = h
			var sh := _shore(x)
			# Keep within estuary/mouth plume footprint (don't emit far offshore beyond plume).
			var in_plume_z := z <= sh + 28.0
			var in_plume_x := (x >= -28.0 and x <= 30.0) if z > sh - 6.0 else true
			if in_plume_z and in_plume_x and (h < WATER_Y + 0.03 or z >= sh - 0.5):
				submerged[idx] = 1
			else:
				submerged[idx] = 0

	# 4. Flood-fill from the river channel at z = 88 (x = 0) and open mouth so
	#    unrelated dry land depressions are never included.
	var connected := PackedByteArray()
	connected.resize(nx * nz)
	var queue: Array[int] = []
	var seed_ix := clampi(int(round((0.1 - X_MIN) / GRID_STEP)), 0, nx - 1)
	for iz in range(0, mini(6, nz)):
		for dx in range(-4, 5):
			var ix := clampi(seed_ix + dx, 0, nx - 1)
			var idx := iz * nx + ix
			if submerged[idx] == 1 and connected[idx] == 0:
				connected[idx] = 1
				queue.append(idx)
	# Also seed along the mouth offshore line inside [-20, 22].
	for ix in nx:
		var x := X_MIN + float(ix) * GRID_STEP
		if x >= -20.0 and x <= 22.0:
			var z_seed := _shore(x) + 3.0
			var iz := clampi(int(round((z_seed - Z_MIN) / GRID_STEP)), 0, nz - 1)
			var idx := iz * nx + ix
			if submerged[idx] == 1 and connected[idx] == 0:
				connected[idx] = 1
				queue.append(idx)

	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cx := cur % nx
		var cz := cur / nx
		for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx_i: int = cx + offset.x
			var nz_i: int = cz + offset.y
			if nx_i < 0 or nx_i >= nx or nz_i < 0 or nz_i >= nz:
				continue
			var nidx := nz_i * nx + nx_i
			if submerged[nidx] == 1 and connected[nidx] == 0:
				connected[nidx] = 1
				queue.append(nidx)

	# 5. Dilate outward by DILATE_STEPS (2.5 m) so water tucks cleanly underneath
	#    sloping banks and both curved mouth corners (zero holes!).
	var mask := connected.duplicate()
	for _step in DILATE_STEPS:
		var next_mask := mask.duplicate()
		for iz in nz:
			var z := Z_MIN + float(iz) * GRID_STEP
			for ix in nx:
				var idx := iz * nx + ix
				if mask[idx] == 1:
					continue
				var x := X_MIN + float(ix) * GRID_STEP
				# Never dilate past the offshore plume limit or far outside mouth beaches.
				if z > _shore(x) + 28.0:
					continue
				if z > _shore(x) - 5.0 and (x < -29.0 or x > 31.0):
					continue
				var touched := false
				if ix > 0 and mask[idx - 1] == 1: touched = true
				elif ix + 1 < nx and mask[idx + 1] == 1: touched = true
				elif iz > 0 and mask[idx - nx] == 1: touched = true
				elif iz + 1 < nz and mask[idx + nx] == 1: touched = true
				if touched:
					next_mask[idx] = 1
		mask = next_mask

	# 6. Build the ArrayMesh with exact world positions (y = WATER_Y).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var quad_count := 0
	for iz in range(nz - 1):
		var z0 := Z_MIN + float(iz) * GRID_STEP
		var z1 := z0 + GRID_STEP
		for ix in range(nx - 1):
			var i00 := iz * nx + ix
			var i10 := i00 + 1
			var i01 := i00 + nx
			var i11 := i01 + 1
			if mask[i00] == 0 and mask[i10] == 0 and mask[i01] == 0 and mask[i11] == 0:
				continue
			var x0 := X_MIN + float(ix) * GRID_STEP
			var x1 := x0 + GRID_STEP
			var v00 := Vector3(x0, WATER_Y, z0)
			var v10 := Vector3(x1, WATER_Y, z0)
			var v01 := Vector3(x0, WATER_Y, z1)
			var v11 := Vector3(x1, WATER_Y, z1)
			# Clockwise winding looking from +Y (Godot front faces).
			st.add_vertex(v00)
			st.add_vertex(v10)
			st.add_vertex(v11)
			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v01)
			quad_count += 1

	if quad_count == 0:
		return null

	st.index()
	var estuary_mesh := st.commit()

	# 7. Bake the 1D bank profile texture (matching Tile_07 Water seamlessly at z = 88!).
	var banks_tex := _build_banks_texture(world, heights, nx, nz)

	# 8. Bake the 2D terrain height texture so the shader always knows true water depth
	#    even where the plume floats above the opaque ocean sheet.
	var height_img := Image.create(nx, nz, false, Image.FORMAT_RF)
	for iz in nz:
		for ix in nx:
			height_img.set_pixel(ix, iz, Color(heights[iz * nx + ix], 0.0, 0.0, 1.0))
	var height_tex := ImageTexture.create_from_image(height_img)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("banks", banks_tex)
	mat.set_shader_parameter("z_limits", Vector2(Z_MIN, 160.0))
	mat.set_shader_parameter("terrain_heightmap", height_tex)
	mat.set_shader_parameter("heightmap_rect", Vector4(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN))

	var node := MeshInstance3D.new()
	node.name = "Water_Estuary"
	node.mesh = estuary_mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

	# Match Tile_07/Water's underwater riverbed shading seamlessly across z = 88
	# without casting any shadow onto the open Ocean sheet offshore.
	var shadow_st := SurfaceTool.new()
	shadow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	shadow_st.set_normal(Vector3.UP)
	var shadow_quads := 0
	for iz in range(nz - 1):
		var z0 := Z_MIN + float(iz) * GRID_STEP
		var z1 := z0 + GRID_STEP
		for ix in range(nx - 1):
			var x0 := X_MIN + float(ix) * GRID_STEP
			var x1 := x0 + GRID_STEP
			var zc := (z0 + z1) * 0.5
			var xc := (x0 + x1) * 0.5
			if zc >= _shore(xc) - 1.5:
				continue
			var i00 := iz * nx + ix
			var i10 := i00 + 1
			var i01 := i00 + nx
			var i11 := i01 + 1
			if mask[i00] == 0 and mask[i10] == 0 and mask[i01] == 0 and mask[i11] == 0:
				continue
			shadow_st.add_vertex(Vector3(x0, WATER_Y, z0))
			shadow_st.add_vertex(Vector3(x1, WATER_Y, z0))
			shadow_st.add_vertex(Vector3(x1, WATER_Y, z1))
			shadow_st.add_vertex(Vector3(x0, WATER_Y, z0))
			shadow_st.add_vertex(Vector3(x1, WATER_Y, z1))
			shadow_st.add_vertex(Vector3(x0, WATER_Y, z1))
			shadow_quads += 1
	if shadow_quads > 0:
		shadow_st.index()
		var shadow_caster := MeshInstance3D.new()
		shadow_caster.name = "EstuaryBedShadow"
		shadow_caster.mesh = shadow_st.commit()
		shadow_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.add_child(shadow_caster)

	return node


static func _trim_ocean_estuary(ocean_mesh: MeshInstance3D) -> void:
	if ocean_mesh.get_meta("estuary_trimmed", false):
		return
	var src_mesh := ocean_mesh.mesh
	if src_mesh == null or src_mesh.get_surface_count() == 0:
		return
	var arrays := src_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var has_idx := not indices.is_empty()
	var tri_count := (indices.size() if has_idx else verts.size()) / 3

	var kept_indices := PackedInt32Array()
	var xform := ocean_mesh.global_transform
	for t in tri_count:
		var i0 := indices[t * 3] if has_idx else t * 3
		var i1 := indices[t * 3 + 1] if has_idx else t * 3 + 1
		var i2 := indices[t * 3 + 2] if has_idx else t * 3 + 2
		var p0 := xform * verts[i0]
		var p1 := xform * verts[i1]
		var p2 := xform * verts[i2]
		var cent := (p0 + p1 + p2) / 3.0
		# Remove only the old estuary strip triangles landward of the coastline.
		if cent.z < _shore(cent.x) - 0.15 and cent.x > -24.0 and cent.x < 28.0:
			continue
		kept_indices.append(i0)
		kept_indices.append(i1)
		kept_indices.append(i2)

	var new_arrays := []
	new_arrays.resize(Mesh.ARRAY_MAX)
	new_arrays[Mesh.ARRAY_VERTEX] = verts
	if not norms.is_empty():
		new_arrays[Mesh.ARRAY_NORMAL] = norms
	if not uvs.is_empty():
		new_arrays[Mesh.ARRAY_TEX_UV] = uvs
	new_arrays[Mesh.ARRAY_INDEX] = kept_indices

	var trimmed := ArrayMesh.new()
	trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
	ocean_mesh.mesh = trimmed
	ocean_mesh.set_meta("estuary_trimmed", true)


static func _build_banks_texture(world: Node, heights: PackedFloat32Array, nx: int, nz: int) -> ImageTexture:
	# Anchor z = 88.0 to the exact center and half-width of Tile_07_meandres_du_sud/Art/Water
	# so flow_coords() is 100% continuous across the z = 88.0 seam.
	var anchor_center := 0.093
	var anchor_hw := 5.132
	for node in world.find_children("Water", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null:
			continue
		var aabb := m.global_transform * m.get_aabb()
		if absf(aabb.end.z - Z_MIN) < 0.25:
			var z_min := INF
			var z_max := -INF
			var pts := PackedVector3Array()
			for s in m.mesh.get_surface_count():
				var sv: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for p in sv:
					var gp := m.global_transform * p
					pts.append(gp)
					z_min = minf(z_min, gp.z)
					z_max = maxf(z_max, gp.z)
			var left := INF
			var right := -INF
			var radius := (z_max - z_min) / 127.0 * 0.8
			for gp in pts:
				if absf(gp.z - z_max) <= radius:
					left = minf(left, gp.x)
					right = maxf(right, gp.x)
			if left < right:
				anchor_center = (left + right) * 0.5
				anchor_hw = maxf((right - left) * 0.5, 0.25)
			break

	var count := 128
	var img := Image.create(count, 1, false, Image.FORMAT_RGBAF)
	var z_end := 160.0
	var prev_center := anchor_center
	var prev_hw := anchor_hw
	for i in count:
		var t := float(i) / float(count - 1)
		var z := lerpf(Z_MIN, z_end, t)
		var center := prev_center
		var hw := prev_hw
		if i == 0:
			center = anchor_center
			hw = anchor_hw
		elif z <= 144.0:
			# Measure actual carved channel width from sampled terrain heights.
			var iz := clampi(int(round((z - Z_MIN) / GRID_STEP)), 0, nz - 1)
			var search_cx := prev_center
			var best_x := search_cx
			var best_y := INF
			for ix in nx:
				var x := X_MIN + float(ix) * GRID_STEP
				if absf(x - search_cx) > 14.0:
					continue
				var y := heights[iz * nx + ix]
				if y < best_y:
					best_y = y
					best_x = x
			var lx := best_x
			var ix_l := clampi(int(round((best_x - X_MIN) / GRID_STEP)), 0, nx - 1)
			while ix_l > 0 and heights[iz * nx + ix_l] < WATER_Y:
				ix_l -= 1
			lx = X_MIN + float(ix_l) * GRID_STEP
			var ix_r := clampi(int(round((best_x - X_MIN) / GRID_STEP)), 0, nx - 1)
			while ix_r < nx - 1 and heights[iz * nx + ix_r] < WATER_Y:
				ix_r += 1
			var rx := X_MIN + float(ix_r) * GRID_STEP
			if rx - lx > 4.0 and rx - lx < 30.0:
				center = lerpf(prev_center, (lx + rx) * 0.5, 0.45)
				hw = lerpf(prev_hw, maxf((rx - lx) * 0.5, 4.5), 0.45)
		else:
			# Mouth opens smoothly into the bay (fanning outward).
			var formula_cx := 0.1474 + 6.0 * sin((z - 88.0) * 0.045)
			center = lerpf(prev_center, formula_cx, 0.25)
			hw = prev_hw + 0.65
		# Smooth blend over the first 4 meters from exact Tile_07 anchor.
		var anchor_blend := clampf((z - Z_MIN) / 4.0, 0.0, 1.0)
		center = lerpf(anchor_center, center, anchor_blend)
		hw = lerpf(anchor_hw, hw, anchor_blend)
		prev_center = center
		prev_hw = hw
		img.set_pixel(i, 0, Color(center, hw, 0.0, 1.0))

	return ImageTexture.create_from_image(img)


static func _build_terrain_grid(world: Node) -> Dictionary:
	var grid := {}
	for node in world.find_children("Terrain*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null:
			continue
		var aabb := m.global_transform * m.get_aabb()
		if aabb.end.x < X_MIN - 2.0 or aabb.position.x > X_MAX + 2.0 or aabb.end.z < Z_MIN - 2.0 or aabb.position.z > Z_MAX + 2.0:
			continue
		var faces := m.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := m.global_transform * faces[i]
			var b := m.global_transform * faces[i + 1]
			var c := m.global_transform * faces[i + 2]
			var lx := minf(a.x, minf(b.x, c.x))
			var hx := maxf(a.x, maxf(b.x, c.x))
			var lz := minf(a.z, minf(b.z, c.z))
			var hz := maxf(a.z, maxf(b.z, c.z))
			if hx < X_MIN - 2.0 or lx > X_MAX + 2.0 or hz < Z_MIN - 2.0 or lz > Z_MAX + 2.0:
				continue
			for gx in range(floori(lx / CELL), floori(hx / CELL) + 1):
				for gz in range(floori(lz / CELL), floori(hz / CELL) + 1):
					var key := Vector2i(gx, gz)
					if not grid.has(key):
						grid[key] = []
					grid[key].append([a, b, c])
	return grid


static func _height_at(grid: Dictionary, x: float, z: float) -> float:
	var h := -INF
	for tri in grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		var denom := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(denom) < 0.000001:
			continue
		var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / denom
		var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / denom
		if u >= -0.0001 and v >= -0.0001 and u + v <= 1.0001:
			h = maxf(h, u * a.y + v * b.y + (1.0 - u - v) * c.y)
	return h


static func _shore(x: float) -> float:
	return 151.0 + 6.0 * sin(x * 0.035) + 3.0 * sin(x * 0.079 + 0.8)
