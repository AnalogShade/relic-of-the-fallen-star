extends Node3D
## Generates localized, terrain-conforming ankle-height (~0.35m / ~1 ft) drifting
## ground mist pockets inside the Evil Forest (Forêt Maléfique).
## Pockets cover ~35-40% of the forest with varied thickness so the player's feet
## sink softly into eerie fog bands while leaving open clear patches that showcase
## the PBR humus soil, dead leaves, and trail details.

const ZONE = preload("res://scripts/corrupted_forest_zone.gd")
const MIST_SHADER = preload("res://shaders/corrupted_ground_mist.gdshader")

# Curated + organic pockets: [center_xz, radius_x, radius_z, thickness_0_to_1, max_height_m]
# Deliberately leaves generous open gaps so ground detail & dead leaves stay visible.
const POCKET_SPECS := [
	# Near trail entrance (visible ankle-height wisps curling across the threshold & left/right hollows)
	{"pos": Vector2(-192.0, -104.0), "rx": 10.5, "rz": 9.0,  "thick": 0.62, "h": 0.38},
	{"pos": Vector2(-177.0, -118.0), "rx": 11.5, "rz": 9.5,  "thick": 0.78, "h": 0.44},
	{"pos": Vector2(-207.0, -124.0), "rx": 10.5, "rz": 9.5,  "thick": 0.42, "h": 0.34},
	# Mid-forest hollows & trail bends (varied light / medium / denser pockets)
	{"pos": Vector2(-216.0, -146.0), "rx": 13.0, "rz": 11.0, "thick": 0.84, "h": 0.46},
	{"pos": Vector2(-190.0, -155.0), "rx": 13.0, "rz": 11.0, "thick": 0.56, "h": 0.38},
	{"pos": Vector2(-162.0, -140.0), "rx": 11.0, "rz": 10.0, "thick": 0.38, "h": 0.32},
	{"pos": Vector2(-246.0, -135.0), "rx": 14.0, "rz": 11.5, "thick": 0.88, "h": 0.48},
	{"pos": Vector2(-232.0, -162.0), "rx": 12.0, "rz": 10.0, "thick": 0.50, "h": 0.36},
	{"pos": Vector2(-258.0, -172.0), "rx": 14.5, "rz": 12.0, "thick": 0.92, "h": 0.48},
	# Deep corrupted woods & spider brood fringes
	{"pos": Vector2(-202.0, -184.0), "rx": 11.5, "rz": 9.5,  "thick": 0.44, "h": 0.34},
	{"pos": Vector2(-225.0, -196.0), "rx": 13.0, "rz": 11.0, "thick": 0.78, "h": 0.44},
	{"pos": Vector2(-256.0, -212.0), "rx": 14.0, "rz": 12.5, "thick": 0.86, "h": 0.46},
	{"pos": Vector2(-178.0, -192.0), "rx": 10.5, "rz": 9.5,  "thick": 0.36, "h": 0.32},
	# Northern woods & exit bend toward dunes
	{"pos": Vector2(-262, -267), "rx": 15.0, "rz": 9.5, "thick": 0.82, "h": 0.44},
	{"pos": Vector2(-236.0, -234.0), "rx": 13.5, "rz": 11.5, "thick": 0.82, "h": 0.44},
	{"pos": Vector2(-210.0, -220.0), "rx": 10.5, "rz": 9.0,  "thick": 0.48, "h": 0.36},
	{"pos": Vector2(-264.0, -248.0), "rx": 14.0, "rz": 12.0, "thick": 0.90, "h": 0.46},
	{"pos": Vector2(-224.0, -258.0), "rx": 12.0, "rz": 10.0, "thick": 0.60, "h": 0.38},
]

const SLICE_COUNT := 4
const GRID_STEPS := 10

func _ready() -> void:
	call_deferred("_build_mist_pockets")

func _build_mist_pockets() -> void:
	if get_child_count() > 0:
		return
	# Wait a couple physics frames so terrain colliders are active
	for _i in range(4):
		if not is_inside_tree():
			return
		await get_tree().physics_frame

	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return

	for idx in range(POCKET_SPECS.size()):
		var spec: Dictionary = POCKET_SPECS[idx]
		var center: Vector2 = spec.pos
		if not ZONE.is_in_forest(center, 2.0):
			continue
		var rx: float = float(spec.rx)
		var rz: float = float(spec.rz)
		var thick: float = float(spec.thick)
		var max_h: float = float(spec.h)

		# Sample real terrain heights across a (GRID_STEPS+1)x(GRID_STEPS+1) grid
		var heights: Array[float] = []
		var valid_hits := 0
		var sum_y := 0.0
		heights.resize((GRID_STEPS + 1) * (GRID_STEPS + 1))
		for gz in range(GRID_STEPS + 1):
			var vz := float(gz) / float(GRID_STEPS)
			var wz := center.y + (vz * 2.0 - 1.0) * rz
			for gx in range(GRID_STEPS + 1):
				var ux := float(gx) / float(GRID_STEPS)
				var wx := center.x + (ux * 2.0 - 1.0) * rx
				var y := _sample_terrain_y(space_state, wx, wz)
				if not is_nan(y):
					sum_y += y
					valid_hits += 1
				heights[gz * (GRID_STEPS + 1) + gx] = y

		if valid_hits < 12:
			continue
		var avg_y := sum_y / float(valid_hits)
		for i in range(heights.size()):
			if is_nan(heights[i]):
				heights[i] = avg_y

		# Build 4 stacked terrain-conforming horizontal slices from 0.07m to max_h (~0.35-0.46m)
		# so Nael's ankles & lower shins physically wade through the low mist.
		var pocket_node := Node3D.new()
		pocket_node.name = "MistPocket_%02d" % [idx + 1]
		add_child(pocket_node)

		for s in range(SLICE_COUNT):
			var frac := float(s) / float(SLICE_COUNT - 1)  # 0.0 .. 1.0
			var h_offset := lerpf(0.07, max_h, frac)
			var layer_weight := lerpf(1.0, 0.42, frac)  # Denser near the ground, wispier at top (~1 ft)

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for gz in range(GRID_STEPS):
				for gx in range(GRID_STEPS):
					var i00 := gz * (GRID_STEPS + 1) + gx
					var i10 := i00 + 1
					var i01 := i00 + (GRID_STEPS + 1)
					var i11 := i01 + 1

					var u0 := float(gx) / float(GRID_STEPS)
					var u1 := float(gx + 1) / float(GRID_STEPS)
					var v0 := float(gz) / float(GRID_STEPS)
					var v1 := float(gz + 1) / float(GRID_STEPS)

					var p00 := _grid_point(center, rx, rz, u0, v0, heights[i00], h_offset)
					var p10 := _grid_point(center, rx, rz, u1, v0, heights[i10], h_offset)
					var p01 := _grid_point(center, rx, rz, u0, v1, heights[i01], h_offset)
					var p11 := _grid_point(center, rx, rz, u1, v1, heights[i11], h_offset)

					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
					st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
					st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

					st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
					st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
					st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

			var mesh := st.commit()
			var mat := ShaderMaterial.new()
			mat.shader = MIST_SHADER
			mat.set_shader_parameter("mist_color", Color(0.70, 0.74, 0.79, 0.42))
			mat.set_shader_parameter("thickness", thick)
			mat.set_shader_parameter("layer_phase", float(idx) * 2.17 + float(s) * 0.93)
			mat.set_shader_parameter("layer_height_factor", layer_weight)
			mat.set_shader_parameter("soft_fade_dist", 0.24)

			var mi := MeshInstance3D.new()
			mi.name = "Slice_%d" % s
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pocket_node.add_child(mi)

func _sample_terrain_y(space_state: PhysicsDirectSpaceState3D, wx: float, wz: float) -> float:
	var excluded: Array[RID] = []
	for _attempt in range(8):
		var q := PhysicsRayQueryParameters3D.create(Vector3(wx, 120.0, wz), Vector3(wx, -10.0, wz), 1)
		q.exclude = excluded
		var hit := space_state.intersect_ray(q)
		if hit.is_empty():
			return NAN
		var col = hit.get("collider")
		if col != null and ("Terrain" in str(col.get_path())):
			return hit.position.y
		var rid: RID = hit.get("rid", RID())
		if rid.is_valid():
			excluded.append(rid)
		else:
			break
	return NAN

func _grid_point(center: Vector2, rx: float, rz: float, u: float, v: float, ground_y: float, h_offset: float) -> Vector3:
	var wx := center.x + (u * 2.0 - 1.0) * rx
	var wz := center.y + (v * 2.0 - 1.0) * rz
	# Dome slightly lower near the outer rim so mist tapers naturally to the ground
	var r := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0).length()
	var dome := clampf(1.0 - maxf(0.0, r - 0.35) * 0.75, 0.15, 1.0)
	return Vector3(wx, ground_y + h_offset * dome, wz)
